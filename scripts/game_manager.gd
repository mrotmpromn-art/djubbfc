class_name GameManager
extends Node

## Прогресс, монеты, точность попадания, апгрейды, переключение эпох.
## Также обновляет HUD, если пути заданы.

signal coins_changed(coins: int)
signal era_changed(era: int)
signal upgrade_changed(id: String, level: int)
signal run_finished(success: bool, reward: int)

const SAVE_PATH := "user://missile_evolution.cfg"
const HIT_RADIUS := 45.0
const DIRECT_HIT_RADIUS := 6.0
const SUCCESS_ACCURACY := 0.75
const ERA_BONUS: Array[float] = [1.0, 1.6, 2.4, 3.5]
const UPGRADE_BASE_COST := 150
const MAX_UPGRADE_LEVEL := 5

@export var player_path: NodePath
@export var launch_manager_path: NodePath
@export var camera_path: NodePath
@export var fuel_bar_path: NodePath
@export var speed_label_path: NodePath
@export var coins_label_path: NodePath
@export var timing_bar_path: NodePath
@export var target_indicator_path: NodePath

var coins := 0
var era := 0
var best_accuracy := 0.0
var upgrades: Dictionary = {"engine": 0, "fuel": 0, "maneuver": 0}

var _player: MissileController
var _launch: LaunchManager
var _camera: ChaseCamera
var _fuel_bar: ProgressBar
var _speed_label: Label
var _coins_label: Label
var _timing_bar: ProgressBar
var _timing_cursor: ColorRect
var _indicator: TargetIndicator
var _closest_target_dist := INF
var _run_active := false
var _dist_timer := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	randomize()
	_player = get_node_or_null(player_path) as MissileController
	_launch = get_node_or_null(launch_manager_path) as LaunchManager
	_camera = get_node_or_null(camera_path) as ChaseCamera
	_fuel_bar = get_node_or_null(fuel_bar_path) as ProgressBar
	_speed_label = get_node_or_null(speed_label_path) as Label
	_coins_label = get_node_or_null(coins_label_path) as Label
	_timing_bar = get_node_or_null(timing_bar_path) as ProgressBar
	_indicator = get_node_or_null(target_indicator_path) as TargetIndicator
	if _timing_bar != null:
		_timing_cursor = _timing_bar.get_node_or_null("Cursor") as ColorRect
	load_game()
	if _player != null:
		_player.fuel_changed.connect(_on_fuel_changed)
		_player.speed_changed.connect(_on_speed_changed)
		_player.crashed.connect(_on_player_crashed)
		_player.damaged.connect(func(_a: float) -> void:
			if _camera != null:
				_camera.add_shake(0.35))
	if _launch != null:
		_launch.timing_started.connect(_on_timing_started)
		_launch.bar_value_changed.connect(_on_bar_changed)
		_launch.launch_evaluated.connect(_on_launch_evaluated)
	coins_changed.emit(coins)
	era_changed.emit(era)
	call_deferred("start_run")


func start_run() -> void:
	if _player == null or _launch == null:
		return
	_run_active = false
	_closest_target_dist = INF
	_player.load_era(era)
	_player.apply_upgrades(
		int(upgrades["engine"]), int(upgrades["fuel"]), int(upgrades["maneuver"]))
	var spawn := get_tree().get_first_node_in_group("launcher_spawn") as Node3D
	_player.reset_for_run(spawn.global_transform if spawn != null else Transform3D.IDENTITY)
	_launch.setup_run(era)
	if _indicator != null:
		_indicator.set_target(get_tree().get_first_node_in_group("target_primary") as Node3D)


func buy_upgrade(id: String) -> bool:
	if not upgrades.has(id) or int(upgrades[id]) >= MAX_UPGRADE_LEVEL:
		return false
	var cost := upgrade_cost(id)
	if coins < cost:
		return false
	coins -= cost
	upgrades[id] = int(upgrades[id]) + 1
	upgrade_changed.emit(id, int(upgrades[id]))
	coins_changed.emit(coins)
	save_game()
	return true


func upgrade_cost(id: String) -> int:
	return UPGRADE_BASE_COST * int(pow(int(upgrades[id]) + 1, 2))


func _physics_process(delta: float) -> void:
	if not _run_active or _player == null or not _player.alive:
		return
	# Оптимизация: замер дистанции до целей 5 раз/с вместо каждого кадра
	_dist_timer -= delta
	if _dist_timer > 0.0:
		return
	_dist_timer = 0.2
	for t in get_tree().get_nodes_in_group("targets"):
		var target := t as Node3D
		if target == null:
			continue
		var d := _player.global_position.distance_to(target.global_position)
		_closest_target_dist = minf(_closest_target_dist, d)


func _on_timing_started() -> void:
	if _timing_bar != null:
		_timing_bar.visible = true


func _on_bar_changed(value: float) -> void:
	if _timing_bar != null:
		_timing_bar.value = value
	if _timing_cursor != null:
		_timing_cursor.position.x = _timing_bar.size.x * value - 2.0


func _on_launch_evaluated(quality: float) -> void:
	if _timing_bar != null:
		_timing_bar.visible = false
	_run_active = true
	# Стартовый импульс: идеальный тайминг даёт буст до 2.5x
	_player.current_speed = _player.max_speed * 0.30 * _launch.launch_boost
	if _camera != null:
		_camera.add_shake(0.3 + 0.5 * quality)


func _on_player_crashed(_impact_speed: float) -> void:
	if not _run_active:
		return
	_run_active = false
	var accuracy := clampf(1.0 - _closest_target_dist / HIT_RADIUS, 0.0, 1.0)
	best_accuracy = maxf(best_accuracy, accuracy)
	var reward := int((250.0 + 1500.0 * accuracy) * ERA_BONUS[era])
	if _launch != null and _launch.last_quality >= 1.0:
		reward = int(reward * 1.25)
	coins += reward
	coins_changed.emit(coins)
	var success := accuracy >= SUCCESS_ACCURACY
	if success and era < ERA_BONUS.size() - 1:
		era += 1
		era_changed.emit(era)
	save_game()
	run_finished.emit(success, reward)


func _on_fuel_changed(current: float, max_value: float) -> void:
	if _fuel_bar != null:
		_fuel_bar.max_value = max_value
		_fuel_bar.value = current


func _on_speed_changed(speed_kmh: float) -> void:
	if _speed_label != null:
		_speed_label.text = str(int(speed_kmh)) + " км/ч"


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "coins", coins)
	cfg.set_value("progress", "era", era)
	cfg.set_value("progress", "upgrades", upgrades)
	cfg.set_value("progress", "best_accuracy", best_accuracy)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	coins = int(cfg.get_value("progress", "coins", 0))
	era = int(cfg.get_value("progress", "era", 0))
	best_accuracy = float(cfg.get_value("progress", "best_accuracy", 0.0))
	var saved: Dictionary = cfg.get_value("progress", "upgrades", {})
	for key: String in upgrades.keys():
		upgrades[key] = int(saved.get(key, 0))
