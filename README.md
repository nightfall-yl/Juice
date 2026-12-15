# Juice

> 英文版见 [README_en.md](README_en.md)。

Juice 是一款面向 Apple Silicon MacBook 的独立开源 macOS 菜单栏应用。它监测电池与供电数据，并可在用户明确授权的特权后台服务辅助下管理底层充电控制。

支持从官方 GitHub Releases 页面安全地进行后台更新：启动后以及此后每六小时检查稳定版，校验 GitHub 提供的 SHA-256 摘要、应用签名、bundle 标识、版本与 arm64 架构，再通过具备回滚能力的后台服务替换已安装的应用。

## 版本 1.0.0（Build 1）

Juice 派生自 [Aidente](https://github.com/buffoons8-sketch/Aidente)，引入 [battery-time-menubar](https://github.com/nicholaspsmith/battery-time-menubar) 的 BatteryGlyph 菜单栏电池绘制；底层基于 GPL-3.0 开源项目 [Stasis](https://github.com/srimanachanta/Stasis)，另使用 [SMCKit](https://github.com/srimanachanta/SMCKit) 与 [Defaults](https://github.com/sindresorhus/Defaults)。在此基础上面向 Apple Silicon 大幅升级 UI，新增外设 / 蓝牙硬件电量监控与全新菜单栏充电图标，版本重置为 1.0.0。

**品牌与版本**

- 产品全量更名为 Juice：显示名、bundle id、Swift 模块与类型前缀、服务标签、签名身份与仓库 URL 一并切换；GitHub 仓库为 `nightfall-yl/Juice`。
- 版本号重置为 1.0.0（Build 1），bundle id、服务标签与签名身份全部采用 Juice 的新标识，作为全新软件从零开始。

**外观**

- 应用图标改用 Juice 形象：85% 三段渐变绿电芯 + 五官 + 分层黄吸管喝水。
- 菜单栏电池改由 BatteryGlyph 按 drawing-handler `NSImage` 实绘，副屏保持原生清晰度；充电时接入 Volta 吸管喝水动画，随「减弱动态效果」停止。读数样式与电量百分比位置设置继续生效。
- 移除设置页「关于 → 法律与开源」中的商标声明，开放源代码文案标明 fork 来源 Aidente 与 battery-time-menubar。

**仪表盘**

- 新增「外设」卡：横向列表展示已连接蓝牙配件的剩余电量，融合系统蓝牙、配件电源注册表与 BLE 三路数据源，事件驱动刷新，离线设备整行不显示。

**充电控制**

- 充电策略持久化与开机恢复：关闭「关闭应用时停止充电管理」时把策略快照写入 root 偏好域，开机由独立 LaunchDaemon 一次性恢复。
- 冷启动控制状态误报修复：断开策略与健康检查延后 2 秒，瞬时通信错误做一次重试，不再把启动瞬间的建连失败固化为「控制未生效」。
- 新增可选自签名证书签名脚本 `BuildSupport/setup-signing.sh`，签名按「bundle 标识 + 证书指纹」锚定，跨版本保留蓝牙等 TCC 授权；未配置时仍退回 ad-hoc 签名。

详见 [更新日志](CHANGELOG.md) 的 [1.0.0] 区块。历史 0.6.1.x 发行说明见 `BuildSupport/release-notes-*.md`。

## 系统要求

- Apple Silicon MacBook
- macOS 14 或更高版本
- 使用充电控制功能需要管理员授权

不安装特权后台服务也可使用监测功能。不受支持的控制项会被停用，而不是强制执行。

## 固件更新与充电控制

部分 Apple Silicon 机型无法再通过第三方工具写入底层 SMC 充电控制键，原因是**固件**收紧了这些私有接口的访问授权：从固件 20457.0.125.0.2（对应 macOS 27 开发者测试版 4）起，连 root 运行的服务也会收到「未授权」。这是系统层面的变化，同类限充工具（AlDente、batt、Battery Toolkit 等）都受影响，并非 Juice 独有。

- 常规 macOS 26（Tahoe）固件上，现有充电控制不受影响。
- macOS 27 及搭载同款新固件的系统可能受影响；macOS 26.7 也被认为很可能同样受影响，但尚未得到验证。

受影响的机器上可能出现：

- 设置充电上限后不生效，电池仍充至 100%
- 暂停充电、放电、校准与巡航等控制失效
- 应用报告「充电控制未生效」

Juice 1.0.0 尚未适配通过系统原生充电上限供电的固件路径。遇到上述情况时，可在 系统设置 → 电池 中使用 macOS 自带的「充电上限」（提供 80 / 85 / 90 / 95 / 100% 档位）限制充电。Juice 的电池监测、功率分配、健康度与容量历史、外设电量等功能不受影响，仍可正常使用。

如果需要在新固件上继续尝试充电控制，可以关注上游项目 [Aidente](https://github.com/buffoons8-sketch/Aidente)：其 6.2 版本已通过 macOS 原生充电上限适配部分新固件。是否可用仍取决于具体机型与固件版本，不保证能够解决。

底层充电控制依赖私有接口，未来的固件与系统更新可能进一步改变其行为；充电控制是否可用以应用实际报告为准。

## 功能

- 可设定的充电上限
- 巡航区间，减少频繁微量补电
- 自动放电或一次性放电
- 补电至 100%
- 可断点续行的多阶段电池校准：
  - 充至 100%
  - 放电到设定的低电量
  - 再充至 100%
  - 满电保持
  - 恢复原充电上限
- 高温保护，带五分钟迟滞
- 硬件电量与 macOS 电量
- 按满充容量与设计容量估算、精确到一位小数的电池健康度
- 以 mAh 显示设计容量、当前容量与估算满充容量
- 自首次运行起长期记录容量历史，每天一个数据点
- 容量历史图表支持 30 天、一年与全部时间范围
- 电池健康、循环次数、温度、电压、电流与功率
- 功率分配图
- 功率分配图节点内实时显示适配器与电池的电压 / 电流
- 充电上限卡片内紧凑显示当前充电器协议 / 电压 / 电流 / 功率
- 仪表盘可直接开关高温保护、睡眠时暂停充电与巡航
- 仪表盘「外设」卡：列表展示已连接蓝牙配件的剩余电量，融合系统蓝牙、配件电源注册表与标准 BLE 三路数据源，事件驱动刷新，离线设备不显示
- 受支持机型上的 MagSafe 指示灯状态
- 睡眠时暂停充电
- 可选：退出 Juice 后保持充电状态，策略持久化并在开机后自动恢复
- 达到充电上限前阻止睡眠
- 按计划执行充电上限、补电、校准、暂停与放电任务
- 菜单栏电池图标按 BatteryGlyph 实绘，充电时播放 Volta 吸管喝水动画（开启「减弱动态效果」时停止）；电量百分比可选不显示或显示在图标旁
- 登录时启动，以及可自定义的菜单栏 / 仪表盘显示
- 跟随系统语言，并可即时切换中文 / 英文
- 可选的液态玻璃外观：在 macOS 26/27 上适配系统材质，在更旧的 macOS 上回退为兼容的半透明效果
- 从 macOS 应用元数据读取当前耗电 App 名称，兼容 Unicode
- 兼容 Apple 快捷指令的 URL 操作
- 可选开启的问题记录，附带可复制的支持 ID
- 一键在本地生成诊断 ZIP，自动做隐私脱敏
- 可选的崩溃报告收集，以及需单独同意才包含的耗电 App 名称
- 按需使用的内置 CLI，不额外常驻进程
- 隐藏菜单栏图标后，重新打开 app 时显示独立仪表盘窗口
- 对官方 GitHub Releases 稳定版进行自动与手动更新检查
- 一键后台下载、校验、安装并重启应用
- 替换或重启失败时回滚到上一个应用版本

## 安装

把 `Juice.app` 拖入 `/Applications`，打开后在 设置 → 充电管理 中开启「管理充电」，再完成管理员授权安装。以后升级或替换应用时，若已开启「管理充电」，Juice 会在启动时自动提示重新授权，点击「立即重新授权」并通过 macOS 管理员弹窗完成即可。

本地分发包为 ad-hoc 签名，未经 Apple 公证。若首次启动被 Finder 拦截，右键点击应用并选择「打开」。

## 快捷指令 URL

在「快捷指令」中使用「打开 URL」操作，传入以下之一：

```text
juice://set-limit?value=80
juice://top-up
juice://calibrate
juice://pause
juice://discharge?value=70
juice://resume
```

## 诊断与命令行工具

打开 设置 → 诊断，可开始问题记录会话或导出诊断 ZIP。默认包不含耗电 App 名称，也不会收集账户名、序列号或网络配置。

可选的命令行工具位于：

```text
/Applications/Juice.app/Contents/Resources/juice
```

它可以查看状态，或触发与图形界面相同的 URL 操作：

```text
juice status
juice limit 80
juice pause
juice resume
juice dashboard
juice diagnostics
```

## 从源码构建

仓库内附有其开源依赖的固定副本，无需联网下载包即可构建：

```text
chmod +x BuildSupport/build_app.sh
BuildSupport/build_app.sh
```

产物为 `Dist/Juice.app`。

构建后运行 `zsh BuildSupport/test_charging.sh`，可在不依赖硬件的情况下执行充电策略与有序写入的回归测试。用 `Dist/Juice.app/Contents/MacOS/Juice --render-status-icons=/tmp/Juice-icons.png` 以 3 倍尺寸渲染生产状态栏图标。

## 安全说明与卸载

卸载前，请在 设置 → 充电管理 中关闭「管理充电」。这会注销特权后台服务，并恢复默认的充电、适配器与 MagSafe 指示灯状态。

底层 SMC 控制属于私有接口，未来的 macOS 版本可能变更。请自行承担使用风险，校准过程中保持充电器连接。

## 许可与署名

Juice 派生自 Aidente、底层基于 GPL-3.0 的 Stasis 项目，因此采用 GPL-3.0 许可；其中 BatteryGlyph 菜单栏电池绘制引入自 battery-time-menubar（MPL-2.0）。参见 `LICENSE`、`LICENSE-MPL-2.0` 与 `THIRD_PARTY_NOTICES.md`。

