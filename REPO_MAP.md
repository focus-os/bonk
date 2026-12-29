# REPO_MAP

## Tree
```text
├── scenes/
│   └── main.tscn
├── scripts/
│   ├── audio/
│   │   └── sfx_synth.gd
│   ├── config/
│   │   ├── combat_config.gd
│   │   ├── objective_config.gd
│   │   └── upgrade_config.gd
│   ├── entities/
│   │   ├── camera_juice.gd
│   │   ├── enemy_pool.gd
│   │   ├── enemy_vat_baker.gd
│   │   ├── kill_aura.gd
│   │   ├── mixamo_anim_map.gd
│   │   ├── pickup_pool.gd
│   │   ├── player.gd
│   │   ├── projectile_pool.gd
│   │   ├── retro_sword.gd
│   │   ├── vertical_camera_rig.gd
│   │   └── vfx_pool.gd
│   ├── shaders/
│   │   ├── hero_rim.gdshader
│   │   ├── kill_aura_wispy.gdshader
│   │   ├── landmark_dither.gdshader
│   │   ├── shrine_ring.gdshader
│   │   ├── skeleton_horde.gdshader
│   │   └── tree_dither.gdshader
│   ├── tools/
│   │   ├── bake_skeleton_vat.gd
│   │   └── ps1_atlas_baker.gd
│   ├── ui/
│   │   ├── damage_numbers.gd
│   │   ├── edge_indicator_overlay.gd
│   │   ├── minimap_baker.gd
│   │   ├── minimap_overlay.gd
│   │   ├── speedline_ring.gd
│   │   ├── tablet_controls.gd
│   │   └── touch_layout_manager.gd
│   ├── world/
│   │   ├── arena_builder.gd
│   │   ├── atlas_cells.gd
│   │   ├── blob_shadow_layer.gd
│   │   ├── breakable_pot_grid.gd
│   │   ├── chunk_collider_builder.gd
│   │   ├── clutter_clearance.gd
│   │   ├── environment_rig.gd
│   │   ├── map_objectives.gd
│   │   ├── objective_spawner.gd
│   │   ├── ps1_prop_meshes.gd
│   │   ├── retro_textures.gd
│   │   ├── spatial_grid.gd
│   │   ├── terrain_math.gd
│   │   └── vertex_ao_baker.gd
│   └── main.gd
├── shaders/
│   ├── enemy_vat_ps1.gdshader
│   ├── minimap_bg.gdshader
│   ├── ps1_atlas_opaque.gdshader
│   └── speedline_ring.gdshader
└── project.godot
```

## project.godot
- renderer: renderer/rendering_method=gl_compatibility, renderer/rendering_method.mobile=gl_compatibility
- physics: default
- autoloads: none
- inputs: none

## GDScript
### scripts/audio/sfx_synth.gd (class_name SfxSynth; extends Node)
- _ready:L68-L75, _process:L78-L79, _exit_tree:L82-L104, _ensure_master_limiter:L107-L118, _ensure_wind_bus:L121-L138, _ensure_baked:L141-L156, _build_player_pool:L159-L168, _build_poly_players:L171-L174, _make_poly_player:L177-L187, _build_speed_audio_players:L190-L217, set_muted:L220-L236, is_muted:L239-L240, step_speed_audio:L243-L268, play_bhop_cue:L271-L275, reset_speed_audio:L278-L288, _bake_wind_loop:L291-L305, _bake_slide_loop:L308-L323, _bake_bhop_cue:L326-L339, _apply_loop_crossfade:L342-L348, get_clip:L352-L356, get_clip_names:L359-L360, _play_clip:L363-L377, _play_poly:L380-L391, play_bonk_hit:L394-L402, play_enemy_kill:L405-L413, play_xp_pickup:L416-L429, play_jump_slam:L432-L433, play_level_up:L436-L437, play_player_hurt:L440-L441, play_gold_pickup:L444-L448, play_shrine_complete:L451-L452, play_chest_open:L455-L456, _make_wav:L459-L478, _bake_bonk_hit:L481-L494, _bake_enemy_kill:L497-L512, _bake_xp_pickup:L515-L529, _bake_jump_slam:L532-L550, _bake_level_up:L553-L575, _bake_player_hurt:L578-L593, _bake_gold_pickup:L596-L608, _bake_shrine_complete:L611-L631, _bake_chest_open:L634-L654
### scripts/config/combat_config.gd (class_name CombatConfig; extends RefCounted)
### scripts/config/objective_config.gd (class_name ObjectiveConfig; extends RefCounted)
- get_chest_cost:L110-L111, gold_per_kill:L114-L126, get_shrine_buff:L129-L132, roll_shrine_choices:L135-L144, roll_chest_buff:L147-L150
### scripts/config/upgrade_config.gd (class_name UpgradeConfig; extends RefCounted)
- xp_for_level:L155-L158, xp_per_kill:L161-L166, default_levels:L169-L178, get_definition:L181-L184, get_level_description:L187-L193, get_bonk_bolt_stats:L196-L198, get_kill_aura_stats:L201-L203, get_jump_slam_stats:L206-L208, get_move_speed_mult:L211-L213, get_pickup_radius:L216-L218, get_global_damage_mult:L221-L223, roll_choices:L226-L287
### scripts/entities/camera_juice.gd (class_name CameraJuice; extends Node; @export L20-L21)
- get_roll_deg:L30-L31, get_dip_y:L34-L35, _compute_base_fov:L38-L47, trigger_landing_dip:L50-L52, trigger_bhop_kick:L55-L56, reset:L59-L68, step_juice:L71-L105
### scripts/entities/enemy_pool.gd (class_name EnemyPool; extends Node3D)
- _init:L169-L170, _ready:L173-L176, _allocate:L179-L220, get_active_count:L223-L224, get_active_positions_ref:L227-L228, get_vat_bytes_total:L231-L232, _build_multimeshes:L235-L341, get_skeleton_mesh:L344-L345, get_skeleton_material:L348-L349, prepare_warmup:L352-L370, finish_warmup:L373-L374, get_scaled_enemy_hp:L377-L380, get_scaled_enemy_speed:L383-L387, _sync_multimesh_counts:L390-L395, get_desired_enemy_budget:L398-L409, get_player_velocity_xz:L412-L413, get_floor_max_angle_deg:L416-L417, reset_pool:L420-L442, on_resume_from_pause:L445-L451, rebuild_grid:L454-L455, _arch_radius:L458-L464, _arch_shadow_radius:L467-L473, _arch_scale_default:L476-L482, _compute_vat_row:L485-L512, spawn_at:L515-L601, _pick_director_spawn_pos:L604-L675, _relocate_enemy:L678-L702, _run_tether_recycle:L705-L739, spawn_burst:L742-L747, damage_enemy:L750-L770, _swap_pop:L773-L809, step_enemies:L812-L1086, pack_visible_multimeshes:L1089-L1183
### scripts/entities/enemy_vat_baker.gd (class_name EnemyVatBaker; extends RefCounted)
- get_palette_lut:L25-L45, get_elite_rim_lut:L47-L57, bake_all:L60-L76, _load_swarmer_lod0:L79-L115, _bake_shared_albedo_swatch:L117-L143, _bake_archetype:L146-L241, _build_archetype_mesh:L244-L470, _pivot_xf:L473-L475, _eval_pose:L478-L647, _v:L657-L663, _tri:L665-L674, _quad:L676-L678, _uv_band:L680-L684, add_box:L686-L687, add_taper_box:L689-L715, add_pyramid:L717-L732, add_octa:L734-L749, add_prism_open:L751-L767, add_cone_open:L769-L789
### scripts/entities/kill_aura.gd (class_name KillAura; extends RefCounted)
- build_pixel_ring_texture:L21-L81, _outer_jag_offset:L84-L88, build_circle_quad_mesh:L91-L110, build_wispy_rim_mesh:L113-L148, build_wispy_rim_material:L151-L161
### scripts/entities/mixamo_anim_map.gd (class_name MixamoAnimMap; extends RefCounted)
- resolve_clips:L93-L112, find_right_hand_bone:L115-L127, format_mapping:L130-L136
### scripts/entities/pickup_pool.gd (class_name PickupPool; extends Node3D)
- _init:L56-L57, _ready:L60-L63, _allocate:L66-L90, _build_multimesh:L93-L138, _build_gem_mesh:L141-L164, _add_gem_tri:L167-L179, _build_coin_mesh:L182-L208, _sync_multimesh_count:L211-L215, prepare_warmup:L218-L226, finish_warmup:L229-L230, reset_pool:L233-L236, spawn_gold:L239-L272, _swap_pop_coin:L275-L288, spawn_xp:L291-L327, _swap_pop:L330-L344, step_pickups:L347-L493
### scripts/entities/player.gd (class_name PlayerController; extends Node3D)
- _ready:L240-L254, set_move_input:L257-L258, trigger_jump:L261-L262, set_jump_held:L265-L266, set_auto_bhop_enabled:L269-L270, set_sticky_slide_enabled:L273-L277, set_slide_held:L280-L307, add_look_delta:L310-L319, is_sliding:L322-L323, is_grounded:L326-L327, get_ground_normal:L330-L331, get_bhop_chain_count:L334-L335, get_camera_roll_deg:L338-L341, get_jumps_remaining:L344-L345, get_facing_direction:L348-L349, get_current_anim_name:L352-L353, get_anim_step_count:L356-L357, get_visual_root:L360-L361, get_hero_material:L364-L365, get_spring_arm:L368-L369, get_camera_rig:L372-L373, get_camera_juice:L376-L377, get_hero_instance:L380-L381, get_anim_map:L384-L385, get_right_hand_bone_name:L388-L389, get_sword_attachment:L392-L393, get_chest_position:L396-L397, get_horizontal_speed:L400-L401, get_velocity_y:L404-L405, get_lateral_speed_rel_look:L408-L409, get_camera_relative_direction:L412-L415, _get_camera_relative_move:L418-L419, get_camera:L422-L425, get_camera_yaw:L428-L429, trigger_attack:L432-L441, apply_max_hp_bonus:L444-L449, add_screen_shake:L452-L458, take_damage:L461-L482, reset_player:L485-L545, reset_camera:L548-L570, _build_visuals:L573-L658, _apply_hit_flash:L661-L666, _set_anim_state:L669-L672, _set_anim_clip:L675-L684, _step_anim_12fps:L687-L706, _process:L709-L734, _ensure_gladius_meshes:L737-L745, _collect_geometry_instances:L748-L752, _update_gladius_close_fade:L755-L777, _build_shadow:L780-L782, _build_camera:L785-L799, _physics_process:L802-L1261, _update_visuals:L1264-L1344, _apply_terrain_ceiling_guard:L1347-L1386, _update_shadow:L1389-L1391, _apply_camera_transform:L1394-L1410
### scripts/entities/projectile_pool.gd (class_name ProjectilePool; extends Node3D)
- _init:L126-L128, _ready:L131-L136, _allocate:L139-L162, apply_shrine_bonuses:L165-L168, apply_upgrades:L171-L218, trigger_jump_slam:L221-L230, _build_multimeshes:L233-L283, _build_crescent_slash_mesh:L286-L394, _build_kill_aura:L397-L433, get_kill_aura_texture:L436-L437, get_kill_aura_material:L440-L441, get_kill_aura_rim_material:L444-L445, get_kill_aura_mesh:L448-L449, get_kill_aura_rim_mesh:L452-L453, get_kill_aura_smoothed_normal:L456-L457, get_kill_aura_radius:L460-L461, get_kill_aura_damage:L464-L465, get_kill_aura_pulse_interval:L468-L469, _add_flat_tri:L472-L484, _build_slam_ring:L487-L539, _sync_multimesh_counts:L542-L550, prepare_warmup:L553-L571, finish_warmup:L574-L577, reset_pool:L580-L601, spawn_bolt:L604-L622, _spawn_sparks:L625-L640, _swap_pop_bolt:L643-L659, _bolt_has_hit_uid:L662-L668, _bolt_record_hit_uid:L671-L676, _swap_pop_spark:L679-L691, _sort_indices_desc:L694-L702, step_combat:L705-L721, _step_bonk_bolts:L724-L838, _build_normal_basis:L841-L851, sync_kill_aura_visual:L854-L909, _step_kill_aura:L912-L935, _execute_kill_aura_pulse:L938-L980, _step_jump_slam:L983-L1015, _execute_slam:L1018-L1068, _step_sparks:L1071-L1108
### scripts/entities/retro_sword.gd (class_name RetroSword; extends RefCounted)
- build_sword_instance:L31-L59, get_mesh:L62-L155, _add_diamond_blade_band:L158-L179, _add_box:L182-L203, _add_tri:L206-L218, _add_quad:L221-L227, get_texture:L230-L296
### scripts/entities/vertical_camera_rig.gd (class_name VerticalCameraRig; extends Node3D)
- _init:L71-L123, setup:L126-L132, get_camera:L135-L136, get_current_boom:L139-L140, set_angles:L143-L149, set_distance_scale:L152-L153, _get_aspect_framing:L156-L168, snap_after_teleport:L171-L185, _physics_process:L188-L285, _process:L288-L347, _apply_rig_transform:L350-L361
### scripts/entities/vfx_pool.gd (class_name VfxPool; extends Node3D)
- _init:L49-L50, _ready:L53-L56, _allocate:L59-L83, _build_multimesh:L86-L139, _build_puff_sphere_mesh:L142-L176, _add_flat_tri:L179-L191, _build_streak_mesh:L194-L218, _sync_multimesh_count:L221-L225, prepare_warmup:L228-L237, finish_warmup:L240-L241, reset_pool:L244-L247, _alloc_slot:L250-L262, spawn_puff:L265-L289, spawn_ring:L292-L306, spawn_run_puff:L309-L325, spawn_slide_puff:L328-L344, spawn_bhop_landing_dust:L347-L372, _alloc_streak_slot:L375-L386, spawn_speed_streak:L389-L425, _swap_pop:L428-L441, _swap_pop_streak:L444-L458, step_vfx:L461-L532
### scripts/main.gd (extends Node3D)
- _ready:L52-L171, _begin_shader_warmup:L174-L208, _process:L211-L249, _physics_process:L252-L309, _trigger_pot_break_fx:L312-L330, _on_spawn_burst_requested:L333-L338, _on_player_damaged:L341-L343, _on_player_jumped:L346-L356, _on_player_mantled:L359-L362, _on_player_slide_puff:L365-L368, _on_player_run_puff:L371-L374, _on_player_speed_streak:L377-L380, _on_player_bhop_dust:L383-L386, _on_player_landed:L389-L394, _on_player_died:L397-L405, _on_enemy_hit:L408-L411, _on_enemy_killed:L414-L425, _on_jump_slam_triggered:L428-L431, _on_xp_collected:L434-L441, _on_gold_collected:L444-L449, _apply_combined_stats:L452-L458, _apply_shrine_buff:L461-L480, _on_shrine_completed:L483-L497, _on_shrine_buff_selected:L500-L512, _on_chest_opened:L515-L527, _try_trigger_level_up:L530-L553, _on_upgrade_selected:L556-L580, restart_game:L583-L631, _feed_minimap_state:L634-L689
### scripts/tools/bake_skeleton_vat.gd (extends SceneTree)
- _init:L22-L24, _run:L27-L721, _pick_clip:L724-L734, _is_excluded:L737-L742, _slice_avg:L745-L755, _toe_avg:L758-L765, _set_pos:L768-L771, _set_pos_lr:L774-L776, _smooth:L779-L783
### scripts/tools/ps1_atlas_baker.gd (extends SceneTree)
- _init:L18-L30, bake_blob_shadow:L33-L53, bake_atlas:L56-L90, _blit_tile:L95-L112, _hash2:L115-L118, _hashf:L121-L122, _grid_to_image:L125-L136, _stamp_blob:L139-L160, _new_grid:L163-L169, _tile_grass_top:L174-L199, _tile_grass_variant:L202-L227, _tile_dirt_trail:L230-L254, _tile_ramp_stone:L257-L313, _paint_cliff_strata:L316-L372, _tile_cliff_rock:L375-L392, _tile_mossy_cliff_rim:L395-L435, _tile_pine_bark:L438-L463, _tile_oak_bark:L466-L496, _tile_pine_needles:L501-L520, _tile_oak_leaves:L523-L542, _tile_bush_foliage:L545-L570, _tile_mossy_boulder:L573-L605, _tile_ruin_ashlar:L608-L645, _tile_watchtower_timber:L648-L682, _tile_shrine_carved:L685-L720, _tile_terracotta_pot:L723-L749, _tile_rune_accent:L752-L782
### scripts/ui/damage_numbers.gd (class_name DamageNumbers; extends Control)
- _init:L58-L69, _ready:L72-L76, get_digit_atlas:L79-L80, _bake_digit_atlas:L83-L113, set_camera:L116-L117, get_active_count:L120-L121, spawn_number:L124-L140, clear_all:L143-L150, _process:L153-L171, _draw:L174-L218
### scripts/ui/edge_indicator_overlay.gd (class_name EdgeIndicatorOverlay; extends Control)
- _init:L25-L30, project_poi:L33-L58, set_frame_state:L61-L80, _draw:L83-L119, _draw_indicator:L122-L133
### scripts/ui/minimap_baker.gd (class_name MinimapBaker; extends RefCounted)
- bake_forest_texture:L29-L104, _is_cliff_edge:L107-L121, _opp_dir:L124-L133, _draw_ramp_chevron:L136-L156, _stamp_2px:L159-L163, bake_icon_atlas:L166-L272
### scripts/ui/minimap_overlay.gd (class_name MinimapOverlay; extends Control)
- _init:L57-L65, _setup_bg_and_swarm:L68-L96, set_map_texture:L99-L101, set_north_up:L104-L107, set_frame_state:L110-L162, _sync_bg_shader:L165-L175, _world_to_radar:L178-L184, _upload_enemy_swarm:L187-L244, clamp_rounded_rim:L247-L272, _draw:L275-L347
### scripts/ui/speedline_ring.gd (class_name SpeedlineRing; extends Control)
- _init:L20-L34, _init_buffers:L37-L61, _notification:L64-L66, sync_viewport_size:L69-L74, _rebuild_verts:L77-L92, set_enabled:L95-L103, set_speed:L106-L120, _draw:L123-L132
### scripts/ui/tablet_controls.gd (class_name TabletControls; extends CanvasLayer)
- _draw:L219-L221, _draw:L225-L248, _ready:L271-L318, _exit_tree:L321-L324, _on_viewport_size_changed:L327-L330, set_player_ref:L333-L339, on_sticky_slide_disarmed:L342-L348, _apply_settings_to_player:L351-L366, load_settings:L369-L399, save_settings:L402-L414, _quantize_pct_step:L417-L422, set_motion_comfort_scale:L425-L435, set_dynamic_fov_scale:L438-L448, set_sticky_slide_enabled:L451-L463, set_auto_bhop_enabled:L466-L473, set_minimap_north_up:L476-L482, set_speedlines_enabled:L485-L491, set_camera_distance_scale:L494-L499, get_controls_scale:L502-L503, set_controls_scale:L506-L517, get_device_base_scale:L520-L522, get_effective_scale:L525-L526, get_stick_radius:L529-L530, get_stick_nub_radius:L533-L534, get_stick_home_center:L537-L543, get_stick_visual_rect:L546-L549, get_jump_radius:L552-L553, get_jump_hit_radius:L556-L557, get_jump_center:L560-L561, get_jump_visual_rect:L564-L567, get_slide_radius:L570-L571, get_slide_hit_radius:L574-L575, get_slide_center:L578-L579, get_slide_visual_rect:L582-L585, is_settings_open:L588-L589, open_settings:L592-L606, close_settings:L609-L621, _quantize_controls_scale:L624-L626, _compute_device_base_scale:L629-L636, set_hud_stats:L639-L643, set_run_timer:L646-L652, set_gold:L655-L659, set_shrine_progress:L662-L671, show_toast:L674-L684, hide_toast:L687-L690, set_health:L693-L696, set_kills:L699-L701, set_xp:L704-L708, trigger_damage_flash:L711-L714, reset_touch_state:L717-L735, show_level_up:L738-L739, show_shrine_buff_modal:L742-L743, _open_card_modal:L746-L773, hide_level_up:L776-L786, hide_shrine_buff_modal:L789-L790, show_game_over:L793-L818, hide_game_over:L821-L834, _build_xp_bar:L837-L904, _build_stats_badge:L907-L952, _build_top_center_hud:L955-L1052, _build_shrine_and_toast_hud:L1055-L1133, _build_top_right_buttons:L1136-L1244, _make_slider_grabber_texture:L1247-L1263, _make_settings_button_style:L1266-L1276, _build_settings_overlay:L1279-L1569, _make_option_row:L1572-L1581, _make_toggle_chip:L1584-L1591, _style_toggle_chip:L1594-L1603, _sync_settings_ui:L1606-L1633, _build_level_up_overlay:L1636-L1687, _create_upgrade_card:L1690-L1821, _build_game_over_overlay:L1824-L1897, _layout_hud:L1900-L1998, _notification:L2001-L2003, _input:L2006-L2046, _is_over_top_right_buttons:L2049-L2052, _handle_touch_down:L2055-L2108, _emit_carve_look:L2111-L2119, _compute_drag_mm:L2122-L2132, _handle_touch_drag:L2135-L2200, _handle_touch_up:L2203-L2230, _process:L2233-L2288, _read_keyboard_move:L2291-L2306, _emit_move_if_changed:L2309-L2312, _emit_slide_if_changed:L2315-L2318, _trigger_jump_visual:L2321-L2322, _compute_spd_tenths:L2325-L2329, set_speed_visuals:L2332-L2340, reset_speed_hud:L2343-L2355, set_minimap_texture:L2358-L2360, set_radar_frame_state:L2363-L2415, _update_stats_text:L2418-L2426, _update_spd_text:L2429-L2460, _update_health_visual:L2463-L2474, _update_xp_visual:L2477-L2484, _update_kills_text:L2487-L2489, _update_timer_text:L2492-L2494, _update_gold_text:L2497-L2499, _format_time:L2502-L2506, _get_viewport_size:L2509-L2513, _get_safe_insets:L2516-L2523, _get_jump_center:L2526-L2532, _get_slide_center:L2535-L2537, _draw_overlay:L2540-L2661
### scripts/ui/touch_layout_manager.gd (class_name TouchLayoutManager; extends RefCounted)
- get_dpi:L9-L13, get_canvas_pixels_per_mm:L16-L28, get_safe_insets:L31-L51, dp_clamped_cpx:L54-L69, save_config_atomic:L72-L85
### scripts/world/arena_builder.gd (class_name ArenaBuilder; extends Node3D)
- _ready:L80-L84, _exit_tree:L87-L88, _free_chunk_physics:L91-L97, set_objective_exclusions:L100-L102, rebuild_for_seed:L105-L119, _clear_prop_state:L122-L152, _build_base_world:L155-L159, populate_props:L162-L182, _count_static_draw_calls:L185-L198, get_terrain_material:L203-L204, get_tree_material:L207-L208, get_landmark_dither_material:L211-L212, set_player_chest_position:L215-L217, get_terrain_mesh:L220-L221, get_ground_collider:L224-L225, get_obstacle_collider:L228-L229, get_tree_positions:L232-L233, get_watchtower_positions:L236-L237, get_gateway_positions:L240-L244, get_wall_positions:L247-L248, get_monolith_positions:L251-L252, get_tile_collider_count:L255-L256, get_bad_wall_normal_count:L259-L260, get_prop_counts:L263-L264, get_static_draw_call_count:L267-L268, get_static_shadow_entries:L271-L272, check_breakable_pots:L275-L276, get_breakable_pot_counts:L279-L280, get_playable_radius:L283-L284, get_playable_bounds:L287-L292, _build_environment:L297-L308, _corner_top_ao:L314-L332, _rim_hash01:L335-L339, _get_cell_corners_with_rim:L342-L360, _grass_corner_tint:L363-L377, _compute_ramp_uvs:L380-L427, _build_terrain:L430-L608, _collect_wall_base_seg:L611-L646, _clip_poly_y:L649-L667, _emit_wall_poly:L670-L717, _emit_wall:L720-L796, _add_wall_tri:L799-L807, _add_wall_tri_colored:L810-L853, _add_uv_quad:L856-L863, _add_uv_quad_colored:L866-L912, _collect_flat_tiles:L917-L930, _is_flat_safe:L933-L942, _is_prop_clear:L945-L969, _footprint_matches_flat_tier:L972-L989, _chunk_index:L992-L996, _queue_chunk_collider:L999-L1009, _add_static_shadow:L1012-L1019, _grove_tint:L1022-L1028, _compute_tight_world_aabb:L1031-L1052, _add_chunked_multimeshes:L1055-L1131, _build_landmarks_pass1:L1136-L1379, _blocks_gateway_lane:L1384-L1395, _build_forest_pass2:L1398-L1521, _build_clutter_pass3:L1526-L1772, _add_multimesh:L1777-L1808, _is_too_close:L1811-L1816, _build_lantern_flame_mesh:L1819-L1839, _add_flat_tri:L1842-L1862, _build_ground_colliders:L1867-L1943, _build_obstacle_colliders:L1946-L1971
### scripts/world/atlas_cells.gd (class_name AtlasCells; extends RefCounted)
- get_cell:L87-L88, get_uv2:L91-L92, get_wrap_mode:L95-L96
### scripts/world/blob_shadow_layer.gd (class_name BlobShadowLayer; extends Node3D)
- _init:L21-L26, _ready:L29-L61, set_static_shadows:L64-L67, set_dynamic_shadow:L70-L82, clear_dynamic_shadows:L85-L95, set_enemy_shadows_begin:L98-L99, push_enemy_shadow:L102-L139, commit_enemy_shadows:L142-L148, _write_buf_slot:L151-L170, _rebuild_multimesh:L173-L196, _make_shadow_transform:L199-L208
### scripts/world/breakable_pot_grid.gd (class_name BreakablePotGrid; extends RefCounted)
- clear:L14-L17, _cell_of:L20-L21, register_pot:L24-L36, check_and_break:L39-L77, get_total_count:L80-L81, get_broken_count:L84-L85
### scripts/world/chunk_collider_builder.gd (class_name ChunkColliderBuilder; extends RefCounted)
- _q:L15-L16, get_cylinder_shape:L19-L28, get_box_shape:L31-L41, get_sphere_shape:L44-L53, build_chunk_body:L56-L82, free_chunk_body:L85-L87, free_all_shapes:L90-L105
### scripts/world/clutter_clearance.gd (class_name ClutterClearance; extends RefCounted)
- build_expanded_ramp_rects:L15-L43, build_cliff_edge_points:L45-L82, is_clear:L85-L127
### scripts/world/environment_rig.gd (class_name EnvironmentRig; extends RefCounted)
- apply_daylight_preset:L5-L60, _remove_secondary_directionals:L63-L69
### scripts/world/map_objectives.gd (class_name MapObjectives; extends Node3D)
- _ready:L55-L56, _build_shared_assets:L59-L112, spawn_all:L115-L236, _build_static_batch:L239-L274, _clear_spawned:L277-L286, get_shrine_positions:L289-L293, get_chest_positions:L296-L300, get_boss_portal_position:L303-L306, get_current_chest_cost:L309-L310, get_chests_opened:L313-L314, get_shrine_state:L317-L325, get_chest_state:L328-L336, set_boss_portal_active:L339-L351, _spawn_shrine:L354-L412, _spawn_chest:L415-L472, _spawn_boss_portal:L475-L517, step_objectives:L520-L525, _step_shrines:L528-L595, _step_chests:L598-L651, _step_portal:L654-L669, _spawn_burst_ring:L672-L691, _step_bursts:L694-L715, _build_shrine_pillar_mesh:L718-L747, _build_diamond_mesh:L750-L769, _build_beacon_mesh:L772-L790, _build_chest_base_mesh:L793-L808, _build_chest_lid_mesh:L811-L825, _build_portal_arch_mesh:L828-L860, _build_burst_ring_mesh:L863-L877, _add_box:L880-L896, _add_quad:L899-L901, _add_tri:L904-L914, _add_tri_cols:L917-L935
### scripts/world/objective_spawner.gd (class_name ObjectiveSpawner; extends RefCounted)
- reset_diagnostics:L17-L23, _derive_bounds:L26-L60, _is_too_close:L63-L68, sample_positions:L71-L225, _probe_ground:L228-L312, _overlaps_fallback_obstacles:L315-L325
### scripts/world/ps1_prop_meshes.gd (class_name Ps1PropMeshes; extends RefCounted)
- get_shared_material:L16-L31, build_pine_tree_mesh:L34-L71, build_oak_tree_mesh:L74-L103, build_boulder_mesh:L105-L161, build_bush_mesh:L164-L173, build_breakable_pot_mesh:L175-L232, build_fence_mesh:L234-L246, build_ruin_arch_mesh:L248-L272, build_watchtower_mesh:L274-L325, build_fort_wall_mesh:L327-L350, build_monolith_mesh:L352-L370, _shade:L375-L377, _bend_foliage_normal:L380-L386, _emit_tri_uv:L389-L434, _emit_quad_uv:L437-L449, _add_tapered_tube:L452-L507, _add_pine_tier:L510-L562, _add_foliage_dome:L565-L600, _add_foliage_icosphere:L603-L659, _add_ao_box:L662-L703, add_colored_atlas_box:L705-L737
### scripts/world/retro_textures.gd (class_name RetroTextures; extends RefCounted)
- get_grass_texture:L12-L15, get_cliff_texture:L18-L21, get_grass_lip_texture:L24-L27, get_terrain_shader:L30-L88, _hash2:L92-L95, _hashf:L98-L99, _stamp_wrapped_blob:L102-L120, _bake_mossy_grass:L123-L211, _bake_earthy_cliff:L214-L355, _bake_grass_lip:L358-L413
### scripts/world/spatial_grid.gd (class_name SpatialGrid; extends RefCounted)
- _init:L18-L21, _ensure_capacity:L24-L30, _world_to_cell:L33-L34, clear:L37-L39, insert:L42-L52, rebuild:L55-L71, query_radius:L74-L105, query_neighbors:L108-L123, find_nearest:L126-L221
### scripts/world/terrain_math.gd (class_name TerrainMath; extends RefCounted)
- ensure_initialized:L72-L76, set_seed:L79-L83, regenerate:L86-L87, get_seed:L90-L92, get_lowest_y:L95-L97, get_highest_y:L100-L102, get_playable_lowest_y:L105-L106, get_playable_highest_y:L109-L110, get_skirt_y:L113-L114, get_spawn_position:L117-L119, get_ramp_count:L122-L124, get_wide_ramp_pair_count:L127-L129, get_chained_ski_run_count:L132-L136, _tidx:L141-L142, in_bounds:L145-L146, world_to_tile_x:L149-L150, world_to_tile_z:L153-L154, tile_min_x:L157-L158, tile_min_z:L161-L162, tile_center:L165-L166, is_spawn_tile:L169-L170, get_tier:L173-L177, get_tier_at:L180-L182, get_ramp_dir:L185-L189, is_near_cliff_seam:L192-L216, is_flat_tile:L219-L223, is_ramp_tile:L226-L230, get_tile_base_height:L233-L236, get_tile_corners:L238-L243, get_tile_corner_height:L246-L252, get_height:L255-L272, get_height_at:L275-L278, get_normal:L280-L297, get_normal_at:L300-L301, get_slope_degrees:L304-L306, get_downhill_dir:L309-L314, get_height_percentile:L317-L327, get_forest_density:L331-L337, is_in_valley_trough:L340-L343, has_steep_slope_nearby:L345-L374, is_near_cliff_drop:L376-L397, is_near_cliff_edge:L399-L423, is_near_cliff_base:L425-L449, is_ramp_endpoint_tile:L451-L469, is_in_ramp_apron:L472-L509, distance_to_nearest_ramp_tile:L512-L540, is_near_ramp_tile:L542-L543, _max_footprint_height:L561-L568, _crosses_steep_step:L571-L593, depenetrate_horizontal:L596-L695, resolve_horizontal_move:L698-L762, _is_walkable_ramp_step:L765-L830, _is_footprint_sample_walkable:L833-L872, get_isolated_pit_count:L877-L898, get_isolated_pillar_count:L901-L924, get_alley_trench_count:L927-L936, _is_tile_alley_trench:L939-L949, _is_tile_isolated:L952-L970, get_dead_end_ramp_count:L973-L1002, compute_reachable_tiles:L1005-L1038, _can_step_between:L1041-L1071, get_unreachable_flat_tile_count:L1074-L1080, get_reachable_tiers:L1083-L1095, get_reachable_tile_count:L1098-L1104, get_tier_flat_counts:L1107-L1115, _compute_chained_ski_runs:L1118-L1149, _generate_grid:L1154-L1267, _lock_spawn_plaza:L1270-L1276, _ensure_outer_high_plateaus:L1279-L1304, _cleanup_morphological:L1307-L1383, _carve_chained_mega_ski_runs:L1388-L1494, _ensure_landing_support:L1497-L1522, _is_valid_ramp_placement:L1525-L1552, _commit_ramp:L1555-L1558, _collect_valid_ramp_candidates:L1561-L1576, _has_nearby_ramp:L1579-L1586, _connect_all_regions_and_add_loops:L1589-L1639, _ramp_would_create_defect:L1642-L1660, _count_ramps_for_tier:L1663-L1670, _finalize_invariants:L1673-L1992, _bake_tile_corners:L1996-L2093
### scripts/world/vertex_ao_baker.gd (class_name VertexAOBaker; extends RefCounted)
- tint_ao:L13-L21, cliff_wall_ao:L24-L29, cliff_wall_color:L32-L33, ground_crease_ao:L36-L63, compute_ao_color:L66-L80

## Scenes
### scenes/main.tscn
- Main [Node3D] -> res://scripts/main.gd

## Shaders
- scripts/shaders/hero_rim.gdshader: type=spatial; mode=cull_back, diffuse_lambert; uniforms=[albedo_tex, normal_tex, use_normal_map, normal_depth, albedo_pivot, albedo_contrast, albedo_lift, hit_flash, flash_color, flash_emission]; fns=[fragment:L15-L34]
- scripts/shaders/kill_aura_wispy.gdshader: type=spatial; mode=unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled; uniforms=[wisp_color, highlight_color, pulse_boost, alpha_scale, scroll_speed]; fns=[fragment:L27-L52]
- scripts/shaders/landmark_dither.gdshader: type=spatial; mode=cull_back, diffuse_lambert; uniforms=[player_pos, cutout_radius, fade_width, player_pad]; fns=[vertex:L24-L27, fragment:L29-L54]
- scripts/shaders/shrine_ring.gdshader: type=spatial; mode=unshaded, blend_mix, depth_draw_never, cull_disabled; uniforms=[progress, pulse_time, ring_color, fill_color, done_color]; fns=[fragment:L10-L43]
- scripts/shaders/skeleton_horde.gdshader: type=spatial; mode=cull_back, diffuse_lambert; uniforms=[hip_y, shoulder_x, arm_top_y]; fns=[vertex:L11-L34, fragment:L36-L43]
- scripts/shaders/tree_dither.gdshader: type=spatial; mode=cull_back, diffuse_lambert; uniforms=[player_pos, cutout_radius, fade_width, player_pad, cam_fade_radius, cam_fade_inner]; fns=[vertex:L26-L29, fragment:L31-L67]
- shaders/enemy_vat_ps1.gdshader: type=spatial; mode=cull_back, diffuse_lambert, specular_disabled; uniforms=[vat_tex, albedo_tex, bbox_min, bbox_size, palette_lut, elite_rim_lut]; fns=[vertex:L16-L29, fragment:L31-L39]
- shaders/minimap_bg.gdshader: type=canvas_item; uniforms=[u_map_tex, u_player_uv, u_uv_span, u_rot_rad, u_corner_r, u_border_col]; fns=[fragment:L10-L28]
- shaders/ps1_atlas_opaque.gdshader: type=spatial; mode=cull_back, depth_draw_opaque, diffuse_lambert, specular_disabled; uniforms=[atlas_tex, quantize_steps]; fns=[vertex:L16-L20, fragment:L22-L44]
- shaders/speedline_ring.gdshader: type=canvas_item; mode=blend_mix, unshaded; uniforms=[intensity, u_rect_size]; fns=[vertex:L70-L72, fragment:L74-L100]
