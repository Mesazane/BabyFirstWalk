class_name DebugOverlay
extends CanvasLayer
## Dev-only debug overlay (MECHANIC_CORE_LOOP §5). Active only when OS.is_debug_build().

@onready var panel: PanelContainer = $Panel
@onready var info_label: Label = $Panel/InfoLabel

var _baby_ref: Baby = null
var _world_ref: WorldBuilder = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false
	if not OS.is_debug_build():
		set_process(false)
		set_process_unhandled_key_input(false)


func bind(world_node: WorldBuilder, baby_node: Baby) -> void:
	_world_ref = world_node
	_baby_ref = baby_node


func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or event.is_echo() or not event.pressed:
		return
	if not GameState.run_active:
		return
	match event.keycode:
		KEY_F1:
			panel.visible = not panel.visible
		KEY_F2:
			GameState.energy_model.restore(25.0)
			EventBus.energy_changed.emit(GameState.energy_model.value, GameState.energy_model.max_value)
		KEY_F3:
			if _world_ref != null:
				_world_ref.debug_teleport_next_room()
		KEY_F4:
			GameState.set_assist_enabled(not GameState.assist_enabled)
		KEY_F5:
			Config.reload()


func _process(_delta: float) -> void:
	if not panel.visible or _baby_ref == null:
		return
	var r_id: String = str(Config.room_at_world_x(_baby_ref.world_x)["id"])
	info_label.text = (
		"stage: %s | state: %s | row: %d | lateral_y: %.1f (vel %.0f)\n"
		+ "roll: %.3f | pitch: %.3f (target %.2f) | momentum: %.0f px/s | cause: %s\n"
		+ "combo: %d | last_grade: %s | last_dt: %.3fs\n"
		+ "energy: %.1f | world_x: %.1f | room: %s\n"
		+ "fps: %d | assist: %s (F1 hide | F2 +25E | F3 next room | F4 assist | F5 reload)"
	) % [
		String(_baby_ref.stage),
		_baby_ref.get_state_name(),
		_baby_ref.current_lane,
		_baby_ref.lateral.y,
		_baby_ref.lateral.vel,
		_baby_ref.wobble_model.wobble,
		_baby_ref.wobble_model.pitch,
		_baby_ref.wobble_model.lean_target(Config.stage(String(_baby_ref.stage))),
		_baby_ref.wobble_model.momentum,
		_baby_ref.wobble_model.last_cause,
		_baby_ref.combo,
		String(_baby_ref.last_grade),
		_baby_ref.last_dt,
		GameState.energy_model.value,
		_baby_ref.world_x,
		r_id,
		Engine.get_frames_per_second(),
		"ON" if GameState.assist_enabled else "OFF",
	]
	if _world_ref != null and _world_ref.view_3d != null:
		info_label.text += "\n" + _world_ref.view_3d.debug_line()
