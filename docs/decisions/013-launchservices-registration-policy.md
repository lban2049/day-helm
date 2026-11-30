# 013. 仅注册生产安装路径，避免 Launchpad 重复图标

- 状态：已采纳
- 日期：2026-11-30

## 背景

用户反馈 macOS「启动台 / 应用程序」列表中出现两个完全相同的 DayHelm 图标。只读排查确认本机存在两个不同的 app bundle 路径，且都被 LaunchServices 注册：

- `/Applications/DayHelm.app`
- `/Users/lban/dev/code/focus-guard/build/DayHelm.app`

两者 `CFBundleIdentifier` 同为 `com.dayhelm.app`，`CFBundleName` / `CFBundleDisplayName` / 版本 / 图标资源完全一致；LaunchServices 以路径建立独立记录，因此 Launchpad 并列展示两个图标。

根因是脚本同时注册了两个路径：`scripts/build-app.sh` 对构建产物执行 `lsregister -f "${APP_BUNDLE}"`，`scripts/install-app.sh` 在复制安装后又对最终路径执行 `lsregister -f "${DEST_APP}"`。每次安装都会重新制造这对重复记录。

## 候选方案

- **方案 A（按 bundle ID 去重）**：试图让两个路径共用一个 Launchpad 图标。macOS LaunchServices / Launchpad 的注册粒度是路径，无法可靠按 bundle ID 合并，放弃。
- **方案 B（只注册生产路径）**：构建脚本不再注册 `build/DayHelm.app`；安装脚本继续注册最终安装路径；对已产生的重复记录用 `lsregister -u` 注销构建产物路径并删除该生成物。
- **方案 C（不注册任何路径）**：依赖 Finder / `open` 按需注册。会让 System Settings 与 Finder 的图标/路径刷新依赖用户首次打开，体验更差，放弃。

## 选择

选择 **方案 B**。`build/DayHelm.app` 只是 gitignore 的生成产物，不需要作为可发现的应用注册；只有 `/Applications/DayHelm.app`（不可写时回退 `~/Applications/DayHelm.app`）是需要出现在启动台和生产环境的应用。

## 理由

1. **单一可发现路径**：Launchpad 只展示用户实际使用的生产安装，避免同名同 ID 双图标造成「哪个才是真的」困惑。
2. **保留安装包注册收益**：`install-app.sh` 继续 `lsregister -f "${DEST_APP}"`，保证重新签名后 System Settings / Finder 及时刷新图标与路径，`--launch` 仍能正常启动。
3. **清理副作用可控**：`build/DayHelm.app` 是构建输出，可被 `build-app.sh` 重新生成；先归档到废纸篓再删除，注销只针对该具体路径，不使用会清空整个数据库的 `lsregister -delete`。
4. **可回归验证**：两条脚本约束可用纯文本确定性断言检查（构建脚本不含 `lsregister`、安装脚本仍注册 `DEST_APP`），不依赖 GUI / 网络 / 真实用户数据。

## 推翻条件

1. macOS 后续版本改变 Launchpad 去重规则，按 bundle ID 合并同名应用，使单一路径注册不再是必要约束；
2. 出现必须直接从 `build/DayHelm.app` 启动并通过系统设置授予 TCC 权限的场景，且无法用显式 `--register` 或 `open` 完成注册；
3. 安装脚本对最终路径的 `lsregister -f` 被证实会导致 System Settings / Finder 图标异常，需要改为其他刷新机制。
