# 更新日志

记录 Juice 的变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，使用中文。

项目当前 bundle 版本为 **1.0.2 / Build 2**（`BuildSupport/Info.plist`、`BuildSupport/ReaderInfo.plist`、`Juice.xcodeproj/project.pbxproj` 六个构建配置与 `AGENTS.md` 已同步）。1.0.0 是 Juice 品牌下的首个正式发行版，由原 0.6.1.7 改名并大幅升级 UI 后重置版本号而来，于 2026-12-14 发行于 `nightfall-yl/Juice`；历史 0.6.1.x 发行记录保留在下方各区块。带版本号的发行说明见 `BuildSupport/release-notes-*.md`。

## [1.0.2]

### 新增

**启动入口与 Dock**

- **Dock 图标与 ⌘Tab 随窗口动态显示**：默认保持 `.accessory`（菜单栏常驻、不占 Dock、不进 ⌘Tab），打开设置页或独立仪表盘时切到 `.regular` 显示 Dock 图标，关闭后切回 `.accessory`；由 `JuiceDockVisibility.sync(excluding:)` 统一维护。

### 变更

**设置页与界面**

- **启动台 / Dock 图标打开设置页**：`applicationShouldHandleReopen` 由弹出独立仪表盘改为打开设置页（默认「通用」tab）；设置页「访问仪表盘」卡动作按钮由「打开仪表盘」改为「打开独立仪表盘」（`Open Standalone Dashboard`），独立仪表盘仅保留 `juice://dashboard` 与 `--dashboard-window` 显式入口。

**授权与后台服务**

- **压缩重新授权后的「授权完成」延迟**：安装脚本 install 模式不再 bootstrap boot-restore（开机仍由 launchd 按 `RunAtLoad` 拉起），去掉固定 `sleep 1` 改为 0.1s 有界轮询确认 daemon running；`ChargingHelperManager.ping()` 瞬时失败重试间隔 800ms→200ms，保留阻塞 ping 作为授权成功的握手。

### 修复

**授权与后台服务**

- **管理员授权被拒绝或失败后关闭「启用充电管理」**：`revokeUserAuthorization()` 统一在启动重新授权、仪表盘一键修复与设置页手动开启三条失败路径回滚 `Defaults[.manageCharging]`；`refreshStatus()` 增加 `.requiresApproval` 中间态（偏好开启但服务未授权），使设置页开关 50% 变淡、诊断状态准确，不再出现「未授权却显示已开启」。

## [1.0.1]

### 新增

**设置页与界面**

- **「系统权限」tab**：设置页由 6 项增至 7 项，新增「系统权限」（System Permissions，`checkmark.shield.fill`，`advancedColors`）单卡页，实时列出 Juice 实际申请的两项系统授权——管理员授权（充电控制后台服务是否已安装）与蓝牙（`CBManager.authorization`），按状态显示「已授权 / 未授权」胶囊；未授权时点击胶囊可分别切到「充电管理」页安装后台服务或打开系统蓝牙隐私设置。页面在显示与 App 激活时刷新，不主动弹权限窗；行徽章沿用卡色渐变实底白图标，授权状态只由胶囊表达。

### 变更

**设置页与界面**

- **「登录时启动 Juice」改为 headless 单开关行**：与「访问仪表盘」同款，去掉卡头与副标题，保留徽章（`power.circle.fill`）+ 主标题 + 开关，沿用 `automationColors`。
- **主副标题对齐实际行为**：通用「访问仪表盘」副标题改为「随时打开完整仪表盘，无需依赖菜单栏图标。」；充电管理「启用充电管理」副标题改为「限制最高充电量，减少电池长期处于满电状态的时间。」、「启用自动放电」改为「电量超过充电上限时自动放电，降至上限后恢复适配器供电。」；睡眠行为「退出 Juice 后保持暂停」改名「退出 Juice 后保持充电控制」，副标题改为「退出后继续按当前充电策略管理，不恢复系统默认。」；诊断「诊断记录未启动」副标题改为「未记录时不会增加高频采样或后台负担。」。全项目活跃副标题（设置页、仪表盘捷径行、计划任务弹窗）中英统一以句号结尾，Swift 源码、`JuiceL10n.swift` 与 HTML 原型三处同步。

**图标**

- **自绘蓝牙符文 ᛒ**：本机 SF Symbols 无 `bluetooth` 符号，新增 `JuiceBluetoothGlyph` / `JuiceBadgeIcon` 作为徽章图标统一入口，符文路径与 HTML 原型一致；系统权限页蓝牙行与仪表盘外设卡蓝牙不可用提示改用自绘符文，替换原先的信号格 / 空白图标。

### 修复

**菜单栏电池**

- **菜单栏图标跟随各屏菜单栏外观**：状态栏图标的 ink 由绘制前采样单一 appearance 烤成静态白/黑，改为 `NSColor(name:dynamicProvider:)` 动态色，在每块屏幕实际绘制时按该屏菜单栏深浅解析（深色底白、浅色底保留原近黑 `calibratedWhite: 0.11`），与上游 `battery-time-menubar` 做法一致。原先充电绿 / 插电鼓胀黄 / 低电量红 / 低电量模式黄这些非 template 状态的 ink 被烤死、两屏同色且不随菜单栏变化，现在连彩色状态也逐屏适配：跟随菜单栏背景自动切白/黑、不随 App 亮暗设置、主屏与拓展屏各自独立。同步删除 `StatusBarManager` 的 `buttonAppearance` 属性；系统 `effectiveAppearance` 变化时不再重绘图标（动态 ink 无需重烤，也避开全屏 reveal 时的震荡），该监听只保留已打开容器的外观同步。
- **「使用颜色显示电池状态」开关完整生效**：此前该开关仅门控低电量红，充电绿、插电鼓胀与低电量模式黄仍无条件绘制，与文案不符；现全部彩色状态统一受开关门控，关闭时状态栏图标回归纯单色 template。默认开启不变。

## [1.0.0]-2026-12-14

### 变更

**设置页与界面**

- **移除商标声明**：新名称与 AlDente 显著不同、且与 AppHouseKitchen 无关联，设置页「关于 → 法律与开源」卡中的「商标声明」文字块及对应分隔线删除，本地化字典清理相关键；`README.md` / `README_en.md` / `THIRD_PARTY_NOTICES.md` 中的商标与隶属关系声明、`Info.plist` 版权字段的「与 AppHouseKitchen 无隶属关系」以及设置页原型中的对应文本同步删除。同卡「开放源代码」文案定稿为强调 fork 来源 Aidente 与 battery-time-menubar（后者提供 BatteryGlyph 菜单栏电池绘制），并保留 Stasis / SMCKit / Defaults 署名。法律许可正文（`LICENSE` / `LICENSE-MPL-2.0`）不动。

**产品改名**

- **品牌全量更名为 Juice**：产品显示名、bundle id（`com.juice.app` 及 reader / control / updater / automation URL scheme）、Swift 模块与所有类型前缀、可执行与资源文件名、daemon 服务标签与安装目录、签名身份（环境变量改 `JUICE_SIGN*`，自签名证书名改 `Juice Self-Signed`）、Xcode 工程 / scheme、构建产物与发行资产前缀、文档与原型全部由旧名改为 Juice。仓库 GitHub URL 由 `nightfall-yl/Aidente` 改名为 `nightfall-yl/Juice`（GitHub Rename，保留历史与 star）；更新器 releases / latest API、下载 URL、官方下载白名单、连接中状态文案与「关于」页法律文档链接全部同步指向新仓库，旧 6.x Release 与 tag 已清理。身份（bundle id / 服务标签 / 签名证书）改变意味着已装旧版需重新授权后台服务并重授 TCC 权限，用户偏好 key 随 bundle id 一并切换、旧设置回到默认值。
- **版本号重置为 1.0.0**：品牌与 UI 已彻底重构，按全新软件处理，版本号由派生的 0.6.1.7 重置为 1.0.0（Build 1），`BuildSupport/Info.plist`、`BuildSupport/ReaderInfo.plist`、`Juice.xcodeproj/project.pbxproj` 六处构建配置与 `AGENTS.md` 同步。GitHub Release `1.0.0`（tag `1.0.0`）发布于 `nightfall-yl/Juice`；因版本号回退，已装 6.x 的版本比较判定为旧、不会收到应用内更新提示，需手动安装一次 1.0.0，此后 1.0.x 起的升级链恢复正常。

**应用图标（Juice）**

- **应用图标改用 Juice 方案**：`BuildSupport/generate_icon.swift` 去掉横穿电池的橙色闪电及其暖色光晕，改为菜单栏充电态 Volta 的 App-icon 形象——85% 三段渐变绿电芯 + 深色（底板同色 #0c0d16）`^ ^` 眼与圆嘴 + 分层黄吸管喝水，命名为 Juice。五官与吸管按 `BatteryGlyph.swift` 源码常量以单一比例映射到 App-icon 画布（不手工目测摆位）：两眼向嘴的对称线收拢 10%、相对眼嘴中点各上移 / 下移 19.5pt，嘴落在两眼对称线上；吸管本体 systemYellow #FFCC00 + 深琥珀外框 + 浅奶油芯 + 闪电琥珀液柱 #FFA614、三道深琥珀防滑纹，收窄 16px 并把脚点上提 26px，仍保留「从画外取水」的喝水姿态。电池组定型：框厚 4.5 单位（内缩 37.8 → 29.25pt）、端子宽按同比例变细、外框 R108 / 内腔 R80 / 电芯 R66、白色描边恢复 0.34。由该脚本重新生成 `BuildSupport/Juice.icns`（1024 master → 标准 10 档 iconset → iconutil）与 `BuildSupport/SettingsBadge.png`（batteryScale 0.86），`build_app.sh` 把它们照常拷进 bundle。菜单栏图标、设置页配色与仪表盘均不受影响。

### 新增

**菜单栏电池**

- **状态栏图标改用 Battery Time 的 BatteryGlyph 实绘**：菜单栏图标（百分比 + 电池本体）改由 `Juice/BatteryGlyph.swift` 直接绘制，替换原 Juice 自绘 SwiftUI 视图与配套的 1x/2x 位图快照、像素级 alpha 抠洞管线。BatteryGlyph 以 drawing-handler `NSImage` 输出，AppKit 按每块菜单栏自身 DPI 渲染，副屏仍保持原生清晰度；镂空由绘图时的 alpha 通道直接生成。百分比用完整菜单栏字号（13pt，原项目为 −2pt），不显示右侧时间文字与估算时钟。电池本体几何取 `k=17/18`（原项目 17/13，逐级缩小至最终值）、本体框线固定 1pt（原为 1.2+（k−1）×0.5），正极头与本体外缘留 0.8pt 间隔（宽度同步留出避免裁切），端子外端上下角圆弧内收（收缩系数 0.35，苹果菜单栏端子造型），电芯圆角 1.8×k（原为 1.3×k，与外框圆角 3.2×k 的差异缩小），百分比字号不随电池缩放。常态返回模板图按各菜单栏外观实时着色（墨色按菜单栏深浅取纯白 / 近黑的不透明静态色，避免动态 `labelColor` 在离屏绘图里 alpha 不足、把电芯涂成灰色）；低电量（≤20%，受「电量状态着色」开关控制）为红色、低电量模式为金色、充电为绿色填充、插电未充电为鼓胀打盹态，这些状态保留颜色。充电态接入 Volta 吸管喝水动画：`StatusBarManager` 以 30fps 逐帧把 0..<1 相位喂给 `BatteryGlyph.image(sip:)`，驱动电量沿吸管爬升/回落、吞咽与液面搅拌（周期 7.9s，与原项目一致）；仅在充电且系统未开启「减弱动态效果」时跑表，停止充电或开启减弱动态效果即停表并回到静态满吸管姿态，空闲菜单栏无逐帧开销。读数样式与百分比位置设置继续生效：旧「图标内」保存值回退为图标旁显示。悬浮提示保留「电量 + 系统功率」；菜单栏功率读数与悬浮提示的数值在数字与单位间加英文空格（`12.34 W`，命令行预览工具 `StatusIconPreview` 同步）。许可：MPL-2.0，© 2026 Nicholas Smith，见 `THIRD_PARTY_NOTICES.md` 与 `LICENSE-MPL-2.0`。

**仪表盘**

- **「外设」卡**：仪表盘新增第 7 张可编辑卡（默认位于「规格」之后），以横向列表展示 Mac 已连接蓝牙配件的剩余电量——每行「图标 + 设备名 + 百分比 + 电量条」，按 macOS 规则着色（≥21% 绿 / ≤20% 橙 / ≤10% 红），读不到显示空壳与「—」；卡头徽章用 `powerplug` 插头表达「外接设备」，副标题「N 台在线」与「规格」卡供电来源行一致采用 11pt medium / secondary；电量条保留 1.4pt 外壳描边与 1.6pt 内边距，满电时仍有可见内框和右侧正极头，与原型一致。设备行徽章沿用「捷径」动作行的彩色语言：按设备类型固定主题色（键盘 ocean / 鼠标 violet / 耳机 jade / 遥控 amber / 其它 coral），30×30、8pt 圆角、14% 底色，图标按主题取可读前景，不与电量条三档色混用；卡片外层仍是 12pt 左右 / 13pt 上下内边距，标题到内容间距 10pt，设备行高 44pt 与「捷径」动作行节奏一致，行间保持 0pt 以保留连续分隔线；末行自带 7pt 行内下方留白，卡片底部内边距单独收到 6pt，使最后一台设备到卡片底边仍为 13pt，与「捷径」电池校准项一致。Mac 本体电量仍由 hero 卡承担，本卡只列外设，避免重复。卡片默认开启，显隐与排序走长按编辑态的 dock，不新增设置页开关；对应 `showPeripheralBattery` key 与卡片顺序默认值，已保存自定义顺序的用户由 `resolvedOrder` 自动在标准位置插入新卡。
- **只读外设电量数据源** `PeripheralBatteryService`：① 系统蓝牙（AirPods / Beats / 蓝牙键鼠）——`system_profiler SPBluetoothDataType -json` 解析 `device_batteryLevelMain`（普通键鼠）与 `device_batteryLevelLeft / Right / Case`（AirPods），按 `device_minorType` 区分设备类型，随面板打开 / 事件触发读取；② macOS 配件电源注册表——`pmset -g accps` 读取系统蓝牙菜单同一份 accessory power-source 读数，补上 `system_profiler` 没有电量键、也不暴露 GATT Battery Service 的蓝牙 HID 配件（如罗技 MX Anywhere 3），同名设备只刷新百分比与时间戳、不覆盖更具体路径的设备类型与身份；③ 标准 BLE 配件——CoreBluetooth GATT Battery Service `0x180F / 2A19`，连接 / 断开事件 + 通知订阅，仅在用户已授权蓝牙时创建 `CBCentralManager`、不主动弹权限窗。刷新完全事件驱动：IOKit 电源项变化、IOBluetooth 连接 / 断开、仪表盘打开与睡眠唤醒都会重读三路快照；仪表盘可见期间（popover 或独立仪表盘窗口）另跑 2 秒低频检查，兜住 macOS 蓝牙断开通知不可靠导致设备卡片不消失的情况，全部隐藏即停，后台不做定时轮询。连接事件后用实时 `IOBluetoothDevice` 补注册断开通知，并对 `pmset -g accps` 做 0.5 / 2 / 5 / 10 秒短时重试，补 macOS 配件电源注册表晚于连接通知更新（实测约 11 秒）的窗口；新事件会递增 generation 让旧重试失效。设备存在性以当前快照为准：断线或退出配件电源注册表即移除，重新出现后自动加回；离线设备（如 `system_profiler` 的 `device_not_connected` 条目及其缓存的上次电量）整行不显示，与 macOS 系统界面一致，全部离线时卡片只剩卡头「0 台在线」；BLE 每次事件 / 打开面板重查已连接设备并清理旧缓存，无历史读数不写 0%；三路数据按同名设备去重。`build_app.sh` 主 app 链接 `-framework CoreBluetooth`，`Info.plist` 补 `NSBluetoothAlwaysUsageDescription`（声明只读电量、不写设备、不收集位置）。极端依赖厂商私有 HID++ / HID 日志且未进入配件电源注册表的设备仍读不到，2.4G 接收器未纳入；少数第三方 HID 不保证每次电量变化都发 IOKit 电源通知，按独立问题处理。

**充电控制**

- **充电策略持久化与开机恢复**：针对「关机再开机后充电控制失效」——SMC 控制键冷启动复位、daemon 按需启动、策略仅在 daemon 内存，登录前无人下发控制。`JuiceControlProtocol.applyPowerPolicy` 新增 `persistAcrossReboot` 参数：仅在用户关闭「关闭应用时停止充电管理」（即希望控制持续持有，`resetOnDisconnect=false`）时，daemon 在 SMC 写入成功后把策略快照（版本 + charging / adapter / managed / stopWhileSleeping / 充电上限 / 恢复阈值，不含运行时 `sleeping`）以 JSON 写入 root 偏好域 `com.juice.app.control` 的 `persistedPowerPolicy` 键并 `synchronize()`，失败写入不留存、开关反向时下一次下发即清除，卸载或断连复位时同样清除快照，避免重装后套用旧策略。新增独立 LaunchDaemon `com.juice.app.control.local.bootrestore`（`RunAtLoad=true`、无 MachServices / KeepAlive），开机调用 `JuiceControl --restore-on-boot`：校验版本 / 数值范围后一次性 apply 快照即退出（成功返回 0、失败或超时返回 1，便于 launchd 与 `launchctl print` 观察），不注册 XPC listener；原 MachService daemon 仍保持 `RunAtLoad=false` 按需启动，App 登录后重新下发当前策略（幂等）。该入口需 root，非 root 退出 77。安装 / 卸载脚本同步管理新 plist（含主 daemon 识别时排除 boot 项、回滚与卸载清理），`installedMatchesCurrentApp()` 也校验 boot plist 存在——**已装旧版需重新授权一次**才会装上开机恢复服务；未持久化策略时开机恢复直接跳过，行为不变。
- **冷启动控制状态误报修复**：针对开机后充电 hero 卡偶发显示「充电控制未生效 / 点击修复」——根因是 daemon 按需启动 + SMC probe 期间，App 启动瞬间的 XPC 连接中断（`NSCocoaErrorDomain` 4099「未能与帮助应用程序通信」）或超时被当成一次性失败固化。启动时的断开策略配置与健康检查一并延后 2 秒执行，避开 daemon 尚未就绪的建连竞争；`ChargingHelperManager.ping()` 对超时与这类瞬时通信错误各做一次短间隔重试（重试前丢弃失效连接），重试成功即不记录失败状态，而 daemon 返回的真实业务错误（`commandFailed`）不重试、不被掩盖。两条防线配合，冷启动实测不再误报。
- **可选自签名证书签名**：新增 `BuildSupport/setup-signing.sh`，每台构建机运行一次即可用 openssl 生成一张仅用于代码签名的自签名证书（RSA 2048 / 10 年 / `codeSigning` EKU / CA:false）并导入钥匙串，私钥不出本机、需自行导出 `.p12` 备份。`build_app.sh` 的签名身份优先级为：显式 `JUICE_SIGNING_IDENTITY`（Developer ID，严格校验无回退）> 钥匙串中的 `Juice Self-Signed`（可用 `JUICE_SIGN_IDENTITY` 改名）> 警告后退回 ad-hoc。自签名证书的签名规则是「bundle 标识 + 证书指纹」，跨版本不变，使蓝牙等 TCC 授权在升级后得以保留，无需 Apple Developer 账号也不做公证；退回 ad-hoc 时权限仍会随更新重置。release gate 在自签名下改校验签名身份而非 Developer ID 专属 OID。XPC 身份校验、`client.plist` cdhash pin 与更新时 pin refresh 均不改动。自签名包过不了 Gatekeeper，首次打开仍需「Open Anyway」或移除 quarantine。**从 ad-hoc 旧版升级**：签名身份变化使 macOS 视为新 App，需重新授权一次后台服务并重授蓝牙等 TCC 权限；这是最后一次——此后签名身份锚定证书指纹，跨版本升级不再重授。

## [0.6.1.7]-2026-11-20

### 变更

**代码优化**

- **清理菜单时代遗留死代码**：删除 `MenuViewModel` 中 7 个只写不读属性（`batteryPercentageText` / `timeRemainingText` / `uptimeText` / `batteryModeText` / `topEnergyApps` / `hasEnergyUsageSample` / `manageChargingEnabled`）及随之失去用途的系统运行时间刷新链（`updateUptimeText` / `startUptimeTimer` / `stopUptimeTimer` / `formatTimeRemaining`、`uptimeTask` 与配套生命周期代码），连带删除仅被 `uptimeText` 使用的 `SystemService.bootTimestamp()` 及整个 `SystemService.swift`；删除零引用历史协议 `HelperProtocol.swift` / `ChargingHelperProtocol.swift`（真协议在 `Shared/XPCProtocols.swift`）及 `Package.swift`、`Juice.xcodeproj` 中对应引用；删除 `SMCBattery.firmwarePercentage()` 整数版（实际调用方均用 `firmwarePercentageExact()` 保留小数）；移除 `JuiceControlProtocol` 中无人通过 XPC 调用的 `resetToDefaults()` 协议声明及其 `ChargingHelper` 包装实现（`resetOnQueue()` 因断连恢复路径仍在使用而保留），`restoreDefaults` 仅移除协议声明、保留实现供卸载恢复直调；遗留的本地化资源 `Juice/L10n/Localizable.xcstrings`（运行时纯靠 `JuiceL10n.t()` 字典，构建与 pbxproj 均不引用）归档至 `Archive/`。行为无变化，充电回归与编译不受影响。

**设置页与界面**

- **「电量数字位置」改名并收敛选项**：通用 → 菜单栏卡内该项改名为「电量百分比」（Battery Percentage），Picker 选项由「不显示 / 图标旁 / 图标内」收敛为「不显示 / 图标旁」，移除「图标内」档；`JuiceL10n` 词条与 `html/settings-prototype.html` 同步。此前已保存为「图标内」的配置仍按原值渲染，只是不再出现在选项中。
- **删除「仪表盘」设置 tab**：`SettingsTab.dashboard` 与 `DashboardSettingsView.swift` 一并移除，设置页由 7 项缩为 通用 / 充电管理 / 睡眠行为 / 自动化 / 诊断 / 关于 6 项；删除孤立词条「仪表盘」。原「访问仪表盘」卡改挂到通用页末尾。
- **6 个 tab 与首卡配色重排**：充电管理改为 `chargingColors` 绿、睡眠行为改用 `dashboardColors` 紫，通用蓝 / 自动化橙 / 诊断橙红 / 关于蓝紫不变；各页首卡与 tab 同色——充电管理首卡绿、睡眠行为首卡紫；「电池巡航」卡徽章改用 `generalColors` 蓝（原 `permissionColors`）。原型同步。
- **设置页专用徽章**：侧栏 App 徽章不再复用 `Juice.icns`（其外圈玻璃高光缩到 34pt 后在四角形成白边），改用独立资源 `BuildSupport/SettingsBadge.png`——`build_app.sh` 复制进 bundle，`SettingsView.swift` 经 `Bundle.main.url(forResource:)` 加载，资源缺失时回退 App 图标。新徽章去掉玻璃外圈与内发光，深色底板满幅 34pt，电池组（本体 / 电量 / 电极 / 闪电）以中心缩至 80%，小尺寸下四角干净、电池不再撑满底板。

**充电管理与授权**

- **更新成功提示改为自适应轮询**：更新后的版本启动时不再固定等待（原 0.7s 启动缓冲 + 2s 等 pin + 2×1s 确认 ≈ 3s），改为 300ms 启动缓冲 + 300ms 间隔自适应轮询 daemon 重 pin，pin 一收敛立即弹「更新成功」——弹窗时间从固定 ≈3s 降到 ≈2s，且跟随 daemon 实际节奏、不再有固定延迟感。轮询总窗口保持 ≥4.2s 不压缩，慢机器上 daemon 重 pin 超窗仍只会等待而非误弹重授权；非更新启动路径不受影响。
- **暂停充电保持验证增加宽限期**：从充电中切回限充保持（如上限从 88% 拖回 80%）时，验证机制对固件的停充滞后给出约 32 秒宽限——前 4 个采样（8 秒/次）不计入「连续仍在充电」的失败判定，宽限期后行为不变（连续 3 次异常才报）。此前固件停充滞后超过约 24 秒时会短暂误报「充电控制未生效（已请求暂停，但电池仍持续充电）」，横幅随后自行消失；真实故障的检出仅延后约 32 秒。
- **重新授权提示文案精简**：中文标题「需要重新授权后台控制服务」→「重新授权后台控制服务」，英文 `Background Control Service Needs Re-authorization` → `Re-authorize Background Control Service`；更新分支标题「Juice 已更新至 X，需要重新授权一次」→「Juice 已更新至 X，需重新授权」。中英正文同步压缩为「主程序改变，后台控制服务登记身份不匹配，充电管理不可用。点击「立即重新授权」即可恢复。」/ `The app changed, so the helper's registered identity no longer matches and charging control is unavailable. Click Re-authorize Now to restore it.`

**仪表盘**

- **卡片更名、下线与默认顺序**：① 「能量分流」→「功率桑基图」（/ Power Sankey），0.6.1.6 的「电池健康」状态卡→「规格」（/ Specs），「容量与寿命趋势」→「电池健康」（卡内标题与编辑栏卡名同步，旧词条删除），「快捷养护」→「捷径」（/ Shortcuts），编辑栏卡名与本地化词典同步；② 「自动保护」卡下线——三个开关设置页已有、低频切换，popover 面板误触成本高，显示开关与 `showAutomaticProtection` key、卡内视图与 `ProtectionPill` 组件一并移除，已保存的自定义顺序中的 `automaticProtection` 标识自动忽略；③ 默认顺序为 hero、规格、功率桑基图、高能耗应用、电池健康、捷径，已保存自定义顺序的用户不受影响（resolve 机制按保存顺序显示，缺失卡按 canonical 位置插入）。
- **hero 卡**：① 顶部 header 取消，常态状态标题并入卡内（heroTint 17pt bold），信息源与异常横幅统一为 `operationStatusTitle`，原 `batteryModeText` 与状态行信息源不一致的问题对齐；「系统运行时间」「电池剩余时间」两行、`showUptime` / `showTimeTillDischarge` 开关及对应词典词条一并删除，对应独立设置卡随「仪表盘」tab 移除。② 设置 / 退出两按钮悬浮右上角（半透明小圆钮、hover 提亮），刷新按钮删除（面板已每秒轮询 SMC、高功耗 App 每 4 秒采样），标题行固定 20pt 与按钮中心同落 y=24，右侧 2pt 竖光条删除。③ 一键修复不再切换「修复中…」中间态，标题恒为「充电控制未生效 / 点击修复充电控制」，`isRepairing` 状态删除。④ 状态行仅在异常或临时动作生效中显示，常态隐藏，状态语义由卡内标题行承担；底部「达到 X% 后自动暂停充电」状态点与滑杆下方提示行删除；滑杆手柄左侧新增巡航下限虚线（上限 − 电池巡航浮动值），仅适配器供电且开启巡航时显示、随拖动实时移动、不参与手势。⑤ 徽章 39 → 34pt（图标 21 → 18pt、圆角 11 → 10pt），电量与上限百分比 22/20 → 18pt bold rounded，无障碍标签与可调节动作保留。
- **规格卡**：① 三格读数标签改名——电池健康 → 健康度（Health）、循环次数 → 循环数（Cycles）、电池温度 → 温度（Temp），词典 key 同步；② 上半新增供电来源单行：适配器供电 = 适配器名 + 适配器 V@A，电池供电 = 「电池供电」+ 电池 V@A，V@A 居右与来源名同行，横线分隔；供电来源与电压电流显示位分别由 `showPowerSourceTitle` / `showPowerElectricalSubtitle` 控制，本卡关闭时一并隐藏；③ 来源名与 V@A 均为 11pt medium 次要色、基线对齐等宽数字，横线上下留白均衡，三格数值与竖分隔线加垂直呼吸、标签单行限制；本卡水平内边距 13 → 15pt，分隔横线负向延伸全宽贴边；卡内上半横线与三格间竖线均与内容同宽、不贴卡边。
- **功率桑基图**：卡内标题/副标题删除，只保留图形；流管由旧细线改为粗渐变流管，三层绘制——① 无色底管常驻；② 彩色三色渐变常驻为信息层（起/中/终三色，透明度 .32/.3/.28，中间色去除浑浊过渡）；③ 白色光带（柔光底 + 亮芯两层）从左框外平移到右框外为动效层，扫描 2.5s + 出框停顿 1.5s = 周期 4s。动效由 display-link 驱动的 `TimelineView(.animation)` 按屏幕刷新率渲染（约 60fps，替代原 0.1s 定时刷新卡顿），循环间隔内光带出框时跳过绘制；光带透明度分主题——暗色柔光峰值 .069 / 亮芯 .172，亮色 .144 / .36；系统「减弱动态效果」时只保留彩色信息层与底管。流管四角与节点内侧相接处 5pt 圆角（外侧自由角贝塞尔近似圆弧、相接角直角；节点内侧 5pt、外侧 16pt），节点全高 120pt，右侧上下节点按功率贡献比例分配高度、间隔 20pt；节点徽章显示整数、流管内保留两位小数且字号对齐节点徽章（11pt semibold 等宽数字），仅适配器分流态显示节点功率。
- **高能耗应用**：① 由三行榜单精简为单一高功耗 App——删除卡片标题、采样说明、序号与榜单，只显示一个经阈值筛选的 App（图标 + 名称 + CPU 百分比 + 进度条，进度按 100% 单核心刻度，不按榜首归一导致恒满格）；判定 `%cpu >= 25%` 且至少为第二名 1.5 倍、连续 2 次采样（约 8 秒）达标才显示，低于 12% 连续 3 次才撤下，中间保持当前 App 防抖；无达标项显示「当前无高功耗应用」（13pt semibold、居中占位），原始快照与诊断输出不变。② 修复中文应用名乱码：`ps` 不再强制 `LC_ALL=C`（该 locale 会把非 ASCII 路径 `cat -v` 转义成 `M-fM^JM^V…`），改用 `en_US.UTF-8` 原样输出 UTF-8 路径，并给路径兜底增加磁盘存在性校验，杜绝拼错路径生成幽灵条目。
- **电池健康卡**：卡内标题与编辑栏卡名同步，旧词条删除；容量 / 寿命趋势图与范围选择不变。
- **捷径卡**：① 卡头移除状态文字（与 hero 同源、避免重复）；② 「放电至充电上限」捷径下线，与设置页「启用自动放电」重合，底层放电机制保留，自动化任务的「放电至指定电量」不受影响；③ 新增「恢复正常模式」捷径：电池供电且系统低电量模式开启时可用，一键经 root 助手 `pmset -b lowpowermode 0` 临时关闭，接通电源自动恢复用户原设置，hero 横幅（speedometer 图标）按 可用 / 不可用原因 / 生效中 三态联动，失败走「充电控制未生效」横幅；**需升级安装后台助手（新增 XPC `setLowPowerMode`）**，助手在动作期间退出时低电量模式保持关闭至下次接通电源。
- **面板与交互（全局）**：① 面板宽度 360pt，卡片左右距面板边缘 11pt（卡片区、编辑态 dock 行、编辑栏统一），卡片内文字距左右边距统一 12pt（新增 `DashboardLayout.cardTextInset` 收口，hero 左右 12pt / 垂直 14pt，普通卡默认 13pt，规格卡原 15pt 归入该常量），hero 卡圆角 16 → 14pt（渐变填充、状态色描边与阴影不变，桑基图保留卡片背景）；卡片区上下边距 12pt，底部间隔带热区 12pt，「长按进入编辑模式。」提示高 10pt、锚定面板底边 1pt（上下各余 1pt），hover 显隐、编辑态让位给编辑栏。② 编辑态高度动画由单一 `FooterProgressDriver`（120Hz Timer、0.18s easeInOutQuad）逐帧驱动 footer、总高度与 AppKit resize，替代 SwiftUI 插值与 AppKit 一次性 resize 不同步导致的位移/弹跳；面板原子顶部锚定 `setFrame`，常态 18pt footer hover 条取消；编辑栏挂载与可见性绑定动画进度，进入渐显、退出渐隐。③ 独立仪表盘与设置页共存：按 `DashboardPresentationSource` 区分呈现来源——从独立仪表盘点齿轮只收起菜单栏面板与预览窗口、保留独立窗口；从菜单栏面板 / 预览窗口点则照旧关闭独立窗口；`togglePopover` 的「点菜单栏先关独立窗口」逻辑不变。「访问仪表盘」卡最终在通用页末尾，`juice://dashboard` 与 `applicationShouldHandleReopen` 保留；另清理两条零引用历史词条。

**应用图标**

- **最外圈玻璃边缘**：圆角底板采用外圈高光渐变描边 + 模糊内发光，无额外硬细线；主体、配色、比例不变。按 macOS 标准将主体置于 824×824 居中框（四边 100pt、主体占比约 80.5%），`BuildSupport/Juice.icns` 重新生成 10 档，bundle 内图标与源文件一致。

## [0.6.1.6]-2026-11-18

### 变更

**设置页窗口**

- **左右分栏尺寸对齐系统设置**：左栏 214pt、分隔线 1pt、右栏自适应；窗口总宽 720pt 锁死、不可横向拉伸，高度默认 475pt、可在 475–960pt 间纵向拉伸。宽度由 `minSize` / `maxSize` 同宽钳制、高度由 SwiftUI frame 范围约束，autosave 换用新 key 避免恢复旧尺寸。
- **通用页卡片重组**：①「语言」「外观」两张 headless 单行卡合并为「语言与外观」一张卡（卡头外置、只有标题、无徽章，两行 + 分隔线）；②「菜单栏」提前到第二张、「登录时启动」移到末尾，卡序定稿 语言与外观 → 菜单栏 → 登录时启动；③「登录时启动」配色改 amber/gold（`automationColors`）；④「MagSafe 指示灯」卡从通用页移入充电管理页（电池校准之后），相关 `@Default` key 与能力门控（`hasMagSafe` / `magsafeLEDControl`）随迁，与 `settings-prototype_v2.html` 同步；⑤指示灯卡加入 `manageCharging` 门控家族——LED 是充电状态机的可视化外设（写入与限充走同一 root helper），充电管理关闭时与电池校准 / 巡航 / 高温保护同族整卡隐藏。
- **卡片内容留白**：卡头外置 / headless 卡片的 content 上下各补 7pt，首末行距卡片边约 15pt；Inset 块间距统一交给卡片 `VStack` spacing，不再单独叠加 margin。卡片间距 16、行徽章槽 26。
- **窗口框架几何微调**：交通灯中心 32 → 30pt（titlebar 透明 accessory 64 → 60pt），侧栏主徽章 34px +「Juice」18pt bold 中心线 83 → 77pt（header padding.top 60 → 54，交通灯下方 51 → 47pt）；右栏页头槽 64 → 60pt、横线距标题中心 32 → 30pt，与 `settings-prototype_v2.html` 同步。
- **深色模式窗口光圈**：设置窗口最外层叠加 1pt 圆角描边（白色 20% 透明度，`RoundedRectangle.cornerRadius 12` 内描边），跟随窗口 12pt 圆角贴合边缘、不参与点击；仅深色模式显示，浅色保持系统自带边缘高光不变。窗口圆角 14 → 12pt、设置卡片圆角 15 → 12pt（`JuiceTheme` 收敛为 `JuiceCard.cardCornerRadius` 单一常量），与原型 12px 对齐。

**设置页卡片与控件**

- **卡片结构统一**：`JuiceCard` 新增 `headerOutside` / `headless`，徽章统一为 34 / 26 / 22 三档；含设置项或 Inset 的卡片卡头外置并去徽章、去掉分隔线，只有卡头无设置项的卡片保留内嵌卡头与徽章；语言 / 外观 / 访问仪表盘改为 headless 设置项行。卡头标题 14pt、设置项标签 13pt。
- **菜单选择器统一**：新增 `JuiceMenuPicker` / `JuiceMenuOption`，语言、外观、菜单栏读数、电量数字位置、高温灯光、执行动作、重复等改用同一套单击弹出列表；Swift 用 `Button + popover` 自绘，文字与对号用系统色、对号在左，右侧双箭头紧跟当前值，按钮宽度随内容自适应。
- **弹窗**：软件更新与添加计划任务弹窗宽度统一 520pt，添加计划任务高度 450pt；标题徽章 26、标题 15pt、无副标题，添加任务的取消 / 添加按钮右对齐、执行动作与重复用统一菜单；软件更新弹窗去掉卡内徽章，GitHub 发行版链接移到「自动检查更新」副标题。

**充电管理与授权**

- **术语改名**：「巡航模式」卡片及「启用巡航模式」开关改名为「电池巡航」/「启用电池巡航」（英文 Battery Sailing / Enable Battery Sailing）；中文映射写入 `JuiceL10n`。
- **文案精简**：启用充电管理副标题改为「首次启用需管理员授权安装后台服务」；「设置充电上限」不再单独显示副标题，说明与实时状态合并为一个状态提示框，两行分别为「达到上限后由适配器供电；巡航使用巡航范围。」和「正在以 X% 上限管理充电；电池巡航已开启 / 当前关闭。」；重新授权与授权失败提示中的「无需开发者账号」中英双语全部移除。删除只读「恢复充电电量」设置项。
- **hero 一键修复补通知**：`attemptQuickRepair()` 修复成功 / 失败各弹 NSAlert，文案与更新触发的重新授权路径一致（此前仅成功重连、失败写日志，无任何用户提示）。

**默认行为与用语**

- 默认外观改深色；睡眠三开关默认改为 开 / 关 / 开；「启动」→「登录时启动」，睡眠管理导航 →「睡眠行为」；计划任务副标题精简并补英文；移除多处重复副标题。

**代码优化**

- **移除旧 NSMenu 实现整条死链**：`MenuBuilder.swift`（433 行）、`MenuViews.swift`、`PowerSankeyView.swift` 全部零外部引用，整体删除；连带删除只被它们读取的 7 个 `showBattery*` / `showPowerSource` 等默认 key（`DefaultsKeys.swift`）、`MenuBarReadoutStyle.icon`，以及 `MenuViewModel` 的 `powerSourceText` / `externalInputText` / `internalInputText` / `adapterSpecificationText` 四个只写不读属性与 `formatAdapterSpecification` / `formatSpecification` 两个 helper——每次 SMC 刷新不再格式化这四条无人读取的字符串。同时删除其它零引用项：`UpdateService` 的 `statusIcon` / `statusColor` 计算属性，`JuiceTheme` 的 `graphite` / `panel` 颜色常量与 `JuiceChromeBar` 视图。
- **删除零引用模块与死字段**：`ControlServiceRefreshPolicy`（daemon 早已内联同等迁移逻辑，仅剩测试引用）连同 `ChargingRegressionTests` 中对应的 4 条检查一并移除（充电回归 138 → 134 项，全部通过）；`JuiceUpdateRelease` 的 `name` / `notes` / `pageURL` 三个只写不读字段随三处构造点移除。`GitHubReleaseResponse` 等 API 解码模型保持完整不动。
- **修复英文界面卡标题漏翻译**：「登录时启动」「菜单栏」「语言与外观」三张卡的英文词条缺失（卡标题以变量传入组件、词典查找发生在内部，改标题时词典易漏），补入 `JuiceL10n`；同时 DEBUG 构建中 `t()` 未命中词典时打 os_log 警告，后续漏词条可当场发现。
- **DateFormatter 缓存**：`MenuViewModel` 的历史记录起始日期、`BatteryCapacityChartView` 的图表横轴日期改为静态缓存的按语言双格式器，不再每次调用 / 渲染新建 `DateFormatter`。
- **仪表盘卡片顺序解析缓存**：`DashboardPopoverView` 的 `orderedCards` 逻辑提为 `DashboardEditableCard.resolvedOrder(_:)` 并按最后一个 key 记忆化，body 多次求值不再重复 split 排序字符串。
- **重复样板收敛**：新增 `JuiceCapabilityGate`（`.juiceGated(_)`）统一「禁用 + 50% 透明」写法（充电页 3 处、权限页 3 处）；`JuiceMenuOption.options(for:)` 静态工厂替换 5 处 `allCases.map` 映射样板；权限页冗余的 `hasChargingControl` 私有属性改用 `capabilities.chargingControl` 直取。
- **`ChargingHelper.pinLog()` 清理两处无效 `try?`**：`seekToEnd()` 结果显式丢弃，写入改用 `write(contentsOf:)`；行为不变。

### 验证

- **版本号升级到 0.6.1.6 / Build 27**：`BuildSupport/Info.plist`、`BuildSupport/ReaderInfo.plist`、`Juice.xcodeproj/project.pbxproj` 六处 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`、`AGENTS.md` 当前版本声明已同步；`[0.6.1.6-preview]` 归档为 `[0.6.1.6]-2026-11-18`，新建 `BuildSupport/release-notes-6.1.6.md`。
- 多轮 `zsh BuildSupport/build_app.sh` Exit 0（`codesign` 报 `valid on disk` / `satisfies its Designated Requirement`），最终构建产物 `Dist/Juice.app` 的 `Info.plist` 为 **0.6.1.6 / 27**；`zsh BuildSupport/test_charging.sh` 134 项充电 / 睡眠 / 固件 / 回滚 / 回读检查全过。
- `zsh BuildSupport/make_dmg.sh` Exit 0，输出 `Dist/Juice-0.6.1.6.dmg`（3.5M，卷名 `Juice 0.6.1.6`），`hdiutil verify` VALID；另产出 `Juice-0.6.1.6-macOS-arm64.zip` 与 `SHA256SUMS-0.6.1.6.txt`（`Dist/` 内裸文件名格式）。
- **发行**：GitHub Release `0.6.1.6`（tag `0.6.1.6`）发布于 `nightfall-yl/Aidente`，资产含上述 dmg / zip / SHA256SUMS；代码已提交并推送 `main`、打 tag `0.6.1.6`。已装 0.6.1.5 的机器会收到应用内更新提示。


## [0.6.1.5]-2026-11-16

### 变更

**外观与材质**

- **仪表盘卡片透出窗口玻璃**：`DashboardPopoverView.swift` 的普通卡片与 hero 渐变改为半透明绘制，透出 L0 已采样的系统材质；填充透明度浅色 0.3 / 深色 0.4，系统开启「降低透明度」或容器无法采样背景时自动回到不透明。`JuiceTheme.swift` 的 L0 染色浅色改为完全透明、深色保留 `rgb(30,30,34) 0.24`，避免浅色下白色提亮层把桌面轮廓冲平。
- **浅色主题彩色前景加深**：`JuiceTheme.swift` 新增五组 ink 色（coral / amber / jade / ocean / violet）与 `legibleTextTint(_:scheme:)`，浅色下把仪表盘全部彩色**文字与小图标**统一映射到加深色，深色不变；进度条、渐变、徽章底、描边、图例色块等装饰色仍用原色。
- **移除「始终使用不透明背景」**：删除该开关及其 key、旧偏好迁移、诊断字段与动态策略副标题（`GeneralSettingsView` / `DefaultsKeys` / `AppDelegate` / `JuiceTheme` / `DashboardPopoverView` / `DiagnosticCenter`），「外观」卡副标题改为静态「选择浅色、深色，或跟随系统。」。界面材质完全跟随系统「降低透明度」，容器不可采样时自动降级为不透明，不再提供 App 内覆盖。

**设置页窗口框架**

- **改为 macOS 系统无标题栏左右分栏**：`SettingsView.swift` 删除横贯全宽的标题栏遮罩与整窗 L0 背景层，侧栏、1pt 竖线、内容区从窗口顶部贯通到底；`SettingsWindowController.swift` 去掉隐藏标题栏的分隔线（`titlebarSeparatorStyle = .none`），AppKit 交通灯落在侧栏左上角，两侧页头留出等高的交通灯空间。分界线、右栏背景与侧栏强调色改用与 `preferredColorScheme` 同源的 scheme 解析，随 App 内主题切换；1pt 分界线改为不透明窗口底加中性描边，避免透明窗口下透出桌面形成黑线。
- **左栏头部规格**：主徽章左缘 16pt，「Juice」文字 18pt bold，徽章与文字的中心线在交通灯中心下方 51pt（y=83pt）。导航区已与主徽章解耦：移除原用于锁定导航首行位置的补偿偏移，导航项自然排在头部之后，不再随头部尺寸联动调整。
- **左右分治**：右栏与卡片恒为实色，左栏恒为玻璃（`JuiceSettingsSidebarSurface` 局部叠加系统材质与染色，不改仪表盘共用的全局表面 token），深色下侧栏比内容区深一档；浅色下右栏改用设置页专用的略偏灰底色，避免整体过白。设置页卡片另经 `juiceUsesSettingsCardFill` 环境开关切到专用浅灰白 `#F5F5F7`（深色仍用全局 `.card` token），避免浅色下卡片在灰底上过白；全局 L2 token 与仪表盘、菜单视图卡片不变，设置页弹出的 sheet 随环境继承保持一致。`settings-redesign-prototype.html` 的 `--card` 同步为 `#f5f5f7`。
- **页头固定并简化为纯标题**：右栏页头从 `ScrollView` 中拆出，实色钉在顶部并遮挡下方滚动卡片，只有卡片与 sheet 预览参与滚动；页头删掉 34pt 徽章与副标题，只保留纯标题与下方横线，`SettingsTab.detailSubtitle` 及其 7 条中英词条一并删除。标题字号 18pt、文字中心距窗口顶 32pt，标题下方横线距文字中心同为 32pt；左栏交通灯中心由 AppKit 按钮定位到 32pt，并整体右移使最左缘与标题 20pt 左 inset 对齐。为避免交通灯下移后超出标题栏容器的点击热区（点击落到 SwiftUI 内容上失效），加一个透明 `NSTitlebarAccessoryViewController`（`.bottom`）把容器撑高到 64pt，再在布局后重新定位按钮，保留 32pt 对齐的同时恢复点击；accessory 跟随窗口生命周期，关闭设置窗口即清引用、每次打开都为当前窗口重新安装。删除右栏原有 44pt 留白，右栏首卡片不再与左栏对齐。
- **右栏页头可拖动窗口**：固定页头叠加局部 `NSViewRepresentable` 拖拽句柄，`mouseDown` 调 `window?.performDrag(with:)`；未开启 `isMovableByWindowBackground`，避免抢走卡片 `ScrollView` 的拖拽，左栏交通灯区域的系统拖拽保持不变。页头加入前进 / 后退按钮后，拖拽句柄从页头 overlay 下沉为 `.background` 层（在内容之下、实色底之上），标题 `Text` 与横线 `Divider` 加 `allowsHitTesting(false)` 让点击穿透——按钮可点、标题与空白区仍可拖动窗口。
- **页头新增前进 / 后退按钮**：右栏页头标题左侧加一对 chevron 导航按钮（`SettingsView.swift`），带 tab 浏览历史栈——每次打开窗口重置为初始 tab、两按钮灰；点左栏 tab 入栈并截断前方分支，点后退 / 前进只移指针。高亮按 macOS 系统设置截图：平时无底色，可用 = 图标加深（浅 `#535353` / 深 `#F2F2F7`），鼠标悬停才出现卡片色圆角底（`settingsCardColor`）；不可用 = 图标浅灰（浅 `#737378` / 深 `#96969d`）禁用、悬停无反馈；不用系统蓝、无描边阴影。按钮始终占位，标题不随状态跳动，左缘随按钮右移到约 88pt（不再对齐交通灯 20pt）。不做长按展开历史列表。

**更新**

- **应用内更新免重新授权**：授权 App 在退出前经 XPC 预告版本，后台守护进程观察换包（0.5 秒轮询），对新包完成 bundle id / 版本 / 签名校验后自行刷新 pin 并重启；更新后的 App 直连，不再弹管理员重新授权。预告只能经已授权连接发起，手动替换 /Applications 仍需重授权；守护进程版本不含该能力时自动回落旧流程。更新后启动先等待重 pin 收敛（约 2 秒）再弹提示，成功反馈落在 3–5 秒区间；re-pin 收敛窗口内记录的一次性 `registrationError` 会被清除，且「后台控制服务登记失败」提示加 `manageCharging && !helperManager.isInstalled` 显示条件，服务已匹配当前应用时不再显示过期提示。

**充电控制服务**

- **mach 服务身份收敛为单一事实源**：label / 目录 / plist 路径只在 `LocalControlIdentity.swift` 定义一次，构建期渲染 launchd 清单供安装脚本数据驱动使用，并加构建期一致性守卫（安装脚本硬编码服务名即构建失败）；删除 0.2.x 时代双 mach service 并存的 legacy 兼容面。

**电池固件写序列**

- bfF0/bfD0/bfE0 的写序列（关激活 → 上限 → 下限 → 开激活）收敛为 `FirmwareLimitRegisters.writeInterval(_:)` 单点实现并声明为唯一合法写法；回归测试按命名分组输出覆盖计数（写序列 / 回滚 / 取整 / 小端编解码），改动策略时可一眼核对。

**文档**

- README 与英文版版本史对齐为「0.6.1.5 纲要 + 6.1」，6.1 节自英文版译入；三份设计文档更新至 0.6.1.5 已落地状态。

### 验证

- **版本号升级到 0.6.1.5 / Build 26**：`BuildSupport/Info.plist`、`BuildSupport/ReaderInfo.plist`、`Juice.xcodeproj/project.pbxproj` 六处 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`、`AGENTS.md` 当前版本声明已同步；`[未发布]` 归档为 `[0.6.1.5]-2026-11-16`，新建 `BuildSupport/release-notes-6.1.5.md`。
- `zsh BuildSupport/build_app.sh` Exit 0（`codesign` 报 `valid on disk` / `satisfies its Designated Requirement`），产物 `Dist/Juice.app` 的 `Info.plist` 为 **0.6.1.5 / 26**；`zsh BuildSupport/test_charging.sh` 138 项充电 / 睡眠 / 固件 / 回滚 / 回读检查全过（含写序列、回滚、取整、小端编解码分组计数）。
- `zsh BuildSupport/make_dmg.sh` Exit 0，输出 `Dist/Juice-0.6.1.5.dmg`（3.7M，卷名 `Juice 0.6.1.5`），`hdiutil verify` VALID；另产出 `Juice-0.6.1.5-macOS-arm64.zip` 与 `SHA256SUMS-0.6.1.5.txt`（`Dist/` 内裸文件名格式）。
- 界面改动（窗口框架 / 玻璃 / 前进后退按钮）编译通过，实机交互项（交通灯点击、页头拖拽、导航流转）以实机验证为准；充电策略代码无改动，回归为纯逻辑确认。
- **0.6.1.4 → 0.6.1.5 升级路径实机验证通过**：更新全程免重新授权，换包到重 pin 约 2 秒，成功提示按 3–5 秒区间出现。
- **发行**：GitHub Release `0.6.1.5`（tag `0.6.1.5`）发布于 `nightfall-yl/Aidente`，资产含上述 dmg / zip / SHA256SUMS；代码已提交并推送 `main`、打 tag `0.6.1.5`。已装 0.6.1.4 的机器会收到应用内更新提示。

## [0.6.1.4]-2026-11-14

### 变更

**更新**

- **更新检查源与发行资产切到 `nightfall-yl/Aidente`**：`UpdateService.swift` 里全部发行版地址由上游 `buffoons8-sketch/Aidente` 换为本仓库，含 releases 页面、latest API 与 latest 页面、重定向 tag 路径校验、下载与校验文件 URL、官方下载 URL 白名单、检查中状态文案及预览 fixture。已发行的 0.6.1.3 Release 现同时提供 `Juice-0.6.1.3.dmg`、`Juice-0.6.1.3-macOS-arm64.zip` 与 `SHA256SUMS-0.6.1.3.txt`，自动更新的 API 主路径与重定向 fallback 校验链均有对应资产。
- **整个更新流程收进一个独立弹窗**：设置页「软件更新」卡固定两行、不加状态行；点「检查更新」立即弹窗并实时跟随 `UpdateService.phase` 切换——正在检查、无可用更新（「当前已是最新版」+ 版本胶囊）、发现新版本、下载 / 校验 / 安装、安装完成与失败原因全在 `AboutSettingsView.swift` 的 `UpdateProgressSheet`（560 宽）内呈现。弹窗只显示当前状态（图标 + 标题 + 一句说明 + 版本胶囊），没有卡头行、阶段清单、进度条与状态文案；底部按状态提供「后台继续」/「完成」/「关闭 + 重试」/「跳过这个版本 + 立即更新」，其中下载与校验阶段（`.downloading` / `.preparing`）额外提供「取消更新」（ghost 按钮，调 `UpdateService.cancelInstall()` 取消 install Task，`performInstall` 捕获 `CancellationError` 后回到 `.idle`、清理临时文件），安装阶段（`.installing`）已交棒外部 updater 不可取消、只给「后台继续」。新增 `Defaults.Keys.skippedUpdateVersion` 与 `UpdateService.skipVersion(_:)`，被跳过的版本跨启动不再提示、更新的版本仍会提示；删除 `presentUpdatePrompt` 的「发现新版本」NSAlert 与 `promptedVersions`，预览方式改为直接置 `.available`。`UpdateService.swift` 去掉检查 / 安装失败三处与 sheet 重复的 `presentErrorAlert`，保留启动授权失败告警；`settings-redesign-prototype.html` 按「添加计划任务」弹窗的形式展示 6 种 sheet 状态与流转说明。

**设置页与界面**

- **设置页交互与公共组件调整**：`settings-redesign-prototype.html` 与 Swift 源码同步——`JuiceTheme.swift` 的 `JuiceCard` / `JuiceSectionHeader` 新增卡头右侧动作按钮（`headerAccessory`）、副标题内链（`JuiceCardSubtitleLink`，系统文字色、无下划线）与 `showDivider: false`；「关于 → 软件更新」卡固定两行「当前版本（`v<版本> (Build <号>)` + 检查更新按钮）/ 自动检查更新」，删掉「查看 GitHub 发行版」按钮并把链接挂到副标题「GitHub 发行版」；「仪表盘 → 访问仪表盘」删除状态文案行与卡头横线，「打开仪表盘」移到卡头右侧；「自动化 → 计划任务」把「添加计划任务」移到卡头右侧，并在其后加回「Apple 快捷指令」卡（6 条 URL + 中英说明）。零引用的 `UpdateService.openReleasePage()` 已删除。
- **「关于」页法律文档按钮改为 GitHub 链接**：`AboutSettingsView.swift` 的「查看开源许可证」「查看第三方声明」不再用 `openBundledDocument` 打开 app 包内的 `LICENSE.txt` / `THIRD_PARTY_NOTICES.md`，改为用 `NSWorkspace.shared.open` 打开 `nightfall-yl/Aidente` main 分支的同名文档；零引用的 `openBundledDocument` 已删除。`settings-redesign-prototype.html` 同步把两个按钮渲染成新标签打开的可点击链接。
- **「计划任务」卡无任务时不显示卡头分隔线**：`AutomationSettingsView.swift` 的 `JuiceCard` 调用 `headerAccessory` 重载时显式传入 `showDivider: !scheduleStore.tasks.isEmpty`，`ScheduleStore`（`Models/ScheduleTask.swift`）为 `@Observable`，增删任务时横线随 `tasks` 出现 / 消失，与原型 `settings-redesign-prototype.html`（无任务时 `renderCard` 不输出 `card-divider`）一致；有任务时仍保留卡头与首行之间的分隔。

**状态文案**

- **hero 状态文案改为「等待充电」**：`ChargeManager.swift:43` 的 `ChargeOperationStatus.charging.title` 由 `JuiceL10n.t("充电中", "Charging")` 改为 `JuiceL10n.t("等待充电", "Waiting to Charge")`，明确该状态表示「策略已请求充电」而非硬件实测正在充电；顶部标题栏的「正在充电」保持不动。

### 验证

- **版本号升级到 0.6.1.4 / Build 25**：`BuildSupport/Info.plist`、`BuildSupport/ReaderInfo.plist`、`Juice.xcodeproj/project.pbxproj` 六处 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`、`AGENTS.md` 当前版本声明已同步；`[0.6.1.4-preview]` 归档为 `[0.6.1.4]-2026-11-14`，新建 `BuildSupport/release-notes-6.1.4.md`。
- `zsh BuildSupport/build_app.sh` Exit 0（`codesign` 报 `valid on disk` / `satisfies its Designated Requirement`），产物 `Dist/Juice.app` 的 `Info.plist` 为 **0.6.1.4 / 25**；构建无编译警告（`Vendor/Defaults/Sources/Defaults/SwiftUI.swift:229` 的 `onChange` 已改为两参数闭包 `{ _, newValue in }`）。
- `zsh BuildSupport/make_dmg.sh` Exit 0，输出 `Dist/Juice-0.6.1.4.dmg`（3.7M，卷名 `Juice 0.6.1.4`），`hdiutil verify` VALID；另产出 `Juice-0.6.1.4-macOS-arm64.zip`（3.2M）与 `SHA256SUMS-0.6.1.4.txt`。
- **充电回归**：`zsh BuildSupport/test_charging.sh` Exit 0：**PASS: 138 charging, sleep, firmware, rollback and readback checks**。
- **发行**：GitHub Release `0.6.1.4`（tag `0.6.1.4`，已置 latest）发布于 `nightfall-yl/Aidente`，资产含上述 dmg / zip / SHA256SUMS；代码已提交并推送 `main`、打 tag `0.6.1.4`。

### 修订

- **修复更新器无法完成更新（2026-11-14 当日补发）**：0.6.1.4 初版发行后，从 0.6.1.3 升级到 0.6.1.4 在「安装」阶段报「无法完成更新 / Juice did not quit before the update timeout」。根因为更新进度以**模态 SwiftUI `.sheet`** 呈现，而 `NSApplication.terminate` 在仍有模态 session 时被推迟、app 实际未退出，外部 updater 等满 60s 超时。修复：当 `UpdateService.phase` 变为 `.installing`（即将交棒外部 updater 并 terminate）时，于 `AboutSettingsView.swift` 先 `dismiss` 该 sheet 以消去阻塞 terminate 的模态 session，并把 `performInstall` 里的宽限由 450ms 提到 800ms 确保 sheet 退场动画走完。`UpdaterHelper/main.swift` 的 `processIsZombie` 此前把 `proc_bsdinfo` 的 `pbsd_status` 错读成偏移 4（实为 `pbsd_ppid`），已改为偏移 12，zombie 识别真正生效（双保险）。
  |   |   |   |
  | - | - | - |
- **hero 卡新增「点击修复」备用入口（2026-11-14 补发）**：当 hero 显示「充电控制未生效」且根因为后台控制服务（helper）缺失 / 身份不匹配 / 连接或健康检查失败时，hero 顶部状态行变为可点击并显示「点击修复充电控制」提示（要求 `manageCharging` 开启且不在磁盘映像运行）；点击复用与启动 / 更新后重新授权同一路径（`ChargingHelperManager.repair()`，触发一次 macOS 管理员密码弹窗），完成后经 `ChargeManager.retryControlAfterRepair()` 重新下发充电策略。门控用 `ChargingHelperManager.needsRepair`（`!isInstalled || failure != nil`）区分「helper 授权类故障」与「瞬时 SMC 命令失败」（后者不弹管理员密码、由周期轮询自愈），避免对瞬时错误误给修复入口；修复期间 hero 就地显示「修复中…」，失败保留原错误。新增 `ChargeManager.canQuickRepair` / `attemptQuickRepair()` 与 `MenuViewModel` 透传，`JuiceL10n` 补「修复中…」「点击修复充电控制」中英词条。该入口作为授权意外消失时的备用触发点，避免用户只能去「充电管理」重开关开关。
- **设置页配色与文案调整（2026-11-15 静默重发）**：仪表盘与充电管理两个 tab 颜色互换——`SettingsTab.colors` 中 `.dashboard` 返 `chargingColors`（绿）、`.charging` 返 `dashboardColors`（紫），侧栏 tab 徽章、页头大徽章与首卡框架色随之互换（仪表盘「状态信息」卡改绿、充电管理「充电管理」卡改紫）；充电管理「巡航模式」卡整卡改 `permissionColors`（蓝紫，与软件更新同色）。文案上「管理充电」改名为「启用充电管理」、「充电上限」改名为「设置充电上限」（`ChargingSettingsView` 字面量 + `JuiceL10n` 新增「启用充电管理」词条），`ChargingHelperManager` 报错文案与 `AboutSettingsView` 安全说明同步；能量流标签「彩色能量流」改为「能量分流」（`Sankey Diagram`），README 与 `settings-redesign-prototype.html` 同步。
- **hero 充电状态文案修正（2026-11-15 静默重发）**：修正 head / 能量分流显示「正在充电」而 hero 显示「等待充电」的错位——`ChargeManager.operationStatusTitle` 新增分支，仅当 `operationStatus == .charging` 且硬件实测 `BatteryService.metrics.isCharging`（`batteryPower > 0`）才返回「正在充电」，否则保持「等待充电」（策略已请求充电、硬件尚未跟上的短暂窗口不谎报），与顶部标题栏、能量分流统一以硬件电流为准。
- **三轮补发均已提交并同步 tag**：更新器修复、hero 入口与本轮设置页 / hero 充电文案三次补发都已提交到 `main`，`tag 0.6.1.4` 已移到包含全部补发的提交并强制推送，GitHub Release `0.6.1.4`（本仓库 `nightfall-yl/Aidente`）的 dmg / zip / SHA256SUMS 同步覆盖上传（silent patch，版本号与 tag 不变）。

## [0.6.1.3]-2026-11-13


### 变更

**设置页框架与导航**

- **设置页重构为 macOS 系统设置风格**：`SettingsView.swift` 由分段 Picker 改为左侧 236pt 侧栏 + 右侧详情（`HStack` + 贯穿 `Divider()`），选中项为 80% 系统蓝；新增 `permissions` tab 与 `PermissionsSettingsView.swift`（重新检查授权、修复控制服务），充电管理里的授权提示与修复按钮迁入该页；「访问仪表盘」移到仪表盘 tab 末尾、「快捷操作」移到充电管理 tab 末尾。各页新增 `detailSubtitle` 中英双语说明；`settings-redesign-prototype.html` 为对应原型。
- **设置页标题栏底边补 1pt 分隔线**：窗口使用 `.fullSizeContentView` + 透明标题栏，系统不绘制标题栏分隔线，标题栏与内容之间缺一条贯穿整窗的横线，竖线看起来像凭空长出。`SettingsView.swift` 的主 `HStack` 增加 `.overlay(alignment: .top)`，用 `JuiceSurfaceTokens.stroke(scheme:)` 画 1pt 贯穿线（深浅色自动适配）；详情页标题下的 `Divider().padding(.horizontal, 20)` 保持只在右侧，竖线仍贯穿全高。
- **详情区标题随内容一起滚动**：`SettingsView.swift` 的 `detailPane` 改为外层 `ScrollView { VStack { 页标题 + 副标题 + Divider + 分页内容 } }`；`JuiceTheme.swift` 的 `JuiceSettingsPage` 去掉自带的 `ScrollView`（避免嵌套滚动），只保留 `LazyVStack` + 740 宽居中容器。7 个设置分页由外层 ScrollView 统一承接；标题栏那条 1pt 线仍在 `HStack` 上保持固定。
- **左右标题区统一规格**：`SettingsView.swift` 左侧栏标题区（徽章 + Juice + 电池养护控制台）改为与右侧详情页标题区（徽章 + 页标题 + 副标题）一致：徽章 34 pt（去掉 `cornerRadius: 8`，与右侧同用默认圆角）、标题 20 pt bold、副标题 12 pt secondary、HStack spacing 11；上下 padding 同为 16 / 12，两侧内容等高、垂直中心落在同一水平线。侧栏 7 个导航项的尺寸、间距、顺序一律不动；水平 padding 仍为左 12 / 右 20。
- **侧栏导航项整行可点击**：`SettingsView.swift` 的 `sidebarRow` 使用 `.buttonStyle(.plain)` 时，末尾 `Spacer()` 与未选中项的 `Color.clear` 背景不参与命中测试，只有图标和文字可点。在 `.background(...)` 之后加 `.contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))`，把整行（含 padding 与右侧空白）纳入命中区域，形状与选中高亮一致；行间 4 pt 间隙保持不动。
- **第一个导航项与第一张卡片上边距对齐**：`SettingsView.swift` 侧栏 `ScrollView` 内的 `VStack` 增加 `.padding(.top, 21)`（右侧标题区之后还有 1pt `Divider()` 与 `JuiceSettingsPage` 顶部 20pt padding）。左右标题区高度本就相同，因此「通用」行与第一张卡片顶边落在同一水平线；7 个导航项整体下移 21pt，彼此间距与顺序不变。
- **窗口标题栏遮罩（滚动截断）**：`SettingsView.swift` 在 `ZStack` 最上层加一层独立标题栏遮罩（`JuiceChromeBar()` 不透明 chrome 材质，高 28 pt = 系统隐藏标题的标题栏高度），向上偏移 28 pt 覆盖到窗口顶部；1pt 贯穿线移到遮罩底边。滚动时卡片被遮罩截断/遮住，不再压在标题栏前面，与原型 `.titlebar`（chrome 底 + `border-bottom`）一致；遮罩 `allowsHitTesting(false)` 不挡交互。
- **设置页左右头部中心线对齐**：`SettingsView.swift` 左右侧栏标题区与详情头部新增共享常量 `headerContentHeight = 46`（`.frame(height:)` 固定内容高度），侧栏 App 图标（34pt 布局帧）与详情页 34pt 徽章几何中心同落在 y = 16 + 23 = 39pt 的水平线上；此前详情页标题+副标题文字列（约 41pt）高于徽章使头部自然变高、徽章下沉错位。侧栏导航行 `.padding(.top, 21)` 的首行对齐逻辑不动。
- **设置页卡片结构**：侧栏「权限管理」更名「睡眠管理」，整页只留「睡眠行为」卡（三个睡眠开关自充电页迁入），删除「检查后台服务状态」卡。通用页删除「通知」卡并整删系统通知功能，MagSafe 指示灯卡自充电页迁入。充电页收敛为 充电管理 / 巡航模式 / 高温保护 / 电池校准 四卡，「启用自动放电」并入「充电管理」卡（默认关闭）。自动化页删除「Apple 快捷指令」卡与「还没有计划任务」空状态，tab 更名「自动化」。诊断页整合为「诊断与导出」+「可选 CLI」两卡，「诊断记录未启动」改为普通控件行（右侧内联开始 / 停止按钮与录制计时），复制 / 导出反馈移至页面底部。侧栏标题区去掉第二行标语，只保留 App 图标 + Juice；App 图标加 `.scaleEffect(1.18).clipped()` 裁掉自带留白。
- **HTML 原型**：`settings-redesign-prototype.html` 的卡片清单、控件、配色、色板图例与规则说明以 Swift 源码为基线同步；保留 `renderCard` 单点覆盖与 `--tab-badge-size` 唯一尺寸来源。segmented 行不再把首选项当字段名，「电量数字位置」「高温保护时的灯光」恢复为带字段名的 Picker 控件行；图例补齐 legacy 徽章例外与 sheet 标题 34 说明；清除未引用的 CSS 类 / 变量、失效的按钮 `kind` 参数与空转的 Inset 替换。交互元素补 `role` / `tabindex` / `aria-*` / 键盘激活与焦点环，标题改为 `h1` / `h2`，主题切换不再重渲染以保留控件状态。正文与数值读数统一用系统语义文字色，随深浅色自动保持对比度；滑杆数值 `.slider-val` 用 `var(--text)`，不再注入卡色可读档，相关明暗档计算 helper 已删除；侧栏选中态保持 macOS 15 系统蓝（浅色 #007AFF / 深色 #0A84FF，各 80%），原型与 Swift 源码一致。

**设置页品牌与图标**

- **左侧标题区主徽章换成电池 + 闪电**：`SettingsView.swift:174-185` 侧栏标题区的徽章由 `bolt.heart.fill` + `[jade, mint]` 改为「关于」页同款 `battery.100percent.bolt` + `[jade, mint, gold]`（参照 `AboutSettingsView.swift`），尺寸仍为 34 pt、其余布局不动。`JuiceIconBadge` 只取 `colors.first` 作底色/描边、`colors.last` 作图标色，因此中间 `mint` 不参与绘制，效果是绿色半透明圆角底 + 绿色细描边 + 橙黄色电池闪电；未新增图像资源，`BuildSupport/Juice.icns` 是完整应用图标（深蓝底），与设置页小徽章不是同一图形。
- **左侧标题区主徽章改为 App 图标**：`SettingsView.swift` 侧栏标题区原先的 `JuiceIconBadge`（先是 `bolt.heart.fill`、后改 `battery.100percent.bolt` + `[jade, mint, gold]`）替换为运行中 Juice 的 App 图标 `Image(nsImage: NSApp.applicationIconImage)`，尺寸仍为 34 pt、其余布局（spacing 11、padding 16/12、20pt bold 标题、12pt 副标题）不动。不再使用 SF Symbol 近似，直接呈现完整应用图标（深蓝圆角底 + 绿色电池 + 橙黄闪电）。

**设置文案与状态**

- **设置文案修订**：「登录时启动 Juice」副标题改为「登录后自动启动，并在菜单栏显示图标」；「菜单栏实时读数」副标题改为「在电量、功率或两者同时显示之间切换。」；「高温保护」副标题改为「温度超过阈值时暂停充电，并通过约五分钟的延迟避免频繁切换。」，三条英文词条同步进 `JuiceL10n.swift`。
- **修英文漏翻**：「自动检查更新」副标题词典 key 缺句尾句号导致 `JuiceL10n.t()` 匹配失败、英文界面回退显示中文；补带句号词条。批量核对设置页全部句号结尾直译字面量，仅此一处失配。
- **语言选项**：中文界面下语言 Picker 的「English」显示为「英语」（`AppLanguage.english.title` 改 `JuiceL10n.t("英语", "English")`）。

**数据与充电服务**

- **`ChargerInfoProvider` 充电器统一显示名（并入 `IOKitService` 数据流）**：新建 `Juice/Services/ChargerInfoProvider.swift`，仅保留 `displayName(adapter: AdapterMetrics)` 一个纯函数，把 `AdapterMetrics` 里的制造商 / 是否 Apple / 功率 / PD 协议信息翻译成本地化显示名（五态统一使用「电源适配器」一词，英文 "Power Adapter"）。原先独立的 `ACChargerInfo` 结构与 `read()` IOKit 读取逻辑已删除——`AdapterMetrics`（`Models/BatteryMetrics.swift`）新增 `manufacturer` / `isApple` 两个字段，由 `IOKitService.getAdapterSpecification()` 从同一份 `AppleSmartBattery.AdapterDetails` 读取、随插拔事件（`kIOGeneralInterest`）刷新，彻底消除与 `IOKitService` 的重复读取。
- **充电器显示名接入仪表盘「彩色能量流」标题右侧**：`DashboardPopoverView.swift` 的 `powerSummary` 标题 `HStack` 在 `Spacer()` 之后、`Label("彩色能量流")` 右侧新增 `Text(viewModel.chargerDisplayName)`（10.5pt medium、`.secondary` 灰字、居右）。`MenuViewModel` 新增 `chargerDisplayName` 属性，在 `updateFormattedValues` 里由 `ChargerInfoProvider.displayName(adapter:)` 计算；随 IOKit 流与语言切换自动更新，视图不再自行读取 IOKit。

**配置与代码整理**

- **移除「实时功率」设置卡与弹窗对应三处读数**：`DashboardSettingsView.swift` 删除「实时功率」整张卡（电源来源 / 电池功率数据 / 适配器功率数据三个开关）及对应的三条 `@Default` 属性，仪表盘 tab 现只剩「状态信息」+「访问仪表盘」两张卡。`DashboardPopoverView.swift` 的 `powerSummary`（彩色能量流）同步删掉标题右侧的电源来源文字、底部两行电气读数 Label（分别由 `showPowerSource` / `showInternalPower` / `showExternalPower` 控制）及三条 `@Default` 属性，卡片只保留标题 + `CompactPowerFlowDiagram` 分流图；分流图节点内的电压/电流小字属于图本身、不受这三个开关控制，保留不动。`DefaultsKeys.swift` 的三个 key 与 `JuiceL10n.swift` 的对应词条**保留**：零引用的旧 `MenuBuilder.swift` 仍在编译范围内并引用它们，删掉会破坏构建；已保存的用户偏好从此不再被真实 UI 读取，但不会报错。
- **「软件更新」卡去重**：idle 态不渲染状态面板——原「等待检查更新 / 更新来源：GitHub 正式发行版」与卡副标题、「自动检查更新」toggle 三重重复；点「检查更新」后面板才出现。
- **代码整理（不影响功能）**：① `ChargingSettingsView` 抽私有 `InlineSliderRow`，四处「Slider + 数值读数」行合一（Double 域，视觉不变）；② `JuiceTheme` 新增 `juiceInstallErrorAlert` ViewModifier，充电/权限两页错误 alert 去重；③ 三处 `@State` 持有的共享单例（`ChargingHelperManager.shared` ×2、`ScheduleStore.shared`）改 `private let`；④ `ShortcutCommand` 列表静态化（URL + 词条 key 常量，翻译保留渲染时解析，切语言不受影响）；⑤ `ScheduleActionKind.icon/colors` 移至 `JuiceTheme.swift`，删除设置页五处未使用的 `@Default(.appLanguage)` 死声明（`SettingsView` / `GeneralSettingsView` 的为语言切换刷新机制，保留）。
- **`test_charging.sh` SDK 选择与 `build_app.sh` 对齐**：脚本优先硬编码 `MacOSX15.5.sdk`，而 `build_app.sh` 已改为 `xcrun` 动态取最新 SDK（macosx26.2），产物模块与测试加载不匹配、回归无法编译。改为同样 `xcrun` 优先、15.5 兜底。

**权限与后台控制**

- **后台控制服务：每次启动检测并一键重新授权**：`AppDelegate` 启动时调用 `UpdateService.checkControlAuthorizationOnLaunch()`，条件为 `ChargingHelperManager.refreshStatus()` 后 `.notInstalled && Defaults[.manageCharging]`；不依赖 `last-install-result.json`，因此自动更新与手动把新 bundle 复制进 `/Applications` 后启动都会提示。自动更新成功时标题带版本号，手动替换时用通用文案；「立即重新授权」走 `repair()` → macOS 管理员弹窗，成功后 `controlRetryHandler` 立即恢复充电控制。`consumeInstallResultIfNeeded()` 返回 `InstallResultOutcome`，每次启动最多一个弹窗。删除「修复控制服务」卡片与手动入口，并清理设置页、HTML 原型、README / README_en、管理员安装说明、维护测试说明、6.0.2–0.6.1.3 发行说明、CODEX_HANDOFF、`JuiceL10n` 死词条及 `ChargingHelper` 报错中所有指向该按钮的旧文案；睡眠管理页副标题改为「配置 Mac 睡眠与退出应用后的充电行为。」
- **「修复控制服务」改用橙红色**：`PermissionsSettingsView.swift` 里「修复控制服务」卡片的图标徽章、`JuiceNotice`、按钮样式三处颜色由 `JuiceTheme.chargingColors`（绿 `jade/mint`）改为 `JuiceTheme.aboutColors`（`[coral, amber]` ≈ `#FA574D → #FF972E`），取自仪表盘 hero「充电控制未生效」的错误态橙红；静态数组不随深浅色切换，未新增主题常量。「重新检查授权」卡片仍为蓝色 `generalColors`。
- **「重新检查授权」改为真实的状态检查**：原按钮调用 `ChargingHelperManager.refreshStatus()`（只判断 `LocalControlInstaller.installedMatchesCurrentApp()`，与「登录项与扩展」批准无关），服务未安装时点击无任何反馈。`PermissionsSettingsView.swift` 将该卡改为「检查后台服务状态」：点击后刷新并在卡内显示结果（已安装且身份匹配 → 绿色勾选；未安装 / 不匹配 → 橙红警示并引导使用「修复控制服务」），未点击时显示中性说明；按钮改为「检查状态」。新增文案全部走 `JuiceL10n.t(_:_:)` 中英双语。移除已无用的 `checkApprovalStatus()` 与 `toggleManageCharging(_:)`；`repairControlService()` 及底层服务逻辑不变。
- **「权限管理」页整改**：① 修复按钮加 `helperManager.isBusy` 防护（忙时禁用 + 文字/图标切「正在修复…」），杜绝连点重复触发管理员弹窗；② 修复 Task 结束后自动 `refreshStatus()` 并置 `hasCheckedStatus = true`，状态卡即时转绿、无需手动复查。`aboutColors` 橙红强调色为用户刻意设计，保留。
- **修复插电后菜单栏图标不自动切换为充电态**：`BatteryService.handleIOKitUpdate` 检测 `adapterConnected` false→true，事件驱动地安排 1 秒与 3 秒两次跟进 SMC 轮询（`postConnectPollTask`），`stop()` 同步取消；弹窗关闭期间也能刷新功率来源，不引入常驻轮询开销。

**各设置页整改**

- **「关于」页整改**：① 「Juice」Hero 卡整体删除（用户判定无实质作用），页内剩 软件更新 + 法律与开源 两卡；② `legalBlock` 三个标题补 `JuiceL10n.t()`，修英文漏翻；③ 法律卡新增「查看第三方声明」按钮（打开内置 `THIRD_PARTY_NOTICES.md`），抽公共 `openBundledDocument(named:extension:)`。
- **「计划与自动化」整改**：① `ScheduleActionKind` 新增 `.resumeCharging`「恢复充电」动作（`ChargeManager.executeScheduledTask` 走 `resumeNormalManagement()`），补齐与快捷指令 `juice://resume` 的能力对齐；② 新建任务弹窗滑杆按动作区分——充电上限 20–100、放电目标 20–80，切换动作时 `onChange` 自动 clamp；③ DatePicker 加 `in: Date()...` 只能选未来时间；④ 快捷指令卡改为 6 条「等宽 URL + 灰色说明」逐行展示；⑤ 任务行日期格式化 locale 跟随语言（en_US / zh_CN，原硬编码 zh_CN）；⑥ 任务行开关 Toggle 移至行尾（macOS 惯例）；⑦ 副标题补「或恢复充电」，词条同步。
- **「通用」页整改**：① 「使用硬件电量百分比」开关 + Notice 从「菜单栏实时读数」卡迁出，在「充电管理」页新增独立「电量读取方式」卡（始终可见）；② 「充电状态变化时通知」副标题动态化——总开关禁用时显示「已被“关闭全部通知”停用」（新增词条 "Disabled by Turn Off All Notifications"）。
- **「仪表盘」页整改**：① tab 副标题改为「配置仪表盘顶部的时间信息与打开方式」（原副标题名不副实：面板显示项开关在仪表盘内部、本页无功率监测设置）；② 「访问仪表盘」卡提示补「面板显示项可在仪表盘内配置」。
- **「诊断」页整改**：① `statusMessage` / `errorMessage` 两个 Notice 从「导出诊断包」卡内移至页面级——复制编号、复制 CLI 路径、停止记录、导出完成的反馈不再跨卡错位；② 错误 Notice 改 `[coral, amber]` 警示色。
- **「充电管理」页整改**：① 充电上限滑杆 `50...100` → `20...100`，与计划任务创建界面及调度器内部 clamp 域对齐，低于 50% 的调度任务不再被滑杆静默改写；② 「睡眠与退出行为」卡三个开关补 `.disabled(!hasChargingControl)` + 置灰。
- **充电管理页状态回显与数值读数排版**：`ChargingSettingsView.swift` 在「充电上限」滑杆之后新增 `JuiceNotice`，以 `JuiceL10n.t` 中英双语显示当前 `chargeLimit` 与 `sailingMode`（原型为静态示例文案），色对随卡继承 `chargingColors`、徽章沿用 legacy 式 22。充电管理卡顺序为 管理充电开关 → 固件警告 → 充电上限 → 状态文案 → 自动放电。滑杆数值与「恢复充电电量」等只读读数统一为 `.body` 等宽常规字重，颜色一律 `Color.primary` / `var(--text)`，与行标签同调；`InlineSliderRow` 移除 `accent` 参数的字号差异，原型 `.slider-val` 同步去掉 `font-weight: 600`、与 `rStepper` 同为 13px 常规字重。这是「同一卡内颜色一致」规则里数值读数的唯一例外（颜色与字重均不随卡色）。
- **睡眠行为卡三个开关补齐副标题（中英双语）**：`PermissionsSettingsView.swift`「睡眠行为」卡三个 `JuiceSettingToggle` 新增副标题——「达到上限前阻止睡眠」说明仅拦空闲自动睡眠、合盖仍会睡眠；「睡眠时暂停充电」说明进入睡眠（含合盖）即暂停；「退出 Juice 后保持暂停」说明退出后保持充电受控状态。三条中文文案及英文对照进 `JuiceL10n.swift`，原型已先行对齐。
- **仪表盘「自动保护」卡：睡眠暂停 pill 替换为阻止睡眠、调整顺序并中英双语**：`DashboardPopoverView.swift` 的 `automaticProtection` 卡把原「睡眠暂停」`ProtectionPill`（绑定 `stopChargingWhileSleeping`）替换为「阻止睡眠」（绑定 `disableSleepUntilChargeLimit`，即设置页「达到上限前阻止睡眠」），「巡航」改名「电池巡航」；三个 pill 顺序由 睡眠暂停 → 高温保护 → 巡航 调整为 电池巡航 → 高温保护 → 阻止睡眠。三个 pill 标题经 `JuiceL10n.t` 本地化：电池巡航 / Battery Sailing、高温保护 / Heat Protection、阻止睡眠 / Prevent Sleep；`JuiceL10n.swift` 原有死条目「睡眠暂停 / Sleep Pause」「巡航 / Sailing」替换为新标签。

**配色体系**

- **设置页配色重排（三原则）**：① 侧栏 7 tab + 每页首卡 = tab 身份色——`JuiceTheme` 新增 `permissionColors = [ocean, violet]`（权限管理不再与通用撞蓝），诊断 tab/首卡 → `advancedColors`（不再与仪表盘撞紫粉）；② 第二张卡起卡色跟功能语义；③ **相邻卡不得同色**：外观卡→紫粉、访问仪表盘卡→蓝、快捷指令卡→紫粉、电量读取方式卡→蓝、自动放电卡→绿、快捷操作卡→绿；卡内 Notice/按钮/行徽章颜色同步对齐。改后各页节奏：通用 蓝→紫→蓝→绿→橙，仪表盘 紫→蓝，充电 绿→蓝→绿→靛→紫→蓝→珊瑚→橙→绿，权限 蓝紫→珊瑚，自动化 橙→紫，诊断 靛→蓝→靛→紫粉，关于 珊瑚→橙→珊瑚。
- **设置页配色**：侧栏 7 tab 身份色 = 通用 `generalColors`、仪表盘 `dashboardColors`、充电管理 `chargingColors`、睡眠管理 `advancedColors`、自动化 `automationColors`、诊断 `aboutColors`、关于 `permissionColors`（`[ocean, violet]`）；每页首卡与 tab 同色，其余卡按功能语义取色——「访问仪表盘」`automationColors` 橙、「巡航模式」`generalColors`、「高温保护」`[amber, coral]`、「电池校准」`automationColors`、「可选 CLI」`permissionColors`、「法律与开源」`generalColors` 等。所有动作按钮调用点的色对已统一到所在卡色。
- **同一张卡片内颜色一致**：`JuiceCard` 通过 `juiceCardColors` Environment 把本卡色对发布给全部子视图并 `.tint(colors.first)`；卡头徽章、行徽章、开关两态、状态点、状态文案、动作按钮、Picker / Slider / Stepper 一律继承，不设强调色 / 状态色例外；数值读数统一用系统文字色 `Color.primary` / `var(--text)`（含滑杆后面的数值与「恢复充电电量」等只读读数），与行标签同色，不随徽章色或卡色变化。徽章 = 色对 135° 渐变实底 + 白图标，侧栏 100% 饱和、详情区 90% 饱和，恒定不随主题；状态文案 7.5% 底 / 20% 描边、动作按钮 20% 底 / 34% 描边、开关开态首色实底 / 关态首色 16% 半透明，三者叠在卡背景上随主题变化。相邻卡片允许同色或相近色。
- **徽章与行的几何规范**：页标题 34 / 卡头 28 / 行·Inset 26 / 状态文案跟随侧栏 tab 徽章（`--tab-badge-size`，当前 22）；状态文案徽章用 `JuiceIconBadge` legacy 式（首色 16% 底 / 34% 描边 / 尾色图标）并与文字垂直居中；所有 toggle / seg / control 行徽章包进 28px 槽位，右缘对齐卡头徽章。「添加计划任务」sheet 标题徽章 34、任务设置卡 5 个行徽章 22 legacy 式，卡内色对由 `juiceCardColors` 覆盖为 `automationColors`。

### 验证

- **版本号升级到 0.6.1.3 / Build 24**：`BuildSupport/Info.plist` 与 `BuildSupport/ReaderInfo.plist` 的 `CFBundleShortVersionString` / `CFBundleVersion`、`Juice.xcodeproj/project.pbxproj` 六处 `MARKETING_VERSION` 与六处 `CURRENT_PROJECT_VERSION`、`AGENTS.md` 的当前版本声明已同步。`[未发布]` 归档为 `[0.6.1.3]-2026-11-13`，新建 `BuildSupport/release-notes-6.1.3.md`；历史发行说明、`settings-redesign-prototype.html` 与 `UpdateService.swift` 里针对旧版本的比较测试数据保留原值。
- `zsh BuildSupport/build_app.sh` Exit 0（ad-hoc 签名，`codesign` 报 `valid on disk` / `satisfies its Designated Requirement`），日志 `/tmp/juice-build-0.6.1.3.log`，产物 `Dist/Juice.app` 的 `Info.plist` 为 **0.6.1.3 / 24**；唯一警告仍为第三方 `Vendor/Defaults/Sources/Defaults/SwiftUI.swift:229` 的 `onChange(of:perform:)` deprecated。**本次构建与当前源码一致**：覆盖设置页重构与文案修订、标题栏 1pt 贯穿线、标题区随内容滚动、左右标题区统一、导航项整行命中、第一个导航项与第一张卡片上边距对齐、「修复控制服务」橙红 `aboutColors`、窗口标题栏遮罩、「重新检查授权」改为后台服务状态检查、左侧标题区主徽章替换、移除「实时功率」设置卡与弹窗三处读数、hero 状态「正在充电」改名「充电中」；标题栏加高 28→38 pt 与分段控件紧凑靠右两处已回退、不在产物内。视觉效果待实机验收。
- **充电回归**：`zsh BuildSupport/test_charging.sh` Exit 0：**PASS: 138 charging, sleep, firmware, rollback and readback checks**（含 `test_charging.sh` SDK 对齐修复后恢复可跑；重构后复跑仍全过）。
- **发行打包（含同日全部改动重出）**：`zsh BuildSupport/make_dmg.sh` Exit 0，输出 `Dist/Juice-0.6.1.3.dmg`（3.7M，卷名 `Juice 0.6.1.3`），`hdiutil verify` 结果为 VALID。脚本从 bundle 的 `Info.plist` 读版本，输出 `Juice 0.6.1.3 (build 24)`；DMG 沿用 ad-hoc 完整性签名，仅适合本机 / 受信分发。
- **提交状态**：本节所述全部改动已提交并推送至 `origin/main`（"Bump to 0.6.1.3 and add charger info provider, permissions settings, and settings redesign"）。

## [0.6.1.2]-2026-11-09

### 新增

**仪表盘编辑态与 dock**

- **仪表盘卡片长按编辑 + 底部 dock 显隐 + 整卡拖动排序**：仿 macOS 小组件编辑态。整张卡片任意位置长按 0.5 秒进入编辑态；已显示卡片左上角出现红色减号，点按移回 dock；底部 dock 以实色蓝「图标 + 名称」胶囊只列出未打开的卡片，点按即打开并即时从 dock 消失，dock 为空时整个胶囊区不渲染、不留占位。编辑态底部保留一行操作提示与「已完成」按钮；**六张**可编辑卡片在编辑态下任意位置按住即可拖动重排，无专属拖拽 icon，顺序持久化到 `dashboardCardOrder`（逗号分隔；已存偏好里缺失的卡按默认位置插入，不会被追加到末尾）。
- **dock 胶囊与「已完成」按钮圆角**：均为 `RoundedRectangle(cornerRadius: 8, style: .continuous)`，与「自动保护」三个 `ProtectionPill` 一致；取值收进 `DashboardFooterMetrics.buttonCornerRadius`。
- **编辑态「已完成」按钮**：文字为 `.secondary` 灰，与右上角 `HeaderButton` 图标一致；左右 padding 10pt、垂直 5pt、8pt 圆角，底色 `JuiceSurfaceTokens.controlFill(scheme:)`。
- **「彩色能量流」纳入编辑体系**：`DashboardEditableCard.colorEnergyFlow` 是六张可编辑卡之一，默认顺序首位；显隐复用 `showPowerDistribution`，与其它卡片一样可长按编辑 / 拖动排序 / 进 dock。仪表盘卡片标题与 dock 一致，为「彩色能量流 / Color Energy Flow」；`powerSummary` 直接渲染 `PopoverCompactCard`，无外层显隐门控。
- **「电池健康」纳入编辑体系**：`showBatteryHealthCard` 控制整张指标条显隐，与三个指标开关解耦。指标条三项（电池健康 / 循环次数 / 电池温度）恒显示，`showBatteryTemperature` 默认开启。
- **dock 横向滚动与实色蓝胶囊**：胶囊保持「图标 + 完整标题」，不压缩、不截断；剩余胶囊不足以撑满面板时整行水平居中，超出时左对齐并向右横滑，46pt 行内垂直居中。胶囊为实色 `JuiceTheme.ocean`（`0.24, 0.56, 0.98`）配白色文字与图标，8pt 圆角与「自动保护」三个 `ProtectionPill` 一致。dock 高度固定 46pt，不影响面板高度计算。

**hover 与提示**

- **底部悬停引导 + hover 渐变带**：仪表盘底部 20pt 悬停热区，鼠标悬停时才显示「长按进入编辑模式」以及一条跟随出现的渐变带（正常态完全透明）；渐变带与文字一同 0.15s 淡入、一同消失。该热区同时支持长按进入，保证卡片全部移出后仍能回到编辑态。卡片底边到提示文字收至 **2pt**（编辑态仍保留 11pt，避免 dock 贴住卡片）；提示文字在 20pt 热区内垂直居中（`ZStack` 默认对齐），使最后一张卡片底边与面板底边视觉居中，渐变带仍铺满整个热区。所有新文案走 `JuiceL10n.t(_:_:)` 内联双语（中 / 英），未硬编码单一语言。
- **右上角按钮悬停提示**：header 右上角刷新 / 设置 / 退出三个 `HeaderButton` 用 `.onHover` + `@State` 自绘名称气泡——深底 `Color(white: 0.16, opacity: 0.96)` + 白字，`fixedSize` 保证「刷新 / 设置 / 退出」两字完整显示，`.offset(y: 30)` 浮在按钮正下方，`zIndex(1)` 确保不被下方卡片遮挡，`allowsHitTesting(false)` 不挡交互、0.15s 淡入；同时补 `.accessibilityLabel` 修复读屏无标签。替代 `.help()` 原生 tooltip，避免浮窗每秒重渲染导致 `NSHelpManager` 计时器被反复重置、需等 4–5s 才出现。名称经 `JuiceL10n.t(_:)` 双语（中 / 英），新增 `刷新 / Refresh`、`设置 / Settings`、`退出 / Quit` 三条词条。

### 变更

**设置页与仪表盘配置**

- **设置页-仪表盘**：长按编辑是卡片显隐的唯一入口，设置页不提供模块开关。页面为 访问仪表盘 → 状态信息 → 实时功率 三张卡；`DefaultsKeys.swift` 的 `showPowerDistribution` 等 key 保留，仪表盘仍读写。
- **设置页卡片布局**：「访问仪表盘」卡片组（含 `JuiceNotice` 说明与「打开仪表盘」按钮，打开 `juice://dashboard`）位于仪表盘 tab 第一个；「电源来源」开关位于「实时功率」组第一个。状态信息组为 系统运行时间 / 电池剩余时间，实时功率组为 电源来源 / 电池功率数据 / 适配器功率数据。
- **仪表盘命名统一**：设置页卡片为「访问仪表盘」、按钮「打开仪表盘」，说明文案为「完整仪表盘 / 独立仪表盘窗口」，与 `JuiceL10n.swift` 的英文词条（`Dashboard Access` / `Open Dashboard` 等）语义一致。CLI 帮助与输出、独立窗口标题（`Juice Dashboard`）、两张 HTML 原型、`README.md` 均使用仪表盘语义。中文文案与字典 key 成对维护，英文模式不会退回中文原文。
- **dock 英文命名统一**：`DashboardEditableCard.title` 使用单参数 `JuiceL10n.t(_:)` 复用既有词条（`Color Energy Flow` / `Battery Health` / `Capacity & Health Trend` / `Top Energy Apps` / `Quick Care` / `Automatic Protection`），中英文下 dock 与卡片标题一致。
- **dock 胶囊居中**：`dockRow` 外层 `GeometryReader` 取实际可见尺寸，内容 HStack 在 `.fixedSize(horizontal: true)` + `.padding(.horizontal, 14)` 之后补 `.frame(minWidth: proxy.size.width, minHeight: proxy.size.height, alignment: .center)`。`minWidth` 让胶囊不足撑满面板时整行水平居中、超出时固有宽度胜出并左对齐向右横滑；`minHeight` 让 46pt 行内胶囊垂直居中、上下留白对称。面板宽度 `DashboardLayout.width = 400`，中心与面板中心一致；`dockHeight = 46` 与 `footerHeight` 常量口径不变，不影响面板高度。
- **「状态信息」副标题**：`DashboardSettingsView.swift:40` 为「选择仪表盘顶部显示的系统与电池时间信息。」，`JuiceL10n.swift:127` 英文值为 `Choose the system and battery readouts shown at the top of the dashboard.`。该卡只含 `showUptime` / `showTimeTillDischarge` 两个开关，对应 `DashboardPopoverView.swift:575-589` header 里的两行时间；卡片标题仍为「状态信息 / Status Information」。

**仪表盘结构与手势**

- **`DashboardPopoverView.swift` 结构**：`ForEach(visibleCards)` 统一渲染六张可编辑卡；`DashboardEditableCard` / `DashboardFooterMetrics` / `DashboardCardFrameKey` / `DashboardCardHitArea` 集中管理顺序、尺寸与命中区；footer 高度计入 `scrollHeight` / `totalHeight`，避免 dock 撑破 800 上限。排序用 `DragGesture` + `GeometryReader` 上报卡片 frame 到 `dashboardCards` 坐标空间，松手按落点写回顺序、拖动中高亮落点；编辑态由覆盖整卡的透明层独占按压，减号在最上层可点，无专属拖拽 icon。
- **常驻卡边界与整卡手势**：只有 `statusHero`（含充电上限滑杆）常驻，完全不进入编辑态（无减号、不参与排序）。`PopoverCompactCard` 的 `content.padding(13).background` 不提供 `.contentShape`，卡片顶部的 `Spacer()` / `VStack spacing` / padding 空白需显式命中形状；`editableCard` 非编辑态与编辑态共用 `DashboardCardHitArea`（14pt 连续圆角、四边内缩 2pt，与 `PopoverCardBackground` 圆角一致）。除边缘 2pt 外，非编辑态整卡 `.highPriorityGesture(LongPressGesture(0.5s, maximumDistance: 24))` 任意位置长按可进编辑态；编辑态整卡透明层 + `DragGesture(minimumDistance: 6)` 任意位置按住即可拖。六张非常驻卡全部走 `editableCard`；底部 20pt hover 热区不受影响。
- **hover 渐变带的绘制出口**：`JuiceTheme.swift` 的 `JuiceFooterHintSurface`（与 `JuiceChromeBar` / `JuiceMaterialLayer` 并列）只在 `if isFooterHovering` 里和文字一起出现：`clear → JuiceTheme.ocean.opacity(0.09 / 0.16)` 垂直渐变 + 底边 1pt 细线，`.allowsHitTesting(false)`，深浅色分别给 alpha；守单一绘制出口约定，L0–L3 固定色阶不变。`hoverHint` 为 `ZStack` 默认居中 + `.transition(.opacity)` + `onHover` 的 `withAnimation(0.15s)`；`LazyVStack` 下 padding 为 `isEditingCards ? 11 : 2`。渐变带与拖动落点高亮线为蓝色 `ocean`。

### 验证

- 全量 `swiftc -typecheck`（`Juice/**/*.swift`，不产出二进制）在早期改动中均 Exit 0；后续改动直接以完整构建 Exit 0 验证。`Juice/DefaultsKeys.swift`、`Juice/Views/DashboardPopoverView.swift`、`Juice/Views/JuiceTheme.swift`、`Juice/Views/Settings/GeneralSettingsView.swift`、`Juice/Views/Settings/DashboardSettingsView.swift`、`Juice/Views/Settings/ChargingSettingsView.swift` 均通过。
- **预览构建（11-09，0.6.1.1 / 22）与发行构建（0.6.1.2 / 23）均通过**：`zsh BuildSupport/build_app.sh` 全部 Exit 0（预览日志 `/tmp/juice-build-20261109{-1..9}.log`、发行日志 `/tmp/juice-build-0.6.1.2.log`，单次约 22–24s）。`Dist/Juice.app` 为 0.6.1.2 / Build 23，`codesign --verify --deep --strict` Exit 0（ad-hoc 签名，未公证）。最新产物字节核查：新串（`访问仪表盘`、`Juice 仪表盘`、`选择仪表盘顶部显示的系统与电池时间信息。`、英文 `Choose the system and battery readouts shown at the top of the dashboard.`、`colorEnergyFlow`、`Color Energy Flow`、`Dashboard Access`、`Power Source`、`showBatteryHealthCard`、`dashboardCards`）均在；旧串（旧副标题、`dockGreen`、硬编码 `Capacity & Lifespan` / `Energy-Intensive Apps`）均为 0。`Juice/` 下零警告，唯一警告来自第三方 `Vendor/Defaults/Sources/Defaults/SwiftUI.swift:229` 的 `onChange(of:perform:)` deprecated。
- **实机验收全部通过（无问题）**：本机（macOS 15.8.2）已核对上述仪表盘编辑态、dock 显隐/居中/横滑、整卡长按与拖动排序、hover 渐变带、命名统一、文案本地化与设置页迁移等全部改动。原待验收清单各项均通过——最大风险 `highPriorityGesture` 未吞掉卡片内 Picker / 四个养护按钮 / 三个保护按钮短按；「访问仪表盘」可打开独立窗口；六枚胶囊横滑、实色 `ocean` 配白字在深浅色下对比度与辨识度正常；「彩色能量流」移出后可从 dock 恢复且面板高度/滚动正常；编辑态整卡拖动落点与减号点击有效；hover 渐变带淡入淡出与 2pt↔11pt 切换面板高度无跳动；dock 仅剩 1–2 枚时居中、点掉一枚居中↔滚动切换无跳动或裁切；「已完成」padding 10pt 点击区够用；「状态信息」新副标题中英译文正确；dock 胶囊上下留白对称、与提示文字间距自然；六张非常驻卡任意位置（含标题行 Spacer/padding 空白）长按均进编辑态、边缘 2pt 不触发、容量卡 Picker 区域长按有效、Button/Picker 短按未被 contentShape 吞掉、实色蓝胶囊配白字可读性达标。
- **发行打包**：`zsh BuildSupport/make_dmg.sh` Exit 0，输出 `Dist/Juice-0.6.1.2.dmg`（卷名 `Juice 0.6.1.2 (build 23)`，3.6M），`hdiutil verify` 结果为 VALID；`Dist/Juice.app` 主二进制约 7.8M，`Juice.icns` 与 `BuildSupport/Juice.icns` 一致。DMG 仍为 ad-hoc 签名，仅适合本机 / 受信分发。

## [0.6.1.1]-2026-11-07

### 修复

**编译与构建**

- **首次编译失败**：`@Observable` 展开报 `declaration name 'shouldNotifyObservers' is not covered by macro 'Observable'`。根因是 Swift 6.2.4 搭配 macOS 15.x SDK 的 Observation 宏缺陷，不是业务源码问题。`BuildSupport/build_app.sh` 从硬编码 `MacOSX15.5.sdk` 改为 `xcrun --sdk macosx --show-sdk-path` 动态取最新 SDK，部署目标仍保持 macOS 14.0。
- **`.app` 图标缩略图陈旧**：反复重建 bundle 后 Finder / IconServices 缓存未刷新。构建脚本末尾增加 `touch` 与 `lsregister -f` 重新登记。

**仪表盘显示与交互**

- **仪表盘显示开关无效果**：`showXXX` 偏好只被零引用的旧 `Juice/Views/MenuBuilder.swift` 消费，实际面板 `DashboardPopoverView.swift` 没有读取。改为在真实仪表盘用 `@Default` 门控各区块，`showPowerDistribution` 默认值改为 `true` 以保持原有观感。
- **功率流图导线左右溢出**：面板加宽后两列节点仍贴齐卡片边缘，且导线端点插进已改为半透明的节点内。新增 `maxNodeGap = 72` 让两列整体居中，新增 `flowEndInset = 6` 让端点停在节点外侧，`wireInset` 随间距自适应防止导线反向；`.clipped()` 只加在 `Canvas` 上，避免裁掉节点阴影。
- **导线箭头未对齐**：箭头尖端原本绑在 `end.x - 1`，端点内缩后箭头悬在节点外。新增 `arrowTipX` 参数链（`body → drawFlows → 6 处 drawFlow`），尖端对齐右列节点左边缘，底边与线终点重叠 1pt。
- **快速连点状态栏图标导致仪表盘不渲染 / 位置漂移**：`togglePopover` 不防重入，原 `popover.isShown` 在显示/关闭动画期间不可靠。已新增主线程 `isPresenting` 过渡锁丢弃重复点击（`StatusBarManager.swift`）；该机制的载体随后随 NSPopover 弃用（见下条）由 `menuPanel.isVisible` 判断替代。

**外观与状态栏**

- **界面始终为暗色**：删除 4 处强制暗色（`DashboardPopoverView.swift` 的 `.preferredColorScheme(.dark)`、`StatusBarManager.swift` 两处与 `SettingsWindowController.swift` 一处的 `.darkAqua`），界面改为跟随系统外观（现为「外观」设置，见「新增」）；补齐 `JuiceChromeBar` 与 `PopoverCardBackground` 的浅色分支。
- **双屏时非活跃屏幕的状态栏图标不变淡**：`Juice/StatusBarManager.swift` 把 `button.image = nil` 改为 `button.image = NSImage()` 空占位图。自定义 `NSHostingView` 原本不会触发系统的 inactive-display 变淡处理；多屏菜单栏是同一视图的 clone，不能靠自行判断活跃屏幕改透明度。
- **菜单栏弹窗顶部的系统箭头（chevron）无法消除**：`NSPopover` 的 `hasFullSizeContent = true` 在实机（含 `popover.appearance = nil`）均无效，箭头是 AppKit 强加的 chrome。最终弃用 `NSPopover`：主菜单改为复用既有 `JuicePreviewPanel` 无边框 `NSPanel`（borderless、透明背景、圆角 15、`.floating`），`presentMenuPanel` 按屏幕坐标把面板锚定到状态栏图标正下方（顶边固定 `buttonFrame.minY - 4`、随内容高度向下生长），外部点击（local + global 鼠标监听，排除状态栏按钮矩形防止「关闭→重开」翻转）与图标点击均可靠关闭。同时删除 `popover` 实例、`configurePopoverShell`、`preparePopoverContentIfNeeded`、`popoverDidShow/DidClose` 与 `NSPopoverDelegate` 协议；`togglePopover` / `showDashboardWindow` / `showPopoverForPreview` 全部改走 `menuPanel`，`applyContentHeight` 同步面板尺寸并重锚顶边。已实机确认尖尖彻底消失（`StatusBarManager.swift`）。

### 新增

**仪表盘功能与图标**

- **四个功能卡片显示开关**：容量与寿命趋势、当前耗电 App、快捷养护、自动保护。分别新增 `Defaults.Keys`、设置页「面板模块」开关与仪表盘条件渲染，默认全部开启；隐藏卡片后面板高度自动收缩。
- **状态栏电池图标重绘**：按 macOS 15 单色 template 风格绘制 —— 透明内部、`.primary` 描边与填充、右端凸起、反色的数字与充电标记；仅低电量与低电量模式使用状态色。
- **恢复仪表盘容器背景采样**：`StatusBarManager.swift` 三处 `makeDashboardRootView(canSampleBackdrop:)` 由 `false` 改回 `true`（主菜单无边框面板 / 独立主菜单窗口 / 预览面板），使 `usesBackdropMaterial` 生效、L0 走 `NSVisualEffectView(.popover, .behindWindow)`。设置窗口仍由 `SettingsView.swift` 强制 `false`，视觉无变化；`JuiceSettingsBackground` 与诊断读数不动。

**外观与材质**

- **「外观」卡片新增 自动 / 浅色 / 深色 分段控件**（全局生效）：新增 `AppAppearance` 枚举（auto / light / dark，默认 auto）与 `appAppearance` Defaults key，本地化补「外观模式 / 自动 / 浅色 / 深色」；SwiftUI 侧 `DashboardPopoverView` / `SettingsView` 根视图 `.preferredColorScheme`，AppKit 侧 `JuiceBackdropMaterial` 玻璃按 `appAppearance` 设 `NSAppearance`（`JuiceTheme.swift` 新增 `AppAppearance.nsAppearance` 扩展），独立主菜单窗口 / 预览面板 / 设置窗口同步设置 `window.appearance`。
- **仪表盘类液态玻璃材质（macOS 15 及更早）**：参考 `github.com/kubai087/glasswork` 的分层思路，只移植能用 SwiftUI 自绘的静态部分，不含真实折射与色散。`JuiceTheme.swift` 新增 `JuiceGlassTokens`（边缘光主旋钮 `0.20`、`rimWidth 40`，其余层按原型系数联动）与 `JuiceGlassOverlay`（边缘增厚 `RadialGradient`、内缩柔光、顶部高光、左上/右下 1pt 角向渐变描边）；`JuiceLevelSurface` 在 tint 之后叠该层，并以 `!JuiceReadability.supportsSystemMaterial` 保证 macOS 26+ 只走系统 `glassEffect`、不双份叠加；`.clipShape(shape)` 保留。blur / saturation / brightness 仍由系统材质决定、App 不可调；dispersion / 真折射未实现（需实时 backdrop 纹理与屏幕录制权限）。

### 变更

**界面材质与外观**

- **界面材质与外观**：材质由 macOS 决定，app 只承诺文字可读性，不再提供多档材质选择器；设置页为「外观」卡片（「自动 / 浅色 / 深色」分段控件 + 「始终使用不透明背景」开关），未恢复旧四档 Picker。
  - `Juice/Views/JuiceTheme.swift`：`JuiceSurfaceTokens.color(_:scheme:)` 为固定中性色阶（亮 `#F4F5F6 / #F8F8F8 / #FCFCFC`，暗 `#232326 / #28282B / #2D2D31`，L1−L0、L2−L0 差值恒定）；`JuiceLevelSurface` 为唯一绘制入口，可采样背景且未被强制不透明时 L0 走真玻璃（macOS 26+ 用 `glassEffect(.regular)`，macOS 15 及更早用 `NSVisualEffectView(.popover, .behindWindow)` 叠加自绘玻璃近似层，见「新增」），设置窗口 / 系统「降低透明度」/ app「始终使用不透明背景」走实体；`glassTint` 亮 `white .14` / 暗 `rgb(30,30,34) .24`、`controlFill` 用于 L4 控件。
  - 容器能力用 SwiftUI Environment 标志 `juiceCanSampleBackdrop` 表达：原 `NSPopover` 为 `true`，随 NSPopover 弃用（见「修复」）曾全部改为 `false`；本轮又把仪表盘的三个容器（菜单面板 / 独立窗口 / 预览面板）恢复为 `true`（见「新增」），设置窗口仍由 `SettingsView.swift` 保持 `false`。
  - 去噪：`JuiceCard` 去掉卡片阴影只留 1pt 中性描边；`SettingsView` 顶栏去阴影只留 1pt 底线；`DashboardPopoverView` 页眉 / 页脚透空，L0 玻璃直接透上来，只留 1pt 中性分隔线；`FooterButton` 用 `controlFill`（亮 `white .24` / 暗 `white .055`）。
  - 一次性迁移 `JuiceMigration.migrateMaterialPreferenceIfNeeded()`（旧 `interfaceMaterialStyle: solid` → 新 `forceOpaqueBackground` 开启）；诊断字段改为 `readabilityStrategy` / `readabilitySource` / `forceOpaqueBackground`。
- **header 时间串上移**：「系统运行时间」「电池剩余时间」从 `statusHero` 卡片移到 header 大标题下方，最终 **10 pt + `.secondary` 灰字**；`statusHero` 仅保留充放电状态行。header 主标题字号 20 pt、垂直 padding `top 10 / bottom 10` 不变。
- **右上角三个 `FooterButton`（刷新 / 设置 / 退出）图标改 `.secondary` 灰字**，与时间串同灰。
- **「外观」卡片副标题文案**：`JuiceReadabilityStrategy.detail` 的 `.compatible` 改为「macOS 26 以前的系统，仪表盘使用类液态玻璃材质；升级到 macOS 26+，自动使用系统液态玻璃材质。」，删去原「可采样桌面背景」这一尚未实机验证的断言；`.systemMaterial` 同步把「系统材质 / 自动采用」统一为「系统液态玻璃材质 / 自动使用」。中英双语各两句（共 4 条字符串），`.opaque` 文案与 badge 短标签不变。

**仪表盘与设置页**

- 仪表盘宽度 `408 → 400`（`DashboardLayout.width`）；高度上限 `DashboardLayout.maxHeight`  `720 → 800` （最大值而非固定值，超过滚动、不足取实际值）。
- **设置页「状态信息」卡重排**：电源来源 → 系统运行时间 → 电池剩余时间（原「剩余使用时间」改名，删除旧开关），本地化删「剩余使用时间」、补「电池剩余时间」。
- **删除设置页「高级」tab**：`SettingsTab` 移除 `advanced`，设置页现为 通用 / 仪表盘 / 充电管理 / 计划与自动化 / 诊断 / 关于 六项；原「高级」页功能（登录时启动、主菜单呼出等）移入「通用」tab（`SettingsView.swift` / `GeneralSettingsView.swift`）。
- 仪表盘指标行「温度」改名为「电池温度」。
- 状态栏电池图标尺寸：本体 `19 × 11`（`insideIcon` 整体 `27 × 13`），百分比字号 12 pt。
- 充电时功率流图仍使用 136 pt 三节点布局，超出上限允许滚动。

**应用图标**

- **应用图标按 Apple macOS 模板重制**：`BuildSupport/generate_icon.swift` 在 1024×1024 画布中把原 896pt 绘制空间（圆角底板 `insetBy(dx: 64, dy: 64)`）整体重映射到 824×824 居中框，即四边各留 100pt（Apple 模板比例），原绘制坐标一律不动；脚本经 `lockFocus()` 在 Retina 下按 2× 超采样输出 2048px PNG。`BuildSupport/Juice.icns` 由标准 10 档 iconset（`icon_16x16.png` … `icon_512x512@2x.png`）重新 `iconutil -c icns` 生成，补齐此前缺失的 `ic10` 1024×1024 档（原 `ic14` 误放 512×512），各档均从 2048px 主图直接下采样。同一 alpha 边界口径下，含投影的可见边界由 488/512 ≈ 95.3% 收敛到 898/1024 ≈ 87.7%（圆角底板本体 824/1024 = 80.5%），不透明像素由 85.5% 降到 72.5%，解决启动台里图标比其它 App「大一圈」的观感；1024 档为原生分辨率而非从 512 放大。原文件备份于 `/tmp/Juice.icns.bak-1794064487`。构建时仍由 `BuildSupport/build_app.sh:227` 拷入 bundle。

**原型与文档**

- **三份 HTML 原型对齐现行方案 + `new-glass.html` 改名 `gross-glass.html`**：以 `liquid-glass-proposal.html` 的定稿参数为基准，按「现状对齐」保留历史对照骨架与表格、不丢信息。`gross-glass.html`（原 `new-glass.html`）把「方案 A」一侧改为 0.6.1.1 真实状态：删除 L1 底栏节点与旧 `.footer` CSS、刷新 / 设置 / 退出三个 25×20 控件移到 header 右上角并新增 `.hdr-actions` / `.timestr`、补 `JuiceGlassTokens` 参数、更新层级表 / `CHANGES.a` / readout 文案；`readability-strategy.html` 把色阶 token 与 JS `LEVELS` 改为亮 `#F4F5F6 / #F8F8F8 / #FCFCFC`、暗 `#232326 / #28282B / #2D2D31`，并把提案中「未改动产品代码 / 未执行构建 / 不做 DMG / 不定新版本号 / 仪表盘不再透桌面」等过时结论就地更正。两份顶部均加「现行方案 · 0.6.1.1 / Build 22」横幅。遗留的 4 处旧文件名注释引用（`liquid-glass-proposal.html:9` 与 `JuiceTheme.swift:26 / 40 / 79`）已随后同步为 `gross-glass.html`（纯注释，未改逻辑）。随后按用户要求删去 `readability-strategy.html` 中已无用的部分：整节「09 实施步骤」（9 条已全部完成）、07 设置页信息架构表格的「改版前（历史）」列（改为现行 0.6.1.1 单列清单）；「10 验收标准 / 11 风险与边界」重编号为 09 / 10，横幅与 foot 的提案式措辞改为已落地表述，08 补上真实实现 `JuiceMigration.migrateMaterialPreferenceIfNeeded()`。交互原型与 01–06 决策依据保留，文件由 533 行收敛到 513 行、章节 01–10 连续。三份 HTML 均不参与构建，本轮未编译、未重出 DMG。
- **`liquid-glass-proposal.html` 补上 glasswork 来源链接**：lede 中的「glasswork」与「许可」条目均改为指向 `https://github.com/kubai087/glasswork` 的外链（`target="_blank" rel="noopener noreferrer"`），许可条目另补 `<code>github.com/kubai087/glasswork</code>` 明文仓库地址；新增 `a` / `a:hover` 样式（沿用 `--accent`、1pt 下划线、hover 降透明度）。MIT 可用与「macOS 壁纸素材 © Apple 不在许可内、原型背景为 CSS 自绘渐变」的说明保持不变。纯静态文档改动，不参与构建，未编译、未重出 DMG。
- **README 中文化 + 补 0.6.1.1 发行说明**：原英文 `README.md` 原样另存为 `README_en.md`；新的中文 `README.md` 按 app 内术语（巡航 / 补电 / 充电上限 / 高温保护 / 修复控制服务 / 仪表盘等）完整翻译，保留全部章节、代码块与链接，并在版本段落最前面补「版本 0.6.1.1（Build 22）」一节（依据 `[0.6.1.1]` 内容、参考 6.1 段落写法）。新建 `BuildSupport/release-notes-6.1.1.md`，沿用 `release-notes-6.1.md` 的「更新内容 / 安装与升级 / 验证范围」结构与面向用户的措辞；「安装与升级」如实写明当前只有本地 `Dist/Juice-0.6.1.1.dmg`、尚未发布 GitHub Release，未编造 arm64 DMG / ZIP / `SHA256SUMS-0.6.1.1.txt`。纯文档改动，不参与构建，未编译、未重出 DMG、未提交 / 推送 / 打标签 / 发布 Release。

**版本与更新**

- **清理写死的旧版本兜底**：`AboutSettingsView.swift:200` 的 `appVersion` 与 `UpdateService.swift:224` 的 `currentVersion` 在 `Bundle.main` 读不到 `CFBundleShortVersionString` 时原回退为硬编码 `6.0.1`，现统一改为 `development`，与 `DiagnosticCenter.swift:291/294` 已有写法一致；版本真源从此只有 `BuildSupport/Info.plist`。`UpdateService.swift:454-461` 的 `runVersionSelfTest()` 中 `6.0.1` 等字符串是版本比较测试数据，按约定保留原值。正常 app bundle 读得到 0.6.1.1，兜底不生效；非 bundle 环境（SwiftUI 预览 / 单测 / 裸可执行文件）下 `versionComponents("development")` 会解析为 `[0]`，`isVersion` 因而把任何远端版本判为更新、User-Agent 变为 `Juice/development`，该路径随后已加 gate 消除（见下条）。
- **彻底消除非发行构建的更新误报**：`UpdateService.swift` 新增 `private var verifiedBundleVersion: String?`，用现成的 `isStableNumericVersion` 校验 `CFBundleShortVersionString`，plist 缺失或值非法都返回 nil；`currentVersion` 仍回退 `development`，只供「关于」页徽章与 User-Agent 显示。`performCheck` 在 `--update-preview` 与 `isBusy` 之后加 gate：拿不到可信版本时自动检查静默跳过（不发请求、不改 phase、不弹提示），手动检查设 `.failed` 并弹出「无法读取当前应用版本，已跳过更新检查。」；版本比较改用 `localVersion` 而非 `currentVersion`。`fetchLatestRelease()` 与正式路径的 `presentUpdatePrompt` 都只在 `performCheck` 内，因此 gate 覆盖了手动检查、启动后检查与每 6 小时定时检查，四处 `User-Agent: Juice/\(currentVersion)` 在 gate 之后的网络路径上已不可达。`--update-preview` 的显式调试预览保留在 gate 之前，不受影响。`xcrun swiftc -frontend -parse` 语法解析通过；已由本轮完整构建与重出 DMG 收口（见「构建与验证」）。

### 构建与验证

- **版本号升级到 0.6.1.1 / Build 22**：`BuildSupport/Info.plist`、`BuildSupport/ReaderInfo.plist` 的 `CFBundleShortVersionString` 与 `Juice.xcodeproj/project.pbxproj` 六个构建配置的 `MARKETING_VERSION` 统一为 `0.6.1.1`；`CFBundleVersion` / `CURRENT_PROJECT_VERSION` 统一递增为 `22`。`AGENTS.md` 的当前版本声明同步更新。历史文档（`README.md`、`BuildSupport/release-notes-6.1.md`、`CODEX_HANDOFF.md`、`maintenance-test-notes.md`、`administrator-install-notes.md`）与 `UpdateService.swift` 里针对 6.1 的版本比较测试数据保留原值。已完整构建并输出 `Dist/Juice-0.6.1.1.dmg`（0.6.1.1 / Build 22）；`[未发布]` 已归档为 `[0.6.1.1]`，发行说明见 `BuildSupport/release-notes-6.1.1.md`；未提交 / 推送 / 打标签 / 发布 Release。
- **编译警告**：现仅剩第三方 `Vendor/Defaults/Sources/Defaults/SwiftUI.swift:229` 的 `onChange(of:perform:)` 在 macOS 14 已弃用（上游代码，未改动，不影响产物）。`SystemAppearanceMonitor.currentSystemIsDark()` 原误标 `nonisolated` 却读取 main-actor 隔离的 `NSApp.effectiveAppearance`，产生两条 `main actor-isolated` 警告；已去掉多余的 `nonisolated` 并加注释说明隔离边界（保留供 KVO 回调使用的 `isDark(_:)` 的 `nonisolated`），运行时行为不变。修正后重新构建 Exit 0、该警告归零，耗时约 20 秒。`nm` 已确认 `JuiceGlassTokens` 相关符号进入可执行文件。
- **2026-11-08 完整构建与重出 DMG（收口本轮全部源码改动）**：`zsh BuildSupport/build_app.sh` Exit 0，日志中 `error:` 计数为 0，仅剩上游 `Vendor/Defaults/Sources/Defaults/SwiftUI.swift:229` 的 `onChange(of:perform:)` 弃用警告；`codesign --verify --deep --strict` 通过。产物 `Dist/Juice.app` 的 `Info.plist` 为 0.6.1.1 / 22，`Juice.icns` 与 `BuildSupport/Juice.icns` 完全一致（702747 字节），体积 9.9M；`strings` 已确认本轮新增的 gate 提示文案进入可执行文件。`zsh BuildSupport/make_dmg.sh` Exit 0，重新生成 `Dist/Juice-0.6.1.1.dmg`（3.5M，卷名 `Juice 0.6.1.1 (build 22)`），`hdiutil verify` 结果为 VALID。上方各条中「本轮未编译 / 未重出 DMG」均为写该条当时的状态：三份 HTML 与 README / 发行说明不进入 bundle，两处 Swift 源码改动（硬编码兜底清理、更新检查 gate）已随本次构建进入产物。DMG 仍为 ad-hoc 签名，仅适合本机 / 受信分发；未提交 / 推送 / 打标签 / 发布 Release。
- **26+ 验证缺口**：类型检查与构建通过不能替代实机验收。当前实机 15.8.2 可验收仪表盘的 `.popover` 毛玻璃与自绘玻璃光效、设置页 / 仪表盘层级与「始终使用不透明背景」开关；macOS 26+ 的 `glassEffect` 系统材质、以及本轮「26+ 不叠自绘层」的分支表现，仍需在 26 环境实机核对。
