extends SceneTree

## Headless смоук-тест: спавн целей, маячок, зоны ПВО.
## godot --headless --path . -s tools/smoke_test.gd


func _initialize() -> void:
	_run_test()


func _run_test() -> void:
	var scene := (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await process_frame
	var targets := get_nodes_in_group("targets")
	var primary := get_first_node_in_group("target_primary") as Node3D
	var ok_marker := false
	if primary != null:
		for child in primary.get_children():
			if child.get_script() != null and String(child.get_script().resource_path).ends_with("target_marker.gd"):
				ok_marker = true
	var sams := _count_zones(root)
	var failures: Array[String] = []
	if targets.size() < 1:
		failures.append("нет целей в группе targets")
	if primary == null:
		failures.append("нет главной цели (target_primary)")
	elif not ok_marker:
		failures.append("на главной цели нет маячка")
	if sams < 1:
		failures.append("нет зон захвата ПВО")
	for failure in failures:
		print("FAIL: ", failure)
	if failures.is_empty():
		print("SMOKE OK: целей=%d, главная с маячком, зон ПВО=%d" % [targets.size(), sams])
		quit(0)
	else:
		quit(1)


func _count_zones(node: Node) -> int:
	var count := 0
	if node.name == "CaptureZone":
		return 1
	for child in node.get_children():
		count += _count_zones(child)
	return count
