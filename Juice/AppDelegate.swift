import AppKit
import Defaults
import Darwin
import IOKit
import Observation

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarManager: StatusBarManager!
    private var batteryService: BatteryService!
    private var viewModel: MenuViewModel!
    private var chargeManager: ChargeManager!
    private var diagnosticCenter: DiagnosticCenter!
    private var batteryHistoryService: BatteryHistoryService!
    private var peripheralBatteryService: PeripheralBatteryService!
    private var updateService: UpdateService!
    private var settingsWindowController: SettingsWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let argument = CommandLine.arguments.first(where: { $0.hasPrefix("--render-status-icons=") }) {
            do {
                try StatusIconPreview.render(to: String(argument.dropFirst("--render-status-icons=".count)))
                Darwin.exit(0)
            } catch { Darwin.exit(1) }
        }
        if CommandLine.arguments.contains("--check-control-signing") {
            do {
                try ChargingHelperManager.shared.validateSigningIdentity()
                print("CONTROL_SIGNING_OK")
                Darwin.exit(0)
            } catch {
                print("CONTROL_SIGNING_FAILED: \(error.localizedDescription)")
                Darwin.exit(1)
            }
        }
        JuiceMigration.migrateLegacyPreferencesIfNeeded()

        // Health-only integration probe: no charge policy, LED changes or UI
        // services. Run from the installed bundle so SMAppService resolves it.
        if CommandLine.arguments.contains("--check-control-service") {
            Task {
                do {
                    try await ChargingHelperManager.shared.enableForUser()
                    print("CONTROL_SERVICE_HEALTH_OK")
                    Darwin.exit(0)
                } catch {
                    print("CONTROL_SERVICE_HEALTH_FAILED: \(error.localizedDescription)")
                    Darwin.exit(1)
                }
            }
            return
        }

        if CommandLine.arguments.contains("--print-effective-defaults") {
            print("manageCharging=\(Defaults[.manageCharging])")
            print("manualPauseActive=\(Defaults[.manualPauseActive])")
            Darwin.exit(0)
        }

        if CommandLine.arguments.contains("--print-energy-apps") {
            for app in AppEnergyUsageService.readTopApps(limit: 10) {
                print(
                    "\(app.name)\t\(String(format: "%.2f", app.cpuUsage))%\t\(app.bundlePath)"
                )
            }
            Darwin.exit(0)
        }

        if CommandLine.arguments.contains("--unregister-helper") {
            Task {
                do {
                    try await ChargingHelperManager.shared.uninstall()
                    Darwin.exit(0)
                } catch { Darwin.exit(1) }
            }
            return
        }

        if CommandLine.arguments.contains("--test-update-version") {
            let passed = UpdateService.runVersionSelfTest()
            fputs(passed ? "PASS\n" : "FAIL\n", stdout)
            fflush(stdout)
            Darwin.exit(passed ? 0 : 1)
        }

        // Exit the app immediately if the device doesn't have a battery
        let batteryIOService = IOServiceGetMatchingService(
            kIOMainPortDefault,
            IOServiceMatching("AppleSmartBattery")
        )
        guard batteryIOService != 0 else {
            NSApplication.shared.terminate(nil)
            return
        }
        IOObjectRelease(batteryIOService)

        if Defaults[.launchAtLogin]
            && !LaunchAtLoginService.shared.isEnabled
        {
            LaunchAtLoginService.shared.setLaunchAtLogin(true)
        }

        Task {
            ensureChargingHelperRegistration()
            await setupServices()
            if CommandLine.arguments.contains("--preview-window") {
                statusBarManager.showWindowForPreview()
            } else if CommandLine.arguments.contains("--dashboard-window") {
                statusBarManager.showDashboardWindow()
            } else if CommandLine.arguments.contains("--show-popover") {
                statusBarManager.showPopoverForPreview()
            }
            observePowerEvents()
            openSettingsFromCommandLineIfRequested()
            updateService.presentPreviewAlertIfRequested()
        }
    }

    private func ensureChargingHelperRegistration() {
        guard !JuiceRuntime.isUIPreview else { return }
        guard Defaults[.manageCharging] else { return }
        do {
            try ChargingHelperManager.shared.ensureInstalled()
        } catch {
            // Read-only monitoring still starts; the launch-time prompt in
            // UpdateService offers one-click re-authorization instead.
        }
    }

    private func openSettingsFromCommandLineIfRequested() {
        guard let argument = CommandLine.arguments.first(where: {
            $0.hasPrefix("--settings-tab=")
        }) else {
            return
        }
        let value = String(argument.dropFirst("--settings-tab=".count))
        let tab = SettingsTab(urlValue: value) ?? .general
        settingsWindowController.showSettings(tab: tab)
    }

    private func setupServices() async {
        batteryService = BatteryService()
        await batteryService.loadCapabilities()
        chargeManager = ChargeManager(batteryService: batteryService)
        // B: 冷开机时 daemon 首次按需启动 + SMC probe 需要时间，延后 2 秒
        // 再配置断开策略并做健康检查，避免启动瞬间的 XPC 通信失败被误记为
        // 授权失败（此前 configureHelperDisconnectPolicy 同步建连会抢在
        // daemon 就绪前发出第一条消息，污染随后的连接）。
        Task { @MainActor [weak chargeManager] in
            try? await Task.sleep(for: .seconds(2))
            chargeManager?.configureHelperDisconnectPolicy()
            chargeManager?.checkControlService()
        }
        batteryHistoryService = BatteryHistoryService(
            batteryService: batteryService
        )
        diagnosticCenter = DiagnosticCenter(
            batteryService: batteryService,
            chargeManager: chargeManager
        )
        peripheralBatteryService = PeripheralBatteryService()
        updateService = UpdateService.shared
        viewModel = MenuViewModel(
            batteryService: batteryService,
            chargeManager: chargeManager,
            batteryHistoryService: batteryHistoryService,
            peripheralBatteryService: peripheralBatteryService
        )
        settingsWindowController = SettingsWindowController(
            capabilities: batteryService.deviceCapabilities,
            chargeManager: chargeManager,
            diagnosticCenter: diagnosticCenter,
            updateService: updateService
        )
        statusBarManager = StatusBarManager(
            viewModel: viewModel,
            settingsWindowController: settingsWindowController
        )
        // Let the launch-time re-authorization prompt wake charging control
        // immediately after the helper has been re-registered.
        updateService.controlRetryHandler = { [weak self] in
            self?.chargeManager.retryControlAfterRepair()
        }
        updateService.checkControlAuthorizationOnLaunch()
        updateService.start()
    }

    private func observePowerEvents() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemWillSleep(_:)),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemDidWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func handleSystemWillSleep(_ notification: Notification) {
        chargeManager.prepareForSleep()
    }

    @objc private func handleSystemDidWake(_ notification: Notification) {
        chargeManager.resumeFromSleep()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "juice" {
            if url.host == "settings" {
                let tabValue = URLComponents(
                    url: url,
                    resolvingAgainstBaseURL: false
                )?.queryItems?.first(where: { $0.name == "tab" })?.value
                let tab = tabValue.flatMap(SettingsTab.init(urlValue:)) ?? .general
                settingsWindowController.showSettings(tab: tab)
            } else if url.host == "dashboard" {
                statusBarManager.showDashboardWindow()
            } else {
                chargeManager.handleAutomationURL(url)
            }
        }
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        guard statusBarManager != nil else { return false }
        // 启动台 / Dock 图标是设置入口；独立仪表盘只保留给 juice://dashboard 与 --dashboard-window。
        settingsWindowController.showSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        chargeManager.configureHelperDisconnectPolicy()
        diagnosticCenter.stop()
        updateService.stop()
        batteryHistoryService.stop()
        peripheralBatteryService.stop()
        chargeManager.stop()
        batteryService.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}

/// Dock 图标与 ⌘Tab 跟随「是否存在可见的常规窗口」：菜单栏常驻时不占 Dock，
/// 打开设置页或独立仪表盘时临时切到 .regular，关闭后回到 .accessory。
@MainActor enum JuiceDockVisibility {
    static func sync(excluding closingWindow: NSWindow? = nil) {
        let hasVisibleWindow = NSApp.windows.contains { window in
            guard window !== closingWindow, window.isVisible else { return false }
            return window.styleMask.contains(.titled) && !(window is NSPanel)
        }
        NSApp.setActivationPolicy(hasVisibleWindow ? .regular : .accessory)
    }
}
