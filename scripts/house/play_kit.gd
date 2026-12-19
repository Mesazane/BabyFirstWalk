class_name PlayKit
extends RefCounted
## Procedural playgroup props for the playground level (D-044), the same way NurseryKit builds the
## nursery: primitives merged per colour, no textures. Placeholders until the human picks real assets.
## A prop picks one with "kit": slide, ball_pit, fence, sandbox, tree, cubbies, hedge, gate. Kits face +Z
## before "rot".

const RED := Color("#E5685C")
const YELLOW := Color("#F7CF4F")
const BLUE := Color("#7FB3E8")
const GREEN := Color("#8CCB7A")
const WHITE := Color("#FBF6EE")
const WOOD := Color("#D9A46A")
const BARK := Color("#8A5E3C")
const LEAF := Color("#6FB46A")
const SAND := Color("#F1DDA6")
const BALLS: Array[Color] = [Color("#F4A99A"), Color("#7FC4F0"), Color("#F5C84C"), Color("#9FD3B8"), Color("#C9B6EE")]


## Adds kit `kind` to `k`; false when the name is not a playground kit.
static func build_into(k: NurseryKit.Kit, kind: String, p: Dictionary) -> bool:
	var saved: Transform3D = k.base
	k.base = saved.scaled_local(Vector3.ONE * float(p.get("scale", 1.0)))
	match kind:
		"slide":
			_slide(k)
		"ball_pit":
			_ball_pit(k, float(p.get("size", 1.3)))
		"fence":
			_fence(k, float(p.get("length", 4.0)), NurseryKit._col(p, "color", WHITE))
		"sandbox":
			_sandbox(k, float(p.get("size", 1.4)))
		"tree":
			_tree(k, float(p.get("size", 1.0)))
		"cubbies":
			_cubbies(k, float(p.get("width", 1.4)))
		"hedge":
			_hedge(k, float(p.get("length", 4.0)))
		"gate":
			_gate(k, float(p.get("width", 1.6)), str(p.get("text", "")))
		_:
			k.base = saved
			return false
	k.base = saved
	return true


## Ladder at the back (-Z), platform with rails, chute down to +Z.
static func _slide(k: NurseryKit.Kit) -> void:
	var top: float = 1.1
	for sx in [-1.0, 1.0]:
		k.cyl(0.035, 0.035, top + 0.35, Vector3(sx * 0.28, (top + 0.35) * 0.5, -0.75), BLUE)
		k.cyl(0.035, 0.035, top + 0.35, Vector3(sx * 0.28, (top + 0.35) * 0.5, -0.25), BLUE)
	for i in range(5):
		k.cyl(0.02, 0.02, 0.56, Vector3(0, 0.22 * float(i + 1), -0.78), YELLOW, Vector3(0, 0, 90))
	k.box(Vector3(0.62, 0.06, 0.56), Vector3(0, top, -0.5), YELLOW)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.04, 0.04, 0.5), Vector3(sx * 0.28, top + 0.33, -0.5), RED)
	k.box(Vector3(0.62, 0.32, 0.04), Vector3(0, top + 0.17, -0.25), RED)
	# Chute: a tilted slab with side lips, from the platform edge down to the floor.
	var run: float = 1.25
	var ang: float = atan2(top, run)
	var length: float = sqrt(top * top + run * run)
	var mid := Vector3(0, top * 0.5 + 0.03, -0.22 + run * 0.5)
	var b := Basis(Vector3.RIGHT, ang)
	k.add(NurseryKit._box_mesh(Vector3(0.5, 0.04, length)), Transform3D(b, mid), RED)
	for sx in [-1.0, 1.0]:
		k.add(NurseryKit._box_mesh(Vector3(0.04, 0.12, length)), Transform3D(b, mid + Vector3(sx * 0.25, 0.05, 0)), YELLOW)
	k.box(Vector3(0.5, 0.04, 0.3), Vector3(0, 0.02, -0.22 + run + 0.12), RED)


## Low padded ring full of coloured balls.
static func _ball_pit(k: NurseryKit.Kit, size: float) -> void:
	var h: float = 0.36
	var t: float = 0.12
	for sz in [-1.0, 1.0]:
		k.box(Vector3(size, h, t), Vector3(0, h * 0.5, sz * (size - t) * 0.5), BLUE)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(t, h, size - 2.0 * t), Vector3(sx * (size - t) * 0.5, h * 0.5, 0), BLUE)
	k.box(Vector3(size - 2.0 * t, 0.2, size - 2.0 * t), Vector3(0, 0.1, 0), WHITE)
	var n: int = 7
	var step: float = (size - 2.0 * t) / float(n)
	for iz in range(n):
		for ix in range(n):
			var i: int = iz * n + ix
			var jitter: float = float((i * 37) % 5) * 0.01
			var at := Vector3(-size * 0.5 + t + step * (float(ix) + 0.5), 0.27 + jitter, -size * 0.5 + t + step * (float(iz) + 0.5))
			k.sphere(step * 0.48, at, BALLS[(i * 3) % BALLS.size()])


## Picket fence along local X, centred, `length` long.
static func _fence(k: NurseryKit.Kit, length: float, color: Color) -> void:
	var n: int = int(length / 0.16)
	for i in range(n + 1):
		var x: float = -length * 0.5 + length * float(i) / float(n)
		k.box(Vector3(0.07, 0.55, 0.03), Vector3(x, 0.275, 0), color)
	for y in [0.16, 0.42]:
		k.box(Vector3(length, 0.05, 0.025), Vector3(0, y, -0.025), color.darkened(0.08))


## Wooden sandbox with a bucket and spade.
static func _sandbox(k: NurseryKit.Kit, size: float) -> void:
	var t: float = 0.1
	for sz in [-1.0, 1.0]:
		k.box(Vector3(size, 0.22, t), Vector3(0, 0.11, sz * (size - t) * 0.5), WOOD)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(t, 0.22, size - 2.0 * t), Vector3(sx * (size - t) * 0.5, 0.11, 0), WOOD)
	k.box(Vector3(size - 2.0 * t, 0.14, size - 2.0 * t), Vector3(0, 0.07, 0), SAND)
	k.cyl(0.09, 0.07, 0.14, Vector3(0.25, 0.21, 0.2), RED)
	k.box(Vector3(0.06, 0.02, 0.25), Vector3(-0.2, 0.15, -0.15), BLUE, Vector3(0, 30, 0))


static func _tree(k: NurseryKit.Kit, s: float) -> void:
	k.cyl(0.09 * s, 0.12 * s, 1.2 * s, Vector3(0, 0.6 * s, 0), BARK)
	k.sphere(0.55 * s, Vector3(0, 1.55 * s, 0), LEAF)
	k.sphere(0.4 * s, Vector3(0.35 * s, 1.3 * s, 0.1 * s), LEAF)
	k.sphere(0.38 * s, Vector3(-0.3 * s, 1.35 * s, -0.15 * s), GREEN)


## Low wall cubbies with coloured bags (the playgroup's shoe and bag shelf).
static func _cubbies(k: NurseryKit.Kit, w: float) -> void:
	var d: float = 0.34
	var cols: int = maxi(2, int(w / 0.4))
	var cw: float = w / float(cols)
	for i in range(cols + 1):
		k.box(Vector3(0.03, 0.62, d), Vector3(-w * 0.5 + cw * float(i), 0.31, 0), WHITE)
	for y in [0.015, 0.31, 0.605]:
		k.box(Vector3(w, 0.03, d), Vector3(0, y, 0), WHITE)
	for i in range(cols):
		var x: float = -w * 0.5 + cw * (float(i) + 0.5)
		k.box(Vector3(cw * 0.6, 0.2, 0.2), Vector3(x, 0.13, 0.03), BALLS[i % BALLS.size()])
		k.sphere(0.07, Vector3(x, 0.39, 0.04), BALLS[(i + 2) % BALLS.size()], Vector3(1.4, 0.9, 1.0))


## Trimmed hedge along local X (a lane wall Bean cannot cross), with a few flowers.
static func _hedge(k: NurseryKit.Kit, length: float) -> void:
	k.box(Vector3(length, 0.42, 0.36), Vector3(0, 0.21, 0), GREEN)
	var n: int = maxi(2, int(length / 0.32))
	for i in range(n):
		var x: float = -length * 0.5 + 0.16 + (length - 0.32) * float(i) / float(n - 1)
		k.sphere(0.2, Vector3(x, 0.44, 0), LEAF if i % 2 == 0 else GREEN, Vector3(1.0, 0.7, 0.95))
		if i % 3 == 1:
			k.sphere(0.035, Vector3(x, 0.54, 0.15), BALLS[i % BALLS.size()])


## Open gate in the fence: two posts and an arched sign (where Mama waits to pick Bean up).
static func _gate(k: NurseryKit.Kit, w: float, text: String) -> void:
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.1, 1.5, 0.1), Vector3(sx * w * 0.5, 0.75, 0), WHITE)
		k.sphere(0.07, Vector3(sx * w * 0.5, 1.55, 0), YELLOW)
	k.box(Vector3(w + 0.1, 0.34, 0.05), Vector3(0, 1.38, 0), BLUE)
	if text != "":
		k.text(text, 0.2, Transform3D(Basis.IDENTITY, Vector3(0, 1.36, 0.03)), WHITE, 0.01)
