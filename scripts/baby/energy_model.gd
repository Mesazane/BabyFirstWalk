class_name EnergyModel
extends RefCounted
## Pure energy budget math and clamping (MC-07).
## Owned by GameState so all energy transitions can be tested headlessly.

var value: float = 100.0
var max_value: float = 100.0
var sleepy_at: float = 0.0


func configure(energy_cfg: Dictionary) -> void:
	max_value = float(energy_cfg["max"])
	sleepy_at = float(energy_cfg["sleepy_at"])
	value = clampf(float(energy_cfg["start"]), 0.0, max_value)


func reset_full(energy_cfg: Dictionary) -> void:
	configure(energy_cfg)


func spend(amount: float) -> void:
	value = maxf(0.0, value - maxf(0.0, amount))


func drain_idle(
	dt: float,
	energy_cfg: Dictionary,
	is_braced: bool,
	is_assist: bool,
	assist_idle_mult: float
) -> void:
	var rate: float = float(energy_cfg["idle_drain_per_sec"])
	if is_braced:
		rate *= float(energy_cfg["brace_drain_mult"])
	if is_assist:
		rate *= assist_idle_mult
	spend(rate * dt)


func restore(amount: float) -> void:
	value = minf(max_value, value + maxf(0.0, amount))


func apply_room_entry_floor(floor_val: float) -> void:
	value = minf(max_value, maxf(value, floor_val))


func apply_respawn(respawn_val: float) -> void:
	value = clampf(respawn_val, 0.0, max_value)


func is_sleepy() -> bool:
	return value <= sleepy_at
