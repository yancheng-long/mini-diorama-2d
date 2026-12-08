# Mini Diorama 2D — AI 浓缩项目上下文（Project Context）

> **用途**：供任何 AI 代理（Antigravity / GPT / Codex）在接手或迭代本项目前一次性通读，确保**架构统一、美术不跑偏、资源不漏配、交互符合用户偏好**。
> **项目路径**：`C:\Users\admin\.gemini\antigravity\scratch\mini-diorama-2d`
> **引擎版本**：Godot 4.7.2 (`GL Compatibility`, `1280×720`, `default_texture_filter=0` 最近邻像素过滤)
> **验证入口**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --script verify.gd`

---

## 1. 项目定位与核心气质

- **题材**：末世写实风格 2.5D 微缩像素街区生存原型（Post-Apocalyptic Sprite-Stacking Survival Diorama）。
- **视觉基调（FIELD GEAR 写实做旧）**：
  - 全场景采用 **纯 2D 像素切片垂直堆叠（Sprite Stacking）** 构建立体微缩模型（人物、丧尸、车辆、建筑、便利店、家具、随身装备与 UI 载体全部统一为像素堆叠）。
  - **低饱和做旧色盘**：深冷石板灰、暗军绿、风化铁灰、做旧帆布卡其、暗黄铜、低饱和砖红；仅关键功能指示（如装弹/搜索金色圆环、电筒暖光、冷柜淡青荧光）采用克制点缀色。
  - **禁止廉价塑料感 / 刺眼高亮**：选中或交互反馈一律使用**物理突出、缩放、二阶 Q 弹弹簧（squash-stretch）、描边或震动**，绝不使用刺眼泛白闪烁。

---

## 2. 用户对该项目的核心偏好与红线（必读）

1. **严格遵守 [UI_CONSTITUTION.md](UI_CONSTITUTION.md)（FIELD GEAR 拟物像素堆叠体系）**：
   - **禁止**原生 `ProgressBar`、光秃秃的单色细横条、原生系统按钮或无载体纯文本数值条。
   - **万物皆随身实物**：生命/压力/感染/时间 → 腕表（`SmartwatchUI`）；物资 → 敞口帆布背包（`BackpackUI`）；弹药 → 转轮弹巢（`AmmoCylinderUI`）；手电电量 → 悬浮电池胶囊（`FlashlightBatteryUI`）；暂停/设置 → 军用老式无线电（`RadioMenuUI`）；昼夜 → 黄铜日月怀表（`DayNightDialUI`）。
   - **二段式实体交互**：常态为缩略挂件，点击/触发后用阻尼弹簧展开实体面板与物理按钮/旋钮。
   - **先拆解再制作 + 实机截图验收**：视觉/UI/动效改动后必须跑渲染并截图自查，不可盲交。
2. **背包与容器交互铁律**：
   - **无格子自由物理堆叠**：背包（及搜索容器内部）不是死板网格，而是 3x 高精度精灵堆叠物品 + 弹性碰撞/自由摆放/可叠加。
   - **统一视角变换**：背包与右侧搜索容器均具备**跟随鼠标的 2.5D 倾斜视差（`_bag_tilt` / `_container_tilt`）**，通过切片偏移呈现“探头往里看”的立体感。
   - **搜打撤容器体验**：首次搜索触发世界位置环形进度条（与换弹圆环一致）→ 自动弹背包并在右侧展开 3x 容器 → 多分区门板初始遮挡 → 按从上到下、从左到右逐格搜索（随机 2–4s，带反馈）→ 揭盲后支持与背包/快捷栏双向拖拽存取与同类叠加 → 世界物体切换为已交互精灵堆叠状态，二次点击跳过读条。
3. **代码与协作红线**：
   - 优先用最简单、**不破坏现有架构**的方式扩展；若与既有逻辑冲突，先停下来说明冲突点让用户裁决。
   - 保持数据驱动（如 `ITEM_SPECS`、`CONTAINER_SPECS`），同类功能走配置化注册而非硬编码散落各处。
   - 涉及物理、交互、光影与视觉表现必须符合真实客观直觉（如手电筒照亮才远距离显轮廓、隔墙不可透视交互、子弹口径匹配手动压弹、弹药盒三击撕纸拆封）。

---

## 3. 代码架构与模块职责

主场景 `main.tscn` 仅挂载 `scripts/game_main.gd`，其余所有系统与 UI 均由代码模块化组装：

| 模块 | 文件 | 核心职责 |
|---|---|---|
| **总编排器** | `scripts/game_main.gd` | 玩家移动/上下半身分离朝向、镜头旋转缩放、交互悬停与触发（门/拾取/搜索读条）、昼夜光照插值、背包/容器/快捷栏状态同步、时间缩放（开包 `0.28x`、轮盘 `0.36x`、电台暂停 `0.0x`）。 |
| **世界与资产中心** | `scripts/world_data.gd` | **全项目贴图 `preload` 注册表**、街区建筑/便利店/玻璃墙/家具/可搜索容器/拾取物布局、碰撞盒查询 `collides()`、玻璃破碎 `hit_glass_at()`、24h 光照关键帧表。 |
| **2.5D 堆叠渲染器** | `scripts/stack_renderer.gd` | 批量绘制所有精灵堆叠物体（按镜头旋转后深度排序、视锥剔除）、`CanvasGroup` 统一透明度的太阳/点光投影、像素血泊、拖尾/弹壳/粒子特效、传入最多 16 盏动态 3D 光源给 Shader。 |
| **加色光晕层** | `scripts/light_layer.gd` | 极低开销的 2D 加色柔和光晕（手电筒光束空气雾、枪口焰、路灯/车灯辉光）。 |
| **战斗系统** | `scripts/combat_system.gd` | 枪械射击（左轮/卡宾/霰弹）、逐发换弹与进度、射线命中与碎玻璃、近战推击、音频池播放、顿帧与震屏。 |
| **人群与车流** | `scripts/crowd_system.gd` | 6 辆巡街车辆、54 名市民、18+ 丧尸 AI、尸潮刷新、断肢（gib）与流血。 |
| **可搜索容器注册表** | `scripts/searchable_container.gd` | 通用容器配置 `CONTAINER_SPECS`（首次读条时长、分区布局、随机 2–4s 搜索时长、权重掉落表）与实例工厂、顺序逐格搜索状态机。 |
| **HUD 控制器** | `scripts/hud_controller.gd` | `CanvasLayer (layer=3)`，统一装配并调度所有拟物 UI 子控件、悬停双行提示、飘字提示。 |
| **底部快捷栏** | `scripts/stacked_hotbar.gd` | 可扩展槽位（默认 4 格）+ 右侧 `[B]` 背包入口；6 层像素堆叠底座、选中物理上浮、拾取物抛物线飞入动画与 Q 弹接住反馈。 |
| **背包 & 容器界面** | `scripts/backpack_ui.gd` | 左：实时联动 Bongo-Cat 风格 3x 角色摸包立绘（及压弹/装电池侧视放大特写）；中：18 层敞口帆布背包（自由物理碰撞、撕弹药盒、手动压弹/装电池）；右：3x 精灵堆叠容器面板（磨砂门遮挡、逐格揭盲、双向拖拽与叠加）。 |
| **世界搜索圆环** | `scripts/search_ring_ui.gd` | 世界坐标锚定的金色环形进度条 + 旋转放大镜（复用换弹圆环风格，仅首次搜索触发）。 |
| **拟物子挂件** | `ammo_cylinder_ui.gd` / `flashlight_battery_ui.gd` / `smartwatch_ui.gd` / `day_night_dial_ui.gd` / `quick_wheel_ui.gd` / `radio_menu_ui.gd` | 分别为：6 弹巢转轮、手电电池胶囊、智能腕表（含心电图展开）、黄铜日月怀表、`Tab` 环形快捷轮盘、`Esc` 军用无线电菜单。 |

### 着色器管线 (`shaders/`)
- `stack_lighting.gdshader`：从切片 Alpha 梯度实时重建 3D 法线，计算太阳方向光 + 高度 AO + 16 盏动态 3D 点/聚光灯 + 半透明玻璃高光（`0.06 < tex.a < 0.72`）；当 `v_custom.b > 0.5` 时作为**外置描边 Pass**绘制于物体背后（自动跳过半透明玻璃）。
- `ground_lighting.gdshader`：地面与便利店地板同步接收太阳光与 16 盏动态光源。
- `tilt_shift.gdshader`：全屏移轴微缩景深后处理（`G` 键切换）。

---

## 4. 精灵堆叠（Sprite Stacking）与资产制作规范

> **核心格式**：所有精灵堆叠贴图均为**水平条带 PNG**（`总宽 = 单层宽 sw × 层数 slices`，`高 = 单层高 sh`；若含多动作行则 `总高 = sh × rows`）。切片索引 `0` 为最底层（或 UI 最深内壁），递增向上/向前堆叠。

### 4.1 资产规格总览（当前项目实测基准）

| 类别 | 命名约定 | 单层尺寸 (`sw × sh`) | 切片层数 (`slices`) | 说明 |
|---|---|---|---|---|
| **世界小物品（地面/手持）** | `prop_<id>.png` / `water_bottle.png` | `4×4` ~ `8×8`（极简微缩） | `3 ~ 5` 层 | 例：`water_bottle` (`4×4`×5)、`prop_revolver` (`7×4`×4)、`prop_ammo_box` (`8×8`×4)、`prop_flashlight` (`6×6`×3)、`prop_battery` (`6×6`×4) |
| **3x 高精度 UI 物品** | `ui_item_<id>_hd.png` | `20×20` ~ `36×36` | `10 ~ 15` 层 | 供背包、快捷栏、右侧搜索容器、放大特写共用！例：`water` (`24×24`×15)、`revolver` (`36×36`×12)、`ammo_box` (`28×24`×10)、`ammo` (`20×20`×10)、`flashlight` (`32×20`×10)、`battery` (`20×20`×10) |
| **世界家具/容器（闭/开）** | `prop_<id>.png` & `prop_<id>_opened.png` | 如冰箱 `28×10`（开态 `28×16` 上下各留 3px 居中对齐） | `15 ~ 27` 层 | 冰箱闭态 `756×10`（27层）、开态 `756×16`（27层，开门伸出且内部变暗）、货架 `28×8`×22、柜台 `24×10`×15 |
| **3x 高精度 UI 容器** | `ui_<id>_hd_stack.png` | `64×64` ~ `76×92` | `18` 层 | **分层绘制规范**：前段层（如 `0..3` 或 `0..11`）为背板/内壁/隔板，在物品**之前**绘制；后段层（如 `4..17` 或 `12..17`）为外框/拉链/门框/铭牌，在物品**之后**绘制，制造物品嵌在腔体内的真 2.5D 遮挡！ |
| **人物与丧尸** | `outfit_0..5.png` / `zombie_0..2.png` | `12×12` × 24 层 | `24` 层 × `15` 行（丧尸 `23` 行） | 支持 `split_layer`（第 12 层）上下半身独立旋转与动作行 |
| **UI 3x 正面角色** | `ui_char_hd_0..5.png` | `48×80`（单帧） | `1` 层 | 背包左侧蹲姿摸包立绘，配合程序化手臂伸入 `ui_front_backpack.png`（`44×38`） |
| **建筑与车辆** | `building_*.png` / `car_0..5.png` | 建筑 `40~44×32~36`；车 `34×20` | 建筑 `36~44` 层；车 `18` 层 | 车辆与建筑自带投影切片 `shadow_slice` |
| **UI 拟物表盘/弹巢** | `ui_smartwatch_stack.png` / `ui_day_night_dial.png` / `ui_revolver_cylinder.png` | `64×64` / `56×56` / `44×44` | `6` 层 | 均采用 6 层像素堆叠外壳 + 矢量/像素实时表盘绘制 |

---

## 5. 常见扩展清单（Checklist：新增内容必须改哪些地方）

### A. 新增一个可拾取/可存背包的【物品】
1. **准备 2 套像素堆叠贴图**（放入 `assets/sprites/`）：
   - **世界微缩精灵堆叠**：`prop_<id>.png`（约 `6×6` ~ `8×8`，`3~5` 层，供地面掉落、飞行弧线、角色手持渲染）。
   - **3x 高精度 UI 精灵堆叠**：`ui_item_<id>_hd.png`（约 `20×20` ~ `36×36`，`10~15` 层，供背包、快捷栏、容器格、拖拽预览共用）。
   - *(可选)* 专属交互音效 `.wav` 放入 `assets/audio/`。
2. **注册贴图**：在 `scripts/world_data.gd` 添加 `const TEX_<ID>` 和 `const TEX_UI_<ID>_HD`。
3. **注册物品属性**：
   - 在 `scripts/backpack_ui.gd` 的 `ITEM_SPECS` 中配置 `vol`（占容）、`radius`（物理碰撞半径）、`hd_slices`、`hd_scale`、`usable`、`caliber`、`name`。
   - 同步更新 `backpack_ui.gd` 的 `_hd_tex_for()`、`_world_tex_for()`、`_world_slices_for()`、`_is_stackable_item()`，以及 `stacked_hotbar.gd` 的 `_hd_tex_for()`、`_hd_slices_for()`。
4. **接入世界交互与使用逻辑**：
   - 若地图刷新：在 `world_data.gd` 放置点位，并在 `game_main.gd` 的 `_tick_interaction()`、`do_interact()`、`_render_frame()`、`_on_backpack_item_dropped()`、`_on_container_item_taken/stored()` 中接入。
   - 若支持容器随机刷新：加入 `searchable_container.gd` 对应容器的 `loot_table`。

### B. 新增一种可搜索的【容器】（如储物柜、货架、保险箱）
1. **准备 3 套像素堆叠贴图**（放入 `assets/sprites/`）：
   - **世界未搜索态**：`prop_<type>.png`（如 20–27 层）。
   - **世界已搜索态**：`prop_<type>_opened.png`（同层数，开门/翻乱/抽屉拉出，注意中心对齐避免切换瞬移）。
   - **右侧 3x 高精度 UI 堆叠**：`ui_<type>_hd_stack.png`（推荐 18 层，明确划分 `ui_back_end` 内腔层与 `ui_front_start` 前框层）。
2. **注册配置**：
   - 在 `world_data.gd` 预加载 3 张贴图，并调用 `_add_searchable_container(...)` 放置到地图。
   - 在 `searchable_container.gd` 的 `CONTAINER_SPECS` 新增该 `<type>`，配置 `world_search_time`、`zone_search_min/max`（默认 2–4s）、按行优先排列的 `zones`（`norm_rect` 与 UI 贴图内腔对齐）以及 `loot_table`。
   - 无需改写搜索读条、逐格揭盲与双向拖拽核心逻辑，系统自动复用。

---

## 6. 资产导入与自动化验证命令

新增 PNG 或带 `class_name` 的 GDScript 后，**必须**先刷新导入与类缓存，再跑验证脚本：
```powershell
$godot = "C:\Users\admin\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
$proj  = "C:\Users\admin\.gemini\antigravity\scratch\mini-diorama-2d"

# 1. 导入新贴图并刷新全局 class_name 缓存
& $godot --headless --path $proj --import --quit

# 2. 全量逻辑回归测试
& $godot --headless --path $proj --script verify.gd
```
*(若需验证 UI/美术表现，使用不带 `--headless` 的 `--resolution 1280x720` 运行测试脚本并 `root.get_texture().get_image().save_png(...)` 截屏实查。)*
