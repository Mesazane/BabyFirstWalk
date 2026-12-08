extends SceneTree
## Writes the project theme from UiKit.build_theme() (D-034), so scripts/ui/ui_kit.gd stays the one
## source of the look. Run after changing UiKit:
##   godot --headless --path . -s res://tools/build_theme.gd

const OUT := "res://assets/ui/cozy_theme.tres"


func _initialize() -> void:
	var err: int = ResourceSaver.save(UiKit.build_theme(), OUT)
	print("build_theme: %s -> %s" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)
