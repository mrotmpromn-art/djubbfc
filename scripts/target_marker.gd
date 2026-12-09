class_name TargetMarker
extends Node3D

## Визуальная метка цели: светящийся столб, пульсирующее кольцо и подпись.
## Лёгкая: unshaded-материалы, без теней, минимум сегментов.

const BEAM_HEIGHT := 140.0

var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.8
	beam_mesh.bottom_radius = 2.4
	beam_mesh.height = BEAM_HEIGHT
	beam_mesh.radial_segments = 10
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	beam.mesh = beam_mesh
	beam.position.y = BEAM_HEIGHT * 0.5
	beam.material_override = _glow_mat(Color(1.0, 0.2, 0.15, 0.55), 3.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)

	_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 8.0
	ring_mesh.outer_radius = 9.2
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	_ring.mesh = ring_mesh
	_ring.position.y = 6.0
	_ring_mat = _glow_mat(Color(1.0, 0.25, 0.2, 0.9), 4.0)
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	var label := Label3D.new()
	label.text = "ЦЕЛЬ"
	label.font_size = 220
	label.pixel_size = 0.05
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.3, 0.25)
	label.outline_size = 36
	label.outline_modulate = Color(0.1, 0.02, 0.02)
	label.position.y = 28.0
	add_child(label)


func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = Color(color.r, color.g, color.b)
	m.emission_energy_multiplier = energy
	return m


func _process(delta: float) -> void:
	_time += delta
	if _ring == null:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	_ring.scale = Vector3.ONE * (1.0 + pulse * 0.35)
	_ring_mat.emission_energy_multiplier = 2.5 + pulse * 3.0
