import Defaults
import Foundation
import os.log

enum JuiceL10n {
    static var isEnglish: Bool {
        switch Defaults[.appLanguage] {
        case .simplifiedChinese:
            return false
        case .english:
            return true
        case .system:
            guard let preferredLanguage = Locale.preferredLanguages.first?
                .lowercased()
            else {
                return true
            }
            return !preferredLanguage.hasPrefix("zh")
        }
    }

    static func t(_ chinese: String) -> String {
        guard isEnglish else { return chinese }
        guard let translated = english[chinese] else {
            #if DEBUG
            Logger(subsystem: "com.juice.app", category: "JuiceL10n")
                .warning("Missing English translation: \(chinese, privacy: .public)")
            #endif
            return chinese
        }
        return translated
    }

    static func t(_ chinese: String, _ english: String) -> String {
        isEnglish ? english : chinese
    }

    static func controlError(_ text: String) -> String {
        if text.contains("FIRMWARE_ACCESS_DENIED") {
            return t(
                "系统固件拒绝充电控制权限。此限制不能通过重新安装后台服务解除，请导出诊断包以核查该机型与固件。",
                "System firmware denied charging-control access. Reinstalling the helper cannot remove this restriction. Export diagnostics for this model and firmware."
            )
        }
        if text.contains("Unsupported charging-control registers") {
            return t(
                "当前系统固件未提供可用的充电暂停接口。修复后台服务无法解除固件限制；请导出诊断包。Juice 不会用断开适配器代替暂停充电。",
                "This firmware exposes no supported pause-charging interface. Repairing the service cannot remove firmware restrictions. Export diagnostics; Juice will not substitute adapter disconnection."
            )
        }
        if text.contains("后台控制服务未连接")
            || text.contains("Background control service is not connected")
        {
            return t(
                "后台控制服务未连接。请重新授权后台控制服务后重试。",
                "The background control service is not connected. Re-authorize the control service and try again."
            )
        }
        if text.contains("充电暂停命令未生效")
            || text.contains("pause charging command did not take effect")
        {
            return t(
                "充电暂停命令未生效。请重新授权后台控制服务后重试。",
                "The pause charging command did not take effect. Re-authorize the control service and try again."
            )
        }
        if text.contains("适配器控制未生效")
            || text.contains("Adapter control did not take effect")
        {
            return t(
                "适配器控制未生效。请重新授权后台控制服务后重试。",
                "Adapter control did not take effect. Re-authorize the control service and try again."
            )
        }
        if text.contains("SMC") {
            return t(
                "SMC 已接受暂停设置，但系统仍报告电池正在充电。请重新授权后台控制服务后重试。",
                "SMC accepted the pause setting, but the system still reports charging. Re-authorize the control service and try again."
            )
        }
        return text
    }

    private static let english: [String: String] = [
        "中文": "Chinese",
        "跟随系统": "System",
        "语言": "Language",
        "语言与外观": "Language & Appearance",
        "切换菜单栏和设置界面的显示语言。": "Follow macOS or choose the language used in the menu bar and settings.",
        "通用": "General",
        "充电管理": "Charging",
        "睡眠管理": "Sleep Management",
        "自动化": "Automation",
        "诊断": "Diagnostics",
        "关于": "About",
        "软件更新": "Software Update",
        "从 Juice 官方 GitHub 发行版安全获取更新。": "Securely get updates from the official Juice GitHub Releases.",
        "自动检查更新": "Automatically Check for Updates",
        "启动后检查，并每隔六小时检查一次正式发行版。": "Check after launch and every six hours for stable releases.",
        "启动后检查，并每隔六小时检查一次正式发行版": "Check after launch and every six hours for stable releases",
        "电池养护控制台": "Battery Care Console",
        "设置页面": "Settings Page",
        "外观": "Appearance",
        "外观模式": "Appearance Mode",
        "选择浅色、深色，或跟随系统。": "Choose light, dark, or match the system.",
        "自动": "Auto",
        "浅色": "Light",
        "深色": "Dark",
        "界面材质由 macOS 决定，文字对比度始终优先": "macOS supplies the material; text contrast always comes first",
        "始终使用不透明背景": "Always Use an Opaque Background",
        "系统「降低透明度」开启时，无论此开关状态如何，都会强制使用不透明背景。": "When the system Reduce Transparency setting is on, an opaque background is used regardless of this switch.",
        "启动": "Startup",
        "让电池保护在登录后自动开始工作。": "Start battery protection automatically after you sign in.",
        "登录时启动": "Launch at Login",
        "登录时启动 Juice": "Launch Juice at Login",
        "访问仪表盘": "Dashboard Access",
        "随时打开完整仪表盘，无需依赖菜单栏图标。": "Open the full dashboard anytime without relying on the menu bar icon.",
        "打开独立仪表盘": "Open Standalone Dashboard",
        "菜单栏": "Menu Bar",
        "菜单栏实时读数": "Live Menu Bar Readout",
        "在电量、功率或两者同时显示之间切换。": "Show battery level, power, or both.",
        "菜单栏显示内容": "Menu Bar Content",
        "实时电量": "Battery Level",
        "实时功率": "Live Power",
        "电量与功率": "Battery & Power",
        "电量百分比": "Battery Percentage",
        "不显示": "Hidden",
        "图标旁": "Next to Icon",
        "使用颜色显示电池状态": "Use Color for Battery State",
        "充电、接通电源、低电量使用不同颜色。": "Use different colors for charging, plugged in, and low battery.",
        "选择仪表盘顶部显示的系统与电池时间信息。": "Choose the system and battery readouts shown at the top of the dashboard.",
        "电源来源": "Power Source",
        "电池工作模式": "Battery Mode",
        "电池健康": "Battery Health",
        "健康度": "Health",
        "规格": "Specs",
        "查看电池老化、使用次数和当前温度。": "View battery aging, cycle count, and current temperature.",
        "循环数": "Cycles",
        "电池健康度": "Battery Health",
        "面板模块": "Panel Modules",
        "选择仪表盘中显示的功能卡片。": "Choose which cards appear on the dashboard.",
        "当前容量": "Current Capacity",
        "估算满充": "Estimated Full",
        "设计容量": "Design Capacity",
        "正在积累容量历史…": "Building capacity history…",
        "每日记录 · 今天开始": "Daily tracking · Starts today",
        "充电器规格": "Charger Specifications",
        "温度": "Temp",
        "显示电池与电源适配器的电压、电流和功率。": "Show battery and power adapter voltage, current, and power.",
        "电池功率数据": "Battery Power Data",
        "适配器功率数据": "Adapter Power Data",
        "功率桑基图": "Power Sankey",
        "用立体流向图展示电源、电池和电脑之间的能量分配。": "Visualize energy distribution between the adapter, battery, and Mac.",
        "显示功率分配图": "Show Power Flow Diagram",
        "计划任务": "Scheduled Tasks",
        "按设定时间自动调整上限、补电、校准、暂停、放电或恢复充电。错过的任务可在 Mac 唤醒后补做。": "Automatically adjust the limit, top up, calibrate, pause, discharge, or resume charging on schedule. Missed tasks can run after your Mac wakes.",
        "删除任务": "Delete Task",
        "添加计划任务": "Add Scheduled Task",
        "选择动作、执行时间和重复规则": "Choose an action, time, and repeat rule",
        "任务设置": "Task Settings",
        "执行动作": "Action",
        "充电上限": "Charge Limit",
        "放电目标": "Discharge Target",
        "首次执行": "First Run",
        "重复": "Repeat",
        "错过后尽快补做": "Run Soon After a Miss",
        "Mac 唤醒并运行 Juice 后执行。": "Run after the Mac wakes and Juice is active.",
        "取消": "Cancel",
        "添加任务": "Add Task",
        "设置充电上限": "Set Charge Limit",
        "开始电池校准": "Start Battery Calibration",
        "临时充至 100%": "Top Up to 100%",
        "暂停充电": "Pause Charging",
        "放电至": "Discharge To",
        "仅一次": "Once",
        "每天": "Daily",
        "工作日": "Weekdays",
        "每周": "Weekly",
        "每两周": "Every Two Weeks",
        "每月": "Monthly",
        "使用硬件电量百分比": "Use Hardware Battery Percentage",
        "直接读取电池管理系统的原始数值，而不是 macOS 校准后的显示值。": "Read the raw battery management value instead of the macOS-calibrated percentage.",
        "硬件电量通常会与菜单栏中的 macOS 电量相差几个百分点。切换后，所有充电策略都将使用所选读数。": "The hardware value may differ from the macOS menu bar by a few points. All charging strategies use the selected reading.",
        "导出诊断包": "Export Diagnostics",
        "包含最近的崩溃报告": "Include Recent Crash Reports",
        "最多收集最近七天内的 5 份 Juice 报告，并自动脱敏。": "Collect up to five Juice reports from the last seven days and redact them automatically.",
        "包含耗电 App 名称": "Include Energy App Names",
        "默认关闭；开启后仅记录导出时的 App 名称与活动估算。": "Off by default; when enabled, includes app names and activity estimates at export time.",
        "导出内容预览": "Export Preview",
        "Juice 统一日志（最近 1 小时或本次记录）": "Juice unified logs (last hour or current recording)",
        "软件、macOS、机型与后台服务状态": "App, macOS, Mac model, and helper status",
        "电池、适配器及充电控制快照": "Battery, adapter, and charging-control snapshot",
        "用户名、路径、网络地址、序列号自动脱敏": "User names, paths, network addresses, and serial numbers are redacted",
        "在访达中显示": "Show in Finder",
        "诊断信息始终由用户决定是否生成和发送。": "You always decide whether diagnostic information is generated or shared.",
        "诊断与导出": "Diagnostics & Export",
        "可选 CLI": "Optional CLI",
        "高级用户可以从终端查看状态或触发操作，CLI 不会常驻后台。": "Advanced users can inspect status or trigger actions from Terminal. The CLI never stays resident.",
        "复制 CLI 完整路径": "Copy Full CLI Path",
        "为 Apple 芯片 MacBook 打造的独立电池养护工具": "An independent battery care utility for Apple silicon MacBooks",
        "电池养护 · 充电管理 · 实时监测": "Battery Care · Charging Control · Live Monitoring",
        "法律与开源": "Legal & Open Source",
        "开源许可与安全声明。": "Open-source licensing and safety notices.",
        "安全说明": "Safety",
        "底层控制始终以设备能力检测和明确授权为前提。": "Low-level control always requires capability checks and explicit authorization.",
        "Juice 会调整底层电池充电控制。设备不支持某项能力时，软件会自动退回只读监测模式。你可以随时关闭“启用充电管理”，恢复系统默认充电状态。": "Juice adjusts low-level battery charging controls. If a capability is unavailable, it falls back to read-only monitoring. Turn off Manage Charging at any time to restore the system default.",
        "开放源代码": "Open Source",
        "许可文本和第三方声明均随应用一同提供。": "License text and third-party notices are included with the app.",
        "Juice 派生自 Aidente，引入 battery-time-menubar 的 BatteryGlyph 菜单栏电池绘制；底层基于 GPL-3.0 开源项目 Stasis，另使用 SMCKit 与 Defaults。": "Juice is forked from Aidente and incorporates the BatteryGlyph menu-bar battery rendering from battery-time-menubar; its foundation is the GPL-3.0 Stasis project, with SMCKit and Defaults.",
        "查看开源许可证": "View Open-Source Licenses",
        "只读监测": "Read-Only Monitoring",
        "正在充电": "Charging",
        "充电已暂停": "Charging Paused",
        "巡航中": "Sailing",
        "高温保护": "Heat Protection",
        "睡眠保护": "Sleep Protection",
        "充电控制未生效": "Charging Control Inactive",
        "电池": "Battery",
        "电压与电流": "Voltage & Current",
        "电源适配器": "Power Adapter",
        "电池与电源适配器": "Battery & Power Adapter",
        "未在充电": "Not Charging",
        "正在估算…": "Estimating…",
        "已接通电源（未充电）": "Plugged In (Not Charging)",
        "正在使用电池": "On Battery",
        "未知": "Unknown",
        "电源已连接": "Power Connected",
        "实时功率分流": "Live Power Flow",
        "高能耗应用": "High-Energy App",
        "按处理器活动实时估算": "Estimated live from processor activity",
        "正在采样当前应用活动…": "Sampling current app activity…",
        "当前没有检测到明显耗电的前台应用": "No significant foreground app activity detected",
        "捷径": "Shortcuts",
        "当前已暂停，点击恢复管理。": "Currently paused; click to resume management.",
        "保持适配器供电，停止电池充入。": "Keep adapter power while stopping battery charging.",
        "放电至充电上限": "Discharge to Charge Limit",
        "恢复正常模式": "Restore Full Performance",
        "低电量模式已临时关闭，接通电源自动恢复。": "Low Power Mode is temporarily off and will be restored on AC power.",
        "电池供电且系统低电量模式开启时可用。": "Available on battery power while Low Power Mode is on.",
        "电池供电时关闭低电量模式，接通电源自动恢复。": "Turn off Low Power Mode on battery; restores automatically on AC power.",
        "执行完整充放电校准流程。": "Run a complete charge and discharge calibration.",
        "自动保护": "Automatic Protection",
        "高温": "Heat",
        "阻止睡眠": "Prevent Sleep",
        "电池巡航": "Battery Sailing",
        "电池详情": "Battery Details",
        "充电设置": "Charging Settings",
        "实时电池养护": "Live Battery Care",
        "上限": "Limit",
        "适配器": "Adapter",
        "电池充入": "Battery Input",
        "系统使用": "System Use",
        "电池输出": "Battery Output",
        "开启": "On",
        "关闭": "Off",
        "开": "On",
        "关": "Off",
        "管理充电": "Manage Charging",
        "启用充电管理": "Enable Charging Management",
        "限制最高充电量，减少电池长期处于满电状态的时间。": "Limit the maximum charge to reduce time spent at full battery.",
        "需要在系统设置中批准 Juice 后台控制服务": "Approve the Juice background control service in System Settings",
        "重新检查授权": "Check Authorization Again",
        "请前往“系统设置 → 通用 → 登录项与扩展”批准 Juice，然后返回这里重新检查。": "Open System Settings → General → Login Items & Extensions, approve Juice, then return here and check again.",
        "当前正从安装磁盘映像运行，后台控制服务无法可靠启动。请退出 Juice，将应用拖入“应用程序”文件夹后重新打开。": "Juice is running from a disk image, so its background service cannot start reliably. Quit the app, drag it to Applications, and reopen it.",
        "当前设备不支持充电管理；Juice 将继续提供只读电池监测。": "This device does not support charging control; Juice will continue in read-only monitoring mode.",
        "达到上限后暂停充电": "Pause charging at the limit",
        "恢复充电": "Resume Charging",
        "自动放电": "Automatic Discharge",
        "启用自动放电": "Enable Automatic Discharge",
        "电量超过充电上限时自动放电，降至上限后恢复适配器供电。": "Discharge automatically when above the charge limit, then restore adapter power once back at the limit.",
        "当前设备不支持适配器控制。": "This device does not support adapter control.",
        "睡眠行为": "Sleep Behavior",
        "决定 Mac 睡眠以及 Juice 未运行时如何保持充电状态。": "Choose charging behavior while the Mac sleeps or Juice is not running.",
        "达到上限前阻止睡眠": "Prevent Sleep Until Charge Limit",
        "睡眠时暂停充电": "Pause Charging During Sleep",
        "退出 Juice 后保持充电控制": "Keep Charging Control After Quitting",
        "适合快速用户切换或临时退出应用": "Useful for fast user switching or temporarily quitting the app",
        "仅阻止因长时间无操作而自动睡眠，合盖仍会睡眠。": "Only prevents idle auto-sleep; closing the lid still sleeps.",
        "进入睡眠（含合盖）时暂停充电。": "Pauses charging when the Mac sleeps (including closing the lid).",
        "退出后继续按当前充电策略管理，不恢复系统默认。": "Keep applying the current charging policy after Juice quits instead of restoring the system default.",
        "电池校准": "Battery Calibration",
        "电池校准未启动": "Battery Calibration Is Off",
        "充至 100% → 放电 → 再充满 → 满电保持 → 恢复原上限。": "Charge to 100% → discharge → recharge → hold full → restore the original limit.",
        "满电保持时间": "Full-Charge Hold Time",
        "巡航模式": "Sailing Mode",
        "允许电量在上限附近自然浮动，减少频繁微量补电。": "Let battery level float near the limit to reduce frequent top-ups.",
        "启用巡航模式": "Enable Sailing Mode",
        "启用电池巡航": "Enable Battery Sailing",
        "低于上限多少时恢复充电": "Resume Charging Below Limit By",
        "恢复充电电量": "Resume Charging Level",
        "温度超过阈值时暂停充电，并通过约五分钟的延迟避免频繁切换。": "Pause charging above the temperature threshold, using a roughly five-minute delay to avoid rapid switching.",
        "启用高温保护": "Enable Heat Protection",
        "温度上限": "Temperature Limit",
        "MagSafe 指示灯": "MagSafe LED",
        "在受支持机型上用颜色显示充电、暂停和保护状态。": "Show charging, pause, and protection states with colors on supported models.",
        "由 Juice 控制指示灯": "Let Juice Control the LED",
        "高温保护时的灯光": "LED During Heat Protection",
        "绿色": "Green",
        "橙色": "Orange",
        "橙色慢闪": "Slow Blinking Orange",
        "橙色快闪": "Fast Blinking Orange",
        "当前设备不支持 MagSafe 指示灯控制。": "This device does not support MagSafe LED control.",
        "无法启用充电控制服务": "Unable to Enable Charging Control",
        "好": "OK",
        "设置…": "Settings…",
        "退出 Juice": "Quit Juice",
        "设置": "Settings",
        "退出": "Quit",
        "Juice 状态": "Juice Status",
        "剩余时间": "Time Remaining",
        "电池模式": "Battery Mode",
        "电池功率": "Battery Power",
        "适配器功率": "Adapter Power",
        "电池仪表盘": "Battery Dashboard",
        // 系统权限
        "系统权限": "System Permissions",
        "蓝牙": "Bluetooth",
        "读取已连接蓝牙配件的剩余电量。": "Reads the battery level of connected Bluetooth accessories.",
        "管理员授权": "Administrator Access",
        "安装或更新充电控制后台服务时由 macOS 管理员弹窗授予。": "Granted through the macOS administrator dialog when installing or updating the charging control service.",
        "已授权": "Authorized",
        "未授权": "Not Authorized",
        "点击前往设置": "Click to open Settings",
    ]
}
