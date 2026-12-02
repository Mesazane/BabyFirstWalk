class_name TitleScreen
extends Control
## Cozy title screen: "Click to start" (also unlocks web audio), best time, controls card and a live
## 3D Bean crawling with the real CrawlSim + BabyAvatar (diagonal gait loop, no collision).

const CAM_OFFSET := Vector3(0.7, 0.8, 1.45)
const LOOK_OFFSET := Vector3(0.05, 0.14, 0.0)
const GAIT_PAIRS: Array = [[true, false, false, true], [false, true, true, false]]  # LH+RK, RH+LK
const GAIT_LIFT_SEC := 0.24
const GAIT_REST_SEC := 0.12
const LOOP_DIST_M := 1.2

@onready var play_btn: Button = $CenterBox/ButtonsRow/PlayButton
@onready var best_time_label: Label = $CenterBox/BestTimeLabel
@onready var viewport: SubViewport = $BeanPreview/Viewport
@onready var bean_cam: Camera3D = $BeanPreview/Viewport/Camera3D

var _crawl := CrawlSim.new()
var _avatar: BabyAvatar
var _t: float = 0.0


func _ready() -> void:
	play_btn.pressed.connect(func() -> void:
		AudioDirector.start_music()
		AudioDirector.play(&"milk")
		EventBus.restart_requested.emit()
	)
	refresh()
	var d: Dictionary = HouseConfig.data()
	_crawl.setup(d.get("crawl", {}), null, Vector2.ZERO, 0.0)
	_avatar = BabyAvatar.new()
	viewport.add_child(_avatar)
	_avatar.setup(d.get("avatar", {}), d.get("crawl", {}), d.get("run", {}))
	_place_camera()


func refresh() -> void:
	if GameState.best_time_sec > 0.0:
		best_time_label.text = "Best Time: %.1f s" % GameState.best_time_sec
	else:
		best_time_label.text = "Reach Mama before naptime!"


func _process(delta: float) -> void:
	_t += delta
	var cycle: float = GAIT_LIFT_SEC + GAIT_REST_SEC
	var k: int = int(_t / cycle)
	var lifting: bool = fmod(_t, cycle) < GAIT_LIFT_SEC
	var lifts: Array = GAIT_PAIRS[k % 2] if lifting else [false, false, false, false]
	_crawl.step(delta, lifts, _crawl.pos + _crawl.forward())
	_crawl.events.clear()
	if _crawl.pos.length() > LOOP_DIST_M:
		_crawl.reset_pose(Vector2.ZERO, 0.0)
	_avatar.show_crawl(_crawl, delta)
	_place_camera()


func _place_camera() -> void:
	var at := Vector3(_crawl.pos.x, 0.0, _crawl.pos.y)
	bean_cam.look_at_from_position(at + CAM_OFFSET, at + LOOK_OFFSET, Vector3.UP)
