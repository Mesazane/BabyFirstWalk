extends SceneTree
## Windowed screenshots of every menu (D-034) on keyboard and controller prompts. Not part of the export.
## Run: godot --path . --resolution 1280x720 -s res://tests/ui_capture.gd -- <out_dir>

var out: String = "user://"
var main  # MainController (untyped: autoloads are not known when -s scripts compile)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var gs: Node = root.get_node("GameState")
	gs.persistence_enabled = false
	gs.tutorial_seen = true
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(main)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _device(pad: bool) -> void:
	var dev: Node = root.get_node("InputDevice")
	dev.pad_count = 1 if pad else 0
	dev.set_gamepad_active(pad)


func _run() -> void:
	await _frames(20)
	var title: Node = main._current_screen
	await _shot("01_title_keyboard")
	_device(true)
	await _shot("02_title_pad")
	_device(false)
	title.settings_btn.pressed.emit()
	await _shot("03_settings_general")
	var sp: Node = title.settings_panel
	sp.show_tab(1)
	sp.tabs[1].grab_focus()
	await _shot("04_settings_keyboard")
	sp.begin_listen("call_mom", false)
	await _shot("05_settings_listening")
	sp.cancel_listen()
	_device(true)
	sp.show_tab(2)
	sp.pad_buttons["limb_lh"].grab_focus()
	await _shot("06_settings_controller")
	sp.close()
	_device(false)
	title.tutorial.open()
	await _shot("07_tutorial")
	_device(true)
	title.tutorial.show_page(3)
	await _shot("07b_tutorial_last_pad")
	_device(false)
	title.tutorial.close()
	title.achievements_btn.pressed.emit()
	await _shot("08_achievements")
	title.achievements_panel.close()
	title.credits_btn.pressed.emit()
	await _shot("08b_credits")
	title.credits_panel.close()
	main.start_game()
	await _frames(30)
	main._world.hud.show_room("Bean's Room")
	await _frames(10)
	await _shot("09_hud_keyboard")
	_device(true)
	await _shot("10_hud_pad")
	_device(false)
	root.get_node("GameState").set_paused(true)
	await _shot("11_pause")
	main.pause_menu.settings_btn.pressed.emit()
	await _shot("12_pause_settings")
	main.pause_menu.settings_panel.close()
	root.get_node("GameState").set_paused(false)
	main._world.hud.set_phase(&"run")
	await _shot("13_hud_run")
	main._clear_screen()
	var res: Node = (load("res://scenes/results.tscn") as PackedScene).instantiate()
	main.screen_host.add_child(res)
	main._current_screen = res
	res.populate(3)
	await _shot("14_results")
	quit()
