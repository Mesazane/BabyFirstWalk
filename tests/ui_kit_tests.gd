extends RefCounted
## D-034 tests (keybinds, key hints, the sticker UI kit), run by house_tests.gd on its first frame so
## every autoload is ready and GameState persistence is already off. `t` is the test runner (_ok()).

const COUNT := 26  ## _ok() calls in run(); house_tests.gd adds this to its expected total


static func _has_key(action: String, key: Key) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == key:
			return true
	return false


static func run(t: Object) -> void:
	KeyBindings.reset_keys()
	KeyBindings.reset_pads()
	var dev_script: GDScript = load("res://scripts/core/input_device.gd")

	# --- defaults and keyboard rebinds ---
	t._ok(KeyBindings.key("limb_lh") == "Q" and KeyBindings.pad("limb_lh") == "L1", "Keybinds: defaults come from house.json input (Q / LB)")
	t._ok(KeyBindings.display("pause", false) == "ESC" and KeyBindings.display("pause", true) == "START", "Keybinds: Pause is ESC on the keyboard (no P, D-035) and START")
	var r: Dictionary = KeyBindings.set_key("limb_lh", "Z")
	t._ok(r["ok"] and KeyBindings.key("limb_lh") == "Z" and dev_script.label_for("limb_lh", false) == "Z", "Keybinds: Left hand -> Z changes its prompt", str(r))
	t._ok(_has_key("limb_lh", KEY_Z) and not _has_key("limb_lh", KEY_Q), "Keybinds: the InputMap follows the rebind (Z in, Q out)")
	r = KeyBindings.set_key("limb_rh", "Z")
	t._ok(r["ok"] and r["swapped"] == "limb_lh" and KeyBindings.key("limb_lh") == "E" and KeyBindings.key("limb_rh") == "Z", "Keybinds: taking a used key swaps the two actions", str(r))
	t._ok(not KeyBindings.set_key("limb_lh", "Escape")["ok"] and not KeyBindings.set_key("limb_lh", "Up")["ok"] and not KeyBindings.set_key("limb_lh", "I")["ok"], "Keybinds: Esc and the aim keys cannot be taken")
	t._ok(not KeyBindings.set_key("limb_lh", "NotAKey")["ok"] and not KeyBindings.set_key("aim_up", "Z")["ok"], "Keybinds: unknown keys and fixed actions are refused")
	r = KeyBindings.set_key("pause", "O")
	t._ok(not r["ok"] and _has_key("pause", KEY_ESCAPE) and not _has_key("pause", KEY_O) and not _has_key("pause", KEY_P), "Keybinds: Pause stays on Esc (no keyboard rebind, no P)")

	# --- save round trip ---
	var cfg := ConfigFile.new()
	KeyBindings.write(cfg)
	KeyBindings.reset_keys()
	t._ok(KeyBindings.keys.is_empty() and KeyBindings.key("limb_rh") == "E", "Keybinds: Reset Keys restores the defaults")
	KeyBindings.read(cfg)
	cfg.set_value(KeyBindings.SECTION, "key.pause", "O")
	KeyBindings.read(cfg)
	t._ok(KeyBindings.key("limb_rh") == "Z" and KeyBindings.key("pause") == "Escape" and KeyBindings.key("limb_lh") == "E" and KeyBindings.keys.size() == 2, "Keybinds: overrides survive a save / load (only real changes; an old Pause key is ignored)", str(KeyBindings.keys))
	cfg.set_value(KeyBindings.SECTION, "key.limb_lk", "Escape")
	cfg.set_value(KeyBindings.SECTION, "pad.limb_lk", "DpadUp")
	KeyBindings.read(cfg)
	t._ok(KeyBindings.key("limb_lk") == "A" and KeyBindings.pad("limb_lk") == "L2", "Keybinds: a broken save entry falls back to the default")
	KeyBindings.reset_keys()

	# --- controller rebinds and the trigger reader ---
	r = KeyBindings.set_pad("limb_lk", "X")
	var hi := HouseInput.new()
	hi.setup(HouseConfig.data())
	t._ok(r["ok"] and not hi.trigger_action.has("L2") and dev_script.label_for("limb_lk", true) == "X", "Keybinds: Left knee -> X frees LT and shows X", str(hi.trigger_action))
	r = KeyBindings.set_pad("call_mom", "L2")
	hi.setup(HouseConfig.data())
	t._ok(r["ok"] and str(hi.trigger_action.get("L2", "")) == "call_mom", "Keybinds: a button moved onto LT goes through the trigger reader", str(hi.trigger_action))
	t._ok(not KeyBindings.set_pad("call_mom", "DpadUp")["ok"], "Keybinds: the D-pad stays for aiming")
	t._ok(KeyBindings.pad_button_from_index(JOY_BUTTON_Y) == "Y" and KeyBindings.pad_button_from_index(JOY_BUTTON_DPAD_UP) == "", "Keybinds: controller events map to rebindable buttons only")
	KeyBindings.reset_pads()
	hi.setup(HouseConfig.data())
	t._ok(str(hi.trigger_action.get("L2", "")) == "limb_lk" and str(hi.trigger_action.get("R2", "")) == "limb_rk", "Keybinds: Reset Buttons gives LT / RT back to the knees")

	# --- key hints ---
	var kh := KeyHint.new("aim", 30.0, 0)
	kh.refresh()
	t._ok(kh.plain() == "[MOUSE] [ARROWS]" and kh.custom_minimum_size.x > 60.0, "KeyHint: MOUSE / ARROWS draws two badges", kh.plain())
	kh.first_only = true
	kh.refresh()
	t._ok(kh.plain() == "[MOUSE]", "KeyHint: first_only keeps one key")
	var pad_hint := KeyHint.new("call_mom", 30.0, 1)
	pad_hint.refresh()
	t._ok(pad_hint.plain() == "[A]" and pad_hint._kind("A") == "face" and pad_hint._kind("LT") == "trigger" and pad_hint._kind("START") == "start", "KeyHint: controller glyphs (face button, trigger, Start)")
	var bar := HintBar.new([["nav", "move"], [["limb_lk", "limb_rk"], "stride"]], 16, 26.0)
	var bar_text: String = bar.plain_text()
	t._ok(bar_text.contains(" move") and bar_text.contains("stride") and bar.get_child_count() >= 5, "HintBar: badges and labels per entry", bar_text)
	kh.free()
	pad_hint.free()
	bar.free()

	# --- the look ---
	var theme: Theme = load("res://assets/ui/cozy_theme.tres")
	var fresh: Theme = UiKit.build_theme()
	var normal := theme.get_stylebox("normal", "Button") as StyleBoxFlat
	t._ok(theme.default_font != null and theme.default_font.resource_path == UiKit.BODY_FONT_PATH, "Theme: Fredoka is the default font", str(theme.default_font))
	t._ok(normal != null and normal.bg_color.is_equal_approx(UiKit.PEACH) and normal.border_width_left == UiKit.INK_BUTTON and normal.shadow_offset == UiKit.SHADOW_BUTTON, "Theme: buttons are peach stickers with ink and a hard shadow")
	var primary := theme.get_stylebox("normal", UiKit.PRIMARY) as StyleBoxFlat
	t._ok(primary != null and primary.bg_color.is_equal_approx(UiKit.MINT) and theme.get_type_variation_base(UiKit.PRIMARY) == &"Button", "Theme: PrimaryButton is mint")
	var focus := theme.get_stylebox("focus", "Button") as StyleBoxFlat
	t._ok(focus != null and not focus.draw_center and focus.expand_margin_left == UiKit.FOCUS_GAP, "Theme: focus is a separate ring outside the button")
	var same: bool = true
	for k in ["normal", "hover", "pressed", "focus"]:
		var a := theme.get_stylebox(k, "Button") as StyleBoxFlat
		var b := fresh.get_stylebox(k, "Button") as StyleBoxFlat
		same = same and a != null and b != null and a.bg_color.is_equal_approx(b.bg_color) and a.shadow_offset == b.shadow_offset
	t._ok(same, "Theme: cozy_theme.tres matches UiKit.build_theme() (run tools/build_theme.gd after changes)")
	var st := Stamp.new("Settings", 30, UiKit.MINT, -3.0)
	t._ok(st.custom_minimum_size.x > st.panel.size.x and is_equal_approx(st.panel.rotation, deg_to_rad(-3.0)) and st.label.get_theme_color("font_color").is_equal_approx(UiKit.dark_of(UiKit.MINT)), "Stamp: tilted sticker with room for its tilt, dark text on its fill")
	st.free()
