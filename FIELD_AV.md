# 街区的光照、天气与声音

场景启动后无需额外开关。游戏使用 Godot 4.7.2 的 GL Compatibility 渲染器。沿用逐层精灵画法，靠二维贴图、高度、遮挡图与屏幕合成表达空间。没有引入三维场景、外部光影包或运行时音频合成。

## 一帧画面

1. [game_main](scripts/game_main.gd) 的 _simulate 按世界步长推进时钟、天气、风和湿度。电台菜单暂停世界并压低环境声，调试栏暂停时钟时云和风仍然移动。背包减速沿用原有倍率。
2. [WorldData.sample_lighting](scripts/world_data.gd) 对时间表的颜色平滑插值，太阳和月亮在晨昏交接。阴雨削弱直射光，增加漫射天光。灯芯、店灯、车灯与入夜系数联动。闪电只进入最终雨幕。
3. [StackRenderer2D](scripts/stack_renderer.gd) 持有一个 [CloudField](scripts/cloud_field.gd)。初始化时用固定种子建立 256 × 256 无缝密度纹理。晴天两层云以不同速度移动。使用世界 XY 加上高度乘太阳投影向量，地面、车顶、窗户、高楼与投影共享 [cloud_cover](shaders/clouds.gdshaderinc)。缩放和转动镜头不改变云的位置。
4. [LightingProbe](scripts/lighting_probe.gd) 从同一张图做双线性采样。云量、阴雨和窗外光照可能让临界亮度附近的物品改变可交互状态。交互阈值、日晒时段和 AI 听觉半径保留原设定。
5. 定向阴影和局部阴影分别在 CanvasGroup 中合并，再由 [shadow_union](shaders/shadow_union.gdshader) 做五点柔化。云层仅减弱太阳投影。_prepare_lights 每帧整理一次光源数据，局部投影和着色器共享。两盏局部灯之间按贡献加权投影位移，可抵消的部分缩短。角色和车辆另画近地接触阴影。相同深度按提交次序排列，避免人群穿过路灯时打乱静态缓存。
6. [地面](shaders/ground_lighting.gdshader) 和 [堆叠物](shaders/stack_lighting.gdshader) 从邻近纹素估算表面坡度和凹陷遮蔽。车漆、玻璃、树叶和路面有各自的反射强度。户外潮湿度增加表面水膜，水洼保留雨滴涟漪和视角相关的高光。斜阳下的薄雾采样同一片云。
7. [移轴与辉光](shaders/tilt_shift.gdshader) 从世界画面三个不同清晰度的层级提取高光，夜间降低阈值。雨幕复用低分辨率光色，让灯下的雨丝和雾接到暖色。HUD 最后独立绘制。雨幕按角色所在房车、便利店、理发店和公寓渐隐，没有逐栋屋顶的雨丝遮罩。

## 街道遮挡、景深与材质

- 沿街步行时，把人物脚下到遮挡物顶面的视线投到地面，在遮挡物局部空间测试线段与矩形。斜屋顶另外测试较窄的屋脊。用秒为单位平滑开合，打开快、关闭慢。仅淡化视线前方的场景切片，脚下路面、行人和掉落物照常绘制。电线单独避开人物。进屋、登车和驾驶仍用各自的屋顶或车顶逻辑。
- 景深跟随人物高度。室内的清晰范围更紧，室外保留较宽的道路细节。后处理用视线和建筑包围体的交点估算屋顶及立面高度，高架桥面和坡道按地形求交。人物周围 24 个世界单位保持原分辨率，至 57 单位平滑恢复虚化。虚化半径按 720 行设计画布等比例缩放。关闭景深仍保留遮挡避让、调色与辉光。
- [材质](shaders/stack_lighting.gdshader) 复用相邻纹素。建筑内才识别红砖灰缝、瓦垄和深色窗格。玻璃反射随视角、云与日照变化。门厅单层窗片按投影间距补偿重叠，避免斜看时出现横纹。新贴图要核对原色和透明度，尤其是车窗、透明门、亮色灯芯与玻璃后的动画。
- [街区边缘](shaders/district_edge.gdshader) 只在能看到地图外时绘制。沿原地面贴图四周各铺一条窄带，底座厚度随视角投影，外部接触阴影融回当前时刻的背景色。不要改变原路面像素、碰撞与可达范围。
- 新增高大静态物时，在 [材质登记](scripts/street_lens.gd) 和街区的遮挡范围中同时登记。沿街楼体需要记录成像高度，不能为调画面而改太阳阴影高度。当前每帧最多提交 16 个可见包围体。它们近似楼体外壳，窄阳台、挑檐和树冠孔隙靠真实切片的透明度保留。所有屏幕取样都在原有后处理里完成，无额外深度视口或游戏帧像素读回。
- 提交前用 [固定镜头测试](tools/bench_lens.gd) 比较无阻挡、房车侧面、沿街高楼、过街电线、桥下、桥上、坡道、室内、楼梯和屋顶。对门厅玻璃、雨天玻璃、红砖与陶瓦分别替换成普通表面并核对差异，同时保证人物附近像素不变。新材质和缓存路径须通过原有性能门槛。

## 多户住宅的实机复核

参考[桂花里](LANE_RESIDENCE.md)。楼外要能读到窗格和门牌，跨过半层时检查踏步末端与转身平台的衔接。切到室内后看清当前房间和人物，不让其他楼层家具透出。改变内门状态应只打通或阻断光路。检查玻璃反射、阳台窗、雨中入口灯、屋顶积水和上下楼时的遮雨切换。使用同一楼号和同一世界种子复核，再换种子检查左右镜像、窗位和交互轮廓。不得通过取消家具碰撞或暴露整层来规避遮挡问题。

## 调整位置

| 目标 | 入口与注意事项 |
|---|---|
| 云团范围与边缘 | cloud_field.gd 的 SCALE、DETAIL、EDGE_LOW、EDGE_HIGH。advance 中控制风速和夜间淡出，负坐标必须保留循环采样 |
| 风和雨丝稳定性 | advance_wind 积分树叶相位，_rain_phase 在传给 GPU 前对三层雨丝分别取模。网格周期 1024，改动时同步 rain_screen 和 verify_sky |
| 车漆和灯芯 | 房车与交通车的 painted 标记在 renderer 编码为蓝通道 0.845，灯芯使用 0.51。蓝通道还承载楼层投影、树叶、裂纹与蓝图，增添类型时检查取值范围 |
| 透明区域 | street_lens.gd 的 coverage、opening，stack_lighting 的 u_opening 与纵横半径，wire_clearance 的线缆渐隐 |
| 景深分层 | street_lens.gd 的 _push 和 indoors，tilt_shift 的 focus_radius。若改 MAX_BLOCKS，需与着色器的数组长度同步 |
| 辉光和移轴 | tilt_shift 的 bloom_gain 调整辉光，knee 控制阈值。blur_enabled 只切换移轴虚化 |
| 晴雨和昼夜 | world_data.gd 的 LIGHTING 和 sample_lighting。天气改变时保持日照方向、背景和照明判定同帧更新 |

## 播放与资源

- [field_audio](scripts/field_audio.gd) 的四条立体声循环分别为晴天林风与鸟鸣、夜虫、室外雨、屋顶雨。按天色、雨量、遮蔽和暂停状态混合，音量用实际步长过渡。闪电后延迟 1.1 至 2.8 秒播放远雷。
- 脚步由 locomotion_pose 的 landed 触发，按碰撞处理后的实际位移落脚。硬地、室内木地和湿地各有三个版本，相邻两步避免同一编号。潜行降低音量。独立随机源不消耗玩法随机序列。
- 撞门、门破裂和惊叫走 6 路世界定位声。相同资源 105 毫秒内去重，最多两路。背包、设备按钮与本地动作无需方位跟踪。
- CombatSystem.play_sfx 使用 [voice_pool](scripts/voice_pool.gd) 的 16 路短音，其中 4 路预留给重要动作。相同资源 42 毫秒内去重，最多三路，重叠每路再减 3 分贝。背包拉链和两台播放设备分别持有短音池。节点跟随各自场景释放。
- 随身听和唱机支持暂停续播，弹出会清理进度。唱机安装状态与面板显隐分开，离开房车后按距离衰减。随身听有声时唱机平滑降低 20 分贝，休止时恢复，保留进度和世界内声音事件。选择这一优先级是为了让两首歌曲同时播放时仍听清随身听。
- [音频总线](default_bus_layout.tres) 将 Field、Effects、Music 汇入 Master，最终限幅设置为 −1.5 dB。音频状态只影响听感，敌人感知仍由原有逻辑控制。

运行时直接加载随工程提供的音频和导入设置。原始 25 个 WAV 存在 assets/audio 根目录，游戏使用 assets/audio/mix 中对应的重制版。其中两条磁带保留曲目与原时长。另有 5 条声音用于关门、开关、拖动、饮水和挥动。assets/audio/field 保存 18 条场景音。重新生成需要 Python、NumPy、SciPy 与 soundfile。

```powershell
python tools/field_audio.py
python tools/remaster_audio.py
python tools/check.py --import-assets
```

前两项分别重建 field 和 mix。保留 OGG 的 .import 循环参数，导入后执行[专项测试](TESTING.md)。测试录音为游戏总线的数字信号，耳机与扬声器上的最终听感仍需分别验收。

## 空机默认配乐《晴空余温》（Minecraft 风格温暖钢琴 · 战斗时静音）

没有随身听或空卡槽时自动播放 `"base"`（`calm_*` 7 轨，68 BPM、F 大调/D 小调、48 小节 169.4 秒，采用 VSCO 2 真人立式钢琴柔音温暖和弦与大留白呼吸感，对标 C418 *Sweden / Wet Hands*）。**紧张与杀戮（战斗）状态自动平滑淡出为纯静音**（仅留环境声与脚步/丧尸声压迫感），脱离危险后在乐句边界温柔淡回。装带、暂停、退带、电台菜单压低及离开唱机淡回规则与原空机机制完全一致；原有《无人归来》仍完整保留于磁带 `cassette_ash`。重建脚本：`python tools/render_default_piano.py`。

没有随身听或空卡槽时自动播放。装带时在约 0.4 秒内淡出，手动暂停磁带和磁带休止期间保持静音。退带、失去随身听或离开唱机听音范围后约 1.14 秒淡回。电台菜单压低基础配乐。已经装入但尚未播放的磁带也拥有优先权。播放进度与情绪控制分离。空机钢琴不触发鼓花。

### 灰绿色磁带《无人归来》

这盘磁带使用 90 BPM 的独立时钟，48 小节约 128 秒。

《无人归来》五个主题共用 48 kHz 立体声时钟。1–16 小节留白，17–32 小节加对位和切分，33–43 小节推到峰值，44–48 小节逐层减奏并落在 D。按小节改变力度、重音位置、音区或节奏。平静时在曲尾安排休止。日常、温馨和公路等下一个两小节边界，紧张等下一小节，杀戮从第四拍鼓花进下一小节。等待时只认最新目标。

以下是创作参照，配乐使用原创旋律与编排。未导入参考录音。

| 场景 | 乐段 | 参考 | 编排 |
|---|---|---|---|
| 日常 | 空城余烬 | [C418 · Sweden](https://c418.bandcamp.com/track/sweden) | 低音托着三个下行琴音，下一小节只留余韵。 |
| 温馨 | 窗边的旧照片 | [久石让 · One Summer’s Day](https://classical.music.apple.com/cn/recording/joe-hisaishi-1950-pp92-1498699296) | 钢琴独奏接住前一段没弹完的旋律。 |
| 公路 | 废弃国道 | [朴树 · 平凡之路](https://www.youtube.com/watch?v=ecTSlaNM0Z0) | 拨弦向前，低鼓在后半拍追上来。 |
| 紧张 | 门后有东西 | [Hans Zimmer / James Newton Howard · Why So Serious?](https://music.apple.com/us/song/284530521) | 低音按三、三、二错开，上方两个相邻音慢慢挤在一起。 |
| 杀戮 | 怒潮 | [Metallica · Master of Puppets](https://www.metallica.com/songs/master-of-puppets.html) | 鼓花之后，降 D 强力和弦与双踩齐落，疾奏中突然转入半速重击。 |

### 琥珀色磁带《回家以前》

房车冰箱下层放置灰绿色《无人归来》 cassette_ash 和琥珀色《回家以前》 cassette_home 各一盘。前者使用 ash_ 七条音频资源，独立播放、暂停与退带，沿用原有的乐句切换和音量。后者沿用旧版 base_ 七轨与钢琴混音。两套均为 90 BPM。红蓝带保持原样。

| 场景 | 乐段 | 参考 | 编排 |
|---|---|---|---|
| 日常 | 沿街慢走 | [C418 · Sweden](https://c418.bandcamp.com/track/sweden) | 稀疏的琴音，长和弦之间留出呼吸。 |
| 温馨 | 一盏灯 | [久石让 · One Summer’s Day](https://classical.music.apple.com/cn/recording/joe-hisaishi-1950-pp92-1498699296) | 立式钢琴独奏，左手分解和弦托住右手旋律。 |
| 公路 | 过了下个弯 | [朴树 · 平凡之路](https://www.youtube.com/watch?v=ecTSlaNM0Z0) | 连续拨弦和稳定的低音，跟着车轮向前。 |
| 紧张 | 转角盲区 | [Hans Zimmer / James Newton Howard · Why So Serious?](https://music.apple.com/us/song/284530521) | 靠低音重复与相邻音的摩擦积累压力。 |
| 杀戮 | 断电前夜 | [Metallica · Master of Puppets](https://www.metallica.com/songs/master-of-puppets.html) | 一拍鼓花引出左右声道的失真吉他、闷音强力和弦与双踩。 |

### 暗金磁带《余烬挽歌》（`cassette_elegy`）

房车冰箱内额外放置一盘 `cassette_elegy`（铁锈灰暗金标签），76 BPM、D 小调/D 多利亚、48 小节（192 拍，151.58 秒），采用严格三段式递进（第一幕 1–16 小节荒凉铺陈 → 第二幕 17–36 小节悲壮高潮 → 第三幕 37–48 小节宿命回落与余韵结尾），每个小节独立变奏。切换氛围时按和声边界和谐延后进入（平静互切与退出等待 8 拍 2 小节乐句边界并 4 拍淡入淡出；紧张/杀戮等待 4 拍整小节强拍，杀戮于第 4 拍打开定音鼓+军鼓过门）。

| 场景 | 乐段 | 参考 | 编排 |
|---|---|---|---|
| 日常 | 灰烬旷野 | Gustavo Santaolalla · *The Last of Us* | 孤寂拨弦动机逐步叠加悲伤独奏大提琴与双吉他对位，尾声剥离回单音余韵。 |
| 温馨 | 熄灯前的守望 | Piotr Musiał · *This War of Mine* / 坂本龙一 | VSCO 2 真人立式钢琴，单手微光起步 → 流动分解和弦与双八度高潮 → 弱音 Dsus2 收束。 |
| 公路 | 无尽焦土 | John Murphy · *In the House - In a Heartbeat* / Max Richter | 清音电吉他八分律动与低音推进，第二幕宽广弦乐群与行军鼓点起势，尾声抽离渐隐。 |
| 紧张 | 暗影逼近 | Jóhann Jóhannsson · *The Beast (Sicario)* / Hans Zimmer | 次低音心跳、小二度擦弦震音、3+3+2 错拍低音弦乐与高潮低音铜管压迫。 |
| 杀戮 | 背水一战 | John Murphy · *In the House - In a Heartbeat*（末段爆发） | 第 4 拍定音鼓+军鼓过门引爆左右双轨失真强力和弦、双踩与史诗挽歌弦乐铜管，第三幕转半速重击收束。 |

重建脚本：`python tools/render_elegy_score.py`。

### 扩展主题磁带组（真人 VSCO 2 CE 采样升级，均 48 小节三段式 + 和声节拍延后切换）

| 磁带 ID | 标题 | 调性 / 速度 | 核心真人采样与主题编排 |
|---|---|---|---|
| `cassette_neon` | 霓虹停电夜 | C 小调 / 84 BPM | 复古模拟垫音 + Rhodes 电钢 + 真人弱音小号 + 独奏小提琴 + 暗潮合成器摇滚 |
| `cassette_alley` | 旧弄堂的夏天 | A 五声小调 / 82 BPM | 真人音乐会竖琴 + 表情长笛 + 立式钢琴 + 弦乐群 + 东方战鼓与失真吉他 |
| `cassette_mist` | 铁轨尽头的雾 | F# 弗里吉亚 / 72 BPM | 真人弓拉镲片/铁砧/刹车鼓 + 八音盒钢片琴 + 弦乐震音 + 工业重低音吉他 |
| `cassette_ferry` | 末班渡轮 | E 蓝调小调 / 88 BPM | 真人弱音小号 + 拨弦低音提琴 + 爵士立式钢琴 + 圆号铜管与硬核爵士摇滚 |
| `cassette_requiem` | 焚城史诗 | G 小调 / 80 BPM | 全编制真人弦乐群/大提琴/圆号/定音鼓 + 管风琴垫音 + 宏大末日交响摇滚 |
| `cassette_guofeng` | 山河月明 | D 五声小调 / 78 BPM | 古风中国风：真人音乐会竖琴（古筝感）+ 表情长笛 + 独奏小提琴 + 东方战鼓 |
| `cassette_mandopop` | 风吹老磁带 | G 大调/E 小调 / 92 BPM | 70–00 年代华语流行摇滚（伍佰/许巍风格）：清音扫弦 + 温暖钢琴 + 过载吉他与实鼓 |
| `cassette_country` | 尘土公路 | G 大调 / 96 BPM | 美国乡村：Boom-chick 拨弦低音提琴 + 真人 Fiddle 乡村小提琴 + 列车节拍 |
| `cassette_blues` | 锈铁酒馆 | A 12小节蓝调 / 74 BPM | 纯正 12 小节三连音慢蓝调：蓝调吉他 + 弱音小号呼应 + 哈蒙德风琴垫音 |
| `cassette_jpop` | 东京末班电车 | F 大调王道进行 / 104 BPM | 日系 City Pop / 轻摇滚：Rhodes 九和弦 + 灵动八度贝斯 + 表情长笛 |
| `cassette_anime` | 破晓之翼 | B 小调/D 大调 / 132 BPM | 二次元高燃动漫：高音立式钢琴分解 + 史诗弦乐群 + 圆号 + 高速 J-Rock 失真吉他 |

重建脚本：`python tools/vsco_bank.py` 后分别执行 `python tools/render_albums.py` 与 `python tools/render_albums_vol2.py`。

### 流行黑胶单曲唱片组（`TurntableDeck` 独立完整歌曲，64 小节标准流行曲式）

| 唱片 ID | 曲名 | 曲风 / 速度 | 对标参考与编曲特点 |
|---|---|---|---|
| `vinyl_soda` | 橘子汽水与海风 | 80s City Pop / 112 BPM | *Plastic Love / 园游会* — 弹性贝斯、Rhodes 九和弦、长笛、弱音小号间奏与升半音终极副歌 |
| `vinyl_jade` | 雨落青石板 | 华语 R&B 中国风 / 90 BPM | *青花瓷 / 爱很简单* — 竖琴古筝感、长笛、二胡韵味独奏小提琴与丝滑 R&B 808 律动 |
| `vinyl_disco` | 午夜霓虹迪斯科 | Synth-Pop / Nu-Disco / 118 BPM | *Blinding Lights / Get Lucky* — 洗脑合成器 Riff、四拍舞曲、放克切音与滤镜蓄力桥段 |
| `vinyl_coffee` | 旧毛衣与咖啡店 | 独立灵魂流行 / 94 BPM | *My Jinji / 三人游* — 摇摆拨弦贝斯、梦境电钢、轻刷鼓与弱音小号微醺间奏 |
| `vinyl_sunset` | 落日私奔计划 | 抒情流行摇滚 / 102 BPM | *Viva La Vida / 夜空中最亮的星* — 钢琴起歌、军鼓推高、宏大弦乐群与双轨电吉他合唱副歌 |
| `vinyl_kpop` | 首尔午夜节拍 | 韩国 K-Hip-Hop / 106 BPM | *NewJeans / Zion.T* — 808 滑音低音、Jersey-Club 弹性切分鼓点与清亮 Synth Pluck Hook |
| `vinyl_rap` | 街头黄金时代 | 黄金年代说唱 / 92 BPM | *Still D.R.E. / Nujabes* — 清脆断奏高音钢琴、MPC 摇摆重底鼓与西海岸 G-Funk 滑音主音 |

重建脚本：`python tools/render_vinyl_songs.py` 与 `python tools/gen_pop_vinyl_sprites.py`。

### 音源与增益

基础七轨为纯器乐。温馨段只使用两条立式钢琴声部。日常的持续和声属于乐器，雨声、风声、脚步等由原 Field、Effects 系统独立控制。基础组在 world_music 使用 2 倍线性增益，约 +6.02 dB。单独处理琴音极短的过强峰值，保留总线限幅。该增益不影响红蓝带、唱机和环境音。

钢琴使用 [Versilian Studios VSCO 2 Community Edition](https://versilian-studios.com/vsco-community/) 的 CC0 立式钢琴单音，取自 [Upright Piano](https://github.com/sgossner/VSCO-2-CE/tree/master/Keys/Upright%20Piano)。新配乐的军鼓、低鼓和镲片采用 [VSCO 2 CE Percussion](https://github.com/sgossner/VSCO-2-CE/tree/master/Percussion) 的 CC0 录音。公路和杀戮使用 [FreePats FSBS Direct](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html#FSBS_Direct) 的 CC0 电吉他直录，左右两次演奏分别取样，加过采样失真和箱体滤波。部分低音与持续和声由脚本合成。运行只需随工程提供的 OGG。重建时先用 `python tools/fetch_piano.py` 缓存音源，再用 `python tools/render_base_score.py` 生成《回家以前》，再执行 python tools/ash_bank.py 缓存吉他与打击乐，用 python tools/render_base_score.py --ash 生成《无人归来》，最后执行导入与测试。此流程不改红蓝带。

## 随身听与自适应配乐

在房车小冰箱的第二层可以找到随身听与两盘磁带。取到背包后将磁带拖入随身听，等装带动画结束再按播放。左上角随身听挂件显示曲名和情绪。关闭背包后继续播放。在播放中直接拖入另一盘会交叉淡化。暂停时装入另一盘需重新按播放。弹出会停止播放。原有录音仍供唱机使用。

| 磁带 | 节拍 | 长度 | 编排 |
|---|---:|---:|---|
| 红 · 弄堂晚班 | 80 BPM | 144 秒 | 木质拨弦、柔和长音、低鼓 |
| 蓝 · 雨后末班车 | 96 BPM | 120 秒 | 电钢琴、合成器、切分节拍 |

每盘 48 小节，4/4 拍。和声底轨和主旋律在五种编排里都保留。每个随身听单独创建 AudioStreamSynchronized，关联同盘七个等长循环的 OGG。素材末端的音符和混响延伸到开头。倒带动画与循环音频并行，暂停同时冻结卷轴和音频。

按下表从上到下优先匹配。情绪保持时间使用未被背包减速的帧时间，世界暂停时停止判断。换带淡化和音乐拍点使用播放时间。音乐仅读取玩法信号。

| 情绪 | 触发和退出 |
|---|---|
| 杀戮 | CombatSystem 确认感染者被击杀后维持 5 秒，期间再次击杀刷新到 7.5 秒。随后保留紧张感 4.5 秒 |
| 紧张 | 玩家受伤保持至少 6 秒。同层 90 单位内有追击记忆的感染者或 40 单位内近敌触发，安全车内忽略路过的敌人。压力达到 72 触发，低于 54 解除。危险消退后再保持 4.5 秒 |
| 公路 | 驾驶速度绝对值超过 9，起步确认 0.42 秒，停车保持 2.8 秒 |
| 温馨 | 在房车、商店或住宅等有屋顶的位置，状态稳定 1.25 秒 |
| 日常 | 其他状态稳定 1.25 秒 |

### 节拍、乐器与留白

一拍按四分音符计。普通变化落在半拍网格上，温馨加分解和弦，公路加律动。紧张与杀戮落在四分之一拍网格上。进入紧张后低音脉冲加入，保留原先的环境声部。击杀时在下一个整拍打开一拍鼓花，军鼓过渡到左右通鼓，接底鼓、军鼓和踩镲。连续击杀只延长段落。分轨始终由同一音频时钟驱动，音量包络按实际播放位置推进，帧率会影响开门的时刻。

平静时以八拍为乐句，每 10 至 14 个乐句安排一次休止。最后四拍渐收，留白 3 至 6 个乐句，两拍渐回。红带首次休止在 60 至 84 秒，蓝带在 50 至 70 秒。前者休止 18 至 36 秒，后者 15 至 30 秒。留白时分轨静音，时钟继续，环境音保留。危险可提前结束休止，手动暂停保持原位。两盘不同速度的磁带之间采用 1.65 秒等功率交叉淡化，切回时可反向继续。共用两个播放节点。

随身听独立增益 GAIN_DB 为 +5.5 dB，作用在分轨输出，唱机和雨声原有音量保留。监听时重点检查旋律在暴雨下的清晰度，避免鼓组峰值掩盖环境。

新增专辑时复用 [生成脚本](tools/render_score.py) 或离线制作同一拍点、同一长度的七条立体声轨，按底轨、日常、温馨、公路、紧张、整鼓、鼓花顺序注册到 [ALBUMS](scripts/adaptive_score.gd)，开启 OGG 循环。鼓花轨在每一拍预置一次过门，游戏只在需要时打开对应一拍。当前实现检查每盘 192 拍。调整曲长需同步检查和测试。已有的导入设置应与素材一起保留。重新生成后执行质量验收。
