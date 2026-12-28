import AppKit
import CoreBluetooth
import SwiftUI

/// 实时列出 Juice 实际申请的系统授权状态（不展示未申请的权限与 macOS 扩展）。
struct SystemPermissionsSettingsView: View {
    private let helperManager = ChargingHelperManager.shared
    @State private var bluetoothAuthorized = CBManager.authorization == .allowedAlways

    /// 跳到充电管理页完成管理员授权（安装 / 更新特权后台服务）。
    let onOpenCharging: () -> Void

    var body: some View {
        JuiceSettingsPage {
            JuiceCard(
                "系统权限",
                icon: "hand.raised.app.fill",
                colors: JuiceTheme.permissionColors,
                headerOutside: true,
                showsHeaderBadge: false
            ) {
                PermissionStatusRow(
                    title: "管理员授权",
                    icon: "shield.fill",
                    subtitle: "安装或更新充电控制后台服务时由 macOS 管理员弹窗授予。",
                    granted: helperManager.isInstalled,
                    grantedLabel: "已授权",
                    deniedLabel: "未授权",
                    action: helperManager.isInstalled ? nil : onOpenCharging
                )

                JuiceRowDivider()

                PermissionStatusRow(
                    title: "蓝牙",
                    icon: "bluetooth",
                    subtitle: "读取已连接蓝牙配件的剩余电量。",
                    granted: bluetoothAuthorized,
                    grantedLabel: "已授权",
                    deniedLabel: "未授权",
                    action: bluetoothAuthorized ? nil : Self.openBluetoothPrivacy
                )
            }
        }
        .onAppear { refresh() }
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSApplication.didBecomeActiveNotification
            )
        ) { _ in refresh() }
    }

    private func refresh() {
        bluetoothAuthorized = CBManager.authorization == .allowedAlways
        helperManager.refreshStatus()
    }

    private static func openBluetoothPrivacy() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")
        else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct PermissionStatusRow: View {
    let title: String
    let icon: String
    let subtitle: String
    let granted: Bool
    let grantedLabel: String
    let deniedLabel: String
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            // 与 HTML 原型一致：左侧为卡色渐变实底白图标，授权状态只由右侧胶囊表达。
            JuiceIconBadge(
                icon: icon,
                colors: JuiceTheme.permissionColors,
                size: 26
            )
            .frame(width: 26, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2) {
                Text(JuiceL10n.t(title))
                    .font(.system(size: 13, weight: .medium))
                Text(JuiceL10n.t(subtitle))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            let label = JuiceL10n.t(granted ? grantedLabel : deniedLabel)
            if let action {
                Button(action: action) {
                    statusPill(label)
                }
                .buttonStyle(.plain)
                .help(JuiceL10n.t("点击前往设置", "Click to open Settings"))
            } else {
                statusPill(label)
            }
        }
        .padding(.vertical, 2)
    }

    private func statusPill(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(granted ? JuiceTheme.jadeInk : JuiceTheme.coralInk)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(granted ? JuiceTheme.jade.opacity(0.16) : JuiceTheme.coral.opacity(0.14))
            )
    }
}
