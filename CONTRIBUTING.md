# 贡献指南（Contributing to DayHelm）

欢迎参与 **DayHelm（日舵）** 的开发与完善！在提交 Issue 或 Pull Request 前，请阅读以下核心工程约定与隐私边界。

## 核心设计原则

1. **轻量监督与校准，不做强制锁死**：不做单次 `Cmd+Tab` 全屏读秒拦截、不做应用白名单强行隐藏、不做“扛强杀会话锁”。提醒统一采用右上角不抢键盘焦点的 `.nonactivatingPanel`。
2. **文档优先（Documentation-First）**：涉及产品范围、架构、存储协议、隐私边界或技术选型的改动，请**先更新对应文档**（`docs/requirements.md`、`docs/architecture.md`、`docs/privacy.md`、`docs/roadmap.md` 或在 `docs/decisions/` 新增带「推翻条件」的 ADR），再修改代码。
3. **测试先行（Test-First）**：所有时间相关逻辑一律注入 `DayHelmClock`，禁止直接调用 `Date()`；新增或修复逻辑须在 `Sources/DayHelmChecks/` 或 `Tests/DayHelmCoreTests/` 补充无 GUI、无网络、使用合成数据的确定性测试。
4. **严格模块分层**：
   - `DayHelmCore`：纯逻辑、SQLite3 存储、确定性统计与 CLI，**严禁 `import AppKit` 或 `import SwiftUI`**（CI 会静态拦截）。
   - `DayHelmCapture`：原生 AX、ScreenCaptureKit 去重快照、Vision OCR、本地环回 HTTP 服务与 Jev 客户端。
   - `DayHelmApp`：SwiftUI 菜单栏仪表盘、非激活提醒浮窗、独立设置/统计/历史会话窗口。

## 本地开发与验证

```bash
# 1. 运行全量四阶段验证（边界检查 + 零警告编译 + DayHelmChecks + swift test）
./scripts/run-tests.sh

# 2. 编译打包 .app 并启动合成演示模式（零权限、零个人数据落盘）
./scripts/build-app.sh
./build/DayHelm.app/Contents/MacOS/DayHelm --synthetic-demo
```

## 隐私与 Git 提交红线

- **严禁提交任何真实个人数据**：包括但不限于真实窗口标题、真实浏览器 URL、屏幕截图、`.sqlite` 数据库、`today.json`、`days/`、`stats/` 或 `.env` / `*.key` 文件。
- 所有测试与演示截图均使用合成数据（如 `Example Browser`、`shop.example.com`）。
- 命中 `PrivacyRedactor` 脱敏规则或锁屏状态时，代码必须保证不保存标题/URL、不截屏、不运行 OCR、不外发任何分类上下文。
