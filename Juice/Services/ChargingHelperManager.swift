import Defaults
import Foundation
import JuiceShared
import CryptoKit
import os.log

enum ChargingHelperStatus { case notInstalled, requiresApproval, installed }
enum ChargingHelperManagerError: LocalizedError {
    case runningFromDiskImage
    var errorDescription: String? {
        JuiceL10n.t("请先退出磁盘映像中的 Juice，将软件安装到“应用程序”后重新打开。",
                     "Install Juice in Applications and reopen it before enabling charging control.")
    }
}

@MainActor @Observable
final class ChargingHelperManager {
    static let shared = ChargingHelperManager()
    private var connection: NSXPCConnection?
    private var operation: Task<Void, Error>?
    private var failure: Error?
    private var verified = false
    private let logger = Logger(subsystem: "com.juice.app", category: "ChargingHelperManager")
    private(set) var helperStatus: ChargingHelperStatus = .notInstalled
    private(set) var registrationError: String?
    private(set) var isBusy = false
    var isInstalled: Bool { helperStatus == .installed }
    /// True when the control helper is missing, its identity no longer matches
    /// the app, or a connection/health check recently failed. The dashboard hero
    /// uses this to decide whether a one-tap re-authorization can resolve the
    /// "charging control inactive" state, instead of offering repair on every
    /// transient SMC command error (those leave the helper reachable and never
    /// set `failure`).
    var needsRepair: Bool { !isInstalled || failure != nil }
    var isRunningFromDiskImage: Bool { Bundle.main.bundlePath.hasPrefix("/Volumes/") }
    private init() { refreshStatus() }

    func refreshStatus() {
        if LocalControlInstaller.installedMatchesCurrentApp() {
            helperStatus = .installed
        } else {
            // 偏好仍要求充电管理但后台服务未授权：标记为待授权，设置页据此淡化开关。
            helperStatus = Defaults[.manageCharging] ? .requiresApproval : .notInstalled
        }
    }

    /// 管理员授权被拒绝或失败后撤销「启用充电管理」，避免开关显示已开启而实际未受控。
    func revokeUserAuthorization() {
        Defaults[.manageCharging] = false
        refreshStatus()
    }

    /// Drops a stale failure recorded while the daemon was restarting (the
    /// update re-pin window). Unlike `refreshStatus`, which only re-derives
    /// `helperStatus`, this also clears `failure` and the cached connection so
    /// the next command reconnects against the fresh daemon pin — without it,
    /// the hero would offer a pointless re-authorization after a seamless
    /// update. Only acts when the installed helper actually matches this app.
    func clearTransientFailure() {
        guard isInstalled else { return }
        failure = nil
        registrationError = nil
        disconnect()
    }
    // Startup and polling NEVER request administrator privileges.
    func ensureInstalled() throws {
        if let failure { throw failure }
        refreshStatus()
        guard isInstalled else {
            throw XPCError.commandFailed(JuiceL10n.t(
                "后台服务未安装或软件已更新，需要重新授权。请在「充电管理」中重新开启「启用充电管理」，或重启 Juice 使用自动提示；授权由 macOS 管理员弹窗完成。",
                "The control service is missing or needs updating. Turn Manage Charging off and on in Charging settings, or restart Juice to use the automatic prompt; authorization uses the macOS administrator dialog."
            ))
        }
    }
    func prepareForControl() async throws {
        if let operation { return try await operation.value }
        if let failure { throw failure }
        if verified { return }
        ControlMonitorLog.write("prepareForControl begin")
        let task = Task { @MainActor in
            try ensureInstalled()
            try await ping()
            verified = true
        }
        operation = task
        defer { operation = nil }
        do { try await task.value }
        catch { record(error); throw error }
    }
    func enableForUser() async throws { try await installForUser(force: false) }
    func repair() async throws { try await installForUser(force: true) }
    private func installForUser(force: Bool) async throws {
        if let operation { return try await operation.value }
        let task = Task { @MainActor in
            failure = nil
            guard !isRunningFromDiskImage else { throw ChargingHelperManagerError.runningFromDiskImage }
            refreshStatus()
            if force || !isInstalled {
                disconnect()
                try await LocalControlInstaller.run(uninstall: false)
            }
            refreshStatus()
            guard isInstalled else { throw XPCError.helperUnavailable }
            try await ping()
            verified = true
            registrationError = nil
        }
        operation = task
        isBusy = true
        defer { operation = nil; isBusy = false }
        do { try await task.value }
        catch { record(error); throw error }
    }
    func uninstall() async throws {
        if let operation { try await operation.value }
        let task = Task { @MainActor in
            disconnect()
            // Root installer restores power before removing the recovery tool,
            // even if an app update invalidated the old client pin.
            try await LocalControlInstaller.run(uninstall: true)
            failure = nil
            registrationError = nil
            refreshStatus()
        }
        operation = task
        isBusy = true
        defer { operation = nil; isBusy = false }
        do { try await task.value }
        catch { record(error); throw error }
    }
    private func record(_ error: Error) {
        failure = error
        verified = false
        registrationError = error.localizedDescription
        logger.error("LOCAL_CONTROL_FAILED \(error.localizedDescription, privacy: .public)")
        ControlMonitorLog.write("record failure: \(error.localizedDescription)")
    }
    /// A: 冷开机时 daemon 第一次按需启动可能要 probe SMC，5 秒容易误判超时；
    /// daemon 尚未就绪时 XPC 还会直接抛「未能与帮助应用程序通信」这类瞬时中断。
    /// 对超时与瞬时通信错误都做一次短间隔重试，重试前丢弃失效连接；只有重试
    /// 仍失败才向调用方抛出，避免启动瞬间的误报被 record 固化为 failure。
    /// daemon 返回的真实业务错误（commandFailed）不重试，不会被掩盖。
    private func ping() async throws {
        do {
            try await pingOnce(timeout: 15)
        } catch {
            let retryable: Bool
            switch error {
            case XPCError.timeout:
                retryable = true
            default:
                retryable = Self.isTransientXPCCommunicationError(error)
            }
            guard retryable else { throw error }
            ControlMonitorLog.write("ping transient failure: \(error.localizedDescription), retrying once")
            disconnect()
            try? await Task.sleep(for: .milliseconds(200))
            try await pingOnce(timeout: 15)
        }
        logger.notice("LOCAL_CONTROL_HEALTH_OK")
        ControlMonitorLog.write("ping OK")
    }

    /// daemon 未就绪 / 重启期，XPC 连接被中断会经 errorHandler 抛出
    /// NSCocoaErrorDomain code 4099（NSXPCConnectionInterrupted），本地化描述
    /// 即「未能与帮助应用程序通信」。这是瞬时通信失败，可重试；daemon 返回的
    /// 真实业务错误（XPCError.commandFailed）不会落在这个域，不会被掩盖。
    private static let xpcInterruptedCode = 4099
    private static func isTransientXPCCommunicationError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == NSCocoaErrorDomain
            && nsError.code == xpcInterruptedCode
    }
    private func pingOnce(timeout: TimeInterval) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let reply = XPCCommandReply(continuation)
            guard let helper = getHelper(errorHandler: { reply.finish(.failure($0)) }) else {
                reply.finish(.failure(XPCError.helperUnavailable)); return
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                reply.finish(.failure(XPCError.timeout))
            }
            helper.ping { success, message in
                if success { reply.finish(.success(())) }
                else { reply.finish(.failure(XPCError.commandFailed(message ?? "Health check failed"))) }
            }
        }
    }
    func getHelper(errorHandler: @escaping @Sendable (Error) -> Void) -> JuiceControlProtocol? {
        if let failure { errorHandler(failure); return nil }
        if connection == nil {
            let newConnection = NSXPCConnection(machServiceName: LocalControlIdentity.label, options: .privileged)
            do {
                let hash = try LocalControlInstaller.signingCDHash(at: Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/JuiceControl"))
                guard LocalControlIdentity.isHex(hash, length: 40) else { throw XPCError.helperUnavailable }
                newConnection.setCodeSigningRequirement("identifier \"com.juice.app.control\" and cdhash H\"\(hash)\"")
            } catch { errorHandler(error); return nil }
            newConnection.remoteObjectInterface = NSXPCInterface(with: JuiceControlProtocol.self)
            newConnection.invalidationHandler = { [weak self, weak newConnection] in
                Task { @MainActor in
                    guard let self, self.connection === newConnection else { return }
                    self.connection = nil
                    self.verified = false
                }
            }
            newConnection.interruptionHandler = newConnection.invalidationHandler
            newConnection.resume()
            connection = newConnection
        }
        return connection?.remoteObjectProxyWithErrorHandler(errorHandler) as? JuiceControlProtocol
    }
    func disconnect() {
        connection?.invalidate()
        connection = nil
        verified = false
    }
    func recoverAfterTransportFailure(_ error: Error) { disconnect() }

    /// Announces a pending self-update (方案 C): the installed daemon re-pins
    /// its client manifest after the updater swaps /Applications, so the user
    /// does not re-authorize. Only attempted when the installed daemon binary
    /// is byte-identical to this build's — older daemons predate
    /// `schedulePinRefresh` and probing them with an unknown selector would be
    /// undefined; those updates simply fall back to the re-authorization flow.
    func schedulePinRefreshIfCompatible(expectedVersion: String) async {
        refreshStatus()
        guard isInstalled else { return }
        let bundledDaemon = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/JuiceControl")
        guard let bundledSHA = Self.fileSHA256(at: bundledDaemon),
              let installedSHA = Self.fileSHA256(
                  at: URL(fileURLWithPath: LocalControlIdentity.executable)
              ),
              bundledSHA == installedSHA
        else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            // One-shot completion guarded by a lock: the reply handler, the
            // error handler and the timeout race on the same continuation.
            let completion = ContinuationOnce()
            let helper = getHelper { [weak self] error in
                completion.finish {
                    self?.logger.notice("PIN_REFRESH_SEND_FAILED \(error.localizedDescription, privacy: .public)")
                }
            }
            _ = helper?.schedulePinRefresh(expectedVersion: expectedVersion, reply: { _, _ in
                completion.finish {}
            })
            // Nothing to talk to (daemon mid-restart, etc.): time out quickly.
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) {
                completion.finish {}
            }
            completion.attachResume {
                continuation.resume()
            }
        }
    }

    /// Runs the first caller's action once, then resumes the continuation once;
    /// later callers (reply vs error handler vs timeout race) are no-ops.
    private final class ContinuationOnce: @unchecked Sendable {
        private let lock = NSLock()
        private var finished = false
        private var resume: (() -> Void)?
        func attachResume(_ action: @escaping () -> Void) {
            lock.lock()
            resume = action
            let already = finished
            lock.unlock()
            if already { action() }
        }
        func finish(_ action: () -> Void) {
            lock.lock()
            let first = !finished
            finished = true
            let pending = resume
            lock.unlock()
            if first {
                action()
                pending?()
            }
        }
    }

    private static func fileSHA256(at url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    // Retained diagnostic CLI: verifies integrity, not a paid certificate.
    func validateSigningIdentity() throws { _ = try LocalControlInstaller.clientCDHash() }
}
