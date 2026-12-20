class_name ResultsScreen
extends Control
## Polaroid-style results card showing run stats and stars. The stars are drawn as polygons:
## the default font has no star glyphs and the web build has no system font fallback.
## Look (D-034): the polaroid is a tilted paper sticker with an ink outline and hard shadow, Play Again
## is the mint main action, and key hints sit under the buttons.

const STAR_GOLD := Color("#F5C84C")
const STAR_EMPTY := Color("#E8D9C0")
const STAR_OUTLINE := Color("#4A3428")
const STAR_RADIUS := 24.0
const STAR_GAP := 64.0

@onready var stars_label: Label = $PolaroidCard/VBox/StarsLabel
@onready var reaction_label: Label = $PolaroidCard/VBox/ReactionLabel
@onready var stats_label: Label = $PolaroidCard/VBox/StatsLabel
@onready var play_again_btn: Button = $PolaroidCard/VBox/Buttons/PlayAgainButton
@onready var title_btn: Button = $PolaroidCard/VBox/Buttons/TitleButton

var _stars: int = 0
var hint_bar: HintBar


func _ready() -> void:
	_restyle()
	stars_label.text = ""
	stars_label.custom_minimum_size.y = STAR_RADIUS * 2.0 + 8.0
	stars_label.draw.connect(_draw_stars)
	play_again_btn.pressed.connect(func() -> void:
		EventBus.restart_requested.emit()
	)
	title_btn.pressed.connect(func() -> void:
		EventBus.title_requested.emit()
	)
	UiFocus.grab_later(play_again_btn)


func _restyle() -> void:
	var card := $PolaroidCard as PanelContainer
	var sb := UiKit.box(Color("#FFFDF8"), 10, 5, Vector2(7, 8), Vector2(30, 24))
	card.add_theme_stylebox_override("panel", sb)
	card.pivot_offset = card.size * 0.5
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	card.rotation = deg_to_rad(-1.2)
	for path in ["PolaroidCard/VBox/PhotoFrame/PhotoCaption", "PolaroidCard/VBox/ReactionLabel"]:
		(get_node(path) as Label).add_theme_font_override("font", UiKit.display_font())
	play_again_btn.theme_type_variation = UiKit.PRIMARY
	var vbox := $PolaroidCard/VBox as VBoxContainer
	hint_bar = HintBar.new([["accept", "select"], ["nav", "move"], ["back", "title"]], 16, 26.0)
	vbox.add_child(hint_bar)


## B / Esc (ui_cancel) goes back to the title (D-029).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		EventBus.title_requested.emit()


func populate(stars: int) -> void:
	_stars = stars
	stars_label.queue_redraw()

	match stars:
		3:
			reaction_label.text = "\"You ran all the way! Superstar Bean!\""
		2:
			reaction_label.text = "\"Look at those big brave steps!\""
		_:
			reaction_label.text = "\"You made it to my arms!\""

	var t_val: float = GameState.elapsed_time_sec
	var mins: int = int(t_val) / 60
	var secs: float = fmod(t_val, 60.0)
	stats_label.text = "Time %d:%04.1f  ·  Falls %d  ·  Bonks %d  ·  Golden treasures %d/%d" % [
		mins,
		secs,
		GameState.falls,
		GameState.bonks,
		GameState.treasures,
		HouseLevel.golden_keys(HouseConfig.section("golden_items")).size(),
	]


func _draw_stars() -> void:
	var mid: Vector2 = stars_label.size * 0.5
	for i in range(3):
		var c: Vector2 = mid + Vector2((i - 1) * STAR_GAP, 0.0)
		var pts := PackedVector2Array()
		for k in range(10):
			var r: float = STAR_RADIUS if k % 2 == 0 else STAR_RADIUS * 0.45
			var a: float = -PI * 0.5 + PI * float(k) / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		var shadow := PackedVector2Array()
		for p in pts:
			shadow.append(p + UiKit.SHADOW_SMALL)
		stars_label.draw_colored_polygon(shadow, STAR_OUTLINE)  # hard sticker shadow (D-034)
		stars_label.draw_colored_polygon(pts, STAR_GOLD if i < _stars else STAR_EMPTY)
		pts.append(pts[0])
		stars_label.draw_polyline(pts, STAR_OUTLINE, 3.0, true)
