class_name TutorialPopup
extends ModalPanel
## How to Play (D-032): four slides from data/house.json "tutorial.slides", each an animated drawn
## diagram (TutorialArt) and a short text whose {limb_lh}-style tokens become the current device's
## button names. Prev / Next (the last one says "Let's go!") / Close; mouse, keyboard or gamepad
## (D-pad / stick moves the focus, A presses, B / Esc closes). Opened from the main menu, the pause
## menu, and by itself before the first run. Closing at any page emits `closed`.

var art: TutorialArt
var body: Label
var dots: Control
var prev_btn: Button
var next_btn: Button
var close_btn: Button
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
	dots = Control.new()
	dots.custom_minimum_size = Vector2(0, 16)
	dots.draw.connect(_draw_dots)
	content.add_child(dots)
	prev_btn = make_button("< Prev", 170)
	prev_btn.pressed.connect(prev_page)
	next_btn = make_button("Next >", 170, true)
	next_btn.pressed.connect(next_page)
	close_btn = make_button("Close", 170)
	close_btn.pressed.connect(close)
	footer.add_child(prev_btn)
	footer.add_child(next_btn)
	footer.add_child(close_btn)
	first_focus = next_btn
	InputDevice.device_changed.connect(func(_g: bool) -> void:
		if visible:
			show_page(page)
	)


func _hints() -> Array:
	return [["page", "flip"], ["nav", "move"], ["accept", "select"], ["back", "close"]]


func _on_open() -> void:
	show_page(0)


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
	next_btn.text = "Let's go!" if page >= slides.size() - 1 else "Next >"
	dots.queue_redraw()


func next_page() -> void:
	if page >= slides.size() - 1:
		close()
		return
	show_page(page + 1)
	UiFocus.grab_later(next_btn)


func prev_page() -> void:
	if page == 0:
		return
	show_page(page - 1)
	if prev_btn.disabled:
		UiFocus.grab_later(next_btn)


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


## Shoulder buttons / page keys also flip slides (D-pad left / right only move the focus).
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_page_down"):
		get_viewport().set_input_as_handled()
		next_page()
		return
	if event.is_action_pressed("ui_page_up"):
		get_viewport().set_input_as_handled()
		prev_page()
		return
	super._unhandled_input(event)
