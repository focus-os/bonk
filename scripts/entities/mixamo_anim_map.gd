class_name MixamoAnimMap
extends RefCounted

# Shared animation & bone resolver for Mixamo-rigged humanoid characters
# (e.g., Mesh2Motion ~250-clip libraries like gladius.glb).
# Prefer In-Place clips (no "_RM" root motion suffix).

const RIGHT_HAND_BONE_CANDIDATES: Array[String] = [
	"mixamorigRightHand",
	"mixamorig:RightHand",
	"RightHand",
	"hand_r",
	"Hand_R",
]

const STATE_CLIP_CANDIDATES: Dictionary = {
	"idle": [
		"Idle_Sword",
		"Idle Sword",
		"One_Hand_Weapon_Idle",
		"Idle_A",
		"Idle A",
		"Fighting_Idle",
		"Idle",
	],
	"run": [
		"Sprint",
		"Jog",
		"Run_Anime",
		"Running_A",
		"Run",
	],
	"jump_start": [
		"Jump_2",
		"Jump_Start",
		"NinjaJump_Start",
		"Run_Jump",
	],
	"fall": [
		"Run_Jump",
		"Jump_2",
		"Jump_air",
		"Freefall",
		"NinjaJump_Idle",
		"Fall_Tumbling",
	],
	"land": [
		"Jump_Land",
		"NinjaJump_Land",
	],
	"crouch": [
		"Crouch_Idle",
		"Crouch_Walk",
	],
	"slide": [
		"Slide",
		"Crouch_Idle",
	],
	"roll": [
		"Roll",
		"Dodge_back",
		"Dodge_left",
		"Dodge_right",
	],
	"attack": [
		"Sword_Regular_A",
		"Sword_Regular_B",
		"Sword_Attack",
		"One_Hand_Slash_Combo",
	],
	"hit": [
		"Hit_Chest",
		"Hit_Head",
		"Hit_Knockback",
	],
	"death": [
		"Death_A",
		"Death_B",
		"Death_C",
		"Death_D",
	],
}

const LOOPING_STATES: Array[String] = [
	"idle",
	"run",
	"fall",
	"crouch",
	"slide",
]


static func resolve_clips(anim_player: AnimationPlayer) -> Dictionary:
	var resolved: Dictionary = {}
	if anim_player == null:
		return resolved

	for state_key: String in STATE_CLIP_CANDIDATES.keys():
		var candidates: Array = STATE_CLIP_CANDIDATES[state_key]
		for clip_name_v in candidates:
			var clip_name: String = str(clip_name_v)
			if anim_player.has_animation(clip_name):
				resolved[state_key] = clip_name
				var anim: Animation = anim_player.get_animation(clip_name)
				if anim != null:
					if LOOPING_STATES.has(state_key):
						anim.loop_mode = Animation.LOOP_LINEAR
					else:
						anim.loop_mode = Animation.LOOP_NONE
				break

	return resolved


static func find_right_hand_bone(skeleton: Skeleton3D) -> String:
	if skeleton == null:
		return ""
	for candidate: String in RIGHT_HAND_BONE_CANDIDATES:
		if skeleton.find_bone(candidate) >= 0:
			return candidate
	# Case-insensitive suffix fallback for unexpected Mixamo prefixes.
	for bi: int in range(skeleton.get_bone_count()):
		var bn: String = skeleton.get_bone_name(bi)
		var low: String = bn.to_lower()
		if low.ends_with("righthand") or low.ends_with("hand_r"):
			return bn
	return ""


static func format_mapping(resolved: Dictionary) -> String:
	var parts: Array[String] = []
	for key: String in ["idle", "run", "jump_start", "fall", "land", "crouch", "slide", "roll", "attack", "hit", "death"]:
		var clip: String = str(resolved.get(key, "<none>"))
		var loop_tag: String = "loop" if LOOPING_STATES.has(key) else "once"
		parts.append("%s=%s(%s)" % [key, clip, loop_tag])
	return ", ".join(parts)
