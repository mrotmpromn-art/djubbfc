class_name LaunchManager
extends Node

## Фаза запуска (шкала тайминга), спавн пусковой установки, ПВО и целей.
## ПВО: Area3D-зона захвата — ракета получает урон, пока летит выше CAPTURE_MIN_Y.

signal timing_started
signal bar_value_changed(value: float)
signal launch_evaluated(quality: float)

const LAUNCHER_BY_ERA: Array[String] = [
	"res://assets/prefabs/launchers/truck_launcher.tscn",
	"res://assets/prefabs/launchers/truck_launcher.tscn",
	"res://assets/prefabs/launchers/warship_launcher.tscn",
	"res://assets/prefabs/launchers/jet_carrier.tscn",
]
const SAM_SCENE := "res://assets/prefabs/targets/sam_defense.tscn"
const TARGET_SCENES: Array[String] = [
	"res://assets/prefabs/targets/target_base.tscn",
	"res://assets/prefabs/targets/target_tank.tscn",
	"res://assets/prefabs/targets/target_cruiser.tscn",
]
const CAPTURE_RADIUS := 60.0
const CAPTURE_MIN_Y := 25.0
const LOCK_DPS := 14.0

enum Phase { IDLE, TIMING, FLYING }

@export var player_path: NodePath
@export var launcher_spawn_path: NodePath
@export var target_spawn_path: NodePath
@export var sam_spawn_points: Array[NodePath] = []
@export var bar_half_width: float = 0.09
@export var perfect_half_width: float = 0.03
@export var bar_speed: float = 1.4

var phase: Phase = Phase.IDLE
var last_quality: float = 0.0
var launch_boost: float = 1.0

var _bar_value := 0.0
var _zones: Array[Area3D] = []
var _spawned: Array[Node] = []


func setup_run(era_index: int) -> void:
	_clear_run()
	_spawn_launcher(era_index)
	_spawn_targets()
	_spawn_sam_defenses()
	start_timing()


func start_timing() -> void:
	_bar_value = 0.0
	phase = Phase.TIMING
	timing_started.emit()


func _process(delta: float) -> void:
	if phase == Phase.TIMING:
		_bar_value = pingpong(_bar_value + delta * bar_speed, 1.0)
		bar_value_changed.emit(_bar_value)
		if Input.is_action_just_pressed("launch_fire"):
			_evaluate_launch()
	_update_sam_locks(delta)


func _evaluate_launch() -> void:
	var dist := absf(_bar_value - 0.5)
	if dist <= perfect_half_width:
		last_quality = 1.0
	elif dist <= bar_half_width:
		var t := (dist - perfect_half_width) / maxf(bar_half_width - perfect_half_width, 0.001)
		last_quality = 1.0 - 0.5 * t
	else:
		last_quality = 0.0
	launch_boost = 1.0 + last_quality * 1.5
	phase = Phase.FLYING
	launch_evaluated.emit(last_quality)


func _update_sam_locks(delta: float) -> void:
	for zone in _zones:
		for body in zone.get_overlapping_bodies():
			var missile := body as MissileController
			if missile != null and missile.alive and missile.global_position.y >= CAPTURE_MIN_Y:
				missile.take_damage(LOCK_DPS * delta)


func _spawn_launcher(era_index: int) -> void:
	var path := LAUNCHER_BY_ERA[clampi(era_index, 0, 3)]
	if not ResourceLoader.exists(path):
		push_error("Префаб пусковой установки не найден: %s" % path)
		return
	var scene := load(path) as PackedScene
	var launcher := scene.instantiate() as Node3D
	add_child(launcher)
	var spawn := get_node_or_null(launcher_spawn_path) as Node3D
	if spawn != null:
		launcher.global_transform = spawn.global_transform
	_spawned.append(launcher)


func _spawn_targets() -> void:
	var scene_path := TARGET_SCENES[randi() % TARGET_SCENES.size()]
	if not ResourceLoader.exists(scene_path):
		push_error("Префаб цели не найден: %s" % scene_path)
		return
	var scene := load(scene_path) as PackedScene
	var target := scene.instantiate() as Node3D
	target.add_to_group("targets")
	add_child(target)
	var spawn := get_node_or_null(target_spawn_path) as Node3D
	if spawn != null:
		target.global_transform = spawn.global_transform
	_spawned.append(target)


func _spawn_sam_defenses() -> void:
	if not ResourceLoader.exists(SAM_SCENE):
		push_error("Префаб ПВО не найден: %s" % SAM_SCENE)
		return
	var scene := load(SAM_SCENE) as PackedScene
	for path in sam_spawn_points:
		var point := get_node_or_null(path) as Node3D
		if point == null:
			continue
		var sam := scene.instantiate() as Node3D
		add_child(sam)
		sam.global_position = point.global_position
		_add_capture_zone(sam)
		_spawned.append(sam)


func _add_capture_zone(sam: Node3D) -> void:
	var zone := Area3D.new()
	zone.name = "CaptureZone"
	zone.collision_layer = 0
	zone.collision_mask = 1
	var shape := CylinderShape3D.new()
	shape.radius = CAPTURE_RADIUS
	shape.height = 400.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	zone.add_child(cs)
	zone.position = Vector3(0, 200.0, 0)
	sam.add_child(zone)
	_zones.append(zone)


func _clear_run() -> void:
	_zones.clear()
	for node in _spawned:
		if is_instance_valid(node):
			node.queue_free()
	_spawned.clear()
