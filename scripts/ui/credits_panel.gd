class_name CreditsPanel
extends ModalPanel
## Main menu > Credits (D-032, layout D-041 / D-042 / D-043): a wide card with two stacked photos on the left and,
## on the right, a top row of the game logo ("made with" under it) beside the course lines, then the
## team ("Kelompok": NRP and name, D-038), then the asset credits in small type inside a scroll box
## that takes the rest of the height (not the main attention). No buttons (D-042): up / down (arrows,
## D-pad) or the wheel scroll, Esc / B / Enter / A or a click outside the card close it.
## Texts: data/house.json "credits".

var lines: Array[Control] = []
var team_rows: Array[Control] = []
var photo_frames: Array[PanelContainer] = []
var _anims: Array[Dictionary] = []  ## animated photos: atlas, frames, cols, cell, fps, t (D-057)
var asset_scroll: ScrollContainer
var cfg: Dictionary = {}


func _init() -> void:
	cfg = HouseConfig.section("credits")
	card_min_width = float(cfg.get("card_width_px", 1000))


func _hints() -> Array:
	return [["nav", "scroll"], ["back", "close"]]


func _build() -> void:
	title_stamp.visible = false  # the game logo is the header
	footer.visible = false  # no buttons: the keys and a click outside close it
	backdrop.gui_input.connect(_on_backdrop_input)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	content.add_child(row)
	row.add_child(_build_photos())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	_build_header(right)
	right.add_child(UiKit.divider())
	_build_team(right)
	right.add_child(UiKit.divider())
	_build_assets(right)


## Two photo frames stacked (D-043), one per entry of cfg "photos" (top first): a path, or (D-057)
## {"path", "frames", "columns", "fps"} for an animated photo stored as a frame sheet (a GIF split into
## a grid, played in a loop). Each frame is photo_width_px wide and as tall as its photo's aspect, so
## nothing is cropped; a drawn placeholder stands in while a file is missing.
func _build_photos() -> Control:
	var col := VBoxContainer.new()
	col.name = "Photos"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	for e in (cfg.get("photos", ["", ""]) as Array):
		var spec: Dictionary = e if e is Dictionary else {"path": str(e)}
		var f := _photo_frame(spec)
		f.name = "Photo%d" % (photo_frames.size() + 1)
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(f)
		photo_frames.append(f)
	return col


func _photo_frame(spec: Dictionary) -> PanelContainer:
	var w: float = float(cfg.get("photo_width_px", 250))
	var frame := PanelContainer.new()
	var border: float = float(cfg.get("photo_border_px", 6))  # thin paper rim round the photo (D-057)
	frame.add_theme_stylebox_override("panel", UiKit.box(UiKit.WELL, UiKit.R_BUTTON, UiKit.INK_BUTTON, UiKit.SHADOW_BUTTON, Vector2(border, border)))
	var path: String = str(spec.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		var ph := make_label(str(cfg.get("photo_placeholder", "Photo")), 16, UiKit.MUTED)
		ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ph.custom_minimum_size = Vector2(w, w * 0.75)
		frame.add_child(ph)
		return frame
	var sheet := load(path) as Texture2D
	var frames: int = maxi(1, int(spec.get("frames", 1)))
	var cols: int = maxi(1, int(spec.get("columns", frames)))
	var rows: int = int(ceil(float(frames) / float(cols)))
	var cell := Vector2(sheet.get_width() / float(cols), sheet.get_height() / float(rows))
	var tex := TextureRect.new()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.custom_minimum_size = Vector2(w, w * cell.y / cell.x)
	if frames == 1:
		tex.texture = sheet
	else:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(Vector2.ZERO, cell)
		tex.texture = atlas
		_anims.append({"atlas": atlas, "frames": frames, "cols": cols, "cell": cell, "fps": float(spec.get("fps", 12.0)), "t": 0.0})
	frame.add_child(tex)
	return frame


## Animated photos (D-057): step every frame sheet while the card is open.
func _process(delta: float) -> void:
	if not visible:
		return
	for a in _anims:
		a["t"] = float(a["t"]) + delta
		var i: int = int(float(a["t"]) * float(a["fps"])) % int(a["frames"])
		var cols: int = a["cols"]
		var cell: Vector2 = a["cell"]
		(a["atlas"] as AtlasTexture).region = Rect2(Vector2(float(i % cols) * cell.x, float(i / cols) * cell.y), cell)


## Top row: the game logo with a small "made with" line under it, the course lines beside it.
func _build_header(parent: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	parent.add_child(top)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 2)
	top.add_child(brand)
	var words: Array = HouseConfig.section("main_menu").get("logo_words", ["Baby", "First", "Step"]) as Array
	var logo := GameLogo.new(words, int(cfg.get("logo_px", 28)))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	brand.add_child(logo)
	brand.add_child(_centered(make_label(str(cfg.get("made_with", "")), 13, UiKit.MUTED)))
	var course := VBoxContainer.new()
	course.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	course.alignment = BoxContainer.ALIGNMENT_CENTER
	course.add_theme_constant_override("separation", 2)
	top.add_child(course)
	_build_course(course)


## Course / department / lecturer, centred; the first line in the display font.
func _build_course(parent: VBoxContainer) -> void:
	var lines_cfg: Array = cfg.get("course", []) as Array
	for i in lines_cfg.size():
		var l: Label = UiKit.display_label(str(lines_cfg[i]), 20) if i == 0 else make_label(str(lines_cfg[i]), 16)
		parent.add_child(_centered(l))


## "Kelompok" sticker, then one row per member: NRP (muted) and name.
func _build_team(parent: VBoxContainer) -> void:
	var team: Array = cfg.get("team", []) as Array
	if team.is_empty():
		return
	var head := Stamp.new(str(cfg.get("team_title", "Kelompok")), 20, UiKit.MINT, -2.0)
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 2)
	parent.add_child(grid)
	for m in team:
		if not m is Dictionary:
			continue
		var nrp := UiKit.display_label(str((m as Dictionary).get("nrp", "")), 18, UiKit.MUTED)
		nrp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(nrp)
		var name_l := UiKit.display_label(str((m as Dictionary).get("name", "")), 22)
		grid.add_child(name_l)
		team_rows.append(name_l)


## Who made which asset, small, in a scroll box; "thank you" closes the list.
func _build_assets(parent: VBoxContainer) -> void:
	parent.add_child(_centered(make_label(str(cfg.get("assets_title", "Assets")), 13, UiKit.MUTED)))
	asset_scroll = ScrollContainer.new()
	asset_scroll.name = "AssetScroll"
	asset_scroll.custom_minimum_size.y = float(cfg.get("assets_height_px", 96))
	asset_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL  # takes what the photo leaves free
	asset_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	asset_scroll.focus_mode = Control.FOCUS_NONE
	parent.add_child(asset_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	asset_scroll.add_child(list)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 0)
	list.add_child(grid)
	for e in (cfg.get("lines", []) as Array):
		if not e is Dictionary:
			continue
		var role := make_label(str((e as Dictionary).get("role", "")), 12, UiKit.MUTED)
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(role)
		var t := make_label(str((e as Dictionary).get("text", "")), 12)
		grid.add_child(t)
		lines.append(t)
	list.add_child(_centered(UiKit.display_label(str(cfg.get("thanks", "Thank you for playing!")), 16)))


func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _on_open() -> void:
	if asset_scroll != null:
		asset_scroll.scroll_vertical = 0
	# No button here: the menu button that opened the card must not keep the focus (Enter would press it again).
	if is_inside_tree():
		get_viewport().gui_release_focus()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		close()


## Enter / A close too (there is nothing to select); left / right have nothing to move to.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		close()
		return
	if event.is_action("ui_left") or event.is_action("ui_right"):
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


## Up / down scroll the asset list: Close is the only button, so they have nothing else to do.
func _input(event: InputEvent) -> void:
	if not visible or asset_scroll == null:
		return
	var dir: int = 0
	if event.is_action_pressed("ui_down", true):
		dir = 1
	elif event.is_action_pressed("ui_up", true):
		dir = -1
	if dir != 0:
		asset_scroll.scroll_vertical += dir * int(cfg.get("scroll_step_px", 24))
		get_viewport().set_input_as_handled()
