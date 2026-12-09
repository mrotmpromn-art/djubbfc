class_name QualityManager
extends Node

## Переключатель качества графики: клавиши 1 (Low) / 2 (Medium) / 3 (Ultra).
## По умолчанию Low — максимальный FPS. Настройки применяются на лету.

const PRESET_NAMES: Array[String] = ["Low", "Medium", "Ultra"]
const SCALING: Array[float] = [0.75, 0.9, 1.0]
const SHADOW_DIST: Array[float] = [120.0, 250.0, 300.0]

@export var environment_path: NodePath
@export var sun_path: NodePath
@export var ocean_path: NodePath
@export var label_path: NodePath

var _env: Environment
var _sun: DirectionalLight3D
var _ocean: MeshInstance3D
var _label: Label
var _preset := 0


func _ready() -> void:
	var world_env := get_node_or_null(environment_path) as WorldEnvironment
	if world_env != null:
		_env = world_env.environment
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	_ocean = get_node_or_null(ocean_path) as MeshInstance3D
	_label = get_node_or_null(label_path) as Label
	apply_preset(0)


func _unhandled_input(event: InputEvent) -> void:
	for i in range(3):
		if event.is_action_pressed("quality_%d" % (i + 1)):
			apply_preset(i)
			return


func apply_preset(index: int) -> void:
	_preset = clampi(index, 0, 2)
	var viewport := get_viewport()
	if viewport != null:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		viewport.scaling_3d_scale = SCALING[_preset]

	if _env != null:
		_env.sdfgi_enabled = _preset == 2
		_env.volumetric_fog_enabled = _preset == 2
		_env.ssr_enabled = _preset >= 1
		_env.ssao_enabled = _preset >= 1
		_env.glow_enabled = true
		_env.adjustment_enabled = _preset >= 1

	if _sun != null:
		_sun.directional_shadow_max_distance = SHADOW_DIST[_preset]

	if _ocean != null:
		_ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if _label != null:
		_label.text = "Графика [%d/3]: %s" % [_preset + 1, PRESET_NAMES[_preset]]
