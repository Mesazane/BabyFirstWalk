class_name TitleScreen
extends Control
## Cozy title screen with a live 3D Bean preview (D-020), "Click to start" audio unlock,
## Assist Mode toggle, Touch Controls selector, and visual controls cards (ART_AND_UI §7).

const PREVIEW_CAM_POS := Vector3(0.6, 0.85, 1.9)
const PREVIEW_LOOK_AT := Vector3(0.1, 0.22, 0.0)
const PREVIEW_STEP_SEC := 0.55

@onready var play_btn: Button = $CenterBox/ButtonsRow/PlayButton
@onready var assist_check: CheckButton = $CenterBox/OptionsRow/AssistToggle
@onready var touch_btn: Button = $CenterBox/OptionsRow/TouchModeButton
@onready var best_time_label: Label = $CenterBox/BestTimeLabel
@onready var bean_preview: LimbRig = $BeanPreview/Rig
@onready var bean_3d: Baby3D = $BeanPreview/Viewport/Baby3D
@onready var bean_cam: Camera3D = $BeanPreview/Viewport/Camera3D

var _t: float = 0.0


func _ready() -> void:
	play_btn.pressed.connect(func() -> void:
		AudioDirector.start_music()
		AudioDirector.play(&"milk")
		EventBus.restart_requested.emit()
	)
	assist_check.button_pressed = GameState.assist_enabled
	assist_check.toggled.connect(func(on: bool) -> void:
		GameState.set_assist_enabled(on)
	)
	touch_btn.pressed.connect(_cycle_touch_mode)
	_refresh_labels()
	bean_preview.set_stage(&"crawl")
	bean_3d.bind_preview(bean_preview, Config.view_3d().get("baby", {}))
	bean_cam.look_at_from_position(PREVIEW_CAM_POS, PREVIEW_LOOK_AT, Vector3.UP)


func _cycle_touch_mode() -> void:
	var nxt: int = (GameState.touch_controls_mode + 1) % 3
	GameState.set_touch_controls_mode(nxt)
	_refresh_labels()


func refresh() -> void:
	assist_check.button_pressed = GameState.assist_enabled
	_refresh_labels()


func _refresh_labels() -> void:
	var mode_names: Array[String] = ["Auto", "On", "Off"]
	touch_btn.text = "Touch Controls: %s" % mode_names[GameState.touch_controls_mode]
	if GameState.best_time_sec > 0.0:
		best_time_label.text = "Best Time: %.1f s" % GameState.best_time_sec
	else:
		best_time_label.text = "Reach Mama & Papa before naptime!"


func _process(delta: float) -> void:
	_t += delta
	if fmod(_t, PREVIEW_STEP_SEC) < delta:
		var side: int = -1 if int(_t / PREVIEW_STEP_SEC) % 2 == 0 else 1
		bean_preview.animate_step(side, &"perfect", 3)
