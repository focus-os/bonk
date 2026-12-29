extends SceneTree

const GLADIUS_PATH := "res://assets/models/gladius.glb"
const SOURCE_CANDIDATES: Array[String] = [
	"res://assets/source/skeleton_apose.glb",
	"res://assets/source/skeleton_raw.glb",
	"res://assets/source/human skeleton 3d model.glb",
]
const OUT_DIR := "res://assets/enemies/skeleton"
const TARGET_HEIGHT := 1.80
const FRAMES_PER_CLIP := 12
const CLIP_COUNT := 3
const TOTAL_FRAMES := FRAMES_PER_CLIP * CLIP_COUNT # 36
const ALBEDO_SIZE := 128

const RUN_CANDIDATES: Array[String] = ["Run", "Running", "Run_Forward", "Running_A", "Jog", "Sprint"]
const RUN_EXCLUDED: Array[String] = ["zombie", "carry", "hold", "cast", "fly", "swim", "crouch", "jump", "wall", "polearm", "rifle", "pistol", "_rm"]
const CLIMB_CANDIDATES: Array[String] = ["Climb_Ladder", "Climb_Wall", "Pipe_Climb", "Ladder_Idle"]
const ATTACK_CANDIDATES: Array[String] = ["Zombie_Scratch", "Sword_Regular_A", "Punch_Cross", "Punch_Jab", "One_Hand_Slash_Combo"]


func _init() -> void:
	var ok := _run()
	quit(0 if ok else 1)


func _run() -> bool:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)

	# 1. Load Gladius GLB for Skeleton3D, skin bind poses (true T-pose), and AnimationPlayer.
	var g_doc := GLTFDocument.new()
	var g_state := GLTFState.new()
	var g_err := g_doc.append_from_file(ProjectSettings.globalize_path(GLADIUS_PATH), g_state)
	if g_err != OK:
		printerr("ERROR: Failed to load Gladius GLB: ", g_err)
		return false
	var g_root := g_doc.generate_scene(g_state)
	var sk_nodes := g_root.find_children("*", "Skeleton3D", true, false)
	var ap_nodes := g_root.find_children("*", "AnimationPlayer", true, false)
	var g_mi_nodes := g_root.find_children("*", "MeshInstance3D", true, false)
	if sk_nodes.is_empty() or ap_nodes.is_empty():
		printerr("ERROR: Gladius missing Skeleton3D or AnimationPlayer")
		g_root.free()
		return false

	var g_skel := sk_nodes[0] as Skeleton3D
	var g_anim := ap_nodes[0] as AnimationPlayer
	var g_skin: Skin = (g_mi_nodes[0] as MeshInstance3D).skin if not g_mi_nodes.is_empty() else null

	var bone_count := g_skel.get_bone_count()
	var bone_names: Array[String] = []
	var bone_parents: PackedInt32Array = PackedInt32Array()
	var g_bind_global: Array[Transform3D] = []
	bone_names.resize(bone_count)
	bone_parents.resize(bone_count)
	g_bind_global.resize(bone_count)

	# Extract true T-pose global bind transforms from Skin (avoid baked idle pose in glTF node rest).
	var skin_bind_map := {}
	if g_skin != null:
		for sbi in range(g_skin.get_bind_count()):
			var bname := g_skin.get_bind_name(sbi)
			var bi := g_skin.get_bind_bone(sbi)
			if bi < 0 and bname != "":
				bi = g_skel.find_bone(bname)
			if bi >= 0:
				skin_bind_map[bi] = g_skin.get_bind_pose(sbi).affine_inverse()

	for bi in range(bone_count):
		bone_names[bi] = g_skel.get_bone_name(bi)
		bone_parents[bi] = g_skel.get_bone_parent(bi)
		if skin_bind_map.has(bi):
			g_bind_global[bi] = skin_bind_map[bi]
		else:
			g_bind_global[bi] = g_skel.get_bone_global_rest(bi)

	# Compute Gladius true bind-pose local transforms.
	var g_bind_local: Array[Transform3D] = []
	g_bind_local.resize(bone_count)
	for bi in range(bone_count):
		var p := bone_parents[bi]
		if p >= 0:
			g_bind_local[bi] = g_bind_global[p].affine_inverse() * g_bind_global[bi]
		else:
			g_bind_local[bi] = g_bind_global[bi]

	# Measure Gladius upper-arm rest slope (basis_y vs horizontal) to detect A-pose vs T-pose.
	var b_l_arm := g_skel.find_bone("mixamorigLeftArm")
	var b_l_fore := g_skel.find_bone("mixamorigLeftForeArm")
	var arm_dir: Vector3 = g_bind_global[b_l_arm].basis.y.normalized()
	var g_arm_angle_rad := atan2(arm_dir.y, maxf(absf(arm_dir.x), 0.001))
	var gladius_is_apose := rad_to_deg(g_arm_angle_rad) < -18.0
	var g_hips_idx := g_skel.find_bone("mixamorigHips")
	var g_head_top_idx := g_skel.find_bone("mixamorigHeadTop_End")
	var g_height := maxf(g_bind_global[g_head_top_idx].origin.y if g_head_top_idx >= 0 else 0.96, 0.5)
	var height_scale := TARGET_HEIGHT / g_height

	# 2. Pick source skeleton GLB via globalized path (bypasses .gdignore).
	var chosen_source := ""
	if gladius_is_apose:
		for c in SOURCE_CANDIDATES:
			if FileAccess.file_exists(ProjectSettings.globalize_path(c)):
				chosen_source = c
				break
	else:
		# Prefer raw/T-pose when Gladius bind pose is T-pose; still allow apose if sole source.
		for c in ["res://assets/source/skeleton_raw.glb", "res://assets/source/human skeleton 3d model.glb", "res://assets/source/skeleton_apose.glb"]:
			if FileAccess.file_exists(ProjectSettings.globalize_path(c)):
				chosen_source = c
				break
	if chosen_source == "":
		printerr("ERROR: No source skeleton GLB found in assets/source/")
		g_root.free()
		return false

	var s_doc := GLTFDocument.new()
	var s_state := GLTFState.new()
	var s_err := s_doc.append_from_file(ProjectSettings.globalize_path(chosen_source), s_state)
	if s_err != OK:
		printerr("ERROR: Failed to load skeleton GLB: ", chosen_source, " err=", s_err)
		g_root.free()
		return false
	var s_root := s_doc.generate_scene(s_state)
	var s_mi_nodes := s_root.find_children("*", "MeshInstance3D", true, false)
	if s_mi_nodes.is_empty():
		printerr("ERROR: Skeleton GLB has no MeshInstance3D")
		g_root.free()
		s_root.free()
		return false
	var s_mi := s_mi_nodes[0] as MeshInstance3D
	var s_mesh := s_mi.mesh
	var arrays := s_mesh.surface_get_arrays(0)
	var raw_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var raw_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var raw_uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var raw_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vert_count := raw_verts.size()
	var tri_count := raw_indices.size() / 3

	# 3. Extract & downscale albedo texture to 128x128 nearest-neighbor RGBA8 (strip normal map).
	var s_mat := s_mesh.surface_get_material(0)
	var albedo_saved := false
	if s_mat is StandardMaterial3D:
		var sm := s_mat as StandardMaterial3D
		if sm.albedo_texture != null:
			var a_img := sm.albedo_texture.get_image()
			if a_img != null and not a_img.is_empty():
				if a_img.is_compressed():
					a_img.decompress()
				a_img.convert(Image.FORMAT_RGBA8)
				a_img.resize(ALBEDO_SIZE, ALBEDO_SIZE, Image.INTERPOLATE_NEAREST)
				a_img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/skeleton_albedo.png"))
				albedo_saved = true
	if not albedo_saved:
		var fallback_img := Image.create(ALBEDO_SIZE, ALBEDO_SIZE, false, Image.FORMAT_RGBA8)
		fallback_img.fill(Color(0.88, 0.85, 0.78, 1.0))
		fallback_img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/skeleton_albedo.png"))

	# 4. Normalize skeleton to Y: [0.0..1.80], centered on X=0, Z=0, matching Gladius +Z forward.
	var rmin := Vector3(1e9, 1e9, 1e9)
	var rmax := Vector3(-1e9, -1e9, -1e9)
	for v in raw_verts:
		rmin = rmin.min(v)
		rmax = rmax.max(v)
	var raw_h := maxf(rmax.y - rmin.y, 0.0001)
	var s_scale := TARGET_HEIGHT / raw_h
	var cx := (rmin.x + rmax.x) * 0.5
	var cz := (rmin.z + rmax.z) * 0.5

	var rest_verts := PackedVector3Array()
	rest_verts.resize(vert_count)
	var rest_normals := PackedVector3Array()
	rest_normals.resize(vert_count)
	for i in range(vert_count):
		var v := raw_verts[i]
		rest_verts[i] = Vector3((v.x - cx) * s_scale, (v.y - rmin.y) * s_scale, (v.z - cz) * s_scale)
		rest_normals[i] = raw_normals[i].normalized() if raw_normals.size() == vert_count else Vector3.UP

	# Auto-check forward axis using feet (toes extend toward +Z, matching Gladius).
	var foot_z_sum := 0.0
	var foot_n := 0
	var ankle_z_sum := 0.0
	var ankle_n := 0
	for v in rest_verts:
		if v.y < 0.06:
			foot_z_sum += v.z
			foot_n += 1
		elif v.y >= 0.08 and v.y < 0.22:
			ankle_z_sum += v.z
			ankle_n += 1
	if foot_n > 0 and ankle_n > 0 and (foot_z_sum / foot_n) < (ankle_z_sum / ankle_n):
		for i in range(vert_count):
			rest_verts[i].x = -rest_verts[i].x
			rest_verts[i].z = -rest_verts[i].z
			rest_normals[i].x = -rest_normals[i].x
			rest_normals[i].z = -rest_normals[i].z

	# Measure skeleton arm slope; match to Gladius bind arm slope only if mismatch > 10 deg.
	var skel_sh_y := _slice_avg(rest_verts, 0.14, 0.28, 1.28, 1.56, true).y
	var skel_wr_pt := _slice_avg(rest_verts, 0.72, 0.90, 1.24, 1.56, true)
	var skel_arm_angle := atan2(skel_wr_pt.y - skel_sh_y, maxf(skel_wr_pt.x - 0.21, 0.1))
	var theta := g_arm_angle_rad - skel_arm_angle
	if absf(rad_to_deg(theta)) > 10.0:
		var pivot_x := 0.22
		for i in range(vert_count):
			var p := rest_verts[i]
			if absf(p.x) > pivot_x and p.y > 1.20 and p.y < 1.60:
				var sign_x := 1.0 if p.x >= 0.0 else -1.0
				var dx := absf(p.x) - pivot_x
				var dy := p.y - skel_sh_y
				var c := cos(theta)
				var s := sin(theta)
				var ndx := dx * c - dy * s
				var ndy := dx * s + dy * c
				rest_verts[i] = Vector3(sign_x * (pivot_x + ndx), skel_sh_y + ndy, p.z)
				var n := rest_normals[i]
				var nax := sign_x * n.x
				var n_ndx := nax * c - n.y * s
				var n_ndy := nax * s + n.y * c
				rest_normals[i] = Vector3(sign_x * n_ndx, n_ndy, n.z).normalized()

	# 5. Compute skeleton joint world positions from actual vertex-slice centroids (strict L/R symmetry).
	var joint_pos: Array[Vector3] = []
	joint_pos.resize(bone_count)
	for bi in range(bone_count):
		joint_pos[bi] = g_bind_global[bi].origin * height_scale

	var hips_c := _slice_avg(rest_verts, 0.0, 0.16, 0.88, 1.00, false)
	var spine_c := _slice_avg(rest_verts, 0.0, 0.15, 0.99, 1.12, false)
	var spine1_c := _slice_avg(rest_verts, 0.0, 0.14, 1.12, 1.26, false)
	var spine2_c := _slice_avg(rest_verts, 0.0, 0.16, 1.26, 1.40, false)
	var neck_c := _slice_avg(rest_verts, 0.0, 0.09, 1.45, 1.56, false)
	var head_c := _slice_avg(rest_verts, 0.0, 0.13, 1.56, 1.72, false)
	if hips_c.y < 0.5: hips_c = Vector3(0.0, 0.94, -0.02)
	if spine_c.y < 0.5: spine_c = Vector3(0.0, 1.05, -0.05)
	if spine1_c.y < 0.5: spine1_c = Vector3(0.0, 1.19, -0.06)
	if spine2_c.y < 0.5: spine2_c = Vector3(0.0, 1.33, -0.05)
	if neck_c.y < 0.5: neck_c = Vector3(0.0, 1.50, -0.02)
	if head_c.y < 0.5: head_c = Vector3(0.0, 1.63, 0.02)

	var l_arm_c := _slice_avg(rest_verts, 0.14, 0.28, 1.30, 1.54, true)
	var l_fore_c := _slice_avg(rest_verts, 0.42, 0.56, 1.26, 1.54, true)
	var l_hand_c := _slice_avg(rest_verts, 0.72, 0.86, 1.26, 1.54, true)
	if l_arm_c.x < 0.10: l_arm_c = Vector3(0.20, 1.42, -0.03)
	if l_fore_c.x < 0.30: l_fore_c = Vector3(0.49, 1.42, -0.04)
	if l_hand_c.x < 0.55: l_hand_c = Vector3(0.79, 1.42, -0.03)
	var l_sh_c := Vector3(0.07, l_arm_c.y, lerpf(spine2_c.z, l_arm_c.z, 0.5))

	var l_upleg_c := _slice_avg(rest_verts, 0.06, 0.18, 0.82, 0.96, true)
	var l_leg_c := _slice_avg(rest_verts, 0.05, 0.20, 0.44, 0.62, true)
	var l_foot_c := _slice_avg(rest_verts, 0.05, 0.20, 0.06, 0.18, true)
	var l_toe_c := _toe_avg(rest_verts, 0.05, 0.22, 0.08, l_foot_c.z + 0.02)
	if l_upleg_c.x < 0.04: l_upleg_c = Vector3(0.12, 0.89, -0.01)
	if l_leg_c.x < 0.04: l_leg_c = Vector3(0.13, 0.52, 0.05)
	if l_foot_c.x < 0.04: l_foot_c = Vector3(0.12, 0.11, -0.04)
	if l_toe_c.x < 0.04: l_toe_c = Vector3(0.12, 0.03, 0.08)
	var l_toe_end := Vector3(l_toe_c.x, 0.02, maxf(l_toe_c.z + 0.05, 0.14))

	# Assign exact symmetric positions to every core Mixamo bone.
	_set_pos(g_skel, joint_pos, "root", Vector3.ZERO)
	_set_pos(g_skel, joint_pos, "mixamorigHips", Vector3(0.0, hips_c.y, hips_c.z))
	_set_pos(g_skel, joint_pos, "mixamorigSpine", Vector3(0.0, spine_c.y, spine_c.z))
	_set_pos(g_skel, joint_pos, "mixamorigSpine1", Vector3(0.0, spine1_c.y, spine1_c.z))
	_set_pos(g_skel, joint_pos, "mixamorigSpine2", Vector3(0.0, spine2_c.y, spine2_c.z))
	_set_pos(g_skel, joint_pos, "mixamorigNeck", Vector3(0.0, neck_c.y, neck_c.z))
	_set_pos(g_skel, joint_pos, "mixamorigHead", Vector3(0.0, head_c.y, head_c.z))
	_set_pos(g_skel, joint_pos, "mixamorigHeadTop_End", Vector3(0.0, TARGET_HEIGHT, head_c.z))

	_set_pos_lr(g_skel, joint_pos, "LeftShoulder", "RightShoulder", l_sh_c)
	_set_pos_lr(g_skel, joint_pos, "LeftArm", "RightArm", l_arm_c)
	_set_pos_lr(g_skel, joint_pos, "LeftForeArm", "RightForeArm", l_fore_c)
	_set_pos_lr(g_skel, joint_pos, "LeftHand", "RightHand", l_hand_c)
	_set_pos_lr(g_skel, joint_pos, "LeftUpLeg", "RightUpLeg", l_upleg_c)
	_set_pos_lr(g_skel, joint_pos, "LeftLeg", "RightLeg", l_leg_c)
	_set_pos_lr(g_skel, joint_pos, "LeftFoot", "RightFoot", l_foot_c)
	_set_pos_lr(g_skel, joint_pos, "LeftToeBase", "RightToeBase", l_toe_c)
	_set_pos_lr(g_skel, joint_pos, "LeftToe_End", "RightToe_End", l_toe_end)

	# Build skeleton bind global & local transforms keeping Gladius's orthonormal bind bases.
	var s_bind_global: Array[Transform3D] = []
	var s_bind_inv: Array[Transform3D] = []
	var s_bind_local: Array[Transform3D] = []
	s_bind_global.resize(bone_count)
	s_bind_inv.resize(bone_count)
	s_bind_local.resize(bone_count)
	for bi in range(bone_count):
		s_bind_global[bi] = Transform3D(g_bind_global[bi].basis.orthonormalized(), joint_pos[bi])
		s_bind_inv[bi] = s_bind_global[bi].affine_inverse()
	for bi in range(bone_count):
		var p := bone_parents[bi]
		if p >= 0:
			s_bind_local[bi] = s_bind_inv[p] * s_bind_global[bi]
		else:
			s_bind_local[bi] = s_bind_global[bi]

	# 6. Assign deterministic 4-influence region-based skin weights (zero root, sum == 1.0).
	var b_hips := g_skel.find_bone("mixamorigHips")
	var b_spine := g_skel.find_bone("mixamorigSpine")
	var b_spine1 := g_skel.find_bone("mixamorigSpine1")
	var b_spine2 := g_skel.find_bone("mixamorigSpine2")
	var b_neck := g_skel.find_bone("mixamorigNeck")
	var b_head := g_skel.find_bone("mixamorigHead")
	var b_l_sh := g_skel.find_bone("mixamorigLeftShoulder")
	var b_r_sh := g_skel.find_bone("mixamorigRightShoulder")
	var b_l_ar := g_skel.find_bone("mixamorigLeftArm")
	var b_r_ar := g_skel.find_bone("mixamorigRightArm")
	var b_l_fo := g_skel.find_bone("mixamorigLeftForeArm")
	var b_r_fo := g_skel.find_bone("mixamorigRightForeArm")
	var b_l_ha := g_skel.find_bone("mixamorigLeftHand")
	var b_r_ha := g_skel.find_bone("mixamorigRightHand")
	var b_l_ul := g_skel.find_bone("mixamorigLeftUpLeg")
	var b_r_ul := g_skel.find_bone("mixamorigRightUpLeg")
	var b_l_lg := g_skel.find_bone("mixamorigLeftLeg")
	var b_r_lg := g_skel.find_bone("mixamorigRightLeg")
	var b_l_ft := g_skel.find_bone("mixamorigLeftFoot")
	var b_r_ft := g_skel.find_bone("mixamorigRightFoot")
	var b_l_to := g_skel.find_bone("mixamorigLeftToeBase")
	var b_r_to := g_skel.find_bone("mixamorigRightToeBase")

	var w_bones: Array[PackedInt32Array] = []
	var w_vals: Array[PackedFloat32Array] = []
	w_bones.resize(vert_count)
	w_vals.resize(vert_count)

	var root_idx := g_skel.find_bone("root")
	var shoulder_x := l_arm_c.x
	var elbow_x := l_fore_c.x
	var wrist_x := l_hand_c.x
	var hip_y := l_upleg_c.y
	var knee_y := l_leg_c.y
	var ankle_y := l_foot_c.y
	var toe_z := l_foot_c.z + 0.045
	var arm_y_min := minf(l_arm_c.y, l_hand_c.y) - 0.19
	var arm_y_max := maxf(l_arm_c.y, l_hand_c.y) + 0.14

	for vid in range(vert_count):
		var p := rest_verts[vid]
		var ax := absf(p.x)
		var is_left := p.x >= 0.0
		var pairs: Array = [] # [[bone, weight], ...]

		if p.y >= neck_c.y - 0.01 and ax < 0.15:
			# Head / Neck
			var t := _smooth(neck_c.y - 0.01, head_c.y - 0.03, p.y)
			pairs.append([b_neck, 1.0 - t])
			pairs.append([b_head, t])
		elif ax >= shoulder_x - 0.03 and p.y >= arm_y_min and p.y <= arm_y_max:
			# Arms (Shoulder -> Arm -> ForeArm -> Hand)
			var b_sh := b_l_sh if is_left else b_r_sh
			var b_ar := b_l_ar if is_left else b_r_ar
			var b_fo := b_l_fo if is_left else b_r_fo
			var b_ha := b_l_ha if is_left else b_r_ha
			if ax < shoulder_x + 0.04:
				var t := _smooth(shoulder_x - 0.03, shoulder_x + 0.04, ax)
				pairs.append([b_sh, 1.0 - t])
				pairs.append([b_ar, t])
			elif ax < elbow_x - 0.06:
				pairs.append([b_ar, 1.0])
			elif ax < elbow_x + 0.06:
				var t := _smooth(elbow_x - 0.06, elbow_x + 0.06, ax)
				pairs.append([b_ar, 1.0 - t])
				pairs.append([b_fo, t])
			elif ax < wrist_x - 0.05:
				pairs.append([b_fo, 1.0])
			elif ax < wrist_x + 0.05:
				var t := _smooth(wrist_x - 0.05, wrist_x + 0.05, ax)
				pairs.append([b_fo, 1.0 - t])
				pairs.append([b_ha, t])
			else:
				pairs.append([b_ha, 1.0])
		elif p.y < hip_y - 0.02:
			# Legs (UpLeg -> Leg -> Foot -> ToeBase)
			var b_ul := b_l_ul if is_left else b_r_ul
			var b_lg := b_l_lg if is_left else b_r_lg
			var b_ft := b_l_ft if is_left else b_r_ft
			var b_to := b_l_to if is_left else b_r_to
			if p.y > knee_y + 0.06:
				pairs.append([b_ul, 1.0])
			elif p.y > knee_y - 0.06:
				var t := _smooth(knee_y + 0.06, knee_y - 0.06, p.y)
				pairs.append([b_ul, 1.0 - t])
				pairs.append([b_lg, t])
			elif p.y > ankle_y + 0.04:
				pairs.append([b_lg, 1.0])
			elif p.y > ankle_y - 0.04:
				var t := _smooth(ankle_y + 0.04, ankle_y - 0.04, p.y)
				pairs.append([b_lg, 1.0 - t])
				pairs.append([b_ft, t])
			else:
				var t := _smooth(toe_z - 0.03, toe_z + 0.04, p.z)
				pairs.append([b_ft, 1.0 - t])
				pairs.append([b_to, t])
		else:
			# Pelvis & Spine / Ribcage
			if p.y < hips_c.y + 0.06:
				var t := _smooth(hips_c.y - 0.03, hips_c.y + 0.06, p.y)
				pairs.append([b_hips, 1.0 - t])
				pairs.append([b_spine, t])
			elif p.y < spine1_c.y:
				var t := _smooth(spine_c.y, spine1_c.y, p.y)
				pairs.append([b_spine, 1.0 - t])
				pairs.append([b_spine1, t])
			elif p.y < spine2_c.y:
				var t := _smooth(spine1_c.y, spine2_c.y, p.y)
				pairs.append([b_spine1, 1.0 - t])
				pairs.append([b_spine2, t])
			else:
				var t := _smooth(spine2_c.y + 0.06, neck_c.y, p.y)
				pairs.append([b_spine2, 1.0 - t])
				pairs.append([b_neck, t])

		# Pack up to 4 influences, normalize strictly to 1.0, assert no root weight.
		pairs.sort_custom(func(a, b): return a[1] > b[1])
		var bi4 := PackedInt32Array([b_hips, b_hips, b_hips, b_hips])
		var wi4 := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		var sum_w := 0.0
		var n_inf := mini(pairs.size(), 4)
		for k in range(n_inf):
			var b_id: int = int(pairs[k][0])
			var w_v: float = maxf(float(pairs[k][1]), 0.0)
			if b_id == root_idx or b_id < 0:
				printerr("ERROR: Invalid/root bone weight assigned to vertex ", vid)
				g_root.free()
				s_root.free()
				return false
			bi4[k] = b_id
			wi4[k] = w_v
			sum_w += w_v
		if sum_w <= 0.0001:
			printerr("ERROR: Zero total skin weight on vertex ", vid)
			g_root.free()
			s_root.free()
			return false
		var inv_sw := 1.0 / sum_w
		var check_sum := 0.0
		for k in range(4):
			wi4[k] *= inv_sw
			check_sum += wi4[k]
		if check_sum < 0.999 or check_sum > 1.001:
			printerr("ERROR: Weight sum out of range [0.999, 1.001] at vid=", vid, " sum=", check_sum)
			g_root.free()
			s_root.free()
			return false
		w_bones[vid] = bi4
		w_vals[vid] = wi4

	# 7. Pick 3 clips from Gladius's AnimationPlayer.
	var run_clip := _pick_clip(g_anim, RUN_CANDIDATES, RUN_EXCLUDED)
	var climb_clip := _pick_clip(g_anim, CLIMB_CANDIDATES)
	var attack_clip := _pick_clip(g_anim, ATTACK_CANDIDATES)
	if run_clip == "" or attack_clip == "":
		printerr("ERROR: Missing required clips on Gladius (run=", run_clip, " attack=", attack_clip, ")")
		g_root.free()
		s_root.free()
		return false
	if climb_clip == "":
		climb_clip = run_clip
	var clip_names: Array[String] = [run_clip, climb_clip, attack_clip]

	# Precompute rest edge lengths (skip degenerate micro-edges < 0.005 m).
	var edges_a := PackedInt32Array()
	var edges_b := PackedInt32Array()
	var rest_edge_len := PackedFloat32Array()
	var seen_edges := {}
	for t in range(0, raw_indices.size(), 3):
		var ia := raw_indices[t]
		var ib := raw_indices[t + 1]
		var ic := raw_indices[t + 2]
		for pair in [[ia, ib], [ib, ic], [ic, ia]]:
			var u: int = mini(pair[0], pair[1])
			var v: int = maxi(pair[0], pair[1])
			var key := (u << 16) | v
			if not seen_edges.has(key):
				seen_edges[key] = true
				var el := rest_verts[u].distance_to(rest_verts[v])
				if el >= 0.005:
					edges_a.append(u)
					edges_b.append(v)
					rest_edge_len.append(el)

	# 8. Evaluate all 36 frames using rotation tracks + height-scaled Hips vertical offset ONLY.
	var all_poses: Array[PackedVector3Array] = []
	all_poses.resize(TOTAL_FRAMES)
	var bbox_min := Vector3(1e9, 1e9, 1e9)
	var bbox_max := Vector3(-1e9, -1e9, -1e9)
	var global_min_y := 1e9
	var global_max_y := -1e9
	var max_stretch := 1.0
	var worst_info := ""
	var clip0_hand_y_sum := 0.0
	var clip0_shoulder_y_sum := 0.0

	var pose_global: Array[Transform3D] = []
	var skin_mats: Array[Transform3D] = []
	pose_global.resize(bone_count)
	skin_mats.resize(bone_count)

	for ci in range(CLIP_COUNT):
		var cname := clip_names[ci]
		var anim := g_anim.get_animation(cname)
		var rot_tracks := {}
		var hips_pos_track := -1
		for ti in range(anim.get_track_count()):
			var tp := str(anim.track_get_path(ti))
			var col := tp.rfind(":")
			if col < 0:
				continue
			var bname := tp.substr(col + 1)
			var bi := g_skel.find_bone(bname)
			if bi < 0:
				continue
			if anim.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
				rot_tracks[bi] = ti
			elif anim.track_get_type(ti) == Animation.TYPE_POSITION_3D and bi == g_hips_idx:
				hips_pos_track = ti

		var g_hips_rest_y := g_bind_global[g_hips_idx].origin.y if g_hips_idx >= 0 else 0.48

		for f in range(FRAMES_PER_CLIP):
			var row := ci * FRAMES_PER_CLIP + f
			var t_sec := (float(f) / float(FRAMES_PER_CLIP)) * anim.length

			for bi in range(bone_count):
				var p := bone_parents[bi]
				var q: Quaternion
				if bi != root_idx and rot_tracks.has(bi):
					q = anim.rotation_track_interpolate(rot_tracks[bi], t_sec).normalized()
				else:
					q = s_bind_local[bi].basis.get_rotation_quaternion().normalized()
				var orig: Vector3 = s_bind_local[bi].origin
				var local_xf := Transform3D(Basis(q), orig)
				var g_xf: Transform3D = (pose_global[p] * local_xf) if p >= 0 else local_xf
				if bi == g_hips_idx and hips_pos_track >= 0 and p >= 0:
					# Evaluate Gladius Hips world Y delta and apply vertical bounce only.
					var h_pos_local := anim.position_track_interpolate(hips_pos_track, t_sec)
					var g_h_world_y := (pose_global[p] * h_pos_local).y
					var dy := (g_h_world_y - g_hips_rest_y) * height_scale
					# Clamp vertical bounce gently for stability on ladder/scramble clips.
					dy = clampf(dy, -0.25, 0.25)
					g_xf.origin = Vector3(joint_pos[bi].x, joint_pos[bi].y + dy, joint_pos[bi].z)
				pose_global[bi] = g_xf
				skin_mats[bi] = pose_global[bi] * s_bind_inv[bi]

			if ci == 0:
				clip0_hand_y_sum += (pose_global[b_l_ha].origin.y + pose_global[b_r_ha].origin.y) * 0.5
				clip0_shoulder_y_sum += (pose_global[b_l_ar].origin.y + pose_global[b_r_ar].origin.y) * 0.5

			var pose := PackedVector3Array()
			pose.resize(vert_count)
			for vid in range(vert_count):
				var bi4 := w_bones[vid]
				var wi4 := w_vals[vid]
				var rv := rest_verts[vid]
				var pv := Vector3.ZERO
				for k in range(4):
					var w := wi4[k]
					if w > 0.0:
						pv += (skin_mats[bi4[k]] * rv) * w
				pose[vid] = pv
				bbox_min = bbox_min.min(pv)
				bbox_max = bbox_max.max(pv)
				if pv.y < global_min_y: global_min_y = pv.y
				if pv.y > global_max_y: global_max_y = pv.y
			all_poses[row] = pose

			# Check edge stretch ratio across non-degenerate edges.
			for ei in range(edges_a.size()):
				var u := edges_a[ei]
				var v := edges_b[ei]
				var rl := rest_edge_len[ei]
				var pl := pose[u].distance_to(pose[v])
				var ratio := pl / rl
				if ratio > max_stretch:
					max_stretch = ratio
					worst_info = "clip=%s f=%d u=%d(%s,y=%.2f,x=%.2f) v=%d(%s,y=%.2f,x=%.2f) rest=%.3f posed=%.3f" % [
						cname, f,
						u, bone_names[w_bones[u][0]], rest_verts[u].y, rest_verts[u].x,
						v, bone_names[w_bones[v][0]], rest_verts[v].y, rest_verts[v].x,
						rl, pl
					]

	# 9. Sanity assertions (fail hard on any violation).
	var clip0_avg_hand_y := clip0_hand_y_sum / float(FRAMES_PER_CLIP)
	var clip0_avg_shoulder_y := clip0_shoulder_y_sum / float(FRAMES_PER_CLIP)
	if clip0_avg_hand_y >= clip0_avg_shoulder_y:
		printerr("ERROR: Clip 0 arms-down check failed! clip=%s avg_hand_y=%.3f >= avg_shoulder_y=%.3f" % [
			clip_names[0], clip0_avg_hand_y, clip0_avg_shoulder_y
		])
		g_root.free()
		s_root.free()
		return false
	if global_min_y < -0.18 or global_max_y > 2.35 or max_stretch > 2.2:
		printerr("ERROR: Sanity check failed! min_y=%.3f max_y=%.3f max_stretch=%.3f worst=[%s]" % [
			global_min_y, global_max_y, max_stretch, worst_info
		])
		g_root.free()
		s_root.free()
		return false

	# 10. Quantize VAT (vert_count x 36, RGBA8) and save outputs.
	bbox_min -= Vector3(0.01, 0.01, 0.01)
	bbox_max += Vector3(0.01, 0.01, 0.01)
	var bbox_size := Vector3(
		maxf(bbox_max.x - bbox_min.x, 0.01),
		maxf(bbox_max.y - bbox_min.y, 0.01),
		maxf(bbox_max.z - bbox_min.z, 0.01)
	)
	var inv_size := Vector3(1.0 / bbox_size.x, 1.0 / bbox_size.y, 1.0 / bbox_size.z)

	var vat_img := Image.create(vert_count, TOTAL_FRAMES, false, Image.FORMAT_RGBA8)
	for row in range(TOTAL_FRAMES):
		var pose := all_poses[row]
		for vid in range(vert_count):
			var rel := (pose[vid] - bbox_min) * inv_size
			vat_img.set_pixel(vid, row, Color(
				clampf(rel.x, 0.0, 1.0),
				clampf(rel.y, 0.0, 1.0),
				clampf(rel.z, 0.0, 1.0),
				1.0
			))
	vat_img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/skeleton_vat.png"))

	# Write explicit lossless no-mipmap .import file so ETC2/ASTC never corrupts VAT positions.
	var vat_import := """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/enemies/skeleton/skeleton_vat.png"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
	var imp_file := FileAccess.open(OUT_DIR + "/skeleton_vat.png.import", FileAccess.WRITE)
	if imp_file == null:
		printerr("ERROR: Could not write skeleton_vat.png.import")
		g_root.free()
		s_root.free()
		return false
	imp_file.store_string(vat_import)
	imp_file.close()

	# Build static LOD0 ArrayMesh with UV2.x = (vid + 0.5) / vert_count, zero skin/bones.
	var uv2 := PackedVector2Array()
	uv2.resize(vert_count)
	var inv_w := 1.0 / float(vert_count)
	for vid in range(vert_count):
		uv2[vid] = Vector2((float(vid) + 0.5) * inv_w, 0.0)

	var out_arrays: Array = []
	out_arrays.resize(Mesh.ARRAY_MAX)
	out_arrays[Mesh.ARRAY_VERTEX] = rest_verts
	out_arrays[Mesh.ARRAY_NORMAL] = rest_normals
	out_arrays[Mesh.ARRAY_TEX_UV] = raw_uvs
	out_arrays[Mesh.ARRAY_TEX_UV2] = uv2
	out_arrays[Mesh.ARRAY_INDEX] = raw_indices

	var out_mesh := ArrayMesh.new()
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays)
	out_mesh.custom_aabb = AABB(bbox_min, bbox_size)
	var save_err := ResourceSaver.save(out_mesh, OUT_DIR + "/skeleton_lod0.res")
	if save_err != OK:
		printerr("ERROR: Failed to save skeleton_lod0.res: ", save_err)
		g_root.free()
		s_root.free()
		return false

	var meta := {
		"chosen_source": chosen_source,
		"clips": clip_names,
		"bbox_min": [bbox_min.x, bbox_min.y, bbox_min.z],
		"bbox_size": [bbox_size.x, bbox_size.y, bbox_size.z],
		"vert_count": vert_count,
		"tri_count": tri_count,
		"frame_count": TOTAL_FRAMES,
		"clip_starts": [0, 12, 24],
		"clip_lengths": [12, 12, 12],
	}
	var meta_file := FileAccess.open(OUT_DIR + "/skeleton_vat_meta.json", FileAccess.WRITE)
	if meta_file == null:
		printerr("ERROR: Could not write skeleton_vat_meta.json")
		g_root.free()
		s_root.free()
		return false
	meta_file.store_string(JSON.stringify(meta, "\t") + "\n")
	meta_file.close()

	var vat_kb := float(vert_count * TOTAL_FRAMES * 4) / 1024.0
	print("[BakeSkeletonVAT] chosen_source=%s clips=%s tris=%d verts=%d vat_kb=%.1f min_y=%.3f max_y=%.3f max_stretch=%.3f clip0_hand_y=%.3f clip0_shoulder_y=%.3f" % [
		chosen_source, str(clip_names), tri_count, vert_count, vat_kb, global_min_y, global_max_y, max_stretch, clip0_avg_hand_y, clip0_avg_shoulder_y
	])

	g_root.free()
	s_root.free()
	return true


func _pick_clip(ap: AnimationPlayer, candidates: Array[String], excluded: Array[String] = []) -> String:
	for c in candidates:
		if ap.has_animation(c) and not _is_excluded(c, excluded):
			return c
	var all_list := ap.get_animation_list()
	for c in candidates:
		var cl := c.to_lower()
		for n in all_list:
			if cl in n.to_lower() and not _is_excluded(n, excluded):
				return n
	return ""


func _is_excluded(name: String, excluded: Array[String]) -> bool:
	var nl := name.to_lower()
	for ex in excluded:
		if ex in nl:
			return true
	return false


func _slice_avg(verts: PackedVector3Array, min_ax: float, max_ax: float, min_y: float, max_y: float, positive_x_only: bool) -> Vector3:
	var sum := Vector3.ZERO
	var cnt := 0
	for v in verts:
		if positive_x_only and v.x <= 0.0:
			continue
		var ax := absf(v.x)
		if ax >= min_ax and ax <= max_ax and v.y >= min_y and v.y <= max_y:
			sum += v
			cnt += 1
	return (sum / float(cnt)) if cnt > 0 else Vector3.ZERO


func _toe_avg(verts: PackedVector3Array, min_ax: float, max_ax: float, max_y: float, min_z: float) -> Vector3:
	var sum := Vector3.ZERO
	var cnt := 0
	for v in verts:
		if v.x > 0.0 and v.x >= min_ax and v.x <= max_ax and v.y <= max_y and v.z >= min_z:
			sum += v
			cnt += 1
	return (sum / float(cnt)) if cnt > 0 else Vector3.ZERO


func _set_pos(sk: Skeleton3D, arr: Array[Vector3], name: String, pos: Vector3) -> void:
	var bi := sk.find_bone(name)
	if bi >= 0:
		arr[bi] = pos


func _set_pos_lr(sk: Skeleton3D, arr: Array[Vector3], l_suffix: String, r_suffix: String, l_pos: Vector3) -> void:
	_set_pos(sk, arr, "mixamorig" + l_suffix, l_pos)
	_set_pos(sk, arr, "mixamorig" + r_suffix, Vector3(-l_pos.x, l_pos.y, l_pos.z))


func _smooth(e0: float, e1: float, x: float) -> float:
	if absf(e1 - e0) < 0.00001:
		return 1.0 if x >= e1 else 0.0
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
