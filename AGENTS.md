# Mini Diorama 2D — AI Harness Entry Point

Before implementing or modifying anything in this project, **always read**:
1. `AI_CONTEXT.md` (especially Sections 2, 2.5, and Section 3 — all 23 global rules)
2. `UI_CONSTITUTION.md` (FIELD GEAR diegetic pixel-stacking UI rules)

## Mandatory Auto-Check Rules (Summary)

- **新道具默认双比例 + 可装填精细模（详见 `AI_CONTEXT.md` 规则 18）**：
  - 每次制作道具默认产出两套伪 3D 精灵堆叠：**俯瞰世界模**（相对玩家 `12×12×24` 同尺寸/同像素基准）与 **搜索/背包 3× 精细模**（相对水瓶真实比例，细节更精细）。
  - 若道具有装填/插拔性质（参照 `scripts/cassette_deck.gd` 与 `scripts/ammo_cylinder_ui.gd`）：必须制作精细交互模，包含**打开动画、合住动画、装填物拖放吸附动画**；快捷栏选中该物品时在**槽位上方绘制当前装填物**（消耗物参照左轮手枪弹巢显示数量，非消耗物不显示数量）。
- **复用优先、配置驱动增量与核心系统统一管理（详见 `AI_CONTEXT.md` 规则 19）**：
  - 写任何新逻辑前，**先检索现有项目是否已有已复现逻辑**；能通过改配置实现的增量，严禁新增重复逻辑分支。
  - 涉及高频共用系统（**道具系统** `item_catalog.gd`/`ItemCatalog.SPECS`/`LoadReadout`、**UI 弹簧与绘制底座** `ui_spring.gd`/`ui_stack_draw.gd`、**搜索系统** `searchable_container.gd`/`CONTAINER_SPECS`、**光照系统** `lighting_probe.gd`/`u_occ_map`、**上下楼与高度系统** `_current_actor_z()`/`apartment_system.gd`/`terrain_system.gd` 等），必须先查复用入口，同一逻辑被多次调用时归口统一管理。
- **逻辑系统化阈值与主动对话补全（详见 `AI_CONTEXT.md` 规则 20）**：
  - 新功能先判定是否可复用现有系统；无可复用则先写为单独逻辑；**同一单独逻辑超过 3 个可复用点（> 3）即升级为正式系统**，纳入规则 19 清单统一管理。
  - 若需求涉及既有系统/相同逻辑但**用户未说完**，AI 必须**主动对话补充优化缺失项**，确保与原有系统完全嵌合耦合。
- **互动界面中心放射状微倾（详见 `AI_CONTEXT.md` 规则 21）**：
  - 所有伪 3D 互动界面道具必须以**画面正中心**为基准**朝外放射状轻微倾斜**（右侧物品露出左侧内壁 `yaw > 0`，左侧物品露出右侧内壁 `yaw < 0`），距中心越远角度越大但严控克制；统一调用 `UiStackDraw.radial_tilt_angles(...)`。
- **物品详情描述极简（详见 `AI_CONTEXT.md` 规则 22）**：所有新增物品的 `ItemCatalog.SPECS[id].desc` 必须精简为 1 句短话（10–18 字），严禁啰嗦长句。
- **物品栏交互与尘土反馈（详见 `AI_CONTEXT.md` 规则 23）**：所有物品栏/装扮槽位统一复用 `UiStackDraw.draw_hotbar_slot_frame()`、`ItemPriceTagUI` 悬停详情、悬停/拖入放大、松手 `0.78×` 锁入回弹及 `UiStackDraw.spawn_dust()` 程序化落点尘土。
- **验证门禁**：新增 PNG 或 `class_name` 先运行 `--headless --path . --import --quit`，再运行 `--headless --path . --script verify.gd`（涉及高架地形同步跑 `verify_overpass.gd`；涉及 UI/视觉表现附实机截图自查）。
