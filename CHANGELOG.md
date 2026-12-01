# 更新日志（Changelog）

本文件记录 **DayHelm（日舵）** 的重要版本里程碑。

## [0.1.0] - 2026-12-01

### 核心能力
- **双向配额掌舵引擎（`DayHelmCore`）**：支持为任意事项配置保底目标（`targetMinutes`）、封顶上限（`capMinutes`）、短名（`shortName`）与一句话说明（`description`），完整 CRUD 持久化至 `~/.config/alma/dayhelm/config.json`。
- **原生独立活动采集与设备端 Vision OCR（`DayHelmCapture`）**：
  - 事件驱动前台窗口变化监听（`NSWorkspace` + 单 PID `AXWindowChangeObserver`）与全局键鼠计次活跃检测（绝不读取按键字符与鼠标坐标）。
  - 可选 `ScreenCaptureKit` 双重去重截屏（32-bin 亮度直方图 + `160×90` 缩略图像素差）与无头短命子进程 Apple Vision OCR（`__ocr-worker`），写入 SQLite WAL + FTS5 Trigram 全文索引，并支持 `Hot → Warm → Cold` 分层降采样与配额自动清理。
- **跨应用同任务降噪与可选 Jev 智能自动追踪**：
  - `SwitchClassifier` 过滤 `<4s` 瞬时切换、归一动态窗口标题与辅助工具桥接。
  - 可选开启 Jev System One 两层正交自动分类（6 类通用活动模式 × 可选焦点项目），支持本地 `jev.key`（`0600`）管理、连通性测试与决策日志检视。
- **Precision Telemetry 原生界面（`DayHelmApp`）**：
  - 顶部菜单栏矢量日舵图标（带 6 态语义圆点）+ 3 档显示密度（标准 / 极简 / 仅图标）。
  - `330pt` 免滚动高密度 Popover 仪表盘，内置可悬停交互的「今日时间光谱条」、快捷切换胶囊与一句话断点备注。
  - 右上角 `.nonactivatingPanel` 非抢占式温和提醒浮窗（不抢键盘焦点）。
  - 独立管理窗口（`事项与配额` / `每日统计` / `Jev 识别` / `活动采集` / `隐私与存储` / `历史会话`），支持 `Cmd+1..6` 快捷键切换与开机自启动管理（`LaunchAgents`）。
- **每日确定性统计与本地 Agent 数据中心**：
  - 后台低优先级预计算历史单日统计（`stats/YYYY-MM-DD.json`），提供 7 日均值基线对比、持续专注占比与时长加权中位块指标、24 小时分时节律图、5 档停留时长分布与高频切换路径，并支持一键复制本地 Claude Code / Codex / Hermes 只读分析提示词。
  - 提供单二进制 CLI（`status` / `query` / `search` / `sessions` / `stats` / `purge`）与仅绑定 `127.0.0.1:24001` 的本地兼容 HTTP API。
- **极低资源占用**：稳态物理内存 `~24 MB`、后台 CPU `0.0%–0.3%`，收起 Popover 与关闭独立窗口即自动卸载隐藏视图树与缩略图缓存。
