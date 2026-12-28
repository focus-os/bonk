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
│   │   ├── enemy_pool.gd
│   │   ├── kill_aura.gd
│   │   ├── mixamo_anim_map.gd
│   │   ├── pickup_pool.gd
│   │   ├── player.gd
│   │   ├── projectile_pool.gd
│   │   ├── retro_sword.gd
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
│   │   └── tablet_controls.gd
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
│   └── ps1_atlas_opaque.gdshader
└── project.godot
```

## project.godot
- renderer: renderer/rendering_method=gl_compatibility, renderer/rendering_method.mobile=gl_compatibility
- physics: default
- autoloads: none
- inputs: none

## GDScript
### scripts/audio/sfx_synth.gd (class_name SfxSynth; extends Node)
- _ready:L39-L42, _process:L45-L46, _exit_tree:L49-L54, _ensure_baked:L57-L69, _build_player_pool:L72-L81, set_muted:L84-L89, is_muted:L92-L93, get_clip:L96-L100, get_clip_names:L103-L104, _play_clip:L107-L121, play_bonk_hit:L124-L129, play_enemy_kill:L132-L137, play_xp_pickup:L140-L147, play_jump_slam:L150-L151, play_level_up:L154-L155, play_player_hurt:L158-L159, play_gold_pickup:L162-L166, play_shrine_complete:L169-L170, play_chest_open:L173-L174, _make_wav:L177-L191, _bake_bonk_hit:L194-L207, _bake_enemy_kill:L210-L225, _bake_xp_pickup:L228-L242, _bake_jump_slam:L245-L263, _bake_level_up:L266-L288, _bake_player_hurt:L291-L306, _bake_gold_pickup:L309-L321, _bake_shrine_complete:L324-L344, _bake_chest_open:L347-L367
### scripts/config/combat_config.gd (class_name CombatConfig; extends RefCounted)
### scripts/config/objective_config.gd (class_name ObjectiveConfig; extends RefCounted)
- get_chest_cost:L110-L111, gold_per_kill:L114-L126, get_shrine_buff:L129-L132, roll_shrine_choices:L135-L144, roll_chest_buff:L147-L150
### scripts/config/upgrade_config.gd (class_name UpgradeConfig; extends RefCounted)
- xp_for_level:L155-L158, xp_per_kill:L161-L166, default_levels:L169-L178, get_definition:L181-L184, get_level_description:L187-L193, get_bonk_bolt_stats:L196-L198, get_kill_aura_stats:L201-L203, get_jump_slam_stats:L206-L208, get_move_speed_mult:L211-L213, get_pickup_radius:L216-L218, get_global_damage_mult:L221-L223, roll_choices:L226-L287
### scripts/entities/enemy_pool.gd (class_name EnemyPool; extends Node3D)
- _init:L107-L108, _ready:L111-L114, _allocate:L117-L135, _build_multimeshes:L138-L201, _recolor_skeleton_mesh:L204-L275, get_skeleton_mesh:L278-L281, get_skeleton_material:L284-L285, prepare_warmup:L288-L297, finish_warmup:L300-L301, get_scaled_enemy_hp:L304-L307, get_scaled_enemy_speed:L310-L314, _sync_multimesh_counts:L317-L321, get_desired_enemy_budget:L324-L335, get_player_velocity_xz:L338-L339, get_floor_max_angle_deg:L342-L343, reset_pool:L346-L365, on_resume_from_pause:L368-L375, rebuild_grid:L378-L381, spawn_at:L384-L413, _pick_director_spawn_pos:L416-L495, _relocate_enemy:L498-L511, _run_tether_recycle:L514-L549, spawn_burst:L552-L557, damage_enemy:L560-L576, _swap_pop:L579-L597, step_enemies:L600-L852
### scripts/entities/kill_aura.gd (class_name KillAura; extends RefCounted)
- build_pixel_ring_texture:L21-L81, _outer_jag_offset:L84-L88, build_circle_quad_mesh:L91-L110, build_wispy_rim_mesh:L113-L148, build_wispy_rim_material:L151-L161
### scripts/entities/mixamo_anim_map.gd (class_name MixamoAnimMap; extends RefCounted)
- resolve_clips:L93-L112, find_right_hand_bone:L115-L127, format_mapping:L130-L136
### scripts/entities/pickup_pool.gd (class_name PickupPool; extends Node3D)
- _init:L56-L57, _ready:L60-L63, _allocate:L66-L90, _build_multimesh:L93-L138, _build_gem_mesh:L141-L164, _add_gem_tri:L167-L179, _build_coin_mesh:L182-L208, _sync_multimesh_count:L211-L215, prepare_warmup:L218-L226, finish_warmup:L229-L230, reset_pool:L233-L236, spawn_gold:L239-L272, _swap_pop_coin:L275-L288, spawn_xp:L291-L327, _swap_pop:L330-L344, step_pickups:L347-L493
### scripts/entities/player.gd (class_name PlayerController; extends Node3D)
- _ready:L217-L230, set_move_input:L233-L234, trigger_jump:L237-L238, set_slide_held:L241-L261, add_look_delta:L264-L273, is_sliding:L276-L277, is_grounded:L280-L281, get_ground_normal:L284-L285, get_bhop_chain_count:L288-L289, get_camera_roll_deg:L292-L293, get_jumps_remaining:L296-L297, get_facing_direction:L300-L301, get_current_anim_name:L304-L305, get_anim_step_count:L308-L309, get_visual_root:L312-L313, get_hero_material:L316-L317, get_spring_arm:L320-L321, get_hero_instance:L324-L325, get_anim_map:L328-L329, get_right_hand_bone_name:L332-L333, get_sword_attachment:L336-L337, get_chest_position:L340-L341, get_horizontal_speed:L344-L345, get_camera_relative_direction:L348-L351, _get_camera_relative_move:L354-L355, get_camera:L358-L359, trigger_attack:L362-L371, apply_max_hp_bonus:L374-L379, add_screen_shake:L382-L388, take_damage:L391-L412, reset_player:L415-L470, reset_camera:L473-L489, _build_visuals:L492-L577, _apply_hit_flash:L580-L585, _set_anim_state:L588-L591, _set_anim_clip:L594-L603, _step_anim_12fps:L606-L625, _process:L628-L630, _build_shadow:L633-L635, _build_camera:L638-L669, _physics_process:L672-L1091, _update_visuals:L1094-L1174, _apply_terrain_ceiling_guard:L1177-L1216, _update_shadow:L1219-L1221, _apply_camera_transform:L1224-L1350
### scripts/entities/projectile_pool.gd (class_name ProjectilePool; extends Node3D)
- _init:L126-L128, _ready:L131-L136, _allocate:L139-L162, apply_shrine_bonuses:L165-L168, apply_upgrades:L171-L218, trigger_jump_slam:L221-L230, _build_multimeshes:L233-L283, _build_crescent_slash_mesh:L286-L394, _build_kill_aura:L397-L431, get_kill_aura_texture:L434-L435, get_kill_aura_material:L438-L439, get_kill_aura_rim_material:L442-L443, get_kill_aura_mesh:L446-L447, get_kill_aura_rim_mesh:L450-L451, get_kill_aura_smoothed_normal:L454-L455, get_kill_aura_radius:L458-L459, get_kill_aura_damage:L462-L463, get_kill_aura_pulse_interval:L466-L467, _add_flat_tri:L470-L482, _build_slam_ring:L485-L537, _sync_multimesh_counts:L540-L548, prepare_warmup:L551-L569, finish_warmup:L572-L575, reset_pool:L578-L599, spawn_bolt:L602-L620, _spawn_sparks:L623-L638, _swap_pop_bolt:L641-L657, _bolt_has_hit_uid:L660-L666, _bolt_record_hit_uid:L669-L674, _swap_pop_spark:L677-L689, _sort_indices_desc:L692-L700, step_combat:L703-L719, _step_bonk_bolts:L722-L836, _build_normal_basis:L839-L849, sync_kill_aura_visual:L852-L907, _step_kill_aura:L910-L940, _execute_kill_aura_pulse:L943-L985, _step_jump_slam:L988-L1020, _execute_slam:L1023-L1073, _step_sparks:L1076-L1113
### scripts/entities/retro_sword.gd (class_name RetroSword; extends RefCounted)
- build_sword_instance:L31-L59, get_mesh:L62-L155, _add_diamond_blade_band:L158-L179, _add_box:L182-L203, _add_tri:L206-L218, _add_quad:L221-L227, get_texture:L230-L296
### scripts/entities/vfx_pool.gd (class_name VfxPool; extends Node3D)
- _init:L49-L50, _ready:L53-L56, _allocate:L59-L83, _build_multimesh:L86-L137, _build_puff_sphere_mesh:L140-L174, _add_flat_tri:L177-L189, _build_streak_mesh:L192-L216, _sync_multimesh_count:L219-L223, prepare_warmup:L226-L235, finish_warmup:L238-L239, reset_pool:L242-L245, _alloc_slot:L248-L260, spawn_puff:L263-L287, spawn_ring:L290-L304, spawn_run_puff:L307-L323, spawn_slide_puff:L326-L342, spawn_bhop_landing_dust:L345-L370, _alloc_streak_slot:L373-L384, spawn_speed_streak:L387-L423, _swap_pop:L426-L439, _swap_pop_streak:L442-L456, step_vfx:L459-L530
### scripts/main.gd (extends Node3D)
- _ready:L45-L145, _begin_shader_warmup:L148-L182, _process:L185-L208, _physics_process:L211-L268, _trigger_pot_break_fx:L271-L289, _on_spawn_burst_requested:L292-L297, _on_player_damaged:L300-L302, _on_player_jumped:L305-L311, _on_player_mantled:L314-L317, _on_player_slide_puff:L320-L323, _on_player_run_puff:L326-L329, _on_player_speed_streak:L332-L335, _on_player_bhop_dust:L338-L341, _on_player_landed:L344-L349, _on_player_died:L352-L360, _on_enemy_hit:L363-L366, _on_enemy_killed:L369-L380, _on_jump_slam_triggered:L383-L386, _on_xp_collected:L389-L396, _on_gold_collected:L399-L404, _apply_combined_stats:L407-L413, _apply_shrine_buff:L416-L435, _on_shrine_completed:L438-L452, _on_shrine_buff_selected:L455-L467, _on_chest_opened:L470-L482, _try_trigger_level_up:L485-L508, _on_upgrade_selected:L511-L535, restart_game:L538-L577
### scripts/tools/ps1_atlas_baker.gd (extends SceneTree)
- _init:L18-L30, bake_blob_shadow:L33-L53, bake_atlas:L56-L90, _blit_tile:L95-L112, _hash2:L115-L118, _hashf:L121-L122, _grid_to_image:L125-L136, _stamp_blob:L139-L160, _new_grid:L163-L169, _tile_grass_top:L174-L199, _tile_grass_variant:L202-L227, _tile_dirt_trail:L230-L254, _tile_ramp_stone:L257-L313, _paint_cliff_strata:L316-L372, _tile_cliff_rock:L375-L392, _tile_mossy_cliff_rim:L395-L435, _tile_pine_bark:L438-L463, _tile_oak_bark:L466-L496, _tile_pine_needles:L501-L520, _tile_oak_leaves:L523-L542, _tile_bush_foliage:L545-L570, _tile_mossy_boulder:L573-L605, _tile_ruin_ashlar:L608-L645, _tile_watchtower_timber:L648-L682, _tile_shrine_carved:L685-L720, _tile_terracotta_pot:L723-L749, _tile_rune_accent:L752-L782
### scripts/ui/damage_numbers.gd (class_name DamageNumbers; extends Control)
- _init:L58-L69, _ready:L72-L76, get_digit_atlas:L79-L80, _bake_digit_atlas:L83-L113, set_camera:L116-L117, get_active_count:L120-L121, spawn_number:L124-L140, clear_all:L143-L150, _process:L153-L171, _draw:L174-L218
### scripts/ui/tablet_controls.gd (class_name TabletControls; extends CanvasLayer)
- _draw:L160-L162, _draw:L166-L189, _ready:L192-L224, _exit_tree:L227-L230, _on_viewport_size_changed:L233-L236, set_player_ref:L239-L244, load_settings:L247-L256, save_settings:L259-L264, get_controls_scale:L267-L268, set_controls_scale:L271-L282, get_device_base_scale:L285-L287, get_effective_scale:L290-L291, get_stick_radius:L294-L295, get_stick_nub_radius:L298-L299, get_stick_home_center:L302-L308, get_stick_visual_rect:L311-L314, get_jump_radius:L317-L318, get_jump_hit_radius:L321-L322, get_jump_center:L325-L326, get_jump_visual_rect:L329-L332, get_slide_radius:L335-L336, get_slide_hit_radius:L339-L340, get_slide_center:L343-L344, get_slide_visual_rect:L347-L350, is_settings_open:L353-L354, open_settings:L357-L371, close_settings:L374-L386, _quantize_controls_scale:L389-L391, _compute_device_base_scale:L394-L401, set_hud_stats:L404-L408, set_run_timer:L411-L417, set_gold:L420-L424, set_shrine_progress:L427-L436, show_toast:L439-L449, hide_toast:L452-L455, set_health:L458-L461, set_kills:L464-L466, set_xp:L469-L473, trigger_damage_flash:L476-L479, reset_touch_state:L482-L494, show_level_up:L497-L498, show_shrine_buff_modal:L501-L502, _open_card_modal:L505-L532, hide_level_up:L535-L545, hide_shrine_buff_modal:L548-L549, show_game_over:L552-L577, hide_game_over:L580-L593, _build_xp_bar:L596-L663, _build_stats_badge:L666-L689, _build_top_center_hud:L692-L789, _build_shrine_and_toast_hud:L792-L870, _build_top_right_buttons:L873-L981, _make_slider_grabber_texture:L984-L1000, _make_settings_button_style:L1003-L1013, _build_settings_overlay:L1016-L1190, _sync_settings_ui:L1193-L1204, _build_level_up_overlay:L1207-L1258, _create_upgrade_card:L1261-L1392, _build_game_over_overlay:L1395-L1468, _layout_hud:L1471-L1544, _notification:L1547-L1549, _input:L1552-L1595, _is_over_top_right_buttons:L1598-L1601, _handle_touch_down:L1604-L1639, _handle_touch_drag:L1642-L1670, _handle_touch_up:L1673-L1687, _process:L1690-L1728, _read_keyboard_move:L1731-L1746, _emit_move_if_changed:L1749-L1752, _emit_slide_if_changed:L1755-L1758, _trigger_jump_visual:L1761-L1762, _compute_spd_tenths:L1765-L1769, _update_stats_text:L1772-L1781, _update_spd_text:L1784-L1788, _update_health_visual:L1791-L1802, _update_xp_visual:L1805-L1812, _update_kills_text:L1815-L1817, _update_timer_text:L1820-L1822, _update_gold_text:L1825-L1827, _format_time:L1830-L1834, _get_viewport_size:L1837-L1841, _get_safe_insets:L1844-L1858, _get_jump_center:L1861-L1867, _get_slide_center:L1870-L1871, _draw_overlay:L1874-L1982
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
- ensure_initialized:L72-L76, set_seed:L79-L83, regenerate:L86-L87, get_seed:L90-L92, get_lowest_y:L95-L97, get_highest_y:L100-L102, get_playable_lowest_y:L105-L106, get_playable_highest_y:L109-L110, get_skirt_y:L113-L114, get_spawn_position:L117-L119, get_ramp_count:L122-L124, get_wide_ramp_pair_count:L127-L129, get_chained_ski_run_count:L132-L136, _tidx:L141-L142, in_bounds:L145-L146, world_to_tile_x:L149-L150, world_to_tile_z:L153-L154, tile_min_x:L157-L158, tile_min_z:L161-L162, tile_center:L165-L166, is_spawn_tile:L169-L170, get_tier:L173-L177, get_tier_at:L180-L182, get_ramp_dir:L185-L189, is_flat_tile:L192-L196, is_ramp_tile:L199-L203, get_tile_base_height:L206-L209, get_tile_corners:L211-L216, get_tile_corner_height:L219-L225, get_height:L228-L245, get_height_at:L248-L251, get_normal:L253-L270, get_normal_at:L273-L274, get_slope_degrees:L277-L279, get_downhill_dir:L282-L287, get_height_percentile:L290-L300, get_forest_density:L304-L310, is_in_valley_trough:L313-L316, has_steep_slope_nearby:L318-L347, is_near_cliff_drop:L349-L370, is_near_cliff_edge:L372-L396, is_near_cliff_base:L398-L422, is_ramp_endpoint_tile:L424-L442, is_in_ramp_apron:L445-L482, distance_to_nearest_ramp_tile:L485-L513, is_near_ramp_tile:L515-L516, _max_footprint_height:L519-L546, resolve_horizontal_move:L549-L610, _is_walkable_ramp_step:L613-L671, _is_footprint_sample_walkable:L674-L699, get_isolated_pit_count:L704-L725, get_isolated_pillar_count:L728-L751, get_alley_trench_count:L754-L763, _is_tile_alley_trench:L766-L776, _is_tile_isolated:L779-L797, get_dead_end_ramp_count:L800-L829, compute_reachable_tiles:L832-L865, _can_step_between:L868-L898, get_unreachable_flat_tile_count:L901-L907, get_reachable_tiers:L910-L922, get_reachable_tile_count:L925-L931, get_tier_flat_counts:L934-L942, _compute_chained_ski_runs:L945-L976, _generate_grid:L981-L1094, _lock_spawn_plaza:L1097-L1103, _ensure_outer_high_plateaus:L1106-L1131, _cleanup_morphological:L1134-L1210, _carve_chained_mega_ski_runs:L1215-L1321, _ensure_landing_support:L1324-L1349, _is_valid_ramp_placement:L1352-L1379, _commit_ramp:L1382-L1385, _collect_valid_ramp_candidates:L1388-L1403, _has_nearby_ramp:L1406-L1413, _connect_all_regions_and_add_loops:L1416-L1466, _ramp_would_create_defect:L1469-L1487, _count_ramps_for_tier:L1490-L1497, _finalize_invariants:L1500-L1819, _bake_tile_corners:L1823-L1920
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
