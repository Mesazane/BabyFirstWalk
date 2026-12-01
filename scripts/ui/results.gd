class_name ResultsScreen
extends Control
## Polaroid-style results card (MC-13, A-12_polaroid_frame) showing run stats and stars.

@onready var stars_label: Label = $PolaroidCard/VBox/StarsLabel
@onready var reaction_label: Label = $PolaroidCard/VBox/ReactionLabel
@onready var stats_label: Label = $PolaroidCard/VBox/StatsLabel
@onready var play_again_btn: Button = $PolaroidCard/VBox/Buttons/PlayAgainButton
@onready var title_btn: Button = $PolaroidCard/VBox/Buttons/TitleButton


func _ready() -> void:
	play_again_btn.pressed.connect(func() -> void:
		EventBus.restart_requested.emit()
	)
	title_btn.pressed.connect(func() -> void:
		EventBus.title_requested.emit()
	)


func populate(stars: int) -> void:
	var star_str := ""
	for i in range(3):
		star_str += "★ " if i < stars else "☆ "
	stars_label.text = star_str.strip_edges()

	match stars:
		3:
			reaction_label.text = "\"Walked all the way! Superstar Bean!\""
		2:
			reaction_label.text = "\"Look at those big brave steps!\""
		_:
			reaction_label.text = "\"You made it to our arms!\""

	var t_val: float = GameState.elapsed_time_sec
	var mins: int = int(t_val) / 60
	var secs: float = fmod(t_val, 60.0)
	stats_label.text = "Time %d:%04.1f  ·  Falls %d  ·  Bonks %d  ·  Milk %d  ·  Retries %d" % [
		mins,
		secs,
		GameState.falls,
		GameState.bonks,
		GameState.milk_collected,
		GameState.retries,
	]
