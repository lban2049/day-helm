## 变更摘要
- 说明本 PR 的核心改动与目的。

## 文档同步（Documentation-First）
- [ ] 已同步更新相关文档（`docs/requirements.md` / `docs/architecture.md` / `docs/privacy.md` / `docs/roadmap.md` / `docs/decisions/NNN-*.md`）

## 验证清单（Test-First）
- [ ] 本地运行 `./scripts/run-tests.sh` 全部 4 个阶段通过（边界检查 / 零警告编译 / DayHelmChecks / `swift test`）
- [ ] 新增或修改的测试均注入时钟、无 GUI/无网络依赖，且未引入任何真实窗口标题、URL 或个人数据
- [ ] 遵守隐私边界（命中 `PrivacyRedactor` 或锁屏时绝不落盘标题/URL/截图/OCR）
