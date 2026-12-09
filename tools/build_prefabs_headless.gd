extends SceneTree

## Headless-генерация префабов без редактора:
## godot --headless --path . -s tools/build_prefabs_headless.gd


func _initialize() -> void:
	var builder := load("res://tools/prefab_builder.gd")
	builder.build_all()
	quit(0)
