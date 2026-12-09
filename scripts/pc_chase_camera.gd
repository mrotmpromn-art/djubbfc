class_name ChaseCamera
extends Camera3D

## Камера-погоня: сглаженное следование за хвостом, динамический FOV,
## тряска (Screen Shake) через шум Перлина + h_offset/v_offset.

@export var target_path: NodePath
@export var follow_distance: float = 11.0
@export var follow_height: float = 3.4
@export var position_smoothing: float = 7.0
@export var rotation_smoothing: float = 5.0
@export var base_fov: float = 65.0
@export var boost_fov: float = 95.0
@export var max_shake: float = 1.2
@export var shake_decay: float = 3.5

var _target: Node3D
var _shake := 0.0
var _time := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 18.0
	if target_path != NodePath():
		_target = get_node_or_null(target_path) as Node3D


func add_shake(amount: float) -> void:
	_shake = minf(_shake + amount, max_shake)


func _physics_process(delta: float) -> void:
	if _target == null:
		return
	_time += delta

	var boosting: bool = false
	if "is_boosting" in _target:
		boosting = _target.is_boosting
	if boosting:
		_shake = maxf(_shake, 0.14)

	var back := _target.global_transform.basis.z
	back.y = lerpf(back.y, 0.0, 0.55)
	back = back.normalized()
	var desired_pos := _target.global_position + back * follow_distance + Vector3.UP * follow_height
	global_position = global_position.lerp(desired_pos, 1.0 - exp(-position_smoothing * delta))

	var look_target := _target.global_position - _target.global_transform.basis.z * 8.0
	var desired_basis := Basis.looking_at(look_target - global_position, Vector3.UP)
	global_basis = global_basis.slerp(desired_basis, 1.0 - exp(-rotation_smoothing * delta))

	fov = lerpf(fov, boost_fov if boosting else base_fov, 1.0 - exp(-4.0 * delta))

	_shake = maxf(_shake - shake_decay * delta, 0.0)
	var s := _shake * _shake
	h_offset = _noise.get_noise_2d(_time * 90.0, 0.0) * s * 0.6
	v_offset = _noise.get_noise_2d(0.0, _time * 90.0) * s * 0.6
