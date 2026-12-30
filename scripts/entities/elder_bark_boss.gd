class_name ElderBarkBoss
extends Node3D

signal all_bosses_defeated()
signal summon_adds_requested(world_pos: Vector3, count: int)

const BOSS_NAME: String = "ELDER BARK"
const BASE_HP: float = 9000.0
const BASE_DAMAGE: float = 40.0
const MOVE_SPEED: float = 7.0
const HIT_RADIUS: float = 2.1
const KB_RES: float = 4.0
const KB_DECAY: float = 10.0
const HEIGHT_TOP: float = 5.4
const CONTACT_PLAYER_RADIUS: float = 0.55
const CONTACT_VERT_TOL: float = 3.2
const CONTACT_COOLDOWN: float = 0.55
const HIT_FLASH_DURATION: float = 0.08
const EXECUTE_MAX_HP_FRAC: float = 0.02

# Pattern A: Radiating Root Lines.
const ROOT_LINE_CD: float = 10.0
const ROOT_LINE_COUNT: int = 3
const ROOT_LINE_ANGLE_DEG: float = 28.0
const ROOT_LINE_STEPS: int = 5
const ROOT_LINE_STEP_DIST: float = 3.2
const ROOT_LINE_RING_RADIUS: float = 2.4
const ROOT_LINE_WINDUP: float = 0.95
const ROOT_LINE_WINDUP_ENRAGED: float = 0.80
const ROOT_LINE_STAGGER: float = 0.12

# Pattern B: Crimson Orb Barrage.
const ORB_BARRAGE_CD: float = 8.0
const ORB_SPREAD_COUNT: int = 5
const ORB_SPREAD_ANGLE_DEG: float = 13.0
const ORB_SPIRAL_COUNT: int = 12
const ORB_SPEED: float = 18.0
const ORB_TURN_RATE_RAD: float = deg_to_rad(32.0)
const ORB_RADIUS: float = 0.58
const ORB_LIFETIME: float = 4.2
const ORB_DMG_MULT: float = 0.75

# Pattern C: Close Burst Shockwave + Add Summon.
const SHOCKWAVE_CD: float = 12.0
const SHOCKWAVE_TRIGGER_DIST: float = 15.0
const SHOCKWAVE_RADIUS: float = 14.0
const SHOCKWAVE_WINDUP: float = 1.1
const SUMMON_ADD_COUNT: int = 6

const COLOR_ROOT_LINE := Color(0.95, 0.24, 0.16, 0.94)
const COLOR_ORB := Color(1.0, 0.20, 0.28, 1.0)
const COLOR_SHOCKWAVE := Color(0.88, 0.14, 0.18, 0.92)
const AURA_LIFT_Y: float = 0.09

static var _shared_ent_mesh: ArrayMesh = null
static var _shared_aura_mesh: QuadMesh = null
static var _shared_aura_tex: GradientTexture2D = null

var _bosses: Array[Dictionary] = []
var _sim_time: float = 0.0
var _active_director: SpawnDirector = null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ensure_shared_assets()


static func is_execute_immune() -> bool:
	return true


static func _ensure_shared_assets() -> void:
	if _shared_ent_mesh == null:
		_shared_ent_mesh = _build_ent_mesh()
	if _shared_aura_mesh == null:
		_shared_aura_mesh = QuadMesh.new()
		_shared_aura_mesh.size = Vector2(HIT_RADIUS * 3.8, HIT_RADIUS * 3.8)
	if _shared_aura_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.42, 0.72, 0.88, 1.0])
		grad.colors = PackedColorArray([
			Color(0.85, 0.08, 0.12, 0.05),
			Color(0.92, 0.12, 0.16, 0.16),
			Color(1.0, 0.18, 0.20, 0.58),
			Color(0.90, 0.08, 0.10, 0.24),
			Color(0.80, 0.04, 0.06, 0.0),
		])
		var tex := GradientTexture2D.new()
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.gradient = grad
		_shared_aura_tex = tex


static func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


static func _add_tapered_limb(
	st: SurfaceTool,
	pts: PackedVector3Array,
	radii: PackedFloat32Array,
	sides: int,
	col_base: Color,
	col_tip: Color,
	cap_end: bool = true
) -> void:
	var rings: int = pts.size()
	if rings < 2:
		return
	var ring_verts: Array[PackedVector3Array] = []
	for r: int in range(rings):
		var tangent: Vector3
		if r == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif r == rings - 1:
			tangent = (pts[r] - pts[r - 1]).normalized()
		else:
			tangent = (pts[r + 1] - pts[r - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		var ref_up: Vector3 = Vector3.FORWARD if absf(tangent.dot(Vector3.UP)) > 0.9 else Vector3.UP
		var right: Vector3 = tangent.cross(ref_up).normalized()
		var fwd: Vector3 = right.cross(tangent).normalized()
		var rv := PackedVector3Array()
		rv.resize(sides)
		var rad: float = radii[r]
		for s: int in range(sides):
			var ang: float = float(s) * (TAU / float(sides))
			var twist: float = float(r) * 0.22
			rv[s] = pts[r] + (right * cos(ang + twist) + fwd * sin(ang + twist)) * rad
		ring_verts.append(rv)

	for r: int in range(rings - 1):
		var t0: float = float(r) / float(rings - 1)
		var c_mix: Color = col_base.lerp(col_tip, t0)
		var c_alt: Color = c_mix.darkened(0.14)
		var rv0: PackedVector3Array = ring_verts[r]
		var rv1: PackedVector3Array = ring_verts[r + 1]
		for s: int in range(sides):
			var sn: int = (s + 1) % sides
			var fc: Color = c_mix if ((s + r) % 2 == 0) else c_alt
			_add_flat_tri(st, rv0[s], rv1[s], rv1[sn], fc)
			_add_flat_tri(st, rv0[s], rv1[sn], rv0[sn], fc)

	if cap_end:
		var last_rv: PackedVector3Array = ring_verts[rings - 1]
		var tip_c: Vector3 = pts[rings - 1]
		for s: int in range(sides):
			var sn: int = (s + 1) % sides
			_add_flat_tri(st, last_rv[s], tip_c, last_rv[sn], col_tip)


static func _add_octa_cluster(st: SurfaceTool, center: Vector3, scale_v: Vector3, col: Color) -> void:
	var px := center + Vector3(scale_v.x, 0.0, 0.0)
	var nx := center + Vector3(-scale_v.x, 0.0, 0.0)
	var py := center + Vector3(0.0, scale_v.y, 0.0)
	var ny := center + Vector3(0.0, -scale_v.y, 0.0)
	var pz := center + Vector3(0.0, 0.0, scale_v.z)
	var nz := center + Vector3(0.0, 0.0, -scale_v.z)
	var c_hi := col.lightened(0.12)
	var c_lo := col.darkened(0.16)
	_add_flat_tri(st, py, pz, px, c_hi)
	_add_flat_tri(st, py, px, nz, col)
	_add_flat_tri(st, py, nz, nx, c_hi)
	_add_flat_tri(st, py, nx, pz, col)
	_add_flat_tri(st, ny, px, pz, c_lo)
	_add_flat_tri(st, ny, nz, px, col)
	_add_flat_tri(st, ny, nx, nz, c_lo)
	_add_flat_tri(st, ny, pz, nx, col)


static func _build_ent_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_bark_dk := Color(0.22, 0.14, 0.09)
	var col_bark_md := Color(0.36, 0.23, 0.14)
	var col_moss := Color(0.22, 0.42, 0.16)
	var col_moss_lt := Color(0.34, 0.56, 0.22)
	var col_core := Color(1.0, 0.18, 0.22)
	var col_claw := Color(0.16, 0.10, 0.07)

	# 1. Gnarled Ent trunk (10 sides x 6 rings = 100 + 10 cap = 110 tris).
	var trunk_pts := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.06, 1.0, -0.04),
		Vector3(-0.08, 2.1, 0.06),
		Vector3(0.04, 3.2, -0.05),
		Vector3(0.0, 4.15, 0.0),
		Vector3(0.0, 4.65, 0.0),
	])
	var trunk_rad := PackedFloat32Array([1.55, 1.22, 1.05, 1.32, 1.02, 0.62])
	_add_tapered_limb(st, trunk_pts, trunk_rad, 10, col_bark_dk, col_bark_md, true)

	# 2. Flared roots (5 roots x 25 tris = 125 tris).
	for i: int in range(5):
		var ang: float = float(i) * (TAU / 5.0) + 0.18
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var rpts := PackedVector3Array([
			dir * 0.95 + Vector3(0.0, 1.15, 0.0),
			dir * 1.55 + Vector3(0.0, 0.52, 0.0),
			dir * 2.18 + Vector3(0.0, 0.05, 0.0),
		])
		var rrad := PackedFloat32Array([0.46, 0.30, 0.12])
		_add_tapered_limb(st, rpts, rrad, 5, col_bark_dk, col_bark_md, true)

	# 3. Left & right massive Ent arms + 3 claws each (2 * (36 + 36) = 144 tris).
	for side_i: int in range(2):
		var sgn: float = -1.0 if side_i == 0 else 1.0
		var apts := PackedVector3Array([
			Vector3(sgn * 1.12, 3.35, 0.05),
			Vector3(sgn * 1.98, 2.75, 0.25),
			Vector3(sgn * 2.25, 1.80, 0.62),
			Vector3(sgn * 2.08, 1.18, 0.96),
		])
		var arad := PackedFloat32Array([0.56, 0.44, 0.38, 0.32])
		_add_tapered_limb(st, apts, arad, 6, col_bark_md, col_bark_dk, false)
		var hand: Vector3 = apts[3]
		for c_i: int in range(3):
			var c_off: float = float(c_i - 1) * 0.24
			var cpts := PackedVector3Array([
				hand + Vector3(c_off, 0.0, 0.08),
				hand + Vector3(c_off * 1.35, -0.35, 0.36),
				hand + Vector3(c_off * 1.45, -0.68, 0.48),
			])
			var crad := PackedFloat32Array([0.13, 0.08, 0.02])
			_add_tapered_limb(st, cpts, crad, 3, col_bark_dk, col_claw, true)

	# 4. Antler crown branches (4 branches x 30 tris = 120 tris).
	var antler_angles := PackedFloat32Array([-0.95, -0.35, 0.35, 0.95])
	for a_i: int in range(antler_angles.size()):
		var ang: float = antler_angles[a_i]
		var sgn_a: float = -1.0 if a_i < 2 else 1.0
		var bpts := PackedVector3Array([
			Vector3(sgn_a * 0.55, 4.15, sin(ang) * 0.25),
			Vector3(sgn_a * (1.15 + absf(ang) * 0.45), 4.95, sin(ang) * 0.65),
			Vector3(sgn_a * (1.42 + absf(ang) * 0.55), 5.65, sin(ang) * 0.85),
		])
		var brad := PackedFloat32Array([0.30, 0.18, 0.07])
		_add_tapered_limb(st, bpts, brad, 5, col_bark_dk, col_bark_md, true)
		_add_octa_cluster(st, bpts[2] + Vector3(0.0, 0.08, 0.0), Vector3(0.55, 0.42, 0.52), col_moss_lt)

	# 5. Moss shoulder pauldrons & brow crest (5 clusters x 8 = 40 tris + 4 crown already = 72).
	_add_octa_cluster(st, Vector3(-1.18, 3.85, 0.08), Vector3(0.74, 0.48, 0.68), col_moss)
	_add_octa_cluster(st, Vector3(1.18, 3.85, 0.08), Vector3(0.74, 0.48, 0.68), col_moss)
	_add_octa_cluster(st, Vector3(0.0, 4.65, -0.15), Vector3(1.05, 0.58, 0.88), col_moss_lt)
	_add_octa_cluster(st, Vector3(-0.62, 4.45, 0.35), Vector3(0.58, 0.44, 0.52), col_moss)
	_add_octa_cluster(st, Vector3(0.62, 4.45, 0.35), Vector3(0.58, 0.44, 0.52), col_moss)

	# 6. Lower jaw / brow ridges (2 clusters = 16 tris).
	_add_octa_cluster(st, Vector3(0.0, 3.65, 0.98), Vector3(0.68, 0.22, 0.32), col_bark_dk)
	_add_octa_cluster(st, Vector3(0.0, 2.95, 0.88), Vector3(0.58, 0.20, 0.26), col_bark_dk)

	# 7. Glowing crimson eyes & heart-core fissure (3 octa = 24 tris).
	_add_octa_cluster(st, Vector3(-0.42, 3.42, 1.12), Vector3(0.18, 0.13, 0.14), col_core)
	_add_octa_cluster(st, Vector3(0.42, 3.42, 1.12), Vector3(0.18, 0.13, 0.14), col_core)
	_add_octa_cluster(st, Vector3(0.0, 2.25, 1.06), Vector3(0.28, 0.42, 0.18), col_core)

	# 8. Dorsal bark ridges (3 clusters x 8 = 24 tris) -> total ~635 tris (within 600-850).
	_add_octa_cluster(st, Vector3(0.0, 3.4, -1.15), Vector3(0.52, 0.65, 0.38), col_bark_dk)
	_add_octa_cluster(st, Vector3(-0.55, 2.4, -1.02), Vector3(0.42, 0.52, 0.32), col_bark_dk)
	_add_octa_cluster(st, Vector3(0.55, 2.4, -1.02), Vector3(0.42, 0.52, 0.32), col_bark_dk)

	# 9. Knee bark spurs (2 x 25 = 50 tris -> total ~685 tris).
	for side_k: int in range(2):
		var sgn_k: float = -1.0 if side_k == 0 else 1.0
		var kpts := PackedVector3Array([
			Vector3(sgn_k * 0.92, 1.65, 0.65),
			Vector3(sgn_k * 1.18, 1.05, 1.05),
			Vector3(sgn_k * 1.32, 0.35, 1.18),
		])
		var krad := PackedFloat32Array([0.32, 0.22, 0.10])
		_add_tapered_limb(st, kpts, krad, 5, col_bark_md, col_bark_dk, true)

	st.generate_normals()
	return st.commit()


func clear_bosses() -> void:
	for b: Dictionary in _bosses:
		var root_node: Node3D = b.get("root") as Node3D
		if root_node != null and is_instance_valid(root_node):
			root_node.queue_free()
	_bosses.clear()


func spawn_bosses(origin: Vector3, count: int, director: SpawnDirector) -> void:
	_ensure_shared_assets()
	_active_director = director
	var total: int = maxi(count, 1)
	var max_r: float = TerrainMath.ARENA_RADIUS - 6.0

	var max_hp: float
	var dmg: float
	if director != null:
		max_hp = director.calc_enemy_hp(BASE_HP, false, true, false)
		dmg = director.calc_enemy_damage(BASE_DAMAGE, false)
	else:
		max_hp = BASE_HP * 0.80
		dmg = BASE_DAMAGE * 0.75

	for i: int in range(total):
		var sx: float = origin.x
		var sz: float = origin.z
		if total > 1:
			var ang: float = float(i) * (TAU / float(total))
			sx += cos(ang) * 5.2
			sz += sin(ang) * 5.2
		var d_sq: float = sx * sx + sz * sz
		if d_sq > max_r * max_r:
			var sc: float = max_r / sqrt(d_sq)
			sx *= sc
			sz *= sc
		var sy: float = TerrainMath.get_height(sx, sz)
		var spawn_pos := Vector3(sx, sy, sz)

		# Boss root (2 draw calls total: Ent ArrayMesh + pulsing crimson root-aura QuadMesh).
		var root := Node3D.new()
		root.name = "ElderBark_%d" % i
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.position = spawn_pos

		var ent_mat := StandardMaterial3D.new()
		ent_mat.vertex_color_use_as_albedo = true
		ent_mat.roughness = 0.92
		ent_mat.metallic = 0.0
		ent_mat.albedo_color = Color.WHITE
		ent_mat.emission_enabled = false
		ent_mat.emission = Color(1.0, 0.92, 0.88)
		ent_mat.emission_energy_multiplier = 0.0

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mesh_inst.mesh = _shared_ent_mesh
		mesh_inst.material_override = ent_mat
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh_inst)

		var aura_mat := StandardMaterial3D.new()
		aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		aura_mat.albedo_texture = _shared_aura_tex
		aura_mat.albedo_color = Color(1.0, 0.25, 0.22, 0.72)

		var aura_inst := MeshInstance3D.new()
		aura_inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		aura_inst.mesh = _shared_aura_mesh
		aura_inst.material_override = aura_mat
		aura_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aura_inst.rotation.x = -PI * 0.5
		aura_inst.position.y = AURA_LIFT_Y
		root.add_child(aura_inst)

		add_child(root)

		_bosses.append({
			"root": root,
			"mesh": mesh_inst,
			"ent_mat": ent_mat,
			"aura": aura_inst,
			"aura_mat": aura_mat,
			"pos": spawn_pos,
			"yaw": 0.0,
			"hp": max_hp,
			"max_hp": max_hp,
			"damage": dmg,
			"kb_vx": 0.0,
			"kb_vz": 0.0,
			"flash": 0.0,
			"contact_cd": 0.0,
			"root_cd": 3.5 + float(i) * 1.4,
			"orb_cd": 5.0 + float(i) * 1.1,
			"shock_cd": 7.5 + float(i) * 1.8,
			"spiral_70_done": false,
			"spiral_30_done": false,
			"summon_66_done": false,
			"summon_33_done": false,
			"pending_spirals": 0,
			"alive": true,
		})


func is_any_alive() -> bool:
	for b: Dictionary in _bosses:
		if bool(b.get("alive", false)):
			return true
	return false


func get_hud_info() -> Dictionary:
	var alive_count: int = 0
	var hp_sum: float = 0.0
	var max_hp_sum: float = 0.0
	var first_pos := Vector3.ZERO
	var found_first: bool = false
	for b: Dictionary in _bosses:
		if not bool(b.get("alive", false)):
			continue
		alive_count += 1
		hp_sum += maxf(float(b["hp"]), 0.0)
		max_hp_sum += maxf(float(b["max_hp"]), 1.0)
		if not found_first:
			found_first = true
			first_pos = b["pos"]
	return {
		"active": alive_count > 0,
		"name": BOSS_NAME,
		"hp": hp_sum,
		"max_hp": max_hp_sum,
		"pos": first_pos,
		"alive_count": alive_count,
	}


func step_bosses(
	delta: float,
	player_pos: Vector3,
	player_vel: Vector3,
	hazard_pool: EnemyHazardPool,
	on_player_hit: Callable
) -> void:
	var dt: float = minf(maxf(delta, 0.0), 0.05)
	_sim_time += dt
	var max_r: float = TerrainMath.ARENA_RADIUS - HIT_RADIUS - 1.5
	var max_r_sq: float = max_r * max_r
	var boss_count: int = _bosses.size()

	for i: int in range(boss_count):
		var b: Dictionary = _bosses[i]
		if not bool(b["alive"]):
			continue

		var pos: Vector3 = b["pos"]
		var to_p := Vector3(player_pos.x - pos.x, 0.0, player_pos.z - pos.z)
		var dist_sq: float = to_p.x * to_p.x + to_p.z * to_p.z
		var dist: float = sqrt(dist_sq) if dist_sq > 0.0001 else 0.0
		var dir_x: float = (to_p.x / dist) if dist > 0.01 else 0.0
		var dir_z: float = (to_p.z / dist) if dist > 0.01 else 1.0

		# Soft boss-to-boss separation when boss curses spawn multiple Elder Barks.
		var sep_x: float = 0.0
		var sep_z: float = 0.0
		for j: int in range(boss_count):
			if i == j or not bool(_bosses[j]["alive"]):
				continue
			var op: Vector3 = _bosses[j]["pos"]
			var sx: float = pos.x - op.x
			var sz: float = pos.z - op.z
			var sd_sq: float = sx * sx + sz * sz
			var min_sep: float = HIT_RADIUS * 2.6
			if sd_sq > 0.0001 and sd_sq < min_sep * min_sep:
				var sd: float = sqrt(sd_sq)
				var push: float = (min_sep - sd) / min_sep
				sep_x += (sx / sd) * push * 2.8
				sep_z += (sz / sd) * push * 2.8

		var kb_vx: float = float(b["kb_vx"])
		var kb_vz: float = float(b["kb_vz"])
		var decay_w: float = exp(-KB_DECAY * dt)
		kb_vx *= decay_w
		kb_vz *= decay_w
		b["kb_vx"] = kb_vx
		b["kb_vz"] = kb_vz

		var steer_x: float = dir_x + sep_x
		var steer_z: float = dir_z + sep_z
		var slen_sq: float = steer_x * steer_x + steer_z * steer_z
		var mv_x: float = 0.0
		var mv_z: float = 0.0
		if slen_sq > 0.0001:
			var inv_sl: float = MOVE_SPEED / sqrt(slen_sq)
			mv_x = steer_x * inv_sl
			mv_z = steer_z * inv_sl

		var nx: float = pos.x + (mv_x + kb_vx) * dt
		var nz: float = pos.z + (mv_z + kb_vz) * dt
		var nr_sq: float = nx * nx + nz * nz
		if nr_sq > max_r_sq:
			var sc_ar: float = max_r / sqrt(nr_sq)
			nx *= sc_ar
			nz *= sc_ar
		var ny: float = TerrainMath.get_height(nx, nz)
		pos = Vector3(nx, ny, nz)
		b["pos"] = pos

		var target_yaw: float = atan2(dir_x, dir_z)
		var yaw: float = lerp_angle(float(b["yaw"]), target_yaw, clampf(dt * 5.0, 0.0, 1.0))
		b["yaw"] = yaw

		var root_node: Node3D = b["root"] as Node3D
		if root_node != null:
			root_node.position = pos
			root_node.rotation.y = yaw

		# Hit flash decay & pulsing crimson root aura.
		var flash: float = maxf(float(b["flash"]) - dt, 0.0)
		b["flash"] = flash
		var ent_mat: StandardMaterial3D = b["ent_mat"] as StandardMaterial3D
		if ent_mat != null:
			if flash > 0.0:
				ent_mat.emission_enabled = true
				ent_mat.emission_energy_multiplier = (flash / HIT_FLASH_DURATION) * 1.4
			elif ent_mat.emission_enabled:
				ent_mat.emission_enabled = false
				ent_mat.emission_energy_multiplier = 0.0

		var aura_inst: MeshInstance3D = b["aura"] as MeshInstance3D
		var aura_mat: StandardMaterial3D = b["aura_mat"] as StandardMaterial3D
		if aura_inst != null and aura_mat != null:
			var hp_frac: float = clampf(float(b["hp"]) / maxf(float(b["max_hp"]), 1.0), 0.0, 1.0)
			var pulse_spd: float = 5.5 if hp_frac < 0.5 else 3.2
			var pulse: float = 0.5 + 0.5 * sin(_sim_time * pulse_spd + float(i) * 1.7)
			var asc: float = 0.94 + 0.14 * pulse
			aura_inst.scale = Vector3(asc, asc, 1.0)
			var g_n: Vector3 = TerrainMath.get_normal(pos.x, pos.z)
			var right_a: Vector3 = Vector3.FORWARD.cross(g_n).normalized()
			if right_a.length_squared() < 0.0001:
				right_a = Vector3.RIGHT
			var up_a: Vector3 = g_n.cross(right_a).normalized()
			aura_inst.transform.basis = Basis(right_a * asc, up_a * asc, g_n)
			aura_mat.albedo_color = Color(1.0, 0.16 + 0.10 * pulse, 0.16, 0.52 + 0.28 * pulse)

		# Contact hit check (boss damage -> 50% player Armor efficiency via is_boss_hit = true).
		var contact_cd: float = maxf(float(b["contact_cd"]) - dt, 0.0)
		b["contact_cd"] = contact_cd
		var hit_r: float = HIT_RADIUS + CONTACT_PLAYER_RADIUS
		if contact_cd <= 0.0 and dist_sq <= (hit_r * hit_r) and absf(player_pos.y - pos.y) <= CONTACT_VERT_TOL:
			b["contact_cd"] = CONTACT_COOLDOWN
			if on_player_hit.is_valid():
				on_player_hit.call(float(b["damage"]), pos, true)

		# Ability cooldowns & 3 stepped-terrain-safe patterns.
		var root_cd: float = maxf(float(b["root_cd"]) - dt, 0.0)
		var orb_cd: float = maxf(float(b["orb_cd"]) - dt, 0.0)
		var shock_cd: float = maxf(float(b["shock_cd"]) - dt, 0.0)
		b["root_cd"] = root_cd
		b["orb_cd"] = orb_cd
		b["shock_cd"] = shock_cd

		if hazard_pool != null:
			var pending_sp: int = int(b.get("pending_spirals", 0))
			if pending_sp > 0:
				b["pending_spirals"] = 0
				for _ps: int in range(pending_sp):
					_cast_crimson_orb_spiral(pos, float(b["damage"]) * ORB_DMG_MULT, hazard_pool)
			var hp_ratio: float = clampf(float(b["hp"]) / maxf(float(b["max_hp"]), 1.0), 0.0, 1.0)
			# Pattern A: Radiating Root Lines (10.0 s CD, x1.0 dmg).
			if root_cd <= 0.0 and dist <= 34.0:
				b["root_cd"] = ROOT_LINE_CD
				_cast_radiating_root_lines(pos, player_pos, player_vel, float(b["damage"]), hp_ratio < 0.5, hazard_pool)
			# Pattern B: Crimson Orb Barrage (8.0 s CD, x0.75 dmg).
			if orb_cd <= 0.0 and dist <= 44.0:
				b["orb_cd"] = ORB_BARRAGE_CD
				_cast_crimson_orb_spread(pos, player_pos, player_vel, float(b["damage"]) * ORB_DMG_MULT, hazard_pool)
			# Pattern C: Close Burst Shockwave (12.0 s CD, x1.0 dmg, within 15.0 m).
			if shock_cd <= 0.0 and dist <= SHOCKWAVE_TRIGGER_DIST:
				b["shock_cd"] = SHOCKWAVE_CD
				hazard_pool.spawn_telegraph(
					Vector2(pos.x, pos.z),
					SHOCKWAVE_RADIUS,
					SHOCKWAVE_WINDUP,
					float(b["damage"]),
					COLOR_SHOCKWAVE,
					true
				)


func _cast_radiating_root_lines(
	boss_pos: Vector3,
	player_pos: Vector3,
	player_vel: Vector3,
	dmg: float,
	enraged: bool,
	hazard_pool: EnemyHazardPool
) -> void:
	var pred_pos: Vector3 = player_pos + Vector3(player_vel.x, 0.0, player_vel.z) * 0.45
	var base_dir := Vector3(pred_pos.x - boss_pos.x, 0.0, pred_pos.z - boss_pos.z)
	if base_dir.length_squared() < 0.0001:
		base_dir = Vector3.FORWARD
	else:
		base_dir = base_dir.normalized()

	var base_windup: float = ROOT_LINE_WINDUP_ENRAGED if enraged else ROOT_LINE_WINDUP
	var angles := PackedFloat32Array([0.0, -deg_to_rad(ROOT_LINE_ANGLE_DEG), deg_to_rad(ROOT_LINE_ANGLE_DEG)])
	for ang: float in angles:
		var ray_dir: Vector3 = base_dir.rotated(Vector3.UP, ang)
		for s: int in range(ROOT_LINE_STEPS):
			var dist_step: float = 2.6 + float(s) * ROOT_LINE_STEP_DIST
			var rx: float = boss_pos.x + ray_dir.x * dist_step
			var rz: float = boss_pos.z + ray_dir.z * dist_step
			hazard_pool.spawn_telegraph(
				Vector2(rx, rz),
				ROOT_LINE_RING_RADIUS,
				base_windup + float(s) * ROOT_LINE_STAGGER,
				dmg,
				COLOR_ROOT_LINE,
				true
			)


func _cast_crimson_orb_spread(
	boss_pos: Vector3,
	player_pos: Vector3,
	player_vel: Vector3,
	dmg: float,
	hazard_pool: EnemyHazardPool
) -> void:
	var origin := Vector3(boss_pos.x, boss_pos.y + 2.3, boss_pos.z)
	var dist: float = (player_pos - boss_pos).length()
	var lead_t: float = clampf(dist / ORB_SPEED, 0.0, 1.2) * 0.55
	var aim: Vector3 = player_pos + Vector3(0.0, 1.0, 0.0) + Vector3(player_vel.x, 0.0, player_vel.z) * lead_t
	var base_dir: Vector3 = (aim - origin).normalized()
	if base_dir.length_squared() < 0.0001:
		base_dir = Vector3.FORWARD
	var half: int = ORB_SPREAD_COUNT / 2
	for s_i: int in range(ORB_SPREAD_COUNT):
		var yaw_off: float = deg_to_rad(float(s_i - half) * ORB_SPREAD_ANGLE_DEG)
		var v_dir: Vector3 = base_dir.rotated(Vector3.UP, yaw_off)
		hazard_pool.spawn_orb(
			origin,
			v_dir * ORB_SPEED,
			ORB_RADIUS,
			dmg,
			ORB_LIFETIME,
			COLOR_ORB,
			true,
			ORB_TURN_RATE_RAD
		)


func _cast_crimson_orb_spiral(boss_pos: Vector3, dmg: float, hazard_pool: EnemyHazardPool) -> void:
	var origin := Vector3(boss_pos.x, boss_pos.y + 2.3, boss_pos.z)
	for o_i: int in range(ORB_SPIRAL_COUNT):
		var ang: float = float(o_i) * (TAU / float(ORB_SPIRAL_COUNT)) + _sim_time * 0.5
		var v_dir := Vector3(cos(ang), -0.04, sin(ang)).normalized()
		hazard_pool.spawn_orb(
			origin,
			v_dir * ORB_SPEED,
			ORB_RADIUS,
			dmg,
			ORB_LIFETIME,
			COLOR_ORB,
			true,
			ORB_TURN_RATE_RAD
		)


func damage_boss_in_sphere(
	center: Vector3,
	radius: float,
	damage: float,
	kb_dir: Vector3 = Vector3.ZERO,
	kb_impulse: float = 0.0,
	is_execute: bool = false,
	hazard_pool: EnemyHazardPool = null
) -> Dictionary:
	var result := {
		"hits": 0,
		"kills": 0,
		"damage_dealt": 0.0,
		"killed_pos": Vector3.ZERO,
		"hit_pos": Vector3.ZERO,
	}
	var any_died: bool = false

	for b: Dictionary in _bosses:
		if not bool(b["alive"]):
			continue
		var pos: Vector3 = b["pos"]
		var dx: float = center.x - pos.x
		var dz: float = center.z - pos.z
		var hit_r: float = radius + HIT_RADIUS
		if (dx * dx + dz * dz) > (hit_r * hit_r):
			continue
		if center.y < (pos.y - maxf(radius, 1.5)) or center.y > (pos.y + HEIGHT_TOP + radius):
			continue

		var max_hp: float = maxf(float(b["max_hp"]), 1.0)
		var eff_dmg: float = (max_hp * EXECUTE_MAX_HP_FRAC) if is_execute else maxf(damage, 0.0)
		var prev_frac: float = float(b["hp"]) / max_hp
		var new_hp: float = float(b["hp"]) - eff_dmg
		b["hp"] = new_hp
		b["flash"] = HIT_FLASH_DURATION

		var eff_kb: float = kb_impulse / (1.0 + KB_RES)
		var klen_sq: float = kb_dir.x * kb_dir.x + kb_dir.z * kb_dir.z
		if eff_kb > 0.0 and klen_sq > 0.0001:
			var inv_k: float = eff_kb / sqrt(klen_sq)
			b["kb_vx"] = float(b["kb_vx"]) + kb_dir.x * inv_k
			b["kb_vz"] = float(b["kb_vz"]) + kb_dir.z * inv_k

		result["hits"] = int(result["hits"]) + 1
		result["damage_dealt"] = float(result["damage_dealt"]) + eff_dmg
		result["hit_pos"] = pos + Vector3(0.0, 2.2, 0.0)

		var new_frac: float = new_hp / max_hp

		# Threshold HP triggers (spiral barrages at 70%/30%, add summons at 66%/33%).
		if new_hp > 0.0:
			var resolved_hp: EnemyHazardPool = hazard_pool
			if resolved_hp == null and get_parent() != null:
				resolved_hp = get_parent().get_node_or_null("EnemyHazardPool") as EnemyHazardPool
			if (not bool(b["spiral_70_done"])) and prev_frac > 0.70 and new_frac <= 0.70:
				b["spiral_70_done"] = true
				if resolved_hp != null:
					_cast_crimson_orb_spiral(pos, float(b["damage"]) * ORB_DMG_MULT, resolved_hp)
				else:
					b["pending_spirals"] = int(b.get("pending_spirals", 0)) + 1
			if (not bool(b["spiral_30_done"])) and prev_frac > 0.30 and new_frac <= 0.30:
				b["spiral_30_done"] = true
				if resolved_hp != null:
					_cast_crimson_orb_spiral(pos, float(b["damage"]) * ORB_DMG_MULT, resolved_hp)
				else:
					b["pending_spirals"] = int(b.get("pending_spirals", 0)) + 1
			if (not bool(b["summon_66_done"])) and prev_frac > 0.66 and new_frac <= 0.66:
				b["summon_66_done"] = true
				summon_adds_requested.emit(pos, SUMMON_ADD_COUNT)
			if (not bool(b["summon_33_done"])) and prev_frac > 0.33 and new_frac <= 0.33:
				b["summon_33_done"] = true
				summon_adds_requested.emit(pos, SUMMON_ADD_COUNT)
		else:
			b["alive"] = false
			b["hp"] = 0.0
			any_died = true
			result["kills"] = int(result["kills"]) + 1
			result["killed_pos"] = pos
			var root_node: Node3D = b["root"] as Node3D
			if root_node != null and is_instance_valid(root_node):
				root_node.queue_free()
			b["root"] = null

	if any_died and not is_any_alive():
		all_bosses_defeated.emit()

	return result
