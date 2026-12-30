# REPO_MAP

## Tree
```text
├── scenes/
│   └── main.tscn
├── scripts/
│   ├── audio/
│   │   └── sfx_synth.gd
│   ├── combat/
│   │   ├── build_catalog.gd
│   │   ├── build_manager.gd
│   │   ├── item_trigger_bus.gd
│   │   ├── player_stats_cache.gd
│   │   ├── spawn_director.gd
│   │   └── vertical_targeter.gd
│   ├── config/
│   │   ├── combat_config.gd
│   │   ├── enemy_archetype_data.gd
│   │   ├── objective_config.gd
│   │   ├── stage_wave_timeline.gd
│   │   └── upgrade_config.gd
│   ├── data/
│   │   ├── build_types.gd
│   │   ├── item_data.gd
│   │   ├── tome_data.gd
│   │   └── weapon_data.gd
│   ├── entities/
│   │   ├── camera_juice.gd
│   │   ├── elder_bark_boss.gd
│   │   ├── enemy_hazard_pool.gd
│   │   ├── enemy_pool.gd
│   │   ├── enemy_vat_baker.gd
│   │   ├── kill_aura.gd
│   │   ├── mixamo_anim_map.gd
│   │   ├── pickup_pool.gd
│   │   ├── player.gd
│   │   ├── projectile_pool.gd
│   │   ├── retro_sword.gd
│   │   ├── vertical_camera_rig.gd
│   │   ├── vfx_pool.gd
│   │   └── weapon_pool.gd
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
│   ├── speedline_ring.gdshader
│   └── telegraph_ring_mm.gdshader
└── project.godot
```

## project.godot
- renderer: renderer/rendering_method=gl_compatibility, renderer/rendering_method.mobile=gl_compatibility
- physics: default
- autoloads: none
- inputs: none

## GDScript
### scripts/audio/sfx_synth.gd (class_name SfxSynth; extends Node)
- _ready:L77-L84, _process:L87-L88, _exit_tree:L91-L113, _ensure_master_limiter:L116-L127, _ensure_wind_bus:L130-L147, _ensure_baked:L150-L169, _build_player_pool:L172-L181, _build_poly_players:L184-L190, _make_poly_player:L193-L203, _build_speed_audio_players:L206-L233, set_muted:L236-L252, is_muted:L255-L256, step_speed_audio:L259-L284, play_bhop_cue:L287-L291, reset_speed_audio:L294-L304, _bake_wind_loop:L307-L321, _bake_slide_loop:L324-L339, _bake_bhop_cue:L342-L355, _apply_loop_crossfade:L358-L364, get_clip:L368-L372, get_clip_names:L375-L376, _play_clip:L379-L393, _play_poly:L396-L407, play_bonk_hit:L410-L418, play_enemy_kill:L421-L429, play_xp_pickup:L432-L445, play_enemy_cast:L448-L456, play_telegraph_pop:L459-L467, play_shield_break:L470-L474, play_rear_warning:L477-L485, play_jump_slam:L488-L489, play_level_up:L492-L493, play_player_hurt:L496-L497, play_gold_pickup:L500-L504, play_shrine_complete:L507-L508, play_chest_open:L511-L512, _make_wav:L515-L534, _bake_bonk_hit:L537-L550, _bake_enemy_kill:L553-L568, _bake_xp_pickup:L571-L585, _bake_jump_slam:L588-L606, _bake_enemy_cast:L609-L620, _bake_telegraph_pop:L623-L639, _bake_shield_break:L642-L668, _bake_rear_warning:L671-L693, _bake_level_up:L696-L718, _bake_player_hurt:L721-L736, _bake_gold_pickup:L739-L751, _bake_shrine_complete:L754-L774, _bake_chest_open:L777-L797
### scripts/combat/build_catalog.gd (class_name BuildCatalog; extends RefCounted)
- ensure_initialized:L29-L35, get_weapon:L38-L40, get_tome:L43-L45, get_item:L48-L52, get_item_by_key:L55-L57, get_all_weapon_ids:L60-L62, get_all_tome_ids:L65-L67, get_all_item_ids:L70-L72, get_items_by_rarity:L75-L78, get_rarity_weights:L81-L88, get_rarity_probs:L91-L101, roll_rarity:L104-L115, _make_weapon:L118-L169, _reg_weapon:L172-L174, _register_weapons:L177-L328, _reg_tome:L331-L348, _register_tomes:L351-L372, _reg_item:L375-L405, _register_items:L408-L480
### scripts/combat/build_manager.gd (class_name BuildManager; extends RefCounted)
- _init:L105-L110, set_seed:L113-L115, get_item_bus:L118-L119, reset_run:L122-L149, has_weapon:L152-L153, has_tome:L156-L157, get_weapon_state:L160-L161, get_tome_level:L164-L167, is_weapon_ascended:L170-L173, get_eligible_ascension_ids:L176-L191, get_refresh_cost:L194-L195, get_banish_cost:L198-L199, get_skip_cost:L202-L203, get_current_offers:L206-L207, is_banished:L210-L211, _equip_weapon:L214-L241, _equip_tome:L244-L262, add_item:L265-L279, remove_item:L282-L293, get_item_count:L296-L299, get_owned_items_snapshot:L302-L323, get_key_free_chest_chance:L326-L331, get_wrench_multipliers:L334-L340, record_chest_opened:L343-L347, record_enemy_kill:L350-L354, activate_phantom_shroud:L357-L361, get_phantom_next_hit_mult:L364-L365, consume_phantom_next_hit:L368-L371, update_dynamic_combat_state:L374-L416, _apply_item_static_and_dynamic_mods:L419-L471, sync_stats:L474-L499, add_permanent_stat_mod:L502-L509, set_player_level:L512-L513, get_weapon_effective_damage:L516-L521, get_weapon_effective_cooldown:L524-L529, get_weapon_effective_size:L532-L537, get_weapon_effective_proj_count:L540-L546, get_weapon_effective_bounces:L549-L555, get_weapon_effective_duration:L558-L563, get_weapon_effective_proj_speed:L566-L571, get_weapon_effective_knockback:L574-L579, _collect_eligible_candidates:L582-L613, _round2:L616-L617, _build_weapon_offer:L620-L665, _build_tome_offer:L668-L690, _build_offer_from_cand:L693-L701, _build_ascension_offer:L704-L724, _deal_hand:L727-L778, roll_level_up_offers:L781-L782, refresh_offers:L785-L792, banish_offer_at:L795-L832, skip_level_up:L835-L847, apply_offer:L850-L911, _shrine_base_for_stat:L914-L937, _make_stat_offer:L940-L955, _make_item_offer:L958-L977, _pick_available_item_for_rarity:L980-L1001, roll_shrine_offers:L1004-L1021, roll_chest_reward:L1024-L1033, roll_moai_offers:L1036-L1050, roll_shady_guy_offers:L1053-L1066, get_hud_slots_snapshot:L1069-L1098
### scripts/combat/item_trigger_bus.gd (class_name ItemTriggerBus; extends RefCounted)
- _init:L107-L122, set_seed:L125-L126, reset:L129-L139, reset_frame_budget:L142-L144, get_procs_this_frame:L147-L148, get_overflow_procs:L151-L152, get_queued_blast_count:L155-L156, clear_blasts:L159-L160, set_item_count:L163-L174, rebuild_all_hook_lists:L177-L179, _rebuild_hook_list:L182-L202, _try_consume_proc_budget:L205-L215, _queue_blast:L218-L239, get_conditional_hit_mult:L242-L261, roll_giant_fork_megacrit:L264-L273, dispatch_on_hit:L276-L403, dispatch_lifesteal_proc:L406-L411, dispatch_on_crit:L414-L460, dispatch_on_kill:L463-L489, dispatch_distance_moved:L492-L512, dispatch_on_damage_taken:L515-L538, dispatch_on_evade:L541-L548, record_healed_amount:L551-L553, step_periodic:L556-L576
### scripts/combat/player_stats_cache.gd (class_name PlayerStatsCache; extends RefCounted)
- _init:L24-L30, reset_to_defaults:L33-L59, clear_modifiers:L62-L68, set_level:L71-L73, set_base:L76-L80, add_modifier:L83-L95, recompute_if_dirty:L98-L115, get_stat:L118-L123, get_luck_pct:L126-L127, get_final_buffer:L130-L133, roll_overcrit:L136-L146, calc_hit_damage:L149-L169, roll_lifesteal_heal:L172-L178, mitigate_incoming_damage:L181-L184, roll_evasion:L187-L190
### scripts/combat/spawn_director.gd (class_name SpawnDirector; extends RefCounted)
- _init:L44-L45, set_timeline:L48-L50, _reset_event_flags:L53-L56, reset_for_stage:L59-L73, add_difficulty:L76-L77, add_boss_curse:L80-L81, start_final_swarm_grace:L84-L87, is_swarm_event_active:L90-L91, get_active_swarm_card:L94-L97, get_normal_spawn_rate_mult:L100-L105, get_ghost_tier_index:L108-L115, get_target_and_cap:L118-L127, calc_enemy_hp:L130-L149, calc_enemy_damage:L152-L162, step_director:L165-L243
### scripts/combat/vertical_targeter.gd (class_name VerticalTargeter; extends RefCounted)
- _init:L21-L24, set_terrain_mask:L27-L28, find_target:L31-L122
### scripts/config/combat_config.gd (class_name CombatConfig; extends RefCounted)
### scripts/config/enemy_archetype_data.gd (class_name EnemyArchetypeData; extends Resource; @export L6-L21)
- _make:L24-L59, build_forest_stage1_presets:L62-L135
### scripts/config/objective_config.gd (class_name ObjectiveConfig; extends RefCounted)
- get_chest_cost:L114-L118, gold_per_kill:L121-L133, get_shrine_buff:L136-L139, roll_shrine_choices:L142-L151, roll_chest_buff:L154-L157
### scripts/config/stage_wave_timeline.gd (class_name StageWaveTimeline; extends Resource; @export L8-L15)
- build_forest_stage1:L23-L38
### scripts/config/upgrade_config.gd (class_name UpgradeConfig; extends RefCounted)
- xp_for_level:L155-L158, xp_per_kill:L161-L162, default_levels:L165-L174, get_definition:L177-L180, get_level_description:L183-L189, get_bonk_bolt_stats:L192-L198, get_kill_aura_stats:L201-L203, get_jump_slam_stats:L206-L208, get_move_speed_mult:L211-L213, get_pickup_radius:L216-L218, get_global_damage_mult:L221-L223, roll_choices:L226-L287
### scripts/data/build_types.gd (class_name BuildTypes; extends RefCounted)
- get_rarity_mult:L111-L113, get_rarity_name:L116-L118, get_rarity_color:L121-L123, get_stat_name:L126-L129, is_integer_stat:L132-L133
### scripts/data/item_data.gd (class_name ItemData; extends Resource; @export L4-L15)
### scripts/data/tome_data.gd (class_name TomeData; extends Resource; @export L4-L10)
### scripts/data/weapon_data.gd (class_name WeaponData; extends Resource; @export L4-L26)
### scripts/entities/camera_juice.gd (class_name CameraJuice; extends Node; @export L20-L21)
- get_roll_deg:L30-L31, get_dip_y:L34-L35, _compute_base_fov:L38-L47, trigger_landing_dip:L50-L52, trigger_bhop_kick:L55-L56, reset:L59-L68, step_juice:L71-L105
### scripts/entities/elder_bark_boss.gd (class_name ElderBarkBoss; extends Node3D)
- _ready:L64-L66, is_execute_immune:L69-L70, _ensure_shared_assets:L73-L96, _add_flat_tri:L99-L105, _add_tapered_limb:L108-L160, _add_octa_cluster:L163-L179, _build_ent_mesh:L182-L286, clear_bosses:L289-L294, spawn_bosses:L297-L392, is_any_alive:L395-L399, get_hud_info:L402-L424, step_bosses:L427-L577, _cast_radiating_root_lines:L580-L610, _cast_crimson_orb_spread:L613-L640, _cast_crimson_orb_spiral:L643-L657, damage_boss_in_sphere:L660-L747
### scripts/entities/enemy_hazard_pool.gd (class_name EnemyHazardPool; extends Node3D)
- _init:L52-L53, _ready:L56-L58, _allocate:L61-L89, _build_multimeshes:L92-L142, _build_octahedron_mesh:L145-L191, _build_slope_basis:L194-L199, _sync_counts:L202-L206, prepare_warmup:L209-L224, finish_warmup:L227-L228, reset_pool:L231-L235, spawn_orb:L238-L262, spawn_telegraph:L265-L310, _swap_pop_proj:L313-L326, _swap_pop_ring:L329-L340, step_hazards:L343-L436, pack_multimeshes:L439-L501
### scripts/entities/enemy_pool.gd (class_name EnemyPool; extends Node3D)
- _init:L302-L303, _ready:L306-L310, set_hazard_pool:L313-L314, get_spawn_director:L317-L320, set_spawn_director:L323-L326, _shuffle_miniboss_order:L329-L332, _allocate:L335-L411, get_active_count:L414-L415, get_active_positions_ref:L418-L419, get_vat_bytes_total:L422-L423, _build_multimeshes:L426-L487, get_skeleton_mesh:L490-L491, get_skeleton_material:L494-L495, prepare_warmup:L498-L509, finish_warmup:L512-L513, get_scaled_enemy_hp:L516-L521, get_scaled_enemy_speed:L524-L528, _sync_multimesh_counts:L531-L534, get_desired_enemy_budget:L537-L549, get_player_velocity_xz:L552-L553, get_floor_max_angle_deg:L556-L557, is_execute_immune:L560-L568, reset_pool:L571-L632, on_resume_from_pause:L635-L641, rebuild_grid:L644-L645, _arch_radius:L648-L654, _arch_shadow_radius:L657-L663, _arch_scale_default:L666-L672, _compute_vat_row:L675-L702, _miniboss_name_for_subtype:L705-L712, _count_active_elites:L715-L720, is_elite_or_miniboss:L723-L726, get_active_miniboss_info:L729-L741, _card_key_to_id:L744-L758, _hard_sep_radius:L761-L766, _release_token:L769-L775, _unlock_next_forest_card:L778-L793, _pick_spawn_card:L796-L799, _pick_spawn_arch:L802-L808, spawn_at:L811-L1029, spawn_boss_adds:L1032-L1044, _pick_director_spawn_pos:L1047-L1118, _relocate_enemy:L1121-L1146, _run_tether_recycle:L1149-L1186, spawn_burst:L1189-L1194, damage_enemy:L1197-L1260, _enqueue_miasma:L1263-L1269, apply_poison:L1272-L1277, apply_burn:L1280-L1284, apply_freeze:L1287-L1295, apply_stun:L1298-L1306, apply_bloodmark:L1309-L1312, execute_enemy:L1315-L1319, get_poisoned_enemy_count:L1322-L1327, apply_gravity_pull:L1330-L1364, tick_status_effects:L1367-L1417, _flush_miasma_queue:L1420-L1438, _swap_pop:L1441-L1515, _run_fairness_director:L1518-L1579, get_rear_threats:L1582-L1661, step_enemies:L1664-L2225, pack_visible_multimeshes:L2228-L2360
### scripts/entities/enemy_vat_baker.gd (class_name EnemyVatBaker; extends RefCounted)
- get_palette_lut:L25-L45, get_elite_rim_lut:L47-L57, bake_all:L60-L78, _load_swarmer_lod0:L81-L117, _bake_shared_albedo_swatch:L119-L145, _bake_archetype:L148-L243, _build_archetype_mesh:L246-L472, _pivot_xf:L475-L477, _eval_pose:L480-L649, _v:L659-L665, _tri:L667-L676, _quad:L678-L680, _uv_band:L682-L686, add_box:L688-L689, add_taper_box:L691-L717, add_pyramid:L719-L734, add_octa:L736-L751, add_prism_open:L753-L769, add_cone_open:L771-L791
### scripts/entities/kill_aura.gd (class_name KillAura; extends RefCounted)
- build_pixel_ring_texture:L21-L81, _outer_jag_offset:L84-L88, build_circle_quad_mesh:L91-L110, build_wispy_rim_mesh:L113-L148, build_wispy_rim_material:L151-L161
### scripts/entities/mixamo_anim_map.gd (class_name MixamoAnimMap; extends RefCounted)
- resolve_clips:L93-L112, find_right_hand_bone:L115-L127, format_mapping:L130-L136
### scripts/entities/pickup_pool.gd (class_name PickupPool; extends Node3D)
- _init:L107-L108, _ready:L111-L114, _allocate:L117-L157, _build_multimesh:L160-L219, _build_heart_mesh:L222-L243, _tier_for_xp:L246-L255, _color_for_tier:L258-L269, _scale_for_tier:L272-L283, _build_gem_mesh:L286-L309, _add_gem_tri:L312-L324, _build_coin_mesh:L327-L353, _sync_multimesh_count:L356-L360, prepare_warmup:L363-L371, finish_warmup:L374-L375, reset_pool:L378-L387, spawn_gold:L390-L431, spawn_gold_arc:L434-L464, spawn_heart:L467-L482, get_super_gem_positions:L485-L498, _swap_pop_coin:L501-L518, spawn_xp:L521-L562, magnet_all_gems:L565-L572, _swap_pop:L575-L590, _run_spatial_gem_merge:L593-L721, step_pickups:L724-L953
### scripts/entities/player.gd (class_name PlayerController; extends Node3D)
- _ready:L277-L293, set_move_input:L296-L297, trigger_jump:L300-L301, set_jump_held:L304-L305, set_auto_bhop_enabled:L308-L309, set_sticky_slide_enabled:L312-L316, set_slide_held:L319-L346, add_look_delta:L349-L358, is_sliding:L361-L362, is_grounded:L365-L366, get_ground_normal:L369-L370, get_bhop_chain_count:L373-L374, get_camera_roll_deg:L377-L380, get_jumps_remaining:L383-L384, get_facing_direction:L387-L388, get_current_anim_name:L391-L392, get_anim_step_count:L395-L396, get_visual_root:L399-L400, get_hero_material:L403-L404, get_spring_arm:L407-L408, get_camera_rig:L411-L412, get_camera_juice:L415-L416, get_hero_instance:L419-L420, get_anim_map:L423-L424, get_right_hand_bone_name:L427-L428, get_sword_attachment:L431-L432, get_chest_position:L435-L436, get_horizontal_speed:L439-L440, get_velocity_y:L443-L444, get_lateral_speed_rel_look:L447-L448, get_camera_relative_direction:L451-L454, _get_camera_relative_move:L457-L458, get_camera:L461-L464, get_camera_yaw:L467-L468, trigger_attack:L471-L480, apply_max_hp_bonus:L483-L488, sync_from_stats_cache:L491-L532, set_feathers_copies:L535-L536, is_airborne:L539-L540, get_and_reset_moved_distance:L543-L546, get_and_reset_healed_window:L549-L552, on_level_up:L555-L563, heal_hp:L566-L584, get_shield:L587-L588, get_max_shield:L591-L592, get_overheal:L595-L596, get_max_overheal:L599-L600, get_recent_hp_loss_frac:L603-L604, _ensure_hp_loss_buckets:L607-L613, _record_hp_loss:L616-L621, get_player_base_damage:L624-L625, _step_sustain:L628-L659, add_screen_shake:L662-L668, take_damage:L671-L741, reset_player:L744-L833, reset_camera:L836-L858, _build_visuals:L861-L946, _apply_hit_flash:L949-L954, _set_anim_state:L957-L960, _set_anim_clip:L963-L972, _step_anim_12fps:L975-L994, _process:L997-L1024, _ensure_gladius_meshes:L1027-L1035, _collect_geometry_instances:L1038-L1042, _update_gladius_close_fade:L1045-L1067, _build_shadow:L1070-L1072, _build_camera:L1075-L1089, _physics_process:L1092-L1577, _update_visuals:L1580-L1660, _apply_terrain_ceiling_guard:L1663-L1702, _update_shadow:L1705-L1707, _apply_camera_transform:L1710-L1726
### scripts/entities/projectile_pool.gd (class_name ProjectilePool; extends Node3D)
- _init:L127-L130, _ready:L133-L138, _allocate:L141-L164, apply_shrine_bonuses:L167-L170, apply_upgrades:L173-L220, trigger_jump_slam:L223-L232, _build_multimeshes:L235-L285, _build_crescent_slash_mesh:L288-L396, _build_kill_aura:L399-L435, get_kill_aura_texture:L438-L439, get_kill_aura_material:L442-L443, get_kill_aura_rim_material:L446-L447, get_kill_aura_mesh:L450-L451, get_kill_aura_rim_mesh:L454-L455, get_kill_aura_smoothed_normal:L458-L459, get_kill_aura_radius:L462-L463, get_kill_aura_damage:L466-L467, get_kill_aura_pulse_interval:L470-L471, _add_flat_tri:L474-L486, _build_slam_ring:L489-L541, _sync_multimesh_counts:L544-L552, prepare_warmup:L555-L573, finish_warmup:L576-L579, reset_pool:L582-L603, spawn_bolt:L606-L624, _spawn_sparks:L627-L642, _swap_pop_bolt:L645-L661, _bolt_has_hit_uid:L664-L670, _bolt_record_hit_uid:L673-L678, _swap_pop_spark:L681-L693, _sort_indices_desc:L696-L704, step_combat:L707-L724, _step_bonk_bolts:L727-L898, _build_normal_basis:L901-L911, sync_kill_aura_visual:L914-L969, _step_kill_aura:L972-L996, _execute_kill_aura_pulse:L999-L1060, _step_jump_slam:L1063-L1100, _execute_slam:L1103-L1172, _step_sparks:L1175-L1212
### scripts/entities/retro_sword.gd (class_name RetroSword; extends RefCounted)
- build_sword_instance:L31-L59, get_mesh:L62-L155, _add_diamond_blade_band:L158-L179, _add_box:L182-L203, _add_tri:L206-L218, _add_quad:L221-L227, get_texture:L230-L296
### scripts/entities/vertical_camera_rig.gd (class_name VerticalCameraRig; extends Node3D)
- _init:L71-L123, setup:L126-L132, get_camera:L135-L136, get_current_boom:L139-L140, set_angles:L143-L149, set_distance_scale:L152-L153, _get_aspect_framing:L156-L168, snap_after_teleport:L171-L185, _physics_process:L188-L285, _process:L288-L347, _apply_rig_transform:L350-L361
### scripts/entities/vfx_pool.gd (class_name VfxPool; extends Node3D)
- _init:L49-L50, _ready:L53-L56, _allocate:L59-L83, _build_multimesh:L86-L139, _build_puff_sphere_mesh:L142-L176, _add_flat_tri:L179-L191, _build_streak_mesh:L194-L218, _sync_multimesh_count:L221-L225, prepare_warmup:L228-L237, finish_warmup:L240-L241, reset_pool:L244-L247, _alloc_slot:L250-L262, spawn_puff:L265-L289, spawn_ring:L292-L306, spawn_run_puff:L309-L325, spawn_slide_puff:L328-L344, spawn_bhop_landing_dust:L347-L372, _alloc_streak_slot:L375-L386, spawn_speed_streak:L389-L425, _swap_pop:L428-L441, _swap_pop_streak:L444-L458, step_vfx:L461-L532
### scripts/entities/weapon_pool.gd (class_name WeaponPool; extends Node3D)
- _ready:L268-L270, _ensure_initialized:L273-L279, _allocate_buffers:L282-L348, _make_mmi:L351-L368, _make_unshaded_mat:L371-L381, _build_crescent_mesh:L384-L417, _build_ground_ring_mesh:L420-L450, _build_beam_prism_mesh:L453-L467, _build_multimeshes:L470-L514, _build_aura_visual:L517-L543, prepare_warmup:L546-L556, finish_warmup:L559-L560, reset_pool:L563-L578, _sync_all_visibility:L581-L588, _basis_from_up:L591-L599, sync_aura_visual:L602-L615, _ensure_bus_connected:L618-L630, spawn_soul_harvester_souls:L633-L642, spawn_dead_bob:L645-L650, spawn_cactus_spikes:L653-L665, step_weapons:L668-L764, _has_any_target:L767-L770, _fire_weapon:L773-L976, consume_aegis_block:L979-L1008, _pick_closest_dir:L1011-L1043, _pick_aim_dir:L1046-L1082, _spawn_projectile:L1085-L1110, _spawn_melee_arc:L1113-L1140, _spawn_orbital:L1143-L1171, _spawn_ground_aoe:L1174-L1200, _spawn_beam:L1203-L1213, _spawn_ricochet:L1216-L1245, _spawn_sparks:L1248-L1262, _has_uid:L1265-L1269, _record_uid:L1272-L1275, _eval_and_apply_enemy_hit:L1278-L1349, _eval_and_apply_boss_hit:L1352-L1398, _apply_sphere_aoe:L1401-L1441, _flush_item_blasts:L1444-L1517, _apply_slow:L1520-L1534, _step_slows:L1537-L1560, _fire_lightning_chain:L1563-L1644, _step_projectiles:L1647-L1812, _pop_proj:L1815-L1832, _step_melee_arcs:L1835-L1897, _pop_melee:L1900-L1914, _step_orbitals:L1917-L2011, _pop_orbital:L2014-L2030, _step_ground_aoes:L2033-L2080, _pop_aoe:L2083-L2095, _step_dragons_breath:L2098-L2153, _step_beams:L2156-L2186, _step_ricochets:L2189-L2302, _find_ricochet_target_dir:L2305-L2330, _pop_ricochet:L2333-L2349, _step_sparks:L2352-L2373
### scripts/main.gd (extends Node3D)
- _ready:L81-L288, _begin_shader_warmup:L291-L326, _process:L329-L371, _physics_process:L374-L521, _trigger_pot_break_fx:L524-L560, _on_spawn_burst_requested:L563-L568, _on_player_damaged:L571-L597, _on_player_evaded:L600-L602, _on_wax_rail_triggered:L605-L606, _on_player_jumped:L609-L619, _on_player_mantled:L622-L625, _on_player_slide_puff:L628-L631, _on_player_run_puff:L634-L637, _on_player_speed_streak:L640-L643, _on_player_bhop_dust:L646-L649, _on_player_landed:L652-L658, _on_player_died:L661-L669, _on_weapon_hit:L672-L686, _on_weapon_fired:L689-L691, _on_player_thorns_triggered:L694-L708, _on_hazard_hit_player:L711-L714, _on_telegraph_detonated:L717-L719, _on_miniboss_spawned:L722-L724, _trigger_micro_hitstop:L727-L735, _on_player_shield_broken:L738-L741, _on_heart_collected:L744-L748, _on_miniboss_killed:L751-L759, _grant_miniboss_free_upgrade:L762-L767, _on_enemy_killed:L770-L792, _on_jump_slam_triggered:L795-L798, _on_xp_collected:L801-L810, _on_gold_collected:L813-L820, _sync_build_to_world:L823-L837, _format_stat_reward_label:L840-L851, _on_shrine_completed:L854-L870, _resume_after_modal:L873-L887, _on_shrine_buff_selected:L890-L904, _on_chest_opened:L907-L925, _grant_free_chest_rewards:L928-L947, _on_interact_pressed:L950-L953, _on_greed_shrine_activated:L956-L965, _on_moai_shrine_activated:L968-L984, _on_shady_guy_activated:L987-L1014, _on_vendor_item_selected:L1017-L1042, _on_magnet_shrine_activated:L1045-L1051, _on_challenge_shrine_activated:L1054-L1075, _check_challenge_squad:L1078-L1092, _on_microwave_activated:L1095-L1135, _on_microwave_item_selected:L1138-L1166, _on_modal_closed:L1169-L1171, _on_inspect_opened:L1174-L1199, _on_inspect_closed:L1202-L1209, _on_boss_portal_discovered:L1212-L1214, _on_boss_summon_requested:L1217-L1228, _on_boss_curse_activated:L1231-L1239, _on_all_bosses_defeated:L1242-L1252, _on_stage_extract_requested:L1255-L1274, _on_continue_overtime_pressed:L1277-L1288, _get_level_up_action_costs:L1291-L1297, _try_trigger_level_up:L1300-L1324, _resume_after_level_up:L1327-L1337, _on_upgrade_selected:L1340-L1352, _on_level_up_refresh_pressed:L1355-L1375, _on_level_up_banish_selected:L1378-L1387, _on_level_up_skip_pressed:L1390-L1417, restart_game:L1420-L1519, _feed_minimap_state:L1522-L1653
### scripts/tools/bake_skeleton_vat.gd (extends SceneTree)
- _init:L22-L24, _run:L27-L721, _pick_clip:L724-L734, _is_excluded:L737-L742, _slice_avg:L745-L755, _toe_avg:L758-L765, _set_pos:L768-L771, _set_pos_lr:L774-L776, _smooth:L779-L783
### scripts/tools/ps1_atlas_baker.gd (extends SceneTree)
- _init:L18-L30, bake_blob_shadow:L33-L53, bake_atlas:L56-L90, _blit_tile:L95-L112, _hash2:L115-L118, _hashf:L121-L122, _grid_to_image:L125-L136, _stamp_blob:L139-L160, _new_grid:L163-L169, _tile_grass_top:L174-L199, _tile_grass_variant:L202-L227, _tile_dirt_trail:L230-L254, _tile_ramp_stone:L257-L313, _paint_cliff_strata:L316-L372, _tile_cliff_rock:L375-L392, _tile_mossy_cliff_rim:L395-L435, _tile_pine_bark:L438-L463, _tile_oak_bark:L466-L496, _tile_pine_needles:L501-L520, _tile_oak_leaves:L523-L542, _tile_bush_foliage:L545-L570, _tile_mossy_boulder:L573-L605, _tile_ruin_ashlar:L608-L645, _tile_watchtower_timber:L648-L682, _tile_shrine_carved:L685-L720, _tile_terracotta_pot:L723-L749, _tile_rune_accent:L752-L782
### scripts/ui/damage_numbers.gd (class_name DamageNumbers; extends Control)
- _init:L61-L73, _ready:L76-L80, get_digit_atlas:L83-L84, _bake_digit_atlas:L87-L117, set_camera:L120-L121, get_active_count:L124-L125, spawn_number:L128-L145, clear_all:L148-L155, _process:L158-L176, _draw:L179-L228
### scripts/ui/edge_indicator_overlay.gd (class_name EdgeIndicatorOverlay; extends Control)
- _init:L32-L37, project_poi:L40-L65, set_frame_state:L68-L100, _draw:L103-L176, _draw_indicator:L179-L190
### scripts/ui/minimap_baker.gd (class_name MinimapBaker; extends RefCounted)
- bake_forest_texture:L29-L104, _is_cliff_edge:L107-L121, _opp_dir:L124-L133, _draw_ramp_chevron:L136-L156, _stamp_2px:L159-L163, bake_icon_atlas:L166-L272
### scripts/ui/minimap_overlay.gd (class_name MinimapOverlay; extends Control)
- _init:L86-L97, _setup_bg_and_swarm:L100-L128, set_map_texture:L131-L133, set_north_up:L136-L139, set_frame_state:L142-L213, set_extra_pois:L216-L224, _sync_bg_shader:L227-L237, _world_to_radar:L240-L246, _upload_enemy_swarm:L249-L306, clamp_rounded_rim:L309-L334, _draw:L337-L469
### scripts/ui/speedline_ring.gd (class_name SpeedlineRing; extends Control)
- _init:L20-L34, _init_buffers:L37-L61, _notification:L64-L66, sync_viewport_size:L69-L74, _rebuild_verts:L77-L92, set_enabled:L95-L103, set_speed:L106-L120, _draw:L123-L132
### scripts/ui/tablet_controls.gd (class_name TabletControls; extends CanvasLayer)
- _draw:L275-L277, _draw:L281-L304, _ready:L327-L375, _exit_tree:L378-L381, _on_viewport_size_changed:L384-L387, set_player_ref:L390-L396, on_sticky_slide_disarmed:L399-L405, _apply_settings_to_player:L408-L423, load_settings:L426-L456, save_settings:L459-L471, _quantize_pct_step:L474-L479, set_motion_comfort_scale:L482-L492, set_dynamic_fov_scale:L495-L505, set_sticky_slide_enabled:L508-L520, set_auto_bhop_enabled:L523-L530, set_minimap_north_up:L533-L539, set_speedlines_enabled:L542-L548, set_camera_distance_scale:L551-L556, get_controls_scale:L559-L560, set_controls_scale:L563-L574, get_device_base_scale:L577-L579, get_effective_scale:L582-L583, get_stick_radius:L586-L587, get_stick_nub_radius:L590-L591, get_stick_home_center:L594-L600, get_stick_visual_rect:L603-L606, get_jump_radius:L609-L610, get_jump_hit_radius:L613-L614, get_jump_center:L617-L618, get_jump_visual_rect:L621-L624, get_slide_radius:L627-L628, get_slide_hit_radius:L631-L632, get_slide_center:L635-L636, get_slide_visual_rect:L639-L642, is_settings_open:L645-L646, open_settings:L649-L663, close_settings:L666-L678, _quantize_controls_scale:L681-L683, _compute_device_base_scale:L686-L693, set_hud_stats:L696-L700, set_run_timer:L703-L709, set_gold:L712-L718, set_next_chest_cost:L721-L725, set_shrine_progress:L728-L737, show_toast:L740-L750, hide_toast:L753-L756, show_event_banner:L759-L770, hide_event_banner:L773-L776, set_interact_prompt:L779-L800, set_health:L817-L820, set_overheal:L823-L826, set_shield:L829-L832, set_rear_threats:L835-L850, set_kills:L853-L855, set_xp:L858-L862, trigger_damage_flash:L865-L868, reset_touch_state:L871-L889, set_miniboss_bar:L892-L916, show_level_up:L919-L925, redeal_level_up_cards:L928-L944, show_shrine_buff_modal:L947-L948, show_moai_modal:L951-L960, show_shady_guy_modal:L963-L965, show_microwave_modal:L968-L970, _populate_modal_cards:L973-L985, _open_card_modal:L988-L1032, hide_level_up:L1035-L1048, hide_shrine_buff_modal:L1051-L1052, show_game_over:L1055-L1082, hide_game_over:L1085-L1099, show_stage_clear:L1102-L1136, hide_stage_clear:L1139-L1148, _build_xp_bar:L1151-L1218, _build_stats_badge:L1221-L1267, _build_4x2_build_grid:L1270-L1344, _build_item_strip:L1347-L1381, set_items_strip:L1384-L1457, _build_inspect_drawer:L1460-L1527, is_inspect_open:L1530-L1531, open_build_inspect:L1534-L1621, close_build_inspect:L1624-L1631, _short_build_tag:L1634-L1649, set_build_slots:L1652-L1661, _apply_build_slot_visual:L1664-L1683, _build_top_center_hud:L1686-L1877, _build_shrine_and_toast_hud:L1880-L2025, _build_top_right_buttons:L2028-L2136, _make_slider_grabber_texture:L2139-L2155, _make_settings_button_style:L2158-L2168, _build_settings_overlay:L2171-L2461, _make_option_row:L2464-L2473, _make_toggle_chip:L2476-L2483, _style_toggle_chip:L2486-L2495, _sync_settings_ui:L2498-L2525, _build_level_up_overlay:L2528-L2623, _create_modal_action_button:L2626-L2661, _is_modal_tap_locked:L2664-L2665, _update_modal_action_buttons:L2668-L2681, _apply_modal_card_borders:L2684-L2705, _format_stat_roll:L2708-L2720, _format_offer_description:L2723-L2744, _create_upgrade_card:L2747-L2936, _build_game_over_overlay:L2939-L3012, _build_stage_clear_overlay:L3015-L3112, _layout_hud:L3115-L3253, _notification:L3256-L3258, _input:L3261-L3304, _is_over_top_right_buttons:L3307-L3310, _is_over_interact_button:L3313-L3316, _is_over_item_strip:L3319-L3322, _handle_touch_down:L3325-L3379, _emit_carve_look:L3382-L3390, _compute_drag_mm:L3393-L3403, _handle_touch_drag:L3406-L3465, _handle_touch_up:L3468-L3491, _process:L3494-L3556, _read_keyboard_move:L3559-L3574, _emit_move_if_changed:L3577-L3580, _emit_slide_if_changed:L3583-L3586, _trigger_jump_visual:L3589-L3590, _compute_spd_tenths:L3593-L3597, set_speed_visuals:L3600-L3608, reset_speed_hud:L3611-L3623, set_minimap_texture:L3626-L3628, set_radar_frame_state:L3631-L3700, set_extra_pois:L3703-L3705, _update_stats_text:L3708-L3716, _update_spd_text:L3719-L3750, _update_health_visual:L3753-L3777, _update_xp_visual:L3780-L3787, _update_kills_text:L3790-L3792, _update_timer_text:L3795-L3797, _update_gold_text:L3800-L3813, _format_time:L3816-L3820, _get_viewport_size:L3823-L3827, _get_safe_insets:L3830-L3837, _get_jump_center:L3840-L3846, _get_slide_center:L3849-L3851, _draw_overlay:L3854-L3989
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
- _ready:L133-L134, _build_shared_assets:L137-L207, spawn_all:L210-L370, _spawn_extra_type:L373-L404, _register_extra:L407-L447, _roll_shady_guy_rarity:L450-L459, _roll_microwave_spec:L462-L471, _build_extra_batches:L474-L532, _build_static_batch:L535-L570, _clear_spawned:L573-L590, reset_state:L593-L599, get_shrine_positions:L602-L606, get_curse_shrine_positions:L609-L613, get_curse_shrine_state:L616-L622, get_chest_positions:L625-L629, get_boss_portal_position:L632-L635, is_boss_portal_discovered:L638-L639, get_portal_state:L642-L643, get_current_chest_cost:L646-L647, get_chests_opened:L650-L651, get_shrine_state:L654-L662, get_chest_state:L665-L673, _apply_portal_visual_state:L676-L715, force_discover_portal:L718-L726, open_extraction_portal:L729-L736, interact_boss_portal:L739-L756, set_boss_portal_active:L759-L768, get_active_interact_prompt:L771-L861, trigger_active_interact:L864-L920, get_shady_guy_base_price:L923-L924, get_shady_guy_price:L927-L935, get_vendor_state:L938-L942, set_vendor_offers:L945-L949, mark_vendor_card_sold:L952-L966, get_microwave_uses:L969-L973, consume_microwave_use:L976-L985, get_extra_pois:L988-L999, get_all_extra_positions_2d:L1002-L1007, _spawn_curse_shrine:L1010-L1034, _spawn_shrine:L1037-L1098, _spawn_chest:L1101-L1158, _spawn_boss_portal:L1161-L1214, step_objectives:L1217-L1232, _step_extra_icons:L1235-L1247, _step_curse_shrines:L1250-L1258, _step_shrines:L1261-L1340, _step_chests:L1343-L1400, _step_portal:L1403-L1439, _spawn_burst_ring:L1442-L1461, _step_bursts:L1464-L1485, _build_extra_pedestal_mesh:L1488-L1509, _build_shrine_pillar_mesh:L1512-L1541, _build_curse_pillar_mesh:L1544-L1566, _build_diamond_mesh:L1569-L1588, _build_beacon_mesh:L1591-L1609, _build_chest_base_mesh:L1612-L1627, _build_chest_lid_mesh:L1630-L1644, _build_portal_arch_mesh:L1647-L1679, _build_burst_ring_mesh:L1682-L1696, _add_box:L1699-L1715, _add_quad:L1718-L1720, _add_tri:L1723-L1733, _add_tri_cols:L1736-L1754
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
- shaders/telegraph_ring_mm.gdshader: type=spatial; mode=unshaded, blend_mix, depth_draw_never, cull_disabled; fns=[vertex:L8-L12, fragment:L14-L27]
