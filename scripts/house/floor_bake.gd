class_name FloorBake
extends Resource
## Baked floor data (D-027), written by tools/bake_floor.gd so the web build never rasterises meshes at
## load time: the FloorMap of the house (heights + colliders for raised geometry) and the FloorContact
## hulls of Bean and Mama. HouseBuilder checks `layout_hash` against data/house.json and falls back to
## building everything at runtime (slow, with a warning) when the bake is stale.

const PATH := "res://data/floor_bake.res"  ## the house; another level names its own "floor_bake" (D-044)

@export var layout_hash: int = 0
@export var origin: Vector2 = Vector2.ZERO
@export var cell: float = 0.04
@export var w: int = 0
@export var h: int = 0
@export var step_max: float = 0.05
@export var heights: PackedFloat32Array = []
@export var extra_rects: Array[Rect2] = []
## model path -> {"verts": int, "bones": PackedStringArray, "points": Array[PackedVector3Array]}
@export var contacts: Dictionary = {}

static var _loaded: Dictionary = {}  ## path -> FloorBake


## The bake file of the current level.
static func path() -> String:
	return str(HouseConfig.data().get("floor_bake", PATH))


static func get_bake() -> FloorBake:
	var p: String = path()
	if not _loaded.has(p) and ResourceLoader.exists(p):
		_loaded[p] = load(p) as FloorBake
	return _loaded.get(p, null) as FloorBake


## Hash of every house.json section that changes the floor (rooms, props, doors, walls, floor settings).
static func layout_hash_of(data: Dictionary) -> int:
	var keys: Dictionary = {}
	for k in ["rooms", "doors", "walls", "floor", "phase_switch"]:
		keys[k] = data.get(k, null)
	return JSON.stringify(keys, "", true).hash()


func to_floor_map() -> FloorMap:
	var m := FloorMap.new()
	m.origin = origin
	m.cell = cell
	m.w = w
	m.h = h
	m.step_max = step_max
	m.heights = heights
	m.extra_rects = extra_rects
	m.extra_done = true
	return m


static func from_floor_map(m: FloorMap, hash_value: int) -> FloorBake:
	var b := FloorBake.new()
	b.layout_hash = hash_value
	b.origin = m.origin
	b.cell = m.cell
	b.w = m.w
	b.h = m.h
	b.step_max = m.step_max
	b.heights = m.heights
	b.extra_rects = m.extra_rects
	return b
