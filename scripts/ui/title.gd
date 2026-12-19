class_name TitleScreen
extends Control
## Main menu (D-032, look D-034): Bean's nursery built live behind a menu column (the real room from data/house.json
## through HouseBuilder, the isometric camera and the wall cutaway), with Bean crawling between wander
## points on the real CrawlSim + BabyAvatar. Buttons: Play, How to Play, Achievements, Settings,
## Credits; each opens a ModalPanel and takes the focus back when it closes. Mouse, keyboard or gamepad
## (D-pad / stick move, A presses, B / Esc closes a panel). Play also unlocks web audio, and before the
## very first run it shows the How to Play slides first. Key hints at the bottom follow the device.
## Numbers and texts: data/house.json "main_menu".

const SIM_DT := 1.0 / 120.0
const GAIT_PAIRS: Array = [[true, false, false, true], [false, true, true, false]]  # LH+RK, RH+LK

var play_btn: Button
var howto_btn: Button
var achievements_btn: Button
var settings_btn: Button
var credits_btn: Button
var buttons: Array[Button] = []
var best_time_label: Label
var best_stamp: Stamp
var hint_bar: HintBar
var achievements_panel: AchievementsPanel
var settings_panel: SettingsPanel
var credits_panel: CreditsPanel
var level_panel: LevelSelectPanel
var tutorial: TutorialPopup

var viewport: SubViewport
var camera: IsoCamera
var builder: HouseBuilder
var room_rect: Rect2
var cfg: Dictionary = {}
var _crawl := CrawlSim.new()
var _avatar: BabyAvatar
var _wander: Array[Vector2] = []
var _wander_i: int = 0
var _t: float = 0.0
var _acc: float = 0.0
var _start_after_tutorial: bool = false
var _level_id: String = HouseConfig.DEFAULT_LEVEL


func _ready() -> void:
	HouseConfig.set_level(HouseConfig.DEFAULT_LEVEL)  # the backdrop is Bean's room (D-044)
	HouseConfig.bind_input()
	cfg = HouseConfig.section("main_menu")
	_build_world()
	_build_menu()
	_build_panels()
	refresh()
	AudioDirector.play_menu_music()  # D-041: the lullaby (web audio starts on the first click / key)
	UiFocus.grab_later(play_btn)  # Enter / A starts without a mouse (D-029)


func _exit_tree() -> void:
	Cutout.disable()


# --- 3D backdrop ----------------------------------------------------------------------------------

func _build_world() -> void:
	var d: Dictionary = HouseConfig.data()
	var svc := SubViewportContainer.new()
	svc.name = "Backdrop"
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.size = Vector2i(1280, 720)
	svc.add_child(viewport)

	var light: Dictionary = (d.get("lighting", {}) as Dictionary).duplicate()
	light["bg_color"] = str(cfg.get("bg_color", light.get("bg_color", "#3B3340")))
	HouseBuilder.build_lighting(viewport, light)
	var room_id: String = str(cfg.get("room", "baby_room"))
	builder = HouseBuilder.new()
	builder.name = "Room"
	viewport.add_child(builder)
	builder.build_single_room(d, room_id, cfg.get("extra_walls", []) as Array)
	var room: Dictionary = HouseConfig.room(room_id)
	room_rect = HouseConfig.room_rect(room)
	for p in cfg.get("wander_points", []):
		_wander.append(HouseConfig.room_point(room, p))
	if _wander.is_empty():
		_wander.append(room_rect.get_center())

	camera = IsoCamera.new()
	viewport.add_child(camera)
	camera.configure(d.get("camera", {}))
	camera.current = true
	camera.target_size = float(cfg.get("camera_size_m", 4.6))
	var c: Vector2 = room_rect.get_center()
	camera.snap(Vector3(c.x, 0.0, c.y))
	camera.h_offset = -float(cfg.get("view_shift", 0.3)) * camera.target_size

	var start: Vector2 = _wander[0]
	_crawl.setup(d.get("crawl", {}), builder.collision, start, -PI * 0.5)
	_avatar = BabyAvatar.new()
	viewport.add_child(_avatar)
	_avatar.setup(d.get("avatar", {}), d.get("crawl", {}), d.get("run", {}))
	_avatar.floor_map = builder.floor_map
	_wander_i = 1 % _wander.size()
	_avatar.show_crawl(_crawl, 0.0)
	_update_cutout()


func _process(delta: float) -> void:
	_acc = minf(_acc + delta, SIM_DT * 8.0)
	while _acc >= SIM_DT:
		_acc -= SIM_DT
		_sim_step(SIM_DT)
	_avatar.show_crawl(_crawl, delta)
	_update_cutout()


## Diagonal gait toward the current wander point; the next point once Bean is close.
func _sim_step(dt: float) -> void:
	_t += dt
	var lift_sec: float = float(cfg.get("gait_lift_sec", 0.24))
	var cycle: float = lift_sec + float(cfg.get("gait_rest_sec", 0.14))
	var lifting: bool = fmod(_t, cycle) < lift_sec
	var lifts: Array = GAIT_PAIRS[int(_t / cycle) % 2] if lifting else [false, false, false, false]
	var goal: Vector2 = _wander[_wander_i]
	if _crawl.pos.distance_to(goal) < float(cfg.get("wander_reach_m", 0.3)):
		_wander_i = (_wander_i + 1) % _wander.size()
		goal = _wander[_wander_i]
	_crawl.step(dt, lifts, goal)
	_crawl.events.clear()
	if not room_rect.has_point(_crawl.pos):  # never expected; keeps the backdrop safe
		_crawl.reset_pose(_wander[0], -PI * 0.5)


func _update_cutout() -> void:
	var cut: Dictionary = HouseConfig.section("cutout")
	var room: Dictionary = HouseConfig.room(str(cfg.get("room", "baby_room")))
	var strip: float = float(room.get("cut_strip_m", cut.get("room_strip_m", 0.16)))
	Cutout.set_focus(Vector3(_crawl.pos.x, 0.3, _crawl.pos.y), camera.to_camera_dir(), room_rect,
		Vector4(float(cut.get("min_h", 0.32)), float(cut.get("radius_m", 0.85)), strip, 1.0))


func bean_pos() -> Vector2:
	return _crawl.pos


# --- menu column (look: D-034) ----------------------------------------------------------------------

func _build_menu() -> void:
	# Warm cocoa fade from the left keeps the column readable over the bright nursery.
	var fade := UiKit.side_fade(Color(UiKit.INK, 0.82), 0.3, 0.62)
	fade.name = "SideFade"
	add_child(fade)
	var col := VBoxContainer.new()
	col.name = "MenuColumn"
	col.add_theme_constant_override("separation", 10)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.anchor_bottom = 1.0
	col.offset_left = 64
	col.offset_right = 64 + 420
	col.offset_top = 20
	col.offset_bottom = -78
	add_child(col)

	col.add_child(_build_logo())
	var tape := Stamp.new(str(cfg.get("subtitle", "Crawl out of your room, stand up, and run to Mama!")), 18, UiKit.PEACH, -1.0)
	tape.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(tape)
	best_stamp = Stamp.new("", 18, UiKit.GOLD, 2.0)
	best_stamp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	best_time_label = best_stamp.label
	col.add_child(best_stamp)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	var pad_top := Control.new()
	pad_top.custom_minimum_size.y = 4
	btns.add_child(pad_top)
	col.add_child(btns)
	play_btn = _menu_button("Play", btns, 28)
	play_btn.theme_type_variation = UiKit.PRIMARY
	howto_btn = _menu_button("How to Play", btns)
	achievements_btn = _menu_button("Achievements", btns)
	settings_btn = _menu_button("Settings", btns)
	credits_btn = _menu_button("Credits", btns)
	play_btn.name = "PlayButton"
	achievements_btn.name = "AchievementsButton"
	# Wrap-around focus: down from Credits goes back to Play.
	play_btn.focus_neighbor_top = play_btn.get_path_to(credits_btn)
	credits_btn.focus_neighbor_bottom = credits_btn.get_path_to(play_btn)
	play_btn.pressed.connect(_on_play)

	var pill := PanelContainer.new()
	pill.name = "HintPill"
	pill.add_theme_stylebox_override("panel", UiKit.hud_box())
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.anchor_top = 1.0
	pill.anchor_bottom = 1.0
	pill.offset_left = 64
	pill.offset_top = -62
	pill.offset_bottom = -20
	pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(pill)
	hint_bar = HintBar.new([["nav", "move"], ["accept", "select"], ["back", "back"]], 16, 26.0)
	pill.add_child(hint_bar)


## The title as three stacked, tilted word stickers (GameLogo, shared with Credits).
func _build_logo() -> Control:
	return GameLogo.new(cfg.get("logo_words", ["Baby", "First", "Step"]) as Array, 50)


func _menu_button(text: String, parent: Control, px: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 46 if px <= 22 else 58)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", px)
	parent.add_child(b)
	buttons.append(b)
	return b


func _build_panels() -> void:
	achievements_panel = AchievementsPanel.new()
	add_child(achievements_panel)
	settings_panel = SettingsPanel.new()
	add_child(settings_panel)
	credits_panel = CreditsPanel.new()
	add_child(credits_panel)
	level_panel = LevelSelectPanel.new()
	add_child(level_panel)
	level_panel.closed.connect(func() -> void: UiFocus.grab_later(play_btn))
	level_panel.level_chosen.connect(_on_level_chosen)
	tutorial = TutorialPopup.new()
	add_child(tutorial)
	_link(achievements_btn, achievements_panel)
	_link(settings_btn, settings_panel)
	_link(credits_btn, credits_panel)
	howto_btn.pressed.connect(tutorial.open)
	tutorial.closed.connect(_on_tutorial_closed)
	settings_panel.save_reset.connect(refresh)


## Button opens the panel; closing the panel puts the focus back on that button.
func _link(btn: Button, panel: ModalPanel) -> void:
	btn.pressed.connect(panel.open)
	panel.closed.connect(func() -> void: UiFocus.grab_later(btn))


func any_panel_open() -> bool:
	for p: ModalPanel in [achievements_panel, settings_panel, credits_panel, tutorial, level_panel]:
		if p.visible:
			return true
	return false


func _on_play() -> void:
	AudioDirector.play(&"milk")  # also wakes web audio on the click; run_started swaps the lullaby for the game music
	level_panel.open()


## A level card was picked (D-044): start it (the very first time, the How to Play slides come first).
func _on_level_chosen(id: String) -> void:
	_level_id = id
	if not GameState.tutorial_seen:
		_start_after_tutorial = true  # first run ever: How to Play first, then straight into the game
		tutorial.open()
		return
	_start_level()


## The data switches only now: the menu backdrop keeps running on the house until the run replaces it.
func _start_level() -> void:
	HouseConfig.set_level(_level_id)
	EventBus.restart_requested.emit()


func _on_tutorial_closed() -> void:
	GameState.mark_tutorial_seen()
	if _start_after_tutorial:
		_start_after_tutorial = false
		_start_level()
		return
	UiFocus.grab_later(howto_btn)


func refresh() -> void:
	if GameState.best_time_sec > 0.0:
		best_time_label.text = "Best Time: %.1f s" % GameState.best_time_sec
	else:
		best_time_label.text = "Reach Mama before naptime!"
	best_stamp._fit()
