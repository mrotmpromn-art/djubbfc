extends SceneTree

func _initialize() -> void:
	_run_test()


func _run_test() -> void:
	var scene := (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var spawn: Node = get_first_node_in_group("launcher_spawn")
	var player: CharacterBody3D = spawn.get_parent().get_node("Player")
	player.global_position = Vector3(5000, 300, 5000)
	for i in range(30):
		await physics_frame
	var p: Vector3 = player.global_position
	var r := Vector2(p.x, p.z).length()
	print("BOUNDS r=%.1f y=%.1f" % [r, p.y])
	if r <= 1200.1 and p.y <= 450.1:
		print("BOUNDS OK")
		quit(0)
	else:
		print("BOUNDS FAIL")
		quit(1)
