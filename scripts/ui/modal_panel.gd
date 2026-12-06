class_name ModalPanel
extends CanvasLayer
## Base for the menu modals (D-032): dim backdrop, a cream card with a title, a content box and a
## footer row. open() shows it and focuses `first_focus`; B / Esc (ui_cancel) or close() hides it and
## emits `closed`, so the opener can take focus back. Runs while the game is paused.
## Subclasses build their content in _build() and refresh it in _on_open().

signal closed

const BROWN := Color("#4A3428")
const CREAM := Color("#FFF4E0")

var title_label: Label
var content: VBoxContainer
var footer: HBoxContainer
var card: PanelContainer
var first_focus: Control = null
var card_min_width: float = 520.0


func _ready() -> void:
	if layer == 1:
		layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.17, 0.12, 0.14, 0.55)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	card = PanelContainer.new()
	card.custom_minimum_size.x = card_min_width
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CREAM, 0.98)
	sb.border_color = BROWN
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	title_label = make_label("", 34)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_label)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	v.add_child(content)
	footer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 14)
	v.add_child(footer)
	_build()
	visible = false


## Override: fill `content` / `footer`, set `first_focus`.
func _build() -> void:
	pass


## Override: refresh before showing.
func _on_open() -> void:
	pass


func open() -> void:
	_on_open()
	visible = true
	if first_focus != null:
		UiFocus.grab_later(first_focus)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func make_label(text: String, px: int, col: Color = BROWN) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


func make_button(text: String, min_w: float = 180.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 0)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
