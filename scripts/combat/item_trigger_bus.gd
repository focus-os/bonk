class_name ItemTriggerBus
extends RefCounted

# Item IDs (0..44) double as exact bit indices in the 64-bit ProcChainMask.
const ITEM_GYM_SAUCE: int = 0
const ITEM_BATTERY: int = 1
const ITEM_FORBIDDEN_JUICE: int = 2
const ITEM_OATS: int = 3
const ITEM_MEDKIT: int = 4
const ITEM_SLIPPERY_RING: int = 5
const ITEM_TURBO_SOCKS: int = 6
const ITEM_CLOVER: int = 7
const ITEM_TIME_BRACELET: int = 8
const ITEM_KEY: int = 9
const ITEM_WRENCH: int = 10
const ITEM_BACKPACK: int = 11
const ITEM_CREDIT_CARD_RED: int = 12
const ITEM_SPIKY_SHIELD: int = 13
const ITEM_BEEFY_RING: int = 14
const ITEM_TACTICAL_GLASSES: int = 15
const ITEM_MOLDY_CHEESE: int = 16
const ITEM_BOSS_BUSTER: int = 17
const ITEM_ICE_CRYSTAL: int = 18
const ITEM_BRASS_KNUCKLES: int = 19
const ITEM_UNSTABLE_TRANSFUSION: int = 20
const ITEM_SPICY_MEATBALL: int = 21
const ITEM_LIGHTNING_ORB: int = 22
const ITEM_DRAGONFIRE: int = 23
const ITEM_BLOODY_CLEAVER: int = 24
const ITEM_BIG_BONK: int = 25
const ITEM_OVERPOWERED_LAMP: int = 26
const ITEM_DEMON_BLADE: int = 27
const ITEM_GRANDMAS_SECRET_TONIC: int = 28
const ITEM_GIANT_FORK: int = 29
const ITEM_BORGAR: int = 30
const ITEM_ECHO_SHARD: int = 31
const ITEM_DEMONIC_SOUL: int = 32
const ITEM_SOUL_HARVESTER: int = 33
const ITEM_FEATHERS: int = 34
const ITEM_GOLDEN_SNEAKERS: int = 35
const ITEM_WAX_RAIL: int = 36
const ITEM_TURBO_SKATES: int = 37
const ITEM_SCARF: int = 38
const ITEM_DEAD_BOB: int = 39
const ITEM_CACTUS: int = 40
const ITEM_PHANTOM_SHROUD: int = 41
const ITEM_QUINS_MASK: int = 42
const ITEM_GAS_MASK: int = 43
const ITEM_HOLY_BOOK: int = 44

const ITEM_COUNT: int = 45
const SLOT_CAPACITY: int = 64

# Three-layer proc guard constants.
const MAX_PROC_DEPTH: int = 2
const MAX_PROCS_PER_FRAME: int = 64
const MAX_QUEUED_BLASTS: int = 64

# Queued AoE blast kinds flushed cleanly by WeaponPool.
const BLAST_MEATBALL: int = 0
const BLAST_LIGHTNING_ORB: int = 1
const BLAST_DRAGONFIRE: int = 2
const BLAST_BIG_BONK: int = 3
const BLAST_TONIC: int = 4
const BLAST_QUINS_MASK: int = 5
const BLAST_HOLY_BOOK: int = 6

const HOLY_BOOK_INTERVAL_SEC: float = 1.5
const DEAD_BOB_DIST_INTERVAL: float = 14.0
const DEAD_BOB_BASE_DUR_SEC: float = 10.0

signal big_bonk_procced(world_pos: Vector3, damage: float)
signal borgar_heal(world_pos: Vector3, heal_amount: float)
signal echo_shard_drop(world_pos: Vector3)
signal soul_harvester_spawn(world_pos: Vector3, count: int, damage: float)
signal dead_bob_spawn(world_pos: Vector3, duration_sec: float, damage: float)
signal cactus_spikes_spawn(world_pos: Vector3, count: int, damage: float)
signal holy_book_blast(world_pos: Vector3, radius: float, damage: float)
signal demon_blade_heal(amount: float)
signal golden_sneakers_gold(amount: int)
signal phantom_shroud_ready(dmg_mult: float, buff_duration: float)

var item_counts: PackedInt32Array = PackedInt32Array()
var _hook_lists: Array[PackedInt32Array] = []
var _procs_this_frame: int = 0
var _overflow_procs: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Movement / periodic accumulators (zero heap alloc).
var _sneakers_gold_accum: float = 0.0
var _dead_bob_dist_accum: float = 0.0
var _holy_book_timer: float = HOLY_BOOK_INTERVAL_SEC
var _healed_recent_accum: float = 0.0

# Preallocated scratch AoE blast queue.
var _bq_count: int = 0
var _bq_kind: PackedByteArray = PackedByteArray()
var _bq_pos: PackedVector3Array = PackedVector3Array()
var _bq_radius: PackedFloat32Array = PackedFloat32Array()
var _bq_damage: PackedFloat32Array = PackedFloat32Array()
var _bq_param: PackedFloat32Array = PackedFloat32Array()
var _bq_mask: PackedInt64Array = PackedInt64Array()
var _bq_depth: PackedByteArray = PackedByteArray()
var _bq_color: PackedColorArray = PackedColorArray()


func _init() -> void:
	item_counts.resize(SLOT_CAPACITY)
	item_counts.fill(0)
	_hook_lists.resize(BuildTypes.TriggerHook.COUNT)
	for h: int in range(BuildTypes.TriggerHook.COUNT):
		_hook_lists[h] = PackedInt32Array()

	_bq_kind.resize(MAX_QUEUED_BLASTS)
	_bq_pos.resize(MAX_QUEUED_BLASTS)
	_bq_radius.resize(MAX_QUEUED_BLASTS)
	_bq_damage.resize(MAX_QUEUED_BLASTS)
	_bq_param.resize(MAX_QUEUED_BLASTS)
	_bq_mask.resize(MAX_QUEUED_BLASTS)
	_bq_depth.resize(MAX_QUEUED_BLASTS)
	_bq_color.resize(MAX_QUEUED_BLASTS)
	_rng.randomize()


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func reset() -> void:
	item_counts.fill(0)
	for h: int in range(BuildTypes.TriggerHook.COUNT):
		_hook_lists[h] = PackedInt32Array()
	_procs_this_frame = 0
	_overflow_procs = 0
	_bq_count = 0
	_sneakers_gold_accum = 0.0
	_dead_bob_dist_accum = 0.0
	_holy_book_timer = HOLY_BOOK_INTERVAL_SEC
	_healed_recent_accum = 0.0


func reset_frame_budget() -> void:
	_procs_this_frame = 0
	_overflow_procs = 0


func get_procs_this_frame() -> int:
	return _procs_this_frame


func get_overflow_procs() -> int:
	return _overflow_procs


func get_queued_blast_count() -> int:
	return _bq_count


func clear_blasts() -> void:
	_bq_count = 0


func set_item_count(item_id: int, count: int) -> void:
	if item_id < 0 or item_id >= ITEM_COUNT:
		return
	var prev: int = item_counts[item_id]
	var next: int = maxi(count, 0)
	if prev == next:
		return
	item_counts[item_id] = next
	if (prev == 0 and next > 0) or (prev > 0 and next == 0):
		var data: ItemData = BuildCatalog.get_item(item_id)
		if data != null:
			_rebuild_hook_list(int(data.hook))


func rebuild_all_hook_lists() -> void:
	for h: int in range(BuildTypes.TriggerHook.COUNT):
		_rebuild_hook_list(h)


func _rebuild_hook_list(hook: int) -> void:
	if hook < 0 or hook >= BuildTypes.TriggerHook.COUNT:
		return
	var count: int = 0
	for id: int in range(ITEM_COUNT):
		if item_counts[id] <= 0:
			continue
		var data: ItemData = BuildCatalog.get_item(id)
		if data != null and int(data.hook) == hook:
			count += 1
	var arr := PackedInt32Array()
	arr.resize(count)
	var w: int = 0
	for id: int in range(ITEM_COUNT):
		if item_counts[id] <= 0:
			continue
		var data: ItemData = BuildCatalog.get_item(id)
		if data != null and int(data.hook) == hook:
			arr[w] = id
			w += 1
	_hook_lists[hook] = arr


func _try_consume_proc_budget(enemy_pool: EnemyPool, enemy_idx: int, expected_dmg: float) -> bool:
	if _procs_this_frame < MAX_PROCS_PER_FRAME:
		_procs_this_frame += 1
		return true
	# Layer 3 overflow: fold expected damage directly onto enemy HP with zero VFX/spatial alloc.
	_overflow_procs += 1
	if expected_dmg > 0.0 and enemy_pool != null and enemy_idx >= 0 and enemy_idx < enemy_pool.active_count:
		var new_hp: float = enemy_pool.e_hp[enemy_idx] - expected_dmg
		enemy_pool.e_hp[enemy_idx] = new_hp
		enemy_pool.hp[enemy_idx] = new_hp
	return false


func _queue_blast(
	kind: int,
	pos: Vector3,
	radius: float,
	damage: float,
	param: float,
	child_mask: int,
	child_depth: int,
	color: Color
) -> void:
	if _bq_count >= MAX_QUEUED_BLASTS:
		return
	var q: int = _bq_count
	_bq_count += 1
	_bq_kind[q] = kind
	_bq_pos[q] = pos
	_bq_radius[q] = radius
	_bq_damage[q] = damage
	_bq_param[q] = param
	_bq_mask[q] = child_mask
	_bq_depth[q] = child_depth
	_bq_color[q] = color


func get_conditional_hit_mult(
	enemy_hp: float,
	enemy_max_hp: float,
	is_elite_or_boss: bool,
	dist_to_player: float,
	phantom_buff_mult: float
) -> float:
	var mult: float = 1.0
	var glasses_n: int = item_counts[ITEM_TACTICAL_GLASSES]
	if glasses_n > 0 and enemy_max_hp > 0.0 and (enemy_hp / enemy_max_hp) > 0.90:
		mult *= 1.0 + 0.20 * float(glasses_n)
	var buster_n: int = item_counts[ITEM_BOSS_BUSTER]
	if buster_n > 0 and is_elite_or_boss:
		mult *= 1.0 + 0.15 * float(buster_n)
	var knuckles_n: int = item_counts[ITEM_BRASS_KNUCKLES]
	if knuckles_n > 0 and dist_to_player <= (8.0 + 2.0 * float(knuckles_n)):
		mult *= 1.0 + 0.25 * float(knuckles_n)
	if phantom_buff_mult > 1.0:
		mult *= phantom_buff_mult
	return mult


func roll_giant_fork_megacrit(proc_coeff: float, proc_mask: int, depth: int) -> float:
	var n: int = item_counts[ITEM_GIANT_FORK]
	if n <= 0 or proc_coeff <= 0.0 or depth >= MAX_PROC_DEPTH:
		return 1.0
	if (proc_mask & (1 << ITEM_GIANT_FORK)) != 0:
		return 1.0
	var chance: float = 0.14 * float(n) * proc_coeff
	if _rng.randf() < chance:
		return 4.0 + 0.15 * float(n)
	return 1.0


func dispatch_on_hit(
	enemy_pool: EnemyPool,
	enemy_idx: int,
	hit_pos: Vector3,
	hit_dmg: float,
	proc_coeff: float,
	proc_mask: int,
	depth: int,
	player_level: int,
	dmg_stat: float,
	size_stat: float
) -> void:
	if proc_coeff <= 0.0 or depth >= MAX_PROC_DEPTH:
		return
	var hook_list: PackedInt32Array = _hook_lists[BuildTypes.TriggerHook.ON_HIT]
	var list_len: int = hook_list.size()
	if list_len == 0:
		return

	# Overpowered Lamp (ID 26, cap 2): re-executes on_hit rolls +1 extra time per copy.
	var lamp_copies: int = mini(item_counts[ITEM_OVERPOWERED_LAMP], 2)
	var rolls: int = 1 + lamp_copies
	var child_depth: int = depth + 1
	var eff_size: float = maxf(size_stat, 0.1)
	var base_lv_dmg: float = 8.0 + float(maxi(player_level, 1))
	var valid_enemy: bool = enemy_pool != null and enemy_idx >= 0 and enemy_idx < enemy_pool.active_count

	for _r: int in range(rolls):
		for k: int in range(list_len):
			var id: int = hook_list[k]
			if id == ITEM_OVERPOWERED_LAMP:
				continue
			var bit: int = 1 << id
			# Layer 1: 64-bit ProcChainMask prevents an item from re-proccing its own chain.
			if (proc_mask & bit) != 0:
				continue
			var n: int = item_counts[id]
			if n <= 0:
				continue
			var fn: float = float(n)

			match id:
				ITEM_MOLDY_CHEESE:
					var ch: float = 0.40 * fn
					var stacks: int = int(floor(ch))
					var rem: float = ch - float(stacks)
					if rem > 0.0 and _rng.randf() < rem * proc_coeff:
						stacks += 1
					if stacks > 0 and valid_enemy and _try_consume_proc_budget(enemy_pool, enemy_idx, 0.0):
						enemy_pool.apply_poison(enemy_idx, stacks, 1.0)

				ITEM_ICE_CRYSTAL:
					var ch_ice: float = (0.075 * fn / (0.075 * fn + 0.75)) * proc_coeff
					if _rng.randf() < ch_ice and valid_enemy and _try_consume_proc_budget(enemy_pool, enemy_idx, 0.0):
						enemy_pool.apply_freeze(enemy_idx, minf(6.0, 2.5 + 0.1 * fn))

				ITEM_UNSTABLE_TRANSFUSION:
					var ch_ut: float = 0.35 * fn * proc_coeff
					var ut_stacks: int = int(floor(ch_ut))
					if _rng.randf() < (ch_ut - float(ut_stacks)):
						ut_stacks += 1
					if ut_stacks > 0 and valid_enemy:
						var bm: float = 0.75 * base_lv_dmg * dmg_stat * float(ut_stacks)
						if _try_consume_proc_budget(enemy_pool, enemy_idx, bm * 0.25):
							enemy_pool.apply_bloodmark(enemy_idx, bm)

				ITEM_SPICY_MEATBALL:
					var ch_mb: float = 0.25 * proc_coeff
					var mb_dmg: float = 0.65 * hit_dmg
					if _rng.randf() < ch_mb:
						if _try_consume_proc_budget(enemy_pool, enemy_idx, ch_mb * mb_dmg):
							_queue_blast(
								BLAST_MEATBALL, hit_pos,
								minf(8.0, 3.0 + fn) * eff_size,
								mb_dmg, 0.0,
								proc_mask | bit, child_depth,
								Color(1.0, 0.38, 0.12, 0.90)
							)

				ITEM_LIGHTNING_ORB:
					var ch_lo: float = minf(0.9, 0.9 * (0.25 * fn / (0.25 * fn + 0.6))) * proc_coeff
					var lo_dmg: float = 0.40 * fn * hit_dmg
					if _rng.randf() < ch_lo:
						if _try_consume_proc_budget(enemy_pool, enemy_idx, ch_lo * lo_dmg):
							_queue_blast(
								BLAST_LIGHTNING_ORB, hit_pos,
								8.0 * eff_size,
								lo_dmg, 3.0,
								proc_mask | bit, child_depth,
								Color(0.56, 0.88, 1.0, 0.92)
							)

				ITEM_DRAGONFIRE:
					var ch_df: float = (0.15 * fn / (0.15 * fn + 0.5)) * proc_coeff
					var df_dmg: float = 0.35 * hit_dmg
					if _rng.randf() < ch_df:
						if _try_consume_proc_budget(enemy_pool, enemy_idx, ch_df * df_dmg):
							_queue_blast(
								BLAST_DRAGONFIRE, hit_pos,
								6.0 * eff_size,
								df_dmg, 3.0,
								proc_mask | bit, child_depth,
								Color(1.0, 0.46, 0.10, 0.88)
							)

				ITEM_BLOODY_CLEAVER:
					var ch_bc: float = 0.50 * fn * proc_coeff
					var bc_stacks: int = int(floor(ch_bc))
					if _rng.randf() < (ch_bc - float(bc_stacks)):
						bc_stacks += 1
					if bc_stacks > 0 and valid_enemy:
						var bm_bc: float = 0.75 * base_lv_dmg * dmg_stat * float(bc_stacks)
						if _try_consume_proc_budget(enemy_pool, enemy_idx, bm_bc * 0.25):
							enemy_pool.apply_bloodmark(enemy_idx, bm_bc)

				ITEM_BIG_BONK:
					var ch_bb: float = (0.02 + 0.015 * (fn - 1.0)) * proc_coeff
					var bb_dmg: float = (20.0 + 10.0 * (fn - 1.0)) * hit_dmg
					if _rng.randf() < ch_bb:
						if _try_consume_proc_budget(enemy_pool, enemy_idx, ch_bb * bb_dmg):
							_queue_blast(
								BLAST_BIG_BONK, hit_pos,
								minf(10.0, 6.0 + fn),
								bb_dmg, 5.0,
								proc_mask | bit, child_depth,
								Color(1.0, 0.86, 0.20, 0.96)
							)
							big_bonk_procced.emit(hit_pos, bb_dmg)


func dispatch_lifesteal_proc(enemy_pool: EnemyPool, enemy_idx: int, player_level: int, dmg_stat: float) -> void:
	var n: int = item_counts[ITEM_BLOODY_CLEAVER]
	if n <= 0 or enemy_pool == null or enemy_idx < 0 or enemy_idx >= enemy_pool.active_count:
		return
	var bm: float = 0.75 * (8.0 + float(maxi(player_level, 1))) * dmg_stat
	enemy_pool.apply_bloodmark(enemy_idx, bm)


func dispatch_on_crit(
	enemy_pool: EnemyPool,
	enemy_idx: int,
	hit_pos: Vector3,
	hit_dmg: float,
	proc_coeff: float,
	proc_mask: int,
	depth: int,
	size_stat: float
) -> void:
	if proc_coeff <= 0.0 or depth >= MAX_PROC_DEPTH:
		return
	var hook_list: PackedInt32Array = _hook_lists[BuildTypes.TriggerHook.ON_CRIT]
	var list_len: int = hook_list.size()
	if list_len == 0:
		return
	var eff_size: float = maxf(size_stat, 0.1)
	var child_depth: int = depth + 1

	for k: int in range(list_len):
		var id: int = hook_list[k]
		var bit: int = 1 << id
		if (proc_mask & bit) != 0:
			continue
		var n: int = item_counts[id]
		if n <= 0:
			continue
		var fn: float = float(n)

		match id:
			ITEM_DEMON_BLADE:
				var ch_db: float = 0.25 * fn
				if _rng.randf() < ch_db and _try_consume_proc_budget(enemy_pool, enemy_idx, 0.0):
					demon_blade_heal.emit(2.0)

			ITEM_GRANDMAS_SECRET_TONIC:
				var ch_gt: float = 0.50 * proc_coeff
				var gt_dmg: float = 0.50 * hit_dmg
				if _rng.randf() < ch_gt:
					if _try_consume_proc_budget(enemy_pool, enemy_idx, ch_gt * gt_dmg):
						_queue_blast(
							BLAST_TONIC, hit_pos,
							minf(8.0, 3.0 + fn) * eff_size,
							gt_dmg, 0.0,
							proc_mask | bit, child_depth,
							Color(0.76, 0.34, 0.98, 0.92)
						)


func dispatch_on_kill(world_pos: Vector3, player_max_hp: float, player_level: int) -> void:
	var hook_list: PackedInt32Array = _hook_lists[BuildTypes.TriggerHook.ON_KILL]
	var list_len: int = hook_list.size()
	if list_len == 0:
		return
	var base_lv: float = 8.0 + float(maxi(player_level, 1))
	for k: int in range(list_len):
		var id: int = hook_list[k]
		var n: int = item_counts[id]
		if n <= 0:
			continue
		var fn: float = float(n)
		match id:
			ITEM_BORGAR:
				var ch_bg: float = 0.02 + 0.01 * fn
				if _rng.randf() < ch_bg:
					borgar_heal.emit(world_pos, 0.08 * player_max_hp + 10.0)
			ITEM_ECHO_SHARD:
				var ch_es: float = 0.12 * fn
				var drops: int = int(floor(ch_es))
				if _rng.randf() < (ch_es - float(drops)):
					drops += 1
				for _d: int in range(drops):
					echo_shard_drop.emit(world_pos)
			ITEM_SOUL_HARVESTER:
				var soul_dmg: float = base_lv * 1.75 * fn
				soul_harvester_spawn.emit(world_pos, 2, soul_dmg)


func dispatch_distance_moved(dist_m: float, player_pos: Vector3, duration_stat: float, player_base_damage: float) -> void:
	if dist_m <= 0.0:
		return
	var sneakers_n: int = item_counts[ITEM_GOLDEN_SNEAKERS]
	if sneakers_n > 0:
		var gold_per_m: float = 0.1 + 0.05 * float(sneakers_n - 1)
		_sneakers_gold_accum += dist_m * gold_per_m
		if _sneakers_gold_accum >= 1.0:
			var whole: int = int(floor(_sneakers_gold_accum))
			_sneakers_gold_accum -= float(whole)
			golden_sneakers_gold.emit(whole)

	var bob_n: int = item_counts[ITEM_DEAD_BOB]
	if bob_n > 0:
		_dead_bob_dist_accum += dist_m
		var spawned: int = 0
		while _dead_bob_dist_accum >= DEAD_BOB_DIST_INTERVAL and spawned < 4:
			_dead_bob_dist_accum -= DEAD_BOB_DIST_INTERVAL
			spawned += 1
			var dur_sec: float = DEAD_BOB_BASE_DUR_SEC * maxf(duration_stat, 0.1)
			dead_bob_spawn.emit(player_pos, dur_sec, 1.5 * player_base_damage * float(bob_n))


func dispatch_on_damage_taken(player_pos: Vector3, thorns_damage: float, size_stat: float) -> void:
	var hook_list: PackedInt32Array = _hook_lists[BuildTypes.TriggerHook.ON_DAMAGE_TAKEN]
	var list_len: int = hook_list.size()
	if list_len == 0:
		return
	var eff_size: float = maxf(size_stat, 0.1)
	for k: int in range(list_len):
		var id: int = hook_list[k]
		var n: int = item_counts[id]
		if n <= 0:
			continue
		var fn: float = float(n)
		match id:
			ITEM_CACTUS:
				cactus_spikes_spawn.emit(player_pos, 2 * n, 5.0 * fn + maxf(thorns_damage, 0.0))
			ITEM_QUINS_MASK:
				if thorns_damage > 0.0 and _rng.randf() < 0.50:
					_queue_blast(
						BLAST_QUINS_MASK, player_pos,
						minf(10.0, 5.0 + fn) * eff_size,
						0.50 * thorns_damage, 0.0,
						(1 << ITEM_QUINS_MASK), MAX_PROC_DEPTH,
						Color(0.86, 0.94, 0.34, 0.92)
					)


func dispatch_on_evade() -> Dictionary:
	var n: int = item_counts[ITEM_PHANTOM_SHROUD]
	if n <= 0:
		return {"active": false, "dmg_mult": 1.0, "duration": 0.0}
	var mult: float = 2.0 + 0.5 * float(n)
	var dur: float = 3.0 + 0.5 * float(n)
	phantom_shroud_ready.emit(mult, dur)
	return {"active": true, "dmg_mult": mult, "duration": dur}


func record_healed_amount(amount: float) -> void:
	if amount > 0.0:
		_healed_recent_accum += amount


func step_periodic(delta: float, player_pos: Vector3, player_level: int, size_stat: float) -> void:
	var hb_n: int = item_counts[ITEM_HOLY_BOOK]
	if hb_n <= 0:
		_holy_book_timer = HOLY_BOOK_INTERVAL_SEC
		_healed_recent_accum = 0.0
		return
	_holy_book_timer -= delta
	if _holy_book_timer <= 0.0:
		_holy_book_timer += HOLY_BOOK_INTERVAL_SEC
		var healed: float = _healed_recent_accum
		_healed_recent_accum = 0.0
		if healed > 0.0:
			var rad: float = minf(10.0, 5.0 + float(hb_n)) * maxf(size_stat, 0.1)
			var dmg: float = (8.0 + float(maxi(player_level, 1))) * 0.5 * healed
			_queue_blast(
				BLAST_HOLY_BOOK, player_pos,
				rad, dmg, 0.0,
				(1 << ITEM_HOLY_BOOK), MAX_PROC_DEPTH,
				Color(1.0, 0.95, 0.56, 0.94)
			)
			holy_book_blast.emit(player_pos, rad, dmg)
