extends SceneTree
## Store-page art from the real game (itch.io cover, key art, screenshots). Not part of the export.
## Run windowed (it renders the 3D scene):
##   godot --path . --resolution 1920x1080 -s res://tests/promo_capture.gd -- <out_dir> shots
##   godot --path . --resolution 1920x1080 -s res://tests/promo_capture.gd -- <out_dir> keyart
##   godot --path . --resolution 1260x1000 -s res://tests/promo_capture.gd -- <out_dir> cover
## The cover is saved at 1260x1000 and downscaled to itch.io's 630x500.

var out: String = "user://"
var main  # MainController (untyped: autoloads are not known when -s scripts compile)
var level  # HouseLevel


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var mode: String = args[1] if args.size() > 1 else "shots"
	# Fill the window whatever its shape (the project letterboxes to 16:9).
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var gs: Node = root.get_node("GameState")
	gs.persistence_enabled = false
	gs.tutorial_seen = true
	gs.best_time_sec = 94.6
	root.get_node("AudioDirector").process_mode = Node.PROCESS_MODE_DISABLED
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(main)
	match mode:
		"cover":
			_art("cover", true)
		"keyart":
			_art("keyart", false)
		_:
			_shots()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> Image:
	await _frames(4)
	var img: Image = root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("shot ", name, " ", img.get_size())
	return img


func _start_level() -> void:
	main.start_game()
	await _frames(30)
	level = main._world
	_quiet_caption()


func _quiet_caption() -> void:
	level.hud.show_caption("", 0.0)
	level.hud._caption.modulate.a = 0.0


## Bean crawls a few diagonal steps toward `goal` and is caught mid-lift.
func _crawl_toward(goal: Vector2, steps: int) -> void:
	for i in steps:
		level.aim_override = goal
		for pair in [["limb_lh", "limb_rk"], ["limb_rh", "limb_lk"]]:
			for a in pair:
				Input.action_press(a)
			await create_timer(0.22).timeout
			for a in pair:
				Input.action_release(a)
			await create_timer(0.1).timeout
	level.aim_override = goal
	Input.action_press("limb_lh")
	Input.action_press("limb_rk")
	await create_timer(0.14).timeout


func _release_all() -> void:
	for a in ["limb_lh", "limb_rh", "limb_lk", "limb_rk"]:
		Input.action_release(a)


func _focus(p: Vector2, size_m: float) -> void:
	level.camera.target_size = size_m
	level.camera.snap(Vector3(p.x, 0.3, p.y))


# --- screenshots (HUD on, 1920x1080) -------------------------------------------------------------

func _shots() -> void:
	await _frames(30)
	await _shot("screenshot_01_title")
	var title: Node = main._current_screen
	title.tutorial.open()
	await _shot("screenshot_08_how_to_play")
	title.tutorial.close()

	await _start_level()
	var c = level.crawl
	c.reset_pose(Vector2(9.9, 3.7), -PI * 0.6)
	_focus(c.pos, 3.4)
	await _crawl_toward(Vector2(9.3, 1.2), 2)
	_focus(c.pos, 3.4)
	await _shot("screenshot_02_crawl_nursery")
	_release_all()

	# Mochi dashing across the hallway in front of Bean.
	c.reset_pose(Vector2(7.8, 1.0), PI)
	level.cat.pos = Vector2(6.5, 0.3)
	level.cat.target = 2
	level.cat.pause_t = 0.0
	_focus(Vector2(7.15, 0.75), 3.0)
	await _frames(10)
	_focus(Vector2(7.15, 0.75), 3.0)
	await _shot("screenshot_03_mochi_hallway")

	# The golden pacifier in the parents' room.
	c.reset_pose(Vector2(6.25, 4.55), 0.6)
	_focus(Vector2(6.55, 4.8), 2.8)
	await _crawl_toward(Vector2(6.9, 5.05), 1)
	_focus(Vector2(6.55, 4.8), 2.8)
	await _shot("screenshot_04_golden_pacifier")
	_release_all()

	# Standing up and running down the hallway, arm out for balance.
	c.reset_pose(Vector2(3.8, 0.85), PI)
	level._start_run()
	_quiet_caption()
	var r = level.run
	for i in 3:
		level.aim_override = Vector2(1.2, 0.7)
		level._stride_queue.append(i % 2)
		await create_timer(0.3).timeout
	Input.action_press("limb_rh")
	await create_timer(0.15).timeout
	_focus(r.pos + Vector2(-0.3, 0.0), 4.2)
	await _frames(3)
	await _shot("screenshot_05_running")
	_release_all()

	# Living room: Bean calls, Mama turns around.
	r.reset_pose(Vector2(2.0, -1.0), -PI * 0.5)
	level.camera.snap(Vector3(2.0, 0, -1.6))
	await create_timer(0.4).timeout
	level.call_mom()
	await create_timer(1.6).timeout
	await _shot("screenshot_06_mama")

	r.reset_pose(Vector2(2.55, -3.0), -PI * 0.5)
	await create_timer(1.2).timeout
	await _shot("screenshot_07_hug")

	var gs: Node = root.get_node("GameState")
	gs.elapsed_time_sec = 94.6
	gs.falls = 1
	gs.bonks = 0
	gs.treasures = 2
	main._clear_screen()
	var res: Node = (load("res://scenes/results.tscn") as PackedScene).instantiate()
	main.screen_host.add_child(res)
	main._current_screen = res
	res.populate(3)
	await _shot("screenshot_09_results")
	quit()


# --- cover / key art (no HUD, sticker logo) --------------------------------------------------------

func _art(name: String, small: bool) -> void:
	await _frames(20)
	await _start_level()
	level.hud.visible = false
	level.gizmo.visible = false
	main.pause_menu.visible = false
	_cream_background()
	var c = level.crawl
	# Bean crawls toward the camera (south-east), so the cover shows his face.
	c.reset_pose(Vector2(9.55, 3.0), PI * 0.25)
	await _crawl_toward(Vector2(10.9, 4.6), 2)
	level.gizmo.visible = false
	var size_m: float = 2.7 if small else 3.2
	level.camera.target_size = size_m
	level.camera.snap(Vector3(c.pos.x - size_m * (0.1 if small else 0.3), 0.3, c.pos.y - size_m * 0.12))
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	var vp: Vector2 = root.get_visible_rect().size
	await _logo(layer, vp, small)
	await _frames(6)
	var img: Image = await _shot(name)
	if small:
		img.resize(630, 500, Image.INTERPOLATE_LANCZOS)
		img.save_png("%s/%s_630x500.png" % [out, name])
		print("shot ", name, "_630x500")
	quit()


## The menu's cream backdrop instead of the dark void around the house.
func _cream_background() -> void:
	for n in level.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (n as WorldEnvironment).environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(str(HouseConfig.section("main_menu").get("bg_color", "#F3E2CF")))


func _logo(layer: CanvasLayer, vp: Vector2, small: bool) -> void:
	var px: int = 92 if small else 104
	var words: Array = ["Baby", "First", "Step"]
	var fills: Array[Color] = [UiKit.PAPER, UiKit.MINT, UiKit.PAPER]
	var tilts: Array[float] = [-5.0, 3.0, -3.0]
	var origin := Vector2(40, 34) if small else Vector2(90, 80)
	var offsets: Array[Vector2] = [Vector2(0, 0), Vector2(px * 2.3, px * 0.95), Vector2(px * 0.6, px * 1.95)]
	for i in 3:
		var st := Stamp.new(str(words[i]), px, fills[i], tilts[i])
		layer.add_child(st)
		st.position = origin + offsets[i]
		st.size = st.get_combined_minimum_size()
		var sb := st.panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		sb.shadow_offset = Vector2(9, 10)
		sb.set_border_width_all(5)
		st.panel.add_theme_stylebox_override("panel", sb)
	var tag := Stamp.new("Crawl. Stand up. Run to Mama!", 34 if small else 40, UiKit.GOLD, 2.0)
	layer.add_child(tag)
	# Stickers measure their text only once they are in the tree (theme font).
	await _frames(2)
	for st in layer.get_children():
		(st as Stamp)._fit()
		(st as Stamp).size = (st as Stamp).get_combined_minimum_size()
	tag.position = Vector2(vp.x - tag.size.x - (34 if small else 90), vp.y - tag.size.y - (34 if small else 80))
