class_name HouseLevel
extends Node3D
## House mode root (D-025): Bean's room -> hallway -> living room, seen through an isometric camera.
## Phases: crawl (4-limb physics) until the last third of the hallway, stand up, run (legs + arm balance),
## call Mama on entering the living room, she turns around, reach her for the hug.
## Sims step at a fixed 120 Hz inside _process for stable, frame-rate independent behaviour on the web.

const SIM_DT := 1.0 / 120.0
const MAX_STEPS_PER_FRAME := 8
const LIMB_ACTIONS: Array[String] = ["limb_lh", "limb_rh", "limb_lk", "limb_rk"]

enum Phase { CRAWL, STAND, RUN, GOAL }

var data: Dictionary = {}
var collision: FloorCollision = null
var crawl := CrawlSim.new()
var run := RunSim.new()
var phase: Phase = Phase.CRAWL

var builder: HouseBuilder
var avatar: BabyAvatar
var gizmo: BalanceGizmo
var camera: IsoCamera
var mom: MomNpc
var hud: HouseHud
var sun: DirectionalLight3D
var cat: CatNpc = null  ## Mochi (D-030); null when data has no hazards.cat
var cat_immune_t: float = 0.0
var cat_meow_t: float = 0.0
var milk_nodes: Array[Node3D] = []  ## milk bottles still on the floor (D-030)
var play: PlayHazards = null  ## playgroup kids with balls and the toy car (D-045); null in the house
var play_immune_t: float = 0.0

var stamina: float = 100.0
var resting_t: float = 0.0
var idle_t: float = 0.0
var stand_t: float = 0.0
var called: bool = false
var call_t: float = -1.0
var goal_t: float = 0.0
var current_room: String = ""
var collected: Dictionary = {}
var items: Dictionary = {}  # key -> Node3D
var aim: Vector2 = Vector2.ZERO
## Scripted runs (tests/house_capture.gd) set a fixed floor aim here; null = live input.
var aim_override: Variant = null
var input := HouseInput.new()
var call_cooldown_t: float = 0.0
var mom_reply_t: float = -1.0  ## counts down to Mama's answer after Bean calls (D-029)
var mom_replies: int = 0
var _acc: float = 0.0
var _stride_queue: Array[int] = []


func _ready() -> void:
	data = HouseConfig.data()
	HouseConfig.bind_input()
	input.setup(data)
	InputDevice.bindings_changed.connect(func() -> void: input.setup(data))  # rebind from the pause menu (D-034)
	if not GameState.run_active:
		GameState.start_new_run()  # scene played on its own (F6) instead of from the title screen
	_build_scene()
	_reset_run()
	AudioDirector.start_music()
	EventBus.stage_changed.emit(&"crawl")


func _exit_tree() -> void:
	Cutout.disable()


func _build_scene() -> void:
	_build_lighting(data.get("lighting", {}))
	builder = HouseBuilder.new()
	builder.name = "House"
	add_child(builder)
	collision = builder.build(data)

	camera = IsoCamera.new()
	camera.name = "IsoCamera"
	add_child(camera)
	camera.configure(data.get("camera", {}))
	camera.current = true

	avatar = BabyAvatar.new()
	avatar.name = "Bean"
	add_child(avatar)
	avatar.setup(data.get("avatar", {}), data.get("crawl", {}), data.get("run", {}))
	avatar.floor_map = builder.floor_map

	gizmo = BalanceGizmo.new()
	gizmo.name = "BalanceGizmo"
	add_child(gizmo)

	var mom_cfg: Dictionary = data.get("mom", {})
	mom = MomNpc.new()
	mom.name = "Mama"
	add_child(mom)
	mom.floor_map = builder.floor_map
	mom.setup(mom_cfg, HouseConfig.room_point(HouseConfig.room(str(mom_cfg.get("room", "living"))), mom_cfg.get("pos", [0, 0])))
	collision.add_rect(Rect2(mom.floor_pos() - Vector2(0.22, 0.22), Vector2(0.44, 0.44)))

	var gi: Dictionary = data.get("golden_items", {})
	for key in golden_keys(gi):
		_spawn_item(key, gi[key])

	var cat_cfg: Dictionary = (data.get("hazards", {}) as Dictionary).get("cat", {}) as Dictionary
	if not cat_cfg.is_empty():
		cat = CatNpc.new()
		cat.name = "Mochi"
		cat.floor_map = builder.floor_map
		add_child(cat)
		cat.setup(cat_cfg)
	var hz: Dictionary = data.get("hazards", {}) as Dictionary
	if hz.has("ball_kids") or hz.has("car"):
		play = PlayHazards.new()
		play.name = "PlayHazards"
		play.floor_map = builder.floor_map
		add_child(play)
		play.setup(hz, collision)
	_spawn_milk((data.get("pickups", {}) as Dictionary).get("milk", {}) as Dictionary)

	hud = HouseHud.new()
	add_child(hud)


func _build_lighting(l: Dictionary) -> void:
	sun = HouseBuilder.build_lighting(self, l)


## Golden items of the level in data order (every dictionary entry of golden_items; D-050).
static func golden_keys(gi: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for k in gi.keys():
		if gi[k] is Dictionary:
			keys.append(str(k))
	return keys


func _spawn_item(key: String, it: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Gold_%s" % key
	var m: Node3D = ModelFit.build({"path": str(it.get("model", "")), "max_extent_m": float(it.get("max_extent_m", 0.25))})
	m.position.y = 0.12
	root.add_child(m)
	if it.has("gold_tint"):  # a model that is not golden itself (the playgroup's bucket, D-050)
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(str(it["gold_tint"]))
		gold.metallic = 0.25
		gold.roughness = 0.35
		gold.emission_enabled = true  # no reflections to light real metal here: a warm glow reads as gold
		gold.emission = Color(str(it["gold_tint"])) * 0.35
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = gold
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A soft golden halo on the floor makes it findable without a real light (cheap on the web).
	var halo := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.26
	cyl.height = 0.004
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.albedo_color = Color(1.0, 0.82, 0.3, 0.45)
	cyl.material = hm
	halo.mesh = cyl
	halo.position.y = 0.006
	root.add_child(halo)
	var p: Vector2 = HouseConfig.room_point(HouseConfig.room(str(it.get("room", ""))), it.get("pos", [0, 0]))
	root.position = Vector3(p.x, builder.floor_map.height_at(p), p.y)  # rests on a rug if there is one
	add_child(root)
	items[key] = root


func _spawn_milk(mcfg: Dictionary) -> void:
	for it in mcfg.get("items", []):
		var root := Node3D.new()
		root.name = "Milk"
		var m: Node3D = ModelFit.build({"path": str(mcfg.get("model", "")), "height_m": float(mcfg.get("height_m", 0.22))})
		root.add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p: Vector2 = HouseConfig.room_point(HouseConfig.room(str((it as Dictionary).get("room", ""))), (it as Dictionary).get("pos", [0, 0]))
		var h: float = builder.floor_map.height_at(p) if builder.floor_map != null else 0.0
		root.position = Vector3(p.x, h, p.y)
		add_child(root)
		milk_nodes.append(root)


func _reset_run() -> void:
	var st: Dictionary = data.get("start", {})
	var p: Vector2 = HouseConfig.vec2(st.get("pos", [0, 0]))
	var yaw: float = deg_to_rad(float(st.get("yaw_deg", -90.0)))
	crawl.setup(data.get("crawl", {}), collision, p, yaw)
	run.setup(data.get("run", {}), collision, p, yaw)
	phase = Phase.CRAWL
	stamina = _stam("max", 100.0)
	input.reset()
	call_cooldown_t = 0.0
	mom_reply_t = -1.0
	cat_immune_t = 0.0
	cat_meow_t = 0.0
	play_immune_t = 0.0
	aim = p + Vector2(cos(yaw), sin(yaw)) * float(input.cfg.get("aim_forward_m", 1.5))
	camera.target_size = float(data["camera"].get("crawl_size_m", 4.2))
	camera.snap(Vector3(p.x, 0.0, p.y))
	_set_room(HouseConfig.room_at(p))
	hud.reset_crawl_rule()
	hud.set_phase(&"crawl")
	hud.show_caption(_caption("start", "Bean wants Mama! Crawl out of your room."), 3.2)


## Level text from "captions" (D-044), else the house's.
func _caption(key: String, fallback: String) -> String:
	return str((data.get("captions", {}) as Dictionary).get(key, fallback))


func _stam(key: String, default: float = 0.0) -> float:
	return float((data.get("stamina", {}) as Dictionary).get(key, default))


# --- input --------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameState.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		input.note_mouse_motion((event as InputEventMouseMotion).relative)
	if event.is_action_pressed("call_mom"):
		call_mom()
		get_viewport().set_input_as_handled()
		return
	if phase == Phase.CRAWL:
		for action in LIMB_ACTIONS:
			if event.is_action_pressed(action):
				hud.note_crawl_press()
				break
	elif phase == Phase.RUN:
		if event.is_action_pressed("limb_lk"):
			_stride_queue.append(RunSim.LEFT)
		elif event.is_action_pressed("limb_rk"):
			_stride_queue.append(RunSim.RIGHT)


## Reads controllers / aim keys / mouse and sets `aim` (D-029). Trigger presses become strides.
func _update_aim() -> void:
	input.poll()
	_apply_input()


## Everything after input.poll(), split out so tests can input.feed() raw values instead.
func _apply_input() -> void:
	for action in input.take_presses():
		if phase == Phase.CRAWL and action in LIMB_ACTIONS:
			hud.note_crawl_press()
		elif phase == Phase.RUN:
			if action == "limb_lk":
				_stride_queue.append(RunSim.LEFT)
			elif action == "limb_rk":
				_stride_queue.append(RunSim.RIGHT)
	var running: bool = phase >= Phase.RUN
	var base: Vector2 = run.pos if running else crawl.pos
	var heading: Vector2 = run.forward() if running else crawl.forward()
	var mouse_fp: Variant = null
	if input.source == HouseInput.AimSource.MOUSE:
		mouse_fp = camera.floor_point(get_viewport().get_mouse_position())
	aim = input.resolve_aim(base, heading, camera.screen_dir_to_floor, mouse_fp)
	if aim_override != null:
		aim = aim_override


func limb_held(action: String) -> bool:
	return Input.is_action_pressed(action) or input.trigger_holds(action)


func _crawl_lifts() -> Array:
	return [limb_held("limb_lh"), limb_held("limb_rh"), limb_held("limb_lk"), limb_held("limb_rk")]


## Bean calls Mama (D-029): bubble + giggle now, Mama answers after a beat with a hint for the room
## Bean is in and a floor arrow pointing the way ("call_mom" in data/house.json).
func call_mom() -> bool:
	if phase == Phase.GOAL or call_cooldown_t > 0.0:
		return false
	var cm: Dictionary = data.get("call_mom", {})
	call_cooldown_t = float(cm.get("cooldown_sec", 3.0))
	mom_reply_t = float(cm.get("reply_delay_sec", 0.95))
	avatar.show_bubble(str(cm.get("bubble", "Mama?")), float(cm.get("bubble_sec", 0.9)))
	AudioDirector.play(&"giggle", 1.35, -2.0)
	return true


func _mom_reply() -> void:
	var cm: Dictionary = data.get("call_mom", {})
	var hint: Dictionary = (cm.get("hints", {}) as Dictionary).get(current_room, cm.get("default_hint", {})) as Dictionary
	var text: String = str(hint.get("text", ""))
	if mom.turned:
		text = "Mama: \"I see you! Come to Mama!\""
	var tw: Variant = hint.get("toward", "mom")
	var target: Vector2 = mom.floor_pos() if (tw is String or mom.turned) else HouseConfig.vec2(tw)
	var from: Vector2 = crawl.pos if phase <= Phase.STAND else run.pos
	if hint.has("route") and not mom.turned:
		target = route_target(hint["route"] as Array, from, mom.floor_pos())
	gizmo.show_hint(from, target, float(cm.get("arrow_sec", 2.4)), float(cm.get("arrow_len_m", 0.9)))
	AudioDirector.play_parent_voice()
	hud.show_caption(text, float(cm.get("reply_sec", 2.6)))
	mom_replies += 1


## D-046: a route is a polyline of world waypoints ending at Mama; the arrow points at the end of the
## segment Bean is nearest to (so it leads round the hedges, never through them).
static func route_target(route: Array, from: Vector2, mom_pos: Vector2) -> Vector2:
	var pts: Array[Vector2] = []
	for w in route:
		pts.append(HouseConfig.vec2(w))
	pts.append(mom_pos)
	var best: int = 0
	var best_d: float = INF
	for i in range(pts.size() - 1):
		var d: float = from.distance_to(Geometry2D.get_closest_point_to_segment(from, pts[i], pts[i + 1]))
		if d < best_d - 0.01:
			best_d = d
			best = i
	return pts[best + 1]


# --- frame ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not GameState.run_active and phase != Phase.GOAL:
		return
	_update_aim()
	_acc = minf(_acc + delta, SIM_DT * MAX_STEPS_PER_FRAME)
	while _acc >= SIM_DT:
		_acc -= SIM_DT
		_sim_step(SIM_DT)
	_present(delta)


func _sim_step(dt: float) -> void:
	var cost_mult: float = 1.0
	var speed_mult: float = 1.0
	for key in collected.keys():
		var it: Dictionary = data["golden_items"][key]
		cost_mult *= float(it.get("stamina_cost_mult", 1.0))
		speed_mult *= float(it.get("speed_mult", 1.0))
	crawl.speed_mult = speed_mult
	run.speed_mult = speed_mult
	var resting: bool = resting_t > 0.0
	if resting:
		resting_t -= dt
		if resting_t <= 0.0:
			stamina = _stam("exhausted_refill", 45.0)
			avatar.set_sleepy(false)
	match phase:
		Phase.CRAWL:
			var raw_lifts: Array = _crawl_lifts()
			if raw_lifts.has(true):
				hud.note_crawl_press()
			hud.tick_crawl_rule(dt)
			var lifts: Array = [false, false, false, false] if resting else raw_lifts
			crawl.step(dt, lifts, aim)
			_handle_crawl_events(cost_mult)
			if lifts.has(true):
				idle_t = 0.0
			_check_phase_switch()
		Phase.STAND:
			stand_t += dt
			crawl.step(dt, [false, false, false, false], aim)
			crawl.events.clear()
			if stand_t >= float(data["phase_switch"].get("stand_up_time", 1.6)):
				_start_run()
		Phase.RUN:
			if not resting:
				for side in _stride_queue:
					run.stride(side)
					idle_t = 0.0
			_stride_queue.clear()
			var arm_l: bool = limb_held("limb_lh") and not resting
			var arm_r: bool = limb_held("limb_rh") and not resting
			run.step(dt, arm_l, arm_r, aim if not resting else run.pos + run.forward())
			_handle_run_events(cost_mult)
			_check_living_call(dt)
			_check_goal()
		Phase.GOAL:
			goal_t += dt
	idle_t += dt
	call_cooldown_t = maxf(0.0, call_cooldown_t - dt)
	if mom_reply_t >= 0.0:
		mom_reply_t -= dt
		if mom_reply_t < 0.0:
			_mom_reply()
	if not resting and idle_t > _stam("regen_delay", 1.1):
		stamina = minf(_stam("max", 100.0), stamina + _stam("regen_per_sec", 5.0) * dt)
	_check_items()
	_check_cat(dt)
	_check_play(dt)
	_check_milk()


func _spend(amount: float) -> void:
	if resting_t > 0.0 or phase == Phase.GOAL:
		return
	stamina = maxf(0.0, stamina - amount)
	if stamina <= 0.0:
		EventBus.exhausted.emit()
		resting_t = _stam("exhausted_rest", 2.8)
		avatar.set_sleepy(true)
		AudioDirector.play(&"yawn")
		hud.show_caption("Bean is tired... a little rest.", resting_t)


func _handle_crawl_events(cost_mult: float) -> void:
	for e in crawl.events:
		match str(e["type"]):
			"plant":
				var dist: float = float(e["dist"])
				_spend((_stam("plant_cost") + dist * _stam("plant_cost_per_m")) * cost_mult)
				if dist > 0.02:
					AudioDirector.play(&"step_crawl", randf_range(0.9, 1.15), -4.0)
			"fall":
				GameState.falls += 1
				_spend(_stam("fall_cost") * cost_mult)
				AudioDirector.play(&"fall")
				if not e.has("cause"):  # a knock (the cat) shows its own caption
					hud.show_caption(_fall_caption(e["dir_local"]), 1.6)
	crawl.events.clear()


func _handle_run_events(cost_mult: float) -> void:
	for e in run.events:
		match str(e["type"]):
			"stride":
				_spend(_stam("stride_cost") * cost_mult)
				var grade: StringName = e["grade"]
				if grade == &"good":
					AudioDirector.play(&"step_walk", randf_range(0.95, 1.1), -3.0)
				else:
					AudioDirector.play(&"step_bad", 1.0, -2.0)
			"fall":
				GameState.falls += 1
				_spend(_stam("fall_cost") * cost_mult)
				AudioDirector.play(&"fall")
				if not e.has("cause"):  # a knock (the cat) shows its own caption
					hud.show_caption(_fall_caption(e["dir_local"]), 1.6)
			"bonk":
				GameState.bonks += 1
				AudioDirector.play(&"bonk")
	run.events.clear()


static func _fall_caption(dir_local: Vector2) -> String:
	if absf(dir_local.x) >= absf(dir_local.y):
		return "Oops! Fell forward." if dir_local.x > 0.0 else "Oops! Plop, sat down."
	return "Oops! Tipped to the left." if dir_local.y < 0.0 else "Oops! Tipped to the right."


func _check_phase_switch() -> void:
	if crawl.is_fallen():
		return
	var ps: Dictionary = data.get("phase_switch", {})
	if HouseConfig.room_at(crawl.pos) != str(ps.get("room", "corridor")):
		return
	if crawl.pos.x > float(ps.get("run_x", 0.0)):
		return
	phase = Phase.STAND
	stand_t = 0.0
	hud.set_phase(&"stand")
	hud.show_caption("Bean pulls up and stands!", 1.8)
	AudioDirector.play(&"event_complete")


func _start_run() -> void:
	run.reset_pose(crawl.pos, crawl.yaw)
	phase = Phase.RUN
	_stride_queue.clear()
	camera.target_size = float(data["camera"].get("run_size_m", 6.2))
	hud.set_phase(&"run")
	hud.show_caption(_caption("run", "Now RUN to the living room!"), 2.2)
	EventBus.stage_changed.emit(&"walk")


func _check_living_call(dt: float) -> void:
	var lc: Dictionary = data.get("living_call", {})
	if not called:
		var room_id: String = str(lc.get("room", "living"))
		var r: Rect2 = HouseConfig.room_rect(HouseConfig.room(room_id))
		var inside: bool = r.has_point(run.pos) and run.pos.y < r.end.y - float(lc.get("min_depth_m", 0.45))
		if lc.has("zone"):  # D-046: a world rect (the playground's last lane)
			var z: Array = lc["zone"]
			inside = Rect2(float(z[0]), float(z[1]), float(z[2]) - float(z[0]), float(z[3]) - float(z[1])).has_point(run.pos)
		if inside:
			called = true
			call_t = 0.0
			avatar.show_bubble("MAMAA!", 1.8)
			AudioDirector.play(&"giggle", 1.2)
			hud.set_phase(&"call")
			hud.show_caption("Bean: \"MAMAA!\"", 1.4)
		return
	if call_t >= 0.0:
		call_t += dt
		if call_t >= float(lc.get("turn_delay", 0.55)) and not mom.turned:
			mom.turn_to(run.pos, float(lc.get("turn_time", 0.9)))
			AudioDirector.play_parent_voice()
			hud.show_caption("Mama: \"Bean?! Come here, sweetie!\"", 2.6)


func _check_goal() -> void:
	if not mom.turned or run.is_fallen():
		return
	var g: Dictionary = data.get("goal", {})
	if run.pos.distance_to(mom.floor_pos()) > float(g.get("radius_m", 0.75)):
		return
	phase = Phase.GOAL
	goal_t = 0.0
	run.speed = 0.0
	var to_mom: Vector2 = mom.floor_pos() - run.pos
	run.yaw = to_mom.angle()
	mom.hug()
	hud.set_phase(&"goal")
	hud.show_caption("Bean made it to Mama!", 3.0)
	camera.target_size = float(data["camera"].get("goal_size_m", 5.0))
	GameState.complete_goal()


func _check_items() -> void:
	var gi: Dictionary = data.get("golden_items", {})
	var r: float = float(gi.get("pickup_radius_m", 0.42))
	var probes: Array[Vector2] = []
	if phase == Phase.RUN or phase == Phase.GOAL:
		probes.append(run.pos)
	else:
		probes.append(crawl.pos)
		probes.append(crawl.chest_point())
		probes.append(crawl.limb_pos[CrawlSim.LH])
		probes.append(crawl.limb_pos[CrawlSim.RH])
	for key in items.keys():
		if collected.has(key):
			continue
		var node: Node3D = items[key]
		var ip := Vector2(node.position.x, node.position.z)
		for p in probes:
			if p.distance_to(ip) < r:
				_collect(key)
				break


## Floor points of Bean's body for touch checks, with the body radius of the current phase.
func _bean_probes() -> Array[Vector2]:
	var probes: Array[Vector2] = []
	if phase == Phase.RUN or phase == Phase.GOAL:
		probes.append(run.pos)
	else:
		probes.append(crawl.pos)
		probes.append(crawl.chest_point())
	return probes


func _bean_radius() -> float:
	var key: String = "run" if phase >= Phase.RUN else "crawl"
	return float((data.get(key, {}) as Dictionary).get("body_radius", 0.15))


## Mochi (D-030): patrol, a meow when Bean gets close, and the bump.
func _check_cat(dt: float) -> void:
	if cat == null:
		return
	cat.sim_step(dt)
	cat_immune_t = maxf(0.0, cat_immune_t - dt)
	cat_meow_t = maxf(0.0, cat_meow_t - dt)
	if phase == Phase.GOAL or phase == Phase.STAND:
		return
	var probes: Array[Vector2] = _bean_probes()
	var near: float = INF
	var hit_from: Vector2 = Vector2.ZERO
	for p in probes:
		var d: float = cat.distance_to(p)
		if d < near:
			near = d
			hit_from = p
	var cc: Dictionary = cat.cfg
	if near < float(cc.get("meow_radius_m", 1.6)) and cat_meow_t <= 0.0:
		cat_meow_t = float(cc.get("meow_cooldown_sec", 4.5))
		AudioDirector.play(&"cat_meow", randf_range(0.92, 1.12), -3.0)
	var fallen: bool = run.is_fallen() if phase == Phase.RUN else crawl.is_fallen()
	if cat_immune_t > 0.0 or fallen:
		return
	if near > float(cc.get("hit_radius_m", 0.14)) + _bean_radius():
		return
	var away: Vector2 = hit_from - cat.closest_point(hit_from)
	if away.length() < 0.001:
		away = Vector2(-cat.heading.y, cat.heading.x)
	if phase == Phase.RUN:
		run.knock_over(away)
	else:
		crawl.knock_over(away)
	cat_immune_t = float(cc.get("immune_sec", 3.0))
	cat.bumped()
	GameState.cat_bumps += 1
	_spend(float(cc.get("stamina_cost", 12.0)))
	AudioDirector.play(&"cat_hiss", 1.0, -2.0)
	hud.show_caption("%s bumped into Bean! Oof." % str(cc.get("name", "The cat")), 1.8)
	EventBus.cat_bumped.emit(GameState.cat_bumps)


## Playgroup hazards (D-045): a ball, a ball-pushing kid or the toy car knocks Bean over.
func _check_play(dt: float) -> void:
	if play == null:
		return
	play.sim_step(dt)
	play_immune_t = maxf(0.0, play_immune_t - dt)
	if phase == Phase.GOAL or phase == Phase.STAND or play_immune_t > 0.0:
		return
	if (run.is_fallen() if phase == Phase.RUN else crawl.is_fallen()):
		return
	var hit: Dictionary = play.nearest(_bean_probes())
	if hit.is_empty():
		return
	var h: PlayHazards.Hazard = hit["hazard"]
	if float(hit["dist"]) > float(h.cfg.get("hit_radius_m", 0.06)) + _bean_radius():
		return
	var from: Vector2 = hit["from"]
	var away: Vector2 = from - h.sim.closest_point(from)
	if away.length() < 0.001:
		away = Vector2(-h.sim.heading.y, h.sim.heading.x)
	if phase == Phase.RUN:
		run.knock_over(away)
	else:
		crawl.knock_over(away)
	play_immune_t = float(h.cfg.get("immune_sec", 2.5))
	play.bumped(h, from)
	GameState.play_bumps += 1
	EventBus.play_bumped.emit(h.kind, GameState.play_bumps)
	_spend(float(h.cfg.get("stamina_cost", 10.0)))
	AudioDirector.play(&"bonk", 1.25 if h.kind == &"ball" else 0.85, -2.0)
	var what: String = "%s's ball" % h.name if h.kind == &"ball" else "%s's toy car" % h.name
	hud.show_caption("%s bumped into Bean! Oof." % what, 1.8)


## Milk bottles (D-030): a touch drinks one for energy.
func _check_milk() -> void:
	if milk_nodes.is_empty() or phase == Phase.GOAL:
		return
	var mcfg: Dictionary = (data.get("pickups", {}) as Dictionary).get("milk", {}) as Dictionary
	var r: float = float(mcfg.get("radius_m", 0.38))
	var probes: Array[Vector2] = _bean_probes()
	if phase == Phase.CRAWL:
		probes.append(crawl.limb_pos[CrawlSim.LH])
		probes.append(crawl.limb_pos[CrawlSim.RH])
	for node in milk_nodes.duplicate():
		var mp := Vector2(node.position.x, node.position.z)
		for p in probes:
			if p.distance_to(mp) < r:
				_drink_milk(node, float(mcfg.get("stamina", 35.0)))
				break


func _drink_milk(node: Node3D, amount: float) -> void:
	milk_nodes.erase(node)
	if resting_t > 0.0:
		resting_t = 0.0
		avatar.set_sleepy(false)
	stamina = minf(_stam("max", 100.0), stamina + amount)
	GameState.milk += 1
	AudioDirector.play(&"milk")
	hud.show_caption("Milk! +%d energy" % int(amount), 1.6)
	var tw := create_tween()
	tw.tween_property(node, "position:y", node.position.y + 0.5, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "scale", Vector3.ONE * 0.01, 0.35)
	tw.tween_callback(node.queue_free)


func _collect(key: String) -> void:
	collected[key] = true
	var it: Dictionary = data["golden_items"][key]
	var node: Node3D = items[key]
	var tw := create_tween()
	tw.tween_property(node, "position:y", 0.9, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(node, "scale", Vector3.ONE * 1.6, 0.5)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.3)
	tw.tween_callback(node.hide)
	AudioDirector.play(&"milk")
	AudioDirector.play(&"event_complete", 1.2, -3.0)
	GameState.treasures += 1
	EventBus.treasure_found.emit(key, GameState.treasures, items.size())
	hud.set_item(key, str(it.get("label", key)), str(it.get("effect", "")))
	hud.show_caption("Found the %s!  %s" % [str(it.get("label", key)), str(it.get("effect", ""))], 2.6)


func _set_room(room_id: String) -> void:
	if room_id == "" or room_id == current_room:
		return
	current_room = room_id
	var r: Dictionary = HouseConfig.room(room_id)
	hud.show_room(str(r.get("name", room_id)))
	EventBus.room_entered.emit(room_id, str(r.get("name", room_id)))


# --- presentation ---------------------------------------------------------------------------------

func _present(delta: float) -> void:
	var p: Vector2
	match phase:
		Phase.CRAWL:
			avatar.show_crawl(crawl, delta)
			gizmo.draw_crawl(crawl, aim)
			p = crawl.pos + crawl.forward() * 0.12
		Phase.STAND:
			var t: float = clampf(stand_t / float(data["phase_switch"].get("stand_up_time", 1.6)), 0.0, 1.0)
			avatar.show_crawl(crawl, delta, t)
			gizmo.clear()
			p = crawl.pos
		Phase.RUN:
			avatar.show_run(run, delta, &"call" if called and call_t >= 0.0 and call_t < 0.9 else &"run")
			gizmo.draw_run(run)
			p = run.pos + run.forward() * run.speed * float(data["camera"].get("look_ahead_run_m", 0.8)) / maxf(1.0, float(data["run"].get("max_speed", 2.7)))
		Phase.GOAL:
			avatar.show_run(run, delta, &"hug")
			gizmo.clear()
			p = (run.pos + mom.floor_pos()) * 0.5
	mom.track(run.pos if phase >= Phase.RUN else crawl.pos, delta)
	_set_room(HouseConfig.room_at(crawl.pos if phase <= Phase.STAND else run.pos))
	camera.target_pos = Vector3(p.x, 0.0, p.y)
	var focus: Vector2 = crawl.pos if phase <= Phase.STAND else run.pos
	var cut: Dictionary = data.get("cutout", {})
	var room_cfg: Dictionary = HouseConfig.room(current_room)
	var room_rect: Rect2 = HouseConfig.room_rect(room_cfg) if current_room != "" else Rect2()
	var strip: float = float(room_cfg.get("cut_strip_m", cut.get("room_strip_m", 0.16)))
	Cutout.set_focus(Vector3(focus.x, 0.3, focus.y), camera.to_camera_dir(), room_rect,
		Vector4(float(cut.get("min_h", 0.32)), float(cut.get("radius_m", 0.85)), strip, 1.0))
	if cat != null:
		cat.present(delta)
	if play != null:
		play.present(delta)
	for mn in milk_nodes:
		mn.rotation.y += delta * 1.2
	for key in items.keys():
		if not collected.has(key):
			var n: Node3D = items[key]
			n.rotation.y += delta * 1.6
			n.get_child(0).position.y = 0.12 + sin(Time.get_ticks_msec() * 0.004) * 0.03
	hud.set_energy(stamina, _stam("max", 100.0), resting_t > 0.0)
