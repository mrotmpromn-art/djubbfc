class_name PrefabBuilder
extends RefCounted

## Общий построитель 3D-ассетов Missile Evolution.
## Используется EditorScript-ом (tools/generate_prefabs.gd) и headless-раннером
## (tools/build_prefabs_headless.gd).
const BASE_DIR := "res://assets/prefabs/"


static func build_all() -> void:
	_ensure_dirs()
	_save_scene(_build_missile_era1(), BASE_DIR + "missiles/missile_era1_v1.tscn")
	_save_scene(_build_missile_era2(), BASE_DIR + "missiles/missile_era2_cruise.tscn")
	_save_scene(_build_missile_era3(), BASE_DIR + "missiles/missile_era3_subsea.tscn")
	_save_scene(_build_missile_era4(), BASE_DIR + "missiles/missile_era4_stealth.tscn")
	_save_scene(_build_truck_launcher(), BASE_DIR + "launchers/truck_launcher.tscn")
	_save_scene(_build_warship_launcher(), BASE_DIR + "launchers/warship_launcher.tscn")
	_save_scene(_build_jet_carrier(), BASE_DIR + "launchers/jet_carrier.tscn")
	_save_scene(_build_sam_defense(), BASE_DIR + "targets/sam_defense.tscn")
	_save_scene(_build_target_tank(), BASE_DIR + "targets/target_tank.tscn")
	_save_scene(_build_target_cruiser(), BASE_DIR + "targets/target_cruiser.tscn")
	_save_scene(_build_target_base(), BASE_DIR + "targets/target_base.tscn")
	print("=== УСПЕХ: Все 3D-модели и префабы сгенерированы в res://assets/prefabs/ ===")


static func _ensure_dirs() -> void:
	for sub in ["missiles", "launchers", "targets"]:
		DirAccess.make_dir_recursive_absolute(BASE_DIR + sub)


static func _save_scene(root: Node3D, path: String) -> void:
	_set_owner_recursive(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		ResourceSaver.save(packed, path)
		print("Сохранено: ", path)
	else:
		push_error("Ошибка упаковки сцены: " + path)
	root.queue_free()


static func _set_owner_recursive(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_set_owner_recursive(child, owner)


# ==============================================================================
# МАТЕРИАЛЫ (PBR)
# ==============================================================================
static func _mat(albedo: Color, metallic: float = 0.3, roughness: float = 0.4, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


# ==============================================================================
# ПРОЦЕДУРНЫЙ ПОСТРОИТЕЛЬ ТЕЛ ВРАЩЕНИЯ (LATHE MESH) И КРЫЛЬЕВ (SURFACE TOOL)
# ==============================================================================
## Создаёт гладкий фюзеляж/нос по профилю радиусов вдоль оси -Z (вперёд в Godot)
static func _create_lathe_mesh(profile: Array[Vector2], radial_segments: int = 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(profile.size() - 1):
		var z0: float = profile[i].x
		var r0: float = maxf(profile[i].y, 0.0001)
		var z1: float = profile[i + 1].x
		var r1: float = maxf(profile[i + 1].y, 0.0001)

		for s in range(radial_segments):
			var a0: float = (float(s) / radial_segments) * TAU
			var a1: float = (float(s + 1) / radial_segments) * TAU

			var v00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var v10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var v01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var v11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)

			st.add_vertex(v00)
			st.add_vertex(v01)
			st.add_vertex(v11)

			st.add_vertex(v00)
			st.add_vertex(v11)
			st.add_vertex(v10)

	st.generate_normals()
	return st.commit()


## Создаёт объёмное стреловидное крыло/стабилизатор со скошенной кромкой
static func _create_swept_fin(root_chord: float, tip_chord: float, span: float, sweep: float, thickness: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ht := thickness * 0.5
	# 8 вершин трапециевидного профиля (ось +X — размах, -Z — нос)
	var r_le_t := Vector3(0.0, ht, -root_chord * 0.5)
	var r_le_b := Vector3(0.0, -ht, -root_chord * 0.5)
	var r_te_t := Vector3(0.0, ht * 0.3, root_chord * 0.5)
	var r_te_b := Vector3(0.0, -ht * 0.3, root_chord * 0.5)

	var t_le_t := Vector3(span, ht * 0.4, -tip_chord * 0.5 + sweep)
	var t_le_b := Vector3(span, -ht * 0.4, -tip_chord * 0.5 + sweep)
	var t_te_t := Vector3(span, ht * 0.1, tip_chord * 0.5 + sweep)
	var t_te_b := Vector3(span, -ht * 0.1, tip_chord * 0.5 + sweep)

	var quads := [
		[r_le_t, t_le_t, t_te_t, r_te_t], # Верх
		[r_te_b, t_te_b, t_le_b, r_le_b], # Низ
		[r_le_b, t_le_b, t_le_t, r_le_t], # Передняя кромка
		[r_te_t, t_te_t, t_te_b, r_te_b], # Задняя кромка
		[t_le_t, t_le_b, t_te_b, t_te_t], # Законцовка
	]
	for q in quads:
		st.add_vertex(q[0]); st.add_vertex(q[1]); st.add_vertex(q[2])
		st.add_vertex(q[0]); st.add_vertex(q[2]); st.add_vertex(q[3])

	st.generate_normals()
	return st.commit()


static func _add_sockets(root: Node3D, nozzle_z: float, wing_span: float, wing_z: float) -> void:
	var nozzle := Marker3D.new()
	nozzle.name = "NozzlePoint"
	nozzle.position = Vector3(0, 0, nozzle_z)
	root.add_child(nozzle)

	var wl := Marker3D.new()
	wl.name = "WingTipLeft"
	wl.position = Vector3(-wing_span, 0, wing_z)
	root.add_child(wl)

	var wr := Marker3D.new()
	wr.name = "WingTipRight"
	wr.position = Vector3(wing_span, 0, wing_z)
	root.add_child(wr)


# ==============================================================================
# 1. РАКЕТЫ (4 ЭПОХИ)
# ==============================================================================
static func _build_missile_era1() -> Node3D:
	var root := Node3D.new()
	root.name = "MissileEra1"

	# Профиль корпуса от хвоста (+1.8) к носу (-2.2)
	var body_prof: Array[Vector2] = [
		Vector2(1.85, 0.16), Vector2(1.75, 0.22), Vector2(1.5, 0.25),
		Vector2(-1.0, 0.25), Vector2(-1.5, 0.21), Vector2(-1.9, 0.11), Vector2(-2.2, 0.0)
	]
	var body := MeshInstance3D.new()
	body.name = "Fuselage"
	body.mesh = _create_lathe_mesh(body_prof, 32)
	body.material_override = _mat(Color(0.88, 0.89, 0.90), 0.4, 0.35)
	root.add_child(body)

	# Красный носовой обтекатель и полоса
	var nose_prof: Array[Vector2] = [
		Vector2(-1.45, 0.215), Vector2(-1.9, 0.112), Vector2(-2.21, 0.0)
	]
	var nose := MeshInstance3D.new()
	nose.name = "NoseCone"
	nose.mesh = _create_lathe_mesh(nose_prof, 32)
	nose.material_override = _mat(Color(0.82, 0.18, 0.15), 0.2, 0.3)
	root.add_child(nose)

	# Светящееся сопло
	var glow := MeshInstance3D.new()
	glow.name = "NozzleGlow"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14; cyl.bottom_radius = 0.14; cyl.height = 0.08
	glow.mesh = cyl
	glow.rotation_degrees.x = 90
	glow.position = Vector3(0, 0, 1.82)
	glow.material_override = _mat(Color(1.0, 0.5, 0.1), 0.0, 0.2, Color(1.0, 0.45, 0.05), 4.5)
	root.add_child(glow)

	# 4 Х-образных стабилизатора
	var fin_mesh := _create_swept_fin(0.75, 0.32, 0.48, 0.25, 0.04)
	var fin_mat := _mat(Color(0.25, 0.28, 0.32), 0.5, 0.4)
	for i in range(4):
		var fin := MeshInstance3D.new()
		fin.name = "Fin_%d" % i
		fin.mesh = fin_mesh
		fin.material_override = fin_mat
		fin.position = Vector3(0, 0, 1.25)
		fin.rotation_degrees.z = 45.0 + i * 90.0
		root.add_child(fin)

	_add_sockets(root, 1.9, 0.65, 1.35)
	return root


static func _build_missile_era2() -> Node3D:
	var root := Node3D.new()
	root.name = "MissileEra2Cruise"

	var prof: Array[Vector2] = [
		Vector2(2.3, 0.18), Vector2(2.1, 0.26), Vector2(-1.4, 0.26),
		Vector2(-2.0, 0.19), Vector2(-2.45, 0.07), Vector2(-2.6, 0.0)
	]
	var body := MeshInstance3D.new()
	body.name = "Fuselage"
	body.mesh = _create_lathe_mesh(prof, 36)
	body.material_override = _mat(Color(0.65, 0.68, 0.72), 0.65, 0.28)
	root.add_child(body)

	# Основные длинные крылья крылатой ракеты
	var wing_mesh := _create_swept_fin(0.95, 0.35, 1.65, 0.65, 0.06)
	var wing_mat := _mat(Color(0.22, 0.25, 0.29), 0.7, 0.3)
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wing_mesh
		w.material_override = wing_mat
		w.position = Vector3(0, 0.02, 0.1)
		if side < 0:
			w.scale.x = -1.0
		root.add_child(w)

	# Нижний воздухозаборник
	var intake := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.2, 1.1)
	intake.mesh = box
	intake.position = Vector3(0, -0.26, 0.85)
	intake.material_override = wing_mat
	root.add_child(intake)

	# Хвостовое оперение (3 киля)
	var tail_mesh := _create_swept_fin(0.55, 0.22, 0.55, 0.28, 0.035)
	for ang in [0.0, 120.0, 240.0]:
		var t := MeshInstance3D.new()
		t.mesh = tail_mesh
		t.material_override = wing_mat
		t.position = Vector3(0, 0, 1.85)
		t.rotation_degrees.z = ang + 90.0
		root.add_child(t)

	_add_sockets(root, 2.35, 1.65, 0.6)
	return root


static func _build_missile_era3() -> Node3D:
	var root := Node3D.new()
	root.name = "MissileEra3Subsea"

	# Гидродинамический корпус торпеды-ракеты
	var prof: Array[Vector2] = [
		Vector2(2.2, 0.14), Vector2(1.9, 0.28), Vector2(-1.5, 0.28),
		Vector2(-2.0, 0.23), Vector2(-2.25, 0.12), Vector2(-2.32, 0.0)
	]
	var body := MeshInstance3D.new()
	body.mesh = _create_lathe_mesh(prof, 36)
	body.material_override = _mat(Color(0.14, 0.22, 0.30), 0.75, 0.22)
	root.add_child(body)

	# Кольцевая насадка водомёта
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16; torus.outer_radius = 0.24
	ring.mesh = torus
	ring.rotation_degrees.x = 90
	ring.position = Vector3(0, 0, 2.2)
	ring.material_override = _mat(Color(0.85, 0.55, 0.1), 0.8, 0.25)
	root.add_child(ring)

	# 4 гидроруля
	var fin_mesh := _create_swept_fin(0.65, 0.4, 0.45, 0.15, 0.04)
	var fin_mat := _mat(Color(0.9, 0.45, 0.1), 0.4, 0.35)
	for i in range(4):
		var f := MeshInstance3D.new()
		f.mesh = fin_mesh
		f.material_override = fin_mat
		f.position = Vector3(0, 0, 1.6)
		f.rotation_degrees.z = i * 90.0
		root.add_child(f)

	_add_sockets(root, 2.3, 0.5, 1.7)
	return root


static func _build_missile_era4() -> Node3D:
	var root := Node3D.new()
	root.name = "MissileEra4Stealth"

	# Гранёный стелс-корпус (6 граней для характерных рубленых плоскостей)
	var prof: Array[Vector2] = [
		Vector2(2.5, 0.22), Vector2(2.0, 0.34), Vector2(-0.5, 0.32),
		Vector2(-2.2, 0.14), Vector2(-2.9, 0.0)
	]
	var body := MeshInstance3D.new()
	body.mesh = _create_lathe_mesh(prof, 6)
	body.scale = Vector3(1.35, 0.65, 1.0) # Приплюснутый стелс-профиль
	body.material_override = _mat(Color(0.11, 0.12, 0.15), 0.85, 0.25)
	root.add_child(body)

	# Дельтавидные стелс-крылья (как на скриншоте Level 20)
	var delta_wing := _create_swept_fin(2.2, 0.25, 2.1, 1.35, 0.07)
	var wing_mat := _mat(Color(0.14, 0.15, 0.19), 0.85, 0.22)
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = delta_wing
		w.material_override = wing_mat
		w.position = Vector3(0, 0, 0.9)
		if side < 0:
			w.scale.x = -1.0
		root.add_child(w)

	# V-образное хвостовое оперение
	var v_tail := _create_swept_fin(0.85, 0.25, 0.75, 0.45, 0.04)
	for side in [-1.0, 1.0]:
		var vt := MeshInstance3D.new()
		vt.mesh = v_tail
		vt.material_override = wing_mat
		vt.position = Vector3(side * 0.25, 0.1, 2.0)
		vt.rotation_degrees.z = 90.0 - side * 32.0
		root.add_child(vt)

	# Неоновое голубое сопло
	var glow := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.14, 0.1)
	glow.mesh = box
	glow.position = Vector3(0, 0, 2.52)
	glow.material_override = _mat(Color(0.2, 0.7, 1.0), 0.0, 0.1, Color(0.1, 0.6, 1.0), 6.0)
	root.add_child(glow)

	_add_sockets(root, 2.6, 2.1, 1.9)
	return root


# ==============================================================================
# 2. ПУСКОВЫЕ УСТАНОВКИ
# ==============================================================================
static func _build_truck_launcher() -> Node3D:
	var root := Node3D.new()
	root.name = "TruckLauncher"
	var sand_mat := _mat(Color(0.76, 0.66, 0.48), 0.2, 0.65)
	var dark_mat := _mat(Color(0.15, 0.16, 0.18), 0.4, 0.8)

	# Рама шасси
	var chassis := MeshInstance3D.new()
	var c_box := BoxMesh.new(); c_box.size = Vector3(2.4, 0.5, 7.6)
	chassis.mesh = c_box; chassis.position = Vector3(0, 1.0, 0)
	chassis.material_override = dark_mat
	root.add_child(chassis)

	# Кабина
	var cab := MeshInstance3D.new()
	var cab_box := BoxMesh.new(); cab_box.size = Vector3(2.35, 1.5, 2.1)
	cab.mesh = cab_box; cab.position = Vector3(0, 1.9, -2.6)
	cab.material_override = sand_mat
	root.add_child(cab)

	# 8 колёс (4 оси)
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.62; wheel_mesh.bottom_radius = 0.62; wheel_mesh.height = 0.48
	for z_pos in [-2.7, -1.2, 1.4, 2.9]:
		for side in [-1.25, 1.25]:
			var w := MeshInstance3D.new()
			w.mesh = wheel_mesh
			w.rotation_degrees.z = 90
			w.position = Vector3(side, 0.62, z_pos)
			w.material_override = dark_mat
			root.add_child(w)

	# Наклонный пакет направляющих (РСЗО)
	var pod := MeshInstance3D.new()
	var pod_box := BoxMesh.new(); pod_box.size = Vector3(2.1, 1.2, 4.4)
	pod.mesh = pod_box
	pod.position = Vector3(0, 2.3, 1.2)
	pod.rotation_degrees.x = 34.0
	pod.material_override = sand_mat
	root.add_child(pod)

	var launch_pt := Marker3D.new()
	launch_pt.name = "LaunchPoint"
	launch_pt.position = Vector3(0, 3.6, -0.5)
	launch_pt.rotation_degrees.x = 34.0
	root.add_child(launch_pt)
	return root


static func _build_warship_launcher() -> Node3D:
	var root := Node3D.new()
	root.name = "WarshipLauncher"
	var hull_mat := _mat(Color(0.45, 0.49, 0.54), 0.6, 0.35)
	var deck_mat := _mat(Color(0.28, 0.31, 0.35), 0.5, 0.5)

	# Корпус эсминца
	var hull := MeshInstance3D.new()
	var prism := PrismMesh.new(); prism.size = Vector3(5.5, 22.0, 3.2)
	hull.mesh = prism
	hull.rotation_degrees = Vector3(-90, 0, 180)
	hull.position = Vector3(0, 1.2, 0)
	hull.material_override = hull_mat
	root.add_child(hull)

	# Надстройка и мостик
	var bridge := MeshInstance3D.new()
	var b_box := BoxMesh.new(); b_box.size = Vector3(3.2, 3.2, 5.5)
	bridge.mesh = b_box; bridge.position = Vector3(0, 3.6, 1.5)
	bridge.material_override = hull_mat
	root.add_child(bridge)

	# Установка вертикального пуска (VLS) на носу
	var vls := MeshInstance3D.new()
	var v_box := BoxMesh.new(); v_box.size = Vector3(2.4, 0.4, 3.0)
	vls.mesh = v_box; vls.position = Vector3(0, 2.85, -4.5)
	vls.material_override = deck_mat
	root.add_child(vls)

	var launch_pt := Marker3D.new()
	launch_pt.name = "LaunchPoint"
	launch_pt.position = Vector3(0, 3.2, -4.5)
	launch_pt.rotation_degrees.x = 82.0
	root.add_child(launch_pt)
	return root


static func _build_jet_carrier() -> Node3D:
	var root := Node3D.new()
	root.name = "JetCarrier"
	var jet_mat := _mat(Color(0.55, 0.58, 0.63), 0.75, 0.25)

	var prof: Array[Vector2] = [
		Vector2(6.5, 0.45), Vector2(3.0, 0.85), Vector2(-3.5, 0.75),
		Vector2(-6.5, 0.35), Vector2(-8.2, 0.0)
	]
	var fuse := MeshInstance3D.new()
	fuse.mesh = _create_lathe_mesh(prof, 24)
	fuse.scale = Vector3(1.3, 0.8, 1.0)
	fuse.material_override = jet_mat
	root.add_child(fuse)

	var wing := _create_swept_fin(3.8, 0.8, 5.5, 2.4, 0.14)
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wing; w.material_override = jet_mat
		w.position = Vector3(0, 0, 1.0)
		if side < 0: w.scale.x = -1.0
		root.add_child(w)

	var launch_pt := Marker3D.new()
	launch_pt.name = "LaunchPoint"
	launch_pt.position = Vector3(0, -0.9, 0.5)
	root.add_child(launch_pt)
	return root


# ==============================================================================
# 3. ЦЕЛИ И ПВО
# ==============================================================================
static func _build_sam_defense() -> Node3D:
	var root := Node3D.new()
	root.name = "SamDefense"
	var olive := _mat(Color(0.28, 0.36, 0.24), 0.4, 0.55)

	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 1.6; cyl.bottom_radius = 2.0; cyl.height = 0.8
	base.mesh = cyl; base.position.y = 0.4; base.material_override = olive
	root.add_child(base)

	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position.y = 1.2
	root.add_child(turret)

	for side in [-0.9, 0.9]:
		var tube := MeshInstance3D.new()
		var t_mesh := CylinderMesh.new(); t_mesh.top_radius = 0.32; t_mesh.bottom_radius = 0.32; t_mesh.height = 3.4
		tube.mesh = t_mesh
		tube.position = Vector3(side, 0.8, 0)
		tube.rotation_degrees.x = 45.0
		tube.material_override = olive
		turret.add_child(tube)

	return root


static func _build_target_tank() -> Node3D:
	var root := Node3D.new()
	root.name = "TargetTank"
	var green := _mat(Color(0.24, 0.38, 0.20), 0.45, 0.5)
	var track_mat := _mat(Color(0.14, 0.14, 0.15), 0.3, 0.8)

	# Корпус
	var hull := MeshInstance3D.new()
	var h_box := BoxMesh.new(); h_box.size = Vector3(2.8, 0.9, 5.4)
	hull.mesh = h_box; hull.position.y = 0.85; hull.material_override = green
	root.add_child(hull)

	# Гусеницы
	for side in [-1.5, 1.5]:
		var tr := MeshInstance3D.new()
		var t_box := BoxMesh.new(); t_box.size = Vector3(0.55, 0.85, 5.6)
		tr.mesh = t_box; tr.position = Vector3(side, 0.45, 0); tr.material_override = track_mat
		root.add_child(tr)

	# Башня
	var turret := MeshInstance3D.new()
	var tur_cyl := CylinderMesh.new(); tur_cyl.top_radius = 1.1; tur_cyl.bottom_radius = 1.35; tur_cyl.height = 0.75; tur_cyl.radial_segments = 12
	turret.mesh = tur_cyl; turret.position = Vector3(0, 1.65, 0.2); turret.material_override = green
	root.add_child(turret)

	# Ствол
	var barrel := MeshInstance3D.new()
	var b_cyl := CylinderMesh.new(); b_cyl.top_radius = 0.11; b_cyl.bottom_radius = 0.14; b_cyl.height = 3.8
	barrel.mesh = b_cyl; barrel.rotation_degrees.x = 90
	barrel.position = Vector3(0, 1.65, -2.5); barrel.material_override = green
	root.add_child(barrel)

	return root


static func _build_target_cruiser() -> Node3D:
	var ship := _build_warship_launcher()
	ship.name = "TargetCruiser"
	ship.scale = Vector3(1.5, 1.5, 1.5)
	return ship


static func _build_target_base() -> Node3D:
	var root := Node3D.new()
	root.name = "TargetBase"
	var concrete := _mat(Color(0.55, 0.54, 0.50), 0.1, 0.85)
	var red_accent := _mat(Color(0.8, 0.2, 0.15), 0.3, 0.4)

	# Главный бункер
	var bunker := MeshInstance3D.new()
	var b_box := BoxMesh.new(); b_box.size = Vector3(10.0, 4.0, 8.0)
	bunker.mesh = b_box; bunker.position.y = 2.0; bunker.material_override = concrete
	root.add_child(bunker)

	# Купол радара
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new(); sph.radius = 2.2
	dome.mesh = sph; dome.position = Vector3(-3.0, 4.5, 0); dome.material_override = red_accent
	root.add_child(dome)

	# Топливные резервуары
	for x_off in [3.5, 6.2]:
		var tank := MeshInstance3D.new()
		var cyl := CylinderMesh.new(); cyl.top_radius = 1.4; cyl.bottom_radius = 1.4; cyl.height = 3.2
		tank.mesh = cyl; tank.position = Vector3(x_off, 1.6, -2.5); tank.material_override = concrete
		root.add_child(tank)

	return root
