extends Node3D

var arena: ArenaBuilder
var map_objectives: MapObjectives
var player: PlayerController
var enemy_pool: EnemyPool
var enemy_hazard_pool: EnemyHazardPool
var elder_bark_boss: ElderBarkBoss
var projectile_pool: ProjectilePool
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
var _upgrade_levels: Dictionary = UpgradeConfig.default_levels()
var _shrine_move_mult: float = 1.0
var _shrine_attack_speed_mult: float = 1.0
var _shrine_damage_mult: float = 1.0
var _shrine_pickup_mult: float = 1.0
var _shrine_jump_mult: float = 1.0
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

	projectile_pool = ProjectilePool.new()
	projectile_pool.name = "ProjectilePool"
	add_child(projectile_pool)
	projectile_pool.apply_upgrades(_upgrade_levels)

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
	controls.mute_toggled.connect(sfx.set_muted)
	controls.settings_closed.connect(enemy_pool.on_resume_from_pause)
	controls.interact_pressed.connect(_on_interact_pressed)
	controls.continue_overtime_pressed.connect(_on_continue_overtime_pressed)

	player.hp_changed.connect(controls.set_health)
	player.shield_changed.connect(controls.set_shield)
	player.shield_broken.connect(_on_player_shield_broken)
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

	projectile_pool.enemy_hit.connect(_on_enemy_hit)
	projectile_pool.enemy_killed.connect(_on_enemy_killed)
	projectile_pool.jump_slam_triggered.connect(_on_jump_slam_triggered)
	projectile_pool.attack_fired.connect(player.trigger_attack)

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

	controls.set_health(player.hp, player.max_hp)
	controls.set_shield(player.get_shield(), player.get_max_shield())
	controls.set_xp(_level, _xp, _xp_to_next)
	controls.set_hud_stats(enemy_pool.active_count, _kills)
	controls.set_run_timer(_run_time)
	controls.set_gold(run_gold)
	_mm_shrine_pos.resize(16)
	_mm_shrine_done.resize(16)
	_mm_chest_pos.resize(32)
	_mm_chest_opened.resize(32)
	_mm_super_gem_pos.resize(64)
	_rear_threat_angles.resize(4)
	_rear_threat_urgencies.resize(4)
	controls.set_minimap_texture(MinimapBaker.bake_forest_texture(256))

	# Defer objective spawn to first physics tick so static ground/tree colliders are live for raycasts.
	_objectives_spawn_pending = true

	_begin_shader_warmup()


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
	projectile_pool.prepare_warmup(front_pos)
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
		if projectile_pool != null and player != null:
			projectile_pool.sync_kill_aura_visual(
				player.get_global_transform_interpolated().origin,
				player.is_grounded(),
				delta
			)
	if _warmup_layer == null:
		return
	if _warmup_frames_left > 0:
		_warmup_frames_left -= 1
		if _warmup_frames_left == 0:
			enemy_pool.finish_warmup()
			enemy_hazard_pool.finish_warmup()
			projectile_pool.finish_warmup()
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
		var shrine_portal_2d: Array[Vector2] = []
		var portal_pos: Vector3 = map_objectives.get_boss_portal_position()
		if portal_pos != Vector3.ZERO:
			shrine_portal_2d.append(Vector2(portal_pos.x, portal_pos.z))
		for sp: Vector3 in map_objectives.get_shrine_positions():
			shrine_portal_2d.append(Vector2(sp.x, sp.z))
		for kp: Vector3 in map_objectives.get_curse_shrine_positions():
			shrine_portal_2d.append(Vector2(kp.x, kp.z))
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
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused:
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
	enemy_pool.step_enemies(dt, player)
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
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
		elder_bark_boss.step_bosses(dt, player.global_position, player.velocity, enemy_hazard_pool, _on_hazard_hit_player)
	if enemy_hazard_pool != null and player != null:
		enemy_hazard_pool.step_hazards(dt, player.global_position, 0.62, 2.05, _on_hazard_hit_player)
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused:
		return
	if arena != null and player != null:
		var broken_pots: PackedVector3Array = arena.check_breakable_pots(player.global_position, 1.35)
		if not broken_pots.is_empty():
			for bp: Vector3 in broken_pots:
				_trigger_pot_break_fx(bp)
	projectile_pool.step_combat(
		dt,
		player.global_position,
		enemy_pool,
		player.get_facing_direction(),
		player.is_grounded(),
		player.get_ground_normal(),
		false,
		elder_bark_boss
	)
	var p_vel: Vector3 = player.velocity
	var p_horiz_spd: float = player.get_horizontal_speed()
	var p_vel_xz := Vector2(p_vel.x, p_vel.z)
	if not _pity_heart_dropped and _run_time < 180.0 and player.hp > 0.0 and player.hp < player.max_hp * 0.5:
		_pity_heart_dropped = true
		var drop_dir: Vector3 = player.get_facing_direction()
		pickup_pool.spawn_heart(player.global_position + Vector3(drop_dir.x, 0.0, drop_dir.z) * 6.5)
	pickup_pool.step_pickups(dt, player.global_position, player.pickup_radius, p_horiz_spd, p_vel_xz)
	map_objectives.step_objectives(dt, player.global_position, run_gold, not _game_over, p_horiz_spd)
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


func _on_spawn_burst_requested() -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused or _burst_cooldown > 0.0:
		return
	_burst_cooldown = 0.45
	enemy_pool.spawn_burst(50, player.global_position)
	controls.set_hud_stats(enemy_pool.active_count, _kills)


func _on_player_damaged(_amount: float) -> void:
	sfx.play_player_hurt()
	controls.trigger_damage_flash()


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
	projectile_pool.trigger_jump_slam(player.global_position)


func _on_player_died() -> void:
	_game_over = true
	_level_up_paused = false
	_shrine_modal_paused = false
	_hitstop_timer = 0.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.show_game_over(_kills)


func _on_enemy_hit(world_pos: Vector3, damage: int, is_heavy: bool) -> void:
	damage_numbers.spawn_number(world_pos, damage, is_heavy)
	sfx.play_bonk_hit()
	player.add_screen_shake(0.14 if is_heavy else 0.07, 0.08 if is_heavy else 0.05)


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


func _trigger_micro_hitstop(duration_sec: float) -> void:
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
		player.heal_hp(player.max_hp * heal_fraction)
	if controls != null:
		controls.show_toast("HEART! +%d%% HP" % int(round(heal_fraction * 100.0)), Color(1.0, 0.36, 0.48), 1.8)


func _on_miniboss_killed(boss_name: String, world_pos: Vector3) -> void:
	run_gold += 50
	if controls != null:
		controls.set_gold(run_gold)
		controls.show_toast("%s DEFEATED! +50g & FREE UPGRADE" % boss_name.to_upper(), Color(1.0, 0.84, 0.24), 3.4)
	if pickup_pool != null:
		pickup_pool.spawn_gold_arc(world_pos, player.global_position)
	_trigger_micro_hitstop(0.050)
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
	var gold_val: int = ObjectiveConfig.gold_per_kill(enemy_pool.elapsed_time)
	run_gold += gold_val
	controls.set_gold(run_gold)
	pickup_pool.spawn_gold_arc(world_pos, player.global_position)
	sfx.play_enemy_kill()
	player.add_screen_shake(0.20, 0.11)
	if is_big_kill:
		_trigger_micro_hitstop(0.050)
	elif _hitstop_cooldown <= 0.0:
		_hitstop_timer = 0.022
		_hitstop_cooldown = 0.14
	controls.set_kills(_kills)


func _on_jump_slam_triggered(world_pos: Vector3, is_landing_bonus: bool) -> void:
	sfx.play_jump_slam()
	vfx_pool.spawn_ring(world_pos, 8, 1.0, 6.2 if is_landing_bonus else 5.0, 1.38 if is_landing_bonus else 1.18)
	player.add_screen_shake(0.38 if is_landing_bonus else 0.26, 0.19 if is_landing_bonus else 0.14)


func _on_xp_collected(amount: int) -> void:
	if _game_over or amount <= 0:
		return
	_xp += amount
	sfx.play_xp_pickup()
	controls.set_xp(_level, _xp, _xp_to_next)
	if not _level_up_paused and not _shrine_modal_paused and _xp >= _xp_to_next:
		_try_trigger_level_up()


func _on_gold_collected(amount: int) -> void:
	if _game_over or amount <= 0:
		return
	run_gold += amount
	sfx.play_gold_pickup()
	controls.set_gold(run_gold)


func _apply_combined_stats() -> void:
	player.move_speed_mult = UpgradeConfig.get_move_speed_mult(_upgrade_levels) * _shrine_move_mult
	player.pickup_radius = UpgradeConfig.get_pickup_radius(_upgrade_levels) * _shrine_pickup_mult
	player.jump_power_mult = _shrine_jump_mult
	projectile_pool.shrine_attack_speed_mult = maxf(_shrine_attack_speed_mult, 0.25)
	projectile_pool.shrine_damage_mult = maxf(_shrine_damage_mult, 0.1)
	projectile_pool.apply_upgrades(_upgrade_levels)


func _apply_shrine_buff(buff_id: String) -> Dictionary:
	var def: Dictionary = ObjectiveConfig.get_shrine_buff(buff_id)
	if def.is_empty():
		return {}
	var amount: float = float(def.get("amount", 0.0))
	match buff_id:
		"shrine_move_speed":
			_shrine_move_mult *= (1.0 + amount)
		"shrine_max_hp":
			player.apply_max_hp_bonus(amount)
		"shrine_attack_speed":
			_shrine_attack_speed_mult *= (1.0 + amount)
		"shrine_damage":
			_shrine_damage_mult *= (1.0 + amount)
		"shrine_pickup_range":
			_shrine_pickup_mult *= (1.0 + amount)
		"shrine_jump_power":
			_shrine_jump_mult *= (1.0 + amount)
	_apply_combined_stats()
	return def


func _on_shrine_completed(_shrine_index: int, world_pos: Vector3) -> void:
	if _game_over:
		return
	sfx.play_shrine_complete()
	vfx_pool.spawn_ring(world_pos, 10, 0.9, 5.2, 1.32)
	player.add_screen_shake(0.26, 0.16)
	var choices: Array[Dictionary] = ObjectiveConfig.roll_shrine_choices(3)
	if choices.is_empty():
		return
	_shrine_modal_paused = true
	_hitstop_timer = 0.0
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.show_shrine_buff_modal(choices)


func _on_shrine_buff_selected(buff_id: String) -> void:
	if _game_over:
		return
	_apply_shrine_buff(buff_id)
	_shrine_modal_paused = false
	if _xp >= _xp_to_next and not _level_up_paused:
		_try_trigger_level_up()
		if _level_up_paused:
			return
	player.set_physics_process(true)
	enemy_pool.on_resume_from_pause()
	damage_numbers.paused = false
	controls.hide_shrine_buff_modal()


func _on_chest_opened(_chest_index: int, world_pos: Vector3, cost_paid: int) -> void:
	if _game_over:
		return
	run_gold = maxi(run_gold - cost_paid, 0)
	controls.set_gold(run_gold)
	sfx.play_chest_open()
	vfx_pool.spawn_ring(world_pos, 9, 0.65, 4.4, 1.15)
	player.add_screen_shake(0.20, 0.12)
	var reward: Dictionary = ObjectiveConfig.roll_chest_buff()
	if not reward.is_empty():
		_apply_shrine_buff(str(reward["id"]))
		var msg: String = "CHEST OPENED!  %s" % str(reward.get("short_label", reward.get("title", "")))
		controls.show_toast(msg, reward.get("accent_color", Color(1.0, 0.86, 0.28)))


func _grant_free_chest_rewards(count: int, world_pos: Vector3, toast_prefix: String) -> void:
	if count <= 0:
		return
	if sfx != null:
		sfx.play_chest_open()
	if vfx_pool != null:
		vfx_pool.spawn_ring(world_pos, 9, 0.85, 5.4, 1.28)
	var labels: PackedStringArray = PackedStringArray()
	var last_col := Color(1.0, 0.86, 0.28)
	for _i: int in range(count):
		var reward: Dictionary = ObjectiveConfig.roll_chest_buff()
		if reward.is_empty():
			continue
		_apply_shrine_buff(str(reward["id"]))
		labels.append(str(reward.get("short_label", reward.get("title", ""))))
		last_col = reward.get("accent_color", last_col) as Color
	if controls != null:
		var suffix: String = "  " + " • ".join(labels) if not labels.is_empty() else ""
		controls.show_toast("%s%s" % [toast_prefix, suffix], last_col, 3.8)


func _on_interact_pressed() -> void:
	if _game_over or _level_up_paused or _shrine_modal_paused or _stage_clear_paused or player == null or map_objectives == null:
		return
	map_objectives.trigger_active_interact(player.global_position)


func _on_boss_portal_discovered(_portal_pos: Vector3) -> void:
	if controls != null:
		controls.show_event_banner("BOSS PORTAL DISCOVERED!", Color(1.0, 0.30, 0.26), 3.6)


func _on_boss_summon_requested(portal_pos: Vector3) -> void:
	if elder_bark_boss == null:
		return
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	var boss_count: int = 1 + dir.boss_curses
	elder_bark_boss.spawn_bosses(portal_pos, boss_count, dir)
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
	if map_objectives != null:
		map_objectives.open_extraction_portal()
	var dir: SpawnDirector = enemy_pool.get_spawn_director()
	_boss_curses_cleared = dir.boss_curses
	dir.start_final_swarm_grace(10.0)
	_grant_free_chest_rewards(1, player.global_position, "BOSS CHEST!")
	_trigger_micro_hitstop(0.065)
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
	player.set_physics_process(false)
	damage_numbers.paused = true
	controls.reset_touch_state()
	controls.set_interact_prompt(false)
	controls.show_stage_clear({
		"time_sec": _run_time,
		"level": _level,
		"kills": _kills,
		"gold": run_gold,
		"boss_curses": _boss_curses_cleared,
	})


func _on_continue_overtime_pressed() -> void:
	if not _stage_clear_paused:
		return
	_stage_clear_paused = false
	controls.hide_stage_clear()
	player.set_physics_process(true)
	enemy_pool.on_resume_from_pause()
	damage_numbers.paused = false
	if enemy_pool.get_spawn_director().in_final_swarm:
		controls.show_event_banner("OVERTIME — FINAL SWARM!", Color(1.0, 0.22, 0.22), 3.6)
	else:
		controls.show_toast("OVERTIME RESUMED", Color(0.32, 0.98, 0.88), 2.4)


func _try_trigger_level_up() -> void:
	while _xp >= _xp_to_next:
		var choices: Array[Dictionary] = UpgradeConfig.roll_choices(_upgrade_levels, 3)
		if choices.is_empty():
			# All upgrades are maxed; keep consuming levels without softlocking.
			_xp -= _xp_to_next
			_level += 1
			_xp_to_next = UpgradeConfig.xp_for_level(_level)
			player.on_level_up(_level)
			sfx.play_level_up()
			controls.set_xp(_level, _xp, _xp_to_next)
			continue

		_xp -= _xp_to_next
		_level += 1
		_xp_to_next = UpgradeConfig.xp_for_level(_level)
		player.on_level_up(_level)
		_level_up_paused = true
		_hitstop_timer = 0.0
		_micro_hitstop_token += 1
		Engine.time_scale = 1.0
		player.set_physics_process(false)
		damage_numbers.paused = true
		controls.reset_touch_state()
		controls.set_xp(_level, _xp, _xp_to_next)
		sfx.play_level_up()
		controls.show_level_up(choices)
		return


func _on_upgrade_selected(upgrade_id: String) -> void:
	if _game_over:
		return
	var def: Dictionary = UpgradeConfig.get_definition(upgrade_id)
	if not def.is_empty():
		var max_lv: int = int(def["max_level"])
		var cur_lv: int = int(_upgrade_levels.get(upgrade_id, 0))
		if cur_lv < max_lv:
			_upgrade_levels[upgrade_id] = cur_lv + 1
			if upgrade_id == "vitality_heart":
				player.apply_max_hp_bonus(UpgradeConfig.VITALITY_HEART_HP_BONUS)

	_apply_combined_stats()

	if _xp >= _xp_to_next:
		_try_trigger_level_up()
		if _level_up_paused:
			return

	_level_up_paused = false
	player.set_physics_process(true)
	enemy_pool.on_resume_from_pause()
	damage_numbers.paused = false
	controls.hide_level_up()
	controls.set_xp(_level, _xp, _xp_to_next)


func restart_game() -> void:
	_kills = 0
	_run_time = 0.0
	run_gold = 0
	_level = 1
	_xp = 0
	_xp_to_next = UpgradeConfig.xp_for_level(1)
	_upgrade_levels = UpgradeConfig.default_levels()
	_shrine_move_mult = 1.0
	_shrine_attack_speed_mult = 1.0
	_shrine_damage_mult = 1.0
	_shrine_pickup_mult = 1.0
	_shrine_jump_mult = 1.0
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
	projectile_pool.reset_pool()
	pickup_pool.reset_pool()
	vfx_pool.reset_pool()
	if map_objectives != null:
		map_objectives.reset_state()
	if sfx != null:
		sfx.reset_speed_audio()
	if blob_shadow_layer != null:
		blob_shadow_layer.clear_dynamic_shadows()
		blob_shadow_layer.set_static_shadows([])
	damage_numbers.clear_all()
	damage_numbers.paused = false

	controls.hide_level_up()
	controls.hide_stage_clear()
	controls.hide_game_over()
	controls.hide_event_banner()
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
	var cam_rig: VerticalCameraRig = player.get_camera_rig()
	if cam_rig != null:
		cam_rig.snap_after_teleport()
	player.set_physics_process(true)
	projectile_pool.sync_kill_aura_visual(
		player.get_global_transform_interpolated().origin,
		player.is_grounded(),
		1.0
	)
	_objectives_spawn_pending = true

	controls.set_health(player.hp, player.max_hp)
	controls.set_shield(player.get_shield(), player.get_max_shield())
	controls.set_rear_threats(_rear_threat_angles, _rear_threat_urgencies, 0)
	controls.set_xp(_level, _xp, _xp_to_next)
	controls.set_hud_stats(0, 0)
	controls.set_run_timer(0.0)
	controls.set_gold(0)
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

	var aura_r: float = 3.8
	if projectile_pool != null:
		aura_r = projectile_pool.get_kill_aura_radius()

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
