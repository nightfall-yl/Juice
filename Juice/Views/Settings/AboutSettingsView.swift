import AppKit
import Defaults
import SwiftUI

struct AboutSettingsView: View {
    @Default(.automaticallyCheckForUpdates) private var automaticallyCheckForUpdates

    let updateService: UpdateService

    /// Legal documents are read from the project's own GitHub repository so
    /// the text always matches the published source, not a bundled snapshot.
    private static let licenseURL = URL(
        string: "https://github.com/nightfall-yl/Juice/blob/main/LICENSE"
    )!
    private static let thirdPartyNoticesURL = URL(
        string: "https://github.com/nightfall-yl/Juice/blob/main/THIRD_PARTY_NOTICES.md"
    )!

    @State private var updateSheetTrigger: UpdateSheetTrigger?
    @State private var didCheckInitialPhase = false

    /// Read from the running bundle so the row always shows the real version.
    private var versionText: String {
        let build = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "—"
        return "v\(updateService.currentVersion) (Build \(build))"
    }

    /// One sheet carries the whole flow: checking, no update, new release,
    /// download / verify / install, completion and failure. The settings card
    /// itself never grows a status row.
    private static func shouldPresentUpdateSheet(
        for phase: JuiceUpdatePhase
    ) -> Bool {
        if case .idle = phase { return false }
        return true
    }

    /// States reached before this page existed (launch install result, or an
    /// automatic check that found a release) are replayed once on appear. A
    /// stale "up to date" result must not pop up every time the tab opens.
    /// Only a release discovered while this page was not open is replayed once
    /// on appear. Failures are deliberately excluded: a failed check is shown
    /// only at the moment it happens (sheet open, or a check the user started);
    /// replaying it on every tab visit turned one error into a nag. A stale
    /// install result is consumed silently — a completed update is surfaced by
    /// the new build's own state, not by a popup.
    private static func shouldPresentOnAppear(
        for phase: JuiceUpdatePhase
    ) -> Bool {
        if case .available = phase { return true }
        return false
    }

    /// While the sheet is open the trigger stays non-nil, so phase changes
    /// update its content live instead of re-presenting the window.
    private func presentUpdateSheet(for phase: JuiceUpdatePhase) {
        guard updateSheetTrigger == nil,
            Self.shouldPresentUpdateSheet(for: phase) else { return }
        updateSheetTrigger = UpdateSheetTrigger()
    }

    private struct UpdateSheetTrigger: Identifiable {
        let id = UUID()
    }

    var body: some View {
        JuiceSettingsPage {
            JuiceCard(
                "软件更新",
                icon: "arrow.triangle.2.circlepath.circle.fill",
                colors: JuiceTheme.permissionColors,
                headerOutside: true,
                showsHeaderBadge: false
            ) {
                JuiceControlRow(
                    JuiceL10n.t("当前版本", "Current Version"),
                    subtitle: versionText,
                    icon: "number.circle.fill",
                    colors: JuiceTheme.permissionColors
                ) {
                    Button {
                        updateService.performPrimaryAction()
                    } label: {
                        Label(
                            updateService.primaryActionTitle,
                            systemImage: updateService.availableRelease == nil
                                ? "arrow.clockwise"
                                : "arrow.down.app.fill"
                        )
                    }
                    .buttonStyle(
                        JuiceActionButtonStyle(colors: JuiceTheme.permissionColors)
                    )
                    .disabled(updateService.isBusy)
                }

                JuiceRowDivider()

                JuiceSettingToggle(
                    "自动检查更新",
                    subtitle: JuiceL10n.t(
                        "启动后检查，并每隔六小时检查一次正式发行版。",
                        "Check at launch and every six hours for official releases."
                    ),
                    subtitleLink: JuiceCardSubtitleLink(
                        phrase: "发行版",
                        englishPhrase: "Releases",
                        url: UpdateService.releasesPageURL
                    ),
                    icon: "clock.arrow.2.circlepath",
                    colors: JuiceTheme.permissionColors,
                    isOn: $automaticallyCheckForUpdates
                )
            }

            JuiceCard(
                "法律与开源",
                icon: "shield",
                colors: JuiceTheme.generalColors,
                headerOutside: true,
                showsHeaderBadge: false
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    legalBlock(
                        title: JuiceL10n.t("安全说明"),
                        body: JuiceL10n.t(
                            "Juice 会调整底层电池充电控制。设备不支持某项能力时，软件会自动退回只读监测模式。你可以随时关闭“启用充电管理”，恢复系统默认充电状态。"
                        )
                    )

                    JuiceRowDivider()

                    legalBlock(
                        title: JuiceL10n.t("开放源代码"),
                        body: JuiceL10n.t(
                            "Juice 派生自 Aidente，引入 battery-time-menubar 的 BatteryGlyph 菜单栏电池绘制；底层基于 GPL-3.0 开源项目 Stasis，另使用 SMCKit 与 Defaults。"
                        )
                    )

                    HStack(spacing: 10) {
                        Button {
                            NSWorkspace.shared.open(Self.licenseURL)
                        } label: {
                            Label(
                                JuiceL10n.t("查看开源许可证"),
                                systemImage: "doc.text.fill"
                            )
                        }
                        .buttonStyle(
                            JuiceActionButtonStyle(colors: JuiceTheme.generalColors)
                        )

                        Button {
                            NSWorkspace.shared.open(Self.thirdPartyNoticesURL)
                        } label: {
                            Label(
                                JuiceL10n.t("查看第三方声明", "View Third-Party Notices"),
                                systemImage: "doc.plaintext.fill"
                            )
                        }
                        .buttonStyle(
                            JuiceActionButtonStyle(colors: JuiceTheme.generalColors)
                        )
                    }
                    .padding(.top, 4)
                }
            }
        }
        .onAppear {
            guard !didCheckInitialPhase else { return }
            didCheckInitialPhase = true
            let phase = updateService.phase
            // Consume a stale install result without replaying it: the sheet
            // no longer announces a completed update on every tab visit.
            if case .installed = phase {
                updateService.acknowledgeInstallResult()
                return
            }
            guard Self.shouldPresentOnAppear(for: phase) else { return }
            presentUpdateSheet(for: phase)
        }
        .onChange(of: automaticallyCheckForUpdates) { _, _ in
            updateService.automaticCheckPreferenceChanged()
        }
        .onChange(of: updateService.phase) { _, newPhase in
            if case .installing = newPhase {
                // The app is handing off to the external updater and will call
                // NSApplication.terminate. A presented sheet keeps a modal
                // session alive that blocks termination, so dismiss it first.
                updateSheetTrigger = nil
            } else {
                presentUpdateSheet(for: newPhase)
            }
        }
        .sheet(item: $updateSheetTrigger, onDismiss: {
            // The "Update Complete" result is a one-shot toast: consume it
            // whatever way the sheet closes, or it would replay on every
            // return to this tab (installed never resets itself — the app
            // has already handed off to the external updater).
            if case .installed = updateService.phase {
                updateService.acknowledgeInstallResult()
            }
        }) { _ in
            UpdateProgressSheet(updateService: updateService)
        }
    }

    private func legalBlock(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
            Text(body)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Every update state lives in one sheet. It reads `UpdateService.phase` live,
/// so a check result replaces "checking" without re-presenting the window.
/// The panel shows only the current state: title, one line of detail and
/// (for results) a version capsule. The badge lives only in the sheet header;
/// there is no header row, stage list, progress bar or status notice.
private struct UpdateProgressSheet: View {
    @Environment(\.dismiss) private var dismiss

    let updateService: UpdateService

    private var tint: Color {
        JuiceTheme.permissionColors.first ?? JuiceTheme.ocean
    }

    private var phase: JuiceUpdatePhase { updateService.phase }

    private var versionBadge: String? {
        switch phase {
        case .upToDate: "v\(updateService.currentVersion)"
        case .available(let release): "v\(release.version)"
        default: nil
        }
    }

    private enum SheetAction {
        case available(String)
        case failed
        case done
        case background
        case cancellable
    }

    private var action: SheetAction {
        switch phase {
        case .available(let release): .available(release.version)
        case .failed: .failed
        case .upToDate, .installed: .done
        case .downloading, .preparing: .cancellable
        case .installing: .background
        default: .background
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                JuiceIconBadge(
                    icon: "arrow.triangle.2.circlepath.circle.fill",
                    colors: JuiceTheme.permissionColors,
                    size: 26
                )
                // Sheet title badge sits outside a card; inject the card color
                // pair so it draws the same solid 90%-saturated gradient.
                .environment(\.juiceCardColors, JuiceTheme.permissionColors)
                Text(JuiceL10n.t("软件更新", "Software Update"))
                    .font(.system(size: 15, weight: .bold))
            }

            JuiceInsetPanel {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(updateService.statusTitle)
                            .font(.system(size: 13.5, weight: .semibold))
                        Text(updateService.statusDetail)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if let versionBadge {
                        Text(versionBadge)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(tint.opacity(0.12)))
                    }
                }
                .padding(5)
            }

            HStack(spacing: 10) {
                Spacer(minLength: 0)
                actionButtons
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    @ViewBuilder
    private var actionButtons: some View {
        switch action {
        case .available(let version):
            secondaryButton(
                JuiceL10n.t("跳过这个版本", "Skip This Version")
            ) {
                dismiss()
                updateService.skipVersion(version)
            }

            Button {
                updateService.installAvailableUpdate()
            } label: {
                Label(
                    JuiceL10n.t("立即更新", "Update Now"),
                    systemImage: "arrow.down.app.fill"
                )
            }
            .buttonStyle(
                JuiceActionButtonStyle(colors: JuiceTheme.permissionColors)
            )

        case .failed:
            secondaryButton(JuiceL10n.t("关闭", "Close")) {
                dismiss()
            }

            Button {
                dismiss()
                updateService.checkForUpdates()
            } label: {
                Label(
                    JuiceL10n.t("重试", "Retry"),
                    systemImage: "arrow.clockwise"
                )
            }
            .buttonStyle(
                JuiceActionButtonStyle(colors: JuiceTheme.permissionColors)
            )

        case .done:
            Button {
                dismiss()
            } label: {
                Label(
                    JuiceL10n.t("完成", "Done"),
                    systemImage: "checkmark"
                )
            }
            .buttonStyle(
                JuiceActionButtonStyle(colors: JuiceTheme.permissionColors)
            )

        case .cancellable:
            secondaryButton(
                JuiceL10n.t("取消更新", "Cancel Update")
            ) {
                dismiss()
                updateService.cancelInstall()
            }

            Button {
                dismiss()
            } label: {
                Label(
                    JuiceL10n.t("后台继续", "Continue in Background"),
                    systemImage: "arrow.right"
                )
            }
            .buttonStyle(
                JuiceActionButtonStyle(colors: JuiceTheme.permissionColors)
            )

        case .background:
            Button {
                dismiss()
            } label: {
                Label(
                    JuiceL10n.t("后台继续", "Continue in Background"),
                    systemImage: "arrow.right"
                )
            }
            .buttonStyle(
                JuiceActionButtonStyle(colors: JuiceTheme.permissionColors)
            )
        }
    }

    private func secondaryButton(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }
}
