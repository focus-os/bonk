extends Node3D

var arena: ArenaBuilder
var map_objectives: MapObjectives
var player: PlayerController
var enemy_pool: EnemyPool
var enemy_hazard_pool: EnemyHazardPool
var elder_bark_boss: ElderBarkBoss
var build_manager: BuildManager
var weapon_pool: WeaponPool
var pickup_pool: PickupPool
var vfx_pool: VfxPool
var sfx: SfxSynth
var damage_layer: CanvasLayer
var damage_numbers: DamageNumbers
var controls: TabletControls

var _kills: int = 0
var _run_time: float = 0.0
var run_gold: int = 0
var _level: int = 1
var _xp: int = 0
var _xp_to_next: int = UpgradeConfig.xp_for_level(1)
var _synced_build_difficulty: float = 0.0
var _pre_weapon_enemy_count: int = 0
var _current_level_up_offers: Array[Dictionary] = []
var _current_shrine_offers: Array[Dictionary] = []
var _game_over: bool = false
var _stage_clear_paused: bool = false
var _level_up_paused: bool = false
var _shrine_modal_paused: bool = false
var _boss_curses_cleared: int = 0
var _hitstop_timer: float = 0.0
var _hitstop_cooldown: float = 0.0
var _burst_cooldown: float = 0.0
var _objectives_spawn_pending: bool = false

var _warmup_layer: CanvasLayer
var _warmup_curtain: ColorRect
var _warmup_frames_left: int = 0
var _warmup_fade_timer: float = 0.0
const WARMUP_FADE_DURATION: float = 0.25


var blob_shadow_layer: BlobShadowLayer


var _mm_shrine_pos := PackedVector3Array()
var _mm_shrine_done := PackedByteArray()
var _mm_chest_pos := PackedVector3Array()
var _mm_chest_opened := PackedByteArray()
var _mm_empty_enemies := PackedVector3Array()


var _pity_heart_dropped: bool = false
var _micro_hitstop_token: int = 0
var _rear_warning_cooldown: float = 0.0
var _rear_threat_angles := PackedFloat32Array()
var _rear_threat_urgencies := PackedFloat32Array()
var _mm_super_gem_pos := PackedVector3Array()
var _mm_extra_pos := PackedVector3Array()
var _mm_extra_kind := PackedByteArray()

var _wax_rail_timer: float = 0.0
var _phantom_buff_timer: float = 0.0
var _pre_hit_hp: float = 100.0
var _pre_hit_shield: float = 0.0
var _pre_hit_overheal: float = 0.0
var _inspect_paused: bool = false
var _active_modal_kind: String = ""
var _active_vendor_idx: int = -1
var _active_vendor_rarity: int = 0
var _active_vendor_offers: Array[Dictionary] = []
var _active_microwave_idx: int = -1
var _active_microwave_rarity: int = 0
var _active_microwave_items: Array[Dictionary] = []
var _challenge_squad_uids: Array[int] = []
var _pot_rng := RandomNumberGenerator.new()
var meta_progression: MetaProgression
var _meta_hub_paused: bool = false
var _is_initial_pre_run: bool = false
var _meta_committed_for_run: bool = false
var _synced_challenge_difficulty: float = 0.0
var _run_silver_pots: int = 0
var _run_shrines_activated: int = 0
var _run_chests_opened: int = 0
var _run_magnet_shrines: int = 0
var _run_bosses_killed: int = 0
var _run_ascensions: int = 0
var _run_max_speed: float = 0.0
var _last_meta_summary: Dictionary = {}


var _last_swarm_active: bool = false
var _last_overtime_active: bool = false


func _ready() -> void:
	Engine.max_fps = 60
	arena = ArenaBuilder.new()
	arena.name = "ArenaBuilder"
	arena.defer_props = true
	add_child(arena)

	blob_shadow_layer = BlobShadowLayer.new()
	blob_shadow_layer.name = "BlobShadowLayer"
	add_child(blob_shadow_layer)

	map_objectives = MapObjectives.new()
	map_objectives.name = "MapObjectives"
	add_child(map_objectives)

	player = PlayerController.new()
	player.name = "Player"
	player.position = Vector3(0.0, TerrainMath.get_height(0.0, 0.0), 0.0)
	player.process_physics_priority = -10
	add_child(player)

	enemy_pool = EnemyPool.new()
	enemy_pool.name = "EnemyPool"
	add_child(enemy_pool)

	enemy_hazard_pool = EnemyHazardPool.new()
	enemy_hazard_pool.name = "EnemyHazardPool"
	add_child(enemy_hazard_pool)
	enemy_pool.set_hazard_pool(enemy_hazard_pool)

	elder_bark_boss = ElderBarkBoss.new()
	elder_bark_boss.name = "ElderBarkBoss"
	add_child(elder_bark_boss)

	meta_progression = MetaProgression.new()
	build_manager = BuildManager.new()
	build_manager.configure_meta(meta_progression)
	build_manager.reset_run()

	weapon_pool = WeaponPool.new()
	weapon_pool.name = "WeaponPool"
	add_child(weapon_pool)

	pickup_pool = PickupPool.new()
	pickup_pool.name = "PickupPool"
	add_child(pickup_pool)

	vfx_pool = VfxPool.new()
	vfx_pool.name = "VfxPool"
	add_child(vfx_pool)

	sfx = SfxSynth.new()
	sfx.name = "SfxSynth"
	add_child(sfx)

	damage_layer = CanvasLayer.new()
	damage_layer.name = "DamageNumbersLayer"
	damage_layer.layer = 5
	add_child(damage_layer)

	damage_numbers = DamageNumbers.new()
	damage_numbers.name = "DamageNumbers"
	damage_numbers.set_camera(player.get_camera())
	damage_layer.add_child(damage_numbers)

	controls = TabletControls.new()
	controls.name = "TabletControls"
	add_child(controls)
	controls.set_player_ref(player, player.get_camera())
	controls.set_meta_progression(meta_progression)

	controls.move_changed.connect(player.set_move_input)
	controls.jump_pressed.connect(player.trigger_jump)
	controls.jump_held_changed.connect(player.set_jump_held)
	controls.slide_changed.connect(player.set_slide_held)
	controls.slide_mode_changed.connect(player.set_sticky_slide_enabled)
	controls.auto_bhop_changed.connect(player.set_auto_bhop_enabled)
	controls.motion_comfort_changed.connect(func(tilt_s: float) -> void:
		var juice: CameraJuice = player.get_camera_juice()
		if juice != null:
			juice.tilt_scale = tilt_s
	)
	controls.dynamic_fov_changed.connect(func(fov_s: float) -> void:
		var juice: CameraJuice = player.get_camera_juice()
		if juice != null:
			juice.fov_boost_scale = fov_s
	)
	controls.look_delta.connect(player.add_look_delta)
	controls.spawn_burst_requested.connect(_on_spawn_burst_requested)
	controls.restart_requested.connect(restart_game)
	controls.upgrade_selected.connect(_on_upgrade_selected)
	controls.shrine_buff_selected.connect(_on_shrine_buff_selected)
	controls.level_up_refresh_pressed.connect(_on_level_up_refresh_pressed)
	controls.level_up_banish_selected.connect(_on_level_up_banish_selected)
	controls.level_up_skip_pressed.connect(_on_level_up_skip_pressed)
	controls.mute_toggled.connect(sfx.set_muted)
	controls.music_volume_changed.connect(sfx.set_music_volume)
	controls.sfx_volume_changed.connect(sfx.set_sfx_volume)
	controls.ui_sfx_requested.connect(_on_ui_sfx_requested)
	controls.settings_closed.connect(_on_settings_closed)
	controls.interact_pressed.connect(_on_interact_pressed)
	controls.continue_overtime_pressed.connect(_on_continue_overtime_pressed)
	controls.modal_closed.connect(_on_modal_closed)
	controls.vendor_item_selected.connect(_on_vendor_item_selected)
	controls.microwave_item_selected.connect(_on_microwave_item_selected)
	controls.inspect_opened.connect(_on_inspect_opened)
	controls.inspect_closed.connect(_on_inspect_closed)
	controls.play_run_requested.connect(_on_play_run_requested)
	controls.meta_hub_requested.connect(_on_meta_hub_requested)
	controls.meta_hub_closed.connect(_on_meta_hub_closed)
	sfx.set_music_volume(controls.get_music_volume())
	sfx.set_sfx_volume(controls.get_sfx_volume())

	player.hp_changed.connect(controls.set_health)
	player.overheal_changed.connect(controls.set_overheal)
	player.shield_changed.connect(controls.set_shield)
	player.shield_broken.connect(_on_player_shield_broken)
	player.player_thorns_triggered.connect(_on_player_thorns_triggered)
	player.player_evaded.connect(_on_player_evaded)
	player.wax_rail_triggered.connect(_on_wax_rail_triggered)
	player.flex_block_triggered.connect(_on_player_flex_block)
	player.damaged.connect(_on_player_damaged)
	player.died.connect(_on_player_died)
	player.landed.connect(_on_player_landed)
	player.jumped.connect(_on_player_jumped)
	player.mantled.connect(_on_player_mantled)
	player.slide_puff_requested.connect(_on_player_slide_puff)
	player.run_puff_requested.connect(_on_player_run_puff)
	player.speed_streak_requested.connect(_on_player_speed_streak)
	player.bhop_dust_requested.connect(_on_player_bhop_dust)
	player.sticky_slide_disarmed.connect(controls.on_sticky_slide_disarmed)

	enemy_pool.enemy_cast.connect(sfx.play_enemy_cast)
	enemy_pool.miniboss_spawned.connect(_on_miniboss_spawned)
	enemy_pool.miniboss_killed.connect(_on_miniboss_killed)
	enemy_hazard_pool.telegraph_detonated.connect(_on_telegraph_detonated)
	elder_bark_boss.summon_adds_requested.connect(enemy_pool.spawn_boss_adds)
	elder_bark_boss.all_bosses_defeated.connect(_on_all_bosses_defeated)

	weapon_pool.weapon_hit.connect(_on_weapon_hit)
	weapon_pool.weapon_fired.connect(_on_weapon_fired)
	weapon_pool.aoe_blast_visual.connect(func(wpos: Vector3, rad: float, col: Color) -> void:
		if vfx_pool != null:
			vfx_pool.spawn_shockwave(wpos, maxf(rad, 1.8), col, 0.30)
			vfx_pool.spawn_death_burst(wpos, col, 4, 0.75)
	)

	var bus: ItemTriggerBus = build_manager.get_item_bus()
	bus.big_bonk_procced.connect(func(wpos: Vector3, dmg: float) -> void:
		if sfx != null:
			sfx.play_big_bonk()
		_trigger_micro_hitstop(0.048, false)
		if damage_numbers != null:
			damage_numbers.spawn_number(wpos, int(round(dmg)), true, 3)
	)
	bus.borgar_heal.connect(func(_wpos: Vector3, heal_amt: float) -> void:
		if player != null:
			player.heal_hp(heal_amt, true)
	)
	bus.echo_shard_drop.connect(func(wpos: Vector3) -> void:
		if pickup_pool != null:
			pickup_pool.spawn_xp(wpos.x, wpos.z, maxi(25, UpgradeConfig.xp_per_kill(enemy_pool.elapsed_time) * 2))
	)
	bus.holy_book_blast.connect(func(wpos: Vector3, rad: float, _dmg: float) -> void:
		if vfx_pool != null:
			vfx_pool.spawn_ring(wpos, 10, 0.7, rad, 1.15)
	)
	bus.demon_blade_heal.connect(func(heal_amt: float) -> void:
		if player != null:
			player.heal_hp(heal_amt, true)
	)
	bus.golden_sneakers_gold.connect(func(amt: int) -> void:
		run_gold += amt
		if controls != null:
			controls.set_gold(run_gold)
	)
	bus.phantom_shroud_ready.connect(func(dmg_mult: float, dur: float) -> void:
		_phantom_buff_timer = maxf(_phantom_buff_timer, dur)
		if build_manager != null:
			build_manager.activate_phantom_shroud(dmg_mult)
	)

	pickup_pool.xp_collected.connect(_on_xp_collected)
	pickup_pool.gold_collected.connect(_on_gold_collected)
	pickup_pool.heart_collected.connect(_on_heart_collected)

	map_objectives.shrine_completed.connect(_on_shrine_completed)
	map_objectives.shrine_progress_changed.connect(controls.set_shrine_progress)
	map_objectives.chest_opened.connect(_on_chest_opened)
	map_objectives.boss_portal_discovered.connect(_on_boss_portal_discovered)
	map_objectives.boss_summon_requested.connect(_on_boss_summon_requested)
	map_objectives.boss_curse_activated.connect(_on_boss_curse_activated)
	map_objectives.stage_extract_requested.connect(_on_stage_extract_requested)
	map_objectives.greed_shrine_activated.connect(_on_greed_shrine_activated)
	map_objectives.moai_shrine_activated.connect(_on_moai_shrine_activated)
	map_objectives.shady_guy_activated.connect(_on_shady_guy_activated)
	map_objectives.magnet_shrine_activated.connect(_on_magnet_shrine_activated)
	map_objectives.challenge_shrine_activated.connect(_on_challenge_shrine_activated)
	map_objectives.microwave_activated.connect(_on_microwave_activated)

	_pot_rng.randomize()
	_sync_build_to_world()
	_apply_hero_and_challenge_to_run()
	_pre_hit_hp = player.hp
	_pre_hit_shield = player.shield
	_pre_hit_overheal = player.overheal
	controls.set_health(player.hp, player.max_hp)
	controls.set_overheal(player.get_overheal(), player.get_max_overheal())
	controls.set_shield(player.get_shield(), player.get_max_shield())
	controls.set_xp(_level, _xp, _xp_to_next)
	controls.set_hud_stats(enemy_pool.active_count, _kills)
	controls.set_run_timer(_run_time)
	controls.set_gold(run_gold)
	controls.set_next_chest_cost(map_objectives.get_current_chest_cost())
	_mm_shrine_pos.resize(16)
	_mm_shrine_done.resize(16)
	_mm_chest_pos.resize(32)
	_mm_chest_opened.resize(32)
	_mm_extra_pos.resize(32)
	_mm_extra_kind.resize(32)
	_mm_super_gem_pos.resize(64)
	_rear_threat_angles.resize(4)
	_rear_threat_urgencies.resize(4)
	controls.set_minimap_texture(MinimapBaker.bake_forest_texture(256))

	# Defer objective spawn to first physics tick so static ground/tree colliders are live for raycasts.
	_objectives_spawn_pending = true

	_begin_shader_warmup()
	_is_initial_pre_run = true
	_meta_hub_paused = true
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.open_meta_hub(true, false)
	sfx.set_music_state(SfxSynth.MusicState.HUB)
	sfx.set_swarm_intensity(false)
	sfx.set_modal_muffled(true)


func _begin_shader_warmup() -> void:
	_warmup_layer = CanvasLayer.new()
	_warmup_layer.name = "WarmupCurtainLayer"
	_warmup_layer.layer = 100
	add_child(_warmup_layer)

	_warmup_curtain = ColorRect.new()
	_warmup_curtain.color = Color(0.0, 0.0, 0.0, 1.0)
	_warmup_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warmup_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warmup_layer.add_child(_warmup_curtain)

	var cam: Camera3D = player.get_camera()
	var front_pos: Vector3 = player.global_position + Vector3(0.0, 1.5, -4.0)
	if cam != null:
		front_pos = cam.global_position - cam.global_transform.basis.z * 4.0

	# Keep terrain mesh and cyan-rimmed Gladius rendered behind the curtain during the 2 warm-up
	# frames so terrain textures, enemy_vat_ps1.gdshader (all 5 archetypes), hero_rim.gdshader, crescent slashes,
	# and dust puffs all compile before gameplay starts.
	if arena != null:
		var terrain_node: Node3D = arena.get_node_or_null("TerrainMesh") as Node3D
		if terrain_node != null:
			terrain_node.visible = true
	if player != null:
		var visual_root: Node3D = player.get_visual_root()
		if visual_root != null:
			visual_root.visible = true

	enemy_pool.prepare_warmup(front_pos)
	enemy_hazard_pool.prepare_warmup(front_pos)
	weapon_pool.prepare_warmup()
	pickup_pool.prepare_warmup(front_pos)
	vfx_pool.prepare_warmup(front_pos)
	_warmup_frames_left = 2
	_warmup_fade_timer = WARMUP_FADE_DURATION


func _process(delta: float) -> void:
	if _rear_warning_cooldown > 0.0:
		_rear_warning_cooldown = maxf(_rear_warning_cooldown - delta, 0.0)
	if arena != null and player != null:
		arena.set_player_chest_position(player.get_chest_position())
	if player != null:
		var paused_ui: bool = _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused
		var speed_for_fx: float = 0.0 if paused_ui else player.get_horizontal_speed()
		var grounded_slide: bool = (not paused_ui) and player.is_grounded() and player.is_sliding()
		if sfx != null:
			sfx.step_speed_audio(delta, speed_for_fx, grounded_slide)
		if controls != null:
			controls.set_speed_visuals(speed_for_fx)
			_feed_minimap_state(delta, speed_for_fx, paused_ui)
	if _warmup_layer == null or _warmup_frames_left == 0:
		if enemy_pool != null and player != null:
			enemy_pool.pack_visible_multimeshes(player.get_camera(), blob_shadow_layer)
		if enemy_hazard_pool != null:
			enemy_hazard_pool.pack_multimeshes()
		if weapon_pool != null and player != null:
			weapon_pool.sync_aura_visual(
				player.get_global_transform_interpolated().origin,
				delta
			)
	if _warmup_layer == null:
		return
	if _warmup_frames_left > 0:
		_warmup_frames_left -= 1
		if _warmup_frames_left == 0:
			enemy_pool.finish_warmup()
			enemy_hazard_pool.finish_warmup()
			weapon_pool.finish_warmup()
			pickup_pool.finish_warmup()
			vfx_pool.finish_warmup()
		return
	if _warmup_fade_timer > 0.0:
		_warmup_fade_timer = maxf(_warmup_fade_timer - delta, 0.0)
		var alpha: float = clampf(_warmup_fade_timer / WARMUP_FADE_DURATION, 0.0, 1.0)
		_warmup_curtain.color.a = alpha
		if _warmup_fade_timer <= 0.0:
			_warmup_layer.queue_free()
			_warmup_layer = null
			_warmup_curtain = null


func _physics_process(delta: float) -> void:
	if _objectives_spawn_pending:
		_objectives_spawn_pending = false
		map_objectives.spawn_all(arena, TerrainMath.get_spawn_position())
		if controls != null:
			controls.set_next_chest_cost(map_objectives.get_current_chest_cost())
		var shrine_portal_2d: Array[Vector2] = []
		var portal_pos: Vector3 = map_objectives.get_boss_portal_position()
		if portal_pos != Vector3.ZERO:
			shrine_portal_2d.append(Vector2(portal_pos.x, portal_pos.z))
		for sp: Vector3 in map_objectives.get_shrine_positions():
			shrine_portal_2d.append(Vector2(sp.x, sp.z))
		for kp: Vector3 in map_objectives.get_curse_shrine_positions():
			shrine_portal_2d.append(Vector2(kp.x, kp.z))
		for ep2: Vector2 in map_objectives.get_all_extra_positions_2d():
			shrine_portal_2d.append(ep2)
		var chest_2d: Array[Vector2] = []
		for cp: Vector3 in map_objectives.get_chest_positions():
			chest_2d.append(Vector2(cp.x, cp.z))
		arena.set_objective_exclusions(shrine_portal_2d, chest_2d)
		arena.populate_props()
		if blob_shadow_layer != null:
			blob_shadow_layer.set_static_shadows(arena.get_static_shadow_entries())
	if blob_shadow_layer != null and player != null:
		var p_pos: Vector3 = player.global_position
		var g_y: float = TerrainMath.get_height_at(p_pos.x, p_pos.z)
		var g_n: Vector3 = TerrainMath.get_normal(p_pos.x, p_pos.z)
		var air_h: float = maxf(p_pos.y - g_y, 0.0)
		var scale_f: float = clampf(1.0 - air_h * 0.09, 0.42, 1.0)
		var sh_opacity: float = clampf(0.48 - air_h * 0.045, 0.10, 0.48)
		blob_shadow_layer.set_dynamic_shadow(0, Vector3(p_pos.x, g_y, p_pos.z), g_n, 1.25 * scale_f, sh_opacity)
	_sync_modal_muffle()
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or _inspect_paused or _meta_hub_paused:
		return
	var dt: float = minf(delta, 0.05)
	if _burst_cooldown > 0.0:
		_burst_cooldown = maxf(_burst_cooldown - dt, 0.0)
	_run_time += dt
	controls.set_run_timer(_run_time)
	if _hitstop_cooldown > 0.0:
		_hitstop_cooldown = maxf(_hitstop_cooldown - dt, 0.0)
	vfx_pool.step_vfx(dt)
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(_hitstop_timer - dt, 0.0)
		return
	var bus: ItemTriggerBus = build_manager.get_item_bus() if build_manager != null else null
	if bus != null:
		bus.reset_frame_budget()
	if _wax_rail_timer > 0.0:
		_wax_rail_timer = maxf(_wax_rail_timer - dt, 0.0)
	if _phantom_buff_timer > 0.0:
		_phantom_buff_timer = maxf(_phantom_buff_timer - dt, 0.0)
	if player != null:
		_pre_hit_hp = player.hp
		_pre_hit_shield = player.shield
		_pre_hit_overheal = player.overheal
	enemy_pool.step_enemies(dt, player)
	if build_manager != null and player != null:
		var plague_active: bool = build_manager.is_weapon_ascended(&"poison_flask") or build_manager.get_selected_hero_id() == &"amog"
		var dot_kills: int = enemy_pool.tick_status_effects(
			dt,
			build_manager.stats.get_stat(BuildTypes.StatId.DAMAGE),
			player.get_player_base_damage(),
			plague_active
		)
		for _dk: int in range(dot_kills):
			_on_enemy_killed(player.global_position)
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	var swarm_now: bool = dir.is_swarm_event_active()
	if swarm_now != _last_swarm_active:
		_last_swarm_active = swarm_now
		if sfx != null:
			sfx.set_swarm_intensity(swarm_now)
	if dir.in_final_swarm and not _last_overtime_active:
		_last_overtime_active = true
		if sfx != null:
			sfx.set_music_state(SfxSynth.MusicState.OVERTIME)
	var dir_ev: Dictionary = enemy_pool.last_director_event
	var ev_banner: String = str(dir_ev.get("event_banner", ""))
	if ev_banner != "" and controls != null:
		var ev_col := Color(1.0, 0.72, 0.22)
		var ev_dur: float = 3.5
		if bool(dir_ev.get("final_swarm_started", false)):
			ev_col = Color(1.0, 0.22, 0.22)
			ev_dur = 4.5
		elif int(dir_ev.get("spawn_miniboss_count", 0)) > 0:
			ev_col = Color(1.0, 0.34, 0.22)
		controls.show_event_banner(ev_banner, ev_col, ev_dur)
	if dir.stage_sec >= 480.0 and not map_objectives.is_boss_portal_discovered():
		map_objectives.force_discover_portal()
	if elder_bark_boss != null and elder_bark_boss.is_any_alive() and player != null:
		elder_bark_boss.step_bosses(dt, player.global_position, player._velocity, enemy_hazard_pool, _on_hazard_hit_player)
	if enemy_hazard_pool != null and player != null:
		enemy_hazard_pool.step_hazards(dt, player.global_position, 0.62, 2.05, _on_hazard_hit_player)
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or _inspect_paused or _meta_hub_paused:
		return
	if arena != null and player != null:
		var broken_pots: PackedVector3Array = arena.check_breakable_pots(player.global_position, 1.35)
		if not broken_pots.is_empty():
			for bp: Vector3 in broken_pots:
				_trigger_pot_break_fx(bp)
	var p_vel: Vector3 = player._velocity
	var p_horiz_spd: float = player.get_horizontal_speed()
	if p_horiz_spd > _run_max_speed:
		_run_max_speed = p_horiz_spd
	var p_vel_xz := Vector2(p_vel.x, p_vel.z)
	if build_manager != null and player != null:
		build_manager.update_dynamic_combat_state(
			p_horiz_spd,
			player.is_airborne(),
			enemy_pool.get_poisoned_enemy_count(),
			_wax_rail_timer,
			_phantom_buff_timer
		)
		if bus != null:
			var moved_m: float = player.get_and_reset_moved_distance()
			if moved_m > 0.0:
				bus.dispatch_distance_moved(
					moved_m,
					player.global_position,
					build_manager.stats.get_stat(BuildTypes.StatId.DURATION),
					player.get_player_base_damage()
				)
			var healed_amt: float = player.get_and_reset_healed_window()
			if healed_amt > 0.0:
				bus.record_healed_amount(healed_amt)
			bus.step_periodic(dt, player.global_position, _level, build_manager.stats.get_stat(BuildTypes.StatId.SIZE))
	_pre_weapon_enemy_count = enemy_pool.active_count
	weapon_pool.step_weapons(
		dt,
		player.global_position,
		player._velocity,
		player.get_camera(),
		build_manager,
		enemy_pool,
		elder_bark_boss
	)
	_check_challenge_squad()
	if not _pity_heart_dropped and _run_time < 180.0 and player.hp > 0.0 and player.hp < player.max_hp * 0.5:
		_pity_heart_dropped = true
		var drop_dir: Vector3 = player.get_facing_direction()
		pickup_pool.spawn_heart(player.global_position + Vector3(drop_dir.x, 0.0, drop_dir.z) * 6.5)
	pickup_pool.step_pickups(dt, player.global_position, player.pickup_radius, p_horiz_spd, p_vel_xz)
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or _inspect_paused or _meta_hub_paused:
		return
	var wrench_mults: Dictionary = build_manager.get_wrench_multipliers() if build_manager != null else {"charge_speed_mult": 1.0}
	var free_chest_ch: float = build_manager.get_key_free_chest_chance() if build_manager != null else 0.0
	map_objectives.step_objectives(
		dt,
		player.global_position,
		run_gold,
		not _game_over,
		p_horiz_spd,
		float(wrench_mults.get("charge_speed_mult", 1.0)),
		free_chest_ch
	)
	var prompt: Dictionary = map_objectives.get_active_interact_prompt(player.global_position)
	controls.set_interact_prompt(
		bool(prompt.get("active", false)),
		str(prompt.get("label", "")),
		prompt.get("accent_color", Color(1.0, 0.36, 0.26)) as Color
	)
	controls.set_hud_stats(enemy_pool.active_count, _kills)


func _trigger_pot_break_fx(pos: Vector3) -> void:
	if vfx_pool != null:
		if vfx_pool.has_method("spawn_dust_puff"):
			vfx_pool.call("spawn_dust_puff", pos + Vector3(0.0, 0.45, 0.0))
		elif vfx_pool.has_method("spawn_slide_puff"):
			vfx_pool.call("spawn_slide_puff", pos + Vector3(0.0, 0.45, 0.0), Vector3.UP)
		elif vfx_pool.has_method("spawn_puff"):
			vfx_pool.call("spawn_puff", pos + Vector3(0.0, 0.45, 0.0))
		elif vfx_pool.has_method("spawn_hit_burst"):
			vfx_pool.call("spawn_hit_burst", pos + Vector3(0.0, 0.45, 0.0))
	if sfx != null:
		if sfx.has_method("play_pot_break"):
			sfx.call("play_pot_break")
		elif sfx.has_method("play_hit"):
			sfx.call("play_hit", 0.35)
		elif sfx.has_method("play_bonk"):
			sfx.call("play_bonk", 0.35)
		elif sfx.has_method("play_enemy_hit"):
			sfx.call("play_enemy_hit")
	if _game_over or build_manager == null or map_objectives == null:
		return
	var is_big_pot: bool = _pot_rng.randf() < 0.22
	var luck_gain: float = 0.0075 if is_big_pot else 0.005
	build_manager.add_permanent_stat_mod(BuildTypes.StatId.LUCK, BuildTypes.ModType.FLAT, luck_gain)
	var chest_cost: int = map_objectives.get_current_chest_cost()
	var gold_gain: int = maxi(1, roundi(float(chest_cost) * 0.12))
	run_gold += gold_gain
	if controls != null:
		controls.set_gold(run_gold)
	if pickup_pool != null and player != null:
		pickup_pool.spawn_gold_arc(pos, player.global_position)
	if _pot_rng.randf() < 0.40 and player != null:
		player.heal_hp(8.0, true)
	elif pickup_pool != null and enemy_pool != null:
		pickup_pool.spawn_xp(pos.x, pos.z, maxi(5, UpgradeConfig.xp_per_kill(enemy_pool.elapsed_time)))
	var silver_gain: int = 0
	if _pot_rng.randf() < 0.12:
		silver_gain = 6 if is_big_pot else 2
		_run_silver_pots += silver_gain
		if sfx != null and sfx.has_method("play_gold_pickup"):
			sfx.call("play_gold_pickup")
	if controls != null:
		if silver_gain > 0:
			controls.show_toast("SILVER POT! +%d◆  +%.2f%% LUCK  +%dG" % [silver_gain, luck_gain * 100.0, gold_gain], Color(0.84, 0.92, 1.0), 1.8)
		else:
			controls.show_toast("POT! +%.2f%% LUCK  +%dG" % [luck_gain * 100.0, gold_gain], Color(0.54, 1.0, 0.56), 1.4)


func _on_spawn_burst_requested() -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused or _burst_cooldown > 0.0:
		return
	_burst_cooldown = 0.45
	enemy_pool.spawn_burst(50, player.global_position)
	controls.set_hud_stats(enemy_pool.active_count, _kills)


func _on_player_damaged(_amount: float) -> void:
	if player != null and weapon_pool != null and build_manager != null:
		var aegis_res: Dictionary = weapon_pool.consume_aegis_block(player.global_position, build_manager, enemy_pool, elder_bark_boss)
		if bool(aegis_res.get("blocked", false)):
			var restore_frac: float = float(aegis_res.get("shield_restore_frac", 0.0))
			player.hp = _pre_hit_hp
			player.overheal = _pre_hit_overheal
			var next_sh: float = _pre_hit_shield
			if restore_frac > 0.0 and player.max_shield > 0.0:
				next_sh = minf(player.max_shield, next_sh + player.max_shield * restore_frac)
			player.shield = next_sh
			player.hp_changed.emit(player.hp, player.max_hp)
			player.overheal_changed.emit(player.overheal, player.get_max_overheal())
			player.shield_changed.emit(player.shield, player.max_shield)
			if vfx_pool != null:
				vfx_pool.spawn_ring(player.global_position, 10, 0.7, 5.2, 1.15)
			if sfx != null:
				sfx.play_shield_break()
			return
	sfx.play_player_hurt()
	controls.trigger_damage_flash()
	if build_manager != null and player != null:
		build_manager.get_item_bus().dispatch_on_damage_taken(
			player.global_position,
			player.thorns_damage,
			build_manager.stats.get_stat(BuildTypes.StatId.SIZE)
		)


func _on_player_evaded() -> void:
	if build_manager != null:
		build_manager.get_item_bus().dispatch_on_evade()


func _on_wax_rail_triggered(duration_sec: float) -> void:
	_wax_rail_timer = maxf(_wax_rail_timer, duration_sec)


func _on_player_jumped(world_pos: Vector3, is_double_jump: bool) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	if is_double_jump:
		vfx_pool.spawn_ring(world_pos, 9, 0.56, 4.2, 1.08)
	else:
		vfx_pool.spawn_ring(world_pos, 7, 0.42, 3.0, 0.88)
		if sfx != null and player != null:
			var chain: int = player.get_bhop_chain_count()
			if chain > 0:
				sfx.play_bhop_cue(chain)


func _on_player_mantled(world_pos: Vector3) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	vfx_pool.spawn_ring(world_pos, 6, 0.36, 2.4, 0.76)


func _on_player_slide_puff(world_pos: Vector3, move_dir: Vector3) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	vfx_pool.spawn_slide_puff(world_pos, move_dir)


func _on_player_run_puff(world_pos: Vector3, move_dir: Vector3) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	vfx_pool.spawn_run_puff(world_pos, move_dir)


func _on_player_speed_streak(world_pos: Vector3, move_dir: Vector3, speed_ratio: float) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	vfx_pool.spawn_speed_streak(world_pos, move_dir, speed_ratio)


func _on_player_bhop_dust(world_pos: Vector3, move_dir: Vector3, speed_ratio: float) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	vfx_pool.spawn_bhop_landing_dust(world_pos, move_dir, speed_ratio)


func _on_player_landed(impact_speed: float) -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		return
	var puff_scale: float = clampf(impact_speed / 13.5, 0.82, 1.28)
	vfx_pool.spawn_ring(player.global_position, 9, 0.50, 3.7, puff_scale)
	if build_manager != null and build_manager.get_item_count(ItemTriggerBus.ITEM_WAX_RAIL) > 0:
		_wax_rail_timer = maxf(_wax_rail_timer, 3.0)


func _on_player_died() -> void:
	_game_over = true
	_level_up_paused = false
	_shrine_modal_paused = false
	_hitstop_timer = 0.0
	if sfx != null:
		sfx.play_game_over()
	_sync_modal_muffle()
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	var meta_res: Dictionary = _commit_run_meta_once(false)
	controls.show_game_over(_kills, meta_res)


func _on_weapon_hit(world_pos: Vector3, damage: float, crit_count: int, healed_hp: int) -> void:
	damage_numbers.spawn_number(world_pos, int(round(damage)), crit_count >= 1, crit_count)
	var hit_family: int = weapon_pool.get_last_hit_audio_family() if weapon_pool != null else SfxSynth.WeaponFamily.BONK
	if sfx != null:
		sfx.play_weapon_hit(hit_family, crit_count)
	if crit_count >= 2:
		player.add_screen_shake(0.24, 0.12)
		if vfx_pool != null:
			vfx_pool.spawn_shockwave(world_pos, 2.4, Color(1.0, 0.42, 0.88), 0.26)
		_trigger_micro_hitstop(0.022, true)
	elif crit_count == 1:
		player.add_screen_shake(0.12, 0.08)
	else:
		player.add_screen_shake(0.06, 0.05)
	if healed_hp > 0 and player != null:
		player.heal_hp(float(healed_hp), true)
	if enemy_pool != null:
		var cur_cnt: int = enemy_pool.active_count
		if cur_cnt < _pre_weapon_enemy_count:
			var killed_n: int = _pre_weapon_enemy_count - cur_cnt
			_pre_weapon_enemy_count = cur_cnt
			for _k: int in range(killed_n):
				_on_enemy_killed(world_pos)
		elif cur_cnt > _pre_weapon_enemy_count:
			_pre_weapon_enemy_count = cur_cnt


func _on_weapon_fired(weapon_id: StringName) -> void:
	if weapon_id == &"sword" and player != null:
		player.trigger_attack()
	if sfx != null:
		sfx.play_weapon_fire(WeaponPool.get_weapon_audio_family(weapon_id))


func _on_player_thorns_triggered(damage: float) -> void:
	if _game_over or enemy_pool == null or player == null or damage <= 0.0:
		return
	var thorns_r_sq: float = 4.5 * 4.5
	var p_pos: Vector3 = player.global_position
	for i: int in range(enemy_pool.active_count - 1, -1, -1):
		var dx: float = enemy_pool.pos_x[i] - p_pos.x
		var dz: float = enemy_pool.pos_z[i] - p_pos.z
		if dx * dx + dz * dz <= thorns_r_sq:
			var hpos := Vector3(enemy_pool.pos_x[i], enemy_pool.pos_y[i] + 1.0, enemy_pool.pos_z[i])
			# proc_coeff = 0.0: no crit, no lifesteal, no recursive weapon_hit.
			var killed: bool = enemy_pool.damage_enemy(i, damage, dx, dz, 3.5)
			damage_numbers.spawn_number(hpos, int(round(damage)), false, 0)
			if killed:
				_on_enemy_killed(hpos)


func _on_hazard_hit_player(damage: float, _world_pos: Vector3, is_boss_hit: bool) -> void:
	if player != null and player.take_damage(damage):
		if is_boss_hit:
			player.add_screen_shake(0.45, 0.20)


func _on_telegraph_detonated(_world_pos: Vector3) -> void:
	if sfx != null:
		sfx.play_telegraph_pop()


func _on_miniboss_spawned(boss_name: String) -> void:
	if controls != null:
		controls.show_toast("MINIBOSS: %s" % boss_name.to_upper(), Color(1.0, 0.28, 0.26), 3.0)


func _trigger_micro_hitstop(duration_sec: float, use_cooldown: bool = false) -> void:
	if duration_sec <= 0.0:
		return
	if use_cooldown and _hitstop_cooldown > 0.0:
		return
	if use_cooldown:
		_hitstop_cooldown = 0.18
	_micro_hitstop_token += 1
	var token: int = _micro_hitstop_token
	Engine.time_scale = 0.08
	var timer := get_tree().create_timer(duration_sec, true, false, true)
	timer.timeout.connect(func() -> void:
		if token == _micro_hitstop_token:
			Engine.time_scale = 1.0
	)


func _on_player_shield_broken() -> void:
	if sfx != null:
		sfx.play_shield_break()
	_trigger_micro_hitstop(0.045)


func _on_heart_collected(heal_fraction: float) -> void:
	if player != null:
		player.heal_hp(player.max_hp * heal_fraction, true)
	if controls != null:
		controls.show_toast("HEART! +%d%% HP" % int(round(heal_fraction * 100.0)), Color(1.0, 0.36, 0.48), 1.8)


func _on_miniboss_killed(boss_name: String, world_pos: Vector3) -> void:
	run_gold += 50
	if controls != null:
		controls.set_gold(run_gold)
		controls.show_toast("%s DEFEATED! +50g & FREE UPGRADE" % boss_name.to_upper(), Color(1.0, 0.84, 0.24), 3.4)
	if pickup_pool != null:
		pickup_pool.spawn_gold_arc(world_pos, player.global_position)
	_trigger_micro_hitstop(0.022, true)
	call_deferred("_grant_miniboss_free_upgrade")


func _grant_miniboss_free_upgrade() -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused:
		_xp += _xp_to_next
		return
	_xp += _xp_to_next
	_try_trigger_level_up()


func _on_enemy_killed(world_pos: Vector3) -> void:
	_kills += 1
	var xp_val: int = UpgradeConfig.xp_per_kill(enemy_pool.elapsed_time)
	var is_big_kill: bool = enemy_pool.last_killed_is_elite or enemy_pool.last_killed_is_miniboss
	if is_big_kill:
		xp_val *= 10
	pickup_pool.spawn_xp(world_pos.x, world_pos.z, xp_val)
	var gold_mult: float = maxf(build_manager.stats.get_stat(BuildTypes.StatId.GOLD_GAIN), 0.1) if build_manager != null else 1.0
	var gold_val: int = maxi(1, int(round(float(ObjectiveConfig.gold_per_kill(enemy_pool.elapsed_time)) * gold_mult)))
	run_gold += gold_val
	controls.set_gold(run_gold)
	pickup_pool.spawn_gold_arc(world_pos, player.global_position)
	if sfx != null:
		if is_big_kill:
			sfx.play_elite_kill()
		else:
			sfx.play_enemy_kill()
	if vfx_pool != null:
		vfx_pool.spawn_death_burst(world_pos, enemy_pool.get_last_killed_color(), 8 if is_big_kill else 4, 1.35 if is_big_kill else 1.0)
		if is_big_kill:
			vfx_pool.spawn_shockwave(world_pos, 4.2, Color(1.0, 0.84, 0.22), 0.34)
	player.add_screen_shake(0.26 if is_big_kill else 0.16, 0.14 if is_big_kill else 0.09)
	if is_big_kill:
		_trigger_micro_hitstop(0.022, true)
	if build_manager != null:
		build_manager.record_enemy_kill()
		build_manager.get_item_bus().dispatch_on_kill(world_pos, player.max_hp if player != null else 100.0, _level)
	controls.set_kills(_kills)


func _on_jump_slam_triggered(world_pos: Vector3, is_landing_bonus: bool) -> void:
	sfx.play_jump_slam()
	vfx_pool.spawn_ring(world_pos, 8, 1.0, 6.2 if is_landing_bonus else 5.0, 1.38 if is_landing_bonus else 1.18)
	player.add_screen_shake(0.38 if is_landing_bonus else 0.26, 0.19 if is_landing_bonus else 0.14)


func _on_xp_collected(amount: int) -> void:
	if _game_over or amount <= 0:
		return
	var xp_mult: float = maxf(build_manager.stats.get_stat(BuildTypes.StatId.XP_GAIN), 0.1) if build_manager != null else 1.0
	var gained_xp: int = maxi(1, int(round(float(amount) * xp_mult)))
	_xp += gained_xp
	sfx.play_xp_pickup()
	controls.set_xp(_level, _xp, _xp_to_next)
	if not _level_up_paused and not _shrine_modal_paused and _xp >= _xp_to_next:
		_try_trigger_level_up()


func _on_gold_collected(amount: int) -> void:
	if _game_over or amount <= 0:
		return
	var gold_mult: float = maxf(build_manager.stats.get_stat(BuildTypes.StatId.GOLD_GAIN), 0.1) if build_manager != null else 1.0
	var gained_gold: int = maxi(1, int(round(float(amount) * gold_mult)))
	run_gold += gained_gold
	sfx.play_gold_pickup()
	controls.set_gold(run_gold)


func _sync_build_to_world() -> void:
	if build_manager == null:
		return
	build_manager.sync_stats()
	if player != null:
		player.sync_from_stats_cache(build_manager.stats)
	if enemy_pool != null:
		var build_diff: float = build_manager.stats.get_stat(BuildTypes.StatId.DIFFICULTY)
		var diff_delta: float = build_diff - _synced_build_difficulty
		if absf(diff_delta) > 0.0001:
			enemy_pool.stage_difficulty += diff_delta
			_synced_build_difficulty = build_diff
	if controls != null:
		controls.set_build_slots(build_manager.get_hud_slots_snapshot())
		controls.set_items_strip(build_manager.get_owned_items_snapshot())


func _format_stat_reward_label(reward: Dictionary) -> String:
	var sid: int = int(reward.get("stat_id", 0))
	var val: float = float(reward.get("value", 0.0))
	var mod_type: int = int(reward.get("mod_type", -1))
	var rname: String = str(reward.get("rarity_name", ""))
	var sname: String = BuildTypes.get_stat_name(sid)
	var vstr: String = ""
	if BuildTypes.is_integer_stat(sid) or (mod_type == BuildTypes.ModType.FLAT and (sid == BuildTypes.StatId.MAX_HP or sid == BuildTypes.StatId.HP_REGEN or sid == BuildTypes.StatId.SHIELD or sid == BuildTypes.StatId.THORNS)):
		vstr = "+%d %s" % [int(round(val)), sname]
	else:
		vstr = "+%d%% %s" % [int(round(val * 100.0)), sname]
	return "%s %s" % [rname, vstr] if rname != "" else vstr


func _on_ui_sfx_requested(kind: StringName, param: int) -> void:
	if sfx == null:
		return
	if kind == &"rarity":
		sfx.play_rarity_chime(param)
	elif kind == &"click":
		sfx.play_ui_click()
	else:
		sfx.play_ui_action(kind)


func _sync_modal_muffle() -> void:
	if sfx == null:
		return
	var muffled: bool = _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or _inspect_paused or _meta_hub_paused
	if not muffled and controls != null:
		muffled = controls.is_settings_open() or controls.is_card_modal_open() or controls.is_inspect_open() or controls.is_meta_hub_open()
	sfx.set_modal_muffled(muffled)


func _sync_gameplay_music_state() -> void:
	if sfx == null:
		return
	if _meta_hub_paused:
		sfx.set_music_state(SfxSynth.MusicState.HUB)
		sfx.set_swarm_intensity(false)
		_last_swarm_active = false
		return
	var dir: SpawnDirector = enemy_pool.get_spawn_director() if enemy_pool != null else null
	var swarm_now: bool = dir != null and dir.is_swarm_event_active()
	if dir != null and dir.in_final_swarm:
		sfx.set_music_state(SfxSynth.MusicState.OVERTIME)
		_last_overtime_active = true
		sfx.set_swarm_intensity(false)
		_last_swarm_active = false
	elif elder_bark_boss != null and elder_bark_boss.is_any_alive():
		sfx.set_music_state(SfxSynth.MusicState.BOSS)
		sfx.set_swarm_intensity(swarm_now)
		_last_swarm_active = swarm_now
	else:
		sfx.set_music_state(SfxSynth.MusicState.STAGE1)
		sfx.set_swarm_intensity(swarm_now)
		_last_swarm_active = swarm_now


func _on_shrine_completed(_shrine_index: int, world_pos: Vector3) -> void:
	if _game_over or build_manager == null:
		return
	_run_shrines_activated += 1
	sfx.play_shrine_complete()
	vfx_pool.spawn_ring(world_pos, 10, 0.9, 5.2, 1.32)
	vfx_pool.spawn_shockwave(world_pos, 5.8, Color(0.28, 0.94, 1.0), 0.42)
	vfx_pool.spawn_death_burst(world_pos, Color(0.36, 0.96, 1.0), 8, 1.15)
	player.add_screen_shake(0.26, 0.16)
	var choices: Array[Dictionary] = build_manager.roll_shrine_offers()
	if choices.is_empty():
		return
	_current_shrine_offers = choices
	_active_modal_kind = "shrine"
	_shrine_modal_paused = true
	_hitstop_timer = 0.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.show_shrine_buff_modal(choices)
	_sync_modal_muffle()


func _clear_modal_pause_state() -> void:
	_active_modal_kind = ""
	_active_vendor_idx = -1
	_active_microwave_idx = -1
	_active_vendor_offers.clear()
	_active_microwave_items.clear()
	_current_shrine_offers.clear()
	_shrine_modal_paused = false
	_level_up_paused = false
	_inspect_paused = false
	_sync_modal_muffle()


func _on_settings_closed() -> void:
	if not _game_over and not _stage_clear_paused and not _meta_hub_paused:
		if controls != null and not controls.is_card_modal_open() and not controls.is_inspect_open():
			_clear_modal_pause_state()
			player.set_physics_process(true)
			damage_numbers.paused = false
	_sync_modal_muffle()
	enemy_pool.on_resume_from_pause()


func _resume_after_modal() -> void:
	_clear_modal_pause_state()
	if not _game_over and not _stage_clear_paused and not _meta_hub_paused and _xp >= _xp_to_next:
		_try_trigger_level_up()
		if _level_up_paused:
			return
	controls.hide_shrine_buff_modal()
	if not _game_over and not _stage_clear_paused and not _meta_hub_paused:
		player.set_physics_process(true)
		enemy_pool.on_resume_from_pause()
		damage_numbers.paused = false


func _on_shrine_buff_selected(buff_id: String) -> void:
	if _game_over:
		return
	var chosen: Dictionary = {}
	for offer: Dictionary in _current_shrine_offers:
		if str(offer.get("id", "")) == buff_id:
			chosen = offer
			break
	if not chosen.is_empty():
		build_manager.apply_offer(chosen)
		if _active_modal_kind == "moai":
			controls.show_toast(_format_toast_reward("MOAI", chosen), chosen.get("rarity_color", MapObjectives.EXTRA_COLOR_MOAI), 2.8)
	_current_shrine_offers.clear()
	_sync_build_to_world()
	_resume_after_modal()


func _format_toast_reward(prefix: String, offer: Dictionary) -> String:
	var kind: String = str(offer.get("kind", offer.get("category", "")))
	if kind == "item" or offer.has("item_id"):
		var rarity: int = int(offer.get("rarity", BuildTypes.Rarity.COMMON))
		var rname: String = str(offer.get("rarity_name", BuildTypes.get_rarity_name(rarity)))
		var item_name: String = str(offer.get("title", ""))
		if item_name.is_empty():
			item_name = str(offer.get("display_name", "Item"))
		var count: int = int(offer.get("next_count", 1))
		return "%s! [%s] %s (x%d)" % [prefix, rname, item_name, count]
	return "%s: %s" % [prefix, _format_stat_reward_label(offer)]


func _on_chest_opened(_chest_index: int, world_pos: Vector3, cost_paid: int) -> void:
	if _game_over or build_manager == null:
		return
	_run_chests_opened += 1
	var was_key_free: bool = cost_paid == 0
	run_gold = maxi(run_gold - cost_paid, 0)
	controls.set_gold(run_gold)
	controls.set_next_chest_cost(map_objectives.get_current_chest_cost())
	if not was_key_free:
		build_manager.record_chest_opened()
	sfx.play_chest_open()
	vfx_pool.spawn_ring(world_pos, 9, 0.65, 4.4, 1.15)
	vfx_pool.spawn_shockwave(world_pos, 4.8, Color(1.0, 0.86, 0.24), 0.36)
	vfx_pool.spawn_death_burst(world_pos, Color(1.0, 0.88, 0.28), 8, 1.10)
	player.add_screen_shake(0.20, 0.12)
	var reward: Dictionary = build_manager.roll_chest_reward()
	if not reward.is_empty():
		build_manager.apply_offer(reward)
		_sync_build_to_world()
		var prefix: String = "KEY! FREE CHEST!" if was_key_free else "CHEST!"
		var reward_label: String
		if str(reward.get("kind", "")) == "item":
			var r_name: String = str(reward.get("rarity_name", BuildTypes.get_rarity_name(int(reward.get("rarity", 0)))))
			var i_name: String = str(reward.get("display_name", reward.get("title", "Item")))
			var next_cnt: int = int(reward.get("next_count", 1))
			reward_label = "[%s] %s (x%d)" % [r_name, i_name, next_cnt]
		else:
			reward_label = _format_stat_reward_label(reward)
		var msg: String = "%s %s" % [prefix, reward_label]
		controls.show_toast(msg, reward.get("rarity_color", Color(1.0, 0.86, 0.28)))


func _grant_free_chest_rewards(count: int, world_pos: Vector3, toast_prefix: String) -> void:
	if count <= 0 or build_manager == null:
		return
	if sfx != null:
		sfx.play_chest_open()
	if vfx_pool != null:
		vfx_pool.spawn_ring(world_pos, 9, 0.85, 5.4, 1.28)
	var labels: PackedStringArray = PackedStringArray()
	var last_col := Color(1.0, 0.86, 0.28)
	for _i: int in range(count):
		var reward: Dictionary = build_manager.roll_chest_reward()
		if reward.is_empty():
			continue
		build_manager.apply_offer(reward)
		if str(reward.get("kind", "")) == "item":
			var r_name: String = str(reward.get("rarity_name", BuildTypes.get_rarity_name(int(reward.get("rarity", 0)))))
			var i_name: String = str(reward.get("display_name", reward.get("title", "Item")))
			var next_cnt: int = int(reward.get("next_count", 1))
			labels.append("[%s] %s (x%d)" % [r_name, i_name, next_cnt])
		else:
			labels.append(_format_stat_reward_label(reward))
		last_col = reward.get("rarity_color", last_col) as Color
	_sync_build_to_world()
	if controls != null:
		var suffix: String = "  " + " • ".join(labels) if not labels.is_empty() else ""
		controls.show_toast("%s%s" % [toast_prefix, suffix], last_col, 3.8)


func _on_interact_pressed() -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or _inspect_paused or player == null or map_objectives == null:
		return
	map_objectives.trigger_active_interact(player.global_position)


func _on_greed_shrine_activated(world_pos: Vector3) -> void:
	if _game_over:
		return
	_run_shrines_activated += 1
	enemy_pool.get_spawn_director().add_difficulty(0.05)
	var gold_gain: int = maxi(1, roundi(float(map_objectives.get_current_chest_cost()) * 0.10))
	run_gold += gold_gain
	controls.set_gold(run_gold)
	sfx.play_gold_pickup()
	vfx_pool.spawn_ring(world_pos, 8, 0.75, 4.6, 1.15)
	controls.show_toast("GREED! +5%% DIFFICULTY  +%dG" % gold_gain, MapObjectives.EXTRA_COLOR_GREED, 2.8)


func _on_moai_shrine_activated(world_pos: Vector3) -> void:
	if _game_over or build_manager == null:
		return
	_run_shrines_activated += 1
	var choices: Array[Dictionary] = build_manager.roll_moai_offers()
	if choices.is_empty():
		return
	var is_golden: bool = bool(choices[0].get("is_golden_moai", false))
	sfx.play_shrine_complete()
	vfx_pool.spawn_ring(world_pos, 10, 0.9, 5.2, 1.28)
	_current_shrine_offers = choices
	_active_modal_kind = "moai"
	_shrine_modal_paused = true
	_hitstop_timer = 0.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.show_moai_modal(choices, _get_level_up_action_costs(), is_golden)
	_sync_modal_muffle()


func _on_shady_guy_activated(vendor_idx: int, vendor_rarity: int, _world_pos: Vector3) -> void:
	if _game_over or build_manager == null or map_objectives == null:
		return
	var st: Dictionary = map_objectives.get_vendor_state(vendor_idx)
	var offers: Array[Dictionary] = []
	var existing: Array = st.get("offers", [])
	if existing.is_empty():
		offers = build_manager.roll_shady_guy_offers(vendor_rarity)
		var base_price: int = map_objectives.get_shady_guy_price(vendor_rarity)
		for o: Dictionary in offers:
			o["price_gold"] = base_price
			o["sold"] = false
		map_objectives.set_vendor_offers(vendor_idx, offers)
	else:
		for o_var: Variant in existing:
			offers.append(o_var as Dictionary)
	if offers.is_empty():
		return
	_active_vendor_idx = vendor_idx
	_active_vendor_rarity = vendor_rarity
	_active_vendor_offers = offers
	_active_modal_kind = "shady_guy"
	_shrine_modal_paused = true
	_hitstop_timer = 0.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.show_shady_guy_modal(offers, vendor_rarity)
	_sync_modal_muffle()


func _on_vendor_item_selected(card_idx: int) -> void:
	if _game_over or _active_modal_kind != "shady_guy" or card_idx < 0 or card_idx >= _active_vendor_offers.size():
		return
	var offer: Dictionary = _active_vendor_offers[card_idx]
	if bool(offer.get("sold", false)):
		return
	var price: int = int(offer.get("price_gold", 0))
	if run_gold < price:
		return
	run_gold -= price
	controls.set_gold(run_gold)
	offer["sold"] = true
	map_objectives.mark_vendor_card_sold(_active_vendor_idx, card_idx)
	build_manager.apply_offer(offer)
	_sync_build_to_world()
	sfx.play_chest_open()
	controls.show_toast(_format_toast_reward("BOUGHT", offer), offer.get("rarity_color", MapObjectives.EXTRA_COLOR_SHADY), 2.4)
	var any_left: bool = false
	for o: Dictionary in _active_vendor_offers:
		if not bool(o.get("sold", false)):
			any_left = true
			break
	if any_left:
		controls.show_shady_guy_modal(_active_vendor_offers, _active_vendor_rarity)
	else:
		_resume_after_modal()


func _on_magnet_shrine_activated(world_pos: Vector3) -> void:
	if _game_over or pickup_pool == null:
		return
	_run_shrines_activated += 1
	_run_magnet_shrines += 1
	var latched: int = pickup_pool.magnet_all_gems()
	sfx.play_shrine_complete()
	vfx_pool.spawn_ring(world_pos, 12, 1.0, 9.0, 1.35)
	controls.show_toast("SHRINE OF SUCC! %d GEMS MAGNETIZED" % latched, MapObjectives.EXTRA_COLOR_MAGNET, 2.8)


func _on_challenge_shrine_activated(world_pos: Vector3) -> void:
	if _game_over or enemy_pool == null:
		return
	_run_shrines_activated += 1
	sfx.play_shrine_complete()
	vfx_pool.spawn_ring(world_pos, 10, 0.9, 6.2, 1.3)
	var base_hp: float = enemy_pool.get_scaled_enemy_hp()
	var spawned_n: int = 0
	for k: int in range(5):
		var ang: float = TAU * float(k) / 5.0
		var sx: float = world_pos.x + cos(ang) * 5.2
		var sz: float = world_pos.z + sin(ang) * 5.2
		var is_elite: bool = (k == 0)
		var arch: int = EnemyPool.ARCH_BRUTE if is_elite else EnemyPool.ARCH_SWARMER
		var ch_hp: float = base_hp * (15.0 if is_elite else 7.0)
		var idx: int = enemy_pool.spawn_at(sx, sz, arch, EnemyPool.SUBTYPE_NORMAL, -1, "golem" if is_elite else "goblin", ch_hp, false)
		if idx >= 0:
			enemy_pool.e_flags[idx] = (enemy_pool.e_flags[idx] & 15) | (EnemyPool.ELITE_CURSED << 4)
			enemy_pool.e_rim_pulse[idx] = 1.0
			enemy_pool.e_scale[idx] *= 1.18
			_challenge_squad_uids.append(enemy_pool.enemy_uid[idx])
			spawned_n += 1
	controls.show_toast("CHALLENGE! DEFEAT %d SQUAD FOR FREE CHEST" % spawned_n, MapObjectives.EXTRA_COLOR_CHALLENGE, 3.2)


func _check_challenge_squad() -> void:
	if _challenge_squad_uids.is_empty() or enemy_pool == null:
		return
	var alive_n: int = enemy_pool.active_count
	for i: int in range(_challenge_squad_uids.size() - 1, -1, -1):
		var uid: int = _challenge_squad_uids[i]
		var found: bool = false
		for e: int in range(alive_n):
			if enemy_pool.enemy_uid[e] == uid:
				found = true
				break
		if not found:
			_challenge_squad_uids.remove_at(i)
	if _challenge_squad_uids.is_empty():
		_grant_free_chest_rewards(1, player.global_position, "CHALLENGE CLEARED! FREE CHEST!")


func _on_microwave_activated(microwave_idx: int, rarity: int, uses_left: int, _world_pos: Vector3) -> void:
	if _game_over or build_manager == null or map_objectives == null or uses_left <= 0:
		return
	var chest_cost: int = map_objectives.get_current_chest_cost()
	var owned: Array[Dictionary] = build_manager.get_owned_items_snapshot()
	var same_rar: Array[Dictionary] = []
	var total_copies: int = 0
	for it: Dictionary in owned:
		if int(it.get("rarity", -1)) == rarity:
			same_rar.append(it)
			total_copies += int(it.get("count", 0))
	var rname: String = BuildTypes.get_rarity_name(rarity)
	if total_copies < 2:
		controls.show_toast("MICROWAVE (%s): NEED 2+ %s ITEMS" % [rname.to_upper(), rname.to_upper()], MapObjectives.EXTRA_COLOR_MICROWAVE, 2.6)
		return
	var cards: Array[Dictionary] = []
	for i: int in range(mini(same_rar.size(), 3)):
		var it: Dictionary = same_rar[i]
		var item_name: String = str(it.get("display_name", "Item"))
		var cur_cnt: int = int(it.get("count", 1))
		var rcol: Color = it.get("rarity_color", MapObjectives.EXTRA_COLOR_MICROWAVE)
		cards.append({
			"id": str(it.get("item_key", "")),
			"item_key": str(it.get("item_key", "")),
			"item_id": int(it.get("id", -1)),
			"kind": "item",
			"title": item_name,
			"display_name": item_name,
			"subtitle": "x%d → x%d" % [cur_cnt, cur_cnt + 1],
			"description": "Duplicate +1 copy (trades 1 random other same-rarity item)",
			"rarity": rarity,
			"rarity_name": rname,
			"rarity_color": rcol,
			"accent_color": rcol,
			"badge_text": "DUPLICATE  x%d → x%d" % [cur_cnt, cur_cnt + 1],
			"next_count": cur_cnt + 1,
			"price_gold": chest_cost,
			"sold": false,
		})
	_active_microwave_idx = microwave_idx
	_active_microwave_rarity = rarity
	_active_microwave_items = cards
	_active_modal_kind = "microwave"
	_shrine_modal_paused = true
	_hitstop_timer = 0.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.show_microwave_modal(cards, chest_cost, uses_left, rname)
	_sync_modal_muffle()


func _on_microwave_item_selected(card_idx: int) -> void:
	if _game_over or _active_modal_kind != "microwave" or card_idx < 0 or card_idx >= _active_microwave_items.size():
		return
	var chest_cost: int = map_objectives.get_current_chest_cost()
	if run_gold < chest_cost:
		return
	var target_id: int = int(_active_microwave_items[card_idx].get("item_id", -1))
	if target_id < 0:
		return
	var sacrifice_pool: Array[int] = []
	for it: Dictionary in build_manager.get_owned_items_snapshot():
		if int(it.get("rarity", -1)) != _active_microwave_rarity:
			continue
		var iid: int = int(it.get("id", -1))
		var cnt: int = int(it.get("count", 0))
		if iid != target_id and cnt > 0:
			sacrifice_pool.append(iid)
	var sacrifice_id: int = target_id
	if not sacrifice_pool.is_empty():
		sacrifice_id = sacrifice_pool[_pot_rng.randi_range(0, sacrifice_pool.size() - 1)]
	run_gold -= chest_cost
	controls.set_gold(run_gold)
	build_manager.remove_item(sacrifice_id, 1)
	build_manager.add_item(target_id, 1)
	_sync_build_to_world()
	var uses_left: int = map_objectives.consume_microwave_use(_active_microwave_idx)
	sfx.play_chest_open()
	controls.show_toast("MICROWAVED! (%d uses left)" % uses_left, MapObjectives.EXTRA_COLOR_MICROWAVE, 2.4)
	_resume_after_modal()


func _on_modal_closed() -> void:
	if _shrine_modal_paused or _level_up_paused or _active_modal_kind != "":
		_resume_after_modal()


func _on_inspect_opened() -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or _meta_hub_paused or build_manager == null or player == null:
		return
	_inspect_paused = true
	if sfx != null:
		sfx.play_ui_click()
	_sync_modal_muffle()
	player.set_physics_process(false)
	damage_numbers.paused = true
	var raw_armor: float = maxf(build_manager.stats.get_stat(BuildTypes.StatId.ARMOR), 0.0)
	var raw_evade: float = maxf(build_manager.stats.get_stat(BuildTypes.StatId.EVASION), 0.0)
	var armor_dr_pct: float = (raw_armor / (raw_armor + 0.75)) * 99.9
	var evasion_pct: float = (raw_evade / (raw_evade + 1.0)) * 99.9
	var slots: Dictionary = build_manager.get_hud_slots_snapshot()
	var snap: Dictionary = {
		"weapons": slots.get("weapons", []),
		"tomes": slots.get("tomes", []),
		"items": build_manager.get_owned_items_snapshot(),
		"stats": {
			"damage_pct": build_manager.stats.get_stat(BuildTypes.StatId.DAMAGE) * 100.0,
			"atk_spd_pct": build_manager.stats.get_stat(BuildTypes.StatId.ATTACK_SPEED) * 100.0,
			"crit_pct": build_manager.stats.get_stat(BuildTypes.StatId.CRIT_CHANCE) * 100.0,
			"armor_dr_pct": armor_dr_pct,
			"evasion_pct": evasion_pct,
			"luck_pct": build_manager.stats.get_luck_pct(),
			"move_spd_pct": build_manager.stats.get_stat(BuildTypes.StatId.MOVE_SPEED) * 100.0,
		},
	}
	controls.open_build_inspect(snap)


func _on_inspect_closed() -> void:
	if not _inspect_paused:
		return
	_inspect_paused = false
	_sync_modal_muffle()
	if not _game_over and not _level_up_paused and not _shrine_modal_paused and not _stage_clear_paused and not _meta_hub_paused:
		player.set_physics_process(true)
		enemy_pool.on_resume_from_pause()
		damage_numbers.paused = false


func _on_boss_portal_discovered(_portal_pos: Vector3) -> void:
	if controls != null:
		controls.show_event_banner("BOSS PORTAL DISCOVERED!", Color(1.0, 0.30, 0.26), 3.6)


func _on_boss_summon_requested(portal_pos: Vector3) -> void:
	if elder_bark_boss == null:
		return
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	var boss_count: int = 1 + dir.boss_curses
	elder_bark_boss.spawn_bosses(portal_pos, boss_count, dir)
	if sfx != null:
		sfx.set_music_state(SfxSynth.MusicState.BOSS)
	if player != null:
		player.add_screen_shake(0.35, 0.22)
	if controls != null:
		controls.set_interact_prompt(false)
		var banner_txt: String = "ELDER BARK AWAKENS!" if boss_count == 1 else "ELDER BARK x%d AWAKEN!" % boss_count
		controls.show_event_banner(banner_txt, Color(1.0, 0.20, 0.24), 4.0)


func _on_boss_curse_activated(pos: Vector3) -> void:
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	dir.add_boss_curse(1)
	if player != null:
		player.add_screen_shake(0.28, 0.16)
	_grant_free_chest_rewards(3, pos, "CURSE SHRINE (+3 CHESTS)!")
	if controls != null:
		controls.set_interact_prompt(false)
		controls.show_event_banner("BOSS CURSED (+1 BOSS / +3 FREE CHESTS)", Color(1.0, 0.24, 0.28), 3.6)


func _on_all_bosses_defeated() -> void:
	_run_bosses_killed += 1
	if map_objectives != null:
		map_objectives.open_extraction_portal()
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	_boss_curses_cleared = dir.boss_curses
	dir.start_final_swarm_grace(10.0)
	_grant_free_chest_rewards(1, player.global_position, "BOSS CHEST!")
	_trigger_micro_hitstop(0.048, false)
	if controls != null:
		controls.show_event_banner("ELDER BARK DEFEATED! EXTRACT — SWARM IN 10s", Color(0.30, 0.98, 0.88), 4.5)
	call_deferred("_grant_miniboss_free_upgrade")


func _on_stage_extract_requested() -> void:
	if _game_over or _stage_clear_paused:
		return
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	_boss_curses_cleared = dir.boss_curses
	_stage_clear_paused = true
	_hitstop_timer = 0.0
	_micro_hitstop_token += 1
	Engine.time_scale = 1.0
	if sfx != null:
		sfx.play_stage_clear()
	_sync_modal_muffle()
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.set_interact_prompt(false)
	var meta_res: Dictionary = _commit_run_meta_once(true)
	controls.show_stage_clear({
		"time_sec": _run_time,
		"level": _level,
		"kills": _kills,
		"gold": run_gold,
		"boss_curses": _boss_curses_cleared,
		"meta_summary": meta_res,
	})


func _on_continue_overtime_pressed() -> void:
	if not _stage_clear_paused:
		return
	_stage_clear_paused = false
	controls.hide_stage_clear()
	_sync_gameplay_music_state()
	_sync_modal_muffle()
	player.set_physics_process(true)
	enemy_pool.on_resume_from_pause()
	damage_numbers.paused = false
	if enemy_pool.get_spawn_director().in_final_swarm:
		controls.show_event_banner("OVERTIME — FINAL SWARM!", Color(1.0, 0.22, 0.22), 3.6)
	else:
		controls.show_toast("OVERTIME RESUMED", Color(0.32, 0.98, 0.88), 2.4)


func _get_level_up_action_costs() -> Dictionary:
	return {
		"refresh_cost": build_manager.get_refresh_cost(),
		"banish_cost": build_manager.get_banish_cost(),
		"skip_cost": build_manager.get_skip_cost(),
		"gold": run_gold,
	}


func _try_trigger_level_up() -> void:
	while _xp >= _xp_to_next:
		_xp -= _xp_to_next
		_level += 1
		_xp_to_next = UpgradeConfig.xp_for_level(_level)
		build_manager.set_player_level(_level)
		player.on_level_up(_level)
		var choices: Array[Dictionary] = build_manager.roll_level_up_offers(player.get_recent_hp_loss_frac())
		if choices.is_empty():
			sfx.play_level_up()
			controls.set_xp(_level, _xp, _xp_to_next)
			continue

		_current_level_up_offers = choices
		_level_up_paused = true
		_hitstop_timer = 0.0
		_micro_hitstop_token += 1
		Engine.time_scale = 1.0
		player.set_physics_process(false)
		damage_numbers.paused = true
		controls.reset_touch_state()
		controls.set_xp(_level, _xp, _xp_to_next)
		sfx.play_level_up()
		controls.show_level_up(choices, _get_level_up_action_costs())
		_sync_modal_muffle()
		return


func _resume_after_level_up() -> void:
	if not _game_over and not _stage_clear_paused and not _meta_hub_paused and _xp >= _xp_to_next:
		_try_trigger_level_up()
		if _level_up_paused:
			return
	_clear_modal_pause_state()
	controls.hide_level_up()
	controls.set_xp(_level, _xp, _xp_to_next)
	if not _game_over and not _stage_clear_paused and not _meta_hub_paused:
		player.set_physics_process(true)
		enemy_pool.on_resume_from_pause()
		damage_numbers.paused = false


func _on_upgrade_selected(upgrade_id: String) -> void:
	if _game_over:
		return
	var chosen: Dictionary = {}
	for offer: Dictionary in _current_level_up_offers:
		if str(offer.get("id", "")) == upgrade_id:
			chosen = offer
			break
	if not chosen.is_empty():
		if bool(chosen.get("is_ascension", false)):
			_run_ascensions += 1
		build_manager.apply_offer(chosen)
	_current_level_up_offers.clear()
	_sync_build_to_world()
	_resume_after_level_up()


func _on_level_up_refresh_pressed() -> void:
	if _game_over:
		return
	if _shrine_modal_paused and _active_modal_kind == "moai":
		var m_cost: int = build_manager.get_refresh_cost() if build_manager != null else 0
		if run_gold < m_cost:
			return
		run_gold = maxi(run_gold - m_cost, 0)
		controls.set_gold(run_gold)
		_current_shrine_offers = build_manager.roll_moai_offers()
		controls.redeal_level_up_cards(_current_shrine_offers, _get_level_up_action_costs())
		return
	if not _level_up_paused:
		return
	var res: Dictionary = build_manager.refresh_offers(run_gold, player.get_recent_hp_loss_frac())
	if not bool(res.get("ok", false)):
		return
	run_gold = maxi(run_gold - int(res.get("cost", 0)), 0)
	controls.set_gold(run_gold)
	_current_level_up_offers = res.get("offers", [])
	controls.redeal_level_up_cards(_current_level_up_offers, _get_level_up_action_costs())


func _on_level_up_banish_selected(card_idx: int) -> void:
	if _game_over or not _level_up_paused:
		return
	var res: Dictionary = build_manager.banish_offer_at(card_idx, run_gold)
	if not bool(res.get("ok", false)):
		return
	run_gold = maxi(run_gold - int(res.get("cost", 0)), 0)
	controls.set_gold(run_gold)
	_current_level_up_offers = res.get("offers", [])
	controls.redeal_level_up_cards(_current_level_up_offers, _get_level_up_action_costs())


func _on_level_up_skip_pressed() -> void:
	if _game_over:
		return
	if _shrine_modal_paused and _active_modal_kind == "moai":
		var s_cost: int = build_manager.get_skip_cost() if build_manager != null else 0
		if run_gold < s_cost:
			return
		run_gold = maxi(run_gold - s_cost, 0)
		controls.set_gold(run_gold)
		player.heal_hp(player.max_hp * 0.12, true)
		_current_shrine_offers.clear()
		controls.show_toast("SKIPPED MOAI! +12% HP", Color(0.38, 0.94, 0.56), 2.0)
		_resume_after_modal()
		return
	if not _level_up_paused:
		return
	var res: Dictionary = build_manager.skip_level_up(run_gold)
	if not bool(res.get("ok", false)):
		return
	var cost: int = int(res.get("cost", 0))
	var bonus_gold: int = int(res.get("bonus_gold", 0))
	var heal_frac: float = float(res.get("heal_frac", 0.12))
	run_gold = maxi(run_gold - cost, 0) + bonus_gold
	controls.set_gold(run_gold)
	player.heal_hp(player.max_hp * heal_frac, true)
	_current_level_up_offers.clear()
	controls.show_toast("SKIPPED! +%d%% HP  +%dG" % [int(round(heal_frac * 100.0)), bonus_gold], Color(0.38, 0.94, 0.56), 2.0)
	_resume_after_level_up()


func _apply_hero_and_challenge_to_run() -> void:
	if build_manager != null and player != null:
		var hero: Dictionary = build_manager.get_selected_hero()
		var accent: Color = hero.get("accent_color", Color.WHITE) as Color
		player.set_hero_accent(accent)
		player.set_flex_enabled(build_manager.get_selected_hero_id() == &"megachad")
	if enemy_pool != null and meta_progression != null:
		var want_chal_diff: float = meta_progression.get_challenge_difficulty_bonus()
		var diff_delta: float = want_chal_diff - _synced_challenge_difficulty
		if absf(diff_delta) > 0.0001:
			enemy_pool.stage_difficulty += diff_delta
			_synced_challenge_difficulty = want_chal_diff


func _on_player_flex_block(pos: Vector3) -> void:
	if enemy_pool == null:
		return
	var stunned: int = enemy_pool.apply_radial_stun(pos, HeroCatalog.MEGACHAD_FLEX_RADIUS, HeroCatalog.MEGACHAD_FLEX_STUN_DURATION)
	if vfx_pool != null:
		vfx_pool.spawn_ring(pos, 10, 0.8, HeroCatalog.MEGACHAD_FLEX_RADIUS, 0.55)
	if sfx != null and sfx.has_method("play_shrine_complete"):
		sfx.call("play_shrine_complete")
	if controls != null:
		controls.show_toast("FLEX! BLOCKED + STUN %d" % stunned, Color(1.0, 0.84, 0.28), 1.3)


func _on_meta_hub_requested() -> void:
	var can_close: bool = (not _game_over) and (not _stage_clear_paused) and (not _is_initial_pre_run)
	_meta_hub_paused = true
	_hitstop_timer = 0.0
	_micro_hitstop_token += 1
	Engine.time_scale = 1.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.open_meta_hub(false, can_close)
	if sfx != null:
		sfx.play_ui_click()
		sfx.set_music_state(SfxSynth.MusicState.HUB)
		sfx.set_swarm_intensity(false)
		_last_swarm_active = false
	_sync_modal_muffle()


func _on_meta_hub_closed() -> void:
	if not _meta_hub_paused:
		return
	_meta_hub_paused = false
	_sync_gameplay_music_state()
	_sync_modal_muffle()
	if _game_over or _stage_clear_paused or _level_up_paused or _shrine_modal_paused or _inspect_paused:
		return
	player.set_physics_process(true)
	enemy_pool.on_resume_from_pause()
	damage_numbers.paused = false


func _on_play_run_requested() -> void:
	if _is_initial_pre_run:
		_is_initial_pre_run = false
		_meta_hub_paused = false
		_meta_committed_for_run = false
		_last_meta_summary = {}
		_last_swarm_active = false
		_last_overtime_active = false
		_synced_challenge_difficulty = 0.0
		_synced_build_difficulty = 0.0
		_run_silver_pots = 0
		_run_shrines_activated = 0
		_run_chests_opened = 0
		_run_magnet_shrines = 0
		_run_bosses_killed = 0
		_run_ascensions = 0
		_run_max_speed = 0.0
		if enemy_pool != null:
			enemy_pool.stage_difficulty = enemy_pool.get_spawn_director().difficulty
			enemy_pool.run_skeleton_kills = 0
			enemy_pool.run_poison_procs = 0
		if build_manager != null and meta_progression != null:
			build_manager.configure_meta(meta_progression)
			build_manager.reset_run()
		player.reset_player()
		_sync_build_to_world()
		_apply_hero_and_challenge_to_run()
		_pre_hit_hp = player.hp
		_pre_hit_shield = player.shield
		_pre_hit_overheal = player.overheal
		controls.close_meta_hub()
		controls.set_health(player.hp, player.max_hp)
		controls.set_overheal(player.get_overheal(), player.get_max_overheal())
		controls.set_shield(player.get_shield(), player.get_max_shield())
		controls.set_xp(_level, _xp, _xp_to_next)
		controls.set_run_timer(0.0)
		controls.set_gold(0)
		if weapon_pool != null:
			weapon_pool.sync_aura_visual(player.get_global_transform_interpolated().origin, 1.0)
		if sfx != null:
			sfx.set_music_state(SfxSynth.MusicState.STAGE1)
			sfx.set_swarm_intensity(false)
		_sync_modal_muffle()
		player.set_physics_process(true)
		enemy_pool.on_resume_from_pause()
		damage_numbers.paused = false
		return
	restart_game()


func _commit_run_meta_once(stage1_cleared: bool) -> Dictionary:
	if _meta_committed_for_run or meta_progression == null:
		return _last_meta_summary
	_meta_committed_for_run = true
	var max_wpn_lvl: int = 1
	if build_manager != null:
		for wid: StringName in build_manager.weapon_order:
			var st: Dictionary = build_manager.get_weapon_state(wid)
			max_wpn_lvl = maxi(max_wpn_lvl, int(st.get("level", 1)))
	var dmg_tome_lvl: int = build_manager.get_tome_level(&"damage") if build_manager != null else 0
	var skel_kills: int = enemy_pool.run_skeleton_kills if enemy_pool != null else 0
	var poison_procs: int = enemy_pool.run_poison_procs if enemy_pool != null else 0
	var summary: Dictionary = {
		"stage1_cleared": stage1_cleared,
		"stage1_clear_time": _run_time if stage1_cleared else 0.0,
		"survival_sec": _run_time,
		"kills": _kills,
		"skeleton_kills": skel_kills,
		"poison_procs": poison_procs,
		"magnet_shrines": _run_magnet_shrines,
		"shrines_activated": _run_shrines_activated,
		"chests_opened": _run_chests_opened,
		"bosses_killed": _run_bosses_killed,
		"player_level": _level,
		"damage_tome_level": dmg_tome_lvl,
		"max_weapon_level": max_wpn_lvl,
		"ascensions": _run_ascensions,
		"gold_earned": run_gold,
		"silver_bonus": _run_silver_pots,
		"max_speed_reached": _run_max_speed,
		"challenge_mode": meta_progression.challenge_mode,
	}
	_last_meta_summary = meta_progression.record_run_summary(summary)
	return _last_meta_summary


func restart_game() -> void:
	_kills = 0
	_run_time = 0.0
	run_gold = 0
	_level = 1
	_xp = 0
	_xp_to_next = UpgradeConfig.xp_for_level(1)
	_synced_build_difficulty = 0.0
	_synced_challenge_difficulty = 0.0
	_pre_weapon_enemy_count = 0
	_current_level_up_offers.clear()
	_current_shrine_offers.clear()
	_active_vendor_offers.clear()
	_active_microwave_items.clear()
	_challenge_squad_uids.clear()
	_active_modal_kind = ""
	_active_vendor_idx = -1
	_active_microwave_idx = -1
	_inspect_paused = false
	_meta_hub_paused = false
	_is_initial_pre_run = false
	_meta_committed_for_run = false
	_last_meta_summary = {}
	_run_silver_pots = 0
	_run_shrines_activated = 0
	_run_chests_opened = 0
	_run_magnet_shrines = 0
	_run_bosses_killed = 0
	_run_ascensions = 0
	_run_max_speed = 0.0
	_wax_rail_timer = 0.0
	_phantom_buff_timer = 0.0
	_game_over = false
	_stage_clear_paused = false
	_level_up_paused = false
	_shrine_modal_paused = false
	_boss_curses_cleared = 0
	_hitstop_timer = 0.0
	_hitstop_cooldown = 0.0
	_burst_cooldown = 0.0
	_pity_heart_dropped = false
	_rear_warning_cooldown = 0.0
	_micro_hitstop_token += 1
	Engine.time_scale = 1.0

	# 1. Halt & reset gameplay pools, bosses, director, VFX, numbers, and HUD overlays.
	player.set_physics_process(false)
	enemy_pool.reset_pool(true)
	if enemy_hazard_pool != null:
		enemy_hazard_pool.reset_pool()
	if elder_bark_boss != null:
		elder_bark_boss.clear_bosses()
	enemy_pool.get_spawn_director().reset_for_stage(0, true)
	if meta_progression != null:
		meta_progression.load_from_disk()
	if build_manager != null:
		if meta_progression != null:
			build_manager.configure_meta(meta_progression)
		build_manager.reset_run()
		build_manager.get_item_bus().reset()
	if weapon_pool != null:
		weapon_pool.reset_pool()
	pickup_pool.reset_pool()
	vfx_pool.reset_pool()
	if map_objectives != null:
		map_objectives.reset_state()
	if sfx != null:
		sfx.reset_speed_audio()
		sfx.set_music_state(SfxSynth.MusicState.STAGE1)
		sfx.set_swarm_intensity(false)
	_last_swarm_active = false
	_last_overtime_active = false
	_sync_modal_muffle()
	if blob_shadow_layer != null:
		blob_shadow_layer.clear_dynamic_shadows()
		blob_shadow_layer.set_static_shadows([])
	damage_numbers.clear_all()
	damage_numbers.paused = false

	controls.close_meta_hub()
	controls.close_build_inspect()
	controls.hide_level_up()
	controls.hide_stage_clear()
	controls.hide_game_over()
	controls.hide_event_banner()
	controls.set_items_strip([])
	controls.set_interact_prompt(false)
	controls.set_miniboss_bar(false, "", 0.0, 1.0)
	controls.reset_speed_hud()

	# 2. Rebuild arena seed (frees chunk PhysicsServer3D bodies before shapes).
	var new_seed: int = int(Time.get_ticks_usec() & 0x7FFFFFFF)
	if new_seed == 0:
		new_seed = 1
	if arena != null:
		arena.rebuild_for_seed(new_seed)

	# 3. Teleport player cleanly onto rebuilt terrain and snap camera rig interpolation.
	player.reset_player()
	player.reset_physics_interpolation()
	_pre_hit_hp = player.hp
	_pre_hit_shield = player.shield
	_pre_hit_overheal = player.overheal
	_sync_build_to_world()
	_apply_hero_and_challenge_to_run()
	var cam_rig: VerticalCameraRig = player.get_camera_rig()
	if cam_rig != null:
		cam_rig.snap_after_teleport()
	player.set_physics_process(true)
	if weapon_pool != null:
		weapon_pool.sync_aura_visual(player.get_global_transform_interpolated().origin, 1.0)
	_objectives_spawn_pending = true

	controls.set_health(player.hp, player.max_hp)
	controls.set_overheal(player.get_overheal(), player.get_max_overheal())
	controls.set_shield(player.get_shield(), player.get_max_shield())
	controls.set_rear_threats(_rear_threat_angles, _rear_threat_urgencies, 0)
	controls.set_xp(_level, _xp, _xp_to_next)
	controls.set_hud_stats(0, 0)
	controls.set_run_timer(0.0)
	controls.set_gold(0)
	controls.set_next_chest_cost(map_objectives.get_current_chest_cost() if map_objectives != null else 30)
	controls.set_minimap_texture(MinimapBaker.bake_forest_texture(256))


func _feed_minimap_state(delta: float, speed_for_fx: float, paused_ui: bool) -> void:
	if controls == null or player == null:
		return
	var shrine_count: int = 0
	var chest_count: int = 0
	var portal_pos: Vector3 = Vector3.ZERO
	var portal_valid: bool = false
	var portal_active: bool = false
	var portal_state: int = MapObjectives.PortalState.HIDDEN
	if map_objectives != null:
		var s_positions: Array[Vector3] = map_objectives.get_shrine_positions()
		shrine_count = mini(s_positions.size(), _mm_shrine_pos.size())
		for i: int in range(shrine_count):
			var st: Dictionary = map_objectives.get_shrine_state(i)
			_mm_shrine_pos[i] = st.get("position", s_positions[i]) as Vector3
			_mm_shrine_done[i] = 1 if bool(st.get("completed", false)) else 0
		var c_positions: Array[Vector3] = map_objectives.get_chest_positions()
		chest_count = mini(c_positions.size(), _mm_chest_pos.size())
		for i: int in range(chest_count):
			var ct: Dictionary = map_objectives.get_chest_state(i)
			_mm_chest_pos[i] = ct.get("position", c_positions[i]) as Vector3
			_mm_chest_opened[i] = 1 if bool(ct.get("opened", false)) else 0
		portal_pos = map_objectives.get_boss_portal_position()
		portal_state = map_objectives.get_portal_state()
		portal_valid = map_objectives.is_boss_portal_discovered()
		portal_active = portal_state >= MapObjectives.PortalState.BOSS_ACTIVE

	var enemy_count: int = 0
	var enemy_positions: PackedVector3Array = _mm_empty_enemies
	var mb_active: bool = false
	var mb_pos: Vector3 = Vector3.ZERO

	# Elder Bark Stage Boss bar takes priority over timed Miniboss bar when active.
	if elder_bark_boss != null and elder_bark_boss.is_any_alive():
		var boss_info: Dictionary = elder_bark_boss.get_hud_info()
		if bool(boss_info.get("active", false)):
			mb_active = true
			mb_pos = boss_info.get("pos", Vector3.ZERO) as Vector3
			var alive_n: int = int(boss_info.get("alive_count", 1))
			var b_name: String = str(boss_info.get("name", ElderBarkBoss.BOSS_NAME))
			if alive_n > 1:
				b_name = "%s (x%d)" % [b_name, alive_n]
			controls.set_miniboss_bar(
				true,
				b_name,
				float(boss_info.get("hp", 0.0)),
				float(boss_info.get("max_hp", 1.0)),
				0.0,
				0.0
			)

	if enemy_pool != null:
		if not mb_active:
			var mb_info: Dictionary = enemy_pool.get_active_miniboss_info()
			mb_active = bool(mb_info.get("active", false))
			if mb_active:
				mb_pos = mb_info.get("pos", Vector3.ZERO) as Vector3
				controls.set_miniboss_bar(
					true,
					str(mb_info.get("name", "Miniboss")),
					float(mb_info.get("hp", 0.0)),
					float(mb_info.get("max_hp", 1.0)),
					float(mb_info.get("shield", 0.0)),
					float(mb_info.get("max_shield", 0.0))
				)
			else:
				controls.set_miniboss_bar(false, "", 0.0, 1.0)
		if not paused_ui:
			enemy_count = enemy_pool.get_active_count()
			enemy_positions = enemy_pool.get_active_positions_ref()
	elif not mb_active:
		controls.set_miniboss_bar(false, "", 0.0, 1.0)

	var aura_r: float = 0.0
	if build_manager != null and build_manager.has_weapon(&"aura"):
		aura_r = build_manager.get_weapon_effective_size(&"aura")

	var super_gem_count: int = 0
	if pickup_pool != null and not paused_ui:
		super_gem_count = pickup_pool.get_super_gem_positions(_mm_super_gem_pos)

	if not paused_ui and enemy_pool != null:
		var cam: Camera3D = player.get_camera()
		if cam != null:
			var cam_basis: Basis = cam.global_transform.basis
			var cam_fwd_xz := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z)
			var cam_right_xz := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z)
			var threat_count: int = enemy_pool.get_rear_threats(
				player.global_position,
				cam_fwd_xz,
				cam_right_xz,
				_rear_threat_angles,
				_rear_threat_urgencies
			)
			controls.set_rear_threats(_rear_threat_angles, _rear_threat_urgencies, threat_count)
			var has_urgent: bool = false
			for ti: int in range(threat_count):
				if _rear_threat_urgencies[ti] >= 0.8:
					has_urgent = true
					break
			if has_urgent and _rear_warning_cooldown <= 0.0 and sfx != null:
				sfx.play_rear_warning()
				_rear_warning_cooldown = 0.85
	else:
		controls.set_rear_threats(_rear_threat_angles, _rear_threat_urgencies, 0)

	controls.set_radar_frame_state(
		player.global_position,
		player.get_camera_yaw(),
		speed_for_fx,
		aura_r,
		enemy_positions,
		enemy_count,
		_mm_shrine_pos,
		_mm_shrine_done,
		shrine_count,
		_mm_chest_pos,
		_mm_chest_opened,
		chest_count,
		portal_pos,
		portal_valid,
		portal_active,
		delta,
		mb_pos,
		mb_active,
		_mm_super_gem_pos,
		super_gem_count,
		portal_state
	)
	if map_objectives != null:
		var extra_n: int = map_objectives.get_extra_pois(_mm_extra_pos, _mm_extra_kind)
		controls.set_extra_pois(_mm_extra_pos, _mm_extra_kind, extra_n)
