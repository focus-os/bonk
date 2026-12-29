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
│   │   └── ps1_atlas_baker.gd
│   ├── ui/
│   │   ├── damage_numbers.gd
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
- _ready:L54-L59, _process:L62-L63, _exit_tree:L66-L81, _ensure_wind_bus:L84-L101, _ensure_baked:L104-L119, _build_player_pool:L122-L131, _build_speed_audio_players:L134-L161, set_muted:L164-L177, is_muted:L180-L181, step_speed_audio:L184-L209, play_bhop_cue:L212-L216, reset_speed_audio:L219-L229, _bake_wind_loop:L232-L246, _bake_slide_loop:L249-L264, _bake_bhop_cue:L267-L280, _apply_loop_crossfade:L283-L289, get_clip:L293-L297, get_clip_names:L300-L301, _play_clip:L304-L318, play_bonk_hit:L321-L326, play_enemy_kill:L329-L334, play_xp_pickup:L337-L344, play_jump_slam:L347-L348, play_level_up:L351-L352, play_player_hurt:L355-L356, play_gold_pickup:L359-L363, play_shrine_complete:L366-L367, play_chest_open:L370-L371, _make_wav:L374-L393, _bake_bonk_hit:L396-L409, _bake_enemy_kill:L412-L427, _bake_xp_pickup:L430-L444, _bake_jump_slam:L447-L465, _bake_level_up:L468-L490, _bake_player_hurt:L493-L508, _bake_gold_pickup:L511-L523, _bake_shrine_complete:L526-L546, _bake_chest_open:L549-L569
### scripts/config/combat_config.gd (class_name CombatConfig; extends RefCounted)
### scripts/config/objective_config.gd (class_name ObjectiveConfig; extends RefCounted)
- get_chest_cost:L110-L111, gold_per_kill:L114-L126, get_shrine_buff:L129-L132, roll_shrine_choices:L135-L144, roll_chest_buff:L147-L150
### scripts/config/upgrade_config.gd (class_name UpgradeConfig; extends RefCounted)
- xp_for_level:L155-L158, xp_per_kill:L161-L166, default_levels:L169-L178, get_definition:L181-L184, get_level_description:L187-L193, get_bonk_bolt_stats:L196-L198, get_kill_aura_stats:L201-L203, get_jump_slam_stats:L206-L208, get_move_speed_mult:L211-L213, get_pickup_radius:L216-L218, get_global_damage_mult:L221-L223, roll_choices:L226-L287
### scripts/entities/camera_juice.gd (class_name CameraJuice; extends Node; @export L20-L21)
- get_roll_deg:L30-L31, get_dip_y:L34-L35, _compute_base_fov:L38-L47, trigger_landing_dip:L50-L52, trigger_bhop_kick:L55-L56, reset:L59-L68, step_juice:L71-L105
### scripts/entities/enemy_pool.gd (class_name EnemyPool; extends Node3D)
- _init:L107-L108, _ready:L111-L114, _allocate:L117-L135, _build_multimeshes:L138-L201, _recolor_skeleton_mesh:L204-L275, get_skeleton_mesh:L278-L281, get_skeleton_material:L284-L285, prepare_warmup:L288-L297, finish_warmup:L300-L301, get_scaled_enemy_hp:L304-L307, get_scaled_enemy_speed:L310-L314, _sync_multimesh_counts:L317-L321, get_desired_enemy_budget:L324-L335, get_player_velocity_xz:L338-L339, get_floor_max_angle_deg:L342-L343, reset_pool:L346-L365, on_resume_from_pause:L368-L375, rebuild_grid:L378-L381, spawn_at:L384-L413, _pick_director_spawn_pos:L416-L495, _relocate_enemy:L498-L511, _run_tether_recycle:L514-L549, spawn_burst:L552-L557, damage_enemy:L560-L576, _swap_pop:L579-L597, step_enemies:L600-L852
### scripts/entities/kill_aura.gd (class_name KillAura; extends RefCounted)
- build_pixel_ring_texture:L21-L81, _outer_jag_offset:L84-L88, build_circle_quad_mesh:L91-L110, build_wispy_rim_mesh:L113-L148, build_wispy_rim_material:L151-L161
### scripts/entities/mixamo_anim_map.gd (class_name MixamoAnimMap; extends RefCounted)
- resolve_clips:L93-L112, find_right_hand_bone:L115-L127, format_mapping:L130-L136
### scripts/entities/pickup_pool.gd (class_name PickupPool; extends Node3D)
- _init:L56-L57, _ready:L60-L63, _allocate:L66-L90, _build_multimesh:L93-L138, _build_gem_mesh:L141-L164, _add_gem_tri:L167-L179, _build_coin_mesh:L182-L208, _sync_multimesh_count:L211-L215, prepare_warmup:L218-L226, finish_warmup:L229-L230, reset_pool:L233-L236, spawn_gold:L239-L272, _swap_pop_coin:L275-L288, spawn_xp:L291-L327, _swap_pop:L330-L344, step_pickups:L347-L493
### scripts/entities/player.gd (class_name PlayerController; extends Node3D)
- _ready:L240-L254, set_move_input:L257-L258, trigger_jump:L261-L262, set_jump_held:L265-L266, set_auto_bhop_enabled:L269-L270, set_sticky_slide_enabled:L273-L277, set_slide_held:L280-L307, add_look_delta:L310-L319, is_sliding:L322-L323, is_grounded:L326-L327, get_ground_normal:L330-L331, get_bhop_chain_count:L334-L335, get_camera_roll_deg:L338-L341, get_jumps_remaining:L344-L345, get_facing_direction:L348-L349, get_current_anim_name:L352-L353, get_anim_step_count:L356-L357, get_visual_root:L360-L361, get_hero_material:L364-L365, get_spring_arm:L368-L369, get_camera_rig:L372-L373, get_camera_juice:L376-L377, get_hero_instance:L380-L381, get_anim_map:L384-L385, get_right_hand_bone_name:L388-L389, get_sword_attachment:L392-L393, get_chest_position:L396-L397, get_horizontal_speed:L400-L401, get_velocity_y:L404-L405, get_lateral_speed_rel_look:L408-L409, get_camera_relative_direction:L412-L415, _get_camera_relative_move:L418-L419, get_camera:L422-L425, trigger_attack:L428-L437, apply_max_hp_bonus:L440-L445, add_screen_shake:L448-L454, take_damage:L457-L478, reset_player:L481-L541, reset_camera:L544-L566, _build_visuals:L569-L654, _apply_hit_flash:L657-L662, _set_anim_state:L665-L668, _set_anim_clip:L671-L680, _step_anim_12fps:L683-L702, _process:L705-L730, _ensure_gladius_meshes:L733-L741, _collect_geometry_instances:L744-L748, _update_gladius_close_fade:L751-L773, _build_shadow:L776-L778, _build_camera:L781-L795, _physics_process:L798-L1246, _update_visuals:L1249-L1329, _apply_terrain_ceiling_guard:L1332-L1371, _update_shadow:L1374-L1376, _apply_camera_transform:L1379-L1395
### scripts/entities/projectile_pool.gd (class_name ProjectilePool; extends Node3D)
- _init:L126-L128, _ready:L131-L136, _allocate:L139-L162, apply_shrine_bonuses:L165-L168, apply_upgrades:L171-L218, trigger_jump_slam:L221-L230, _build_multimeshes:L233-L283, _build_crescent_slash_mesh:L286-L394, _build_kill_aura:L397-L431, get_kill_aura_texture:L434-L435, get_kill_aura_material:L438-L439, get_kill_aura_rim_material:L442-L443, get_kill_aura_mesh:L446-L447, get_kill_aura_rim_mesh:L450-L451, get_kill_aura_smoothed_normal:L454-L455, get_kill_aura_radius:L458-L459, get_kill_aura_damage:L462-L463, get_kill_aura_pulse_interval:L466-L467, _add_flat_tri:L470-L482, _build_slam_ring:L485-L537, _sync_multimesh_counts:L540-L548, prepare_warmup:L551-L569, finish_warmup:L572-L575, reset_pool:L578-L599, spawn_bolt:L602-L620, _spawn_sparks:L623-L638, _swap_pop_bolt:L641-L657, _bolt_has_hit_uid:L660-L666, _bolt_record_hit_uid:L669-L674, _swap_pop_spark:L677-L689, _sort_indices_desc:L692-L700, step_combat:L703-L719, _step_bonk_bolts:L722-L836, _build_normal_basis:L839-L849, sync_kill_aura_visual:L852-L907, _step_kill_aura:L910-L940, _execute_kill_aura_pulse:L943-L985, _step_jump_slam:L988-L1020, _execute_slam:L1023-L1073, _step_sparks:L1076-L1113
### scripts/entities/retro_sword.gd (class_name RetroSword; extends RefCounted)
- build_sword_instance:L31-L59, get_mesh:L62-L155, _add_diamond_blade_band:L158-L179, _add_box:L182-L203, _add_tri:L206-L218, _add_quad:L221-L227, get_texture:L230-L296
### scripts/entities/vertical_camera_rig.gd (class_name VerticalCameraRig; extends Node3D)
- _init:L63-L115, setup:L118-L124, get_camera:L127-L128, get_current_boom:L131-L132, set_angles:L135-L141, snap_after_teleport:L144-L157, _physics_process:L160-L235, _process:L238-L296, _apply_rig_transform:L299-L310
### scripts/entities/vfx_pool.gd (class_name VfxPool; extends Node3D)
- _init:L49-L50, _ready:L53-L56, _allocate:L59-L83, _build_multimesh:L86-L139, _build_puff_sphere_mesh:L142-L176, _add_flat_tri:L179-L191, _build_streak_mesh:L194-L218, _sync_multimesh_count:L221-L225, prepare_warmup:L228-L237, finish_warmup:L240-L241, reset_pool:L244-L247, _alloc_slot:L250-L262, spawn_puff:L265-L289, spawn_ring:L292-L306, spawn_run_puff:L309-L325, spawn_slide_puff:L328-L344, spawn_bhop_landing_dust:L347-L372, _alloc_streak_slot:L375-L386, spawn_speed_streak:L389-L425, _swap_pop:L428-L441, _swap_pop_streak:L444-L458, step_vfx:L461-L532
### scripts/main.gd (extends Node3D)
- _ready:L45-L159, _begin_shader_warmup:L162-L196, _process:L199-L230, _physics_process:L233-L290, _trigger_pot_break_fx:L293-L311, _on_spawn_burst_requested:L314-L319, _on_player_damaged:L322-L324, _on_player_jumped:L327-L337, _on_player_mantled:L340-L343, _on_player_slide_puff:L346-L349, _on_player_run_puff:L352-L355, _on_player_speed_streak:L358-L361, _on_player_bhop_dust:L364-L367, _on_player_landed:L370-L375, _on_player_died:L378-L386, _on_enemy_hit:L389-L392, _on_enemy_killed:L395-L406, _on_jump_slam_triggered:L409-L412, _on_xp_collected:L415-L422, _on_gold_collected:L425-L430, _apply_combined_stats:L433-L439, _apply_shrine_buff:L442-L461, _on_shrine_completed:L464-L478, _on_shrine_buff_selected:L481-L493, _on_chest_opened:L496-L508, _try_trigger_level_up:L511-L534, _on_upgrade_selected:L537-L561, restart_game:L564-L606
### scripts/tools/ps1_atlas_baker.gd (extends SceneTree)
- _init:L18-L30, bake_blob_shadow:L33-L53, bake_atlas:L56-L90, _blit_tile:L95-L112, _hash2:L115-L118, _hashf:L121-L122, _grid_to_image:L125-L136, _stamp_blob:L139-L160, _new_grid:L163-L169, _tile_grass_top:L174-L199, _tile_grass_variant:L202-L227, _tile_dirt_trail:L230-L254, _tile_ramp_stone:L257-L313, _paint_cliff_strata:L316-L372, _tile_cliff_rock:L375-L392, _tile_mossy_cliff_rim:L395-L435, _tile_pine_bark:L438-L463, _tile_oak_bark:L466-L496, _tile_pine_needles:L501-L520, _tile_oak_leaves:L523-L542, _tile_bush_foliage:L545-L570, _tile_mossy_boulder:L573-L605, _tile_ruin_ashlar:L608-L645, _tile_watchtower_timber:L648-L682, _tile_shrine_carved:L685-L720, _tile_terracotta_pot:L723-L749, _tile_rune_accent:L752-L782
### scripts/ui/damage_numbers.gd (class_name DamageNumbers; extends Control)
- _init:L58-L69, _ready:L72-L76, get_digit_atlas:L79-L80, _bake_digit_atlas:L83-L113, set_camera:L116-L117, get_active_count:L120-L121, spawn_number:L124-L140, clear_all:L143-L150, _process:L153-L171, _draw:L174-L218
### scripts/ui/speedline_ring.gd (class_name SpeedlineRing; extends Control)
- _init:L19-L32, _init_buffers:L35-L59, _notification:L62-L64, _rebuild_verts:L67-L75, set_speed:L78-L85, _draw:L88-L97
### scripts/ui/tablet_controls.gd (class_name TabletControls; extends CanvasLayer)
- _draw:L204-L206, _draw:L210-L233, _ready:L254-L291, _exit_tree:L294-L297, _on_viewport_size_changed:L300-L303, set_player_ref:L306-L312, on_sticky_slide_disarmed:L315-L321, _apply_settings_to_player:L324-L335, load_settings:L338-L358, save_settings:L361-L370, _quantize_pct_step:L373-L378, set_motion_comfort_scale:L381-L391, set_dynamic_fov_scale:L394-L404, set_sticky_slide_enabled:L407-L419, set_auto_bhop_enabled:L422-L429, get_controls_scale:L432-L433, set_controls_scale:L436-L447, get_device_base_scale:L450-L452, get_effective_scale:L455-L456, get_stick_radius:L459-L460, get_stick_nub_radius:L463-L464, get_stick_home_center:L467-L473, get_stick_visual_rect:L476-L479, get_jump_radius:L482-L483, get_jump_hit_radius:L486-L487, get_jump_center:L490-L491, get_jump_visual_rect:L494-L497, get_slide_radius:L500-L501, get_slide_hit_radius:L504-L505, get_slide_center:L508-L509, get_slide_visual_rect:L512-L515, is_settings_open:L518-L519, open_settings:L522-L536, close_settings:L539-L551, _quantize_controls_scale:L554-L556, _compute_device_base_scale:L559-L566, set_hud_stats:L569-L573, set_run_timer:L576-L582, set_gold:L585-L589, set_shrine_progress:L592-L601, show_toast:L604-L614, hide_toast:L617-L620, set_health:L623-L626, set_kills:L629-L631, set_xp:L634-L638, trigger_damage_flash:L641-L644, reset_touch_state:L647-L665, show_level_up:L668-L669, show_shrine_buff_modal:L672-L673, _open_card_modal:L676-L703, hide_level_up:L706-L716, hide_shrine_buff_modal:L719-L720, show_game_over:L723-L748, hide_game_over:L751-L764, _build_xp_bar:L767-L834, _build_stats_badge:L837-L882, _build_top_center_hud:L885-L982, _build_shrine_and_toast_hud:L985-L1063, _build_top_right_buttons:L1066-L1174, _make_slider_grabber_texture:L1177-L1193, _make_settings_button_style:L1196-L1206, _build_settings_overlay:L1209-L1441, _make_option_row:L1444-L1453, _make_toggle_chip:L1456-L1463, _style_toggle_chip:L1466-L1475, _sync_settings_ui:L1478-L1498, _build_level_up_overlay:L1501-L1552, _create_upgrade_card:L1555-L1686, _build_game_over_overlay:L1689-L1762, _layout_hud:L1765-L1838, _notification:L1841-L1843, _input:L1846-L1886, _is_over_top_right_buttons:L1889-L1892, _handle_touch_down:L1895-L1948, _emit_carve_look:L1951-L1959, _compute_drag_mm:L1962-L1972, _handle_touch_drag:L1975-L2040, _handle_touch_up:L2043-L2070, _process:L2073-L2128, _read_keyboard_move:L2131-L2146, _emit_move_if_changed:L2149-L2152, _emit_slide_if_changed:L2155-L2158, _trigger_jump_visual:L2161-L2162, _compute_spd_tenths:L2165-L2169, set_speed_visuals:L2172-L2180, reset_speed_hud:L2183-L2195, _update_stats_text:L2198-L2206, _update_spd_text:L2209-L2240, _update_health_visual:L2243-L2254, _update_xp_visual:L2257-L2264, _update_kills_text:L2267-L2269, _update_timer_text:L2272-L2274, _update_gold_text:L2277-L2279, _format_time:L2282-L2286, _get_viewport_size:L2289-L2293, _get_safe_insets:L2296-L2303, _get_jump_center:L2306-L2312, _get_slide_center:L2315-L2317, _draw_overlay:L2320-L2441
### scripts/ui/touch_layout_manager.gd (class_name TouchLayoutManager; extends RefCounted)
- get_dpi:L9-L13, get_canvas_pixels_per_mm:L16-L28, get_safe_insets:L31-L51, dp_clamped_cpx:L54-L69, save_config_atomic:L72-L85
### scripts/world/arena_builder.gd (class_name ArenaBuilder; extends Node3D)
- _ready:L80-L84, _exit_tree:L87-L88, _free_chunk_physics:L91-L97, set_objective_exclusions:L100-L102, rebuild_for_seed:L105-L119, _clear_prop_state:L122-L152, _build_base_world:L155-L159, populate_props:L162-L182, _count_static_draw_calls:L185-L198, get_terrain_material:L203-L204, get_tree_material:L207-L208, get_landmark_dither_material:L211-L212, set_player_chest_position:L215-L217, get_terrain_mesh:L220-L221, get_ground_collider:L224-L225, get_obstacle_collider:L228-L229, get_tree_positions:L232-L233, get_watchtower_positions:L236-L237, get_gateway_positions:L240-L244, get_wall_positions:L247-L248, get_monolith_positions:L251-L252, get_tile_collider_count:L255-L256, get_bad_wall_normal_count:L259-L260, get_prop_counts:L263-L264, get_static_draw_call_count:L267-L268, get_static_shadow_entries:L271-L272, check_breakable_pots:L275-L276, get_breakable_pot_counts:L279-L280, get_playable_radius:L283-L284, get_playable_bounds:L287-L292, _build_environment:L297-L308, _corner_top_ao:L314-L332, _rim_hash01:L335-L339, _get_cell_corners_with_rim:L342-L360, _grass_corner_tint:L363-L377, _compute_ramp_uvs:L380-L427, _build_terrain:L430-L608, _collect_wall_base_seg:L611-L646, _clip_poly_y:L649-L667, _emit_wall_poly:L670-L717, _emit_wall:L720-L796, _add_wall_tri:L799-L807, _add_wall_tri_colored:L810-L853, _add_uv_quad:L856-L863, _add_uv_quad_colored:L866-L912, _collect_flat_tiles:L917-L930, _is_flat_safe:L933-L942, _is_prop_clear:L945-L969, _footprint_matches_flat_tier:L972-L989, _chunk_index:L992-L996, _queue_chunk_collider:L999-L1009, _add_static_shadow:L1012-L1019, _grove_tint:L1022-L1028, _compute_tight_world_aabb:L1031-L1052, _add_chunked_multimeshes:L1055-L1131, _build_landmarks_pass1:L1136-L1379, _blocks_gateway_lane:L1384-L1395, _build_forest_pass2:L1398-L1521, _build_clutter_pass3:L1526-L1772, _add_multimesh:L1777-L1808, _is_too_close:L1811-L1816, _build_lantern_flame_mesh:L1819-L1839, _add_flat_tri:L1842-L1862, _build_ground_colliders:L1867-L1943, _build_obstacle_colliders:L1946-L1971
### scripts/world/atlas_cells.gd (class_name AtlasCells; extends RefCounted)
- get_cell:L87-L88, get_uv2:L91-L92, get_wrap_mode:L95-L96
### scripts/world/blob_shadow_layer.gd (class_name BlobShadowLayer; extends Node3D)
- _init:L15-L20, _ready:L23-L52, set_static_shadows:L55-L58, set_dynamic_shadow:L61-L71, clear_dynamic_shadows:L74-L82, _rebuild_multimesh:L85-L102, _make_shadow_transform:L105-L114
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
- _init:L13-L14, _ensure_capacity:L17-L23, _cell_key:L26-L27, clear:L30-L31, insert:L34-L48, query_neighbors:L51-L65, find_nearest:L68-L136
### scripts/world/terrain_math.gd (class_name TerrainMath; extends RefCounted)
- ensure_initialized:L72-L76, set_seed:L79-L83, regenerate:L86-L87, get_seed:L90-L92, get_lowest_y:L95-L97, get_highest_y:L100-L102, get_playable_lowest_y:L105-L106, get_playable_highest_y:L109-L110, get_skirt_y:L113-L114, get_spawn_position:L117-L119, get_ramp_count:L122-L124, get_wide_ramp_pair_count:L127-L129, get_chained_ski_run_count:L132-L136, _tidx:L141-L142, in_bounds:L145-L146, world_to_tile_x:L149-L150, world_to_tile_z:L153-L154, tile_min_x:L157-L158, tile_min_z:L161-L162, tile_center:L165-L166, is_spawn_tile:L169-L170, get_tier:L173-L177, get_tier_at:L180-L182, get_ramp_dir:L185-L189, is_flat_tile:L192-L196, is_ramp_tile:L199-L203, get_tile_base_height:L206-L209, get_tile_corners:L211-L216, get_tile_corner_height:L219-L225, get_height:L228-L245, get_height_at:L248-L251, get_normal:L253-L270, get_normal_at:L273-L274, get_slope_degrees:L277-L279, get_downhill_dir:L282-L287, get_height_percentile:L290-L300, get_forest_density:L304-L310, is_in_valley_trough:L313-L316, has_steep_slope_nearby:L318-L347, is_near_cliff_drop:L349-L370, is_near_cliff_edge:L372-L396, is_near_cliff_base:L398-L422, is_ramp_endpoint_tile:L424-L442, is_in_ramp_apron:L445-L482, distance_to_nearest_ramp_tile:L485-L513, is_near_ramp_tile:L515-L516, _max_footprint_height:L534-L541, _crosses_steep_step:L544-L564, resolve_horizontal_move:L567-L629, _is_walkable_ramp_step:L632-L696, _is_footprint_sample_walkable:L699-L738, get_isolated_pit_count:L743-L764, get_isolated_pillar_count:L767-L790, get_alley_trench_count:L793-L802, _is_tile_alley_trench:L805-L815, _is_tile_isolated:L818-L836, get_dead_end_ramp_count:L839-L868, compute_reachable_tiles:L871-L904, _can_step_between:L907-L937, get_unreachable_flat_tile_count:L940-L946, get_reachable_tiers:L949-L961, get_reachable_tile_count:L964-L970, get_tier_flat_counts:L973-L981, _compute_chained_ski_runs:L984-L1015, _generate_grid:L1020-L1133, _lock_spawn_plaza:L1136-L1142, _ensure_outer_high_plateaus:L1145-L1170, _cleanup_morphological:L1173-L1249, _carve_chained_mega_ski_runs:L1254-L1360, _ensure_landing_support:L1363-L1388, _is_valid_ramp_placement:L1391-L1418, _commit_ramp:L1421-L1424, _collect_valid_ramp_candidates:L1427-L1442, _has_nearby_ramp:L1445-L1452, _connect_all_regions_and_add_loops:L1455-L1505, _ramp_would_create_defect:L1508-L1526, _count_ramps_for_tier:L1529-L1536, _finalize_invariants:L1539-L1858, _bake_tile_corners:L1862-L1959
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
- shaders/ps1_atlas_opaque.gdshader: type=spatial; mode=cull_back, depth_draw_opaque, diffuse_lambert, specular_disabled; uniforms=[atlas_tex, quantize_steps]; fns=[vertex:L16-L20, fragment:L22-L44]
- shaders/speedline_ring.gdshader: type=canvas_item; mode=blend_add, unshaded; uniforms=[intensity]; fns=[fragment:L6-L19]
