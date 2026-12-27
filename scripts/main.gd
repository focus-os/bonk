extends Node3D

var arena: ArenaBuilder
var player: PlayerController
var enemy_pool: EnemyPool
var projectile_pool: ProjectilePool
var controls: TabletControls

var _kills: int = 0
var _game_over: bool = false


func _ready() -> void:
	arena = ArenaBuilder.new()
	arena.name = "ArenaBuilder"
	add_child(arena)

	player = PlayerController.new()
	player.name = "Player"
	player.position = Vector3(0.0, TerrainMath.get_height(0.0, 0.0), 0.0)
	player.process_physics_priority = -10
	add_child(player)

	enemy_pool = EnemyPool.new()
	enemy_pool.name = "EnemyPool"
	add_child(enemy_pool)

	projectile_pool = ProjectilePool.new()
	projectile_pool.name = "ProjectilePool"
	add_child(projectile_pool)

	controls = TabletControls.new()
	controls.name = "TabletControls"
	add_child(controls)

	controls.move_changed.connect(player.set_move_input)
	controls.jump_pressed.connect(player.trigger_jump)
	controls.spawn_burst_requested.connect(_on_spawn_burst_requested)
	controls.restart_requested.connect(restart_game)

	player.hp_changed.connect(controls.set_health)
	player.damaged.connect(_on_player_damaged)
	player.died.connect(_on_player_died)

	projectile_pool.enemy_hit.connect(_on_enemy_hit)
	projectile_pool.enemy_killed.connect(_on_enemy_killed)

	controls.set_health(player.hp, player.max_hp)
	controls.set_hud_stats(enemy_pool.active_count, _kills)


func _physics_process(delta: float) -> void:
	if _game_over:
		return
	var dt: float = minf(delta, 0.05)
	enemy_pool.step_enemies(dt, player)
	projectile_pool.step_combat(dt, player.global_position, enemy_pool)
	controls.set_hud_stats(enemy_pool.active_count, _kills)


func _on_spawn_burst_requested() -> void:
	if _game_over:
		return
	enemy_pool.spawn_burst(50, player.global_position)
	controls.set_hud_stats(enemy_pool.active_count, _kills)


func _on_player_damaged(_amount: float) -> void:
	controls.trigger_damage_flash()


func _on_player_died() -> void:
	_game_over = true
	player.set_physics_process(false)
	player.set_move_input(Vector2.ZERO)
	controls.show_game_over(_kills)


func _on_enemy_hit(_world_pos: Vector3) -> void:
	player.add_screen_shake(0.06, 0.05)


func _on_enemy_killed(_world_pos: Vector3) -> void:
	_kills += 1
	player.add_screen_shake(0.18, 0.10)
	controls.set_kills(_kills)


func restart_game() -> void:
	_kills = 0
	_game_over = false
	player.reset_player()
	player.set_physics_process(true)
	enemy_pool.reset_pool()
	projectile_pool.reset_pool()
	controls.hide_game_over()
	controls.set_health(player.hp, player.max_hp)
	controls.set_hud_stats(0, 0)
