class_name AtlasCells
extends RefCounted

# Unified 8x8 padded PS1 texture atlas geometry (1024x1024 px total):
#   Cell stride = 128x128 px (64x64 inner tile + 32px border on all 4 sides = 8 ETC2/ASTC blocks).
#   World texel density = 16 PPM (4.0m x 4.0m per 64x64 tile = 6.25 cm/px).
const ATLAS_PATH: String = "res://assets/textures/forest_atlas.png"
const ATLAS_SIZE: int = 1024
const GRID_COLS: int = 8
const GRID_ROWS: int = 8
const CELL_STRIDE: int = 128
const TILE_SIZE: int = 64
const PAD_SIZE: int = 32
const WORLD_TILE_METERS: float = 4.0

# Padding wrap modes for the 32px border around each 64x64 tile.
const WRAP_PERIODIC: int = 0
const WRAP_PERIODIC_X_CLAMP_Y: int = 1
const WRAP_CLAMP: int = 2

# Row 0 — Core terrain, cliffs & bark
const GRASS_TOP: Vector2i = Vector2i(0, 0)
const GRASS_VARIANT: Vector2i = Vector2i(1, 0)
const DIRT_TRAIL: Vector2i = Vector2i(2, 0)
const RAMP_STONE: Vector2i = Vector2i(3, 0)
const CLIFF_ROCK: Vector2i = Vector2i(4, 0)
const MOSSY_CLIFF_RIM: Vector2i = Vector2i(5, 0)
const PINE_BARK: Vector2i = Vector2i(6, 0)
const OAK_BARK: Vector2i = Vector2i(7, 0)

# Row 1 — Foliage & environmental props
const PINE_NEEDLES: Vector2i = Vector2i(0, 1)
const OAK_LEAVES: Vector2i = Vector2i(1, 1)
const BUSH_FOLIAGE: Vector2i = Vector2i(2, 1)
const MOSSY_BOULDER: Vector2i = Vector2i(3, 1)
const RUIN_ASHLAR_STONE: Vector2i = Vector2i(4, 1)
const WATCHTOWER_TIMBER: Vector2i = Vector2i(5, 1)
const SHRINE_CARVED_STONE: Vector2i = Vector2i(6, 1)
const TERRACOTTA_POT: Vector2i = Vector2i(7, 1)

# Row 2 — Accent / emissive prop tiles
const RUNE_ACCENT: Vector2i = Vector2i(0, 2)

# Semantic name lookup table (shared by terrain and 1.50c-3 props)
const CELLS: Dictionary = {
	"grass_top": GRASS_TOP,
	"grass_variant": GRASS_VARIANT,
	"dirt_trail": DIRT_TRAIL,
	"ramp_stone": RAMP_STONE,
	"cliff_rock": CLIFF_ROCK,
	"mossy_cliff_rim": MOSSY_CLIFF_RIM,
	"pine_bark": PINE_BARK,
	"oak_bark": OAK_BARK,
	"pine_needles": PINE_NEEDLES,
	"oak_leaves": OAK_LEAVES,
	"bush_foliage": BUSH_FOLIAGE,
	"mossy_boulder": MOSSY_BOULDER,
	"ruin_ashlar_stone": RUIN_ASHLAR_STONE,
	"watchtower_timber": WATCHTOWER_TIMBER,
	"shrine_carved_stone": SHRINE_CARVED_STONE,
	"terracotta_pot": TERRACOTTA_POT,
	"rune_accent": RUNE_ACCENT,
}

# Explicit wrap policy per populated cell
const WRAP_MODES: Dictionary = {
	"grass_top": WRAP_PERIODIC,
	"grass_variant": WRAP_PERIODIC,
	"dirt_trail": WRAP_PERIODIC,
	"ramp_stone": WRAP_PERIODIC,
	"cliff_rock": WRAP_PERIODIC,
	"mossy_cliff_rim": WRAP_PERIODIC_X_CLAMP_Y,
	"pine_bark": WRAP_PERIODIC,
	"oak_bark": WRAP_PERIODIC,
	"pine_needles": WRAP_PERIODIC,
	"oak_leaves": WRAP_PERIODIC,
	"bush_foliage": WRAP_PERIODIC,
	"mossy_boulder": WRAP_CLAMP,
	"ruin_ashlar_stone": WRAP_CLAMP,
	"watchtower_timber": WRAP_CLAMP,
	"shrine_carved_stone": WRAP_CLAMP,
	"terracotta_pot": WRAP_CLAMP,
	"rune_accent": WRAP_CLAMP,
}


static func get_cell(tile_name: String) -> Vector2i:
	return CELLS.get(tile_name, GRASS_TOP) as Vector2i


static func get_uv2(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x), float(cell.y))


static func get_wrap_mode(tile_name: String) -> int:
	return int(WRAP_MODES.get(tile_name, WRAP_CLAMP))
