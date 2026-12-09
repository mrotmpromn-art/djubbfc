class_name MissileController
extends CharacterBody3D

## Аркадный контроллер ракеты. Загружает готовый .tscn префаб эпохи,
## вешает GPUParticles3D (дым + огонь) на сокет NozzlePoint.
## Требуемые действия Input Map: move_left/right/up/down (WASD + стрелки),
## boost (Пробел), launch_fire (Пробел/ЛКМ), ui_cancel (Esc).

signal fuel_changed(current: float, max_value: float)
signal fuel_depleted
signal speed_changed(speed_kmh: float)
signal damaged(amount: float)
signal crashed(impact_speed: float)

const ERA_PREFABS: Array[String] = [
	"res://assets/prefabs/missiles/missile_era1_v1.tscn",
	"res://assets/prefabs/missiles/missile_era2_cruise.tscn",
	"res://assets/prefabs/missiles/missile_era3_subsea.tscn",
	"res://assets/prefabs/missiles/missile_era4_stealth.tscn",
]
const SMOKE_FX := "res://assets/fx/smoke_trail.tscn"
const FIRE_FX := "res://assets/fx/exhaust_fire.tscn"

@export_range(0, 3) var era_index: int = 0
@export var max_speed: float = 140.0
@export var boost_speed: float = 210.0
@export var acceleration: float = 60.0
@export var map_radius: float = 1200.0
@export var max_altitude: float = 450.0
@export var min_altitude: float = -60.0
@export_range(0.0, 0.5) var mouse_deadzone: float = 0.06
@export var pitch_speed: float = 1.9
@export var yaw_speed: float = 1.5
@export var roll_speed: float = 3.4
@export var fuel_max: float = 100.0
@export var fuel_burn: float = 4.5
@export var boost_fuel_burn: float = 13.0
@export var air_drag: float = 2.0
@export var water_drag: float = 6.0
@export var buoyancy: float = 8.0
@export var gravity: float = 9.8
@export_range(0.0, 1.0) var ballistic_control: float = 0.45
@export_range(0.0, 1.0) var underwater_control: float = 0.55

var fuel: float = 100.0
var current_speed: float = 0.0
var is_boosting := false
var is_underwater := false
var is_ballistic := false
var alive := true

var _visual: Node3D
var _nozzle: Node3D
var _smoke: GPUParticles3D
var _fire: GPUParticles3D


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	fuel = fuel_max
	_add_collision()
	load_era(era_index)


func _add_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 4.2
	col.shape = cap
	col.rotation_degrees.x = 90.0
	add_child(col)


func load_era(index: int) -> void:
	era_index = clampi(index, 0, ERA_PREFABS.size() - 1)
	if is_instance_valid(_visual):
		_visual.queue_free()
	_visual = null
	_nozzle = null
	var path := ERA_PREFABS[clampi(index, 0, ERA_PREFABS.size() - 1)]
	if not ResourceLoader.exists(path):
		push_error("Префаб ракеты не найден: %s — открой проект в редакторе Godot и запусти tools/generate_prefabs.gd (Ctrl+Shift+X)" % path)
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	_visual = packed.instantiate() as Node3D
	add_child(_visual)
	_nozzle = _visual.find_child("NozzlePoint", true, false) as Node3D
	_setup_exhaust_fx()


func apply_upgrades(engine_level: int, fuel_level: int, maneuver_level: int) -> void:
	max_speed = 140.0 + engine_level * 18.0
	boost_speed = 210.0 + engine_level * 26.0
	acceleration = 60.0 + engine_level * 10.0
	fuel_max = 100.0 + fuel_level * 30.0
	fuel = fuel_max
	pitch_speed = 1.9 * (1.0 + maneuver_level * 0.12)
	yaw_speed = 1.5 * (1.0 + maneuver_level * 0.12)
	roll_speed = 3.4 * (1.0 + maneuver_level * 0.15)


func reset_for_run(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	current_speed = 0.0
	fuel = fuel_max
	is_ballistic = false
	is_boosting = false
	alive = true


func take_damage(amount: float) -> void:
	if not alive:
		return
	fuel = maxf(fuel - amount, 0.0)
	damaged.emit(amount)


func _mouse_steer_input() -> Vector2:
	# Управление мышью: смещение курсора от центра экрана задаёт тангаж/рысканье
	var vp := get_viewport()
	if vp == null:
		return Vector2.ZERO
	var size := vp.get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var offset := (vp.get_mouse_position() - size * 0.5) / (size * 0.5)
	offset = offset.clamp(Vector2.ONE * -1.0, Vector2.ONE)
	if offset.length() < mouse_deadzone:
		return Vector2.ZERO
	return Vector2(-offset.x, -offset.y)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	var was_underwater := is_underwater
	is_underwater = global_position.y < 0.0
	if is_underwater != was_underwater and velocity.length() > 30.0:
		damaged.emit(1.5)

	var mouse := _mouse_steer_input()
	var pitch_in := clampf(Input.get_axis("move_down", "move_up") + mouse.y, -1.0, 1.0)
	var yaw_in := clampf(Input.get_axis("move_right", "move_left") + mouse.x, -1.0, 1.0)

	is_boosting = Input.is_action_pressed("boost") and fuel > 0.0 and not is_ballistic
	var control := 1.0
	if is_ballistic:
		control = ballistic_control
	elif is_underwater:
		control = underwater_control

	# Тангаж, рысканье и крен в поворот (аркадный банк)
	rotate_object_local(Vector3(1, 0, 0), pitch_in * pitch_speed * control * delta)
	rotate_object_local(Vector3(0, 1, 0), yaw_in * yaw_speed * control * delta)
	rotate_object_local(Vector3(0, 0, 1), yaw_in * roll_speed * control * delta)

	_update_fuel(delta)
	if is_ballistic:
		_ballistic_step(delta)
	else:
		_thrust_step(delta)

	_update_fx()
	move_and_slide()
	_clamp_to_map()
	speed_changed.emit(velocity.length() * 3.6)

	if get_slide_collision_count() > 0 and velocity.length() > 8.0:
		alive = false
		crashed.emit(velocity.length())
		if is_instance_valid(_fire):
			_fire.emitting = false
		if is_instance_valid(_smoke):
			_smoke.emitting = false


func _update_fuel(delta: float) -> void:
	if fuel <= 0.0:
		if not is_ballistic:
			is_ballistic = true
			is_boosting = false
			fuel_depleted.emit()
		return
	var burn := boost_fuel_burn if is_boosting else fuel_burn
	fuel = maxf(fuel - burn * delta, 0.0)
	fuel_changed.emit(fuel, fuel_max)
	if fuel <= 0.0:
		is_ballistic = true
		is_boosting = false
		fuel_depleted.emit()


func _thrust_step(delta: float) -> void:
	var target_speed := boost_speed if is_boosting else max_speed
	if is_underwater:
		target_speed *= 0.55
	current_speed = move_toward(current_speed, target_speed, acceleration * delta)
	velocity = -transform.basis.z * current_speed
	velocity.y -= gravity * 0.1 * delta
	if is_underwater:
		velocity.y += buoyancy * delta


func _ballistic_step(delta: float) -> void:
	# Планирование без топлива: пикирование разгоняет, кабрирование гасит скорость
	var forward := -transform.basis.z
	current_speed += -forward.y * gravity * delta
	current_speed = maxf(current_speed - air_drag * delta, 0.0)
	velocity = forward * current_speed
	velocity.y -= gravity * 0.4 * delta


func _clamp_to_map() -> void:
	# Невидимая граница карты: цилиндр по горизонтали + потолок и дно
	var p := global_position
	var flat := Vector2(p.x, p.z)
	if flat.length() > map_radius:
		flat = flat.normalized() * map_radius
		var outward := Vector3(flat.x, 0.0, flat.y).normalized()
		var v_out := velocity.dot(outward)
		if v_out > 0.0:
			velocity -= outward * v_out
		p.x = flat.x
		p.z = flat.y
	if p.y > max_altitude:
		p.y = max_altitude
		if velocity.y > 0.0:
			velocity.y = 0.0
	elif p.y < min_altitude:
		p.y = min_altitude
		if velocity.y < 0.0:
			velocity.y = 0.0
	global_position = p


func _update_fx() -> void:
	var thrusting := alive and not is_ballistic
	if is_instance_valid(_fire):
		_fire.emitting = thrusting and not is_underwater
	if is_instance_valid(_smoke):
		_smoke.emitting = thrusting


func _setup_exhaust_fx() -> void:
	if is_instance_valid(_smoke):
		_smoke.queue_free()
	if is_instance_valid(_fire):
		_fire.queue_free()
	_smoke = _make_smoke()
	_fire = _make_fire()
	var fxs: Array[GPUParticles3D] = [_smoke, _fire]
	for p in fxs:
		if _nozzle != null:
			_nozzle.add_child(p)
		else:
			p.position = Vector3(0, 0, 2.0)
			add_child(p)
		p.emitting = false


func _make_smoke() -> GPUParticles3D:
	if ResourceLoader.exists(SMOKE_FX):
		return (load(SMOKE_FX) as PackedScene).instantiate() as GPUParticles3D
	var p := _base_particles(1.2, 90)
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 0, 1)
	mat.spread = 7.0
	mat.initial_velocity_min = 6.0
	mat.initial_velocity_max = 14.0
	mat.gravity = Vector3(0, 2.0, 0)
	mat.scale_min = 0.4
	mat.scale_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.55))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	mat.color_ramp = ramp_tex
	p.process_material = mat
	p.draw_pass_1 = _billboard_quad(0.7, Color(0.8, 0.8, 0.85, 0.5), false)
	return p


func _make_fire() -> GPUParticles3D:
	if ResourceLoader.exists(FIRE_FX):
		return (load(FIRE_FX) as PackedScene).instantiate() as GPUParticles3D
	var p := _base_particles(0.35, 60)
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 0, 1)
	mat.spread = 3.0
	mat.initial_velocity_min = 16.0
	mat.initial_velocity_max = 28.0
	mat.gravity = Vector3.ZERO
	mat.scale_min = 0.5
	mat.scale_max = 1.0
	p.process_material = mat
	p.draw_pass_1 = _billboard_quad(0.4, Color(1.0, 0.55, 0.15, 1.0), true)
	return p


func _base_particles(lifetime: float, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.fixed_fps = 30
	p.interpolate = true
	return p


func _billboard_quad(size: float, color: Color, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = color
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = mat
	return quad
