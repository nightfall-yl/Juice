import Defaults
import SwiftUI
import smc_power

struct PermissionsSettingsView: View {
    @Default(.disableSleepUntilChargeLimit) var disableSleepUntilChargeLimit
    @Default(.stopChargingWhenAppClosed) var stopChargingWhenAppClosed
    @Default(.stopChargingWhileSleeping) var stopChargingWhileSleeping

    private let capabilities: DeviceCapabilities

    init(capabilities: DeviceCapabilities) {
        self.capabilities = capabilities
    }

    var body: some View {
        JuiceSettingsPage {
            // 自「充电管理」页移入并更名（2026-11-12）；本页首卡，颜色与
            // 页标题（dashboard 紫，2026-11-27 由 advanced 靛改来）一致。
            // v2: this page has a single card, so the header is removed and
            // only the card body remains (headless).
            JuiceCard(
                "睡眠行为",
                icon: "moon.stars.fill",
                colors: JuiceTheme.dashboardColors,
                headless: true
            ) {
                JuiceSettingToggle(
                    "达到上限前阻止睡眠",
                    subtitle: "仅阻止因长时间无操作而自动睡眠，合盖仍会睡眠。",
                    icon: "moon.zzz.fill",
                    colors: JuiceTheme.dashboardColors,
                    isOn: $disableSleepUntilChargeLimit
                )
                .juiceGated(capabilities.chargingControl)

                JuiceRowDivider()
                JuiceSettingToggle(
                    "睡眠时暂停充电",
                    subtitle: "进入睡眠（含合盖）时暂停充电。",
                    icon: "bed.double.fill",
                    colors: [JuiceTheme.ocean, JuiceTheme.violet],
                    isOn: $stopChargingWhileSleeping
                )
                .juiceGated(capabilities.chargingControl)

                JuiceRowDivider()
                JuiceSettingToggle(
                    "退出 Juice 后保持充电控制",
                    subtitle: "退出后继续按当前充电策略管理，不恢复系统默认。",
                    icon: "door.left.hand.closed",
                    colors: [JuiceTheme.coral, JuiceTheme.amber],
                    isOn: $stopChargingWhenAppClosed
                )
                .juiceGated(capabilities.chargingControl)
            }
        }
    }
}
