# 源码索引

## 2026-12-18 东院连廊住宅

| 工作 | 入口 |
| --- | --- |
| 手工配置与使用约定 | [COURT_NOTES.md](COURT_NOTES.md)、[东院清单](levels/qinghe/east.json)、[关卡校验](tools/hand_level.py) 的 `check_arcade` |
| 用地和整楼 | [blueprint.gd](scripts/residence/blueprint.gd) 的 `make`、`from_lot`，以及 [city_plan.gd](scripts/city_plan.gd) 的 `populate` |
| 竖向窗列与住户 | [tenancy.gd](scripts/residence/tenancy.gd) 的 `stack`、`make`、`_furnish`、`finish_shell` |
| 楼梯、进出和采光 | [stair_course.gd](scripts/residence/stair_course.gd)、[section.gd](scripts/residence/section.gd) 的 `update`、`_blocked`、`_mask` |
| 精灵、窗帘、光照 | [bake_arcade.py](tools/bake_arcade.py)、[skin.gd](scripts/residence/skin.gd)、[lighting_probe.gd](scripts/lighting_probe.gd)、[stack_lighting.gdshaderinc](shaders/stack_lighting.gdshaderinc) |
| 蓝图与实走 | [verify_court_plan.gd](tools/verify_court_plan.gd)、[verify_arcade.gd](tools/verify_arcade.gd)、[verify_plates.gd](tools/verify_plates.gd) |

## 2026-12-18 手工关卡与图录

| 工作 | 入口 |
| --- | --- |
| 制作方法、开关、操作和示例 | [HAND_LEVEL.md](HAND_LEVEL.md) |
| 入口、区域、居民、镜头和地形 | [levels/courtyard.json](levels/courtyard.json) 与 [levels/qinghe](levels/qinghe)，空地用 [levels/blank.json](levels/blank.json) |
| 主循环与区域切换 | [game_main.gd](scripts/game_main.gd) 的 `level_path` 和 `_stream_at_player`，[hand/level.gd](scripts/hand/level.gd) 的 `setup / tick / _bind` |
| 物件、锚点、灯和固有碰撞 | [assembly.gd](scripts/hand/assembly.gd)、[stock.gd](scripts/hand/stock.gd)、[field_stock.json](assets/field_stock.json)、[refuge_stock.json](assets/refuge_stock.json) |
| 物品占地与碰撞校准 | [stock.gd](scripts/hand/stock.gd) 的 `pieces / contacts / fit`、[world_chunk_manager.gd](scripts/world_chunk_manager.gd) 的 `register_turned_wall / hits_wall`、[verify_library.gd](tools/verify_library.gd) |
| 按户布置、陈设密度、附着和拾取 | [flat.gd](scripts/hand/flat.gd) 的 `prepare / select_decor / install` 与 [101 室清单](levels/qinghe/compound.json)，实走见 [verify_flat.gd](tools/verify_flat.gd) |
| 图录交互类别与能力 | [interaction_rules.gd](scripts/hand/interaction_rules.gd)、[catalog.gd](scripts/hand/catalog.gd) 的 `search`、[library.gd](scripts/hand/library.gd) 的交互筛选 |
| 悬停、观察、重叠切换与入账 | [room_discovery.gd](scripts/hand/room_discovery.gd) 的 `step / can_commit`、[gold_hud.gd](scripts/gold_hud.gd) 的 `collect_detail`、[实走检查](tools/verify_discovery.gd) |
| 手电筛选与同屏描边 | [item_catalog.gd](scripts/item_catalog.gd) 的 `flashlight.reveal`、[reveal.gd](scripts/hand/reveal.gd)、[discovery_ink.gd](scripts/hand/discovery_ink.gd)、[遮罩](shaders/discovery_mask.gdshader)、[外沿](shaders/discovery_edge.gdshader) |
| 室内原画和预览 | [bake_flat_stock.gd](tools/bake_flat_stock.gd)、[flat_stock.json](assets/flat_stock.json)、[gallery_plans.gd](scripts/hand/gallery_plans.gd) 的 `home_views / section` |
| 住宅单元和固定商铺 | [buildings.gd](scripts/hand/buildings.gd)、[floor_book.gd](scripts/hand/floor_book.gd)、[residential.tres](assets/plans/residential.tres)、[market_plan.gd](scripts/market_plan.gd) |
| 气候、坡道、斑驳重绘 | [climate.gd](scripts/hand/climate.gd)、[ground.gd](scripts/hand/ground.gd)、[hand_finish.gdshaderinc](shaders/hand_finish.gdshaderinc)、[hand_ground.py](tools/hand_ground.py) |
| 只读图册、展台与场地图 | [library.gd](scripts/hand/library.gd)、[catalog.gd](scripts/hand/catalog.gd)、[plate.gd](scripts/hand/plate.gd)、[gallery_plans.gd](scripts/hand/gallery_plans.gd)、[survey.gd](scripts/hand/survey.gd) |
| 进度与物资 | [level_state.gd](scripts/hand/level_state.gd)、[loadout.gd](scripts/hand/loadout.gd)，共用 [WorldChunkStore](scripts/world_chunk_store.gd) |
| 资产、制作版本与测试 | [hand_index.py](tools/hand_index.py)、[hand_level.py](tools/hand_level.py)、[check.py](tools/check.py) 的 `verify_hand_sources / verify_hand_views` |

## 2026-12-15 街区住宅

阅读[样楼规则和实际动线](LANE_RESIDENCE.md)后，可按改动位置查找。

| 功能 | 源码与查找入口 |
|---|---|
| 楼层组合、种子、露台 | [slab_plan.gd](scripts/slab_plan.gd) 的 generate、terrace、room_at |
| 房间分区、隔墙、窗洞、门轴 | [home_layout.gd](scripts/home_layout.gd) 的 envelope、make、_room |
| 家具分组、靠墙与朝向 | [home_furnishing.gd](scripts/home_furnishing.gd) 的 furnish、_mount、sprite_turn |
| 家具净空、门扇扫掠、可达性 | [home_layout_checks.gd](tools/home_layout_checks.gd) 的 check |
| 入户、搜查、逐室遮盖、遮光、屋顶碰撞 | [lane_residence.gd](scripts/lane_residence.gd) 的 build、_container、_blocked、_mask、_append_structure |
| 原生切片和门洞对齐 | [bake_lane.gd](tools/bake_lane.gd)、[lane_voxels.gd](tools/lane_voxels.gd)、[lane_flats.gd](tools/lane_flats.gd)、[lane_yard.gd](tools/lane_yard.gd) |
| 选址、街具、视线和分楼查询 | WorldData._add_apartment、_add_lane_court，WorldPropCatalog.can_place_safely，WorldChunkManager.apartment_at |
| 共用楼梯、重开与楼内物品隔离 | ApartmentBuildingSystem.update、visitor_state、restore_visitor、owns_drop、is_roof_drop，game_main._update_apartment |
| 试玩入口和验收 | [visit_lane.tscn](tools/visit_lane.tscn)、[package_lane.py](tools/package_lane.py)、[verify_lane.gd](tools/verify_lane.gd)、[bench_lane.gd](tools/bench_lane.gd) |

## 2026-12-15 光影和声音入口

| 功能 | 源码与查找入口 |
|---|---|
| 时间与天气 | [game_main](scripts/game_main.gd) 的 _simulate、_update_lighting、_rain_phase、_render_frame 和 [world_data](scripts/world_data.gd) 的 sample_lighting、shadow_proj_vec |
| 云影与交互 | [cloud_field](scripts/cloud_field.gd) 的 advance、bind、submit、coverage 对应 [clouds](shaders/clouds.gdshaderinc) 的 cloud_cover、transmitted_sun。判定入口在 [lighting_probe](scripts/lighting_probe.gd) 的 sample_luminance |
| 绘制顺序与投影 | [stack_renderer](scripts/stack_renderer.gd) 的 sync_and_redraw、advance_wind、_local_shadow_projection、_draw_sun_shadows、_draw_light_shadows 和 [shadow_union](shaders/shadow_union.gdshader) |
| 人物被挡、不同高度的清晰度 | [相机](scripts/game_main.gd) 的 _tick_camera 调 [street_lens](scripts/street_lens.gd) 的 update。几何来自 [world_data](scripts/world_data.gd)、[地形](scripts/terrain_system.gd) 及车辆。[电线避让](shaders/wire_clearance.gdshader) 单独作用于缓存线段 |
| 切片顺序与缓存 | [stack_renderer](scripts/stack_renderer.gd) 的 sync_and_redraw、_draw_layers 与 [图集](scripts/stack_texture_atlas.gd) 的 regions。对照 [相同机位回归](tools/bench_lens.gd) |
| 材质与后处理 | [地面](shaders/ground_lighting.gdshader)、[街区边缘](shaders/district_edge.gdshader)、[堆叠物](shaders/stack_lighting.gdshader)、[辉光与移轴](shaders/tilt_shift.gdshader)、[雨幕](shaders/rain_screen.gdshader) |
| 环境与动作 | [field_audio](scripts/field_audio.gd) 的 step、lightning、play_at、update_mix 和 [voice_pool](scripts/voice_pool.gd) 的 setup、play。[总线](default_bus_layout.tres) 随项目加载 |
| 空机配乐 | [播放与让位](scripts/world_music.gd)、[空机钢琴](tools/render_default_piano.py)、[灰绿带和琥珀带](tools/render_base_score.py)、[钢琴采样](tools/fetch_piano.py)、[切换验证](tools/verify_base_music.gd) |
| 自适应配乐 | [情绪和混音](scripts/adaptive_score.gd) 的 ALBUMS、MIX、observe、advance，[随身听](scripts/cassette_deck.gd) 的 load_tape 与 toggle_play。[生成乐曲](tools/render_score.py) 和 [录音验证](tools/verify_score.gd)、[雨中配乐验证](tools/verify_score_rain.gd) |
| 设备 | [背包](scripts/backpack_ui.gd) 调用 [随身听](scripts/cassette_deck.gd) 和 [唱机](scripts/turntable_deck.gd) 的 tick_inventory。唱机的 mix_with_tape 与 update_proximity_audio 分离随身听和距离对音量的影响 |
| 工具 | [重建环境音](tools/field_audio.py)、[重制旧素材](tools/remaster_audio.py)、[云影和雨幕验证](tools/verify_sky.gd)、[混音验证](tools/verify_field.gd)、[设备验证](tools/verify_devices.gd)、[专项性能测试](tools/bench_sky.gd) |

## 2026-12-13 静态快照

下表行数和函数清单截至快照当日，新入口以上表及实际文件为准。

由脚本声明、显式类型名和资源路径静态提取。动态调用、信号接收者和运行时创建的资源需沿调用点继续追踪。函数数包含静态函数。原版数据取自本轮开始前的源码快照。

| 模块 | 原行数 | 当前行数 | 函数 | 显式引用 |
|---|---:|---:|---:|---|
| [ammo_cylinder_ui](scripts/ammo_cylinder_ui.gd) | 140 | 140 | 5 | game_fonts, ui_spring, world_data |
| [apartment_system](scripts/apartment_system.gd) | 1210 | 1210 | 30 | searchable_container, world_data |
| [axe_pose](scripts/axe_pose.gd) | — | 53 | 3 | combat_system |
| [backpack_ui](scripts/backpack_ui.gd) | 3810 | 3666 | 95 | cassette_deck, container_viewport_fade, equipment_panel_ui, equipment_system, game_fonts, item_price_tag_ui, player_inventory, pouch_motion, searchable_container, stacked_button_helper, stacked_hotbar, turntable_deck, ui_spring, ui_stack_draw, world_data |
| [barber_shop](scripts/barber_shop.gd) | 65 | 65 | 4 | world_data |
| [blueprint_build_ui](scripts/blueprint_build_ui.gd) | 321 | 321 | 11 | backpack_ui, game_fonts, rv_system, stacked_button_helper, ui_spring, world_data |
| [cassette_deck](scripts/cassette_deck.gd) | 339 | 339 | 28 | game_fonts, ui_spring, ui_stack_draw |
| [combat_system](scripts/combat_system.gd) | 444 | 441 | 14 | crowd_system, stack_renderer, world_data |
| [crowd_system](scripts/crowd_system.gd) | 1357 | 1358 | 28 | apartment_system, npc_base, npc_manager, rv_system, vehicle_visuals, world_data |
| [day_night_dial_ui](scripts/day_night_dial_ui.gd) | 196 | 196 | 9 | game_fonts, world_data |
| [equipment_panel_ui](scripts/equipment_panel_ui.gd) | 235 | 241 | 18 | backpack_ui, equipment_system, game_fonts, ui_spring, ui_stack_draw |
| [equipment_system](scripts/equipment_system.gd) | 224 | 224 | 13 |  |
| [flashlight_battery_ui](scripts/flashlight_battery_ui.gd) | 105 | 105 | 4 | game_fonts, ui_spring |
| [game_fonts](scripts/game_fonts.gd) | 75 | 75 | 5 |  |
| [game_main](scripts/game_main.gd) | 3201 | 3056 | 86 | aim_cone_mask, apartment_system, axe_pose, barber_shop, cassette_deck, combat_system, crowd_system, equipment_system, ground_lighting, hud_controller, light_layer, lighting_probe, little_girl_npc, locomotion_pose, merchant_npc, npc_manager, rain_screen, rv_system, searchable_container, stack_renderer, tilt_shift, turntable_deck, vehicle_visuals, world_chunk_manager, world_chunk_store, world_data, world_view |
| [gold_hud](scripts/gold_hud.gd) | 206 | 206 | 10 | game_fonts, stacked_hotbar, ui_spring, ui_stack_draw |
| [hand_cursor_ui](scripts/hand_cursor_ui.gd) | 237 | 237 | 5 | ui_stack_draw, world_data |
| [hud_controller](scripts/hud_controller.gd) | 236 | 236 | 8 | ammo_cylinder_ui, backpack_ui, blueprint_build_ui, day_night_dial_ui, flashlight_battery_ui, game_fonts, gold_hud, hand_cursor_ui, item_inspect_ui, item_price_tag_ui, lockpick_ui, manual_paper_ui, merchant_trade_ui, quick_wheel_ui, radio_menu_ui, search_ring_ui, smartwatch_ui, stacked_hotbar, water_tank_ui, world_chunk_store, world_data |
| [item_catalog](scripts/item_catalog.gd) | 371 | 377 | 10 |  |
| [item_inspect_ui](scripts/item_inspect_ui.gd) | 319 | 319 | 7 | cassette_deck, game_fonts, stacked_button_helper, ui_spring, world_data |
| [item_price_tag_ui](scripts/item_price_tag_ui.gd) | 388 | 388 | 7 | game_fonts, ui_spring, ui_stack_draw, world_data |
| [light_layer](scripts/light_layer.gd) | 54 | 54 | 2 |  |
| [lighting_probe](scripts/lighting_probe.gd) | 172 | 172 | 4 | stack_renderer |
| [little_girl_npc](scripts/little_girl_npc.gd) | 47 | 47 | 1 | barber_shop, npc_base, world_data |
| [lockpick_ui](scripts/lockpick_ui.gd) | 324 | 324 | 11 | game_fonts, ui_spring, world_data |
| [manual_paper_ui](scripts/manual_paper_ui.gd) | 639 | 639 | 13 | game_fonts, rv_system, ui_spring, world_data |
| [locomotion_pose](scripts/locomotion_pose.gd) | — | 69 | 2 | — |
| [merchant_npc](scripts/merchant_npc.gd) | 200 | 200 | 6 | npc_base, world_data |
| [merchant_trade_ui](scripts/merchant_trade_ui.gd) | 736 | 734 | 20 | backpack_ui, game_fonts, gold_hud, item_price_tag_ui, merchant_npc, stacked_button_helper, ui_spring, ui_stack_draw, world_data |
| [npc_base](scripts/npc_base.gd) | 481 | 481 | 9 | world_data |
| [npc_manager](scripts/npc_manager.gd) | 120 | 120 | 10 | barber_shop, combat_system, crowd_system, npc_base, world_data |
| [player_inventory](scripts/player_inventory.gd) | 0 | 57 | 4 | equipment_system, stacked_hotbar |
| [pouch_motion](scripts/pouch_motion.gd) | 0 | 126 | 1 |  |
| [quick_wheel_ui](scripts/quick_wheel_ui.gd) | 292 | 292 | 13 | game_fonts, ui_spring, ui_stack_draw, world_data |
| [radio_menu_ui](scripts/radio_menu_ui.gd) | 262 | 262 | 9 | game_fonts, ui_spring |
| [rv_system](scripts/rv_system.gd) | 892 | 892 | 41 | cassette_deck, combat_system, crowd_system, searchable_container, stack_renderer, turntable_deck, vehicle_visuals, world_data |
| [search_ring_ui](scripts/search_ring_ui.gd) | 67 | 67 | 4 | game_fonts |
| [searchable_container](scripts/searchable_container.gd) | 277 | 277 | 4 |  |
| [smartwatch_ui](scripts/smartwatch_ui.gd) | 321 | 327 | 13 | game_fonts, ui_spring, world_data |
| [stack_renderer](scripts/stack_renderer.gd) | 926 | 1020 | 16 | stack_lighting, stack_outline, stack_texture_atlas, world_data |
| [stack_texture_atlas](scripts/stack_texture_atlas.gd) | 132 | 144 | 6 |  |
| [stacked_button_helper](scripts/stacked_button_helper.gd) | 95 | 95 | 5 | ui_stack_draw, world_data |
| [stacked_hotbar](scripts/stacked_hotbar.gd) | 648 | 648 | 35 | game_fonts, ui_spring, ui_stack_draw, world_data |
| [terrain_system](scripts/terrain_system.gd) | 132 | 132 | 10 |  |
| [turntable_deck](scripts/turntable_deck.gd) | 472 | 472 | 23 | cassette_deck, game_fonts, ui_spring, ui_stack_draw |
| [ui_spring](scripts/ui_spring.gd) | 15 | 15 | 1 |  |
| [ui_stack_draw](scripts/ui_stack_draw.gd) | 160 | 160 | 8 |  |
| [vehicle_visuals](scripts/vehicle_visuals.gd) | 133 | 133 | 4 | world_data |
| [water_tank_ui](scripts/water_tank_ui.gd) | 358 | 358 | 9 | game_fonts, stacked_button_helper, ui_spring, world_data |
| [world_chunk_manager](scripts/world_chunk_manager.gd) | 117 | 268 | 19 | world_chunk_store |
| [world_chunk_store](scripts/world_chunk_store.gd) | 232 | 254 | 27 |  |
| [world_data](scripts/world_data.gd) | 810 | 822 | 16 | barber_shop, rv_system, searchable_container, terrain_system, world_chunk_manager, world_prop_catalog |
| [world_prop_catalog](scripts/world_prop_catalog.gd) | 219 | 219 | 4 | terrain_system, world_data |
| [world_view](scripts/world_view.gd) | 0 | 284 | 6 | apartment_system, backpack_ui, barber_shop, crowd_system, lighting_probe, rv_system, stack_renderer, world_data |
| [aim_cone_mask](shaders/aim_cone_mask.gdshader) | 43 | 43 | 1 |  |
| [container_viewport_fade](shaders/container_viewport_fade.gdshader) | 25 | 25 | 1 |  |
| [ground_lighting](shaders/ground_lighting.gdshader) | 322 | 322 | 7 |  |
| [rain_screen](shaders/rain_screen.gdshader) | 99 | 99 | 4 |  |
| [stack_lighting](shaders/stack_lighting.gdshader) | 361 | 361 | 3 |  |
| [stack_outline](shaders/stack_outline.gdshader) | 31 | 31 | 1 |  |
| [tilt_shift](shaders/tilt_shift.gdshader) | 67 | 67 | 1 |  |

## 函数索引

### ammo_cylinder_ui

`_ready` · `set_state` · `_process` · `_draw` · `_draw_cylinder_stack`

### apartment_system

`setup` · `_build_room_doors` · `_wing_local_to_world` · `_world_to_wing_local` · `_room_at_world` · `_build_unit_colliders` · `_build_unit_containers` · `_stock_unit_container_loot` · `slice_step` · `_has_valid_flight` · `floor_z_height` · `roof_deck_z` · `toggle_roof_access` · `is_point_in_building_footprint` · `is_player_inside` · `get_location_label` · `update` · `collides` · `is_point_in_ground_shelter` · `get_ground_shelter_waypoints` · `get_darkest_stairwell_spot` · `get_destructibles_on_floor` · `collides_dining_table` · `collides_for_actor` · `zombie_collides` · `_has_unit_wall_los` · `get_interactable_candidates` · `get_occ_lighting_params` · `toggle_door` · `append_draw_items`

### backpack_ui

`_play_zip_sfx` · `_ready` · `bind_hotbar` · `set_player_state` · `open_bag` · `open_turntable_panel` · `open_with_container` · `restore_trade_items` · `close_bag` · `_redraw_all` · `toggle_bag` · `get_open_progress` · `get_watch_dock_pos` · `get_container_rect` · `get_bag_rect` · `is_dragging` · `has_backpack_equipped` · `current_bag_id` · `current_bag_cap` · `item_effective_vol` · `extract_bag_contents_for_drop` · `take_last_dropped_bag_contents` · `restore_bag_contents` · `used_capacity` · `held_pouch_vol` · `total_weight_g` · `get_weight_speed_mul` · `can_add_item` · `_hd_tex_for` · `_world_tex_for` · `_world_slices_for` · `_is_stackable_item` · `add_pouch_item` · `add_grid_item` · `consume_item_anywhere` · `count_item_total` · `_cancel_drag` · `_process` · `_tick_item_focus` · `_tick_focus_items` · `_tick_focus_scale` · `_focused_container_item` · `_focus_draw_index` · `_tick_drag_and_scoop` · `_gui_input` · `_find_pouch_item_at` · `_find_belt_slot_at` · `_try_grab` · `_try_scoop_under_mouse` · `_on_scoop_item_added` · `_return_scoop_entry` · `_cancel_scoop` · `_try_release_scoop` · `_spawn_bag_sparks` · `_tap_ammo_box` · `_find_flashlight_under` · `_find_revolver_under` · `_return_loaded_cassette` · `_try_release` · `_draw` · `_on_cont_canvas_draw` · `_on_overlay_canvas_draw` · `get_hand_cursor_info` · `get_player_tex` · `_draw_left_portrait_panel` · `_draw_shaped_rucksack` · `_draw_revolver_loading_showcase` · `_draw_flashlight_loading_showcase` · `_draw_stack_slice_range` · `_draw_stack_slice_range_on` · `_draw_hd_stacked_item` · `_draw_hd_stacked_item_vec` · `_draw_hd_stacked_item_vec_on` · `_draw_sloshing_water_bottle_on` · `_tick_container_search_and_physics` · `_trigger_nav_btn_juice` · `_try_click_cont_nav` · `_find_container_zone_at` · `_try_click_container_door` · `_find_container_item_at` · `_draw_container_panel_on` · `_draw_container_nav_and_title` · `_draw_stacked_nav_btn` · `_open_item_context_menu` · `_try_click_context_menu` · `_ensure_glow_radial_tex` · `_draw_rarity_outer_glow_on` · `_draw_context_menu_on` · `_is_item_revealing` · `_spawn_loot_reveal` · `_tick_loot_reveals` · `_spawn_fresh_gleam` · `_draw_star4_glint` · `_draw_fresh_gleams_on` · `_draw_loot_reveals_on`

### barber_shop

`setup` · `tick` · `door_leaf_center` · `append_draw_items`

### blueprint_build_ui

`_ready` · `open_for_rv` · `close_ui` · `try_drop_from_backpack` · `_on_material_added` · `_spawn_sparks` · `_process` · `_has_point` · `_gui_input` · `_tex_for` · `_draw`

### cassette_deck

`is_tape` · `title_for` · `name_for` · `icon_for` · `world_icon` · `icon_slices` · `world_slices` · `_ready` · `attach_badge` · `set_slot_indicator` · `_sound` · `tick_inventory` · `_process` · `_start_rewind` · `_stop` · `load_tape` · `eject` · `toggle_play` · `_origin` · `_project` · `accepts_tape` · `button_at` · `_key_rect` · `_stack` · `draw_showcase` · `_draw_reel` · `_draw_badge` · `_draw_slot_indicator`

### combat_system

`setup` · `play_sfx` · `switch_weapon` · `start_reload` · `load_single_round` · `get_reload_progress` · `tick` · `fire` · `melee` · `_damage_actor` · `try_fire_npc` · `_spawn_blood_pool` · `_spawn_glass_shatter` · `format_status`

### crowd_system

`set_npc_manager` · `is_blocked_for_actor` · `has_actor_los` · `setup` · `_blocked_for_npc` · `_can_melee_hit_player` · `_is_in_building_shelter` · `_find_nearest_building_shelter` · `_steer_around_obstacles` · `_apply_zombie_gait` · `_build_traffic` · `populate_initial` · `spawn_resident` · `queue_horde` · `count_alive_zombies` · `emit_noise` · `alert` · `_can_zombie_see_player` · `_trigger_startle` · `spawn_gib` · `_path_has_no_sun` · `_tick_breach_sweep` · `_try_bash_blocking_destructible` · `tick` · `_tick_gibs` · `_tick_traffic` · `_advance_traffic` · `_tick_residents`

### day_night_dial_ui

`_ready` · `set_time` · `set_reveal` · `_process` · `_has_point` · `_gui_input` · `_sample_sky_color` · `_draw` · `_draw_dial_stack`

### equipment_panel_ui

`_init` · `toggle` · `close` · `is_dragging_worn` · `trigger_lock_pulse` · `get_open_progress` · `tick` · `slot_at` · `slot_center` · `hovered_item_info` · `begin_drag_from_slot` · `update_drag` · `finish_drag` · `hit_close` · `panel_contains` · `_target_offset_for` · `_body_anchor_offset` · `draw_panel`

### equipment_system

`_init` · `load_defaults` · `_make_worn_item` · `slot_for_item` · `is_wearable` · `get_item` · `has_item` · `equip` · `unequip` · `get_composite_tex` · `_is_skin_px` · `wear_color` · `get_combined_effects`

### flashlight_battery_ui

`_ready` · `set_state` · `_process` · `_draw`

### game_fonts

`ui` · `pixel` · `title` · `narrative` · `draw_outlined`

### game_main

`_ready` · `_setup_input_actions` · `_trigger_key` · `_advance_clock` · `_update_lighting` · `_build_debug_time_ui` · `_is_any_modal_ui_open` · `_camera_input_locked` · `_unhandled_input` · `_start_action` · `_equipped_id` · `_find_hotbar_slot_anchor` · `_is_weapon_equipped` · `_current_aim_half_rad` · `_on_hotbar_item_landed` · `_release_drag_table` · `_toggle_backpack` · `_on_backpack_item_used` · `_use_blueprint_rain` · `_open_merchant_trade_now` · `_tick_delayed_gold_pops` · `_tick_merchant_trade` · `_on_merchant_trade_confirmed` · `_on_merchant_trade_celebration_finished` · `_on_merchant_trade_cancelled` · `_exit_merchant_trade` · `_on_lockpick_door_unlocked` · `_on_blueprint_build_sfx` · `_on_blueprint_build_completed` · `_on_water_tank_replace_sponge` · `_on_water_tank_fill_bottle` · `_on_water_tank_direct_drink` · `_try_manual_load_revolver` · `_try_load_battery_into_flashlight` · `_toggle_flashlight` · `_flashlight_active` · `_has_line_of_sight` · `_item_detect_range` · `_try_start_hotbar_reload` · `_current_actor_z` · `_on_backpack_item_dropped` · `_consume_water_anywhere` · `_on_collectible_revealed` · `_on_item_inspect_requested` · `_on_quick_wheel_action` · `_on_radio_menu_action` · `_use_equipped_water` · `_route_pickup` · `do_interact` · `_on_container_item_taken` · `_on_container_item_stored` · `_spawn_grab_ripple` · `try_fire` · `_on_player_hit` · `_sync_backpack` · `_process` · `_tick_ui_input` · `_simulation_delta` · `_simulate` · `_update_hud_and_holds` · `_tick_player` · `_spawn_sound_ripple` · `_on_zombie_dark_sound` · `_on_zombie_wall_slam` · `_on_zombie_startle` · `_on_destructible_bashed` · `_on_zombie_blood_drip` · `_on_zombie_sun_burn_fx` · `_tick_fx` · `_spawn_dust` · `_get_cached_tex_image` · `_mouse_in_stack` · `_hover_item_id_for` · `_hover_rarity_for` · `_hover_outline_color_for` · `_hover_text_outline_color_for` · `_target_requires_light` · `_is_target_lit_enough` · `_tick_interaction` · `_is_misc_pickup_hoverable` · `_find_hover_candidate` · `_tick_camera_turn` · `_tick_camera` · `_render_frame`

### gold_hud

`_ready` · `bind_hotbar` · `can_spend` · `add_gold_instant` · `spend_to` · `_badge_center` · `collect_from` · `_spawn_sparks` · `_process` · `_draw`

### hand_cursor_ui

`_ready` · `_exit_tree` · `set_hand_state` · `_process` · `_draw`

### hud_controller

`_ready` · `toggle_perf` · `show_perf` · `update_clock` · `spawn_float_toast` · `_process` · `update_hover_tooltip` · `update_hud`

### item_catalog

`spec` · `hd_tex` · `hd_slices` · `world_tex` · `world_slices` · `is_stackable` · `load_readout` · `is_loadable` · `accepts_load` · `effective_volume`

### item_inspect_ui

`_ready` · `open_inspect` · `close_inspect` · `_inspect_tex_for` · `_process` · `_gui_input` · `_draw`

### item_price_tag_ui

`tick` · `_build_view_data` · `_wrap_text` · `_draw_rarity_fastener` · `_draw_hanging_price_tag` · `draw_tag_pill` · `draw_tag`

### light_layer

`_ready` · `_draw`

### lighting_probe

`sync_from_renderer` · `sample_occ` · `sample_luminance` · `can_interact_at`

### little_girl_npc

`_init`

### lockpick_ui

`_ready` · `open_for_door` · `close_ui` · `is_pick_inserted` · `try_insert_lockpick` · `_update_layout` · `_input` · `_process` · `_spawn_sparks` · `_draw_stack_3d` · `_draw`

### manual_paper_ui

`_ready` · `open_manual` · `close_manual` · `switch_tab` · `turn_page` · `_process` · `_gui_input` · `_build_page_entries` · `_draw` · `_ease_page` · `_draw_flat_page_entries` · `_draw_curling_sheet` · `_draw_corner_cue`

### merchant_npc

`_init` · `make_seller` · `evaluate_cart` · `get_rule_label` · `evaluate_offer` · `to_draw_item`

### merchant_trade_ui

`_ready` · `bind_backpack` · `bind_gold_hud` · `is_sell_mode` · `_taken_items_in_sell` · `_evaluate_active_offer` · `open_trade` · `restore_snapshots` · `close_trade` · `is_celebrating` · `is_cancelling` · `start_cancel_rollback` · `get_highlight_tag` · `get_staged_items` · `_anchor_rect` · `_update_buttons` · `_input` · `_process` · `_draw` · `_draw_portrait_bubble_header`

### npc_base

`get_state_name` · `take_player_damage` · `take_zombie_damage` · `notify_noise` · `_enter_startle` · `_step_behavior_tree` · `tick` · `_clamp_to_home` · `to_draw_item`

### npc_manager

`clear` · `spawn` · `get_target` · `list_target_ids` · `apply_zombie_hit` · `notify_noise` · `find_nearest_alive_for_zombie` · `tick` · `_find_nearest_zombie` · `append_draw_items`

### player_inventory

`restore_bag_contents` · `used_capacity` · `total_weight_g` · `count_item_total`

### pouch_motion

`tick`

### quick_wheel_ui

`_ready` · `configure_icons` · `get_center_pos` · `get_notebook_dock_pos` · `get_watch_dock_pos` · `open_wheel` · `release_and_close` · `_input` · `get_open_progress` · `_process` · `_build_annular_sector` · `_draw` · `_draw_stacked_icon`

### radio_menu_ui

`_ready` · `open_radio` · `close_radio` · `toggle_radio` · `get_open_progress` · `_process` · `_gui_input` · `_trigger_current` · `_draw`

### rv_system

`setup` · `stamp_prop_into_body` · `to_world` · `to_local` · `sync_world_positions` · `is_point_inside` · `cabin_door_pos` · `cab_door_pos` · `water_tank_pos` · `turntable_world_pos` · `place_turntable` · `place_rain_blueprint` · `all_rain_materials_ready` · `install_rain_collector` · `replace_sponge` · `tick_rain_and_water` · `driver_seat_pos` · `is_in_transit` · `start_enter_transit` · `start_exit_transit` · `start_cab_enter_transit` · `start_sit_in_transit` · `start_sit_out_transit` · `tick_transit` · `blocks_npc` · `collides_world` · `enter_driving` · `exit_driving_to_interior` · `driver_seated_world_pos` · `_step_roof_fade` · `tick_visuals` · `pickup_visual` · `get_visual_pitch` · `get_draw_angle` · `get_draw_lean` · `append_draw_items` · `_make_hover_overlay` · `tick_driving` · `_hits_world` · `_overlap_score` · `_spawn_roadkill_blood`

### search_ring_ui

`_ready` · `set_search_state` · `_process` · `_draw`

### searchable_container

`get_spec` · `create_instance` · `_roll_loot_entry` · `ensure_active_zone_searching`

### smartwatch_ui

`_ready` · `set_metrics` · `set_dock_state` · `open_closeup` · `close_closeup` · `_target_dock` · `_process` · `_has_point` · `_gui_input` · `_draw` · `_draw_watch_stack` · `_draw_compact_oled` · `_draw_detailed_oled`

### stack_renderer

`_ready` · `_static_candidate` · `view_radius` · `sync_and_redraw` · `_draw_blood_pools` · `_tree_wind_sample` · `_sweep_reaches_view` · `_draw_sun_shadows` · `_draw_light_shadows` · `_draw_glass_pane` · `_draw_static_cache` · `_draw` · `_draw_outlines` · `_draw_wires` · `_draw_fx` · `_sort_depth`

### stack_texture_atlas

`_init` · `_new_page` · `prepare` · `lookup` · `flush` · `_pack_texture`

### stacked_button_helper

`make_state` · `tick` · `trigger` · `draw_button` · `consumable_tint`

### stacked_hotbar

`set_backpack_mode` · `set_drag_hover_slot` · `trigger_slot_lock` · `_cur_scale` · `set_bag_count` · `can_fit_in_hotbar` · `fly_pickup_to_bag` · `_ready` · `_init_slots` · `expand_slots` · `reveal` · `toggle_pinned` · `select_slot` · `cycle_slot` · `get_selected_item` · `get_item_count` · `consume_selected` · `find_target_slot` · `_is_slot_reserved` · `fly_pickup_to_slot` · `add_item_immediate` · `_commit_to_slot` · `_get_slot_center` · `_get_bag_center` · `get_watch_dock_pos` · `get_bag_rect` · `_input` · `get_slot_rect` · `_process` · `_draw` · `count_item_in_hotbar` · `consume_one_in_hotbar` · `_hd_tex_for` · `_hd_slices_for` · `_draw_stacked_icon`

### terrain_system

`clear` · `add_zone` · `add_ramp` · `add_overpass_deck` · `get_elevation` · `sample_ramp_z` · `get_slope_vec` · `update_road_layer` · `collides_layer` · `tick_cutaways`

### turntable_deck

`is_vinyl` · `name_for` · `_ready` · `attach_badge` · `set_slot_indicator` · `_sound` · `tick_inventory` · `update_proximity_audio` · `_process` · `_stop` · `load_vinyl` · `eject` · `toggle_play` · `_origin` · `_project` · `_btn_rect` · `accepts_vinyl` · `handle_click` · `_stack` · `_draw_smoked_box_lid` · `_draw_external_button` · `draw_showcase` · `_draw_slot_indicator`

### ui_spring

`step_velocity`

### ui_stack_draw

`draw_slices` · `draw_icon` · `draw_icon_fitted` · `radial_tilt_angles` · `draw_hotbar_slot_frame` · `spawn_dust` · `tick_dust` · `draw_dust`

### vehicle_visuals

`advance_wheel_phase` · `tick_traffic_suspension` · `append_traffic_car` · `append_wheels`

### water_tank_ui

`_ready` · `open_tank` · `close_tank` · `sync_live` · `_spawn_splash` · `_process` · `_gui_input` · `_draw` · `_draw_slices`

### world_chunk_manager

`clear` · `world_to_chunk` · `register_collider` · `register_building` · `register_prop` · `get_active_chunks` · `collides` · `get_buildings_near` · `get_props_near` · `props_in_view` · `_index` · `register_wall` · `blocks_sight` · `register_container` · `containers_near` · `hits_wall` · `register_shade` · `in_static_shadow` · `_segment_hits_rect`

### world_chunk_store

`_init` · `set_world_seed` · `export_seed_code` · `parse_seed_code` · `set_chunk_summary` · `get_chunk_summary` · `save_to_file` · `load_from_file` · `chunk_coord_for` · `chunk_origin` · `hash_int` · `chunk_seed` · `building_seed` · `make_rng` · `building_key` · `record_delta` · `get_delta` · `has_delta` · `clear_delta` · `delta_count` · `active_chunk_count` · `get_active_chunks` · `is_chunk_active` · `update_active_chunks` · `resolve_building_state` · `to_dict` · `from_dict`

### world_data

`apply_destructible_hit` · `destructible_spring_fx` · `build_district` · `_add_prop_box` · `_add_searchable_container` · `hit_glass_at` · `collides` · `sample_lighting` · `shadow_proj_vec` · `is_in_shadow` · `find_nearest_shadow_spot` · `step_shop_door` · `step_shop_roof` · `shop_roof_opacity` · `_make_item` · `_add_building`

### world_prop_catalog

`get_catalog` · `list_by_category` · `can_place_safely` · `make_prop_bundle`

### world_view

`tick_hover` · `pickup_scale` · `_is_misc_pickup_visible` · `append_district` · `append_crowd` · `append_overpass`

### aim_cone_mask

`fragment`

### container_viewport_fade

`fragment`

### ground_lighting

`sample_occ` · `hash21` · `vnoise` · `rain_dark_dots` · `puddle_ripples` · `vertex` · `fragment`

### rain_screen

`hash21` · `vnoise` · `rain_layer` · `fragment`

### stack_lighting

`sample_occ` · `vertex` · `fragment`

### stack_outline

`fragment`

### tilt_shift

`fragment`
