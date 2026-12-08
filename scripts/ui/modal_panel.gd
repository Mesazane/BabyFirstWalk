class_name ModalPanel
extends CanvasLayer
## Base for the menu modals (D-032, look D-034): dim cocoa backdrop, a paper card with an ink outline
## and hard shadow, a tilted sticker title, a content box, a footer row and a key-hint bar under it.
## open() shows it and focuses `first_focus`; B / Esc (ui_cancel) or close() hides it and emits
## `closed`, so the opener can take focus back. Runs while the game is paused.
## Subclasses build their content in _build() and refresh it in _on_open().

signal closed

const BROWN := UiKit.INK
const CREAM := UiKit.PAPER

var backdrop: ColorRect
var title_stamp: Stamp
var title_label: Label
var content: VBoxContainer
var footer: HBoxContainer
var hint_bar: HintBar
var card: PanelContainer
var first_focus: Control = null
var card_min_width: float = 520.0


func _ready() -> void:
	if layer == 1:
		layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	backdrop = ColorRect.new()
	backdrop.color = UiKit.BACKDROP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	card = PanelContainer.new()
	card.custom_minimum_size.x = card_min_width
	card.add_theme_stylebox_override("panel", UiKit.panel_box())
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	title_stamp = Stamp.new("", 32, UiKit.PAPER, -2.0)
	title_stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_label = title_stamp.label
	title_label.resized.connect(title_stamp._fit)
	v.add_child(title_stamp)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	v.add_child(content)
	v.add_child(UiKit.divider())
	footer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 16)
	v.add_child(footer)
	hint_bar = HintBar.new(_hints(), 16, 26.0)
	v.add_child(hint_bar)
	_build()
	visible = false


## Override: fill `content` / `footer`, set `first_focus`.
func _build() -> void:
	pass


## Override: the key hints under the footer. A card with only a Close button shows just
## SINGLE_BUTTON_HINTS: move has nothing to move to and select = close (D-039).
const SINGLE_BUTTON_HINTS: Array = [["back", "close"]]


func _hints() -> Array:
	return [["nav", "move"], ["accept", "select"], ["back", "close"]]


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
	return UiKit.label(text, px, col)


## `primary` = the main action of the card (mint).
func make_button(text: String, min_w: float = 180.0, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 48)
	if primary:
		b.theme_type_variation = UiKit.PRIMARY
	return b


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
