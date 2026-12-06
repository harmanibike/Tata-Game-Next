extends Node3D

const TEAM_BLUE := 0
const TEAM_RED := 1
const HERO_COUNT := 5

var heroes: Array[Dictionary] = []
var arena_size := Vector2(34.0, 22.0)
var hud: Label
var match_time := 0.0

func _ready() -> void:
	_build_world()
	_build_hud()
	_spawn_teams()
	_update_hud()

func _build_world() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = arena_size
	ground.mesh = plane
	ground.position.y = -0.15
	ground.material_override = _mat(Color(0.12, 0.28, 0.18))
	add_child(ground)

	var lane := MeshInstance3D.new()
	var lane_mesh := BoxMesh.new()
	lane_mesh.size = Vector3(5.0, 0.08, 22.0)
	lane.mesh = lane_mesh
	lane.position.y = -0.08
	lane.material_override = _mat(Color(0.42, 0.39, 0.31))
	add_child(lane)

	_add_base(Vector3(-14, 0.0, 0.0), TEAM_BLUE)
	_add_base(Vector3(14, 0.0, 0.0), TEAM_RED)
	_add_turret(Vector3(-8, 0.0, 0.0), TEAM_BLUE)
	_add_turret(Vector3(8, 0.0, 0.0), TEAM_RED)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -25, 0)
	light.light_energy = 1.25
	add_child(light)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 23, 25)
	camera.rotation_degrees = Vector3(-42, 0, 0)
	camera.current = true
	camera.fov = 55
	add_child(camera)

func _spawn_teams() -> void:
	for i in range(HERO_COUNT):
		var z := float(i - 2) * 2.2
		_spawn_hero(TEAM_BLUE, Vector3(-10.0, 0.7, z), i == 0, i)
		_spawn_hero(TEAM_RED, Vector3(10.0, 0.7, z), false, i)

func _spawn_hero(team: int, pos: Vector3, is_player: bool, index: int) -> void:
	var body := CharacterBody3D.new()
	body.name = ("Blue" if team == TEAM_BLUE else "Red") + "_Hero_" + str(index + 1)
	body.position = pos
	var mesh := MeshInstance3D.new()
	var sphere := CapsuleMesh.new()
	sphere.radius = 0.48
	sphere.height = 1.4
	mesh.mesh = sphere
	mesh.material_override = _mat(Color(0.12, 0.48, 1.0) if team == TEAM_BLUE else Color(0.9, 0.16, 0.14))
	body.add_child(mesh)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.48
	shape.height = 1.4
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	heroes.append({"node": body, "team": team, "player": is_player, "hp": 100.0, "attack_cd": 0.0, "index": index})

func _add_base(pos: Vector3, team: int) -> void:
	var base := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.5
	mesh.bottom_radius = 1.8
	mesh.height = 1.1
	base.mesh = mesh
	base.position = pos + Vector3(0, 0.55, 0)
	base.material_override = _mat(Color(0.08, 0.35, 0.95) if team == TEAM_BLUE else Color(0.75, 0.08, 0.08))
	add_child(base)

func _add_turret(pos: Vector3, team: int) -> void:
	var turret := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.55
	mesh.bottom_radius = 0.8
	mesh.height = 2.2
	turret.mesh = mesh
	turret.position = pos + Vector3(0, 1.1, 0)
	turret.material_override = _mat(Color(0.25, 0.55, 1.0) if team == TEAM_BLUE else Color(1.0, 0.3, 0.22))
	add_child(turret)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(18, 16)
	hud.add_theme_font_size_override("font_size", 24)
	hud.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud)

func _process(delta: float) -> void:
	match_time += delta
	for hero in heroes:
		if hero["player"]:
			_player_move(hero, delta)
		else:
			_ai_move(hero, delta)
	_update_hud()

func _player_move(hero: Dictionary, delta: float) -> void:
	var input := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)
	if input.length() > 1.0:
		input = input.normalized()
	var body: CharacterBody3D = hero["node"]
	body.position += Vector3(input.x, 0, input.y) * 5.5 * delta
	body.position.x = clampf(body.position.x, -15.5, 15.5)
	body.position.z = clampf(body.position.z, -9.5, 9.5)

func _ai_move(hero: Dictionary, delta: float) -> void:
	var body: CharacterBody3D = hero["node"]
	var target_x := 10.0 if hero["team"] == TEAM_BLUE else -10.0
	var enemy := _nearest_enemy(hero)
	if enemy != null:
		var enemy_body: Node3D = enemy["node"]
		var distance := body.position.distance_to(enemy_body.position)
		if distance > 1.8:
			var direction := (enemy_body.position - body.position).normalized()
			body.position += direction * 2.1 * delta
		else:
			hero["attack_cd"] = maxf(0.0, float(hero["attack_cd"]) - delta)
			if hero["attack_cd"] <= 0.0:
				enemy["hp"] = maxf(0.0, float(enemy["hp"]) - 8.0)
				hero["attack_cd"] = 1.2
	else:
		body.position.x = move_toward(body.position.x, target_x, 1.5 * delta)

func _nearest_enemy(hero: Dictionary) -> Variant:
	var best: Dictionary = {}
	var best_distance := 9999.0
	var body: Node3D = hero["node"]
	for other in heroes:
		if other["team"] == hero["team"] or float(other["hp"]) <= 0.0:
			continue
		var distance := body.position.distance_to((other["node"] as Node3D).position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best if not best.is_empty() else null

func _update_hud() -> void:
	if hud == null:
		return
	var blue_alive := 0
	var red_alive := 0
	for hero in heroes:
		if float(hero["hp"]) > 0.0:
			if hero["team"] == TEAM_BLUE:
				blue_alive += 1
			else:
				red_alive += 1
	hud.text = "TATA MOBA 5v5   |   BIRU %d/5   MERAH %d/5\nGerak: tombol panah / WASD   |   Tahap: prototipe arena 3D" % [blue_alive, red_alive]

func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
