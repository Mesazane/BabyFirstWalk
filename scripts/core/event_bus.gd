extends Node
## Global signal bus decoupling the house level, audio and UI. Signals use past tense.

signal run_started()
signal stage_changed(stage: StringName)
signal room_entered(room_id: String, display_name: String)
signal goal_reached()
signal pause_requested(paused: bool)
signal title_requested()
signal restart_requested()
