class_name CreditsPanel
extends ModalPanel
## Main menu > Credits (D-032): the team first ("Kelompok": NRP and name, D-038), then who made what,
## from data/house.json "credits" ("team", "lines" = {role, text}).

var close_btn: Button
var lines: Array[Control] = []
var team_rows: Array[Control] = []


func _hints() -> Array:
	return SINGLE_BUTTON_HINTS


func _build() -> void:
	title_label.text = "Credits"
	_build_team()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	content.add_child(grid)
	for e in (HouseConfig.section("credits").get("lines", []) as Array):
		if not e is Dictionary:
			continue
		var role := make_label(str((e as Dictionary).get("role", "")), 14, UiKit.MUTED)
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(role)
		var t := make_label(str((e as Dictionary).get("text", "")), 14)
		grid.add_child(t)
		lines.append(t)
	content.add_child(UiKit.display_label("Thank you for playing!", 20))
	(content.get_child(content.get_child_count() - 1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_btn = make_button("Close", 200, true)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)
	first_focus = close_btn


## "Kelompok" sticker, then one row per member: NRP (muted) and name.
func _build_team() -> void:
	var cfg: Dictionary = HouseConfig.section("credits")
	var team: Array = cfg.get("team", []) as Array
	if team.is_empty():
		return
	var head := Stamp.new(str(cfg.get("team_title", "Kelompok")), 28, UiKit.MINT, -2.0)
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	for m in team:
		if not m is Dictionary:
			continue
		var nrp := UiKit.display_label(str((m as Dictionary).get("nrp", "")), 24, UiKit.MUTED)
		nrp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(nrp)
		var name_l := UiKit.display_label(str((m as Dictionary).get("name", "")), 28)
		grid.add_child(name_l)
		team_rows.append(name_l)
	content.add_child(UiKit.divider())
