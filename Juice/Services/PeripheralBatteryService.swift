import AppKit
import CoreBluetooth
import Foundation
import IOBluetooth
import IOKit.ps
import Observation

private extension Notification.Name {
    static let juicePowerSourcesDidChange = Notification.Name("JuicePowerSourcesDidChange")
}

/// IOKit 电源项（含配件电源）增删 / 变化时的 C 回调只负责转发到 NotificationCenter，
/// 避免在 C 函数指针里捕获 @MainActor 的 service。
private let juicePowerSourceCallback: IOPowerSourceCallbackType = { _ in
    NotificationCenter.default.post(name: .juicePowerSourcesDidChange, object: nil)
}

/// 单个外设的电量读数。`source` 区分系统蓝牙（AirPods / Beats）与 BLE GATT，
/// `percent == nil` 表示当前没有可用读数——不把「读不到」写成 0%。
struct PeripheralBatteryDevice: Identifiable, Sendable, Equatable {
    enum Kind: String, Sendable {
        case headset
        case keyboard
        case mouse
        case remote
        case other
    }

    enum Source: String, Sendable {
        case systemBluetooth
        case accessoryPower
        case ble
    }

    let id: String
    let name: String
    let kind: Kind
    let percent: Int?
    let connected: Bool
    let source: Source
    /// AirPods 左右耳 / 盒的分项读数，仅系统蓝牙来源提供。
    let detail: String?
    let updated: Date
}

/// 蓝牙扫描可用性。未授权时只展示系统蓝牙读数，不主动弹权限窗。
enum PeripheralBluetoothAccess: Sendable {
    case notDetermined
    case denied
    case restricted
    case poweredOff
    case unsupported
    case ready

    var statusText: String {
        switch self {
        case .denied, .restricted:
            return JuiceL10n.t("蓝牙未授权", "Bluetooth Unauthorized")
        case .poweredOff:
            return JuiceL10n.t("蓝牙已关闭", "Bluetooth Off")
        case .unsupported:
            return JuiceL10n.t("设备不支持蓝牙", "Bluetooth Unavailable")
        case .notDetermined, .ready:
            return ""
        }
    }
}

/// 只读外设电量聚合：
/// ① 系统蓝牙（AirPods / Beats）走 `system_profiler SPBluetoothDataType -json`，
///    仅在打开面板 / 事件触发时读取（子进程开销大，Apple 耳机电量变化也慢）。
/// ② macOS 配件电源注册表走 `pmset -g accps`；这是系统蓝牙菜单读取蓝牙 HID
///    配件电量的通道，可覆盖 `system_profiler` 没有电量键、也不暴露标准 GATT
///    Battery Service 的键鼠（如罗技 MX Anywhere 3）。
/// ③ 标准 BLE 配件走 GATT Battery Service `0x180F / 2A19`；只在已授权时创建
///    CBCentralManager，不主动弹权限窗。
/// 刷新靠事件 + 打开面板即时快照：IOKit 电源项变化、IOBluetooth 连接 /
/// 断开、屏幕唤醒、仪表盘打开都会重读。仪表盘可见期间另跑 2 秒低频检查，
/// 兜住 macOS 断开通知不可靠导致设备卡片不消失的情况；关闭仪表盘即停，
/// 后台不做任何定时轮询。蓝牙连接后另做 0.5 / 2 / 5 / 10 秒短时重试，
/// 补 macOS 配件电源注册表晚于连接通知更新的窗口。
/// 设备存在性以当前快照为准：断线或退出 accessory power-source 列表即移除，
/// 重新出现后自动加回；BLE 旧缓存不再占位。
/// 已知边界：少数第三方 HID 不保证每次电量变化都发 IOKit 电源通知，遇到再单独修。
@MainActor
@Observable
final class PeripheralBatteryService: NSObject {
    private(set) var devices: [PeripheralBatteryDevice] = []
    private(set) var access: PeripheralBluetoothAccess = .notDetermined

    private let batteryServiceUUID = CBUUID(string: "180F")
    private let batteryLevelUUID = CBUUID(string: "2A19")

    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var characteristics: [UUID: CBCharacteristic] = [:]
    private var cache: [String: PeripheralBatteryDevice] = [:]
    private var systemDevices: [PeripheralBatteryDevice] = []
    private var accessoryDevices: [PeripheralBatteryDevice] = []
    private var profilerTask: Task<Void, Never>?
    private var accessoryTask: Task<Void, Never>?
    /// 蓝牙连接后的短时重试：不是定时兜底，只补 macOS accessory power-source
    /// 晚于连接通知更新的几秒窗口；新事件会递增 generation 让旧重试失效。
    private var accessoryBurstTask: Task<Void, Never>?
    private var refreshGeneration: UInt64 = 0
    private var registeredDisconnectAddresses: Set<String> = []
    private var powerSourceRunLoopSource: CFRunLoopSource?
    private var bluetoothConnectNotification: IOBluetoothUserNotification?
    private var bluetoothDisconnectNotifications: [IOBluetoothUserNotification] = []
    private var wakeObserver: NSObjectProtocol?
    /// 仅仪表盘可见期间运行的 2 秒低频检查；关闭仪表盘立即停。
    /// popover 与独立仪表盘窗口都可能挂着自己的可见回调，用计数去重，
    /// 全部隐藏才真正停表。
    private var visibleCheckTimer: Timer?
    private var visibleCheckCount = 0

    var hasReadings: Bool { !devices.isEmpty }

    func start() {
        // 不做定时兜底：每次打开仪表盘 / 菜单栏弹面板都完整刷新一次，
        // 其余变化交给电源项、蓝牙连接 / 断开、唤醒等事件。
        refreshSystemBluetooth()
        refreshAccessoryPower()
        refreshConnectedBLE()
        installEventSources()

        // 权限读数是同步的、不创建 manager、不弹窗；只有已授权才启用 BLE 扫描。
        if CBManager.authorization == .allowedAlways {
            ensureCentral()
        } else {
            access = Self.resolveAccess(authorization: CBManager.authorization, state: nil)
        }
    }

    func stop() {
        profilerTask?.cancel()
        profilerTask = nil
        accessoryTask?.cancel()
        accessoryTask = nil
        accessoryBurstTask?.cancel()
        accessoryBurstTask = nil
        stopVisibleCheck()
        visibleCheckCount = 0
        refreshGeneration &+= 1
        removeEventSources()
        if central?.state == .poweredOn {
            for peripheral in peripherals.values { central?.cancelPeripheralConnection(peripheral) }
        }
        peripherals.removeAll()
        characteristics.removeAll()
        publish()
    }

    // MARK: - 仪表盘可见期低频检查

    /// 仪表盘打开 / 菜单栏弹面板出现时调用：先补一次快照，再跑 2 秒低频检查。
    /// 只兜 macOS 蓝牙断开通知不可靠导致设备卡片不消失的情况；关闭即停，无后台轮询。
    func dashboardBecameVisible() {
        visibleCheckCount += 1
        guard visibleCheckCount == 1 else { return }
        refreshAccessoryPower()
        refreshConnectedBLE()
        startVisibleCheck()
    }

    /// 仪表盘关闭 / 菜单栏弹面板收起时调用：停掉 2 秒低频检查。
    func dashboardBecameHidden() {
        guard visibleCheckCount > 0 else { return }
        visibleCheckCount -= 1
        if visibleCheckCount == 0 {
            stopVisibleCheck()
        }
    }

    private func startVisibleCheck() {
        guard visibleCheckTimer == nil else { return }
        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAllNow()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        visibleCheckTimer = timer
    }

    private func stopVisibleCheck() {
        visibleCheckTimer?.invalidate()
        visibleCheckTimer = nil
    }

    // MARK: - 事件驱动刷新

    private func installEventSources() {
        guard powerSourceRunLoopSource == nil else { return }

        // 电源项（含配件电源）增删 / 变化 → 立即重读 pmset。
        let source = IOPSNotificationCreateRunLoopSource(juicePowerSourceCallback, nil)?.takeRetainedValue()
        powerSourceRunLoopSource = source
        if let source {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(powerSourcesDidChange),
            name: .juicePowerSourcesDidChange,
            object: nil
        )

        // 睡眠唤醒后系统常会重建蓝牙 / 配件电源状态，补一次全量快照。
        wakeObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshAllNow() }
        }

        // 蓝牙连接 / 断开 → 立即重查 accessory power-source 与 BLE 已连接设备。
        bluetoothConnectNotification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(bluetoothDeviceDidConnect(notification:device:))
        )
        let paired = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
        for device in paired {
            registerDisconnectNotificationIfNeeded(for: device)
        }
    }

    private func removeEventSources() {
        NotificationCenter.default.removeObserver(self, name: .juicePowerSourcesDidChange, object: nil)
        if let wakeObserver {
            NotificationCenter.default.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
        if let source = powerSourceRunLoopSource {
            CFRunLoopSourceInvalidate(source)
            powerSourceRunLoopSource = nil
        }
        bluetoothConnectNotification?.unregister()
        bluetoothConnectNotification = nil
        bluetoothDisconnectNotifications.forEach { $0.unregister() }
        bluetoothDisconnectNotifications.removeAll()
    }

    private func refreshAllNow() {
        refreshAccessoryPower()
        refreshConnectedBLE()
    }

    /// 启动时按配对列表注册断开通知还不够可靠：鼠标重新连接后，用事件里拿到的
    /// 实时 IOBluetoothDevice 再补注册一次，并按地址去重。
    private func registerDisconnectNotificationIfNeeded(for device: IOBluetoothDevice) {
        let address = device.addressString ?? device.name ?? UUID().uuidString
        guard !address.isEmpty, !registeredDisconnectAddresses.contains(address) else { return }
        guard let notification = device.register(
            forDisconnectNotification: self,
            selector: #selector(bluetoothDeviceDidDisconnect(notification:device:))
        ) else { return }
        registeredDisconnectAddresses.insert(address)
        bluetoothDisconnectNotifications.append(notification)
    }

    /// 蓝牙连接通知早于 macOS 配件电源注册表更新（实测约 11 秒）。
    /// 这里只在连接事件后做短时重试，不恢复定时兜底；新事件递增 generation 让旧重试失效。
    private func scheduleAccessoryRefreshBurst() {
        refreshGeneration &+= 1
        let generation = refreshGeneration
        accessoryBurstTask?.cancel()
        accessoryBurstTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for delay in [0.5, 2.0, 5.0, 10.0] {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled, generation == self.refreshGeneration else { return }
                self.refreshAccessoryPower()
            }
        }
    }

    @objc nonisolated private func powerSourcesDidChange() {
        Task { @MainActor [weak self] in
            self?.refreshAccessoryPower()
        }
    }

    @objc nonisolated private func bluetoothDeviceDidConnect(
        notification: IOBluetoothUserNotification,
        device: IOBluetoothDevice
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            // 用事件里的实时 device 补注册断开通知，比启动时的配对列表可靠。
            self.registerDisconnectNotificationIfNeeded(for: device)
            self.refreshAllNow()
            self.scheduleAccessoryRefreshBurst()
        }
    }

    @objc nonisolated private func bluetoothDeviceDidDisconnect(
        notification: IOBluetoothUserNotification,
        device: IOBluetoothDevice
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            // 断开后取消尚未结束的连接重试，避免刚断开又被旧 burst 加回来。
            self.accessoryBurstTask?.cancel()
            self.refreshGeneration &+= 1
            self.refreshAllNow()
        }
    }

    private func ensureCentral() {
        guard central == nil else { return }
        let manager = CBCentralManager(
            delegate: self,
            queue: .main,
            options: [CBCentralManagerOptionShowPowerAlertKey: false]
        )
        central = manager
    }

    private static func resolveAccess(
        authorization: CBManagerAuthorization,
        state: CBManagerState?
    ) -> PeripheralBluetoothAccess {
        switch authorization {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .restricted: return .restricted
        case .allowedAlways:
            switch state {
            case .poweredOn: return .ready
            case .poweredOff: return .poweredOff
            case .unsupported: return .unsupported
            case .unauthorized: return .denied
            default: return .notDetermined
            }
        @unknown default:
            switch state {
            case .poweredOn: return .ready
            case .poweredOff: return .poweredOff
            case .unsupported: return .unsupported
            case .unauthorized: return .denied
            default: return .notDetermined
            }
        }
    }

    // MARK: - 系统蓝牙（AirPods / Beats）

    private func refreshSystemBluetooth() {
        profilerTask?.cancel()
        profilerTask = Task.detached(priority: .utility) { [weak self] in
            let data = Self.profilerData()
            let parsed = Self.parseProfiler(data, at: Date())
            guard let self else { return }
            await MainActor.run { [self] in
                self.systemDevices = parsed
                self.publish()
            }
        }
    }

    nonisolated private static func profilerData() -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? data : nil
        } catch {
            return nil
        }
    }

    nonisolated static func parseProfiler(_ data: Data?, at stamp: Date) -> [PeripheralBatteryDevice] {
        guard let data,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = root["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        var result: [String: PeripheralBatteryDevice] = [:]
        for section in sections {
            for (key, connected) in [("device_connected", true), ("device_not_connected", false)] {
                guard let entries = section[key] as? [[String: Any]] else { continue }
                for entry in entries {
                    for (name, raw) in entry {
                        guard let info = raw as? [String: Any] else { continue }
                        let left = percent(info["device_batteryLevelLeft"])
                        let right = percent(info["device_batteryLevelRight"])
                        let caseLevel = percent(info["device_batteryLevelCase"])
                        // macOS 系统蓝牙对普通键鼠/耳机用 Main，对 AirPods 用 Left/Right/Case。
                        let main = percent(info["device_batteryLevelMain"])
                            ?? percent(info["device_batteryLevel"])
                        let parts = [left, right, caseLevel].compactMap { $0 }
                        guard !parts.isEmpty || main != nil else { continue }
                        let headline = parts.min() ?? main ?? 0
                        let address = (info["device_address"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                        let minorType = info["device_minorType"] as? String ?? ""
                        var detailParts: [String] = []
                        if let left { detailParts.append("L \(left)%") }
                        if let right { detailParts.append("R \(right)%") }
                        if let caseLevel { detailParts.append("C \(caseLevel)%") }
                        result["apple:" + (address ?? name)] = PeripheralBatteryDevice(
                            id: "apple:" + (address ?? name),
                            name: name,
                            kind: Self.kind(for: minorType.isEmpty ? name : "\(name) \(minorType)"),
                            percent: headline,
                            connected: connected,
                            source: .systemBluetooth,
                            detail: detailParts.isEmpty ? nil : detailParts.joined(separator: " · "),
                            updated: stamp
                        )
                    }
                }
            }
        }
        return result.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    nonisolated private static func percent(_ raw: Any?) -> Int? {
        guard let string = raw as? String else { return nil }
        guard let value = Int(string.filter(\.isNumber)), (0...100).contains(value) else { return nil }
        return value
    }

    // MARK: - 配件电源注册表（pmset -g accps）

    private func refreshAccessoryPower() {
        accessoryTask?.cancel()
        accessoryTask = Task.detached(priority: .utility) { [weak self] in
            let output = Self.accessoryPowerData()
            let parsed = Self.parseAccessoryPower(output, at: Date())
            guard let self else { return }
            await MainActor.run { [self] in
                self.accessoryDevices = parsed
                self.publish()
            }
        }
    }

    /// 每次事件 / 打开面板重查当前仍连接的 BLE 配件；顺带清掉已不在连接列表里的
    /// peripheral / characteristic / cache，避免旧设备靠缓存一直占位。
    private func refreshConnectedBLE() {
        guard let central, central.state == .poweredOn else { return }
        let connected = central.retrieveConnectedPeripherals(withServices: [batteryServiceUUID])
        let connectedIDs = Set(connected.map(\.identifier))

        for peripheral in connected {
            guard peripheral.state == .connected else { continue }
            peripheral.delegate = self
            if peripherals[peripheral.identifier] == nil {
                peripherals[peripheral.identifier] = peripheral
            }
            readBattery(peripheral)
        }

        let staleIDs = peripherals.keys.filter { !connectedIDs.contains($0) }
        for id in staleIDs {
            peripherals.removeValue(forKey: id)
            characteristics.removeValue(forKey: id)
            cache.removeValue(forKey: "ble:" + id.uuidString)
        }
        publish()
    }

    nonisolated private static func accessoryPowerData() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g", "accps"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    nonisolated static func parseAccessoryPower(_ output: String?, at stamp: Date) -> [PeripheralBatteryDevice] {
        guard let output else { return [] }
        let pattern = #"^\s*-\s*(.+?)\s+\(id=\d+\)\s+(\d+)%"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return [] }
        let nsOutput = output as NSString
        let range = NSRange(location: 0, length: nsOutput.length)
        var result: [String: PeripheralBatteryDevice] = [:]

        for match in regex.matches(in: output, options: [], range: range) {
            let nameRange = match.range(at: 1)
            let levelRange = match.range(at: 2)
            guard nameRange.location != NSNotFound, levelRange.location != NSNotFound else { continue }

            let name = nsOutput.substring(with: nameRange).trimmingCharacters(in: .whitespacesAndNewlines)
            // Mac 本体电量由 hero 卡承担，不进入外设卡。
            guard !name.isEmpty, !name.localizedCaseInsensitiveContains("InternalBattery") else { continue }
            // AirPods 的左 / 右 / 盒分项由系统蓝牙路径统一给出 detail，这里不重复建卡。
            guard !Self.isAccessoryPart(name) else { continue }
            guard let level = Int(nsOutput.substring(with: levelRange)), (0...100).contains(level) else { continue }

            let id = "accessory:" + name
            result[id] = PeripheralBatteryDevice(
                id: id,
                name: name,
                kind: Self.kind(for: name),
                percent: level,
                connected: true,
                source: .accessoryPower,
                detail: nil,
                updated: stamp
            )
        }
        return result.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    nonisolated private static func isAccessoryPart(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.hasSuffix("(l)") || lower.hasSuffix("(r)") || lower.hasSuffix("(case)")
            || lower.hasSuffix("(left)") || lower.hasSuffix("(right)")
            || lower.contains("🄻") || lower.contains("🅁")
    }

    // MARK: - BLE GATT

    private func readBattery(_ peripheral: CBPeripheral) {
        guard peripheral.state == .connected else { return }
        if let characteristic = characteristics[peripheral.identifier] {
            peripheral.readValue(for: characteristic)
        } else {
            peripheral.discoverServices([batteryServiceUUID])
        }
    }

    private func publish() {
        // 只展示当前快照里仍连接的 BLE 设备；断线旧缓存不再占位。
        let bleDevices = peripherals.values.compactMap { peripheral -> PeripheralBatteryDevice? in
            guard peripheral.state == .connected,
                  let entry = cache["ble:" + peripheral.identifier.uuidString] else { return nil }
            return PeripheralBatteryDevice(
                id: entry.id,
                name: entry.name,
                kind: entry.kind,
                percent: entry.percent,
                connected: peripheral.state == .connected,
                source: .ble,
                detail: nil,
                updated: entry.updated
            )
        }
        // 同名系统蓝牙与 BLE 去重（AirPods 可能同时被两条路径看到）。
        let system = systemDevices.filter { sys in
            !bleDevices.contains { $0.name == sys.name }
        }

        // 配件电源注册表通常是最新的系统读数：同名设备只刷新百分比与时间戳，
        // 保留更具体路径已经确定的 id / source / kind / detail，不覆盖设备类型。
        let refreshedSystem = system.map { device in
            Self.refreshing(device, with: accessoryDevices)
        }
        let refreshedBLE = bleDevices.map { device in
            Self.refreshing(device, with: accessoryDevices)
        }
        let knownNames = Set(refreshedSystem.map(\.name) + refreshedBLE.map(\.name))
        let accessoryOnly = accessoryDevices.filter { !knownNames.contains($0.name) }

        // 离线设备对齐 macOS：system_profiler 的 device_not_connected 条目携带的
        // 是上次缓存电量（诊断用），系统界面一律不展示离线设备，这里同样整行过滤。
        devices = (refreshedSystem + refreshedBLE + accessoryOnly)
            .filter(\.connected)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    nonisolated private static func refreshing(
        _ device: PeripheralBatteryDevice,
        with accessories: [PeripheralBatteryDevice]
    ) -> PeripheralBatteryDevice {
        guard let accessory = accessories.first(where: { $0.name == device.name }) else { return device }
        return PeripheralBatteryDevice(
            id: device.id,
            name: device.name,
            kind: device.kind,
            percent: accessory.percent ?? device.percent,
            connected: device.connected,
            source: device.source,
            detail: device.detail,
            updated: max(device.updated, accessory.updated)
        )
    }

    nonisolated private static func kind(for name: String) -> PeripheralBatteryDevice.Kind {
        let lower = name.lowercased()
        if lower.contains("keyboard") || lower.contains("键盘") || lower.contains("k3") { return .keyboard }
        if lower.contains("mouse") || lower.contains("鼠标") || lower.contains("anywhere") { return .mouse }
        if lower.contains("remote") || lower.contains("遥控") { return .remote }
        if lower.contains("airpods") || lower.contains("beats") || lower.contains("headphone") { return .headset }
        return .other
    }
}

// MARK: - CBCentralManagerDelegate

extension PeripheralBatteryService: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        let authorization = CBManager.authorization
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.access = Self.resolveAccess(authorization: authorization, state: state)
            guard state == .poweredOn else { return }
            self.refreshConnectedBLE()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.readBattery(peripheral)
            self.publish()
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.peripherals.removeValue(forKey: peripheral.identifier)
            self.characteristics.removeValue(forKey: peripheral.identifier)
            self.cache.removeValue(forKey: "ble:" + peripheral.identifier.uuidString)
            self.publish()
        }
    }
}

// MARK: - CBPeripheralDelegate

extension PeripheralBatteryService: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil else { return }
        for service in peripheral.services ?? [] where service.uuid == CBUUID(string: "180F") {
            peripheral.discoverCharacteristics([CBUUID(string: "2A19")], for: service)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard error == nil else { return }
        for characteristic in service.characteristics ?? [] where characteristic.uuid == CBUUID(string: "2A19") {
            Task { @MainActor [weak self] in
                self?.characteristics[peripheral.identifier] = characteristic
            }
            peripheral.readValue(for: characteristic)
            if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil,
              characteristic.uuid == CBUUID(string: "2A19"),
              let value = characteristic.value,
              !value.isEmpty else { return }
        let percent = Int(value[value.startIndex])
        guard (0...100).contains(percent) else { return }
        let name = peripheral.name ?? JuiceL10n.t("蓝牙设备", "Bluetooth Device")
        let identity = "ble:" + peripheral.identifier.uuidString
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.cache[identity] = PeripheralBatteryDevice(
                id: identity,
                name: name,
                kind: Self.kind(for: name),
                percent: percent,
                connected: true,
                source: .ble,
                detail: nil,
                updated: Date()
            )
            self.publish()
        }
    }
}
