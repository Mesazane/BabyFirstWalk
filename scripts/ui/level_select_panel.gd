class_name LevelSelectPanel
extends ModalPanel
## Main menu > Play > pick a level (D-044): one card per entry of data/house.json "levels" (name button,
## short description, best time). Left / right (D-pad) move between them, Enter / A starts, B / Esc
## closes. Emits `level_chosen(id)`; the title switches HouseConfig and starts the run.

signal level_chosen(id: String)

var level_buttons: Array[Button] = []
var _best_labels: Dictionary = {}  ## id -> Label


func _init() -> void:
	card_min_width = 760.0


func _build() -> void:
	title_label.text = "Choose a level"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	content.add_child(row)
	for l in HouseConfig.levels():
		var info: Dictionary = l
		var id: String = str(info.get("id", ""))
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 320
		col.add_theme_constant_override("separation", 8)
		row.add_child(col)
		var b := make_button(str(info.get("name", id)), 320, level_buttons.is_empty())
		b.custom_minimum_size.y = 64
		b.add_theme_font_size_override("font_size", 26)
		b.name = "Level_%s" % id
		b.pressed.connect(choose.bind(id))
		col.add_child(b)
		level_buttons.append(b)
		var desc := make_label(str(info.get("desc", "")), 16)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(desc)
		var best := make_label("", 15, UiKit.MUTED)
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(best)
		_best_labels[id] = best
	for i in level_buttons.size():
		var b: Button = level_buttons[i]
		b.focus_neighbor_left = b.get_path_to(level_buttons[(i - 1 + level_buttons.size()) % level_buttons.size()])
		b.focus_neighbor_right = b.get_path_to(level_buttons[(i + 1) % level_buttons.size()])
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()
	if not level_buttons.is_empty():
		first_focus = level_buttons[0]


func _on_open() -> void:
	for i in level_buttons.size():
		var b: Button = level_buttons[i]
		var id: String = str(b.name).trim_prefix("Level_")
		var info: Dictionary = HouseConfig.level_info(id)
		var unlocked: bool = GameState.is_level_unlocked(id)
		b.disabled = not unlocked
		b.text = str(info.get("name", id)) if unlocked else "Locked"
		var label: Label = _best_labels[id]
		if not unlocked:
			var req: String = str(info.get("requires", ""))
			label.text = "Finish %s first" % str(HouseConfig.level_info(req).get("name", req))
		else:
			var t: float = GameState.best_for(id)
			label.text = "Best: %.1f s" % t if t > 0.0 else "Not finished yet"


func choose(id: String) -> void:
	if not GameState.is_level_unlocked(id):
		return
	visible = false  # no `closed`: the title moves on to the run, not back to the Play button
	level_chosen.emit(id)
