import Defaults
import SwiftUI

/// URL scheme commands shown on the Automation page; keep in sync with
/// README.md and ChargeManager.handleAutomationURL.
private struct ShortcutURL: Identifiable {
    let url: String
    let title: String
    let englishTitle: String

    var id: String { url }
}

private let shortcutURLs: [ShortcutURL] = [
    .init(
        url: "juice://set-limit?value=80",
        title: "设置充电上限", englishTitle: "Set Charge Limit"
    ),
    .init(
        url: "juice://top-up",
        title: "临时充至 100%", englishTitle: "Top Up to 100%"
    ),
    .init(
        url: "juice://calibrate",
        title: "开始电池校准", englishTitle: "Start Battery Calibration"
    ),
    .init(
        url: "juice://pause",
        title: "暂停充电", englishTitle: "Pause Charging"
    ),
    .init(
        url: "juice://discharge?value=70",
        title: "放电至指定电量", englishTitle: "Discharge to a Target Level"
    ),
    .init(
        url: "juice://resume",
        title: "恢复充电", englishTitle: "Resume Charging"
    ),
]

struct AutomationSettingsView: View {
    private let scheduleStore = ScheduleStore.shared
    @State private var showingNewTask = false

    var body: some View {
        JuiceSettingsPage {
            JuiceCard(
                "计划任务",
                subtitle: JuiceL10n.t(
                    "按设定时间自动调整上限、补电、校准、暂停、放电或恢复充电。",
                    "Automatically adjust the charge limit, top up, calibrate, pause, discharge, or resume charging at scheduled times."
                ),
                icon: "calendar.badge.clock",
                colors: JuiceTheme.automationColors,
                showDivider: !scheduleStore.tasks.isEmpty,
                headerAccessory: {
                    Button {
                        showingNewTask = true
                    } label: {
                        Label(JuiceL10n.t("添加计划任务"), systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(
                        JuiceActionButtonStyle(colors: JuiceTheme.automationColors)
                    )
                }
            ) {
                ForEach(Array(scheduleStore.tasks.enumerated()), id: \.element.id) {
                    index, task in
                        HStack(spacing: 12) {
                            JuiceIconBadge(
                                icon: task.action.icon,
                                colors: task.action.colors,
                                size: 26
                            )

                            VStack(alignment: .leading, spacing: 3) {
                                Text(task.summary)
                                    .font(.headline)
                                Text(
                                    "\(task.nextRun.formatted(.dateTime.locale(JuiceL10n.isEnglish ? Locale(identifier: "en_US") : Locale(identifier: "zh_CN")).month().day().hour().minute())) · \(task.repeatRule.title)"
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 8)

                            Toggle(
                                "",
                                isOn: Binding(
                                    get: { task.isActive },
                                    set: { scheduleStore.setActive($0, for: task) }
                                )
                            )
                            .labelsHidden()
                            .toggleStyle(JuiceCardToggleStyle(color: JuiceTheme.automationColors.first ?? JuiceTheme.amber))

                            Button {
                                scheduleStore.remove(task)
                            } label: {
                                Image(systemName: "trash.fill")
                                    .foregroundStyle(JuiceTheme.coral)
                            }
                            .buttonStyle(.borderless)
                            .help(JuiceL10n.t("删除任务"))
                        }
                        .padding(.vertical, 3)

                        if index < scheduleStore.tasks.count - 1 {
                            JuiceRowDivider()
                        }
                    }

            }

            JuiceCard(
                JuiceL10n.t("Apple 快捷指令", "Apple Shortcuts"),
                subtitle: JuiceL10n.t(
                    "在「快捷指令」中使用「打开 URL」操作，即可控制 Juice。",
                    "Use the Open URL action in Shortcuts to control Juice."
                ),
                icon: "terminal.fill",
                colors: JuiceTheme.dashboardColors,
                headerOutside: true,
                showsHeaderBadge: false
            ) {
                JuiceInsetPanel {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(shortcutURLs) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(item.url)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(.primary)
                                    .frame(width: 210, alignment: .leading)
                                Text(JuiceL10n.t(item.title, item.englishTitle))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingNewTask) {
            NewScheduleTaskView(isPresented: $showingNewTask)
        }
    }
}

private struct NewScheduleTaskView: View {
    @Default(.appLanguage) private var appLanguage
    @Binding var isPresented: Bool

    @State private var action: ScheduleActionKind = .setChargeLimit
    @State private var value = 80
    @State private var repeatRule: ScheduleRepeatRule = .never
    @State private var nextRun = Date().addingTimeInterval(3_600)
    @State private var runAtNextOpportunity = true

    var body: some View {
        ZStack {
            JuiceSettingsBackground()

            VStack(spacing: 18) {
                HStack(spacing: 12) {
                    JuiceIconBadge(
                        icon: "calendar.badge.plus",
                        colors: JuiceTheme.automationColors,
                        size: 26
                    )
                    // The sheet title sits outside any JuiceCard, so the
                    // badge would fall back to the translucent non-card style.
                    // The prototype draws it as a solid gradient — inject the
                    // card-color environment explicitly to match.
                    .environment(\.juiceCardColors, JuiceTheme.automationColors)
                    Text(JuiceL10n.t("添加计划任务"))
                        .font(.system(size: 15, weight: .bold))
                    Spacer()
                }

                JuiceCard(
                    "任务设置",
                    icon: "slider.horizontal.3",
                    colors: JuiceTheme.automationColors,
                    headerOutside: true,
                    showsHeaderBadge: false
                ) {
                    JuiceControlRow(
                        "执行动作",
                        icon: action.icon,
                        colors: action.colors,
                        badgeSize: 22,
                        legacyStyle: true
                    ) {
                        JuiceMenuPicker(
                            options: JuiceMenuOption<ScheduleActionKind>.options(for: \.title),
                            selection: $action
                        )
                    }

                    if action.usesValue {
                        JuiceRowDivider()
                        JuiceControlRow(
                            JuiceL10n.t(
                                action == .setChargeLimit ? "充电上限" : "放电目标"
                            ),
                            icon: "percent",
                            colors: JuiceTheme.chargingColors,
                            badgeSize: 22,
                            legacyStyle: true
                        ) {
                            HStack {
                                Slider(
                                    value: Binding(
                                        get: { Double(value) },
                                        set: { value = Int($0) }
                                    ),
                                    // The charge limit spans 20–100%, but
                                    // discharging to 100% is meaningless; the
                                    // discharge target stops at 80%.
                                    in: action == .setChargeLimit
                                        ? 20...100 : 20...80,
                                    step: 5
                                )
                                .frame(width: 150)
                                Text("\(value)%")
                                    .monospacedDigit()
                                    .frame(width: 42, alignment: .trailing)
                            }
                        }
                        .onChange(of: action) { _, newAction in
                            // Clamp when switching between the two value
                            // actions so the stored value stays in range.
                            if newAction == .dischargeTo {
                                value = min(value, 80)
                            }
                        }
                    }

                    JuiceRowDivider()
                    JuiceControlRow(
                        "首次执行",
                        icon: "clock.badge.fill",
                        colors: JuiceTheme.generalColors,
                        badgeSize: 22,
                        legacyStyle: true
                    ) {
                        DatePicker(
                            "",
                            selection: $nextRun,
                            // Past times would fire immediately under
                            // "run soon after a miss", so only future
                            // times are selectable.
                            in: Date()...
                        )
                        .labelsHidden()
                    }

                    JuiceRowDivider()
                    JuiceControlRow(
                        "重复",
                        icon: "repeat.circle.fill",
                        colors: JuiceTheme.dashboardColors,
                        badgeSize: 22,
                        legacyStyle: true
                    ) {
                        JuiceMenuPicker(
                            options: JuiceMenuOption<ScheduleRepeatRule>.options(for: \.title),
                            selection: $repeatRule
                        )
                    }

                    JuiceRowDivider()
                    JuiceSettingToggle(
                        "错过后尽快补做",
                        subtitle: "Mac 唤醒并运行 Juice 后执行。",
                        icon: "arrow.clockwise.circle.fill",
                        colors: JuiceTheme.automationColors,
                        badgeSize: 22,
                        legacyStyle: true,
                        isOn: $runAtNextOpportunity
                    )
                }

                HStack(spacing: 10) {
                    Spacer(minLength: 0)

                    Button(JuiceL10n.t("取消")) {
                        isPresented = false
                    }
                    .keyboardShortcut(.cancelAction)

                    Button {
                        ScheduleStore.shared.add(
                            ScheduleTask(
                                action: action,
                                value: value,
                                repeatRule: repeatRule,
                                nextRun: nextRun,
                                isActive: true,
                                runAtNextOpportunity: runAtNextOpportunity
                            )
                        )
                        isPresented = false
                    } label: {
                        Label(JuiceL10n.t("添加任务"), systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(JuiceActionButtonStyle(colors: JuiceTheme.automationColors))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .frame(width: 520, height: 450)
    }
}

