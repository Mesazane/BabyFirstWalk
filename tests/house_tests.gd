extends SceneTree
## Headless tests for house mode (D-025): collision, crawl balance, run balance, layout data, and the
## floor (D-027): nothing sinks into it, contacts touch it, rugs and raised furniture are respected.
## Run: godot --headless --path . -s res://tests/house_tests.gd

const DT := 1.0 / 120.0

var _passed: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	_test_collision()
	_test_crawl_stable_and_single_lift()
	_test_crawl_tips_on_bad_lifts()
	_test_crawl_diagonal_gait_advances()
	_test_crawl_turns_toward_aim()
	_test_crawl_blocked_by_wall()
	_test_crawl_pivot_turns()
	_test_crawl_pivot_keeps_balance_rules()
	_test_input_trigger_hysteresis()
	_test_input_jittery_trigger_single_stride()
	_test_input_sticks_and_aim_fallback()
	_test_input_device_and_bindings()
	_test_cat_patrol()
	_test_knock_over()
	_test_scoring_golden_bonus()
	_test_achievement_data_and_icons()
	_test_menu_data()
	_test_run_rhythm_with_arm_balance()
	_test_run_same_leg_spam_falls()
	_test_run_bonk()
	_test_layout_data()
	_test_scoring()
	_test_nursery()
	_test_playground()
	_flow_stage = -1  # the flow test starts on the first frame, once every autoload is ready


## Every _ok() of a full run. A script error inside a test aborts the rest of that block without a
## FAIL line, so the harness checks the count too. Update it when tests are added or removed.
const EXPECTED_TESTS := 242 + 6 + 4 + 26 + 4 + 1 + 1 + 3 + 1 + 7 + 2 + 9 + 1 + 1 + 6  # + D-034 keybinds / pause settings / ui_kit_tests.gd, D-036 volume, D-038 team, D-039 hints, D-041 credits / menu music, D-044 levels, D-050 achievements, D-051 aim arc, D-057 animated photo


func _finish() -> void:
	_test_achievements_d050()
	var ran: int = _passed + _failures.size()
	_ok(ran == EXPECTED_TESTS, "Harness: every test ran (a script error skips tests silently)", "ran %d, expected %d" % [ran, EXPECTED_TESTS])
	print("\n=== HOUSE SUMMARY: %d passed, %d failed ===" % [_passed, _failures.size()])
	for f in _failures:
		printerr("FAIL DETAIL: ", f)
	quit(0 if _failures.is_empty() else 1)


# --- integration: title -> house -> Mama -> results (runtime-loaded: autoloads exist by now) ---

var _main: Node = null
var _flow_frames: int = 0
var _flow_stage: int = 0


var _ach_emits: Dictionary = {}


func _start_flow_test() -> void:
	root.get_node("GameState").persistence_enabled = false
	root.get_node("GameState").achievements.clear()  # start from none (the player's save stays untouched)
	root.get_node("EventBus").achievement_unlocked.connect(func(id: String) -> void: _ach_emits[id] = int(_ach_emits.get(id, 0)) + 1)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_main.start_game()
	_flow_stage = 1


func _process(delta: float) -> bool:
	if _flow_stage == 0:
		return false
	if _flow_stage == -1:
		_test_floor()  # needs nodes inside the tree (global transforms), so it runs on the first frame
		_test_levels_walkable()
		root.get_node("GameState").persistence_enabled = false  # rebinds save through GameState
		load("res://tests/ui_kit_tests.gd").run(self)  # D-034: keybinds, key hints, theme
		_start_flow_test()
		return false
	_flow_frames += 1
	var level: Node = _main._world
	if level == null and _flow_stage < 4:
		_ok(false, "Flow: house level exists at stage %d" % _flow_stage)
		_flow_stage = 0
		_finish()
		return false
	match _flow_stage:
		1:
			if _flow_frames < 5:
				return false
			_ok(level != null and level.get_class() == "Node3D" and level.has_method("_sim_step"), "Flow: Play starts house mode")
			_ok(level.current_room == "baby_room" and level.phase == 0, "Flow: starts crawling in Bean's room")
			_flow_input_checks(level)
			_flow_phase2_checks(level)
			_flow_achievement_checks_early(level)
			_flow_aim_arc_check(level)
			# Jump to the hallway's last third: the baby must stand up and then run.
			level.crawl.reset_pose(Vector2(3.7, 0.8), PI)
			_flow_stage = 2
			_flow_frames = 0
		2:
			if _flow_frames == 3:
				_ok(level.phase == 1, "Flow: crossing the last third of the hallway stands Bean up")
				var gsa: Node = root.get_node("GameState")
				_ok(gsa.is_unlocked("coming_mommy"), "Achievement: entering the hallway unlocks I'm Coming Mommy!")
				level._collect("pacifier")
				_ok(not gsa.is_unlocked("oh_shiny"), "Achievement: one golden item is not enough for Oh Shiny!")
				level._collect("shoes")
				_ok(gsa.is_unlocked("oh_shiny"), "Achievement: every golden item unlocks Oh Shiny!")
			# The arrow lasts arrow_sec of real time; watch every frame so slow frames cannot miss it.
			if level.mom_replies >= 1 and level.gizmo.hint_t > 0.0:
				_hint_seen = true
			if _flow_frames > 260:
				_ok(level.mom_replies == 1 and _hint_seen, "Flow: Mama answers Bean's call with a hint arrow", "replies=%d hint_seen=%s" % [level.mom_replies, _hint_seen])
				_ok(level.phase == 2, "Flow: after standing up Bean runs")
				level.run.reset_pose(Vector2(2.0, -1.0), -PI * 0.5)
				_flow_stage = 3
				_flow_frames = 0
		3:
			if _flow_frames == 5:
				_ok(level.called, "Flow: entering the living room calls Mama")
				root.get_node("GameState").set_paused(true)
			if _flow_frames == 8:
				var pm: Node = _main.pause_menu
				_ok(pm.visible and pm.resume_btn.has_focus(), "UI: the pause menu opens with Resume focused (gamepad ready)")
				var nxt: Control = pm.resume_btn.find_valid_focus_neighbor(SIDE_BOTTOM)
				_ok(nxt != null and pm.get_children().size() > 0 and nxt.is_visible_in_tree(), "UI: D-pad down from Resume reaches another pause control", str(nxt))
				var cancel := InputEventAction.new()
				cancel.action = &"ui_cancel"
				cancel.pressed = true
				pm._unhandled_input(cancel)
				_ok(not root.get_node("GameState").is_paused and not pm.visible, "UI: B / ui_cancel closes the pause menu")
				_ok(_main.get_viewport().gui_get_focus_owner() == null, "UI: no hidden button keeps focus after resuming (Space / A call Mama)")
			if _flow_frames == 10:
				_flow_pause_button_checks(level)
			if _flow_frames == 13:
				_flow_pause_tutorial_checks()
			if _flow_frames == 16:
				var pm: Node = _main.pause_menu
				_ok(pm.visible and pm.howto_btn.has_focus(), "Pause: closing How to Play goes back to the pause menu, focus on How to Play")
				_flow_pause_settings_checks()
			if _flow_frames == 19:
				_ok(_main.pause_menu.settings_btn.has_focus(), "Pause: closing Settings puts the focus on Settings")
				root.get_node("GameState").set_paused(false)
			if _flow_frames > 200:
				_ok(level.mom.turned, "Flow: Mama turns around after the call")
				level.run.reset_pose(level.mom.floor_pos() + Vector2(0, 0.6), -PI * 0.5)
				_flow_stage = 4
				_flow_frames = 0
		4:
			if _flow_frames == 5:
				_ok(level.phase == 3, "Flow: reaching Mama is the goal")
				_ok(root.get_node("GameState").is_unlocked("mama"), "Achievement: reaching Mama unlocks Ma..ma!")
				var tst: Node = _main.toast
				_ok(tst.current_id == "mama" or tst._queue.has("mama"), "Toast: Ma..ma! is shown or queued", "current=%s queue=%s" % [tst.current_id, str(tst._queue)])
			if _flow_frames == 200:
				var mc: float = level.mom.floor_contact.lowest_y() - level.mom.global_position.y
				_ok(mc > -0.002 and mc < 0.006, "Floor: hugging Mama rests on the floor (no sinking, no floating)", "clearance %.4f" % mc)
			if _flow_frames > 260:
				var screen: Node = _main._current_screen
				var is_results: bool = screen != null and screen.get_script() != null and str(screen.get_script().resource_path).ends_with("results.gd")
				_ok(is_results, "Flow: the results screen follows the hug")
				if is_results:
					_ok(screen.play_again_btn.has_focus(), "UI: results focus Play Again (A to replay)")
				_flow_stage = 5
				_flow_frames = 0
		5:
			if _flow_frames == 1:
				var cancel := InputEventAction.new()
				cancel.action = &"ui_cancel"
				cancel.pressed = true
				_main._current_screen._unhandled_input(cancel)
			if _flow_frames == 4:
				var title: Node = _main._current_screen
				var is_title: bool = title != null and title.get_script() != null and str(title.get_script().resource_path).ends_with("title.gd")
				_ok(is_title, "UI: B / ui_cancel on the results goes back to the title")
				_ok(is_title and title.play_btn.has_focus(), "UI: the title focuses Play (Enter / A starts)")
				var once: bool = true
				# The goal run starts from reset counters (no falls), so Zero Wobbles! comes too (D-052).
				for id in ["coming_mommy", "oh_shiny", "bed_time", "mama", "aw", "steady_feet"]:
					if int(_ach_emits.get(id, 0)) != 1:
						once = false
				_ok(once and _ach_emits.size() == 6, "Achievement: each of the 6 earned in the house flow fires achievement_unlocked exactly once", str(_ach_emits))
				if not is_title:
					_flow_stage = 0
					_finish()
					return false
				title.achievements_btn.pressed.emit()
			if _flow_frames == 7:
				var title: Node = _main._current_screen
				var panel: Node = title.achievements_panel
				var lit: int = 0
				for r in panel.rows:
					lit += 1 if bool(r.get_meta("unlocked")) else 0
				_ok(panel.visible and panel.rows.size() == 10 and lit == 6, "Gallery: the title's Achievements button opens all 10, unlocked ones lit", "rows=%d lit=%d" % [panel.rows.size(), lit])
				_ok(panel.header_text().contains("6 / 10"), "Gallery: header counts unlocked / total", panel.header_text())
				_ok(panel.close_btn.has_focus(), "Gallery: Close is focused (gamepad ready)")
				var cancel := InputEventAction.new()
				cancel.action = &"ui_cancel"
				cancel.pressed = true
				panel._unhandled_input(cancel)
				_ok(not panel.visible, "Gallery: B / ui_cancel closes it")
			if _flow_frames == 10:
				var title: Node = _main._current_screen
				_ok(title.achievements_btn.has_focus(), "Gallery: focus returns to the Achievements button")
				_flow_menu_checks(title)
				_flow_settings_open(title)
			if _flow_frames == 13:
				_flow_settings_checks(_main._current_screen)
			if _flow_frames == 16:
				var title: Node = _main._current_screen
				_ok(title.settings_btn.has_focus(), "Settings: focus returns to the Settings button")
				_ok(title.best_time_label.text.contains("naptime"), "Settings: the menu forgets the best time after a reset", title.best_time_label.text)
				title.credits_btn.pressed.emit()
			if _flow_frames == 19:
				var title: Node = _main._current_screen
				var cp: Node = title.credits_panel
				var want: int = (HouseConfig.section("credits").get("lines", []) as Array).size()
				_ok(cp.visible and cp.lines.size() == want and want >= 8, "Credits: every credits line from house.json is listed", "%d / %d" % [cp.lines.size(), want])
				_ok(cp.get_viewport().gui_get_focus_owner() == null and not cp.footer.visible, "Credits: no buttons, and the menu button behind lost the focus (D-042)")
				_ok(root.get_node("AudioDirector").menu_music_playing(), "Music: the main menu plays its lullaby (D-041)")
				_ok(cp.hint_bar.entries.size() == 2 and title.achievements_panel.hint_bar.entries.size() == 1, "Achievements: only the close hint (D-039); Credits: scroll + close (D-041)")
				_ok(not cp.title_stamp.visible and cp.photo_frames.size() == 2 and cp.asset_scroll != null, "Credits: logo header, two photo frames and asset scroll box (D-041 / D-043)")
				var anim: Array = cp._anims
				var r0: Rect2 = (anim[0]["atlas"] as AtlasTexture).region if anim.size() == 1 else Rect2()
				cp._process(0.25)
				_ok(anim.size() == 1 and (anim[0]["atlas"] as AtlasTexture).region != r0, "Credits: the top photo plays its GIF frames, the bottom one stays a still (D-057)")
				var lines_cfg: Array = HouseConfig.section("credits").get("lines", []) as Array
				_ok(lines_cfg.all(func(e: Variant) -> bool: return str((e as Dictionary).get("role", "")) != "Game"), "Credits: no 'Game' line, the logo + made-with subtitle replace it (D-041)")
				var team: Array = HouseConfig.section("credits").get("team", []) as Array
				_ok(cp.team_rows.size() == team.size() and team.size() == 2 and str(cp.team_rows[0].text) == str(team[0]["name"]), "Credits: the Kelompok section lists every member (NRP + name)")
				cp._unhandled_input(_action(&"ui_cancel"))
				_ok(not cp.visible, "Credits: B / ui_cancel closes it")
			if _flow_frames == 22:
				var title: Node = _main._current_screen
				_ok(title.credits_btn.has_focus(), "Credits: focus returns to the Credits button")
				root.get_node("GameState").tutorial_seen = false
				title.howto_btn.pressed.emit()
			if _flow_frames == 25:
				_flow_tutorial_checks(_main._current_screen)
			if _flow_frames == 28:
				var title: Node = _main._current_screen
				_ok(title.howto_btn.has_focus(), "Tutorial: focus returns to How to Play")
				_ok(root.get_node("GameState").tutorial_seen, "Tutorial: watching it from the menu marks it seen")
				# Real controller events through the viewport (D-pad, A, B), not direct calls.
				_pad_tap(JOY_BUTTON_DPAD_UP)
				_ok(title.play_btn.has_focus(), "Pad: D-pad up from How to Play reaches Play")
				_pad_tap(JOY_BUTTON_DPAD_UP)
				_ok(title.credits_btn.has_focus(), "Pad: D-pad up from Play wraps to Credits")
				_pad_tap(JOY_BUTTON_A)
				_ok(title.credits_panel.visible, "Pad: A on Credits opens it")
			if _flow_frames == 31:
				var title: Node = _main._current_screen
				_ok(title.credits_panel.visible and not title.credits_btn.has_focus(), "Pad: the opened Credits card holds the input (focus released, D-042)")
				_pad_tap(JOY_BUTTON_B)
				_ok(not title.credits_panel.visible, "Pad: B closes the panel")
			if _flow_frames == 34:
				var title: Node = _main._current_screen
				_ok(title.credits_btn.has_focus(), "Pad: focus is back on Credits after B")
				_pad_tap(JOY_BUTTON_DPAD_DOWN)
				_pad_tap(JOY_BUTTON_DPAD_DOWN)
				_ok(title.howto_btn.has_focus(), "Pad: D-pad down wraps Credits -> Play -> How to Play")
				_pad_tap(JOY_BUTTON_A)
				_ok(title.tutorial.visible, "Pad: A on How to Play opens the slides")
			if _flow_frames == 37:
				var tut: Node = _main._current_screen.tutorial
				_ok(root.gui_get_focus_owner() == null, "Pad: the slides hold no button focus (D-040: keys drive them)")
				_pad_tap(JOY_BUTTON_A)
				_ok(tut.page == 1 and tut.visible, "Pad: A goes to the next slide")
				_pad_tap(JOY_BUTTON_DPAD_LEFT)
				_ok(tut.page == 0, "Pad: D-pad left flips back")
				_pad_tap(JOY_BUTTON_B)
				_ok(not tut.visible, "Pad: B shuts the slides")
			if _flow_frames == 40:
				var title: Node = _main._current_screen
				_ok(title.howto_btn.has_focus(), "Pad: focus is back on How to Play")
				# First run ever: Play shows the slides first and starts the game when they close.
				root.get_node("GameState").tutorial_seen = false
				_restarts = 0
				root.get_node("EventBus").restart_requested.connect(func() -> void: _restarts += 1)
				title.play_btn.pressed.emit()
				_ok(title.level_panel.visible and title.level_panel.level_buttons[0].name == "Level_house", "Levels: Play opens the level picker, the house first (D-044)")
				_ok(title.level_panel.level_buttons[1].disabled and not title.level_panel.level_buttons[0].disabled, "Levels: the playgroup is locked until Bean's House is finished (after a save reset)")
				title.level_panel.choose("house")
			if _flow_frames == 43:
				var title: Node = _main._current_screen
				var still_title: bool = _main._world == null and title != null and str(title.get_script().resource_path).ends_with("title.gd")
				_ok(still_title and title.tutorial.visible and _restarts == 0, "Tutorial: the first Play opens How to Play before the run", "title=%s restarts=%d" % [still_title, _restarts])
				if not still_title:
					_flow_stage = 0
					_finish()
					return false
				title.tutorial._unhandled_input(_action(&"ui_cancel"))
				_ok(_restarts == 1 and root.get_node("GameState").tutorial_seen, "Tutorial: closing it starts the first run and marks it seen", "restarts=%d" % _restarts)
			if _flow_frames == 46:
				_ok(_main._world != null and _main._world.has_method("_sim_step"), "Tutorial: the run is on after the first-play slides")
				_ok(_main._world.hud.pause_btn.is_visible_in_tree(), "HUD: the pause button shows in the new run")
				_pad_tap(JOY_BUTTON_START)
				var gs: Node = root.get_node("GameState")
				_ok(gs.is_paused and _main.pause_menu.visible, "Pad: Start pauses the run")
			if _flow_frames == 49:
				_ok(_main.pause_menu.resume_btn.has_focus(), "Pad: the pause menu focuses Resume")
				_pad_tap(JOY_BUTTON_DPAD_DOWN)
				_ok(_main.pause_menu.howto_btn.has_focus(), "Pad: D-pad down from Resume reaches How to Play")
				_pad_tap(JOY_BUTTON_B)
				_ok(not root.get_node("GameState").is_paused, "Pad: B resumes the run")
				_flow_stage = 0
				_finish()
	return false


var _restarts: int = 0
var _hint_seen: bool = false


## A controller button press + release pushed through the root viewport (GUI focus, then
## _unhandled_input), the same path a real gamepad takes.
## D-036: the volume slider changes only with LT / RT (or - / +); D-pad left / right leave it.
func _flow_volume_slider_checks(sp: Node, gs: Node) -> void:
	sp.volume_slider.grab_focus()
	_pad_trigger(JOY_AXIS_TRIGGER_RIGHT)
	_ok(is_equal_approx(gs.master_volume, 0.5), "Volume: RT raises the volume one step", "%.2f" % gs.master_volume)
	_pad_trigger(JOY_AXIS_TRIGGER_LEFT)
	_ok(is_equal_approx(gs.master_volume, 0.4), "Volume: LT lowers it one step", "%.2f" % gs.master_volume)
	for k in [KEY_MINUS, KEY_EQUAL]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = true
		root.push_input(e)
	_ok(is_equal_approx(gs.master_volume, 0.4) and sp.volume_slider.has_focus(), "Volume: - / + on the keyboard step down and up", "%.2f" % gs.master_volume)
	_pad_tap(JOY_BUTTON_DPAD_LEFT)
	var owner: Control = root.gui_get_focus_owner()
	_ok(is_equal_approx(gs.master_volume, 0.4) and not sp.volume_slider.has_focus() and sp.tabs[0].has_focus(), "Volume: D-pad left leaves the slider (no trap) without changing it", "%.2f %s" % [gs.master_volume, owner.name if owner != null else "none"])


## A trigger pulled fully and released, through the viewport.
func _pad_trigger(axis: JoyAxis) -> void:
	for v in [1.0, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.device = 0
		e.axis = axis
		e.axis_value = v
		root.push_input(e)


func _pad_tap(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = button
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		root.push_input(e)


func _action(a: StringName) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	return e


# --- phase 4: main menu, settings, credits, tutorial, pause button (D-032) -----------------------------

func _test_menu_data() -> void:
	var d: Dictionary = HouseConfig.data()
	var mm: Dictionary = d.get("main_menu", {})
	var room: Dictionary = HouseConfig.room(str(mm.get("room", "")))
	_ok(not room.is_empty(), "Menu: main_menu.room names a real room")
	var inside: bool = (mm.get("wander_points", []) as Array).size() >= 2
	for p in mm.get("wander_points", []):
		inside = inside and HouseConfig.room_rect(room).grow(-0.4).has_point(HouseConfig.room_point(room, p))
	_ok(inside, "Menu: Bean's wander points sit well inside the room")
	var slides: Array = (d.get("tutorial", {}) as Dictionary).get("slides", []) as Array
	_ok(slides.size() == 4, "Tutorial: 4 slides", str(slides.size()))
	var arts: Array = []
	var clean: bool = true
	var prompts: Dictionary = d.get("prompts", {})
	for sl in slides:
		arts.append(str(sl.get("art", "")))
		for table in ["keyboard", "gamepad"]:
			var t: String = str(sl.get("text", "")).format(prompts.get(table, {}))
			if t.contains("{") or t.contains("}") or not _is_ascii(t) or not _is_ascii(str(sl.get("title", ""))):
				clean = false
	_ok(arts == ["crawl", "turn", "run", "care"], "Tutorial: slides cover crawl, turning, running and energy / cat / Mama", str(arts))
	_ok(clean, "Tutorial: every {token} resolves for keyboard and gamepad, all ASCII (web font safe)")
	var lines: Array = (d.get("credits", {}) as Dictionary).get("lines", []) as Array
	var ascii: bool = lines.size() > 0
	for e in lines:
		ascii = ascii and _is_ascii(str(e.get("role", ""))) and _is_ascii(str(e.get("text", ""))) and str(e.get("text", "")) != ""
	_ok(ascii, "Credits: lines are non-empty ASCII")
	var sm: Dictionary = d.get("settings_menu", {})
	_ok(_is_ascii(str(sm.get("reset_confirm", ""))) and str(sm.get("reset_confirm", "")) != "", "Settings: reset confirmation text in house.json")


func _is_ascii(t: String) -> bool:
	for i in t.length():
		if t.unicode_at(i) > 126:
			return false
	return true


func _flow_pause_button_checks(level: Node) -> void:
	var gs: Node = root.get_node("GameState")
	var btn: Button = level.hud.pause_btn
	var vp: Vector2 = root.get_visible_rect().size
	var r: Rect2 = btn.get_global_rect()
	_ok(btn.text.contains("Pause") and r.end.x > vp.x - 40 and r.position.y < 40, "HUD: a Pause button sits top-right", str(r))
	_ok(btn.focus_mode == Control.FOCUS_NONE, "HUD: the Pause button never takes focus (Space / A still call Mama)")
	btn.pressed.emit()
	_ok(gs.is_paused and _main.pause_menu.visible, "HUD: clicking Pause opens the pause menu")
	_ok(_main.pause_menu.howto_btn.is_visible_in_tree(), "Pause: the menu has a How to Play button")


func _flow_pause_tutorial_checks() -> void:
	var pm: Node = _main.pause_menu
	pm.howto_btn.pressed.emit()
	var tut: Node = pm.tutorial
	_ok(tut.visible and tut.layer > pm.layer, "Pause: How to Play opens the slides above the pause menu")
	pm._unhandled_input(_action(&"pause"))
	_ok(root.get_node("GameState").is_paused and tut.visible, "Pause: Start / Esc does not resume the game under the slides")
	tut._unhandled_input(_action(&"ui_cancel"))
	_ok(not tut.visible and pm.visible, "Pause: B / ui_cancel closes the slides, the pause menu stays")


## D-034: Settings (keybinds) from the pause menu.
func _flow_pause_settings_checks() -> void:
	var pm: Node = _main.pause_menu
	pm.settings_btn.pressed.emit()
	var sp: Node = pm.settings_panel
	_ok(sp.visible and sp.layer > pm.layer, "Pause: Settings (keybinds) opens above the pause menu")
	pm._unhandled_input(_action(&"pause"))
	_ok(root.get_node("GameState").is_paused and sp.visible, "Pause: Start / Esc does not resume the game under Settings")
	sp._unhandled_input(_action(&"ui_cancel"))
	_ok(not sp.visible and pm.visible, "Pause: B / ui_cancel closes Settings, the pause menu stays")


func _flow_menu_checks(title: Node) -> void:
	var names: Array = []
	for b in title.buttons:
		names.append(b.text)
	_ok(names == ["Play", "How to Play", "Achievements", "Settings", "Credits"], "Menu: Play, How to Play, Achievements, Settings, Credits", str(names))
	_ok(title.play_btn.find_valid_focus_neighbor(SIDE_BOTTOM) == title.howto_btn, "Menu: D-pad down from Play reaches How to Play")
	_ok(title.credits_btn.find_valid_focus_neighbor(SIDE_BOTTOM) == title.play_btn and title.play_btn.find_valid_focus_neighbor(SIDE_TOP) == title.credits_btn, "Menu: focus wraps around (Credits <-> Play)")
	_ok(title.viewport.own_world_3d and title.builder.get_child_count() > 0 and title.camera is Camera3D and title.camera.current, "Menu: a live 3D room sits behind the menu")
	# Bean wanders the nursery on the real crawl sim: moves, stays in the room, never falls.
	var start: Vector2 = title.bean_pos()
	var rect: Rect2 = title.room_rect
	var fell: bool = false
	var inside: bool = true
	var visited: int = 0
	var last_i: int = title._wander_i
	for i in range(120 * 12):
		title._sim_step(DT)
		fell = fell or title._crawl.is_fallen()
		inside = inside and rect.grow(-0.15).has_point(title.bean_pos())
		if title._wander_i != last_i:
			visited += 1
			last_i = title._wander_i
	_ok(title.bean_pos().distance_to(start) > 0.05 and visited >= 1, "Menu: Bean crawls between wander points", "moved %.2f m, reached %d" % [title.bean_pos().distance_to(start), visited])
	_ok(inside and not fell, "Menu: Bean stays in the room and never tips over", "inside=%s fell=%s" % [inside, fell])


func _flow_settings_open(title: Node) -> void:
	var gs: Node = root.get_node("GameState")
	gs.best_time_sec = 42.0
	title.refresh()
	title.settings_btn.pressed.emit()


func _flow_settings_checks(title: Node) -> void:
	var gs: Node = root.get_node("GameState")
	var sp: Node = title.settings_panel
	_ok(sp.visible and sp.volume_slider.has_focus(), "Settings: opens with the volume slider focused (D-pad left / right)")
	var vol: float = gs.master_volume
	sp.volume_slider.value = 0.4
	_ok(is_equal_approx(gs.master_volume, 0.4) and sp.volume_value.text == "40%", "Settings: the slider sets the master volume", "%.2f %s" % [gs.master_volume, sp.volume_value.text])
	_flow_volume_slider_checks(sp, gs)
	sp.reset_btn.pressed.emit()
	_ok(sp.is_confirming() and gs.best_time_sec == 42.0, "Settings: Reset Save Data asks first")
	sp._unhandled_input(_action(&"ui_cancel"))
	_ok(not sp.is_confirming() and sp.visible and gs.best_time_sec == 42.0, "Settings: B backs out of the question, nothing erased")
	var resets: Array = [0]
	sp.save_reset.connect(func() -> void: resets[0] += 1)
	gs.tutorial_seen = true
	sp.reset_btn.pressed.emit()
	sp.yes_btn.pressed.emit()
	_ok(gs.best_time_sec == 0.0 and gs.achievements.is_empty() and not gs.tutorial_seen and resets[0] == 1, "Settings: Yes erases best time, achievements and the tutorial flag", "best=%.1f ach=%d seen=%s" % [gs.best_time_sec, gs.achievements.size(), gs.tutorial_seen])
	_ok(is_equal_approx(gs.master_volume, 0.4), "Settings: a reset keeps the volume")
	# Save round trip in a scratch file: tutorial flag persists, reset writes the cleared state.
	var scratch: String = "user://_menu_test_save.cfg"
	gs.save_path = scratch
	gs.persistence_enabled = true
	gs.mark_tutorial_seen()
	gs.tutorial_seen = false
	gs._load_save()
	var kept: bool = gs.tutorial_seen
	gs.best_time_sec = 9.0
	gs.reset_save()
	gs.best_time_sec = 9.0
	gs._load_save()
	_ok(kept and gs.best_time_sec == 0.0 and not gs.tutorial_seen, "Save: tutorial_seen persists; a reset is saved", "kept=%s best=%.1f" % [kept, gs.best_time_sec])
	gs.persistence_enabled = false
	gs.save_path = gs.SAVE_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))
	sp.volume_slider.value = vol
	_flow_settings_keybind_checks(sp)
	sp._unhandled_input(_action(&"ui_cancel"))
	_ok(not sp.visible, "Settings: B / ui_cancel closes it")


## D-034: tabs and rebinding from the Settings panel.
func _flow_settings_keybind_checks(sp: Node) -> void:
	_ok(sp.tabs.size() == 3 and sp.pages[0].visible and not sp.pages[1].visible, "Settings: General / Keyboard / Controller tabs, General first")
	sp.tabs[1].grab_focus()
	_ok(sp.active_tab == 1 and sp.pages[1].visible and not sp.pages[0].visible, "Settings: focusing a tab shows its page")
	sp.begin_listen("call_mom", false)
	_ok(sp.listening == "call_mom" and sp.key_buttons["call_mom"].text == "Press...", "Settings: a key row waits for the new key")
	sp.apply_listen("C")
	_ok(sp.listening == "" and KeyBindings.key("call_mom") == "C" and root.get_node("InputDevice").label_for("call_mom", false) == "C", "Settings: the next key becomes the binding and its prompt")
	sp.begin_listen("call_mom", false)
	sp._listen_t = 1.0
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	sp._input(esc)
	_ok(sp.listening == "" and KeyBindings.key("call_mom") == "C" and sp.visible, "Settings: Esc cancels a rebind without closing Settings")
	KeyBindings.reset_keys()
	var dev: Node = root.get_node("InputDevice")
	var pads: int = dev.pad_count
	dev.pad_count = 0
	sp.show_tab(2)
	sp.begin_listen("limb_lh", true)
	_ok(sp.listening == "" and sp.pad_status.text == str(HouseConfig.section("settings_menu").get("pad_missing", "")), "Settings: the controller page asks for a controller first")
	dev.pad_count = pads
	sp.show_tab(0)


func _flow_tutorial_checks(title: Node) -> void:
	var tut: Node = title.tutorial
	var slides: Array = HouseConfig.section("tutorial").get("slides", []) as Array
	_ok(tut.visible and tut.page == 0 and tut.prev_btn.disabled and tut.prev_btn.focus_mode == Control.FOCUS_NONE and tut.next_btn.focus_mode == Control.FOCUS_NONE, "Tutorial: opens on slide 1, Prev off, arrow buttons take no focus")
	_ok(tut.title_label.text == str(slides[0].get("title", "")) and not tut.body.text.contains("{") and tut.art.kind == "crawl", "Tutorial: slide 1 shows its title, filled-in text and the crawl diagram")
	_ok(tut.body.text.contains("[Q]") or tut.body.text.contains("[LB]"), "Tutorial: texts use the current device's button names", tut.body.text.left(60))
	tut._unhandled_input(_action(&"ui_page_down"))
	_ok(tut.page == 1 and tut.art.kind == "turn" and not tut.prev_btn.disabled, "Tutorial: page down / shoulder flips to slide 2")
	tut.prev_page()
	_ok(tut.page == 0, "Tutorial: Prev goes back")
	for i in range(5):
		tut._unhandled_input(_action(&"ui_right"))
	_ok(tut.visible and tut.page == 3 and tut.next_btn.text == "Let's go!" and tut.art.kind == "care", "Tutorial: right flips up to slide 4 (never closes), the arrow becomes Let's go!")
	tut.next_page()
	_ok(not tut.visible, "Tutorial: Let's go! closes it")


# --- floor (D-027) -------------------------------------------------------------------------------

const FDT := 1.0 / 60.0
const NO_LIFT := [false, false, false, false]


## Exact lowest world y of every skinned/static mesh under `n` (CPU skinning of all vertices).
static func _exact_lowest(n: Node) -> float:
	var lo: float = INF
	for mi_n in n.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		for si in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if sk == null:
				for v in verts:
					lo = minf(lo, (mi.global_transform * v).y)
				continue
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / verts.size()
			var mats: Array[Transform3D] = []
			for k in range(mi.skin.get_bind_count()):
				var bi: int = mi.skin.get_bind_bone(k)
				if bi < 0:
					bi = sk.find_bone(mi.skin.get_bind_name(k))
				mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(k))
			for vi in range(verts.size()):
				var y: float = 0.0
				for j in range(per):
					var w: float = weights[vi * per + j]
					if w > 0.0:
						y += (mats[bones[vi * per + j]] * verts[vi]).y * w
				lo = minf(lo, y)
	return lo


## D-044 / D-045: the playgroup level loads over house.json, has its own current floor bake, and its
## hazards roam (never stuck, never outside their room) and are hit-tested like Mochi.
func _test_playground() -> void:
	HouseConfig.set_level("playground")
	var d: Dictionary = HouseConfig.data()
	var ids: Array = []
	for r in d.get("rooms", []):
		ids.append(str(r["id"]))
	_ok(ids == ["playroom", "hall", "yard"] and str(d["mom"]["room"]) == "yard" and not (d["hazards"] as Dictionary).has("cat"), "Levels: the playground replaces rooms, Mama and hazards (no Mochi)", str(ids))
	var bake: FloorBake = FloorBake.get_bake()
	_ok(bake != null and FloorBake.path().ends_with("floor_bake_playground.res") and bake.layout_hash == FloorBake.layout_hash_of(d),
		"Floor: the playground bake matches its level file (else run tools/bake_floor.gd)")
	var start: Vector2 = HouseConfig.vec2(d["start"]["pos"])
	_ok(HouseConfig.room_at(start) == "playroom", "Levels: Bean starts in the playroom")
	var coll := FloorCollision.new()
	var ph := PlayHazards.new()
	ph.setup(d["hazards"], coll, false)
	var kinds: Array = []
	for h in ph.hazards:
		kinds.append(h.kind)
	_ok(kinds.count(&"ball") == 4 and kinds.count(&"car") == 1, "Play hazards: four ball kids and one toy car", str(kinds))
	var inside: bool = true
	var min_odo: float = INF
	for i in range(60 * 120):
		ph.sim_step(1.0 / 120.0)
		for h in ph.hazards:
			var rr: Rect2 = PlayHazards.roam_rect(h.cfg)
			inside = inside and rr.has_point(h.sim.pos)
	for h in ph.hazards:
		min_odo = minf(min_odo, h.sim.odometer)
	_ok(inside and min_odo > 15.0, "Play hazards: a minute of random roaming stays in each room / area and never gets stuck", "min metres %.1f" % min_odo)
	var car: PlayHazards.Hazard = ph.hazards[ph.hazards.size() - 1]
	var probe: Vector2 = car.sim.pos + Vector2(-car.sim.heading.y, car.sim.heading.x) * 0.2
	var hit: Dictionary = ph.nearest([probe])
	_ok(hit["hazard"] == car and float(hit["dist"]) < 0.0, "Play hazards: a point beside the car is inside it (hit)")
	ph.free()
	HouseConfig.set_level(HouseConfig.DEFAULT_LEVEL)
	_ok(HouseConfig.room("baby_room").size() > 0 and str(HouseConfig.data()["mom"]["room"]) == "living", "Levels: switching back restores the house")


## D-049: in every level Bean's body fits along some path from the start to Mama, with every collider
## the game builds (walls, props, the floor bake's raised geometry, Mama). A prop across a door (the
## playground fence once was) fails this. Breadth-first search on a 10 cm grid.
func _test_levels_walkable() -> void:
	for l in HouseConfig.levels():
		var id: String = str((l as Dictionary).get("id", ""))
		HouseConfig.set_level(id)
		var d: Dictionary = HouseConfig.data()
		var b := HouseBuilder.new()
		root.add_child(b)
		var coll: FloorCollision = b.build(d)
		var mc: Dictionary = d["mom"]
		var mom_p: Vector2 = HouseConfig.room_point(HouseConfig.room(str(mc["room"])), mc["pos"])
		var start: Vector2 = HouseConfig.vec2(d["start"]["pos"])
		var r: float = maxf(float(d["crawl"].get("body_radius", 0.13)), float(d["run"].get("body_radius", 0.17)))
		var reach: float = float(d["goal"].get("radius_m", 0.75))
		var found: bool = _walk_search(coll, start, mom_p, r, reach)
		_ok(found, "Levels: %s - Bean can get from the start to Mama (no prop blocks a door or a lane)" % id)
		b.free()
	HouseConfig.set_level(HouseConfig.DEFAULT_LEVEL)


func _walk_search(coll: FloorCollision, start: Vector2, goal: Vector2, r: float, reach: float) -> bool:
	var cell: float = 0.1
	var bounds := Rect2()
	for rm in HouseConfig.data().get("rooms", []):
		var rr: Rect2 = HouseConfig.room_rect(rm as Dictionary)
		bounds = rr if bounds.size == Vector2.ZERO else bounds.merge(rr)
	var w: int = int(ceil(bounds.size.x / cell))
	var h: int = int(ceil(bounds.size.y / cell))
	var seen := PackedByteArray()
	seen.resize(w * h)
	var queue: Array[Vector2i] = [Vector2i(int((start.x - bounds.position.x) / cell), int((start.y - bounds.position.y) / cell))]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h or seen[c.y * w + c.x] == 1:
			continue
		seen[c.y * w + c.x] = 1
		var p: Vector2 = bounds.position + (Vector2(c) + Vector2(0.5, 0.5)) * cell
		if p.distance_to(goal) < reach:
			return true
		if coll.blocked(p, r) and p.distance_to(start) > cell * 2.0:
			continue
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			queue.append(c + n)
	return false


func _test_floor() -> void:
	var d: Dictionary = HouseConfig.data()
	var bake: FloorBake = FloorBake.get_bake()
	_ok(bake != null and bake.layout_hash == FloorBake.layout_hash_of(d),
		"Floor: data/floor_bake.res matches house.json (else run tools/bake_floor.gd)")

	var av := BabyAvatar.new()
	root.add_child(av)
	av.setup(d["avatar"], d["crawl"], d["run"])
	_ok(av.floor_contact != null and av.floor_contact.cluster_count() >= 15, "Floor: Bean has a floor collider built from the mesh",
		str(av.floor_contact.cluster_count() if av.floor_contact else 0))
	var c := CrawlSim.new()
	c.setup(d["crawl"], null, Vector2.ZERO, 0.0)
	for i in range(60):
		c.step(FDT, NO_LIFT, Vector2(2, 0))
		av.show_crawl(c, FDT)
	var exact: float = _exact_lowest(av)
	var hull: float = av.floor_contact.lowest_y()
	_ok(hull <= exact + 0.001 and exact - hull < 0.006, "Floor: the collider matches the skinned mesh within 6 mm",
		"hull %.4f exact %.4f" % [hull, exact])
	_ok(exact >= -0.001, "Floor: crawling Bean is not inside the floor", "%.4f" % exact)
	var fc: FloorContact = av.floor_contact
	var touch: Array = [fc.lowest_y_of("hand_l"), fc.lowest_y_of("hand_r"), fc.lowest_y_of("thigh_l"), fc.lowest_y_of("thigh_r")]
	_ok(touch.max() < 0.015 and av.ground_lift < 0.01, "Floor: crawling hands and knees touch the floor (no hovering)",
		"hands/knees %s lift %.3f" % [str(touch), av.ground_lift])

	# Every pose the game can show: lifts, all fall directions, standing up, running, run falls, call, hug.
	var worst: Dictionary = {"y": INF, "at": ""}  # lambdas copy locals, so the result lives in a Dictionary
	var check := func(name: String) -> void:
		var y: float = av.floor_clearance()
		if y < float(worst["y"]):
			worst["y"] = y
			worst["at"] = name
	for i in range(20):
		c.step(FDT, [true, false, false, true], Vector2(2, 0))
		av.show_crawl(c, FDT)
		check.call("diagonal lift")
	var settle: Array[float] = []
	for combo in [[true, false, true, false], [false, true, false, true], [true, true, false, false], [false, false, true, true]]:
		c.reset_pose(Vector2.ZERO, 0.0)
		for i in range(30):
			c.step(FDT, NO_LIFT, Vector2(2, 0))
			av.show_crawl(c, FDT)
		for i in range(80):
			c.step(FDT, combo, Vector2(2, 0))
			av.show_crawl(c, FDT)
			check.call("crawl fall %s" % str(combo))
		settle.append(av.floor_clearance())
	_ok(settle.max() < 0.006, "Floor: a fallen baby lies on the floor (no floating)", str(settle))
	for t in [0.2, 0.4, 0.6, 0.8, 1.0]:
		c.reset_pose(Vector2.ZERO, 0.0)
		for i in range(30):
			c.step(FDT, NO_LIFT, Vector2(2, 0))
			av.show_crawl(c, FDT, t)
		check.call("stand %.1f" % t)
	var r := RunSim.new()
	r.setup(d["run"], null, Vector2.ZERO, 0.0, 3)
	for spd in [0.0, 1.2, 2.7]:
		for i in range(90):
			r.reset_pose(Vector2.ZERO, 0.0)
			r.speed = spd
			r.stride_phase = float(i) * FDT * maxf(1.0, spd)
			av.show_run(r, FDT)
			check.call("run %.1f" % spd)
	for lean in [Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
		r.reset_pose(Vector2.ZERO, 0.0)
		r.lean = lean
		for i in range(90):
			r.step(FDT, false, false, Vector2(5, 0))
			av.show_run(r, FDT)
			check.call("run fall %s" % str(lean))
	for mood in [&"call", &"hug"]:
		r.reset_pose(Vector2.ZERO, 0.0)
		for i in range(40):
			av.show_run(r, FDT, mood)
		check.call(String(mood))
	_ok(float(worst["y"]) >= -0.001 and str(worst["at"]) != "", "Floor: no pose puts any part of Bean inside the floor",
		"worst %.4f at %s" % [float(worst["y"]), str(worst["at"])])
	_ok(_exact_lowest(av) >= -0.001, "Floor: the hug pose is above the floor (exact mesh check)")

	# Mama: every animation rests on the floor.
	var mom := MomNpc.new()
	root.add_child(mom)
	mom.setup(d["mom"], Vector2.ZERO)
	var mom_bad: Array[String] = []
	for a in mom.anim.get_animation_list():
		mom.anim.play(a)
		var length: float = mom.anim.current_animation_length
		for k in range(6):
			mom.anim.seek(length * float(k) / 6.0, true)
			mom.ground()
			var y: float = _exact_lowest(mom) - mom.global_position.y
			if y < -0.002 or y > 0.006:
				mom_bad.append("%s@%d: %.4f" % [a, k, y])
	_ok(mom_bad.is_empty(), "Floor: Mama's feet / knees rest on the floor in every animation", str(mom_bad))

	# The house: rugs are floor height, raised furniture is solid, props and items stand on the floor.
	var b := HouseBuilder.new()
	root.add_child(b)
	var coll: FloorCollision = b.build(d)
	var fm: FloorMap = b.floor_map
	var rug := Vector2.ZERO
	for iz in range(fm.h):
		for ix in range(fm.w):
			var y: float = fm.heights[iz * fm.w + ix]
			var p := Vector2(fm.origin.x + (float(ix) + 0.5) * fm.cell, fm.origin.y + (float(iz) + 0.5) * fm.cell)
			if rug == Vector2.ZERO and y > 0.008 and y <= fm.step_max and not coll.blocked(p, 0.35):
				rug = p
	_ok(rug != Vector2.ZERO, "Floor: the house has rugs in the floor map")
	var unblocked: int = 0
	for iz in range(fm.h):
		for ix in range(fm.w):
			if fm.heights[iz * fm.w + ix] > fm.step_max:
				var p := Vector2(fm.origin.x + (float(ix) + 0.5) * fm.cell, fm.origin.y + (float(iz) + 0.5) * fm.cell)
				if not coll.blocked(p):
					unblocked += 1
	_ok(unblocked == 0, "Floor: every raised surface (furniture) has a collider", "%d open cells" % unblocked)
	av.floor_map = fm
	c.reset_pose(rug, 0.0)
	for i in range(40):
		c.step(FDT, NO_LIFT, rug + Vector2(2, 0))
		av.show_crawl(c, FDT)
	_ok(av.global_position.y >= fm.height_at(rug) - 0.0001 and av.floor_clearance() >= -0.001,
		"Floor: Bean crawls on top of a rug, not through it", "rug %.3f avatar y %.3f clearance %.4f" % [fm.height_at(rug), av.global_position.y, av.floor_clearance()])
	var sunk: Array[String] = []
	for room in b.get_children():
		if not (room is Node3D) or not room.name.begins_with("Room_"):
			continue
		var rd: Dictionary = HouseConfig.room(room.name.substr(5))
		for ch in room.get_children():
			if ch is MeshInstance3D:
				continue  # builder floors and walls
			var spec_floor: float = float((rd.get("model", {}) as Dictionary).get("floor_y", 0.0))
			var y: float = _exact_lowest(ch)
			if y < -spec_floor - 0.006:
				sunk.append("%s/%s %.3f" % [room.name, ch.name, y])
	_ok(sunk.is_empty(), "Floor: no prop or room model sinks below the floor", str(sunk))
	av.queue_free()
	mom.queue_free()
	b.queue_free()


func _ok(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: ", name)
	else:
		var msg: String = name if detail.is_empty() else "%s (%s)" % [name, detail]
		_failures.append(msg)
		printerr("FAIL: ", msg)


func _crawl(coll: FloorCollision = null, p: Vector2 = Vector2.ZERO, yaw: float = 0.0) -> CrawlSim:
	var s := CrawlSim.new()
	s.setup(HouseConfig.section("crawl"), coll, p, yaw)
	return s


func _has_event(events: Array[Dictionary], type: String) -> bool:
	for e in events:
		if str(e["type"]) == type:
			return true
	return false


func _run_crawl(s: CrawlSim, lift: Array, aim: Vector2, seconds: float) -> bool:
	var fell: bool = false
	for _i in range(int(seconds / DT)):
		s.step(DT, lift, aim)
		if s.is_fallen():
			fell = true
			break
	return fell


func _test_collision() -> void:
	var c := FloorCollision.new()
	c.add_rect(Rect2(0, 0, 1, 1))
	_ok(c.blocked(Vector2(0.5, 0.5)), "Collision: point inside rect is blocked")
	_ok(not c.blocked(Vector2(1.5, 0.5), 0.2), "Collision: circle clear of rect is free")
	var out: Vector2 = c.push_out(Vector2(1.1, 0.5), 0.2)
	_ok(absf(out.x - 1.2) < 0.001, "Collision: push_out moves circle to the surface", str(out))
	var sw: Vector2 = c.sweep(Vector2(2, 0.5), Vector2(-1, 0.5), 0.05)
	_ok(sw.x > 1.0, "Collision: sweep stops before the rect", str(sw))


func _test_crawl_stable_and_single_lift() -> void:
	var s := _crawl()
	_ok(not _run_crawl(s, [false, false, false, false], Vector2(5, 0), 3.0), "Crawl: all four planted stays balanced")
	s = _crawl()
	var fell: bool = _run_crawl(s, [true, false, false, false], Vector2(5, 0), 1.5)
	_ok(not fell, "Crawl: lifting one hand alone does not tip", "outside=%.3f" % s.support_outside)
	var lh: Vector2 = s.limb_pos[CrawlSim.LH]
	_ok(s.to_local(lh).x > HouseConfig.section("crawl")["hand_neutral"][0] + 0.05, "Crawl: lifted hand reaches toward the aim")


func _test_crawl_tips_on_bad_lifts() -> void:
	var s := _crawl()
	var fell: bool = _run_crawl(s, [true, false, true, false], Vector2(5, 0), 1.5)
	_ok(fell and s.fall_dir_local.y < -0.5, "Crawl: lifting left hand + left knee tips to the left", str(s.fall_dir_local))
	s = _crawl()
	fell = _run_crawl(s, [true, true, false, false], Vector2(5, 0), 1.5)
	_ok(fell and s.fall_dir_local.x > 0.5, "Crawl: lifting both hands face-plants forward", str(s.fall_dir_local))
	s = _crawl()
	fell = _run_crawl(s, [false, true, false, true], Vector2(5, 0), 1.5)
	_ok(fell and s.fall_dir_local.y > 0.5, "Crawl: lifting right hand + right knee tips to the right", str(s.fall_dir_local))
	# Recovery: after fall_time the baby is back on four limbs and the held keys must be released first.
	for _i in range(int((float(HouseConfig.section("crawl")["fall_time"]) + 0.2) / DT)):
		s.step(DT, [false, true, false, true], Vector2(5, 0))
	_ok(not s.is_fallen() and s.planted_count() == 4, "Crawl: recovers on four limbs while keys are still held")


## Diagonal pairs (left hand + right knee, then right hand + left knee), aim far ahead.
func _test_crawl_diagonal_gait_advances() -> void:
	var s := _crawl()
	var aim := Vector2(50, 0)
	var falls: int = 0
	var t: float = 0.0
	var seq: Array = [[true, false, false, true], [false, false, false, false], [false, true, true, false], [false, false, false, false]]
	var durations: Array = [0.22, 0.12, 0.22, 0.12]
	var k: int = 0
	while t < 10.0:
		var lift: Array = seq[k % 4]
		var d: float = durations[k % 4]
		var e: float = 0.0
		while e < d:
			s.step(DT, lift, aim)
			if s.is_fallen():
				falls += 1
				while s.is_fallen():
					s.step(DT, [false, false, false, false], aim)
			e += DT
		t += d
		k += 1
	_ok(falls == 0, "Crawl: diagonal gait does not fall", "falls=%d" % falls)
	_ok(s.pos.x > 2.0, "Crawl: diagonal gait covers > 2 m in 10 s", "x=%.2f" % s.pos.x)
	print("  crawl gait speed: %.2f m/s" % (s.pos.x / 10.0))


func _test_crawl_turns_toward_aim() -> void:
	var s := _crawl()
	var aim := Vector2(0.0, 20.0)  # due "south" = +90 degrees
	for _cycle in range(14):
		for lift in [[true, false, false, true], [false, false, false, false], [false, true, true, false], [false, false, false, false]]:
			_run_crawl(s, lift, aim, 0.2)
			while s.is_fallen():
				s.step(DT, [false, false, false, false], aim)
	_ok(s.yaw > deg_to_rad(35.0), "Crawl: placing limbs toward the side turns the body", "yaw=%.0f" % rad_to_deg(s.yaw))


func _test_crawl_blocked_by_wall() -> void:
	var c := FloorCollision.new()
	c.add_rect(Rect2(1.0, -2.0, 0.2, 4.0))
	var s := _crawl(c)
	for _cycle in range(30):
		for lift in [[true, false, false, true], [false, false, false, false], [false, true, true, false], [false, false, false, false]]:
			_run_crawl(s, lift, Vector2(10, 0), 0.2)
			while s.is_fallen():
				s.step(DT, [false, false, false, false], Vector2(10, 0))
	var max_x: float = s.chest_point().x
	for p in s.limb_pos:
		max_x = maxf(max_x, p.x)
	_ok(max_x < 1.0, "Crawl: wall stops the body and the hands", "max_x=%.2f" % max_x)


## A simple "player": alternate legs every 0.3 s and put out the arm opposite to the roll.
func _test_run_rhythm_with_arm_balance() -> void:
	var s := RunSim.new()
	s.setup(HouseConfig.section("run"), null, Vector2.ZERO, 0.0, 11)
	var t: float = 0.0
	var next_stride: float = 0.0
	var side: int = RunSim.LEFT
	var falls: int = 0
	var top_speed: float = 0.0
	while t < 12.0:
		if t >= next_stride:
			s.stride(side)
			side = 1 - side
			next_stride += 0.3
		var arm_l: bool = s.lean.y > 0.12 or s.lean.x > 0.45
		var arm_r: bool = s.lean.y < -0.12 or s.lean.x > 0.45
		s.step(DT, arm_l, arm_r, s.pos + Vector2(10, 0))
		if s.is_fallen():
			falls += 1
			while s.is_fallen():
				s.step(DT, false, false, s.pos + Vector2(10, 0))
		top_speed = maxf(top_speed, s.speed)
		t += DT
	_ok(falls == 0, "Run: rhythm + arm balancing does not fall", "falls=%d" % falls)
	_ok(top_speed > 1.8, "Run: rhythm reaches a running speed", "top=%.2f m/s" % top_speed)
	print("  run top speed: %.2f m/s, distance %.1f m" % [top_speed, s.pos.x])


func _test_run_same_leg_spam_falls() -> void:
	var s := RunSim.new()
	s.setup(HouseConfig.section("run"), null, Vector2.ZERO, 0.0, 3)
	var fell: bool = false
	var t: float = 0.0
	var next_stride: float = 0.0
	while t < 6.0 and not fell:
		if t >= next_stride:
			s.stride(RunSim.LEFT)
			next_stride += 0.25
		s.step(DT, false, false, s.pos + Vector2(10, 0))
		fell = s.is_fallen()
		t += DT
	_ok(fell and s.fall_dir_local.y < 0.0, "Run: spamming one leg tips the baby over to that side", str(s.fall_dir_local))


func _test_run_bonk() -> void:
	var c := FloorCollision.new()
	c.add_rect(Rect2(3.0, -2.0, 0.3, 4.0))
	var s := RunSim.new()
	s.setup(HouseConfig.section("run"), c, Vector2.ZERO, 0.0, 5)
	var bonk: bool = false
	var t: float = 0.0
	var next_stride: float = 0.0
	var side: int = 0
	while t < 6.0 and not bonk:
		if t >= next_stride:
			s.stride(side)
			side = 1 - side
			next_stride += 0.28
		s.step(DT, s.lean.y > 0.12, s.lean.y < -0.12, s.pos + Vector2(10, 0))
		bonk = _has_event(s.events, "bonk")
		s.events.clear()
		while s.is_fallen() and not bonk:
			s.step(DT, false, false, s.pos)
		t += DT
	_ok(bonk, "Run: running into a wall at speed bonks")
	_ok(s.pos.x < 3.0 - 0.1, "Run: the wall stops the baby", "x=%.2f" % s.pos.x)


func _test_scoring() -> void:
	var gs: GDScript = load("res://scripts/core/game_state.gd")
	var sc: Dictionary = HouseConfig.section("scoring")
	var max_m: int = int(sc["max_mishaps"])
	var max_t: float = float(sc["max_time_sec"])
	_ok(gs.compute_stars(0, 0, max_t - 1.0, sc) == 3, "Scoring: clean and quick = 3 stars")
	_ok(gs.compute_stars(max_m, 1, max_t - 1.0, sc) == 2, "Scoring: too many mishaps = 2 stars")
	_ok(gs.compute_stars(0, 0, max_t + 1.0, sc) == 2, "Scoring: too slow = 2 stars")
	_ok(gs.compute_stars(max_m + 5, 0, max_t * 3.0, sc) == 1, "Scoring: reaching Mama is always 1 star")


## Bean's room (D-028): every nursery kit and wall shape builds real geometry, Bean starts on the play
## mat, and the way from the start to the door stays clear of furniture.
func _test_nursery() -> void:
	var bad_shapes: Array[String] = []
	for sh in ["star", "heart", "moon", "cloud", "circle"]:
		var faces: int = NurseryKit.shape_mesh(sh).get_faces().size() / 3
		if faces < NurseryKit.outline(sh).size() * 3 - 4:
			bad_shapes.append("%s: %d faces" % [sh, faces])
	_ok(bad_shapes.is_empty(), "Nursery: every wall / mobile shape extrudes into a closed solid", str(bad_shapes))
	var room: Dictionary = HouseConfig.room("baby_room")
	var bad_kits: Array[String] = []
	var kits: int = 0
	for p in room.get("props", []):
		if not (p as Dictionary).has("kit"):
			continue
		kits += 1
		var n: Node3D = NurseryKit.build(p)
		var size: Vector3 = n.get_meta("fit_size", Vector3.ZERO)
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		if size.x <= 0.01 or size.y <= 0.005 or size.z <= 0.01 or mi.mesh.get_surface_count() == 0:
			bad_kits.append("%s %s" % [p["kit"], size])
		n.free()
	_ok(kits >= 10 and bad_kits.is_empty(), "Nursery: every kit in Bean's room builds a mesh with a footprint", "%d kits %s" % [kits, bad_kits])
	var b := HouseBuilder.new()
	root.add_child(b)
	var coll: FloorCollision = b.build(HouseConfig.data())
	var start: Vector2 = HouseConfig.vec2(HouseConfig.section("start")["pos"])
	_ok(b.floor_map.height_at(start) > 0.008, "Nursery: Bean starts on the play mat", "height %.3f" % b.floor_map.height_at(start))
	var door := Vector2.ZERO
	for d in HouseConfig.data()["doors"]:
		if str((d as Dictionary).get("_note", "")).begins_with("baby room"):
			door = Vector2((float(d["x0"]) + float(d["x1"])) * 0.5, float(d["z"]))
	var blocked_at: Array[String] = []
	for i in range(21):
		var q: Vector2 = start.lerp(door, float(i) / 20.0)
		if coll.blocked(q, 0.3):
			blocked_at.append(str(q))
	_ok(door != Vector2.ZERO and blocked_at.is_empty(), "Nursery: the way from the start to the door is clear", str(blocked_at))
	b.free()


func _test_layout_data() -> void:
	var d: Dictionary = HouseConfig.data()
	_ok(not d.is_empty(), "Layout: house.json parses")
	var start: Vector2 = HouseConfig.vec2(d["start"]["pos"])
	_ok(HouseConfig.room_at(start) == "baby_room", "Layout: the run starts in Bean's room")
	var mom: Dictionary = d["mom"]
	var mom_p: Vector2 = HouseConfig.room_point(HouseConfig.room(str(mom["room"])), mom["pos"])
	_ok(HouseConfig.room_at(mom_p) == "living", "Layout: Mama stands in the living room")
	for door in d["doors"]:
		var mid := Vector2((float(door["x0"]) + float(door["x1"])) * 0.5, float(door["z"]))
		var a: String = HouseConfig.room_at(mid + Vector2(0, -0.3))
		var b: String = HouseConfig.room_at(mid + Vector2(0, 0.3))
		_ok(a != "" and b != "" and a != b, "Layout: door at x=%.1f joins two rooms (%s | %s)" % [mid.x, a, b])
	var corridor: Rect2 = HouseConfig.room_rect(HouseConfig.room("corridor"))
	var run_x: float = float(d["phase_switch"]["run_x"])
	_ok(absf(run_x - (corridor.position.x + corridor.size.x / 3.0)) < 0.05, "Layout: run starts at the last third of the corridor")
	for key in ["pacifier", "shoes"]:
		var it: Dictionary = d["golden_items"][key]
		var p: Vector2 = HouseConfig.room_point(HouseConfig.room(str(it["room"])), it["pos"])
		_ok(HouseConfig.room_at(p) == str(it["room"]), "Layout: %s lies inside %s" % [key, it["room"]])


# --- D-029: sharp turns, gamepad / keyboard input, prompts, call Mama ------------------------------

func _flow_input_checks(level: Node) -> void:
	var dev: Node = root.get_node("InputDevice")
	dev.set_gamepad_active(false)
	_ok(level.hud.help_text().contains("[Q] left hand"), "Prompts: keyboard help shows Q/E/A/D", level.hud.help_text())
	dev.set_gamepad_active(true)
	_ok(level.hud.help_text().contains("[LB] left hand") and level.hud.help_text().contains("[RT]"), "Prompts: gamepad help shows LB/RB/LT/RT", level.hud.help_text())
	_ok(level.gizmo._labels[2].text == "LT", "Prompts: balance gizmo labels switch to gamepad names", level.gizmo._labels[2].text)
	dev.set_gamepad_active(false)
	_ok(level.gizmo._labels[2].text == "A", "Prompts: balance gizmo labels switch back to keys")
	var card: Control = level.hud.find_child("ControlCard", true, false)
	var vp: Vector2 = Vector2(level.get_viewport().get_visible_rect().size)
	var r: Rect2 = card.get_global_rect()
	_ok(r.end.x > vp.x - 40.0 and r.end.y > vp.y - 40.0 and r.size.x < vp.x * 0.5, "HUD: the control card sits in the bottom-right corner (D-054)", str(r))
	var rule: Rect2 = (level.hud.find_child("RulePanel", true, false) as Control).get_global_rect()
	_ok(level.hud.find_children("*", "GamepadBadge", true, false).is_empty() and rule.position.x < 40.0 and rule.position.y < 140.0, "HUD: no controller badge; the rule text sits top-left under the energy bar (D-054 / D-055)", str(rule))
	# The crawl rule panel hides 10 s after the first limb press (keyboard or controller).
	var rp: Control = level.hud.find_child("RulePanel", true, false)
	level.hud.tick_crawl_rule(30.0)
	_ok(rp.visible, "HUD: the crawl rule stays while no limb has been pressed")
	level.hud.note_crawl_press()
	level.hud.tick_crawl_rule(9.0)
	_ok(rp.visible, "HUD: the crawl rule is still shown 9 s after the first press")
	level.hud.tick_crawl_rule(1.5)
	_ok(not rp.visible, "HUD: the crawl rule hides 10 s after the first press")
	# Level lock: the playgroup needs Bean's House finished first.
	var gsl: Node = root.get_node("GameState")
	var stars_keep: Dictionary = gsl.level_stars.duplicate()
	var best_keep: float = gsl.best_time_sec
	gsl.level_stars = {}
	gsl.best_time_sec = 0.0
	_ok(gsl.is_level_unlocked("house") and not gsl.is_level_unlocked("playground"), "Levels: the playgroup is locked before Bean's House is finished")
	gsl.level_stars = {"house": 1}
	_ok(gsl.is_level_unlocked("playground"), "Levels: finishing Bean's House unlocks the playgroup")
	gsl.level_stars = stars_keep
	gsl.best_time_sec = best_keep
	# Aim: a held stick aims that way, releasing it puts the aim straight ahead of Bean.
	var to_floor: Callable = level.camera.screen_dir_to_floor
	level.input.feed({"sticks": [Vector2.ZERO, Vector2(0.0, -1.0)], "triggers": {}, "keys": Vector2.ZERO})
	level._apply_input()
	var want: Vector2 = level.crawl.pos + (to_floor.call(Vector2(0.0, -1.0)) as Vector2) * 2.0
	_ok(level.aim.distance_to(want) < 0.01, "Aim: the right stick of a controller aims in the level", str(level.aim))
	level.input.feed({"sticks": [Vector2.ZERO, Vector2.ZERO], "triggers": {}, "keys": Vector2.ZERO})
	level._apply_input()
	var ahead: Vector2 = level.crawl.pos + level.crawl.forward() * 1.5
	_ok(level.aim.distance_to(ahead) < 0.01, "Aim: releasing the stick keeps the aim in front of Bean", str(level.aim))
	# Call Mama: bubble now, a cooldown against spam, Mama's answer comes a moment later.
	_ok(level.call_mom() and level.avatar.bubble.visible, "Call: Space / A makes Bean call Mama (bubble)")
	_ok(not level.call_mom(), "Call: calling again during the cooldown does nothing")
	var ev := InputEventAction.new()
	ev.action = &"call_mom"
	ev.pressed = true
	_ok(ev.is_action_pressed("call_mom"), "Call: call_mom action exists for input events")


func _gait_toward(s: CrawlSim, dir: Vector2, seconds: float) -> int:
	var seq: Array = [[true, false, false, true], NO_LIFT, [false, true, true, false], NO_LIFT]
	var dur: Array = [0.22, 0.12, 0.22, 0.12]
	var t: float = 0.0
	var k: int = 0
	var falls: int = 0
	while t < seconds:
		var e: float = 0.0
		while e < float(dur[k % 4]):
			s.step(DT, seq[k % 4], s.pos + dir * 2.0)
			if s.is_fallen():
				falls += 1
				while s.is_fallen():
					s.step(DT, NO_LIFT, s.pos + dir * 2.0)
			e += DT
			t += DT
		k += 1
	return falls


func _test_crawl_pivot_turns() -> void:
	for deg in [90.0, -90.0, 180.0]:
		var s := _crawl()
		var dir := Vector2.from_angle(deg_to_rad(deg))
		var falls: int = _gait_toward(s, dir, 4.0)
		var err: float = rad_to_deg(absf(wrapf(s.yaw - deg_to_rad(deg), -PI, PI)))
		_ok(falls == 0 and err < 25.0, "Crawl: a %d degree turn finishes within 4 s without falling" % int(deg), "yaw=%.0f err=%.0f falls=%d" % [rad_to_deg(s.yaw), err, falls])
		var p0: Vector2 = s.pos
		_gait_toward(s, dir, 3.0)
		_ok((s.pos - p0).dot(dir) > 0.5 and s.forward().dot(dir) > 0.8, "Crawl: after a %d degree turn Bean crawls the new way facing it (not backwards)" % int(deg), "moved %.2f facing %.2f" % [(s.pos - p0).dot(dir), s.forward().dot(dir)])
	# Small corrections stay on the old reach steering (no pivot under pivot_min_deg).
	var s2 := _crawl()
	_ok(s2.pivot_angle(s2.pos + Vector2.from_angle(deg_to_rad(20.0)) * 2.0) == 0.0, "Crawl: aim 20 degrees off does not pivot")
	_ok(s2.pivot_angle(s2.pos + Vector2.from_angle(deg_to_rad(60.0)) * 2.0) > 0.0, "Crawl: aim 60 degrees right pivots right")
	# Straight behind: the turn side is latched, it never flip-flops.
	var s3 := _crawl()
	var dirs: Array[float] = []
	for k in range(40):
		var wobble: float = PI + (0.04 if k % 2 == 0 else -0.04)
		s3.pivot_angle(s3.pos + Vector2.from_angle(wobble) * 2.0)
		dirs.append(s3.pivot_dir)
	_ok(dirs.min() == dirs.max() and dirs[0] != 0.0, "Crawl: aiming straight behind latches one turn side", str(dirs.slice(0, 4)))


func _test_crawl_pivot_keeps_balance_rules() -> void:
	var behind := Vector2(-5, 0)
	var s := _crawl()
	var fell: bool = _run_crawl(s, [true, false, true, false], behind, 1.5)
	_ok(fell and s.fall_dir_local.y < -0.5, "Crawl: while pivoting, lifting both left limbs still tips left", str(s.fall_dir_local))
	s = _crawl()
	fell = _run_crawl(s, [true, true, false, false], behind, 1.5)
	_ok(fell, "Crawl: while pivoting, lifting both hands still falls")
	s = _crawl()
	fell = _run_crawl(s, [true, false, false, false], behind, 1.5)
	_ok(not fell, "Crawl: while pivoting, one lifted hand stays balanced", "outside=%.3f" % s.support_outside)


func _hinput() -> HouseInput:
	var h := HouseInput.new()
	h.setup(HouseConfig.data())
	return h


func _feed_trig(h: HouseInput, l2: float, r2: float) -> void:
	h.feed({"sticks": [], "triggers": {"L2": l2, "R2": r2}, "keys": Vector2.ZERO})


func _test_input_trigger_hysteresis() -> void:
	_ok(HouseInput.hysteresis(false, 0.55, 0.55, 0.3) and not HouseInput.hysteresis(false, 0.54, 0.55, 0.3), "Input: trigger presses at 0.55")
	_ok(HouseInput.hysteresis(true, 0.31, 0.55, 0.3) and not HouseInput.hysteresis(true, 0.30, 0.55, 0.3), "Input: trigger releases at 0.30")
	var h := _hinput()
	var presses: int = 0
	for v in [0.0, 0.48, 0.56, 0.47, 0.6, 0.35, 0.58, 0.42, 0.9, 0.31, 0.5]:
		_feed_trig(h, float(v), 0.0)
		presses += h.take_presses().size()
	_ok(presses == 1 and h.trigger_holds("limb_lk"), "Input: browser jitter around 0.5 is one L2 press", "presses=%d" % presses)
	_feed_trig(h, 0.29, 0.0)
	_ok(not h.trigger_holds("limb_lk"), "Input: L2 lets go below the release threshold")
	# A digital trigger (axis jumps 0 -> 1 -> 0) gives one press per click.
	presses = 0
	for v in [1.0, 1.0, 0.0, 0.0, 1.0, 0.0]:
		_feed_trig(h, 0.0, float(v))
		for a in h.take_presses():
			presses += 1 if a == "limb_rk" else 0
	_ok(presses == 2, "Input: digital R2 clicks are counted once each", "presses=%d" % presses)
	var ev_l2 := false
	for e in InputMap.action_get_events("limb_lk"):
		if e is InputEventJoypadMotion:
			ev_l2 = true
	_ok(not ev_l2, "Input: L2 is not in the InputMap (no deadzone jitter path)")


func _test_input_jittery_trigger_single_stride() -> void:
	# One physical R2 squeeze that jitters around 0.5, then a clean L2: both strides are good.
	var r := RunSim.new()
	r.setup(HouseConfig.section("run"), null, Vector2.ZERO, 0.0, 7)
	var h := _hinput()
	var grades: Array[StringName] = []
	var squeeze_r: Array = [0.2, 0.52, 0.49, 0.57, 0.46, 0.61, 0.5, 0.44, 0.1, 0.0]
	var squeeze_l: Array = [0.3, 0.7, 0.9, 0.48, 0.52, 0.2, 0.0]
	for pair in [[0.0, squeeze_r], [1.0, squeeze_l]]:
		for v in pair[1]:
			if float(pair[0]) == 0.0:
				_feed_trig(h, 0.0, float(v))
			else:
				_feed_trig(h, float(v), 0.0)
			for a in h.take_presses():
				grades.append(r.stride(RunSim.RIGHT if a == "limb_rk" else RunSim.LEFT))
			for _i in range(3):
				r.step(DT, false, false, r.pos + Vector2(5, 0))
	_ok(grades.size() == 2 and not grades.has(&"same_leg"), "Input: a jittery trigger squeeze is one stride, no same_leg", str(grades))
	# What the old InputMap path did: a 0.5 dead zone fires every crossing.
	var naive: int = 0
	var was: bool = false
	for v in squeeze_r:
		var now: bool = float(v) >= 0.5
		if now and not was:
			naive += 1
		was = now
	_ok(naive >= 2, "Input: (control) the old 0.5 dead zone would have double-stridden", "naive=%d" % naive)


func _test_input_sticks_and_aim_fallback() -> void:
	var h := _hinput()
	var ident := func(v: Vector2) -> Vector2: return v.normalized()
	var base := Vector2(1, 1)
	var heading := Vector2(0, -1)
	# Controller 0 idle, controller 1 right stick pushed right: device 1 wins.
	h.feed({"sticks": [Vector2(0.05, -0.02), Vector2.ZERO, Vector2.ZERO, Vector2(0.95, 0.0)], "triggers": {}, "keys": Vector2.ZERO})
	_ok(h.source == HouseInput.AimSource.STICK and h.aim_vec.x > 0.9, "Input: any connected controller's stick aims (not only device 0)", str(h.aim_vec))
	_ok(h.resolve_aim(base, heading, ident, null).distance_to(base + Vector2(2, 0)) < 0.001, "Input: stick aim is aim_stick_dist_m that way")
	h.feed({"sticks": [Vector2(0.12, 0.1), Vector2.ZERO], "triggers": {}, "keys": Vector2.ZERO})
	_ok(h.source == HouseInput.AimSource.NONE, "Input: a stick back in its dead zone releases the aim")
	_ok(h.resolve_aim(base, heading, ident, Vector2(9, 9)).distance_to(base + heading * 1.5) < 0.001, "Input: with no aim input Bean aims straight ahead (no turning back)")
	h.note_mouse_motion(Vector2(0.5, 0.0))
	_ok(h.source == HouseInput.AimSource.NONE, "Input: a 1-pixel mouse jitter does not take over the aim")
	h.note_mouse_motion(Vector2(12, 3))
	h.feed({"sticks": [Vector2.ZERO], "triggers": {}, "keys": Vector2.ZERO})
	_ok(h.resolve_aim(base, heading, ident, Vector2(9, 9)) == Vector2(9, 9), "Input: after real mouse motion the mouse aims (and stays when the stick is idle)")
	h.feed({"sticks": [], "triggers": {}, "keys": Vector2(-1, 0)})
	_ok(h.source == HouseInput.AimSource.STICK and h.resolve_aim(base, heading, ident, Vector2(9, 9)).x < base.x - 1.9, "Input: arrow / IJKL keys aim without a mouse")
	_ok(HouseInput.dead_zone(Vector2(0.2, 0.0), 0.3) == Vector2.ZERO and HouseInput.dead_zone(Vector2(1, 0), 0.3).is_equal_approx(Vector2(1, 0)), "Input: radial dead zone")


func _test_input_device_and_bindings() -> void:
	var dev_script: GDScript = load("res://scripts/core/input_device.gd")
	var key := InputEventKey.new()
	key.pressed = true
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	var small_axis := InputEventJoypadMotion.new()
	small_axis.axis_value = 0.2
	var jiggle := InputEventMouseMotion.new()
	jiggle.relative = Vector2(1, 0)
	_ok(dev_script.classify(key) == 0 and dev_script.classify(pad) == 1, "Device: keys = keyboard, pad buttons = gamepad")
	_ok(dev_script.classify(small_axis) == -1 and dev_script.classify(jiggle) == -1, "Device: resting stick noise and mouse jiggle do not switch device")
	_ok(dev_script.label_for("limb_lk", false) == "A" and dev_script.label_for("limb_lk", true) == "LT", "Prompts: data/house.json names A (keys) / LT (gamepad)")
	HouseConfig.bind_input()
	var has_a := false
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_A:
			has_a = true
	var has_b := false
	for e in InputMap.action_get_events("ui_cancel"):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			has_b = true
	_ok(has_a and has_b, "UI: gamepad A = ui_accept and B = ui_cancel in every menu")
	var enter_kept := false
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventKey and (e as InputEventKey).keycode == KEY_ENTER:
			enter_kept = true
	_ok(enter_kept, "UI: binding gamepad buttons keeps Enter on ui_accept")
	var p_key := false
	var esc_key := false
	for e in InputMap.action_get_events("pause"):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_P:
			p_key = true
		if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_ESCAPE:
			esc_key = true
	_ok(esc_key and not p_key, "Input: Esc pauses, P does not (D-035)")
	var aim_keys: int = 0
	for a in ["aim_up", "aim_down", "aim_left", "aim_right"]:
		aim_keys += InputMap.action_get_events(a).size()
	_ok(aim_keys >= 12, "Input: arrows, IJKL and D-pad are bound to aim", "events=%d" % aim_keys)


# --- D-030: Mochi the cat, milk, rebalance --------------------------------------------------------

func _cat_cfg() -> Dictionary:
	return (HouseConfig.section("hazards").get("cat", {}) as Dictionary)


func _test_cat_patrol() -> void:
	var cfg: Dictionary = _cat_cfg()
	_ok(not cfg.is_empty() and (cfg.get("path", []) as Array).size() >= 2, "Cat: data/house.json defines Mochi with a patrol path")
	var c := CatNpc.new()
	c.setup_patrol(cfg)
	var path: Array = cfg["path"]
	var first := HouseConfig.vec2(path[0])
	var last := HouseConfig.vec2(path[path.size() - 1])
	_ok(c.pos == first, "Cat: starts at the first patrol point")
	var reached_end: bool = false
	var back_home: bool = false
	var paused_frames: int = 0
	var max_jump: float = 0.0
	var prev: Vector2 = c.pos
	for _i in range(int(40.0 / DT)):
		c.sim_step(DT)
		max_jump = maxf(max_jump, c.pos.distance_to(prev))
		prev = c.pos
		if c.pos.distance_to(last) < 0.001:
			reached_end = true
		if reached_end and c.pos.distance_to(first) < 0.001:
			back_home = true
		if not c.moving:
			paused_frames += 1
	_ok(reached_end and back_home, "Cat: walks the whole path and comes back (ping-pong)")
	_ok(paused_frames * DT > float(cfg.get("pause_sec", 1.0)), "Cat: rests at the ends of its path", "paused %.1f s" % (paused_frames * DT))
	_ok(max_jump <= float(cfg.get("speed_mps", 0.5)) * float(cfg.get("flee_speed_mult", 2.0)) * DT + 0.0001, "Cat: moves smoothly at its speed (no teleport)", "max step %.4f" % max_jump)
	# Body segment and distance
	var d0: float = c.distance_to(c.pos + Vector2(-c.heading.y, c.heading.x) * 0.3)
	_ok(absf(d0 - 0.3) < 0.001 and c.distance_to(c.pos) < 0.001, "Cat: distance is measured to its spine")
	c.pause_t = 5.0
	c.bumped()
	var p0: Vector2 = c.pos
	c.sim_step(DT)
	_ok(c.pos != p0 and c.flee_t > 0.0, "Cat: after a bump it scampers on instead of resting")
	# Scampering into the end of the path still ends in a rest there (it must not run straight back).
	c.pos = last.lerp(HouseConfig.vec2(path[path.size() - 2]), 0.05)
	c.target = path.size() - 1
	c.step_dir = 1
	c.bumped()
	for _i in range(60):
		c.sim_step(DT)
	_ok(c.pos.distance_to(last) < 0.001 and c.pause_t > 0.0 and c.flee_t == 0.0, "Cat: a scamper that reaches the path end rests there (no instant U-turn)", "pos=%s pause=%.2f" % [c.pos, c.pause_t])


func _test_knock_over() -> void:
	var s := _crawl()
	s.knock_over(Vector2(0, 1))
	_ok(s.is_fallen() and s.fall_dir_local.y > 0.9, "Cat: knock_over makes the crawling baby fall that way", str(s.fall_dir_local))
	var n_events: int = s.events.size()
	s.knock_over(Vector2(1, 0))
	_ok(s.events.size() == n_events, "Cat: no second knock while already down")
	var r := RunSim.new()
	r.setup(HouseConfig.section("run"), null, Vector2.ZERO, 0.0, 3)
	r.knock_over(Vector2(-1, 0))
	_ok(r.is_fallen() and r.fall_dir_local.x < -0.9, "Cat: knock_over makes the running baby fall that way", str(r.fall_dir_local))


func _test_scoring_golden_bonus() -> void:
	var sc: Dictionary = HouseConfig.section("scoring")
	var limit: float = float(sc["max_time_sec"])
	var bonus: float = float(sc.get("golden_time_bonus_sec", 0.0))
	_ok(bonus > 0.0, "Scoring: golden items extend the 3-star time")
	var gs: GDScript = load("res://scripts/core/game_state.gd")
	_ok(gs.compute_stars(0, 0, limit + bonus * 0.5, sc, 0) == 2, "Scoring: a little over the time without treasures = 2 stars")
	_ok(gs.compute_stars(0, 0, limit + bonus * 0.5, sc, 1) == 3, "Scoring: the same time with one golden item = 3 stars")
	_ok(gs.compute_stars(0, 0, limit + bonus * 1.5, sc, 2) == 3, "Scoring: two golden items give two time bonuses")
	var mm: int = int(sc["max_mishaps"])
	_ok(gs.compute_stars(mm + 1, 0, 1.0, sc, 1) == (3 if int(sc.get("golden_mishap_bonus", 0)) >= 1 else 2), "Scoring: golden items add mishap tolerance")
	_ok(gs.compute_stars(mm + 1, 0, 1.0, sc, 0) == 2, "Scoring: without treasures the mishap limit is unchanged")
	var st: Dictionary = HouseConfig.section("stamina")
	_ok(is_equal_approx(float(st["exhausted_refill"]), 65.0) and is_equal_approx(float(st["exhausted_rest"]), 2.0), "Balance: exhausted rest 2.0 s refills to 65")


func _flow_phase2_checks(level: Node) -> void:
	var gs: Node = root.get_node("GameState")
	var cat: Node = level.cat
	_ok(cat != null and cat.model != null, "Cat: Mochi is in the house")
	if cat == null:
		return
	# Model: fitted to length_m, facing its walking direction, standing on the floor.
	var box: AABB = ModelFit.posed_aabb(cat.model)
	var len_m: float = maxf(box.size.x, box.size.z) * cat.model.scale.x
	_ok(absf(len_m - float(cat.cfg["length_m"])) < 0.05, "Cat: model is length_m long nose to tail", "%.3f m" % len_m)
	cat.present(0.0)
	var model_fwd: Vector3 = cat.global_transform.basis.x
	_ok(Vector2(model_fwd.x, model_fwd.z).dot(cat.heading) > 0.95, "Cat: faces the way it walks")
	var worst: float = 0.0
	var saved: Array = [cat.pos, cat.target, cat.step_dir, cat.pause_t]
	cat.pause_t = 0.0
	for _k in range(24):
		for _j in range(10):
			cat.sim_step(1.0 / 120.0)
		cat.present(1.0 / 12.0)
		worst = maxf(worst, absf(cat.floor_clearance()))
	_ok(worst < 0.006, "Floor: Mochi's paws rest on the floor while walking (no sinking or floating)", "worst %.4f" % worst)
	cat.pos = saved[0]
	cat.target = saved[1]
	cat.step_dir = saved[2]
	cat.pause_t = saved[3]
	# Path: clear of furniture all the way (sampled every 5 cm).
	var blocked_at: Variant = null
	var path: Array[Vector2] = cat.path
	for k in range(path.size() - 1):
		var n: int = int(path[k].distance_to(path[k + 1]) / 0.05) + 1
		for i in range(n + 1):
			var p: Vector2 = path[k].lerp(path[k + 1], float(i) / float(n))
			if level.collision.blocked(p, 0.08) and blocked_at == null:
				blocked_at = p
	_ok(blocked_at == null, "Cat: the patrol path is clear of furniture", str(blocked_at))
	var crosses: bool = false
	for p in path:
		if HouseConfig.room_at(p) == "corridor":
			crosses = true
	_ok(crosses, "Cat: the patrol crosses the hallway Bean crawls along")
	# Bump: put Bean on the path in front of the moving cat and run the sim.
	var bumps: Array[int] = []
	var on_bump := func(n: int) -> void: bumps.append(n)
	root.get_node("EventBus").cat_bumped.connect(on_bump)
	var falls0: int = gs.falls
	cat.pos = path[1]
	cat.target = 2
	cat.step_dir = 1
	cat.pause_t = 0.0
	cat.flee_t = 0.0
	level.cat_immune_t = 0.0
	var ahead: Vector2 = path[1] + (path[2] - path[1]).normalized() * 0.45
	level.crawl.reset_pose(ahead, PI)
	level.stamina = 80.0
	var hit_at: int = -1
	var stamina_after_hit: float = level.stamina
	for i in range(240):
		level._sim_step(1.0 / 120.0)
		if level.crawl.is_fallen():
			hit_at = i
			level._sim_step(1.0 / 120.0)  # the fall event is handled at the start of the next step
			stamina_after_hit = level.stamina
			break
	_ok(hit_at >= 0 and gs.cat_bumps == 1 and bumps == [1], "Cat: walking into Bean knocks him over and emits cat_bumped", "hit_at=%d bumps=%d signal=%s" % [hit_at, gs.cat_bumps, str(bumps)])
	_ok(gs.falls == falls0 + 1, "Cat: the bump counts as a fall (mishap)")
	_ok(level.hud._caption.text.contains("bumped"), "Cat: the bump caption is not replaced by the plain fall caption", level.hud._caption.text)
	var cost: float = float(cat.cfg["stamina_cost"]) + float(HouseConfig.section("stamina")["fall_cost"])
	_ok(absf(stamina_after_hit - (80.0 - cost)) < 0.5, "Cat: the bump costs stamina_cost (plus the fall)", "stamina %.1f" % stamina_after_hit)
	# Immune: keep Bean in the cat's way, no second bump while immune.
	for i in range(int(float(cat.cfg["immune_sec"]) * 0.8 * 120.0)):
		if not level.crawl.is_fallen():
			level.crawl.reset_pose(cat.pos + cat.heading * 0.2, PI)
		level._sim_step(1.0 / 120.0)
	_ok(gs.cat_bumps == 1, "Cat: no second bump during immune_sec", "bumps=%d" % gs.cat_bumps)
	root.get_node("EventBus").cat_bumped.disconnect(on_bump)
	# Milk: drinking ends a rest and adds energy, once.
	_ok(level.milk_nodes.size() == ((HouseConfig.section("pickups")["milk"] as Dictionary)["items"] as Array).size(), "Milk: every bottle from data/house.json is placed")
	var bottle: Node3D = level.milk_nodes[0]
	var bp := Vector2(bottle.position.x, bottle.position.z)
	_ok(not level.collision.blocked(bp, 0.1), "Milk: bottles stand where Bean can reach them")
	var gain: float = float((HouseConfig.section("pickups")["milk"] as Dictionary)["stamina"])
	level.stamina = 0.5
	level._spend(1.0)
	_ok(level.resting_t > 0.0, "Balance: running out of energy makes Bean rest")
	level.crawl.reset_pose(bp + Vector2(0.15, 0.0), PI)
	level._sim_step(1.0 / 120.0)
	_ok(level.resting_t <= 0.0 and level.stamina >= gain - 0.5 and gs.milk == 1, "Milk: drinking ends the rest and gives energy", "stamina %.1f milk %d" % [level.stamina, gs.milk])
	_ok(level.milk_nodes.size() == ((HouseConfig.section("pickups")["milk"] as Dictionary)["items"] as Array).size() - 1, "Milk: a drunk bottle is gone")
	# Rest -> refill to 65 after 2 s.
	level.stamina = 0.5
	level._spend(1.0)
	for i in range(int((float(HouseConfig.section("stamina")["exhausted_rest"]) + 0.05) * 120.0)):
		level._sim_step(1.0 / 120.0)
	_ok(level.resting_t <= 0.0 and level.stamina >= 64.0, "Balance: after the 2 s rest energy is back to ~65", "stamina %.1f" % level.stamina)
	# Coat rack: out of the way when turning west out of Bean's door.
	var turn_path: Array[Vector2] = [Vector2(9.32, 1.45), Vector2(9.2, 0.8), Vector2(8.6, 0.6), Vector2(7.8, 0.6)]
	var turn_blocked: Variant = null
	for k in range(turn_path.size() - 1):
		for i in range(21):
			var p: Vector2 = turn_path[k].lerp(turn_path[k + 1], float(i) / 20.0)
			if level.collision.blocked(p, 0.25) and turn_blocked == null:
				turn_blocked = p
	_ok(turn_blocked == null, "Layout: turning out of Bean's door toward the hall is clear (coat rack moved)", str(turn_blocked))
	# Save cleanup: impossible best times are dropped, real ones kept, and never recorded.
	var keep: float = gs.best_time_sec
	gs.best_time_sec = 0.27
	_ok(gs.sanitize_best_time() and gs.best_time_sec == 0.0, "Save: a fake best time under 3 s is dropped")
	gs.best_time_sec = 45.0
	_ok(not gs.sanitize_best_time() and gs.best_time_sec == 45.0, "Save: a real best time is kept")
	gs.best_time_sec = keep
	_ok(FloorBake.get_bake().contacts.has(str(cat.cfg["model"])), "Floor: the bake holds Mochi's floor contact")
	# Put Bean back where the flow test expects him.
	level.crawl.reset_pose(Vector2(9.6, 4.0), -PI * 0.5)
	level.stamina = 100.0
	level.cat_immune_t = 10.0
	gs.falls = 0
	gs.cat_bumps = 0
	gs.milk = 0


# --- D-031: achievements, toast, gallery -------------------------------------------------------------

const ACH_IDS: Array[String] = ["coming_mommy", "aw", "pickup", "beep_beep", "mama", "bed_time", "oh_shiny", "steady_feet", "superstar", "genius"]


func _test_achievement_data_and_icons() -> void:
	var gs: GDScript = load("res://scripts/core/game_state.gd")
	var defs: Array = gs.achievement_defs()
	var ids: Array[String] = []
	var ascii: bool = true
	var kinds_ok: bool = true
	for a in defs:
		ids.append(str(a["id"]))
		for key in ["title", "desc"]:
			for ch in str(a[key]).to_utf8_buffer():
				if ch > 126:
					ascii = false
		if not AchievementIcon.FILLS.has(str(a.get("icon", ""))):
			kinds_ok = false
	_ok(ids == ACH_IDS, "Achievement: the 10 achievements are defined in the human's order (D-052)", str(ids))
	var titles: Array[String] = []
	for a in defs:
		titles.append(str(a["title"]))
	_ok(titles == ["I'm Coming Mommy!", "Aw!", "Did you have fun today?", "Baby driver on the loose!", "Ma..ma!", "Who Wants A Bed Time?", "Oh Shiny!", "Zero Wobbles!", "Superstar Baby!", "Baby Genius!"], "Achievement: titles match the plan", str(titles))
	_ok(ascii, "Achievement: titles and descriptions are ASCII (no missing glyphs on the web)")
	_ok(kinds_ok, "Achievement: every badge is a drawn icon kind")
	var cres: PackedVector2Array = AchievementIcon._crescent(Vector2.ZERO, 20.0, Vector2(9.0, -4.0), 17.0)
	_ok(cres.size() > 10 and not Geometry2D.triangulate_polygon(cres).is_empty(), "Icons: the moon crescent is a valid polygon")
	var inside_inner: bool = false
	for p in cres:
		if p.distance_to(Vector2(9.0, -4.0)) < 17.0 - 0.01:
			inside_inner = true
	_ok(not inside_inner, "Icons: the crescent never covers the bitten-out disc")


## D-051: the crawl half circle turns to face the aim (here: straight to Bean's right, then left).
func _flow_aim_arc_check(level: Node) -> void:
	var g: Node = level.gizmo
	var c: CrawlSim = level.crawl
	var centre: Vector2 = (c.pos + c.chest_point()) * 0.5
	var right := Vector2(-c.forward().y, c.forward().x)
	g.arc_angle = NAN
	g.draw_crawl(c, centre + right * 1.5)
	var ok1: bool = absf(angle_difference(g.arc_angle, right.angle())) < 0.01
	for i in range(120):
		g.draw_crawl(c, centre - right * 1.5)
	var ok2: bool = absf(angle_difference(g.arc_angle, (-right).angle())) < 0.05
	_ok(ok1 and ok2, "Aim arc: the half circle under crawling Bean faces the aim and follows it (D-051)", "%.2f %.2f" % [g.arc_angle, (-right).angle()])


## D-052: the playgroup badges, Oh Shiny! for any level, Superstar Baby! for 3 stars everywhere and
## Baby Genius! once every other badge is unlocked.
func _test_achievements_d050() -> void:
	var gs: Node = root.get_node("GameState")
	var bus: Node = root.get_node("EventBus")
	var saved: Dictionary = gs.achievements.duplicate()
	var stars_saved: Dictionary = gs.level_stars.duplicate()
	gs.achievements.clear()
	HouseConfig.set_level("playground")
	var gi: Dictionary = HouseConfig.section("golden_items")
	var keys: Array = (load("res://scripts/house/house_level.gd") as GDScript).golden_keys(gi)  # untyped: the class needs autoloads
	_ok(keys == ["pacifier", "shoes", "bucket"], "Treasures: the playgroup has three golden items", str(keys))
	bus.treasure_found.emit("shoes", 2, 3)
	_ok(not gs.is_unlocked("oh_shiny"), "Achievement: two of the playgroup's three treasures are not enough for Oh Shiny!")
	bus.treasure_found.emit("bucket", 3, 3)
	_ok(gs.is_unlocked("oh_shiny"), "Achievement: every playgroup treasure also unlocks Oh Shiny!")
	bus.play_bumped.emit(&"ball", 1)
	_ok(not gs.is_unlocked("beep_beep"), "Achievement: a ball bump is not Baby driver on the loose!")
	bus.play_bumped.emit(&"car", 2)
	_ok(gs.is_unlocked("beep_beep"), "Achievement: the toy car's bump unlocks Baby driver on the loose!")
	gs.falls = 2
	gs.level_stars = {"house": 3, "playground": 2}
	gs._on_goal_reached()
	_ok(gs.is_unlocked("pickup") and gs.is_unlocked("mama") and not gs.is_unlocked("steady_feet") and not gs.is_unlocked("superstar"), "Achievement: finishing the playgroup unlocks Did you have fun today? (2 falls / 2 stars earn nothing else)")
	gs.level_stars["playground"] = 3
	gs._on_goal_reached()
	_ok(gs.is_unlocked("superstar") and not gs.is_unlocked("genius"), "Achievement: 3 stars in every level unlocks Superstar Baby!")
	for id in ["coming_mommy", "aw", "bed_time"]:
		gs.unlock(id)
	_ok(not gs.is_unlocked("genius"), "Achievement: Baby Genius! waits while one badge (Zero Wobbles!) is missing")
	gs.falls = 0
	gs._on_goal_reached()
	_ok(gs.is_unlocked("steady_feet") and gs.is_unlocked("genius"), "Achievement: the last other badge unlocks Baby Genius!")
	HouseConfig.set_level(HouseConfig.DEFAULT_LEVEL)
	gs.achievements = saved
	gs.level_stars = stars_saved
	gs.play_bumps = 0


func _flow_achievement_checks_early(level: Node) -> void:
	var gs: Node = root.get_node("GameState")
	_ok(gs.is_unlocked("aw"), "Achievement: Mochi's bump unlocks Aw!")
	_ok(gs.is_unlocked("bed_time"), "Achievement: running out of energy unlocks Who Wants A Bed Time?")
	_ok(not gs.unlock("aw"), "Achievement: unlocking again does nothing")
	_ok(not gs.unlock("not_a_real_id"), "Achievement: unknown ids are ignored")
	var tst: Node = _main.toast
	_ok(tst.is_showing() and tst.title_text() == "Aw!" and tst.queued() >= 1, "Toast: the first unlock shows, the next one waits in the queue", "showing=%s title=%s queued=%d" % [tst.is_showing(), tst.title_text(), tst.queued()])
	_ok(tst.process_mode == Node.PROCESS_MODE_ALWAYS and tst.layer > level.hud.layer, "Toast: drawn above the HUD and runs while paused")
	# Save round trip in a scratch file: unlocks persist, unknown ids are dropped on load.
	var scratch: String = "user://_achievement_test_save.cfg"
	var saved: Dictionary = gs.achievements.duplicate()
	var best: float = gs.best_time_sec
	var vol: float = gs.master_volume
	gs.save_path = scratch
	gs.persistence_enabled = true
	gs._save_settings()
	var cf := ConfigFile.new()
	cf.load(scratch)
	cf.set_value("achievements", "removed_old_id", 123)
	cf.save(scratch)
	gs.achievements.clear()
	gs._load_save()
	_ok(gs.achievements.has("aw") and gs.achievements.has("bed_time") and not gs.achievements.has("removed_old_id"), "Save: achievements persist in save.cfg (unknown ids dropped)", str(gs.achievements.keys()))
	gs.persistence_enabled = false
	gs.save_path = gs.SAVE_PATH
	gs.achievements = saved
	gs.best_time_sec = best
	gs.master_volume = vol
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))
