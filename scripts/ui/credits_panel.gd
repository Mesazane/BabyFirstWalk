class_name CreditsPanel
extends ModalPanel
## Main menu > Credits (D-032): who made what, from data/house.json "credits.lines" ({role, text}).

var close_btn: Button
var lines: Array[Control] = []


func _build() -> void:
	title_label.text = "Credits"
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	for e in (HouseConfig.section("credits").get("lines", []) as Array):
		if not e is Dictionary:
			continue
		var role := make_label(str((e as Dictionary).get("role", "")), 18, UiKit.MUTED)
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(role)
		var t := make_label(str((e as Dictionary).get("text", "")), 18)
		grid.add_child(t)
		lines.append(t)
	content.add_child(UiKit.display_label("Thank you for playing!", 22))
	(content.get_child(content.get_child_count() - 1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_btn = make_button("Close", 200, true)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)
	first_focus = close_btn
