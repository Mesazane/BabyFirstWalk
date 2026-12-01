extends Node
## Global signal bus decoupling gameplay, world, audio, and UI systems.
## Signals use past tense per project naming conventions.

# Core spec signals (MECHANIC_CORE_LOOP.md §2)
signal step_taken(side: int, grade: StringName, combo: int)
signal wobble_changed(value: float)
signal fell(stage: StringName, world_x: float, cause: String)
signal bonked(hazard_type: StringName)
signal energy_changed(value: float, max_value: float)
signal stage_changed(stage: StringName)
signal lane_changed(lane: int)
signal milk_collected(count: int)
signal checkpoint_reached(room_id: String, world_x: float)
signal sleepy()
signal respawned()
signal goal_reached()

# World, transition event, and UI coordination signals
signal room_entered(room_id: String, display_name: String)
signal event_started(event_name: StringName, prompt: String, target_length: int)
signal event_progress_changed(progress: int, target_length: int, regressed: bool)
signal event_completed(event_name: StringName, granted_stage: StringName)
signal hazard_spun(hazard_type: StringName)
signal puddle_slid(world_x: float, lane: int)
signal parent_called(caption: String, clarity_t: float)
signal lane_hint_requested(text: String)
signal pause_requested(paused: bool)
signal assist_toggled(enabled: bool)
signal config_reloaded()
signal input_device_changed(device_kind: StringName)
signal run_started()
signal title_requested()
signal restart_requested()
