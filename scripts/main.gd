class_name MainController
extends Node
## Top-level game coordinator switching between Title, World, and Results screens.
## Adopts any pre-instanced TitleScreen inside ScreenHost so main.tscn renders immediately in Editor.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")
const TITLE_SCENE := preload("res://scenes/title.tscn")
const RESULTS_SCENE := preload("res://scenes/results.tscn")

@onready var screen_host: Node = $ScreenHost
@onready var hud: HudOverlay = $HudOverlay
@onready var touch_controls: TouchControlsOverlay = $TouchControls
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var debug_overlay: DebugOverlay = $DebugOverlay

var _current_screen: Node = null
var _world: WorldBuilder = null


func _ready() -> void:
	_apply_cozy_theme()
	EventBus.goal_reached.connect(_on_goal_reached)
	EventBus.title_requested.connect(show_title)
	EventBus.restart_requested.connect(start_game)

	if screen_host.get_child_count() > 0:
		_current_screen = screen_host.get_child(0)
		hud.visible = false
		touch_controls.visible = false
		pause_menu.visible = false
	else:
		show_title()


func _apply_cozy_theme() -> void:
	var th := Theme.new()
	var brown := Color("#4A3428")
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#8FD6C2")
	normal.border_color = brown
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#A5E4D2")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#71BEA9")

	var check_sb := StyleBoxFlat.new()
	check_sb.bg_color = Color("#FFF4E0")
	check_sb.border_color = brown
	check_sb.set_border_width_all(2)
	check_sb.set_corner_radius_all(10)
	check_sb.content_margin_left = 12
	check_sb.content_margin_right = 12
	check_sb.content_margin_top = 6
	check_sb.content_margin_bottom = 6
	for cls in ["Button"]:
		th.set_stylebox("normal", cls, normal)
		th.set_stylebox("hover", cls, hover)
		th.set_stylebox("pressed", cls, pressed)
		th.set_stylebox("focus", cls, hover)
		th.set_color("font_color", cls, brown)
		th.set_color("font_hover_color", cls, brown)
		th.set_color("font_pressed_color", cls, brown)
		th.set_color("font_focus_color", cls, brown)
	for st_name in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		th.set_stylebox(st_name, "CheckButton", check_sb)
	th.set_color("font_color", "CheckButton", brown)
	th.set_color("font_hover_color", "CheckButton", brown)
	th.set_color("font_pressed_color", "CheckButton", brown)
	th.set_color("font_hover_pressed_color", "CheckButton", brown)
	get_tree().root.theme = th


func show_title() -> void:
	GameState.stop_run()
	_clear_screen()
	hud.visible = false
	touch_controls.visible = false
	pause_menu.visible = false
	var title := TITLE_SCENE.instantiate() as TitleScreen
	screen_host.add_child(title)
	_current_screen = title
	_world = null


func start_game() -> void:
	_clear_screen()
	GameState.start_new_run()
	_world = WORLD_SCENE.instantiate() as WorldBuilder
	screen_host.add_child(_world)
	_current_screen = _world
	hud.visible = true
	hud.set_baby(_world.baby)
	hud.reset_hud()
	touch_controls.set_baby(_world.baby)
	touch_controls.refresh_visibility()
	debug_overlay.bind(_world, _world.baby)


func _on_goal_reached() -> void:
	var stars: int = GameState.compute_stars(
		GameState.retries,
		GameState.falls,
		GameState.bonks,
		GameState.elapsed_time_sec,
		Config.scoring()
	)
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	_clear_screen()
	hud.visible = false
	touch_controls.visible = false
	var res := RESULTS_SCENE.instantiate() as ResultsScreen
	screen_host.add_child(res)
	res.populate(stars)
	_current_screen = res
	_world = null


func _clear_screen() -> void:
	if _current_screen != null and is_instance_valid(_current_screen):
		if _current_screen.get_parent() == screen_host:
			screen_host.remove_child(_current_screen)
		_current_screen.queue_free()
		_current_screen = null
