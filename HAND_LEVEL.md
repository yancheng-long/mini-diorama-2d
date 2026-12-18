# 手工关卡制作手册

这条路线从指定地点、用途和空间关系开始。制作人根据需求直接摆放，确认一个区域之后，可以只改窗边的花盆，也可以换整栋楼。已确认的区域可以锁定。素材册用于查找和核对，游戏仍在原工程中运行。

## 入口

| 文件 | 用途 |
| --- | --- |
| [main.tscn](main.tscn) | 原来的随机城市和无限地图，仍是项目默认入口 |
| [levels/courtyard.tscn](levels/courtyard.tscn) | 青禾里 · 留灯的人。可以行走、进楼、上露台、搜索、交易和驾驶房车 |
| [levels/library.tscn](levels/library.tscn) | 街景图录。左页在素材册和场地图间切换，右页是同一素材的展台 |
| [levels/blank.tscn](levels/blank.tscn) | 有出生点和房车的空地，供下一个手工关卡起步 |

在工程目录执行下列任一命令。使用本机 Godot 4.7 的实际可执行文件路径替换 `godot` 即可。启动参数末尾可附加 `-- --no-save`，同时跳过存档读取和写入。

```text
godot --path . res://levels/courtyard.tscn
godot --path . res://levels/library.tscn
godot --path . res://levels/blank.tscn
```

### 青禾里走访顺序

出生点在院中央。北边是有错层的 1 号楼，西边是 2 号楼，东北是 3 号楼。南边小区正门外的街上停着房车。东南侧的五金店和棚下营地是幸存者据点，值夜人程叔收购、物资员夏禾出售。棚前有两只箱子，进店后可以检查收银柜。沿街向东后向南过桥，可检查路面、水岸、坡道和车辆的高度衔接。

| 位置 | 方案 | 体量 | 住户 |
| --- | --- | --- | --- |
| 1 号楼 | `house/walk` | 西翼 5 层，东翼 6 层 | 11 |
| 2 号楼 | `house/court` | 双翼 4 层 | 8 |
| 3 号楼 | `house/gallery` | 单翼 3 层 | 3 |
| 据点 | `shop/hardware` | 112 × 108，斜切店面 | 2 名商人驻守店外 |

沿用原游戏的控制。手工关卡中 F4 临时切换表面处理与原色，F6 沿用原暴雨开关，F7 切换降雪。降雪停止后积雪逐渐融化。F4 保留天气、建筑实际尺寸、木板、野草、路障等明确摆出的物件，便于独立对照材质。默认关卡使用自动晴雨，固定在已有破旧程度，未启用随天数继续损耗。

## 素材册和场地图

- 素材按用途、场合、材质、挂接位置、名称和稳定编号筛选。主题是检索条件及预览参数。搜“废弃小区”和“废旧小区”得到同一组候选。搜索语法与道具的玩法标签各自维护。
- 空格表示同时满足，`|` 表示任选，`-` 排除，`+` 提高排序优先级。可试 `小区 梧桐 -灌木`、`单车|公交 +黄色` 或 `滨水 码头|船`。主题可和其他词组合。
- “可放”涵盖物件、附着件、建筑方案、商铺方案和拾取物。“在用”统计关卡清单、外墙挂件和地表指令中的直接引用，不展开组件内部的每件家具。“同图”按源图内容识别复用。“缺项”列出新发现但尚缺索引的图片。索引和原图都在工程内。
- 左页滚轮翻页，`/` 聚焦搜索，Esc 清空。展台支持拖动旋转、滚轮缩放、自转、款式、原图、分层、角色比例、占地和天气预览。拖动对照分界线比较原色与效果。界面里的显存是源图展开为 RGBA 的估算，共用图可能在不同条目中重复计入。
- 场地图用关卡文件和真实挂点构造一次俯视图。拖动平移，滚轮以指针为中心缩放。点物件查来源，定位和上一个、下一个可找同款。复制位置得到放置路径，例如 `compound/stove`。右页复制的是素材编号，例如 `field/stove`。选楼后切换外观及各层室内，商铺可切到室内。Esc 返回素材册。
- 场地图以平面占地为准，略微展开高度以便读图。它展示配置时的初始状态，不读游戏进度。素材册里的通用楼型用示例层数，场地图里使用实际楼层、尺寸和户型。原图、背包特写和部分内部零件只供预览。图录和地图都是只读工具，调整关卡由制作人改清单并复核。

## 从一条需求到可玩的改动

1. 用场地图确认要改的地点和周围入口，从图录选出能直接复用或附着重绘的部件。优先使用现有实体、色调和覆盖层。确实缺少独立形体时再新增可复用模型。
2. 在 [关卡描述](levels/courtyard.json) 中查到区域和地形来源。用 `snapshot` 保存当前版本。先定地表与道路，再定门、通道、柱脚、碰撞和挂点，然后摆家具、灯、人物和物资。
3. 使用固定 ID。平移整个装置时只动父节点。建筑长度用连续单元改变，内部仍按原像素单位绘制。地表、模型、天气、交互与进度分开保存。
4. 按改动类型重烘焙地面或更新素材索引，运行验证，回到场地图检查实物。最终在游戏内走到改动点，核对室外及入室、转向、昼夜、雨雪、重进和旧入口。
5. 复核 `diff` 后只锁定已确认的范围。锁是校验条件，手动改文件时不会阻断编辑。版本只管理手工关卡配置，不会回退玩家物资或覆盖工程历史。

### 清单结构

[入口配置](levels/courtyard.json) 保存关卡 ID、出生点、房车、镜头、全局表面、天气、居民、区域边界及路径。示例由 [主院](levels/qinghe/compound.json)、[西侧](levels/qinghe/west.json) 和 [东侧](levels/qinghe/east.json) 组成。矩形为 `[x,y,宽,深]`，左上包含、右下不包含。X 向右，Y 向下。原项目每米 12 世界单位，地面每像素 1 单位。堆叠层间距沿用 0.85。物体 `angle` 和 `rv_angle` 用度，`view` 用镜头弧度、缩放、小时。

```json
{
  "id": "court_west",
  "name": "西院",
  "homes": [
    {"id":"terrace","name":"西院 1 号楼","form":"walk","pos":[-210,-200],"floors":5,
     "sections":[{"unit":"a"},{"unit":"b","form":"court","west":3}]}
  ],
  "objects": [
    {"id":"landing_pot","asset":"pot","parent":"terrace.entry","pos":[28,20]},
    {"id":"heater","asset":"field/stove","pos":[134,65],"glow":[17,63,"ff7a2a",1.86],"sun":0.49,"flicker":true},
    {"id":"flame","asset":"field/fire","parent":"heater","pos":[0,0],"z":16,"shadow":false},
    {"id":"spares","asset":"field/case","pos":[180,75],"supply":["battery","water"]},
    {"id":"tool","asset":"world/lockpick","pos":[209,64]}
  ]
}
```

该片段示意尺寸、父子关系和供给，实际放置仍须确认可行走范围。区域通过入口的 `regions` 声明，`file` 与 `art` 相对关卡描述所在目录。未指定 `art` 时使用 `surface` 的原始地砖。可从空地场景及 JSON 各复制一份，修改 `level_path`、新 ID 和区域文件。新增可玩区域应增加相应的实走脚本。关卡读取时跳过城市地块生成和初始随机人车，风、时间、粒子及原有玩法反馈仍可动态变化。

### 模块与图层

- `homes` 使用 `walk / court / gallery / gate / step` 五套核心剖面。图纸在 [residential.tres](assets/plans/residential.tres)。层数 1 至 7，西翼高度不能高于总层数。多单元通过 `sections` 按真实占地相接。首单元保留原 ID，后续使用母楼 ID 加下划线及单元名。室内大小、床、楼梯、门、碰撞不做横向拉伸。新形状须有实走过的平面及立面，暂不支持任意拖宽到指定像素。
- `flats` 用“层号 × 100 + 侧号”指定住户、撤离状态和分柜物资。每户有五处搜索点。未指定供给的柜体为空。窗外空调、花架和常春藤可走 `sills`，板条或垂藤用 `overlays` 指定户号与真实窗洞，随所在楼层一起剖开。恢复新旧材质时保留人为封窗。
- `shops` 选 `books / flowers / hardware / corner / diner / chemist / fashion / grocery`。位置用 `corner`，尺寸用 `size`。在 [MarketPlan](scripts/market_plan.gd) 的最小宽深与上限 152 × 176 之间调整。常规和窄铺用 `full / bay`，L 形与斜角用 `elbow / bevel`，后两种至少宽 76，不用于餐厅、杂货超市。`notch / run` 指定切角，`desk / across` 调整柜台和货架，门和通道仍受原规则约束。商铺清单固定形状和摆设，局部陈列笔触引用该业态的常量。
- `fronts` 放置纯立面，使用 `style`、`floors`、`pos` 和 `angle`。楼层可为 2 至 7。可入户的楼体使用上面两类。
- `objects` 直接引用原街具编号，或使用 `field/`、`home/`、`trim/`、`world/`。父节点可以是楼体、店铺、其 `.entry`、立面或同区更早的物件。子节点的局部位置、朝向和高度一起跟随。无素材的记录可作为锚点。`solid / shadow / powered` 分别控制实体、投影和供电。自发光用 `glow` 指定高度、范围、颜色和强度。
- `world/` 是实际拾取物，走原有容量检查和拾取流程。急救箱、补给箱等单条整图的地面容器可提供 `supply`。交互箱保持原尺寸、地面高度和零旋转。可穿行的雨棚按独立柱脚碰撞。新增同类模型可以给出 `feet` 和 `cover`。
- 地表参考 [terrain.json](levels/qinghe/terrain.json)。按顺序指定矩形、圆、多边形、折线笔刷、道路及盖章。地表图块包含每侧 2 像素相邻采样。强度 `amount` 与边缘 `edge` 控制覆盖哪些像素，选中时完整替换源材质。`reclaim` 记下各像素何时从铺装露出泥土，再变成草。分区裁切前按绝对坐标取样，镜头旋转或重新进入不改变斑驳分布。烘焙地面的 Alpha 1–200 用作阈值、251 标记水面、255 为普通像素，游戏着色器恢复不透明覆盖。
- 道路用 `axis` 和 `lanes` 给出走向与车道数。实际车道宽度下限为 57，青禾里每向 64。人行道、停止线、横道、排水篦、方向箭头、车位等独立处理。河面、护栏和岸界在 `barriers` 中阻挡通行，桥面留空。`relief` 的矩形与起止 Z 同时驱动地面仿射投影和 `TerrainSystem` 高度采样。适用于局部台地、坡和桥，当前没有洞穴或上下两层可同时通行的地形编辑器。
- 全局 `surface` 的 `age`、`damage` 范围 0–1，`tone` 范围 −1 至 1。默认全零。天气可指定起始 `auto / clear / rain / snow`。雨水沿用原有湿润和声音，雪花与积雪分别起落。若需要让同一地点随时间老化，设置每天增长的 `age_per_day`。只累计游戏内时间，默认关闭。

## 资源库与派生文件

| 变更 | 操作 |
| --- | --- |
| 改住所、位置、挂件、供给或天气 | 直接改清单，执行关卡检查。无需重画地面 |
| 改地表、贴图、地块尺寸或坡度 | 运行 `python tools/hand_ground.py levels/courtyard.json` 和 `python tools/hand_index.py`，随后导入资源 |
| 增加独立堆叠 | 将切片及尺寸、占地、材质、分组、挂点、标签登记到 [资源表](assets/field_stock.json) 或对应的制作脚本。校正切片行数和层数，重建索引 |
| 扩充幸存者物件 | 修改 [bake_refuge.py](tools/bake_refuge.py)，运行后同时产出切片和 [refuge_stock.json](assets/refuge_stock.json) |
| 更换户型底稿 | [bake_hand_blocks.gd](tools/bake_hand_blocks.gd) 只用于离线采集。改动已固化图纸前保存工程版本并重新做逐户验证 |

已纳入原有街具、生活用品、住宅和商铺系统，也取回了独立街景美术中的 106 个模型。图册中的新模型和地图使用的切片都位于本工程。运行游戏不需要外部备份、原场景、Python 或图像处理库。从旧档案重新提取街景时才使用 [import_field_stock.py](tools/import_field_stock.py)。索引覆盖 `assets/sprites/` 内的全部 PNG，图录另发现可用的纹理资源。声音、字体、脚本、缓存与整张烘焙地图不计入素材数。

### 版本安全

```text
python tools/hand_level.py check
python tools/hand_level.py list
python tools/hand_level.py snapshot qh_before
python tools/hand_level.py lock compound/north
python tools/hand_level.py diff qh_before
python tools/hand_level.py restore qh_before compound/stove
python tools/hand_level.py restore qh_before compound/stove --apply
python tools/hand_level.py unlock compound/north
```

默认关卡是青禾里。命令前可指定 `--level levels/blank.json` 和 `--history 目录`。版本写入用户主目录下 `mini-diorama-backups/hand-history/<关卡ID>/`，同名拒绝覆盖。对比结果区分增加、删除、修改与顺序。恢复目标支持单物件、整区、`@entry` 和 `@terrain`。默认只预览，显式应用时先校验快照、引用与锁，再留存恢复前版本，原子替换对应 JSON。地形变化后重烘焙。入口的区域结构发生变化时须先处理边界和文件对应关系。锁可以覆盖一处物件或整个区域，子物件的校验包含继承的父级变换。区域文件中住宅自带的窗饰属于该楼的记录。

手工地图的源文件和游玩存档分开。游戏以 `user://hand_<关卡ID>_v1.json` 保存，区域移出时先捕捉差异，每 30 秒游戏运行时间及正常退出时尝试落盘。沿用 `WorldChunkStore` 临时文件和原子替换，拖拽物品或未结束交易时保留最近一次完整记录。损坏的外层记录进入只读保护。住宅、门、移动餐桌、箱柜、固定拾取、地面掉落、商人状态、背包、快捷栏、装备和房车供给等按稳定 ID 保存。新进程使用设定的出生点及房车停车点，避免改布局后卡进新墙。此处未保存完整人物状态、战斗现场、时钟或所有临时动效。更改建筑用途、户型或容器含义时应先评估旧记录兼容性，换全新关卡时另取 ID。

## 验证

```text
python -B tools/verify_hand_sources.py
python -B tools/hand_index.py --check
python -B tools/verify_hand_paint.py
python -B tools/check.py --quiet --import-assets --quality FreshSiteA
```

第三项需要 NumPy、Pillow，检查烘焙像素、同格覆盖、负坐标、年龄阈值与地块接缝。通用 Harness 使用标准库校验地表输入与派生图指纹、图册完整性、跨区、实走、交通和存档。每次画面验收换新编号。Windows 助手使用私有桌面和静音驱动，查看实际输出。详细指标、原版回归及复核要求见 [TESTING.md](TESTING.md)。
