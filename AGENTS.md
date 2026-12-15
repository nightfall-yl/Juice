# Juice 项目接手约定

- 开始工作先阅读本文件与 `CHANGELOG.md` 的未发布区块，再查看实际 Git 状态与相关实现。6.x 时代的历史记录已归档：`Archive/UPSTREAM_HISTORY.md`（源自上游 Aidente，保留原文）与 `Archive/JUICE_OPTIMIZATIONS.md`（Juice 自身优化），仅在需要溯源时查阅，其中的实测与版本描述不代表当前状态。
- 使用中文与用户交流，保留未提交的修改；不要重置、覆盖或重新克隆来替代此工作目录。
- 当前版本为 1.0.0 / Build 1。只有用户决定发行时才定新版本；未经请求不要提交、推送、打标签或发布 GitHub Release。
- 这是独立实现，不修改或复用 AlDente 的闭源程序、证书、激活逻辑。
- 不关闭 SIP、全局 Gatekeeper 或降低 XPC 身份校验。管理员密码只能由 macOS 系统弹窗接收。
- 编译与逻辑测试通过不能代替实机充电、睡眠/唤醒验证；明确区分确认结果、推断和未验证事项。
- 构建使用 `zsh BuildSupport/build_app.sh`；充电回归使用 `zsh BuildSupport/test_charging.sh`（依赖构建产物）。
- 替换已安装应用、安装/卸载后台服务或进行主动充放电、睡眠测试前，与用户协调；不要把带安装副作用的服务检查当成只读诊断。

## 编码规范

**通用**

- 代码正确性与清晰优先，除非另有说明，速度与效率是次要目标。
- 不写组织性或复述代码的注释；注释只用来解释「为什么」这样写，且原因必须是不直观或棘手的。
- 功能优先在现有文件实现，除非是新的逻辑组件；避免拆出大量小文件。
- 可能失败的异步操作，错误要传播到 UI 层，让用户得到有意义的反馈。
- 未经明确要求，不做创造性添加。
- 变量名用完整单词，不用缩写（如用 `queue` 而非 `q`）。

**架构与 SMC 交互**

- 组件拆分：主 App（UI / 业务逻辑）与特权 Helper（系统 / 硬件访问）分离。
- SMC 限制：所有与 SMC 交互的命令都必须在特权 Helper 内执行，主 App 只能通过 XPC（IPC）请求这些操作。
- 库使用：Helper 内所有 SMC 操作使用 `SMCKit` 依赖，通过 `SMCKit.shared` 访问，键用字符串字面量（如 `try SMCKit.shared.read("B0TE")`）。

**Swift 与 SwiftUI**

- 安全：避免强制解包 `!`，用可选绑定（`if let` / `guard let`）或 `throw` 传播错误。
- 并发：优先 Swift 结构化并发（`Task`、`async` / `await`），不用 GCD 或 completion handler。
- UI 更新：所有影响 UI 的状态变更必须在 `@MainActor` 上执行。
- UI 框架：所有界面用 SwiftUI。
- 目标平台 macOS 14.8+ 与 Swift 6+，并发特性按此平台实现与优化。
