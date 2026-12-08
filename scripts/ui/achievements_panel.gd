class_name AchievementsPanel
extends ModalPanel
## Achievements gallery (D-031): every achievement from data/house.json with its badge, lit when
## unlocked, greyed when not. Modal (ModalPanel, D-032): Close (or B / Esc) shuts it and `closed` fires
## so the opener can take focus back.

var _list: VBoxContainer
var close_btn: Button
var rows: Array[Control] = []


func _hints() -> Array:
	return SINGLE_BUTTON_HINTS


func _build() -> void:
	_list = content
	close_btn = make_button("Close", 200, true)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)
	first_focus = close_btn


func _on_open() -> void:
	refresh()


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	rows.clear()
	var defs: Array = GameState.achievement_defs()
	var got: int = 0
	for a in defs:
		var def: Dictionary = a
		var on: bool = GameState.is_unlocked(str(def.get("id", "")))
		got += 1 if on else 0
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(AchievementIcon.new(str(def.get("icon", "")), on, 58.0))
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(make_label(str(def.get("title", "")), 22, BROWN if on else Color(BROWN, 0.5)))
		col.add_child(make_label(str(def.get("desc", "")), 16, Color(BROWN, 0.85 if on else 0.45)))
		row.add_child(col)
		row.set_meta("unlocked", on)
		_list.add_child(row)
		rows.append(row)
	title_label.text = "Achievements  %d / %d" % [got, defs.size()]


func header_text() -> String:
	return title_label.text
