class_name TargetIndicator
extends Control

## Экранная метка цели: маркер с дистанцией, когда цель в кадре,
## и стрелка, прижатая к краю экрана, когда цель вне кадра.

const EDGE_MARGIN := 56.0

@export var camera_path: NodePath

var _camera: Camera3D
var _target: Node3D
var _arrow: Polygon2D
var _label: Label


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera3D
	_arrow = get_node_or_null("Arrow") as Polygon2D
	_label = get_node_or_null("DistanceLabel") as Label
	visible = false


func set_target(target: Node3D) -> void:
	_target = target


func _process(_delta: float) -> void:
	if _target == null or not is_instance_valid(_target) or _camera == null:
		visible = false
		return

	var viewport := get_viewport_rect().size
	var world_pos := _target.global_position + Vector3.UP * 6.0
	var behind := _camera.is_position_behind(world_pos)
	var screen_pos := _camera.unproject_position(world_pos)
	if behind:
		screen_pos = -screen_pos
	var center := viewport * 0.5
	var dir := screen_pos - center

	var off_screen := behind \
		or screen_pos.x < EDGE_MARGIN or screen_pos.x > viewport.x - EDGE_MARGIN \
		or screen_pos.y < EDGE_MARGIN or screen_pos.y > viewport.y - EDGE_MARGIN

	if off_screen and dir.length_squared() > 0.01:
		var half := viewport * 0.5 - Vector2(EDGE_MARGIN, EDGE_MARGIN)
		var scale_to_edge := minf(
			half.x / maxf(absf(dir.x), 0.001),
			half.y / maxf(absf(dir.y), 0.001))
		screen_pos = center + dir * scale_to_edge
		if _arrow != null:
			_arrow.rotation = dir.angle() + PI * 0.5
	elif _arrow != null:
		_arrow.rotation = 0.0

	position = screen_pos
	visible = true
	if _label != null:
		_label.text = str(int(_target.global_position.distance_to(_camera.global_position))) + " м"
