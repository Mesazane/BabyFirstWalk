class_name TutorialPopup
extends ModalPanel
## How to Play (D-032, controls D-040): four slides from data/house.json "tutorial.slides", each an
## animated drawn diagram (TutorialArt) and a short text whose {limb_lh}-style tokens become the
## current device's button names. No focusable buttons: left / right (arrows, D-pad, stick, LB / RB,
## PgUp / PgDn) flip, Enter / A goes to the next slide ("Let's go!" on the last one closes),
## Esc / B closes. The mouse gets two arrow buttons beside the page dots and can click the dim
## backdrop to close. Opened from the main menu, the pause menu, and by itself before the first
## run. Closing at any page emits `closed`.

const ARROW_SIZE := Vector2(64, 48)
const GO_WIDTH := 170.0

var art: TutorialArt
var body: Label
var dots: Control
var prev_btn: Button
var next_btn: Button
var page: int = 0
var slides: Array = []


func _init() -> void:
	layer = 25  # above the pause menu (20) and the achievement toast (20)
	card_min_width = 780.0


func _build() -> void:
	for s in (HouseConfig.section("tutorial").get("slides", []) as Array):
		if s is Dictionary:
			slides.append(s)
	title_label.add_theme_font_size_override("font_size", 30)
	art = TutorialArt.new()
	art.custom_minimum_size = Vector2(728, 280)
	content.add_child(art)
	body = make_label("", 19)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(728, 92)  # three lines: the card keeps its size between slides
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(body)
	prev_btn = _arrow_button(-1)
	prev_btn.pressed.connect(prev_page)
	next_btn = _arrow_button(1)
	next_btn.theme_type_variation = UiKit.PRIMARY
	next_btn.pressed.connect(next_page)
	dots = Control.new()
	dots.custom_minimum_size = Vector2(160, 16)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dots.draw.connect(_draw_dots)
	footer.add_child(prev_btn)
	footer.add_child(dots)
	footer.add_child(next_btn)
	first_focus = null  # nothing to focus: the keys drive the slides directly
	backdrop.gui_input.connect(_on_backdrop_input)
	InputDevice.device_changed.connect(func(_g: bool) -> void:
		if visible:
			show_page(page)
	)


func _hints() -> Array:
	return [["flip", "flip"], ["accept", "next"], ["back", "close"]]


## A mouse-only arrow button (no focus, so a disabled one can never hold it).
func _arrow_button(dir: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = ARROW_SIZE
	b.focus_mode = Control.FOCUS_NONE
	var arrow := Control.new()
	arrow.name = "Arrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow.draw.connect(func() -> void:
		var c: Vector2 = arrow.size * 0.5 + Vector2(0, 1)
		var s: float = 11.0
		var col: Color = Color(UiKit.INK, 0.35) if b.disabled else UiKit.INK
		arrow.draw_colored_polygon(PackedVector2Array([
			c + Vector2(s * dir, 0), c + Vector2(-s * 0.7 * dir, -s), c + Vector2(-s * 0.7 * dir, s)]), col)
	)
	b.add_child(arrow)
	return b


func _on_open() -> void:
	show_page(0)
	# The button that opened the slides must not keep the focus: Enter / A would press it again.
	if is_inside_tree():
		get_viewport().gui_release_focus()


func page_count() -> int:
	return slides.size()


func show_page(i: int) -> void:
	page = clampi(i, 0, maxi(0, slides.size() - 1))
	var s: Dictionary = slides[page] if not slides.is_empty() else {}
	var labels: Dictionary = InputDevice.labels()
	title_label.text = str(s.get("title", "How to Play"))
	body.text = str(s.get("text", "")).format(labels)
	art.labels = labels
	art.set_kind(str(s.get("art", "crawl")))
	prev_btn.disabled = page == 0
	var last: bool = page >= slides.size() - 1
	next_btn.text = "Let's go!" if last else ""
	next_btn.custom_minimum_size = Vector2(GO_WIDTH, ARROW_SIZE.y) if last else ARROW_SIZE
	next_btn.get_node("Arrow").visible = not last
	for b: Button in [prev_btn, next_btn]:
		b.get_node("Arrow").queue_redraw()
	dots.queue_redraw()


func next_page() -> void:
	if page >= slides.size() - 1:
		close()
		return
	show_page(page + 1)


func prev_page() -> void:
	if page == 0:
		return
	show_page(page - 1)


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		close()


func _draw_dots() -> void:
	var n: int = slides.size()
	var gap: float = 22.0
	var x0: float = dots.size.x * 0.5 - gap * (n - 1) * 0.5
	for k in range(n):
		var c := Vector2(x0 + gap * k, dots.size.y * 0.5)
		if k == page:
			dots.draw_circle(c, 7.0, UiKit.MINT)
			dots.draw_arc(c, 7.0, 0.0, TAU, 20, BROWN, 2.5, true)
		else:
			dots.draw_circle(c, 5.0, Color(BROWN, 0.3))


## Left / right and the page keys flip, accept = next (closes on the last slide), cancel = close.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		next_page()
		return
	if event.is_action_pressed("ui_page_down") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		if page < slides.size() - 1:
			show_page(page + 1)  # flipping never closes; only Enter / A / Let's go! do
		return
	if event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		prev_page()
		return
	if event.is_action("ui_up") or event.is_action("ui_down"):
		get_viewport().set_input_as_handled()  # nothing to move to; keep the menu behind still
		return
	super._unhandled_input(event)
