import Foundation

@objc public protocol JuiceReaderProtocol {
    func readBatteryMetrics(
        reply: @escaping @Sendable (Double, Double, Double) -> Void
    )
    func readAdapterMetrics(
        reply: @escaping @Sendable (Double, Double, Double) -> Void
    )
    func getCapabilities(
        reply: @escaping @Sendable (Bool, Bool, Bool, Bool) -> Void
    )
}

@objc public protocol JuiceControlProtocol {
    func applyPowerPolicy(charging: Bool, adapter: Bool, managed: Bool,
                          stopWhileSleeping: Bool, resetOnDisconnect: Bool,
                          persistAcrossReboot: Bool,
                          chargeCeiling: Int, rechargeBelow: Int,
                          reply: @escaping @Sendable (Bool, String?) -> Void)
    /// Called once by the daemon when launchd starts it at boot with
    /// `--restore-on-boot`. Applies the last persisted policy before any GUI
    /// client connects; the app re-applies its current policy after login.
    func restorePersistedPolicy(
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
    func ping(
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
    func manageBatteryCharging(
        enabled: Bool,
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
    func manageExternalPower(
        enabled: Bool,
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
    func manageMagsafeLED(
        target: UInt8,
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
    /// Writes the battery power source's `lowpowermode` pmset key
    /// (`pmset -b`). Used by the dashboard「恢复正常模式」shortcut: off while
    /// on battery, restored to the saved value when the adapter attaches.
    func setLowPowerMode(
        enabled: Bool,
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
    func setResetOnDisconnect(_ enabled: Bool)
    /// Announces a self-update so the daemon can re-pin the client manifest
    /// after the updater swaps /Applications (new ad-hoc build → new cdhash),
    /// sparing the user a re-authorization. Only honored over an already-pinned
    /// connection; the replacement bundle is re-validated before any write.
    func schedulePinRefresh(
        expectedVersion: String,
        reply: @escaping @Sendable (Bool, String?) -> Void
    )
}
