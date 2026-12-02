class_name AchievementToast
extends CanvasLayer
## "Achievement unlocked" toast (D-031): slides in from the right edge under the HUD's treasures panel,
## holds, slides out; several unlocks queue up. Runs while paused. Badge drawn by AchievementIcon.
## Numbers: data/house.json "achievement_toast".

const SIZE := Vector2(360, 84)
const BROWN := Color("#4A3428")
const CREAM := Color("#FFF4E0")

var _card: PanelContainer
var _icon: AchievementIcon
var _title: Label
var _queue: Array[String] = []
var _tw: Tween = null
var current_id: String = ""


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = SIZE
	_card.size = SIZE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CREAM, 0.97)
	sb.border_color = BROWN
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 6
	_card.add_theme_stylebox_override("panel", sb)
	add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(row)
	_icon = AchievementIcon.new("sparkle", true, 60.0)
	row.add_child(_icon)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	col.add_child(_label("Achievement unlocked!", 15, Color("#C8961E")))
	_title = _label("", 22, BROWN)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = SIZE.x - 110
	col.add_child(_title)
	_card.visible = false
	EventBus.achievement_unlocked.connect(show_achievement)


func _label(text: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func cfg() -> Dictionary:
	return HouseConfig.section("achievement_toast")


func show_achievement(id: String) -> void:
	_queue.append(id)
	if current_id == "":
		_next()


func is_showing() -> bool:
	return current_id != ""


func title_text() -> String:
	return _title.text


func queued() -> int:
	return _queue.size()


func _next() -> void:
	if _queue.is_empty():
		current_id = ""
		_card.visible = false
		return
	current_id = _queue.pop_front()
	var def: Dictionary = GameState.achievement_def(current_id)
	_title.text = str(def.get("title", current_id))
	_icon.kind = str(def.get("icon", "sparkle"))
	_icon.queue_redraw()
	var vp: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var top: float = float(cfg().get("top_px", 128))
	var shown_x: float = vp.x - SIZE.x - 18.0
	_card.position = Vector2(vp.x + 10.0, top)
	_card.visible = true
	AudioDirector.play(&"event_complete", 1.35, -4.0)
	var slide: float = float(cfg().get("slide_sec", 0.35))
	if _tw != null:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_card, "position:x", shown_x, slide).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_interval(float(cfg().get("hold_sec", 2.8)))
	_tw.tween_property(_card, "position:x", vp.x + 10.0, slide).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tw.tween_callback(_next)
