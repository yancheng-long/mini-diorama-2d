# Mini Diorama 2D · 工程入口

改动住宅、住户、窗光、素材册或设计工具前，先读 [手工关卡与建筑生成 Harness](AI_CONTEXT.md#手工关卡-harness)，按 [东院制作标准](COURT_NOTES.md) 和 [验收矩阵](TESTING.md#手工关卡) 选择对应检查。

新增或修改可见、可听内容及其运行链路时，先读 [AI_CONTEXT 规则 28](AI_CONTEXT.md) 和 [街区视听基线](FIELD_AV.md)。交付前执行 [质量验收](TESTING.md) 的 `python tools/check.py --quality 新英文编号`，复核同机位截图和游戏总线录音。Windows 上由助手验收时默认加 `--quiet`，在隔离桌面用实际显卡渲染，静音录制总线。用户明确要看或试听时再用前台窗口。

**新增内容、扩展玩法或改动跨系统行为时，动手前必读 [新功能扩展流程](FEATURE_DEVELOPMENT.md)。** 先选最小实现路径，再按风险验证。单纯排障可直接用下方调试步骤。

在项目根目录工作。先读 [项目约定](AI_CONTEXT.md) 的第 2、2.5 节，按任务查第 3 节相关条目。改视觉、交互和资源时读 [FIELD GEAR](UI_CONSTITUTION.md)。先检查实际工作区与未跟踪文件，保留用户的在途工作。未经明确要求不要提交、推送、覆盖快照或重置历史。

## 找到修改位置

- 从 [架构和数据归属](ARCHITECTURE.md) 找状态写入方，从 [源码索引](CODE_MAP.md) 找入口，并检索实际调用者。索引只是快照。
- 道具优先查 ItemCatalog.SPECS，容器查 SearchableContainer.CONTAINER_SPECS。背包条目与重量查 player_inventory.gd，袋内运动查 pouch_motion.gd。检查手持中、取消、满仓、丢弃和重新取得。
- 视野候选查 WorldChunkManager，建筑变化查 WorldChunkStore，堆叠收集查 world_view.gd。不要把固定索引直接用于运动中的车辆和人物。角色高度用 _current_actor_z()。
- 入口脚本负责调度。优先改现有状态的拥有者和配置。同一规则有多处写入时合并，是否抽成独立模块看生命周期、所有权和测试边界。
- 涉及新需求时从现有行为推导合理默认值，记录有影响的假设。互斥的玩法选择或不可逆操作才需要用户决定。

## 调试步骤

1. 把问题写成可运行的动作序列。给出期望、实际、场景、出现频率和首处异常。多阶段工作记录基线、当前假设、改动、证据和下一步。
2. 先复现再定位。确认写入端、读取端及中断路径。性能问题先测原版帧时间分布和热点。区分脚本、渲染、资源首次上传、镜头步进。
3. 改动围绕根因。热路径写清候选范围、刷新条件、缓存失效和释放时机。不要用降低画质、取消交互、跳过断言或吞掉日志来换取通过。
4. 按 [验证矩阵](TESTING.md) 运行 `python tools/check.py`。首次打开、新增 PNG 或全局脚本类时加 `--import-assets`。性能改动加 `--bench 新英文编号`，长时运行加 `--soak`。无 Python 时依次用 Godot 无头运行 verify.gd、verify_overpass.gd、verify_runtime.gd，最后一项加 --fixed-fps 60。核查日志与退出码，不能只找 PASS。
5. 实机视觉改动附相同机位的截图并核对。性能结论附同路线的 P50、P95、P99、长帧数和压力上限。结束时列出已验证、未达标与未验证内容，必要时更新架构文档。
