class_name EnemyVatBaker
extends RefCounted

const ARCH_SWARMER: int = 0
const ARCH_MAGE: int = 1
const ARCH_BRUTE: int = 2
const ARCH_ELITE: int = 3
const ARCH_GHOST: int = 4
const ARCH_COUNT: int = 5

const FPS: float = 12.0
const ARCH_FRAMES: Array[int] = [36, 48, 48, 60, 24]

# Bone slots used by procedural articulated PS1 rigs.
const B_PELVIS: int = 0
const B_TORSO: int = 1
const B_HEAD: int = 2
const B_ARM_L: int = 3
const B_ARM_R: int = 4
const B_LEG_L: int = 5
const B_LEG_R: int = 6
const B_EXTRA: int = 7

# Shared 16-entry palette LUT tinting the grayscale PS1 detail swatch.
static func get_palette_lut() -> PackedColorArray:
	return PackedColorArray([
		Color.html("#FFF7E4"), # 0: bright ivory skeleton
		Color.html("#57E84B"), # 1: vivid emerald-lime goblin
		Color.html("#38F2D6"), # 2: electric cyan-mint slime
		Color.html("#C9A6F5"), # 3: pale violet-bone ghoul
		Color.html("#FFC928"), # 4: golden-amber bee
		Color.html("#FF5D2A"), # 5: crimson-orange strong goblin
		Color.html("#6D89B0"), # 6: slate-rune golem / stone golem
		Color.html("#D6E6F5"), # 7: gleaming steel armored skeleton
		Color.html("#FF29A8"), # 8: neon warning-magenta boomer spider
		Color.html("#B03042"), # 9: heavy iron-crimson goblin tank
		Color.html("#5AF6FF"), # 10: spectral cyan ghost
		Color.html("#C28FFF"), # 11: spectral violet ghost
		Color.html("#FF4569"), # 12: spectral crimson ghost / chunkham ember
		Color.html("#6478FF"), # 13: vivid indigo mage
		Color.html("#FF3D68"), # 14: vivid crimson mage
		Color.html("#FFF5FA"), # 15: pale frost accent
	])


# Shared 8-entry emissive rim LUT for elite modifiers & telegraphs (1.35x HDR-vivid).
static func get_elite_rim_lut() -> PackedColorArray:
	return PackedColorArray([
		Color(0.0, 0.0, 0.0, 1.0), # 0: none
		Color(0.27, 1.24, 1.35, 1.0), # 1: cyan (Overshield)
		Color(0.61, 1.35, 0.34, 1.0), # 2: lime (Haste)
		Color(1.35, 0.76, 0.19, 1.0), # 3: orange (Exploder)
		Color(1.35, 0.27, 0.30, 1.0), # 4: crimson (Cursed / Miniboss)
		Color(1.28, 0.38, 1.35, 1.0), # 5: arcane magenta
		Color(0.57, 0.92, 1.35, 1.0), # 6: storm blue
		Color(1.35, 1.19, 0.41, 1.0), # 7: royal gold
	])


static func bake_all() -> Dictionary:
	var albedo_tex: ImageTexture = _bake_shared_albedo_swatch()
	var archetypes: Array[Dictionary] = []
	var total_vat_bytes: int = 0
	for arch: int in range(ARCH_COUNT):
		var data: Dictionary
		if arch == ARCH_SWARMER:
			data = _load_swarmer_lod0()
			if data.is_empty():
				data = _bake_archetype(arch)
		else:
			data = _bake_archetype(arch)
		archetypes.append(data)
		total_vat_bytes += int(data["vat_bytes"])
	return {
		"albedo_tex": albedo_tex,
		"archetypes": archetypes,
		"total_vat_bytes": total_vat_bytes,
	}


static func _load_swarmer_lod0() -> Dictionary:
	const BASE_DIR: String = "res://assets/enemies/skeleton"
	var mesh_path: String = BASE_DIR + "/skeleton_lod0.res"
	var vat_path: String = BASE_DIR + "/skeleton_vat.png"
	var albedo_path: String = BASE_DIR + "/skeleton_albedo.png"
	var meta_path: String = BASE_DIR + "/skeleton_vat_meta.json"
	if not (FileAccess.file_exists(meta_path) and ResourceLoader.exists(mesh_path) and ResourceLoader.exists(vat_path) and ResourceLoader.exists(albedo_path)):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if not (parsed is Dictionary):
		return {}
	var meta: Dictionary = parsed as Dictionary
	var mesh: ArrayMesh = load(mesh_path) as ArrayMesh
	var vat_tex: Texture2D = load(vat_path) as Texture2D
	var albedo_tex: Texture2D = load(albedo_path) as Texture2D
	if mesh == null or vat_tex == null or albedo_tex == null:
		return {}
	var bmin_arr: Array = meta.get("bbox_min", [-1.0, 0.0, -1.0])
	var bsize_arr: Array = meta.get("bbox_size", [2.0, 2.0, 2.0])
	var bbox_min := Vector3(float(bmin_arr[0]), float(bmin_arr[1]), float(bmin_arr[2]))
	var bbox_size := Vector3(float(bsize_arr[0]), float(bsize_arr[1]), float(bsize_arr[2]))
	var vert_count: int = int(meta.get("vert_count", 0))
	var frame_count: int = int(meta.get("frame_count", 0))
	var tri_count: int = int(meta.get("tri_count", 0))
	return {
		"mesh": mesh,
		"vat_tex": vat_tex,
		"albedo_tex": albedo_tex,
		"bbox_min": bbox_min,
		"bbox_size": bbox_size,
		"vert_count": vert_count,
		"tri_count": tri_count,
		"frame_count": frame_count,
		"vat_bytes": vert_count * frame_count * 4,
	}


# One shared crisp 64x64 RGBA8 grayscale/detail PS1 swatch (4 UV bands x 16px tall).
static func _bake_shared_albedo_swatch() -> ImageTexture:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		var band: int = y >> 4
		for x: int in range(64):
			var h: int = ((x * 374761393 + y * 668265263) ^ (x * y * 127)) & 255
			var grain: float = (float(h) / 255.0 - 0.5) * 0.10
			var lum: float = 0.85
			if band == 0:
				# Bright bone / skin / crown highlight with subtle pixel grain.
				var bayer: float = 0.03 if ((x + y) & 1) == 0 else -0.02
				lum = 0.94 + grain * 0.8 + bayer
			elif band == 1:
				# Mid cloth / armor / stone with crisp block-weave mortar lines.
				var seam: float = -0.16 if (x % 16 == 0 or y % 8 == 0) else 0.0
				var bevel: float = 0.06 if (x % 16 == 1 or y % 8 == 1) else 0.0
				lum = 0.72 + grain + seam + bevel
			elif band == 2:
				# Dark leather / joint / recessed trim.
				var stitch: float = 0.09 if (y % 4 == 0 and x % 8 < 3) else 0.0
				lum = 0.36 + grain * 0.7 + stitch
			else:
				# Accent row: left half dark socket/trim, right half crisp bright core/eye.
				lum = (0.14 + grain * 0.25) if x < 32 else (1.0)
			lum = clampf(lum, 0.08, 1.0)
			img.set_pixel(x, y, Color(lum, lum, lum, 1.0))
	return ImageTexture.create_from_image(img)


static func _bake_archetype(arch: int) -> Dictionary:
	var b := _MeshBuilder.new()
	var pivots: Array[Vector3] = _build_archetype_mesh(arch, b)
	var frame_count: int = ARCH_FRAMES[arch]
	var vert_count: int = b.verts.size()
	var tri_count: int = b.indices.size() / 3

	var all_poses: Array[PackedVector3Array] = []
	all_poses.resize(frame_count)

	var bbox_min := Vector3(1e9, 1e9, 1e9)
	var bbox_max := Vector3(-1e9, -1e9, -1e9)

	for f: int in range(frame_count):
		var bone_xf: Array[Transform3D] = _eval_pose(arch, f, frame_count, pivots)
		var pose := PackedVector3Array()
		pose.resize(vert_count)
		for vid: int in range(vert_count):
			var bid: int = b.bones[vid]
			var v: Vector3 = bone_xf[bid] * b.verts[vid]
			pose[vid] = v
			if v.x < bbox_min.x: bbox_min.x = v.x
			if v.y < bbox_min.y: bbox_min.y = v.y
			if v.z < bbox_min.z: bbox_min.z = v.z
			if v.x > bbox_max.x: bbox_max.x = v.x
			if v.y > bbox_max.y: bbox_max.y = v.y
			if v.z > bbox_max.z: bbox_max.z = v.z
		all_poses[f] = pose

	bbox_min -= Vector3(0.01, 0.01, 0.01)
	bbox_max += Vector3(0.01, 0.01, 0.01)
	var bbox_size := Vector3(
		maxf(bbox_max.x - bbox_min.x, 0.01),
		maxf(bbox_max.y - bbox_min.y, 0.01),
		maxf(bbox_max.z - bbox_min.z, 0.01)
	)
	var inv_size := Vector3(1.0 / bbox_size.x, 1.0 / bbox_size.y, 1.0 / bbox_size.z)

	var vat_img: Image = Image.create(vert_count, frame_count, false, Image.FORMAT_RGBA8)
	for f: int in range(frame_count):
		var pose: PackedVector3Array = all_poses[f]
		for vid: int in range(vert_count):
			var rel: Vector3 = (pose[vid] - bbox_min) * inv_size
			vat_img.set_pixel(
				vid, f,
				Color(clampf(rel.x, 0.0, 1.0), clampf(rel.y, 0.0, 1.0), clampf(rel.z, 0.0, 1.0), 1.0)
			)

	var vat_tex: ImageTexture = ImageTexture.create_from_image(vat_img)

	# Compute rest-pose vertex normals matching Godot CW outward winding: (c - a).cross(b - a).
	var normals := PackedVector3Array()
	normals.resize(vert_count)
	normals.fill(Vector3.ZERO)
	for t: int in range(0, b.indices.size(), 3):
		var ia: int = b.indices[t]
		var ib: int = b.indices[t + 1]
		var ic: int = b.indices[t + 2]
		var fn: Vector3 = (b.verts[ic] - b.verts[ia]).cross(b.verts[ib] - b.verts[ia])
		normals[ia] += fn
		normals[ib] += fn
		normals[ic] += fn
	for vid: int in range(vert_count):
		var n: Vector3 = normals[vid]
		normals[vid] = n.normalized() if n.length_squared() > 0.00001 else Vector3.UP

	# Store bake-order vertex ID in UV2.x for exact integer texelFetch indexing.
	var uv2 := PackedVector2Array()
	uv2.resize(vert_count)
	var inv_w: float = 1.0 / float(vert_count)
	for vid: int in range(vert_count):
		uv2[vid] = Vector2((float(vid) + 0.5) * inv_w, 0.0)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = b.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = b.indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(bbox_min, bbox_size)

	return {
		"arch": arch,
		"mesh": mesh,
		"vat_tex": vat_tex,
		"bbox_min": bbox_min,
		"bbox_size": bbox_size,
		"vert_count": vert_count,
		"tri_count": tri_count,
		"frame_count": frame_count,
		"vat_bytes": vert_count * frame_count * 4,
	}


static func _build_archetype_mesh(arch: int, b: _MeshBuilder) -> Array[Vector3]:
	var p: Array[Vector3] = [
		Vector3(0.0, 0.80, 0.0), # pelvis
		Vector3(0.0, 0.90, 0.0), # torso
		Vector3(0.0, 1.38, 0.05), # head
		Vector3(-0.34, 1.24, 0.0), # arm L
		Vector3(0.34, 1.24, 0.0), # arm R
		Vector3(-0.17, 0.72, 0.0), # leg L
		Vector3(0.17, 0.72, 0.0), # leg R
		Vector3(0.0, 1.20, 0.0), # extra
	]
	match arch:
		ARCH_SWARMER:
			# Hunched pointed-ear Goblin/Skeleton (~132v / ~146t, height ~1.78m).
			p = [
				Vector3(0.0, 0.68, 0.0),
				Vector3(0.0, 0.78, 0.04),
				Vector3(0.0, 1.24, 0.16),
				Vector3(-0.30, 1.14, 0.08),
				Vector3(0.30, 1.14, 0.08),
				Vector3(-0.15, 0.62, 0.0),
				Vector3(0.15, 0.62, 0.0),
				Vector3(0.0, 1.00, 0.0),
			]
			b.add_taper_box(Vector2(0.34, 0.24), Vector2(0.40, 0.28), 0.22, Vector3(0.0, 0.62, 0.0), B_PELVIS, 2)
			b.add_prism_open(4, 0.26, 0.20, 0.30, Vector3(0.0, 0.40, 0.0), B_PELVIS, 1)
			b.add_taper_box(Vector2(0.34, 0.26), Vector2(0.48, 0.34), 0.42, Vector3(0.0, 0.80, 0.08), B_TORSO, 0)
			b.add_pyramid(Vector2(0.16, 0.18), 0.24, Vector3(0.0, 1.18, -0.10), B_TORSO, 2, Vector3(0.0, 0.0, -0.12))
			b.add_octa(0.22, 0.21, 0.24, Vector3(0.0, 1.44, 0.18), B_HEAD, 0)
			b.add_taper_box(Vector2(0.24, 0.20), Vector2(0.18, 0.16), 0.14, Vector3(0.0, 1.24, 0.25), B_HEAD, 0)
			# Pointed ears angled outward and back.
			b.add_cone_open(3, 0.075, 0.28, Vector3(-0.20, 1.46, 0.12), B_HEAD, 0, Vector3(-0.26, 0.10, -0.10))
			b.add_cone_open(3, 0.075, 0.28, Vector3(0.20, 1.46, 0.12), B_HEAD, 0, Vector3(0.26, 0.10, -0.10))
			# Arms & shiv.
			b.add_prism_open(4, 0.095, 0.08, 0.34, Vector3(-0.32, 0.84, 0.10), B_ARM_L, 0)
			b.add_prism_open(4, 0.08, 0.07, 0.32, Vector3(-0.36, 0.56, 0.22), B_ARM_L, 2)
			b.add_pyramid(Vector2(0.10, 0.10), 0.14, Vector3(-0.36, 0.44, 0.28), B_ARM_L, 0, Vector3(0.0, -0.10, 0.12))
			b.add_prism_open(4, 0.095, 0.08, 0.34, Vector3(0.32, 0.84, 0.10), B_ARM_R, 0)
			b.add_prism_open(4, 0.08, 0.07, 0.32, Vector3(0.36, 0.56, 0.22), B_ARM_R, 2)
			b.add_pyramid(Vector2(0.08, 0.14), 0.54, Vector3(0.38, 0.52, 0.42), B_ARM_R, 3, Vector3(0.04, 0.06, 0.46), true)
			# Legs & feet.
			b.add_prism_open(4, 0.09, 0.105, 0.34, Vector3(-0.15, 0.32, 0.02), B_LEG_L, 0)
			b.add_prism_open(4, 0.075, 0.09, 0.30, Vector3(-0.15, 0.06, 0.0), B_LEG_L, 2)
			b.add_cone_open(3, 0.09, 0.24, Vector3(-0.15, 0.04, 0.02), B_LEG_L, 2, Vector3(0.0, -0.02, 0.22))
			b.add_prism_open(4, 0.09, 0.105, 0.34, Vector3(0.15, 0.32, 0.02), B_LEG_R, 0)
			b.add_prism_open(4, 0.075, 0.09, 0.30, Vector3(0.15, 0.06, 0.0), B_LEG_R, 2)
			b.add_cone_open(3, 0.09, 0.24, Vector3(0.15, 0.04, 0.02), B_LEG_R, 2, Vector3(0.0, -0.02, 0.22))

		ARCH_MAGE:
			# Tall conical-hooded Mage + crooked staff (~164v / ~186t, height ~2.38m).
			p = [
				Vector3(0.0, 0.55, 0.0),
				Vector3(0.0, 0.96, 0.0),
				Vector3(0.0, 1.50, 0.02),
				Vector3(-0.36, 1.32, 0.0),
				Vector3(0.36, 1.32, 0.0),
				Vector3(-0.16, 0.40, 0.0),
				Vector3(0.16, 0.40, 0.0),
				Vector3(0.56, 1.05, 0.28),
			]
			# Lower flared robe & hem.
			b.add_prism_open(8, 0.52, 0.34, 0.68, Vector3(0.0, 0.06, 0.0), B_PELVIS, 1)
			b.add_prism_open(8, 0.56, 0.48, 0.18, Vector3(0.0, 0.02, 0.0), B_PELVIS, 2)
			# Upper robe, belt, mantle, collar.
			b.add_prism_open(6, 0.32, 0.28, 0.56, Vector3(0.0, 0.72, 0.0), B_TORSO, 1)
			b.add_box(Vector3(0.62, 0.12, 0.48), Vector3(0.0, 0.76, 0.0), B_TORSO, 2)
			b.add_prism_open(6, 0.46, 0.26, 0.24, Vector3(0.0, 1.24, 0.0), B_TORSO, 1)
			b.add_box(Vector3(0.28, 0.36, 0.16), Vector3(0.0, 1.06, -0.28), B_TORSO, 2)
			# Hood void + brim + tall conical tip + bent point.
			b.add_box(Vector3(0.28, 0.28, 0.26), Vector3(0.0, 1.54, 0.04), B_HEAD, 2)
			b.add_prism_open(6, 0.34, 0.24, 0.22, Vector3(0.0, 1.50, 0.0), B_HEAD, 1)
			b.add_cone_open(6, 0.28, 0.58, Vector3(0.0, 1.70, -0.02), B_HEAD, 1, Vector3(0.0, 0.56, -0.14))
			b.add_cone_open(4, 0.10, 0.28, Vector3(0.0, 2.24, -0.16), B_HEAD, 1, Vector3(0.0, 0.14, -0.24))
			# Glowing eyes inside hood.
			b.add_pyramid(Vector2(0.08, 0.08), 0.09, Vector3(0.0, 1.58, 0.20), B_HEAD, 3, Vector3(0.0, 0.0, 0.08), true)
			# Wide draped sleeves & hands.
			b.add_prism_open(5, 0.16, 0.11, 0.48, Vector3(-0.38, 0.90, 0.14), B_ARM_L, 1)
			b.add_octa(0.08, 0.08, 0.09, Vector3(-0.38, 0.88, 0.24), B_ARM_L, 0)
			b.add_prism_open(5, 0.16, 0.11, 0.48, Vector3(0.38, 0.90, 0.14), B_ARM_R, 1)
			b.add_octa(0.08, 0.08, 0.09, Vector3(0.42, 0.92, 0.28), B_ARM_R, 0)
			# Staff + crescent fork + floating orb + rune shard.
			b.add_prism_open(4, 0.05, 0.04, 1.92, Vector3(0.56, 0.10, 0.28), B_EXTRA, 2)
			b.add_cone_open(4, 0.06, 0.28, Vector3(0.56, 1.98, 0.28), B_EXTRA, 2, Vector3(-0.14, 0.24, 0.06))
			b.add_cone_open(4, 0.06, 0.28, Vector3(0.56, 1.98, 0.28), B_EXTRA, 2, Vector3(0.14, 0.24, -0.04))
			b.add_octa(0.12, 0.12, 0.12, Vector3(0.56, 2.22, 0.30), B_EXTRA, 3, true)
			b.add_pyramid(Vector2(0.12, 0.12), 0.20, Vector3(-0.46, 1.24, 0.30), B_TORSO, 3, Vector3(0.0, 0.20, 0.0), true)
			b.add_pyramid(Vector2(0.12, 0.12), 0.20, Vector3(0.14, 1.94, 0.24), B_EXTRA, 3, Vector3(0.0, 0.20, 0.0), true)

		ARCH_BRUTE:
			# Broad boulder-shouldered Golem (~208v / ~248t, height ~2.85m).
			p = [
				Vector3(0.0, 0.92, 0.0),
				Vector3(0.0, 1.22, 0.0),
				Vector3(0.0, 2.18, 0.16),
				Vector3(-0.84, 1.88, 0.0),
				Vector3(0.84, 1.88, 0.0),
				Vector3(-0.34, 0.88, 0.0),
				Vector3(0.34, 0.88, 0.0),
				Vector3(0.0, 1.65, 0.0),
			]
			# Heavy core pelvis + waist slab.
			b.add_taper_box(Vector2(0.86, 0.56), Vector2(0.96, 0.64), 0.42, Vector3(0.0, 0.82, 0.0), B_PELVIS, 2)
			b.add_box(Vector3(0.40, 0.36, 0.16), Vector3(0.0, 0.68, 0.32), B_PELVIS, 1)
			# Massive chest & back boulder plates.
			b.add_taper_box(Vector2(1.02, 0.68), Vector2(1.42, 0.92), 0.96, Vector3(0.0, 1.18, 0.0), B_TORSO, 1)
			b.add_box(Vector3(0.76, 0.62, 0.28), Vector3(0.0, 1.48, -0.46), B_TORSO, 2)
			b.add_octa(0.24, 0.28, 0.16, Vector3(0.0, 1.62, 0.46), B_TORSO, 3, true)
			# Massive boulder pauldrons.
			b.add_octa(0.42, 0.40, 0.42, Vector3(-0.84, 1.98, 0.0), B_TORSO, 1)
			b.add_octa(0.42, 0.40, 0.42, Vector3(0.84, 1.98, 0.0), B_TORSO, 1)
			b.add_pyramid(Vector2(0.22, 0.22), 0.38, Vector3(-0.84, 2.28, -0.06), B_TORSO, 2, Vector3(-0.14, 0.36, -0.08))
			b.add_pyramid(Vector2(0.22, 0.22), 0.38, Vector3(0.84, 2.28, -0.06), B_TORSO, 2, Vector3(0.14, 0.36, -0.08))
			# Sunken stone head + crest + jaw.
			b.add_box(Vector3(0.56, 0.46, 0.52), Vector3(0.0, 2.22, 0.18), B_HEAD, 1)
			b.add_taper_box(Vector2(0.50, 0.32), Vector2(0.42, 0.24), 0.18, Vector3(0.0, 2.06, 0.30), B_HEAD, 2)
			b.add_pyramid(Vector2(0.22, 0.34), 0.28, Vector3(0.0, 2.50, 0.10), B_HEAD, 3, Vector3(0.0, 0.26, -0.10), true)
			# Overhanging boulder arms & slam fists.
			b.add_taper_box(Vector2(0.38, 0.36), Vector2(0.46, 0.42), 0.62, Vector3(-0.92, 1.24, 0.06), B_ARM_L, 1)
			b.add_taper_box(Vector2(0.48, 0.44), Vector2(0.38, 0.36), 0.66, Vector3(-0.98, 0.60, 0.20), B_ARM_L, 1)
			b.add_box(Vector3(0.50, 0.36, 0.48), Vector3(-0.98, 0.34, 0.26), B_ARM_L, 2)
			b.add_box(Vector3(0.18, 0.18, 0.24), Vector3(-1.18, 0.36, 0.46), B_ARM_L, 0)
			b.add_taper_box(Vector2(0.38, 0.36), Vector2(0.46, 0.42), 0.62, Vector3(0.92, 1.24, 0.06), B_ARM_R, 1)
			b.add_taper_box(Vector2(0.48, 0.44), Vector2(0.38, 0.36), 0.66, Vector3(0.98, 0.60, 0.20), B_ARM_R, 1)
			b.add_box(Vector3(0.50, 0.36, 0.48), Vector3(0.98, 0.34, 0.26), B_ARM_R, 2)
			b.add_box(Vector3(0.18, 0.18, 0.24), Vector3(1.18, 0.36, 0.46), B_ARM_R, 0)
			# Pillar legs & heavy feet.
			b.add_taper_box(Vector2(0.40, 0.40), Vector2(0.46, 0.44), 0.46, Vector3(-0.36, 0.44, 0.0), B_LEG_L, 1)
			b.add_box(Vector3(0.44, 0.36, 0.44), Vector3(-0.36, 0.14, 0.0), B_LEG_L, 2)
			b.add_box(Vector3(0.46, 0.18, 0.56), Vector3(-0.36, 0.04, 0.12), B_LEG_L, 2)
			b.add_taper_box(Vector2(0.40, 0.40), Vector2(0.46, 0.44), 0.46, Vector3(0.36, 0.44, 0.0), B_LEG_R, 1)
			b.add_box(Vector3(0.44, 0.36, 0.44), Vector3(0.36, 0.14, 0.0), B_LEG_R, 2)
			b.add_box(Vector3(0.46, 0.18, 0.56), Vector3(0.36, 0.04, 0.12), B_LEG_R, 2)

		ARCH_ELITE:
			# Crowned horned champion (~268v / ~322t, height ~3.25m).
			p = [
				Vector3(0.0, 1.02, 0.0),
				Vector3(0.0, 1.24, 0.0),
				Vector3(0.0, 2.24, 0.06),
				Vector3(-0.68, 1.98, 0.0),
				Vector3(0.68, 1.98, 0.0),
				Vector3(-0.28, 0.96, 0.0),
				Vector3(0.28, 0.96, 0.0),
				Vector3(0.0, 1.96, -0.34),
			]
			# Waist, tassets & armored torso.
			b.add_taper_box(Vector2(0.64, 0.44), Vector2(0.76, 0.52), 0.36, Vector3(0.0, 0.92, 0.0), B_PELVIS, 2)
			b.add_box(Vector3(0.26, 0.42, 0.14), Vector3(-0.34, 0.72, 0.18), B_PELVIS, 1)
			b.add_box(Vector3(0.26, 0.42, 0.14), Vector3(0.34, 0.72, 0.18), B_PELVIS, 1)
			b.add_box(Vector3(0.28, 0.48, 0.12), Vector3(0.0, 0.66, 0.24), B_PELVIS, 3, true)
			b.add_taper_box(Vector2(0.72, 0.48), Vector2(1.12, 0.68), 0.88, Vector3(0.0, 1.24, 0.0), B_TORSO, 1)
			b.add_box(Vector3(0.84, 0.32, 0.20), Vector3(0.0, 1.80, 0.34), B_TORSO, 0)
			b.add_octa(0.18, 0.22, 0.14, Vector3(0.0, 1.72, 0.42), B_TORSO, 3, true)
			# Spiked pauldrons.
			b.add_box(Vector3(0.46, 0.38, 0.54), Vector3(-0.68, 2.02, 0.0), B_TORSO, 1)
			b.add_pyramid(Vector2(0.18, 0.18), 0.42, Vector3(-0.76, 2.26, 0.0), B_TORSO, 0, Vector3(-0.24, 0.34, 0.0))
			b.add_box(Vector3(0.46, 0.38, 0.54), Vector3(0.68, 2.02, 0.0), B_TORSO, 1)
			b.add_pyramid(Vector2(0.18, 0.18), 0.42, Vector3(0.76, 2.26, 0.0), B_TORSO, 0, Vector3(0.24, 0.34, 0.0))
			# Helm + glowing visor + spiked crown + curved horns.
			b.add_box(Vector3(0.44, 0.48, 0.46), Vector3(0.0, 2.24, 0.06), B_HEAD, 1)
			b.add_box(Vector3(0.36, 0.12, 0.10), Vector3(0.0, 2.26, 0.28), B_HEAD, 3, true)
			b.add_prism_open(6, 0.28, 0.32, 0.20, Vector3(0.0, 2.52, 0.06), B_HEAD, 0)
			b.add_pyramid(Vector2(0.12, 0.12), 0.34, Vector3(0.0, 2.68, 0.28), B_HEAD, 3, Vector3(0.0, 0.34, 0.06), true)
			b.add_pyramid(Vector2(0.10, 0.10), 0.26, Vector3(-0.22, 2.68, 0.18), B_HEAD, 0)
			b.add_pyramid(Vector2(0.10, 0.10), 0.26, Vector3(0.22, 2.68, 0.18), B_HEAD, 0)
			b.add_cone_open(4, 0.10, 0.54, Vector3(-0.22, 2.38, 0.02), B_HEAD, 0, Vector3(-0.42, 0.42, 0.10))
			b.add_cone_open(4, 0.10, 0.54, Vector3(0.22, 2.38, 0.02), B_HEAD, 0, Vector3(0.42, 0.42, 0.10))
			# Arms & heavy greatsword.
			b.add_taper_box(Vector2(0.26, 0.26), Vector2(0.30, 0.30), 0.52, Vector3(-0.68, 1.44, 0.0), B_ARM_L, 2)
			b.add_taper_box(Vector2(0.30, 0.28), Vector2(0.24, 0.24), 0.54, Vector3(-0.74, 0.90, 0.12), B_ARM_L, 1)
			b.add_box(Vector3(0.28, 0.24, 0.30), Vector3(-0.74, 0.72, 0.18), B_ARM_L, 0)
			b.add_box(Vector3(0.14, 0.78, 0.52), Vector3(-0.92, 1.08, 0.24), B_ARM_L, 1) # shield plate
			b.add_taper_box(Vector2(0.26, 0.26), Vector2(0.30, 0.30), 0.52, Vector3(0.68, 1.44, 0.0), B_ARM_R, 2)
			b.add_taper_box(Vector2(0.30, 0.28), Vector2(0.24, 0.24), 0.54, Vector3(0.74, 0.90, 0.12), B_ARM_R, 1)
			b.add_box(Vector3(0.28, 0.24, 0.30), Vector3(0.74, 0.72, 0.18), B_ARM_R, 0)
			# Greatsword attached to right arm.
			b.add_box(Vector3(0.46, 0.12, 0.16), Vector3(0.78, 0.76, 0.38), B_ARM_R, 0)
			b.add_taper_box(Vector2(0.22, 0.10), Vector2(0.14, 0.06), 0.16, Vector3(0.78, 0.72, 0.44), B_ARM_R, 0, Vector3(0.0, 0.02, 1.20))
			b.add_pyramid(Vector2(0.14, 0.08), 0.36, Vector3(0.78, 0.90, 1.64), B_ARM_R, 3, Vector3(0.0, 0.02, 0.36), true)
			# Greaved legs.
			b.add_taper_box(Vector2(0.30, 0.30), Vector2(0.34, 0.34), 0.48, Vector3(-0.28, 0.50, 0.0), B_LEG_L, 2)
			b.add_taper_box(Vector2(0.34, 0.34), Vector2(0.28, 0.28), 0.46, Vector3(-0.28, 0.10, 0.0), B_LEG_L, 1)
			b.add_box(Vector3(0.34, 0.18, 0.48), Vector3(-0.28, 0.04, 0.10), B_LEG_L, 1)
			b.add_taper_box(Vector2(0.30, 0.30), Vector2(0.34, 0.34), 0.48, Vector3(0.28, 0.50, 0.0), B_LEG_R, 2)
			b.add_taper_box(Vector2(0.34, 0.34), Vector2(0.28, 0.28), 0.46, Vector3(0.28, 0.10, 0.0), B_LEG_R, 1)
			b.add_box(Vector3(0.34, 0.18, 0.48), Vector3(0.28, 0.04, 0.10), B_LEG_R, 1)
			# Flowing war cape & banner.
			b.add_box(Vector3(0.92, 0.86, 0.10), Vector3(0.0, 1.48, -0.36), B_EXTRA, 1)
			b.add_box(Vector3(0.84, 0.72, 0.08), Vector3(0.0, 0.78, -0.44), B_EXTRA, 2)
			b.add_pyramid(Vector2(0.28, 0.10), 0.46, Vector3(-0.28, 0.38, -0.46), B_EXTRA, 2, Vector3(0.0, -0.42, -0.06))
			b.add_pyramid(Vector2(0.28, 0.10), 0.46, Vector3(0.28, 0.38, -0.46), B_EXTRA, 2, Vector3(0.0, -0.42, -0.06))

		ARCH_GHOST:
			# Tattered floating wraith (~108v / ~124t, height ~2.15m).
			p = [
				Vector3(0.0, 0.80, 0.0),
				Vector3(0.0, 1.24, 0.0),
				Vector3(0.0, 1.72, 0.04),
				Vector3(-0.38, 1.48, 0.08),
				Vector3(0.38, 1.48, 0.08),
				Vector3(-0.20, 0.56, 0.0),
				Vector3(0.20, 0.56, 0.0),
				Vector3(0.0, 0.76, -0.14),
			]
			# Billowing tattered tail skirt.
			b.add_prism_open(6, 0.44, 0.34, 0.58, Vector3(0.0, 0.62, -0.04), B_PELVIS, 1)
			b.add_cone_open(5, 0.36, 0.58, Vector3(0.0, 0.64, -0.06), B_EXTRA, 2, Vector3(0.0, -0.54, -0.26))
			b.add_cone_open(3, 0.14, 0.42, Vector3(-0.24, 0.66, -0.12), B_EXTRA, 1, Vector3(-0.10, -0.38, -0.20))
			b.add_cone_open(3, 0.14, 0.42, Vector3(0.24, 0.66, -0.12), B_EXTRA, 1, Vector3(0.10, -0.38, -0.20))
			# Ribbed spectral torso & cowl.
			b.add_prism_open(6, 0.32, 0.44, 0.54, Vector3(0.0, 1.18, 0.0), B_TORSO, 0)
			b.add_prism_open(6, 0.52, 0.30, 0.24, Vector3(0.0, 1.56, 0.02), B_TORSO, 1)
			# Spectral skull & hood peak.
			b.add_octa(0.24, 0.24, 0.24, Vector3(0.0, 1.82, 0.06), B_HEAD, 0)
			b.add_cone_open(5, 0.32, 0.48, Vector3(0.0, 1.74, -0.04), B_HEAD, 1, Vector3(0.0, 0.42, -0.24))
			b.add_pyramid(Vector2(0.12, 0.10), 0.12, Vector3(0.0, 1.82, 0.24), B_HEAD, 3, Vector3(0.0, 0.0, 0.10), true)
			# Outstretched clawed arms.
			b.add_prism_open(4, 0.14, 0.09, 0.48, Vector3(-0.42, 1.24, 0.22), B_ARM_L, 1)
			b.add_cone_open(4, 0.10, 0.38, Vector3(-0.44, 1.22, 0.36), B_ARM_L, 3, Vector3(-0.08, -0.08, 0.36), true)
			b.add_prism_open(4, 0.14, 0.09, 0.48, Vector3(0.42, 1.24, 0.22), B_ARM_R, 1)
			b.add_cone_open(4, 0.10, 0.38, Vector3(0.44, 1.22, 0.36), B_ARM_R, 3, Vector3(0.08, -0.08, 0.36), true)
			# Trailing wisp fins.
			b.add_octa(0.12, 0.18, 0.12, Vector3(-0.48, 0.96, -0.24), B_EXTRA, 3, true)
			b.add_octa(0.12, 0.18, 0.12, Vector3(0.48, 0.96, -0.24), B_EXTRA, 3, true)
			b.add_box(Vector3(0.26, 0.18, 0.16), Vector3(0.0, 1.48, 0.26), B_TORSO, 3, true)

	return p


static func _pivot_xf(pivot: Vector3, euler: Vector3, offset: Vector3 = Vector3.ZERO) -> Transform3D:
	var b := Basis.from_euler(euler)
	return Transform3D(b, pivot + offset - b * pivot)


static func _eval_pose(arch: int, f: int, total: int, pivots: Array[Vector3]) -> Array[Transform3D]:
	var xfs: Array[Transform3D] = []
	xfs.resize(8)
	for i: int in range(8):
		xfs[i] = Transform3D.IDENTITY

	match arch:
		ARCH_SWARMER:
			var seg: int = total / 3 # 12f each: run / climb / swipe
			var clip: int = f / seg
			var u: float = float(f % seg) / float(seg)
			var ph: float = u * TAU
			if clip == 0:
				# Hunched run.
				var bob: float = absf(sin(ph)) * 0.12
				var lean: float = 0.22 + sin(ph * 2.0) * 0.05
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.06, sin(ph) * 0.12, 0.0), Vector3(0.0, bob, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(lean, -sin(ph) * 0.18, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.14 + sin(ph * 2.0) * 0.06, sin(ph) * 0.10, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-sin(ph) * 0.85, 0.0, 0.14))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(sin(ph) * 0.90 - 0.18, 0.0, -0.14))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(sin(ph) * 0.78, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-sin(ph) * 0.78, 0.0, 0.0))
			elif clip == 1:
				# Cliff climb scramble.
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.26, sin(ph) * 0.10, 0.0), Vector3(0.0, sin(ph * 2.0) * 0.06, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.18, sin(ph) * 0.14, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.35, 0.0, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-1.45 - sin(ph) * 0.65, 0.0, 0.18))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-1.45 + sin(ph) * 0.65, 0.0, -0.18))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(-0.45 + sin(ph) * 0.62, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-0.45 - sin(ph) * 0.62, 0.0, 0.0))
			else:
				# Overhead swipe.
				var sw: float = sin(u * PI)
				var wind: float = -sin(minf(u * 2.0, 1.0) * PI) if u < 0.35 else sin((u - 0.35) / 0.65 * PI)
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.12 * sw, -wind * 0.25, 0.0), Vector3(0.0, -0.06 * sw, 0.10 * sw))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.28 * wind, -wind * 0.35, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.18 * wind, wind * 0.22, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.65 + wind * 0.45, 0.0, 0.24))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-1.65 + wind * 1.45, 0.22, -0.22))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(-0.28 * sw, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(0.28 * sw, 0.0, 0.0))

		ARCH_MAGE:
			var seg: int = total / 3 # 16f each: stride / idle-perch / cast
			var clip: int = f / seg
			var u: float = float(f % seg) / float(seg)
			var ph: float = u * TAU
			if clip == 0:
				var glide: float = sin(ph) * 0.08
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.04, 0.0, sin(ph) * 0.05), Vector3(0.0, 0.06 + glide, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.08, sin(ph) * 0.10, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(sin(ph) * 0.06, -sin(ph) * 0.08, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.22 + sin(ph) * 0.20, 0.0, 0.12))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-0.32 - sin(ph) * 0.15, 0.0, -0.08))
				xfs[B_EXTRA] = xfs[B_ARM_R] * _pivot_xf(pivots[B_EXTRA], Vector3(0.08 * sin(ph), 0.0, 0.0), Vector3(0.0, 0.05 * cos(ph), 0.0))
			elif clip == 1:
				var br: float = sin(ph) * 0.06
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.04 + br, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(sin(ph) * 0.05, 0.0, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-sin(ph) * 0.04, sin(ph * 0.5) * 0.14, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.18 + br, 0.0, 0.08))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-0.26 - br, 0.0, -0.08))
				xfs[B_EXTRA] = xfs[B_ARM_R] * _pivot_xf(pivots[B_EXTRA], Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.08 * sin(ph), 0.0))
			else:
				var cast: float = sin(u * PI)
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(-0.08 * cast, 0.0, 0.0), Vector3(0.0, 0.12 * cast, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(-0.18 * cast if u < 0.5 else 0.24 * cast, 0.0, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.22 * cast, 0.0, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-1.15 * cast, 0.0, 0.22))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-1.35 * cast, 0.0, -0.18))
				xfs[B_EXTRA] = xfs[B_ARM_R] * _pivot_xf(pivots[B_EXTRA], Vector3(0.45 * cast, 0.0, 0.0), Vector3(0.0, 0.22 * cast, 0.08 * cast))

		ARCH_BRUTE:
			var seg: int = total / 3 # 16f each: heavy march / climb / slam
			var clip: int = f / seg
			var u: float = float(f % seg) / float(seg)
			var ph: float = u * TAU
			if clip == 0:
				var stomp: float = absf(sin(ph)) * 0.10
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.04, sin(ph) * 0.10, sin(ph) * 0.06), Vector3(0.0, stomp, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.10, -sin(ph) * 0.16, -sin(ph) * 0.05))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.08, sin(ph) * 0.08, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-sin(ph) * 0.56, 0.0, 0.10))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(sin(ph) * 0.56, 0.0, -0.10))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(sin(ph) * 0.50, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-sin(ph) * 0.50, 0.0, 0.0))
			elif clip == 1:
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.20, 0.0, 0.0), Vector3(0.0, sin(ph * 2.0) * 0.05, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.16, sin(ph) * 0.12, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.26, 0.0, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-1.30 - sin(ph) * 0.52, 0.0, 0.12))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-1.30 + sin(ph) * 0.52, 0.0, -0.12))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(-0.36 + sin(ph) * 0.45, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-0.36 - sin(ph) * 0.45, 0.0, 0.0))
			else:
				var lift: float = -sin(minf(u / 0.55, 1.0) * PI * 0.5) if u < 0.55 else lerpf(-1.0, 0.85, clampf((u - 0.55) / 0.18, 0.0, 1.0))
				if u > 0.73:
					lift = lerpf(0.85, 0.0, (u - 0.73) / 0.27)
				var crouch: float = maxf(lift, 0.0) * 0.28
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.22 * lift, 0.0, 0.0), Vector3(0.0, -crouch, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.32 * lift, 0.0, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.18 * lift, 0.0, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(lift * 1.45 - 0.15, 0.0, 0.18))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(lift * 1.45 - 0.15, 0.0, -0.18))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(-crouch * 1.2, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-crouch * 1.2, 0.0, 0.0))

		ARCH_ELITE:
			var seg: int = total / 3 # 20f each: stride / climb / charge-slam
			var clip: int = f / seg
			var u: float = float(f % seg) / float(seg)
			var ph: float = u * TAU
			if clip == 0:
				var bob: float = absf(sin(ph)) * 0.10
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.05, sin(ph) * 0.12, 0.0), Vector3(0.0, bob, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.10, -sin(ph) * 0.16, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.08, sin(ph) * 0.10, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.28 - sin(ph) * 0.42, 0.0, 0.10))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-0.18 + sin(ph) * 0.54, 0.0, -0.10))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(sin(ph) * 0.58, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-sin(ph) * 0.58, 0.0, 0.0))
				xfs[B_EXTRA] = xfs[B_TORSO] * _pivot_xf(pivots[B_EXTRA], Vector3(0.24 + absf(sin(ph)) * 0.18, 0.0, sin(ph) * 0.08))
			elif clip == 1:
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.22, 0.0, 0.0), Vector3(0.0, sin(ph * 2.0) * 0.06, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.18, sin(ph) * 0.14, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.28, 0.0, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-1.35 - sin(ph) * 0.55, 0.0, 0.16))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-1.35 + sin(ph) * 0.55, 0.0, -0.16))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(-0.42 + sin(ph) * 0.52, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(-0.42 - sin(ph) * 0.52, 0.0, 0.0))
				xfs[B_EXTRA] = xfs[B_TORSO] * _pivot_xf(pivots[B_EXTRA], Vector3(0.32, 0.0, sin(ph) * 0.10))
			else:
				var sw: float = sin(u * PI)
				var raise: float = -1.65 * sin(minf(u / 0.45, 1.0) * PI * 0.5) if u < 0.45 else lerpf(-1.65, 0.72, clampf((u - 0.45) / 0.22, 0.0, 1.0))
				if u > 0.67:
					raise = lerpf(0.72, 0.0, (u - 0.67) / 0.33)
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.18 * sw, 0.0, 0.0), Vector3(0.0, 0.16 * sw if u < 0.6 else -0.12 * sw, 0.24 * sw))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.28 * sw, -0.22 * sw, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.18 * sw, 0.14 * sw, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.85 * sw, 0.20 * sw, 0.16))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(raise, 0.0, -0.16))
				xfs[B_LEG_L] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_L], Vector3(-0.40 * sw, 0.0, 0.0))
				xfs[B_LEG_R] = xfs[B_PELVIS] * _pivot_xf(pivots[B_LEG_R], Vector3(0.32 * sw, 0.0, 0.0))
				xfs[B_EXTRA] = xfs[B_TORSO] * _pivot_xf(pivots[B_EXTRA], Vector3(0.45 * sw + 0.18, 0.0, 0.0))

		ARCH_GHOST:
			var seg: int = total / 2 # 12f each: bob-glide / lunge
			var clip: int = f / seg
			var u: float = float(f % seg) / float(seg)
			var ph: float = u * TAU
			if clip == 0:
				var hover: float = sin(ph) * 0.16
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.14, 0.0, sin(ph) * 0.08), Vector3(0.0, 0.08 + hover, 0.0))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.18 + sin(ph) * 0.06, 0.0, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.18, sin(ph) * 0.12, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.22 + sin(ph) * 0.18, 0.0, 0.16))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-0.22 - sin(ph) * 0.18, 0.0, -0.16))
				xfs[B_EXTRA] = xfs[B_PELVIS] * _pivot_xf(pivots[B_EXTRA], Vector3(0.24 + sin(ph) * 0.22, 0.0, cos(ph) * 0.14))
			else:
				var lg: float = sin(u * PI)
				xfs[B_PELVIS] = _pivot_xf(pivots[B_PELVIS], Vector3(0.45 * lg, 0.0, 0.0), Vector3(0.0, 0.10 * lg, 0.34 * lg))
				xfs[B_TORSO] = xfs[B_PELVIS] * _pivot_xf(pivots[B_TORSO], Vector3(0.32 * lg, 0.0, 0.0))
				xfs[B_HEAD] = xfs[B_TORSO] * _pivot_xf(pivots[B_HEAD], Vector3(-0.46 * lg, 0.0, 0.0))
				xfs[B_ARM_L] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_L], Vector3(-0.62 * lg, 0.0, 0.28 * lg))
				xfs[B_ARM_R] = xfs[B_TORSO] * _pivot_xf(pivots[B_ARM_R], Vector3(-0.62 * lg, 0.0, -0.28 * lg))
				xfs[B_EXTRA] = xfs[B_PELVIS] * _pivot_xf(pivots[B_EXTRA], Vector3(0.48 * lg, 0.0, 0.0))

	return xfs


class _MeshBuilder:
	extends RefCounted
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var indices := PackedInt32Array()

	func _v(pos: Vector3, u: float, v: float, bone: int) -> int:
		var idx: int = verts.size()
		verts.append(pos)
		uvs.append(Vector2(u, v))
		bones.append(bone)
		return idx

	# Godot CW front-face winding: (c - a).cross(b - a) points outward.
	func _tri(a: int, b: int, c: int, outward: Vector3) -> void:
		var n: Vector3 = (verts[c] - verts[a]).cross(verts[b] - verts[a])
		if n.dot(outward) < 0.0:
			indices.append(a)
			indices.append(c)
			indices.append(b)
		else:
			indices.append(a)
			indices.append(b)
			indices.append(c)

	func _quad(a: int, b: int, c: int, d: int, outward: Vector3) -> void:
		_tri(a, b, c, outward)
		_tri(a, c, d, outward)

	func _uv_band(band: int, bright_accent: bool = false) -> Vector2:
		if band == 3:
			var u: float = 0.75 if bright_accent else 0.25
			return Vector2(u, 0.875)
		return Vector2(0.5, (float(band) + 0.5) * 0.25)

	func add_box(sz: Vector3, center: Vector3, bone: int, band: int, bright: bool = false) -> void:
		add_taper_box(Vector2(sz.x, sz.z), Vector2(sz.x, sz.z), sz.y, center - Vector3(0.0, sz.y * 0.5, 0.0), bone, band, Vector3.ZERO, bright)

	func add_taper_box(bot_xz: Vector2, top_xz: Vector2, h: float, base_center: Vector3, bone: int, band: int, top_shift: Vector3 = Vector3.ZERO, bright: bool = false) -> void:
		var uv_base: Vector2 = _uv_band(band, bright)
		var u0: float = 0.62 if (band == 3 and bright) else (0.12 if band == 3 else 0.12)
		var u1: float = 0.90 if (band == 3 and bright) else (0.38 if band == 3 else 0.88)
		var v0: float = maxf(uv_base.y - 0.10, 0.01)
		var v1: float = minf(uv_base.y + 0.10, 0.99)
		var bx: float = bot_xz.x * 0.5
		var bz: float = bot_xz.y * 0.5
		var tx: float = top_xz.x * 0.5
		var tz: float = top_xz.y * 0.5
		var tc: Vector3 = base_center + Vector3(0.0, h, 0.0) + top_shift

		var i0: int = _v(base_center + Vector3(-bx, 0.0, -bz), u0, v0, bone)
		var i1: int = _v(base_center + Vector3(bx, 0.0, -bz), u1, v0, bone)
		var i2: int = _v(base_center + Vector3(bx, 0.0, bz), u1, v1, bone)
		var i3: int = _v(base_center + Vector3(-bx, 0.0, bz), u0, v1, bone)
		var i4: int = _v(tc + Vector3(-tx, 0.0, -tz), u0, v0, bone)
		var i5: int = _v(tc + Vector3(tx, 0.0, -tz), u1, v0, bone)
		var i6: int = _v(tc + Vector3(tx, 0.0, tz), u1, v1, bone)
		var i7: int = _v(tc + Vector3(-tx, 0.0, tz), u0, v1, bone)

		_quad(i0, i1, i2, i3, Vector3.DOWN)
		_quad(i4, i5, i6, i7, Vector3.UP)
		_quad(i3, i2, i6, i7, Vector3.BACK)
		_quad(i1, i0, i4, i5, Vector3.FORWARD)
		_quad(i0, i3, i7, i4, Vector3.LEFT)
		_quad(i2, i1, i5, i6, Vector3.RIGHT)

	func add_pyramid(base_xz: Vector2, h: float, base_center: Vector3, bone: int, band: int, apex_offset: Vector3 = Vector3.ZERO, bright: bool = false) -> void:
		var uv_c: Vector2 = _uv_band(band, bright)
		var bx: float = base_xz.x * 0.5
		var bz: float = base_xz.y * 0.5
		var a0: int = _v(base_center + Vector3(-bx, 0.0, -bz), uv_c.x - 0.1, uv_c.y - 0.08, bone)
		var a1: int = _v(base_center + Vector3(bx, 0.0, -bz), uv_c.x + 0.1, uv_c.y - 0.08, bone)
		var a2: int = _v(base_center + Vector3(bx, 0.0, bz), uv_c.x + 0.1, uv_c.y + 0.08, bone)
		var a3: int = _v(base_center + Vector3(-bx, 0.0, bz), uv_c.x - 0.1, uv_c.y + 0.08, bone)
		var apex_pos: Vector3 = base_center + (apex_offset if apex_offset != Vector3.ZERO else Vector3(0.0, h, 0.0))
		var tip: int = _v(apex_pos, uv_c.x, uv_c.y, bone)
		var center: Vector3 = (base_center + apex_pos) * 0.5
		_quad(a0, a1, a2, a3, base_center - apex_pos)
		_tri(a0, a1, tip, (verts[a0] + verts[a1]) * 0.5 - center)
		_tri(a1, a2, tip, (verts[a1] + verts[a2]) * 0.5 - center)
		_tri(a2, a3, tip, (verts[a2] + verts[a3]) * 0.5 - center)
		_tri(a3, a0, tip, (verts[a3] + verts[a0]) * 0.5 - center)

	func add_octa(rx: float, ry: float, rz: float, center: Vector3, bone: int, band: int, bright: bool = false) -> void:
		var uv_c: Vector2 = _uv_band(band, bright)
		var px: int = _v(center + Vector3(rx, 0.0, 0.0), uv_c.x + 0.1, uv_c.y, bone)
		var nx: int = _v(center + Vector3(-rx, 0.0, 0.0), uv_c.x - 0.1, uv_c.y, bone)
		var py: int = _v(center + Vector3(0.0, ry, 0.0), uv_c.x, uv_c.y - 0.09, bone)
		var ny: int = _v(center + Vector3(0.0, -ry, 0.0), uv_c.x, uv_c.y + 0.09, bone)
		var pz: int = _v(center + Vector3(0.0, 0.0, rz), uv_c.x, uv_c.y, bone)
		var nz: int = _v(center + Vector3(0.0, 0.0, -rz), uv_c.x, uv_c.y, bone)
		_tri(py, pz, px, Vector3(1, 1, 1))
		_tri(py, px, nz, Vector3(1, 1, -1))
		_tri(py, nz, nx, Vector3(-1, 1, -1))
		_tri(py, nx, pz, Vector3(-1, 1, 1))
		_tri(ny, px, pz, Vector3(1, -1, 1))
		_tri(ny, nz, px, Vector3(1, -1, -1))
		_tri(ny, nx, nz, Vector3(-1, -1, -1))
		_tri(ny, pz, nx, Vector3(-1, -1, 1))

	func add_prism_open(sides: int, r_bot: float, r_top: float, h: float, base_center: Vector3, bone: int, band: int, bright: bool = false) -> void:
		var uv_c: Vector2 = _uv_band(band, bright)
		var bot_start: int = verts.size()
		for i: int in range(sides):
			var ang: float = float(i) * TAU / float(sides)
			var u_off: float = lerpf(-0.12, 0.12, float(i) / float(sides))
			_v(base_center + Vector3(cos(ang) * r_bot, 0.0, sin(ang) * r_bot), uv_c.x + u_off, uv_c.y + 0.08, bone)
		var top_start: int = verts.size()
		for i: int in range(sides):
			var ang: float = float(i) * TAU / float(sides)
			var u_off: float = lerpf(-0.12, 0.12, float(i) / float(sides))
			_v(base_center + Vector3(cos(ang) * r_top, h, sin(ang) * r_top), uv_c.x + u_off, uv_c.y - 0.08, bone)
		for i: int in range(sides):
			var j: int = (i + 1) % sides
			var ang_mid: float = (float(i) + 0.5) * TAU / float(sides)
			var out_dir := Vector3(cos(ang_mid), 0.0, sin(ang_mid))
			_quad(bot_start + i, bot_start + j, top_start + j, top_start + i, out_dir)

	func add_cone_open(sides: int, r_bot: float, h: float, base_center: Vector3, bone: int, band: int, apex_offset: Vector3 = Vector3.ZERO, bright: bool = false) -> void:
		var uv_c: Vector2 = _uv_band(band, bright)
		var apex_pos: Vector3 = base_center + (apex_offset if apex_offset != Vector3.ZERO else Vector3(0.0, h, 0.0))
		var axis: Vector3 = (apex_pos - base_center).normalized()
		if axis.length_squared() < 0.001:
			axis = Vector3.UP
		var ref: Vector3 = Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
		var tangent: Vector3 = axis.cross(ref).normalized()
		var bitangent: Vector3 = axis.cross(tangent).normalized()

		var ring_start: int = verts.size()
		for i: int in range(sides):
			var ang: float = float(i) * TAU / float(sides)
			var radial: Vector3 = tangent * cos(ang) + bitangent * sin(ang)
			_v(base_center + radial * r_bot, uv_c.x + cos(ang) * 0.1, uv_c.y + 0.08, bone)
		var tip: int = _v(apex_pos, uv_c.x, uv_c.y - 0.08, bone)
		var mid: Vector3 = (base_center + apex_pos) * 0.5
		for i: int in range(sides):
			var j: int = (i + 1) % sides
			var face_center: Vector3 = (verts[ring_start + i] + verts[ring_start + j] + apex_pos) / 3.0
			_tri(ring_start + i, ring_start + j, tip, face_center - mid)
