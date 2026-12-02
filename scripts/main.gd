class_name MainController
extends Node
## Top-level game coordinator switching between the Title, House and Results screens.
## Adopts any pre-instanced TitleScreen inside ScreenHost so main.tscn renders immediately in the editor.

const HOUSE_SCENE := preload("res://scenes/house/house.tscn")
const TITLE_SCENE := preload("res://scenes/title.tscn")
const RESULTS_SCENE := preload("res://scenes/results.tscn")

@onready var screen_host: Node = $ScreenHost
@onready var pause_menu: PauseMenu = $PauseMenu

var _current_screen: Node = null
var _world: Node = null
## Achievement toasts (D-031) live above every screen, so they also show over the title and results.
var toast: AchievementToast = null


func _ready() -> void:
	HouseConfig.bind_input()
	toast = AchievementToast.new()
	toast.name = "AchievementToast"
	add_child(toast)
	EventBus.goal_reached.connect(_on_goal_reached)
	EventBus.title_requested.connect(show_title)
	EventBus.restart_requested.connect(start_game)

	if screen_host.get_child_count() > 0:
		_current_screen = screen_host.get_child(0)
		pause_menu.visible = false
	else:
		show_title()


func show_title() -> void:
	GameState.stop_run()
	_clear_screen()
	pause_menu.visible = false
	var title := TITLE_SCENE.instantiate() as TitleScreen
	screen_host.add_child(title)
	_current_screen = title
	_world = null


func start_game() -> void:
	_clear_screen()
	GameState.start_new_run()
	_world = HOUSE_SCENE.instantiate()
	screen_host.add_child(_world)
	_current_screen = _world


func _on_goal_reached() -> void:
	var stars: int = GameState.current_stars()
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	_clear_screen()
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
