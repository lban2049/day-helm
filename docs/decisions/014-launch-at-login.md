# 014. 开机自启动机制选型与配置持久化

- 状态：已采纳
- 日期：2026-11-30

## 背景

DayHelm 作为菜单栏常驻与全天后台采集工具（AX 标题、可选屏幕快照与配额监督），需要支持在 macOS 用户登录时自动启动，并允许用户在设置界面中自由开启或关闭该开关，避免每次重启 Mac 后漏记当天前半段专注与活动数据。

工程现实约束如下：
1. 生产安装包由 `scripts/install-app.sh` 复制到 `/Applications/DayHelm.app`（不可写时回退 `~/Applications/DayHelm.app`），并使用本机 `"Stage0 Local Code Signing"` 证书或 ad-hoc（`-`）签名，未经过 Apple Developer ID 公证；每次升级都会替换 `.app` 包并重新签名，导致二进制 CDHash 变更。
2. `scripts/build-app.sh` 会在仓库 `build/DayHelm.app` 生成中间产物，日常开发测试还会通过 `swift run DayHelmApp` 直接运行裸二进制。
3. 本项目要求**无 GUI、无网络、不污染用户真实 `~/.config/alma/dayhelm/` 与 `~/Library/LaunchAgents/`** 即可完成全部确定性单测与集成测试。

## 候选方案

- **方案 A：`SMAppService.mainApp`（`ServiceManagement` 框架）**
  - **优点**：Apple macOS 13+ 原生登录项 API，直接出现在「系统设置 → 通用 → 登录项 → 登录时打开」中，无需自己维护 plist 文件。
  - **代价与风险**：
    1. 强依赖当前进程运行在完整签名 `.app` 包内；开发期从 SwiftPM 裸二进制启动时调用必定失败。
    2. 对 ad-hoc（`-`）或本地自签证书应用，macOS Background Task Management（BTM）经常将其置为 `.requiresApproval` 或在每次 `install-app.sh` 重装重新签名（CDHash 变化）后失效，要求用户反复到系统设置重新审批。
    3. 无法在测试环境中以真实磁盘状态进行无系统副作用的文件级验证。

- **方案 B：`~/Library/LaunchAgents/com.dayhelm.app.plist`（用户级 `launchd` LaunchAgent）**
  - **优点**：
    1. 不受 ad-hoc / 本地自签升级重签导致 CDHash 变化的影响，只要 `/Applications/DayHelm.app/Contents/MacOS/DayHelm` 路径稳定，重装升级后登录自启依然有效。
    2. 支持明确的二进制路径解析策略：优先当前运行中的非构建产物 `.app` 包（如 `/Applications/DayHelm.app` 或 `~/Applications/DayHelm.app`），其次回退检查标准安装路径，拒绝将 `.build/debug/DayHelmApp` 等临时开发路径写入持久化启动项；开启前校验可执行文件存在。
    3. 关闭开关时直接彻底删除 `~/Library/LaunchAgents/com.dayhelm.app.plist`，不留残余配置；开启/关闭时不执行 `launchctl bootstrap/bootout`，避免在线切换时重复双开进程或误杀当前由 `launchd` 拉起的自身进程。
    4. plist 生成、路径解析、状态读取（含目标可执行文件缺失探测）、开关切换失败回滚与文件清理均可注入临时目录在无 GUI 环境下 100% 确定性测试。
  - **代价与风险**：
    1. macOS 13+ 首次写入 `~/Library/LaunchAgents/` 时会在通知中心弹出一次「已添加后台项目」提示，且在「系统设置 → 登录项与扩展」中归类于「允许在后台」而非「登录时打开」；若用户在该系统开关中手动禁用，plist 文件虽存在但登录不会拉起（需在设置页提供一键跳转「系统登录项」入口）。
    2. 若用户直接把 `/Applications/DayHelm.app` 拖入废纸篓删除，可能遗留指向失效路径的 plist；状态检测需识别 `enabledTargetMissing` 并在界面给出提示。

## 选择

选择 **方案 B（`~/Library/LaunchAgents/com.dayhelm.app.plist`）**，并将状态查询与启停抽象为 `LaunchAtLoginManaging` 协议（位于 `DayHelmCapture`）：

1. **配置模型向后兼容**：`DayHelmSettings` 新增 `launchAtLogin: Bool`（默认 `false`），`DayHelmStore` 使用 `decodeIfPresent` 解码旧版 `config.json` 时自动回退为 `false`，绝不在未经用户授权时擅自写入系统启动项。
2. **Plist 规范**：生成 `~/Library/LaunchAgents/com.dayhelm.app.plist`，包含：
   - `Label = "com.dayhelm.app"`
   - `ProgramArguments = [<resolvedExecutablePath>]`
   - `AssociatedBundleIdentifiers = ["com.dayhelm.app"]`（使系统设置「允许在后台」显示 DayHelm 图标与名称）
   - `RunAtLoad = true`
   - `LimitLoadToSessionType = ["Aqua"]`（仅图形登录会话启动）
   - `ProcessType = "Interactive"`
   - **不设置 `KeepAlive`**：确保用户在菜单栏点击「退出」后进程正常退出，不会被 `launchd` 强行重新拉起。
3. **路径解析优先级**：
   1. 若当前 `Bundle.main` 为 `.app` 包且不属于仓库 `build/` 构建目录（或 `.build/`），使用 `Bundle.main.executableURL`；
   2. 否则若 `/Applications/DayHelm.app/Contents/MacOS/DayHelm` 可执行，使用该路径；
   3. 否则若 `~/Applications/DayHelm.app/Contents/MacOS/DayHelm` 可执行，使用该路径；
   4. 否则若当前 `Bundle.main` 为 `.app` 包（含本地构建包）且可执行，使用之；
   5. 否则返回路径缺失错误，中止写入并回滚 `launchAtLogin` 配置。
4. **事务性同步与失败回滚**：`HybridActivityCoordinator` 在切换 `launchAtLogin` 时先执行 `LaunchAtLoginManager.setEnabled(_:)`，成功后再持久化 `config.json`；若失败（如未安装 `.app` 包或目录不可写），立即回滚内存与已保存配置并向 UI 暴露可读错误信息 `launchAtLoginError`。
5. **测试隔离**：`HybridActivityCoordinator.init` 默认注入 `NoOpLaunchAtLoginManager`（仅 `makeLive()` 注入真实 `LaunchAgentLoginManager`），所有测试均在临时目录或内存中完成，绝不触碰用户真实的 `~/Library/LaunchAgents/`。

## 理由

1. 结合本机 `scripts/install-app.sh` 的本地自签 / ad-hoc 分发方式，`LaunchAgent` plist 在跨版本升级重签后最稳定，不会因 CDHash 变化触发重复审批或静默失效。
2. 目标可执行文件直指 `/Applications/DayHelm.app/Contents/MacOS/DayHelm`，能与既有 TCC 权限（Accessibility / Screen Recording）归属到同一 App Bundle 身份。
3. 在不引入 `launchctl bootout` 自杀风险与重复进程风险的前提下，实现开关即生效、关闭即彻底清理 plist 的干净体验，且核心逻辑可完全离线确定性测试。

## 推翻条件

1. 未来 DayHelm 引入 Apple Developer ID 正式签名与公证（Notarization），且需要进入系统设置「登录时打开」原生列表而非「允许在后台」；
2. macOS 未来版本禁止非公证应用通过 `~/Library/LaunchAgents` 自启动或强制与 `SMAppService.agent` 统一；
3. 实际使用中发现用户频繁在系统设置「允许在后台」关闭 DayHelm 导致与 App 内 `launchAtLogin` 状态脱节，需要迁移至 `SMAppService.mainApp` 以直接读取 `.requiresApproval` / `.enabled` 状态。
