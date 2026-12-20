extends Node
## Global signal bus decoupling the house level, audio and UI. Signals use past tense.

@warning_ignore_start("unused_signal")  # emitted and connected by other classes, never inside this one
signal run_started()
signal stage_changed(stage: StringName)
signal room_entered(room_id: String, display_name: String)
signal goal_reached()
signal pause_requested(paused: bool)
signal title_requested()
signal restart_requested()
## Mochi the cat bumped into Bean (D-030). Count = bumps this run.
signal cat_bumped(count: int)
## A golden treasure was picked up: `found` of `total` this run (D-031).
signal treasure_found(key: String, found: int, total: int)
## Bean ran out of energy and has to rest (D-031).
signal exhausted()
## An achievement was unlocked for the first time (D-031). Ids: data/house.json "achievements".
signal achievement_unlocked(id: String)
## A playgroup hazard knocked Bean over (D-045 / D-050): kind "ball" or "car"; count = such bumps this run.
signal play_bumped(kind: StringName, count: int)
@warning_ignore_restore("unused_signal")
