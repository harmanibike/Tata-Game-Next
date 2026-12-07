extends Node3D

const BLUE := 0
const RED := 1
const HEROES_PER_TEAM := 5
const HERO_MAX_HP := 400.0
const HERO_MAX_LEVEL := 15
const HERO_BASE_GOLD := 300
const HERO_ITEM_SLOT_COUNT := 6
const ITEM_CATALOG := [
	{"id":"blade","name":"Pedang Baja","price":260,"desc":"Attack +12%","attack":0.12},
	{"id":"armor","name":"Zirah Pelindung","price":240,"desc":"Defense +18","defense":18.0},
	{"id":"arcane","name":"Tongkat Arcane","price":280,"desc":"Magic +15%","magic":0.15},
	{"id":"boots","name":"Sepatu Gesit","price":220,"desc":"Gerak +12%","movement":0.12},
	{"id":"vitality","name":"Kristal Vitalitas","price":250,"desc":"HP Maks +120","health":120.0},
	{"id":"haste","name":"Sarung Tangan Haste","price":300,"desc":"Kecepatan serang +10%","haste":0.10}
]
const HERO_RESPAWN_TIME := 30.0
const MINION_MAX_HP := 90.0
const NEXUS_REGEN_PER_SECOND := 1.5

var battlefield_root: Node3D
var heroes: Array[Dictionary] = []
var minions: Array[Dictionary] = []
var lane_wall_segments: Array[Dictionary] = []
var neutral_monsters: Array[Dictionary] = []
var turrets: Array[Dictionary] = []
var structures: Array[Dictionary] = []
var joystick_vector := Vector2.ZERO
var joystick_smoothed := Vector2.ZERO
var joystick_touch := -1
var joystick_knob: Panel
var joystick_center := Vector2(83.0, 83.0)
var attack_requested := false
var skill_requested := false
var ultimate_requested := false
var ultimate_button: Button
var recall_button: Button
var recall_requested := false
const RECALL_CHANNEL_TIME := 3.5
const RECALL_COOLDOWN := 45.0
const ARENA_SCALE := 1.55
const ARENA_HALF_EXTENT := 21.0 * ARENA_SCALE
const BASE_HEAL_RADIUS := 4.8 * ARENA_SCALE
const BASE_HEAL_PER_SECOND := 18.0
var match_seconds := 0.0
var wave_timer := 4.0
var hud: Label
var status_label: Label
var player_hp_bar: ProgressBar
var progression_label: Label
var item_slots_label: Label
var shop_panel: PanelContainer
var shop_status_label: Label
var shop_button: Button
var joystick_area: Control
var attack_button: Button
var skill_button: Button
var game_over := false
var result_overlay: Control
var battlefield_camera: Camera3D
var boot_overlay: CanvasLayer
var boot_status_label: Label
var active_touches: Dictionary = {}
var pinch_start_distance := 0.0
var pinch_start_fov := 36.0
var camera_pan_touch := -1
var camera_pan_last := Vector2.ZERO
var camera_pan_offset := Vector3.ZERO
var camera_pan_mouse := false
var camera_target_fov := 36.0
var camera_buttons: Array[Button] = []
var minimap_control: TacticalMinimap
var lane_dirt_material: StandardMaterial3D
var forest_grass_material: StandardMaterial3D
var stone_surface_material: StandardMaterial3D
var rock_surface_material: StandardMaterial3D
var lane_shoulder_material: StandardMaterial3D
var foliage_surface_materials: Dictionary = {}
var bark_surface_material: StandardMaterial3D
var organic_mesh_cache: Dictionary = {}
var player_attack_ring: MeshInstance3D
var enemy_fog_overlay: MeshInstance3D
var enemy_area_revealed := false
var fog_last_player_cell := Vector2i(-999, -999)
var fog_last_destroyed_turrets := -1
const HERO_VISION_RADIUS := 8.0
const DESTROYED_TURRET_VISION_RADIUS := 5.6
const FOG_TILE_SIZE := 1.25
const TURRET_ATTACK_RANGE := 5.5
const PLAYER_BASIC_ATTACK_RANGE := 3.8
const CAMERA_FOLLOW_OFFSET := Vector3(20.0, 35.0, 20.0)
const CAMERA_INTRO_DURATION := 2.8
var camera_intro_elapsed := 0.0
const CAMERA_PAN_SPEED := 0.045
const CAMERA_PAN_LIMIT := 21.0 * ARENA_SCALE
const MIN_CAMERA_FOV := 24.0
const MAX_CAMERA_FOV := 72.0

class TacticalMinimap extends Control:
	const MAP_HALF_EXTENT := 32.55
	var game: Node

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.055, 0.075, 0.92), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.68, 0.79, 0.86, 0.95), false, 2.0)
		if game == null:
			return
		for lane_id in range(3):
			var points: Array[Vector3] = game._sample_smooth_lane_points(game._lane_points(lane_id))
			var line := PackedVector2Array()
			for point in points:
				line.append(_map_point(point * game.ARENA_SCALE))
			draw_polyline(line, Color(0.66, 0.62, 0.49, 0.95), 3.2, true)
		if not game.enemy_area_revealed:
			var fog := PackedVector2Array([
				_map_point(Vector3(21.0, 0.0, -21.0) * game.ARENA_SCALE),
				_map_point(Vector3(21.0, 0.0, 21.0) * game.ARENA_SCALE),
				_map_point(Vector3(-21.0, 0.0, -21.0) * game.ARENA_SCALE)
			])
			draw_colored_polygon(fog, Color(0.008, 0.014, 0.024, 0.98))
			var reveal_scale := (size.x - 10.0) / (MAP_HALF_EXTENT * 2.0)
			var player_local: Variant = game._get_player_vision_position()
			if player_local != null:
				draw_circle(_map_point(player_local * game.ARENA_SCALE), game.HERO_VISION_RADIUS * game.ARENA_SCALE * reveal_scale, Color(0.025, 0.055, 0.075, 0.28))
			for destroyed_turret in game.turrets:
				if int(destroyed_turret.get("team", 0)) == 1 and float(destroyed_turret.get("hp", 0.0)) <= 0.0:
					var destroyed_node := destroyed_turret.get("node") as Node3D
					if destroyed_node != null:
						draw_circle(_map_point(destroyed_node.global_position), game.DESTROYED_TURRET_VISION_RADIUS * game.ARENA_SCALE * reveal_scale, Color(0.025, 0.055, 0.075, 0.28))
		var blue_base := _map_point(Vector3(-15.0, 0.0, 15.0) * game.ARENA_SCALE)
		var red_base := _map_point(Vector3(15.0, 0.0, -15.0) * game.ARENA_SCALE)
		draw_circle(blue_base, 6.0, Color(0.16, 0.55, 1.0))
		if game._is_world_position_visible(Vector3(15.0, 0.0, -15.0) * game.ARENA_SCALE):
			draw_circle(red_base, 6.0, Color(1.0, 0.24, 0.17))
		for structure in game.structures:
			if float(structure.get("hp", 0.0)) <= 0.0:
				continue
			var node := structure.get("node") as Node3D
			if node != null and node.visible and game._is_world_position_visible(node.global_position):
				draw_circle(_map_point(node.global_position), 3.7, Color(0.28, 0.82, 1.0) if int(structure.get("team", 0)) == 0 else Color(1.0, 0.48, 0.34))
		for turret in game.turrets:
			if float(turret.get("hp", 0.0)) <= 0.0:
				continue
			var node := turret.get("node") as Node3D
			if node != null and node.visible and game._is_world_position_visible(node.global_position):
				draw_rect(Rect2(_map_point(node.global_position) - Vector2(2.5, 2.5), Vector2(5, 5)), Color(0.55, 0.88, 1.0) if int(turret.get("team", 0)) == 0 else Color(1.0, 0.62, 0.48), true)
		for monster in game.neutral_monsters:
			if float(monster.get("hp", 0.0)) > 0.0:
				var node := monster.get("node") as Node3D
				if node != null and node.visible and game._is_world_position_visible(node.global_position):
					draw_circle(_map_point(node.global_position), 2.8, Color(0.75, 0.85, 0.35))
		for minion in game.minions:
			if float(minion.get("hp", 0.0)) > 0.0:
				var node := minion.get("node") as Node3D
				if node != null and node.visible and game._is_world_position_visible(node.global_position):
					draw_circle(_map_point(node.global_position), 1.7, Color(0.30, 0.72, 1.0) if int(minion.get("team", 0)) == 0 else Color(1.0, 0.38, 0.30))
		for hero in game.heroes:
			if float(hero.get("hp", 0.0)) > 0.0:
				var node := hero.get("node") as Node3D
				if node != null and node.visible and game._is_world_position_visible(node.global_position):
					draw_circle(_map_point(node.global_position), 3.1, Color(0.25, 0.95, 1.0) if int(hero.get("team", 0)) == 0 else Color(1.0, 0.35, 0.27))
		draw_string(ThemeDB.fallback_font, Vector2(5, 12), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.96, 1.0))
	func _map_point(world: Vector3) -> Vector2:
		return Vector2(
			5.0 + (world.x + MAP_HALF_EXTENT) / (MAP_HALF_EXTENT * 2.0) * (size.x - 10.0),
			size.y - 5.0 - (world.z + game.ARENA_HALF_EXTENT) / (game.ARENA_HALF_EXTENT * 2.0) * (size.y - 10.0)
		)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			game._set_camera_focus(_world_point(event.position))
			accept_event()
		elif event is InputEventScreenTouch and event.pressed:
			game._set_camera_focus(_world_point(event.position))
			accept_event()

	func _world_point(local_point: Vector2) -> Vector3:
		var x_ratio := clampf((local_point.x - 5.0) / maxf(size.x - 10.0, 1.0), 0.0, 1.0)
		var z_ratio := clampf(1.0 - (local_point.y - 5.0) / maxf(size.y - 10.0, 1.0), 0.0, 1.0)
		return Vector3(lerpf(-MAP_HALF_EXTENT, MAP_HALF_EXTENT, x_ratio), 0.0, lerpf(-MAP_HALF_EXTENT, MAP_HALF_EXTENT, z_ratio))

func _ready() -> void:
	_show_boot_screen("TATA MOBA\nMemulai aplikasi...")
	call_deferred("_initialize_game")

func _show_boot_screen(message: String) -> void:
	boot_overlay = CanvasLayer.new()
	boot_overlay.name = "BootDiagnosticLayer"
	boot_overlay.layer = 100
	add_child(boot_overlay)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.055, 0.10, 0.16, 1.0)
	boot_overlay.add_child(background)
	boot_status_label = Label.new()
	boot_status_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boot_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boot_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boot_status_label.add_theme_font_size_override("font_size", 28)
	boot_status_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	boot_status_label.text = message
	background.add_child(boot_status_label)

func _set_boot_stage(message: String):
	if boot_status_label != null:
		boot_status_label.text = "TATA MOBA\n" + message
	await get_tree().process_frame

func _initialize_game() -> void:
	await _set_boot_stage("Menyiapkan arena...")
	battlefield_root = Node3D.new()
	battlefield_root.name = "DiagonalBattlefield"
	# Keep arena coordinates in their authored world orientation. The 45-degree
	# diamond presentation is produced by the camera azimuth, not by rotating
	# the root (which previously collapsed the two base corners onto one axis).
	battlefield_root.rotation_degrees.y = 0.0
	battlefield_root.scale = Vector3.ONE * ARENA_SCALE
	add_child(battlefield_root)
	await _set_boot_stage("Menyiapkan kamera...")
	_build_camera()
	await _set_boot_stage("Menyiapkan antarmuka...")
	_build_ui()
	await _set_boot_stage("Membuat battlefield...")
	_build_arena()
	await _set_boot_stage("Memuat area jungle...")
	_build_jungle_camps()
	await _set_boot_stage("Membuat markas...")
	_build_bases()
	await _set_boot_stage("Menempatkan turret...")
	_build_turrets()
	_build_enemy_fog()
	await _set_boot_stage("Memunculkan hero...")
	_spawn_teams()
	await _set_boot_stage("Memunculkan minion...")
	_spawn_wave()
	await _set_boot_stage("Pertandingan siap!")
	if boot_overlay != null:
		boot_overlay.queue_free()
		boot_overlay = null

func _process(delta: float) -> void:
	if game_over:
		return
	match_seconds += delta
	joystick_smoothed = joystick_smoothed.lerp(joystick_vector, 1.0 - exp(-delta * 22.0))
	if joystick_knob != null:
		joystick_knob.position = joystick_center - joystick_knob.size * 0.5 + joystick_smoothed * 38.0
	wave_timer -= delta
	if wave_timer <= 0.0:
		_spawn_wave()
		wave_timer = 18.0
	_update_heroes(delta)
	_update_camera_follow(delta)
	_update_minions(delta)
	_update_turrets(delta)
	_update_nexus_regeneration(delta)
	_update_enemy_fog()
	_update_unit_health_bars()
	if minimap_control != null:
		minimap_control.queue_redraw()
	_check_match_end()
	_update_ui()


func _build_arena() -> void:
	# Broad, landscape-oriented three-lane arena with diagonal bases.
	_add_box("Outer battlefield ground", Vector3(0, -0.34, 0), Vector3(42, 0.65, 42), Color(0.075, 0.14, 0.085))
	_add_box("Stone arena rim", Vector3(0, 0.005, 0), Vector3(40.8, 0.16, 40.8), Color(0.24, 0.29, 0.24))
	var inner_grass := _add_box("Inner grass", Vector3(0, 0.105, 0), Vector3(39.8, 0.08, 39.8), Color(0.13, 0.24, 0.12))
	inner_grass.material_override = _forest_grass_material()
	# Three separate diagonal routes: Gold (lower), Mid and EXP (upper).
	# Three parallel routes run diagonally between separate gates at each base.
	# Draw the same canonical paths used by minion movement and turret placement.
	_add_lane_path("Gold Lane", _lane_points(0), 6.0, Color(0.48,0.43,0.34))
	_add_lane_path("Mid Lane", _lane_points(1), 6.0, Color(0.55,0.50,0.40))
	_add_lane_path("EXP Lane", _lane_points(2), 6.0, Color(0.48,0.43,0.34))
	# Winding river crosses the three routes; stone bridges mark crossings.
	var river: Array[Vector3] = [
		Vector3(-17,0.14,-17), Vector3(-12,0.14,-11), Vector3(-7,0.14,-6),
		Vector3(0,0.14,0), Vector3(7,0.14,6), Vector3(12,0.14,11),
		Vector3(17,0.14,17)
	]
	_add_lane_path("River channel", river, 2.5, Color(0.035,0.20,0.28))
	var water: Array[Vector3] = river.duplicate()
	for p in water:
		p.y = 0.22
	_add_lane_path("River water", water, 1.9, Color(0.045,0.40,0.62))
	# Low atmospheric mist floats above the river and jungle; kept separate from
	# Fog of War so gameplay visibility rules remain unchanged.
	for mist_pos in [Vector3(-9,0.27,-8), Vector3(-4,0.27,-3), Vector3(5,0.27,4), Vector3(10,0.27,9)]:
		_add_ambient_mist(mist_pos, Vector2(4.8, 2.4), PI / 4.0, 0.72)
	for mist_pos in [Vector3(-14,0.25,4), Vector3(-9,0.25,-13), Vector3(-5,0.25,11), Vector3(14,0.25,-4), Vector3(9,0.25,13), Vector3(5,0.25,-11)]:
		_add_ambient_mist(mist_pos, Vector2(4.2, 3.0), 0.0, 0.48)
	# Bridges align with each lane's actual river crossing after widening.
	for bridge_pos in [Vector3(-12,0.34,-12), Vector3(0,0.34,0), Vector3(12,0.34,12)]:
		var bridge := _add_box("Stone bridge", bridge_pos, Vector3(5.8,0.22,3.4), Color(0.66,0.61,0.49))
		bridge.rotation.y = PI / 4.0
	# Low stone parapets separate the lanes while leaving each bridge and base gate open.
	_add_lane_border_walls(_lane_points(0), 6.0, "Gold")
	_add_lane_border_walls(_lane_points(1), 6.0, "Mid")
	_add_lane_border_walls(_lane_points(2), 6.0, "EXP")
	# Lane-side brush and stone clusters create recognizable jungle corridors.
	for side in [-1.0,1.0]:
		for i in range(5):
			var p := Vector3(side * (5.5 + float(i % 2) * 2.0), 0.16, -13.0 + float(i) * 6.0)
			var brush_patch := _add_box("Jungle brush patch", p, Vector3(3.0,0.10,2.4), Color(0.045,0.14,0.065))
			brush_patch.material_override = _forest_grass_material()
			var jungle_boulder := _add_cylinder("Jungle boulder", p + Vector3(side*1.8,0.42,1.0), 0.62, 0.82, Color(0.34,0.37,0.30))
			jungle_boulder.material_override = _rock_surface_material()
	# Dense but lightweight tree clusters frame the jungle and outer edges.
	var tree_positions: Array[Vector3] = [
		Vector3(-17,0.0,5), Vector3(-15,0.0,1), Vector3(-13,0.0,-4),
		Vector3(-8,0.0,-16), Vector3(-3,0.0,-17), Vector3(4,0.0,-16),
		Vector3(17,0.0,-5), Vector3(15,0.0,-1), Vector3(13,0.0,4),
		Vector3(8,0.0,16), Vector3(3,0.0,17), Vector3(-4,0.0,16),
		Vector3(-11,0.0,-12), Vector3(11,0.0,-12),
		Vector3(-11,0.0,12), Vector3(11,0.0,12)
	]
	for i in range(tree_positions.size()):
		_add_jungle_tree(tree_positions[i], 0.85 + float(i % 3) * 0.16)
	# Varied boulders, pebble groups and undergrowth break up the flat grass.
	var rock_positions: Array[Vector3] = [
		Vector3(-14,0,9), Vector3(-10,0,-10), Vector3(-4,0,-13),
		Vector3(10,0,-9), Vector3(14,0,-7), Vector3(12,0,10),
		Vector3(5,0,14), Vector3(-9,0,13), Vector3(-3,0,8),
		Vector3(8,0,3), Vector3(-15,0,-2), Vector3(15,0,2)
	]
	for i in range(rock_positions.size()):
		_add_rock(rock_positions[i], 0.55 + float(i % 3) * 0.22, Color(0.31,0.34,0.31) if i % 2 == 0 else Color(0.39,0.36,0.29))
	for bush_pos in [Vector3(-12,0,5), Vector3(-6,0,-12), Vector3(6,0,-12), Vector3(12,0,-4), Vector3(12,0,6), Vector3(5,0,12), Vector3(-5,0,12), Vector3(-12,0,-5)]:
		_add_bush(bush_pos, 0.9)
	# Extra ambush-brush pockets mark jungle rotation routes; all stay off the minion lanes.
	for brush_pos in [
		Vector3(-11,0,-9), Vector3(-10,0,3), Vector3(-3,0,-15),
		Vector3(11,0,9), Vector3(10,0,-3), Vector3(3,0,15)
	]:
		_add_bush(brush_pos, 1.12)
		_add_rock(brush_pos + Vector3(1.35,0,0.85), 0.42, Color(0.30,0.34,0.28))
	# Stone outcrops and rune markers make the lanes and river crossings readable.
	for marker in [Vector3(-6,0.18,-6), Vector3(0,0.18,0), Vector3(6,0.18,6)]:
		_add_cylinder("River crossing rune", marker + Vector3(0,0.13,0), 0.52, 0.10, Color(0.28,0.68,0.78))
	# Low perimeter outcrops make the battlefield feel like a bounded arena island.
	# Gaps remain clear beside the outer lanes so minions and heroes are never obstructed.
	# Organic perimeter ramparts: irregular stone clusters replace the old rectangular blocks.
	# Small gaps and layered stones create a broken natural silhouette while preserving the arena boundary look.
	for side in [-1.0, 1.0]:
		for edge_index in range(5):
			var edge_offset := -15.0 + float(edge_index) * 7.5
			for stone_index in range(4):
				var along := (float(stone_index) - 1.5) * 1.12
				var stone_height := 0.42 + float((edge_index + stone_index) % 3) * 0.13
				_add_perimeter_stone(Vector3(side * (20.15 + float(stone_index % 2) * 0.18), 0.18 + stone_height * 0.34, edge_offset + along), Vector3(0.72 + float(stone_index % 2) * 0.18, stone_height, 0.78 + float((edge_index + stone_index) % 2) * 0.22), edge_index * 11 + stone_index)
				_add_perimeter_stone(Vector3(edge_offset + along, 0.18 + stone_height * 0.30, side * (20.15 + float((stone_index + 1) % 2) * 0.18)), Vector3(0.78 + float(stone_index % 2) * 0.18, stone_height * 0.88, 0.72 + float((edge_index + stone_index) % 2) * 0.22), edge_index * 17 + stone_index)
			if edge_index % 2 == 0:
				_add_perimeter_root(Vector3(side * 19.8, 0.16, edge_offset - 1.1), Vector3(side * 18.9, 0.13, edge_offset - 2.0), 0.18)
				_add_perimeter_root(Vector3(edge_offset - 1.0, 0.16, side * 19.8), Vector3(edge_offset - 2.0, 0.13, side * 18.9), 0.16)
	# Trees grow along the outside rim, framing the battlefield without closing lane gates.
	for side in [-1.0, 1.0]:
		for tree_offset in [-13.0, -6.5, 6.5, 13.0]:
			_add_jungle_tree(Vector3(side * 19.25, 0.0, tree_offset), 0.92)
			_add_jungle_tree(Vector3(tree_offset, 0.0, side * 19.25), 0.92)
	# Team base platforms sit at opposite diagonal corners.
	_add_cylinder("Blue base platform", Vector3(-15,0.20,15), 3.5, 0.38, Color(0.10,0.28,0.53))
	_add_cylinder("Red base platform", Vector3(15,0.20,-15), 3.5, 0.38, Color(0.52,0.18,0.14))
	_add_base_gate(Vector3(-15,0.45,15), Color(0.18,0.52,0.95))
	_add_base_gate(Vector3(15,0.45,-15), Color(0.95,0.30,0.20))
	# Distinctive crystal gardens make each team base readable from the overview.
	_add_base_crystal_garden(Vector3(-15,0.0,15), Color(0.18,0.58,1.0))
	_add_base_crystal_garden(Vector3(15,0.0,-15), Color(1.0,0.30,0.20))
	# Small neutral rune beacons provide visual landmarks without blocking lane traffic.
	for lane_id in range(3):
		var lane_points := _lane_points(lane_id)
		for point_index in [2, 5]:
			_add_lane_beacon(lane_points[point_index], Color(0.30,0.68,0.72))
	# Scattered ground accents soften the large grass areas while keeping paths clear.
	for detail_pos in [
		Vector3(-9,0.14,4), Vector3(-4,0.14,10), Vector3(4,0.14,8),
		Vector3(9,0.14,3), Vector3(8,0.14,-5), Vector3(3,0.14,-11),
		Vector3(-8,0.14,-5), Vector3(-10,0.14,-1)
	]:
		_add_ground_fern(detail_pos)

func _make_surface_noise(frequency: float, octaves: int, normal_map: bool = false) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.1
	noise.fractal_gain = 0.48
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	texture.as_normal_map = normal_map
	texture.bump_strength = 0.22
	return texture

func _lane_dirt_material() -> StandardMaterial3D:
	if lane_dirt_material != null:
		return lane_dirt_material
	lane_dirt_material = StandardMaterial3D.new()
	lane_dirt_material.albedo_color = Color(0.70, 0.54, 0.35)
	lane_dirt_material.albedo_texture = _make_surface_noise(0.14, 5)
	lane_dirt_material.normal_enabled = true
	lane_dirt_material.normal_texture = _make_surface_noise(0.14, 5, true)
	lane_dirt_material.uv1_scale = Vector3(2.2, 1.0, 2.2)
	lane_dirt_material.roughness = 0.96
	lane_dirt_material.metallic = 0.0
	return lane_dirt_material

func _lane_shoulder_surface_material() -> StandardMaterial3D:
	if lane_shoulder_material != null:
		return lane_shoulder_material
	lane_shoulder_material = StandardMaterial3D.new()
	lane_shoulder_material.albedo_color = Color(0.43, 0.34, 0.23)
	lane_shoulder_material.albedo_texture = _make_surface_noise(0.11, 4)
	lane_shoulder_material.normal_enabled = true
	lane_shoulder_material.normal_texture = _make_surface_noise(0.11, 4, true)
	lane_shoulder_material.uv1_scale = Vector3(2.2, 1.0, 2.2)
	lane_shoulder_material.roughness = 1.0
	return lane_shoulder_material

func _forest_grass_material() -> StandardMaterial3D:
	if forest_grass_material != null:
		return forest_grass_material
	forest_grass_material = StandardMaterial3D.new()
	forest_grass_material.albedo_color = Color(0.25, 0.39, 0.16)
	forest_grass_material.albedo_texture = _make_surface_noise(0.22, 5)
	forest_grass_material.normal_enabled = true
	forest_grass_material.normal_texture = _make_surface_noise(0.22, 5, true)
	forest_grass_material.uv1_scale = Vector3(2.8, 1.0, 2.8)
	forest_grass_material.roughness = 1.0
	forest_grass_material.metallic = 0.0
	return forest_grass_material

func _stone_surface_material() -> StandardMaterial3D:
	if stone_surface_material != null:
		return stone_surface_material
	stone_surface_material = StandardMaterial3D.new()
	stone_surface_material.albedo_color = Color(0.64, 0.63, 0.58)
	stone_surface_material.albedo_texture = _make_surface_noise(0.18, 5)
	stone_surface_material.normal_enabled = true
	stone_surface_material.normal_texture = _make_surface_noise(0.18, 5, true)
	stone_surface_material.uv1_scale = Vector3(2.4, 1.0, 2.4)
	stone_surface_material.roughness = 0.94
	stone_surface_material.metallic = 0.0
	return stone_surface_material

func _rock_surface_material() -> StandardMaterial3D:
	if rock_surface_material != null:
		return rock_surface_material
	rock_surface_material = StandardMaterial3D.new()
	rock_surface_material.albedo_color = Color(0.48, 0.47, 0.43)
	rock_surface_material.albedo_texture = _make_surface_noise(0.22, 5)
	rock_surface_material.normal_enabled = true
	rock_surface_material.normal_texture = _make_surface_noise(0.22, 5, true)
	rock_surface_material.uv1_scale = Vector3(1.8, 1.8, 1.8)
	rock_surface_material.roughness = 0.99
	return rock_surface_material

func _foliage_surface_material(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html(false)
	if foliage_surface_materials.has(key):
		return foliage_surface_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = _make_surface_noise(0.20, 4)
	material.normal_enabled = true
	material.normal_texture = _make_surface_noise(0.20, 4, true)
	material.uv1_scale = Vector3(1.8, 1.0, 1.8)
	material.roughness = 1.0
	foliage_surface_materials[key] = material
	return material

func _bark_surface_material() -> StandardMaterial3D:
	if bark_surface_material != null:
		return bark_surface_material
	bark_surface_material = StandardMaterial3D.new()
	bark_surface_material.albedo_color = Color(0.29, 0.19, 0.11)
	bark_surface_material.albedo_texture = _make_surface_noise(0.28, 4)
	bark_surface_material.normal_enabled = true
	bark_surface_material.normal_texture = _make_surface_noise(0.28, 4, true)
	bark_surface_material.uv1_scale = Vector3(1.0, 2.2, 1.0)
	bark_surface_material.roughness = 1.0
	return bark_surface_material

func _create_organic_lane_mesh(a: Vector3, b: Vector3, width: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var delta := b - a
	var length := delta.length()
	var direction := delta.normalized()
	var side := Vector3(direction.z, 0.0, -direction.x)
	var subdivisions := maxi(8, int(length * 1.8))
	for step in range(subdivisions + 1):
		var t := float(step) / float(subdivisions)
		var center := a.lerp(b, t)
		var edge_noise := sin(float(step) * 2.37) * 0.13 + sin(float(step) * 0.91 + 1.4) * 0.08
		var half_width := width * 0.5 + edge_noise
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(1.0, t * length / 2.2))
		surface.add_vertex(center + side * half_width + Vector3(0, 0.018, 0))
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(0.0, t * length / 2.2))
		surface.add_vertex(center - side * half_width + Vector3(0, 0.018, 0))
	return surface.commit()

func _sample_smooth_lane_points(points: Array[Vector3]) -> Array[Vector3]:
	var sampled: Array[Vector3] = []
	var subdivisions := 12
	for segment_index in range(points.size() - 1):
		var p0 := points[maxi(segment_index - 1, 0)]
		var p1 := points[segment_index]
		var p2 := points[segment_index + 1]
		var p3 := points[mini(segment_index + 2, points.size() - 1)]
		for step in range(subdivisions):
			var t := float(step) / float(subdivisions)
			var t2 := t * t
			var t3 := t2 * t
			var point := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			sampled.append(point)
	sampled.append(points[points.size() - 1])
	return sampled

func _create_smooth_lane_mesh(points: Array[Vector3], width: float, y_offset: float) -> ArrayMesh:
	# The mesh and unit navigation share the same Catmull-Rom samples.
	var sampled := _sample_smooth_lane_points(points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var travelled := 0.0
	for i in range(sampled.size()):
		var previous := sampled[maxi(i - 1, 0)]
		var next := sampled[mini(i + 1, sampled.size() - 1)]
		var tangent := next - previous
		tangent.y = 0.0
		tangent = tangent.normalized()
		var side := Vector3(tangent.z, 0.0, -tangent.x)
		if i > 0:
			travelled += sampled[i - 1].distance_to(sampled[i])
		var center := sampled[i] + Vector3(0.0, y_offset, 0.0)
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(1.0, travelled / 2.2))
		surface.add_vertex(center + side * (width * 0.5))
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(0.0, travelled / 2.2))
		surface.add_vertex(center - side * (width * 0.5))
	return surface.commit()

func _add_lane_border_walls(points: Array[Vector3], lane_width: float, lane_name: String) -> void:
	# Short stone wall modules follow the exact smoothed lane edges. The gaps
	# at the river crossing and near both bases preserve bridges and gate access.
	var sampled := _sample_smooth_lane_points(points)
	var total_length := 0.0
	for i in range(sampled.size() - 1):
		total_length += sampled[i].distance_to(sampled[i + 1])
	var travelled := 0.0
	var last_built_distance := -2.0
	var wall_index := 0
	var wall_width := 0.52
	var wall_height := 0.72
	var wall_offset := lane_width * 0.5 + 0.55
	for i in range(1, sampled.size() - 1):
		travelled += sampled[i - 1].distance_to(sampled[i])
		if travelled < total_length * 0.20 or travelled > total_length * 0.80:
			continue
		if absf(travelled - total_length * 0.5) < 3.35:
			continue
		if travelled - last_built_distance < 1.28:
			continue
		var tangent := sampled[i + 1] - sampled[i - 1]
		tangent.y = 0.0
		tangent = tangent.normalized()
		var side := Vector3(tangent.z, 0.0, -tangent.x)
		var segment_length := sampled[i - 1].distance_to(sampled[i + 1]) + 0.10
		var angle := atan2(tangent.x, tangent.z)
		for side_sign in [-1.0, 1.0]:
			var wall_center: Vector3 = sampled[i] + side * side_sign * wall_offset
			lane_wall_segments.append({"center": wall_center, "tangent": tangent, "half_length": segment_length * 0.5 + 0.12, "half_width": 0.48})
			var stone := MeshInstance3D.new()
			stone.name = lane_name + " Organic lane boundary rock"
			stone.mesh = _organic_sphere_mesh(0.13, wall_index + (0 if side_sign < 0.0 else 4))
			stone.scale = Vector3(wall_width * 0.92, wall_height * 0.76, segment_length * 0.62)
			stone.position = wall_center + Vector3(0.0, 0.18 + wall_height * 0.43, 0.0)
			stone.rotation.y = angle
			stone.material_override = _stone_surface_material()
			battlefield_root.add_child(stone)
			var cap := MeshInstance3D.new()
			cap.name = lane_name + " Rounded lane wall capstone"
			cap.mesh = _organic_sphere_mesh(0.08, wall_index + 2)
			cap.scale = Vector3(wall_width * 0.78, 0.13, segment_length * 0.58)
			cap.position = wall_center + Vector3(0.0, 0.18 + wall_height * 0.91, 0.0)
			cap.rotation.y = angle
			cap.material_override = _stone_surface_material()
			battlefield_root.add_child(cap)
			if wall_index % 4 == 0:
				var pillar := MeshInstance3D.new()
				pillar.name = lane_name + " Natural stone wall pillar"
				pillar.mesh = _organic_sphere_mesh(0.15, wall_index + 5)
				pillar.scale = Vector3(0.48, 0.56, 0.48)
				pillar.position = wall_center + Vector3(0.0, 0.18 + 0.47, 0.0)
				pillar.rotation.y = angle
				pillar.material_override = _stone_surface_material()
				battlefield_root.add_child(pillar)
		last_built_distance = travelled
		wall_index += 1

func _position_blocked_by_lane_wall(global_position: Vector3) -> bool:
	if battlefield_root == null:
		return false
	var local_position := battlefield_root.to_local(global_position)
	for wall in lane_wall_segments:
		var center: Vector3 = wall["center"]
		var tangent: Vector3 = wall["tangent"]
		var offset := local_position - center
		offset.y = 0.0
		var along := absf(offset.dot(tangent))
		var side := absf(offset.dot(Vector3(tangent.z, 0.0, -tangent.x)))
		if along <= float(wall["half_length"]) + 0.34 and side <= float(wall["half_width"]) + 0.34:
			return true
	return false


func _move_unit_with_wall_collision(body: Node3D, movement: Vector3) -> void:
	if movement.length_squared() < 0.000001:
		return
	var start := body.global_position
	var destination := start + movement
	if not _position_blocked_by_lane_wall(destination):
		body.global_position = destination
		return
	# Allow sliding along a wall instead of freezing movement completely.
	var x_only := start + Vector3(movement.x, 0.0, 0.0)
	if absf(movement.x) > 0.0001 and not _position_blocked_by_lane_wall(x_only):
		body.global_position = Vector3(x_only.x, start.y + movement.y, start.z)
		return
	var z_only := start + Vector3(0.0, 0.0, movement.z)
	if absf(movement.z) > 0.0001 and not _position_blocked_by_lane_wall(z_only):
		body.global_position = Vector3(start.x, start.y + movement.y, z_only.z)


func _add_lane_path(label: String, points: Array[Vector3], width: float, tint: Color) -> void:
	if label.contains("Lane"):
		# A dark compacted-earth shoulder frames the road on both sides; the
		# lighter textured center remains exactly the same width for both teams.
		var shoulder := MeshInstance3D.new()
		shoulder.name = label + "_Shoulder"
		shoulder.mesh = _create_smooth_lane_mesh(points, width + 0.82, 0.008)
		shoulder.material_override = _lane_shoulder_surface_material()
		battlefield_root.add_child(shoulder)
		var road := MeshInstance3D.new()
		road.name = label
		road.mesh = _create_smooth_lane_mesh(points, width, 0.035)
		road.material_override = _lane_dirt_material()
		battlefield_root.add_child(road)
		return
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var delta := b - a
		var midpoint := (a + b) * 0.5
		var angle := atan2(delta.x, delta.z)
		var segment := MeshInstance3D.new()
		segment.name = label
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, 0.16, delta.length() + 0.55)
		segment.mesh = mesh
		segment.position = midpoint + Vector3(0, -0.015, 0)
		segment.rotation.y = angle
		if label == "River water":
			segment.material_override = _water_material()
		else:
			segment.material_override = _material(tint)
		battlefield_root.add_child(segment)
		if label == "River channel":
			# River banks frame the water channel with natural dark earth and stone.
			for side in [-1.0, 1.0]:
				var bank := MeshInstance3D.new()
				var bank_mesh := BoxMesh.new()
				bank_mesh.size = Vector3(0.42, 0.22, delta.length() + 0.45)
				bank.mesh = bank_mesh
				bank.position = midpoint + Vector3(cos(angle) * side * (width * 0.5 + 0.16), 0.02, -sin(angle) * side * (width * 0.5 + 0.16))
				bank.rotation.y = angle
				bank.material_override = _material(Color(0.24, 0.29, 0.22))
				battlefield_root.add_child(bank)


func _organic_sphere_mesh(roughness: float, seed_value: int) -> ArrayMesh:
	# Reuse a small set of deterministic variants: the arena contains many rocks,
	# roots and foliage pieces, so rebuilding identical vertex data per object is wasteful.
	var variant_seed := posmod(seed_value, 8)
	var cache_key := "%.3f_%d" % [roughness, variant_seed]
	if organic_mesh_cache.has(cache_key):
		return organic_mesh_cache[cache_key] as ArrayMesh
	var source := SphereMesh.new()
	source.radial_segments = 12
	source.rings = 7
	source.radius = 1.0
	source.height = 2.0
	var arrays: Array = source.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex_index in indices:
		var point: Vector3 = vertices[vertex_index]
		var wave := sin(point.x * 8.7 + float(seed_value)) * cos(point.z * 7.3 - float(seed_value) * 0.7)
		var secondary := sin(point.y * 11.0 + point.x * 4.0 + float(seed_value) * 1.3)
		point *= 1.0 + (wave * 0.65 + secondary * 0.35) * roughness
		surface.add_vertex(point)
	surface.generate_normals()
	var generated_mesh := surface.commit() as ArrayMesh
	organic_mesh_cache[cache_key] = generated_mesh
	return generated_mesh

func _add_perimeter_stone(pos: Vector3, stone_scale: Vector3, seed_value: int) -> void:
	var stone := MeshInstance3D.new()
	stone.name = "Irregular mossy perimeter boulder"
	stone.mesh = _organic_sphere_mesh(0.17, seed_value)
	stone.position = pos
	stone.scale = stone_scale
	stone.rotation = Vector3(float(seed_value % 5) * 0.025, float(seed_value % 7) * 0.31, float(seed_value % 3) * 0.035)
	stone.material_override = _stone_surface_material()
	battlefield_root.add_child(stone)
	if seed_value % 3 == 0:
		var moss := MeshInstance3D.new()
		moss.name = "Moss patch on perimeter boulder"
		moss.mesh = _organic_sphere_mesh(0.09, seed_value + 31)
		moss.position = pos + Vector3(0.0, stone_scale.y * 0.48, 0.0)
		moss.scale = Vector3(stone_scale.x * 0.72, stone_scale.y * 0.12, stone_scale.z * 0.62)
		moss.material_override = _forest_grass_material()
		battlefield_root.add_child(moss)

func _add_perimeter_root(start_pos: Vector3, end_pos: Vector3, thickness: float) -> void:
	var delta := end_pos - start_pos
	var root := MeshInstance3D.new()
	root.name = "Tapered exposed tree root along arena wall"
	var root_mesh := CylinderMesh.new()
	root_mesh.top_radius = thickness * 0.28
	root_mesh.bottom_radius = thickness
	root_mesh.height = delta.length()
	root_mesh.radial_segments = 8
	root.mesh = root_mesh
	root.position = (start_pos + end_pos) * 0.5
	root.quaternion = Quaternion(Vector3.UP, delta.normalized())
	root.material_override = _bark_surface_material()
	battlefield_root.add_child(root)

func _add_jungle_tree(pos: Vector3, scale_factor: float) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.11 * scale_factor
	trunk_mesh.bottom_radius = 0.38 * scale_factor
	trunk_mesh.height = 1.85 * scale_factor
	trunk_mesh.radial_segments = 10
	trunk.mesh = trunk_mesh
	trunk.position = pos + Vector3(0.04 * scale_factor, 0.92 * scale_factor, 0.0)
	trunk.rotation.z = -0.055 * scale_factor
	trunk.material_override = _bark_surface_material()
	battlefield_root.add_child(trunk)
	# Exposed roots spread away from the trunk instead of forming one round lump.
	for root_index in range(4):
		var angle := float(root_index) * PI * 0.5 + 0.35
		var root_start := pos + Vector3(0.0, 0.18 * scale_factor, 0.0)
		var root_end := pos + Vector3(cos(angle) * 0.82 * scale_factor, 0.055, sin(angle) * 0.82 * scale_factor)
		_add_perimeter_root(root_start, root_end, 0.19 * scale_factor)
	var leaf_colors := [Color(0.075, 0.24, 0.105), Color(0.10, 0.32, 0.13), Color(0.16, 0.39, 0.17), Color(0.11, 0.29, 0.12)]
	for crown_index in range(4):
		var crown := MeshInstance3D.new()
		crown.name = "Organic layered tree canopy"
		crown.mesh = _organic_sphere_mesh(0.075, crown_index + int(pos.x * 3.0 + pos.z * 5.0))
		crown.scale = Vector3((0.78 + float(crown_index % 2) * 0.20) * scale_factor, 0.78 * scale_factor, (0.82 + float(crown_index % 3) * 0.10) * scale_factor)
		var spread := Vector3(float(crown_index - 1) * 0.40, 1.58 + float(crown_index % 2) * 0.34, float((crown_index % 2) * 2 - 1) * 0.28) * scale_factor
		crown.position = pos + spread
		crown.material_override = _foliage_surface_material(leaf_colors[crown_index])
		battlefield_root.add_child(crown)
	_add_bush(pos + Vector3(0.85 * scale_factor, 0.12, 0.45 * scale_factor), 0.58 * scale_factor)

func _add_bush(pos: Vector3, scale_factor: float) -> void:
	for i in range(3):
		var leaf := MeshInstance3D.new()
		leaf.name = "Organic low jungle shrub"
		leaf.mesh = _organic_sphere_mesh(0.055, i + 19)
		leaf.scale = Vector3(0.48 * scale_factor, 0.34 * scale_factor, 0.42 * scale_factor)
		leaf.position = pos + Vector3((float(i) - 1.0) * 0.34 * scale_factor, 0.18 * scale_factor, float(i % 2) * 0.12)
		leaf.material_override = _foliage_surface_material(Color(0.07, 0.25 + float(i) * 0.025, 0.10))
		battlefield_root.add_child(leaf)

func _add_rock(pos: Vector3, scale_factor: float, tint: Color) -> void:
	var rock := MeshInstance3D.new()
	rock.name = "Naturally weathered irregular rock"
	rock.mesh = _organic_sphere_mesh(0.19, int(absf(pos.x * 13.0 + pos.z * 7.0)))
	rock.position = pos + Vector3(0, 0.30 * scale_factor, 0)
	rock.scale = Vector3(0.92, 0.72, 0.88) * scale_factor
	rock.rotation.y = float(int(absf(pos.x * 13.0 + pos.z * 7.0)) % 9) * 0.31
	rock.material_override = _rock_surface_material()
	battlefield_root.add_child(rock)

func _add_base_gate(pos: Vector3, tint: Color) -> void:
	# Broad organic stone uprights and a curved-looking natural lintel.
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		pillar.name = "Weathered base gate pillar"
		pillar.mesh = _organic_sphere_mesh(0.12, int(side + pos.x * 3.0 + pos.z * 5.0))
		pillar.position = pos + Vector3(side * 2.15, 0.88, 0.0)
		pillar.scale = Vector3(0.58, 1.02, 0.62)
		pillar.material_override = _stone_surface_material()
		battlefield_root.add_child(pillar)
		var cap := MeshInstance3D.new()
		cap.name = "Base gate carved cap"
		cap.mesh = _organic_sphere_mesh(0.09, int(side * 7.0 + pos.x))
		cap.position = pos + Vector3(side * 2.15, 1.73, 0.0)
		cap.scale = Vector3(0.72, 0.22, 0.72)
		cap.material_override = _material(tint.darkened(0.20))
		battlefield_root.add_child(cap)
	var lintel := MeshInstance3D.new()
	lintel.name = "Organic base gate lintel"
	lintel.mesh = _organic_sphere_mesh(0.10, int(pos.x * 11.0 + pos.z))
	lintel.position = pos + Vector3(0.0, 1.83, 0.0)
	lintel.scale = Vector3(2.48, 0.25, 0.38)
	lintel.material_override = _stone_surface_material()
	battlefield_root.add_child(lintel)

func _add_base_crystal_garden(center: Vector3, tint: Color) -> void:
	# A low ring and four small crystal spires frame the Nexus, not the spawn point.
	var ring := _add_cylinder("Base crystal garden ring", center + Vector3(0,0.24,0), 3.05, 0.16, tint.darkened(0.48))
	ring.rotation.x = 0.0
	for offset in [Vector3(-2.35,0,0), Vector3(2.35,0,0), Vector3(0,0,-2.35), Vector3(0,0,2.35)]:
		var pylon := Node3D.new()
		pylon.name = "Base crystal pylon"
		pylon.position = center + offset
		battlefield_root.add_child(pylon)
		var foot := MeshInstance3D.new()
		var foot_mesh := CylinderMesh.new()
		foot_mesh.top_radius = 0.28
		foot_mesh.bottom_radius = 0.42
		foot_mesh.height = 0.52
		foot.mesh = foot_mesh
		foot.position.y = 0.42
		foot.material_override = _material(tint.darkened(0.38))
		pylon.add_child(foot)
		var crystal := MeshInstance3D.new()
		var crystal_mesh := SphereMesh.new()
		crystal_mesh.radius = 0.27
		crystal_mesh.height = 0.78
		crystal.mesh = crystal_mesh
		crystal.position.y = 0.95
		crystal.scale = Vector3(0.72,1.45,0.72)
		crystal.material_override = _emissive_material(tint.lightened(0.24), 0.75)
		pylon.add_child(crystal)

func _add_lane_beacon(pos: Vector3, tint: Color) -> void:
	var base := _add_cylinder("Lane rune beacon base", pos + Vector3(0,0.10,0), 0.38, 0.18, Color(0.25,0.31,0.29))
	var rune := _add_cylinder("Lane rune beacon", pos + Vector3(0,0.23,0), 0.22, 0.10, tint)
	rune.rotation.x = 0.0
	var gem := MeshInstance3D.new()
	var gem_mesh := SphereMesh.new()
	gem_mesh.radius = 0.16
	gem_mesh.height = 0.34
	gem.mesh = gem_mesh
	gem.position = pos + Vector3(0,0.52,0)
	gem.material_override = _material(tint.lightened(0.32))
	battlefield_root.add_child(gem)

func _add_ground_fern(pos: Vector3) -> void:
	for blade_index in range(3):
		var blade := MeshInstance3D.new()
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = Vector3(0.10,0.42,0.62)
		blade.mesh = blade_mesh
		blade.position = pos + Vector3((float(blade_index)-1.0)*0.18,0.20,0)
		blade.rotation.y = float(blade_index-1)*0.48
		blade.rotation.x = -0.22
		blade.material_override = _foliage_surface_material(Color(0.13,0.34,0.15))
		battlefield_root.add_child(blade)

func _lane_points(lane_id: int) -> Array[Vector3]:
	# Symmetric three-lane MOBA layout. Gold and EXP fan out as mirrored
	# curves around Mid, then all three routes converge at the enemy base.
	var lane_offset := 0.0
	if lane_id == 0:
		lane_offset = -21.0
	elif lane_id == 2:
		lane_offset = 21.0
	var centerline: Array[Vector2] = [
		Vector2(-15.0, 15.0), Vector2(-12.0, 12.0),
		Vector2(-8.0, 8.0), Vector2(-4.0, 4.0),
		Vector2(0.0, 0.0), Vector2(4.0, -4.0),
		Vector2(8.0, -8.0), Vector2(12.0, -12.0),
		Vector2(15.0, -15.0)
	]
	var points: Array[Vector3] = []
	for i in range(centerline.size()):
		var t := float(i) / float(centerline.size() - 1)
		var fan := sin(PI * t) * lane_offset
		var center := centerline[i] + Vector2(0.7071, 0.7071) * fan
		points.append(Vector3(center.x, 0.18, center.y))
	return points

func _lane_point(lane_id: int, progress: float) -> Vector3:
	var points := _sample_smooth_lane_points(_lane_points(lane_id))
	var lengths: Array[float] = []
	var total := 0.0
	for i in range(points.size() - 1):
		var length := points[i].distance_to(points[i + 1])
		lengths.append(length)
		total += length
	var remaining := clampf(progress, 0.0, 1.0) * total
	for i in range(lengths.size()):
		if remaining <= lengths[i]:
			return points[i].lerp(points[i + 1], remaining / maxf(lengths[i], 0.001))
		remaining -= lengths[i]
	return points[points.size() - 1]

func _build_jungle_camps() -> void:
	# Four neutral camps use distinct rune colors and stone landmarks for quick recognition.
	var camp_positions := [
		Vector3(-8.0, 0.0, -8.0), Vector3(8.0, 0.0, -8.0),
		Vector3(-8.0, 0.0, 8.0), Vector3(8.0, 0.0, 8.0)
	]
	var camp_tints := [
		Color(0.35, 0.78, 0.46), Color(0.28, 0.66, 0.92),
		Color(0.78, 0.58, 0.30), Color(0.70, 0.42, 0.86)
	]
	for i in range(camp_positions.size()):
		var pos: Vector3 = camp_positions[i]
		var tint: Color = camp_tints[i]
		_add_cylinder("Jungle camp stone ring", pos + Vector3(0, 0.12, 0), 1.62, 0.24, Color(0.25, 0.31, 0.22))
		_add_cylinder("Jungle camp rune", pos + Vector3(0, 0.26, 0), 1.08, 0.045, tint.darkened(0.18))
		# Four short standing stones frame the camp without blocking monster movement.
		for stone_index in range(4):
			var angle := float(stone_index) * PI * 0.5 + float(i) * 0.22
			var stone_pos := pos + Vector3(cos(angle) * 1.48, 0.0, sin(angle) * 1.48)
			var standing_stone := _add_cylinder("Jungle camp standing stone", stone_pos + Vector3(0, 0.43, 0), 0.22, 0.86, Color(0.32, 0.36, 0.31))
			standing_stone.rotation.z = cos(angle) * 0.10
			var rune_gem := MeshInstance3D.new()
			var rune_mesh := SphereMesh.new()
			rune_mesh.radius = 0.105
			rune_mesh.height = 0.20
			rune_gem.mesh = rune_mesh
			rune_gem.position = stone_pos + Vector3(0, 0.88, 0)
			rune_gem.material_override = _emissive_material(tint, 0.48)
			battlefield_root.add_child(rune_gem)
		var monster := Node3D.new()
		monster.name = "Neutral Jungle Guardian " + str(i + 1)
		monster.position = pos + Vector3(0, 0.72, 0)
		var body_mesh := MeshInstance3D.new()
		var body_shape := SphereMesh.new()
		body_shape.radius = 0.72
		body_shape.height = 1.45
		body_mesh.mesh = body_shape
		body_mesh.material_override = _material(Color(0.40, 0.48, 0.27) if i % 2 == 0 else Color(0.38, 0.30, 0.22))
		monster.add_child(body_mesh)
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.12
		eye_mesh.height = 0.24
		for eye_x in [-0.23, 0.23]:
			var eye := MeshInstance3D.new()
			eye.mesh = eye_mesh
			eye.position = Vector3(eye_x, 0.16, -0.58)
			eye.material_override = _material(Color(1.0, 0.72, 0.18))
			monster.add_child(eye)
		battlefield_root.add_child(monster)
		neutral_monsters.append({"node": monster, "hp": 120.0, "max_hp": 120.0, "kind": "neutral", "name": "Jungle Guardian"})


func _update_nexus_regeneration(delta: float) -> void:
	# Both Nexuses recover slowly over time, but a destroyed Nexus stays destroyed.
	for structure in structures:
		if str(structure.get("kind", "")) != "nexus":
			continue
		if float(structure["hp"]) <= 0.0:
			continue
		var maximum_hp := float(structure.get("max_hp", 1500.0))
		structure["hp"] = minf(maximum_hp, float(structure["hp"]) + NEXUS_REGEN_PER_SECOND * delta)


func _build_bases() -> void:
	_add_spawn_courtyard(BLUE)
	_add_spawn_courtyard(RED)
	var blue_core := _add_cylinder("Blue Nexus", Vector3(-15.0,0.90,15.0), 1.9, 1.7, Color(0.10,0.43,1.0))
	var red_core := _add_cylinder("Red Nexus", Vector3(15.0,0.90,-15.0), 1.9, 1.7, Color(1.0,0.18,0.12))
	var blue_data := {"node":blue_core,"team":BLUE,"hp":1500.0,"max_hp":1500.0,"kind":"nexus","name":"Blue Nexus"}
	var red_data := {"node":red_core,"team":RED,"hp":1500.0,"max_hp":1500.0,"kind":"nexus","name":"Red Nexus"}
	blue_data["hp_fill"] = _create_unit_hp_bar(blue_core,1.65,2.45)
	red_data["hp_fill"] = _create_unit_hp_bar(red_core,1.65,2.45)
	blue_data["hp_bar_width"] = 2.45
	red_data["hp_bar_width"] = 2.45
	structures.append(blue_data)
	structures.append(red_data)

func _add_spawn_courtyard(team: int) -> void:
	# A broad circular stone courtyard sits safely behind each Nexus.
	# Its curved rim and five glowing spawn marks form a clear Hero arrival area.
	var base := Vector3(-15.0, 0.0, 15.0) if team == BLUE else Vector3(15.0, 0.0, -15.0)
	var rear := Vector3(-1.0, 0.0, 1.0).normalized() if team == BLUE else Vector3(1.0, 0.0, -1.0).normalized()
	var center := base + rear * 3.25
	var team_tint := Color(0.12, 0.38, 0.72) if team == BLUE else Color(0.62, 0.20, 0.16)
	var courtyard := _add_cylinder("Hero Spawn Courtyard", center + Vector3(0.0, 0.17, 0.0), 3.85, 0.24, Color(0.31, 0.34, 0.34))
	(courtyard as MeshInstance3D).material_override = _stone_surface_material()
	courtyard.scale = Vector3(1.12, 1.0, 1.12)
	var inner_floor := _add_cylinder("Spawn Courtyard Inner Floor", center + Vector3(0.0, 0.30, 0.0), 3.35, 0.10, Color(0.43, 0.43, 0.38))
	(inner_floor as MeshInstance3D).material_override = _stone_surface_material()
	inner_floor.scale = Vector3(1.12, 1.0, 1.12)
	var rim := MeshInstance3D.new()
	rim.name = "Curved Spawn Courtyard Rim"
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 3.55
	rim_mesh.outer_radius = 3.82
	rim.mesh = rim_mesh
	rim.position = center + Vector3(0.0, 0.43, 0.0)
	rim.rotation.x = PI * 0.5
	rim.scale = Vector3(1.12, 1.12, 1.0)
	rim.material_override = _stone_surface_material()
	battlefield_root.add_child(rim)
	for index in range(5):
		var lateral := float(index - 2) * 0.92
		var depth := 4.0 + (1.0 - absf(float(index - 2)) / 2.0) * 0.75
		var spawn_mark := base + rear * depth + Vector3(1.0, 0.0, 1.0).normalized() * lateral
		if team == RED:
			spawn_mark = base + rear * depth + Vector3(-1.0, 0.0, -1.0).normalized() * lateral
		_add_cylinder("Hero Spawn Pad", spawn_mark + Vector3(0.0, 0.38, 0.0), 0.43, 0.10, team_tint)
		_add_cylinder("Hero Spawn Rune", spawn_mark + Vector3(0.0, 0.45, 0.0), 0.17, 0.045, team_tint.lightened(0.42))


func _build_turrets() -> void:
	# Three defensive layers per lane and team: one base guard plus two lane turrets.
	# Every position follows the same curved lane geometry used by minions.
	for lane_id in range(3):
		_add_turret(_lane_point(lane_id, 0.12), BLUE, lane_id) # Blue base guard
		_add_turret(_lane_point(lane_id, 0.30), BLUE, lane_id) # Blue inner lane
		_add_turret(_lane_point(lane_id, 0.43), BLUE, lane_id) # Blue outer lane
		_add_turret(_lane_point(lane_id, 0.57), RED, lane_id) # Red outer lane
		_add_turret(_lane_point(lane_id, 0.70), RED, lane_id) # Red inner lane
		_add_turret(_lane_point(lane_id, 0.88), RED, lane_id) # Red base guard



func _build_enemy_fog() -> void:
	# Fog is rebuilt as small ground tiles. Hero vision is temporary, while
	# each destroyed enemy turret leaves a permanent revealed area around it.
	enemy_fog_overlay = MeshInstance3D.new()
	enemy_fog_overlay.name = "EnemyTerritoryFog"
	var fog_material := StandardMaterial3D.new()
	fog_material.albedo_color = Color(0.008, 0.014, 0.024, 0.985)
	fog_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fog_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fog_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	enemy_fog_overlay.material_override = fog_material
	battlefield_root.add_child(enemy_fog_overlay)
	_update_enemy_fog(true)


func _is_world_position_visible(world_position: Vector3) -> bool:
	var local_position := battlefield_root.to_local(world_position)
	# The blue half of the map is always visible.
	if local_position.x < local_position.z or enemy_area_revealed:
		return true
	var player: Variant = _get_player_vision_position()
	if player != null and Vector2(local_position.x, local_position.z).distance_to(Vector2(player.x, player.z)) <= HERO_VISION_RADIUS:
		return true
	for turret in turrets:
		if int(turret.get("team", BLUE)) != RED or float(turret.get("hp", 0.0)) > 0.0:
			continue
		var turret_node := turret.get("node") as Node3D
		if turret_node != null:
			var turret_local := battlefield_root.to_local(turret_node.global_position)
			if Vector2(local_position.x, local_position.z).distance_to(Vector2(turret_local.x, turret_local.z)) <= DESTROYED_TURRET_VISION_RADIUS:
				return true
	return false


func _get_player_vision_position() -> Variant:
	for hero in heroes:
		if bool(hero.get("player", false)) and float(hero.get("hp", 0.0)) > 0.0:
			var player_node := hero.get("node") as Node3D
			if player_node != null and player_node.visible:
				return battlefield_root.to_local(player_node.global_position)
	return null


func _update_enemy_fog(force_rebuild: bool = false) -> void:
	if enemy_fog_overlay == null:
		return
	var destroyed_enemy_turrets := 0
	for turret in turrets:
		if int(turret.get("team", BLUE)) == RED and float(turret.get("hp", 0.0)) <= 0.0:
			destroyed_enemy_turrets += 1
	var player_position: Variant = _get_player_vision_position()
	var player_cell := Vector2i(-999, -999)
	if player_position != null:
		player_cell = Vector2i(floori(player_position.x / FOG_TILE_SIZE), floori(player_position.z / FOG_TILE_SIZE))
	if not force_rebuild and player_cell == fog_last_player_cell and destroyed_enemy_turrets == fog_last_destroyed_turrets:
		return
	fog_last_player_cell = player_cell
	fog_last_destroyed_turrets = destroyed_enemy_turrets
	enemy_area_revealed = destroyed_enemy_turrets >= 9
	var vertices := PackedVector3Array()
	var half_extent := 21.0
	for x_step in range(ceili(-half_extent / FOG_TILE_SIZE), ceili(half_extent / FOG_TILE_SIZE)):
		for z_step in range(ceili(-half_extent / FOG_TILE_SIZE), ceili(half_extent / FOG_TILE_SIZE)):
			var x0 := float(x_step) * FOG_TILE_SIZE
			var z0 := float(z_step) * FOG_TILE_SIZE
			var center := Vector2(x0 + FOG_TILE_SIZE * 0.5, z0 + FOG_TILE_SIZE * 0.5)
			if center.x < center.y:
				continue
			var revealed := enemy_area_revealed
			if not revealed and player_position != null and center.distance_to(Vector2(player_position.x, player_position.z)) <= HERO_VISION_RADIUS:
				revealed = true
			if not revealed:
				for turret in turrets:
					if int(turret.get("team", BLUE)) != RED or float(turret.get("hp", 0.0)) > 0.0:
						continue
					var turret_node := turret.get("node") as Node3D
					if turret_node == null:
						continue
					var turret_local := battlefield_root.to_local(turret_node.global_position)
					if center.distance_to(Vector2(turret_local.x, turret_local.z)) <= DESTROYED_TURRET_VISION_RADIUS:
						revealed = true
						break
			if revealed:
				continue
			var a := Vector3(x0, 0.0, z0)
			var b := Vector3(x0 + FOG_TILE_SIZE, 0.0, z0)
			var c := Vector3(x0 + FOG_TILE_SIZE, 0.0, z0 + FOG_TILE_SIZE)
			var d := Vector3(x0, 0.0, z0 + FOG_TILE_SIZE)
			vertices.append_array(PackedVector3Array([a, b, c, a, c, d]))
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	enemy_fog_overlay.mesh = mesh
	enemy_fog_overlay.position.y = 7.0

func _build_camera() -> void:
	var world := WorldEnvironment.new()
	world.name = "BattlefieldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.035, 0.060, 0.075, 1.0)
	# Soft colored ambient fill keeps shaded surfaces readable.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.80, 0.76)
	environment.ambient_light_energy = 0.92
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Subtle distance haze adds depth without replacing gameplay Fog of War.
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.48, 0.59, 0.58, 1.0)
	environment.fog_light_energy = 0.72
	environment.fog_density = 0.0035
	environment.fog_sun_scatter = 0.08
	environment.fog_aerial_perspective = 0.18
	environment.fog_depth_enabled = true
	environment.fog_depth_begin = 28.0
	environment.fog_depth_end = 78.0
	environment.fog_depth_curve = 1.25
	# Mild color grading unifies the foliage, soil and stone palette.
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.015
	environment.adjustment_contrast = 1.07
	environment.adjustment_saturation = 1.10
	world.environment = environment
	add_child(world)
	var light := DirectionalLight3D.new()
	light.name = "SoftSunlight"
	light.rotation_degrees = Vector3(-52, -28, 0)
	light.light_color = Color(1.0, 0.94, 0.82)
	light.light_energy = 1.30
	light.shadow_enabled = true
	light.shadow_bias = 0.055
	light.shadow_normal_bias = 1.15
	light.directional_shadow_max_distance = 66.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_blend_splits = true
	battlefield_root.add_child(light)
	_add_team_base_light(Vector3(-15.0, 2.6, 15.0), Color(0.22, 0.55, 1.0))
	_add_team_base_light(Vector3(15.0, 2.6, -15.0), Color(1.0, 0.30, 0.20))
	battlefield_camera = Camera3D.new()
	battlefield_camera.name = "BattlefieldCamera"
	# Start at the close-follow zoom so the hero and nearby battlefield remain readable.
	battlefield_camera.position = CAMERA_FOLLOW_OFFSET * (ARENA_SCALE / 1.35)
	battlefield_camera.fov = camera_target_fov
	battlefield_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(battlefield_camera)
	battlefield_camera.look_at(Vector3.ZERO, Vector3.UP)
	battlefield_camera.make_current()
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(18, 12)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud)
	status_label = Label.new()
	status_label.position = Vector2(18, 62)
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	layer.add_child(status_label)
	player_hp_bar = ProgressBar.new()
	player_hp_bar.position = Vector2(18, 94)
	player_hp_bar.size = Vector2(210, 18)
	player_hp_bar.max_value = HERO_MAX_HP
	player_hp_bar.show_percentage = false
	layer.add_child(player_hp_bar)

	# Compact tactical minimap: tap any point to move the camera view there.
	minimap_control = TacticalMinimap.new()
	minimap_control.name = "InteractiveTacticalMinimap"
	minimap_control.game = self
	progression_label = Label.new()
	progression_label.name = "HeroProgressionLabel"
	progression_label.position = Vector2(18, 116)
	progression_label.add_theme_font_size_override("font_size", 14)
	progression_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	layer.add_child(progression_label)

	minimap_control.position = Vector2(18, 144)
	minimap_control.size = Vector2(146, 126)
	minimap_control.custom_minimum_size = minimap_control.size
	minimap_control.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap_control.z_index = 8
	layer.add_child(minimap_control)
	item_slots_label = Label.new()
	item_slots_label.name = "HeroItemSlotsLabel"
	item_slots_label.position = Vector2(18, 278)
	item_slots_label.size = Vector2(170, 40)
	item_slots_label.add_theme_font_size_override("font_size", 12)
	item_slots_label.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	layer.add_child(item_slots_label)
	shop_button = Button.new()
	shop_button.text = "TOKO ITEM"
	shop_button.position = Vector2(18, 322)
	shop_button.size = Vector2(126, 42)
	shop_button.add_theme_font_size_override("font_size", 13)
	shop_button.pressed.connect(_toggle_item_shop)
	layer.add_child(shop_button)
	_build_item_shop(layer)

	# Quick camera presets stay in the top-right corner, away from movement/action controls.
	_add_camera_button(layer, "BATTLE", Vector2(-286, 16), 26.0)
	_add_camera_button(layer, "NORMAL", Vector2(-214, 16), 40.0)
	_add_camera_button(layer, "MAP", Vector2(-142, 16), 58.0)
	_add_camera_reset_button(layer, Vector2(-70, 16))
	# Quick navigation to important map regions without moving any battlefield units.
	_add_camera_focus_button(layer, "BLUE", Vector2(-286, 62), Vector3(-15.0, 0.0, 15.0) * ARENA_SCALE)
	_add_camera_focus_button(layer, "GOLD", Vector2(-230, 62), _lane_point(0, 0.50) * ARENA_SCALE)
	_add_camera_focus_button(layer, "MID", Vector2(-174, 62), _lane_point(1, 0.50) * ARENA_SCALE)
	_add_camera_focus_button(layer, "EXP", Vector2(-118, 62), _lane_point(2, 0.50) * ARENA_SCALE)
	_add_camera_focus_button(layer, "RED", Vector2(-62, 62), Vector3(15.0, 0.0, -15.0) * ARENA_SCALE)

	joystick_area = Control.new()
	joystick_area.name = "FloatingMovementJoystick"
	joystick_area.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	joystick_area.position = Vector2(24.0, 24.0)
	joystick_area.size = Vector2(166.0, 166.0)
	joystick_area.custom_minimum_size = Vector2(166.0, 166.0)
	joystick_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_area.z_index = 20
	joystick_area.visible = false
	layer.add_child(joystick_area)
	var pad := Panel.new()
	pad.position = Vector2(8, 8)
	pad.size = Vector2(150, 150)
	var pad_style := StyleBoxFlat.new()
	pad_style.bg_color = Color(0.07, 0.12, 0.17, 0.48)
	pad_style.corner_radius_top_left = 75
	pad_style.corner_radius_top_right = 75
	pad_style.corner_radius_bottom_left = 75
	pad_style.corner_radius_bottom_right = 75
	pad_style.border_width_left = 2
	pad_style.border_width_top = 2
	pad_style.border_width_right = 2
	pad_style.border_width_bottom = 2
	pad_style.border_color = Color(0.72, 0.84, 0.95, 0.45)
	pad.add_theme_stylebox_override("panel", pad_style)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_area.add_child(pad)
	joystick_knob = Panel.new()
	joystick_knob.size = Vector2(50, 50)
	joystick_knob.position = joystick_center - joystick_knob.size * 0.5
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.76, 0.86, 0.96, 0.88)
	knob_style.corner_radius_top_left = 25
	knob_style.corner_radius_top_right = 25
	knob_style.corner_radius_bottom_left = 25
	knob_style.corner_radius_bottom_right = 25
	knob_style.border_width_left = 2
	knob_style.border_width_top = 2
	knob_style.border_width_right = 2
	knob_style.border_width_bottom = 2
	knob_style.border_color = Color(1.0, 1.0, 1.0, 0.8)
	joystick_knob.add_theme_stylebox_override("panel", knob_style)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_area.add_child(joystick_knob)

	attack_button = _make_action_button(layer, "SERANG", Vector2(-120, -112), Color(0.72, 0.18, 0.12))
	attack_button.pressed.connect(_on_attack_pressed)
	skill_button = _make_action_button(layer, "SKILL", Vector2(-230, -74), Color(0.16, 0.38, 0.82))
	skill_button.pressed.connect(_on_skill_pressed)
	ultimate_button = _make_action_button(layer, "ULTI", Vector2(-340, -112), Color(0.55, 0.24, 0.78))
	ultimate_button.pressed.connect(_on_ultimate_pressed)
	recall_button = Button.new()
	recall_button.name = "RecallButton"
	recall_button.text = "RECALL"
	recall_button.position = Vector2(246, 94)
	recall_button.size = Vector2(104, 54)
	recall_button.add_theme_font_size_override("font_size", 15)
	recall_button.modulate = Color(0.22, 0.62, 0.92)
	recall_button.pressed.connect(_on_recall_pressed)
	layer.add_child(recall_button)

func _add_camera_button(parent: Node, caption: String, offset: Vector2, target_fov: float) -> void:
	var button := Button.new()
	button.text = caption
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.position = offset
	button.size = Vector2(66, 40)
	button.add_theme_font_size_override("font_size", 11)
	button.modulate = Color(0.72, 0.86, 1.0, 0.94)
	button.pressed.connect(func(): _set_camera_zoom(target_fov))
	parent.add_child(button)
	camera_buttons.append(button)

func _add_camera_reset_button(parent: Node, offset: Vector2) -> void:
	var button := Button.new()
	button.text = "RESET"
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.position = offset
	button.size = Vector2(62, 40)
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(_reset_camera_view)
	parent.add_child(button)
	camera_buttons.append(button)

func _add_camera_focus_button(parent: Node, caption: String, offset: Vector2, world_position: Vector3) -> void:
	var button := Button.new()
	button.text = caption
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.position = offset
	button.size = Vector2(52, 34)
	button.add_theme_font_size_override("font_size", 10)
	button.modulate = Color(0.82, 0.90, 1.0, 0.94)
	button.pressed.connect(func(): _set_camera_focus(world_position))
	parent.add_child(button)
	camera_buttons.append(button)

func _set_camera_focus(world_position: Vector3) -> void:
	var relative_focus := world_position - _get_player_world_position()
	camera_pan_offset = Vector3(
		clampf(relative_focus.x, -CAMERA_PAN_LIMIT, CAMERA_PAN_LIMIT),
		0.0,
		clampf(relative_focus.z, -CAMERA_PAN_LIMIT, CAMERA_PAN_LIMIT)
	)
	camera_target_fov = 36.0

func _set_camera_zoom(target_fov: float) -> void:
	camera_target_fov = clampf(target_fov, MIN_CAMERA_FOV, MAX_CAMERA_FOV)

func _reset_camera_view() -> void:
	camera_pan_offset = Vector3.ZERO
	camera_target_fov = 36.0

func _make_action_button(parent: Node, caption: String, offset: Vector2, tint: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.size = Vector2(92, 76)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.add_theme_font_size_override("font_size", 16)
	button.modulate = tint
	parent.add_child(button)
	return button

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			active_touches[touch.index] = touch.position
			# Floating joystick appears wherever the player touches the left side.
			if joystick_touch == -1 and touch.position.x < get_viewport().get_visible_rect().size.x * 0.62 and not _is_action_control_at(touch.position):
				joystick_touch = touch.index
				_begin_floating_joystick(touch.position)
			elif camera_pan_touch == -1 and not _is_action_control_at(touch.position):
				# Drag on the open right side of the battlefield to inspect cropped areas.
				camera_pan_touch = touch.index
				camera_pan_last = touch.position
			if active_touches.size() == 2:
				_start_pinch_zoom()
		else:
			active_touches.erase(touch.index)
			if touch.index == joystick_touch:
				joystick_touch = -1
				joystick_vector = Vector2.ZERO
				if joystick_area != null:
					joystick_area.visible = false
			if touch.index == camera_pan_touch:
				camera_pan_touch = -1
			if active_touches.size() < 2:
				pinch_start_distance = 0.0
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		active_touches[drag.index] = drag.position
		if drag.index == joystick_touch:
			_update_joystick(drag.position)
		elif drag.index == camera_pan_touch and active_touches.size() < 2:
			_pan_camera(drag.position - camera_pan_last)
			camera_pan_last = drag.position
		if active_touches.size() >= 2:
			_update_pinch_zoom()
	elif event is InputEventMouseButton and battlefield_camera != null:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_button.pressed:
			camera_target_fov = maxf(MIN_CAMERA_FOV, camera_target_fov - 3.0)
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_button.pressed:
			camera_target_fov = minf(MAX_CAMERA_FOV, camera_target_fov + 3.0)

func _begin_floating_joystick(screen_position: Vector2) -> void:
	if joystick_area == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var half_size := joystick_area.size * 0.5
	var center := Vector2(
		clampf(screen_position.x, half_size.x + 8.0, viewport_size.x - half_size.x - 8.0),
		clampf(screen_position.y, half_size.y + 8.0, viewport_size.y - half_size.y - 8.0)
	)
	joystick_area.position = center - half_size
	joystick_area.visible = true
	joystick_vector = Vector2.ZERO
	joystick_smoothed = Vector2.ZERO
	if joystick_knob != null:
		joystick_knob.position = joystick_center - joystick_knob.size * 0.5

func _is_action_control_at(screen_position: Vector2) -> bool:
	if minimap_control != null and minimap_control.get_global_rect().has_point(screen_position):
		return true
	for control in [attack_button, skill_button, ultimate_button, recall_button]:
		if control != null and control.get_global_rect().has_point(screen_position):
			return true
	for control in camera_buttons:
		if control != null and control.get_global_rect().has_point(screen_position):
			return true
	return false

func _pan_camera(screen_delta: Vector2) -> void:
	if battlefield_camera == null or screen_delta.length_squared() < 0.01:
		return
	# Move the CAMERA TARGET across the ground plane. Never translate or rotate
	# battlefield_root: the arena geometry remains fixed in world coordinates.
	var camera_basis := battlefield_camera.global_transform.basis
	var camera_right := camera_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()
	var camera_forward := -camera_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()
	# Screen drag pans the view in the opposite direction to the finger.
	# Pan sensitivity follows zoom level; close-up views need finer movement.
	var zoom_scale := camera_target_fov / 52.0
	camera_pan_offset += (-camera_right * screen_delta.x + camera_forward * screen_delta.y) * CAMERA_PAN_SPEED * ARENA_SCALE * zoom_scale
	# Keep the camera target within the expanded battlefield bounds.
	camera_pan_offset.x = clampf(camera_pan_offset.x, -CAMERA_PAN_LIMIT, CAMERA_PAN_LIMIT)
	camera_pan_offset.z = clampf(camera_pan_offset.z, -CAMERA_PAN_LIMIT, CAMERA_PAN_LIMIT)

func _get_player_world_position() -> Vector3:
	for hero in heroes:
		if bool(hero.get("player", false)):
			var player_node := hero.get("node") as Node3D
			if player_node != null:
				return player_node.global_position
	return Vector3(-15.0, 0.9, 15.0) * ARENA_SCALE


func _update_camera_follow(delta: float) -> void:
	if battlefield_camera == null:
		return
	# Keep the controlled Hero as the camera anchor. Manual drag offsets the
	# viewing target, while the camera continues tracking the Hero's movement.
	var blend := 1.0 - exp(-delta * 8.0)
	var target := _get_player_world_position() + camera_pan_offset
	var target_position := target + CAMERA_FOLLOW_OFFSET * (ARENA_SCALE / 1.35)
	battlefield_camera.position = battlefield_camera.position.lerp(target_position, blend)
	battlefield_camera.look_at(target, Vector3.UP)
	battlefield_camera.fov = lerpf(battlefield_camera.fov, camera_target_fov, blend)

func _start_pinch_zoom() -> void:
	var points: Array = active_touches.values()
	if points.size() < 2:
		return
	var first_point: Vector2 = points[0]
	var second_point: Vector2 = points[1]
	pinch_start_distance = first_point.distance_to(second_point)
	pinch_start_fov = camera_target_fov

func _update_pinch_zoom() -> void:
	if pinch_start_distance <= 0.0:
		_start_pinch_zoom()
		return
	var points: Array = active_touches.values()
	if points.size() < 2:
		return
	var first_point: Vector2 = points[0]
	var second_point: Vector2 = points[1]
	var current_distance := first_point.distance_to(second_point)
	if current_distance <= 1.0:
		return
	# Spreading fingers narrows the field of view (zoom in); pinching widens it.
	camera_target_fov = clampf(pinch_start_fov * pinch_start_distance / current_distance, MIN_CAMERA_FOV, MAX_CAMERA_FOV)

func _update_joystick(screen_position: Vector2) -> void:
	if joystick_area == null:
		return
	var center := joystick_area.get_global_rect().get_center()
	var displacement := screen_position - center
	var radius := 58.0
	if displacement.length() > radius:
		displacement = displacement.normalized() * radius
	var normalized_offset := displacement / radius
	# Analog movement supports every angle through a full 360-degree range.
	var strength := normalized_offset.length()
	if strength < 0.10:
		joystick_vector = Vector2.ZERO
	else:
		joystick_vector = normalized_offset.normalized() * clampf((strength - 0.10) / 0.90, 0.0, 1.0)

func _on_attack_pressed() -> void:
	attack_requested = true

func _on_skill_pressed() -> void:
	skill_requested = true

func _on_ultimate_pressed() -> void:
	ultimate_requested = true

func _on_recall_pressed() -> void:
	recall_requested = true


func _base_safe_spawn(team: int, index: int) -> Vector3:
	# Spawn behind the Nexus, away from the lanes and enemy approach.
	var base := Vector3(-15.0, 0.9, 15.0) if team == BLUE else Vector3(15.0, 0.9, -15.0)
	var rear_direction := Vector3(-1.0, 0.0, 1.0).normalized() if team == BLUE else Vector3(1.0, 0.0, -1.0).normalized()
	var lateral_direction := Vector3(1.0, 0.0, 1.0).normalized() if team == BLUE else Vector3(-1.0, 0.0, -1.0).normalized()
	var lateral_offset := float(index - 2) * 0.92
	# Five spawn pads form a broad crescent behind the Nexus, facing the battlefield.
	var arc_depth := 4.0 + (1.0 - absf(float(index - 2)) / 2.0) * 0.75
	return base + rear_direction * arc_depth + lateral_direction * lateral_offset

func _spawn_teams() -> void:
	# All heroes start in a five-slot formation behind their own Nexus.
	for i in range(HEROES_PER_TEAM):
		_spawn_hero(BLUE, _base_safe_spawn(BLUE, i), i == 0, i)
		_spawn_hero(RED, _base_safe_spawn(RED, i), false, i)

func _spawn_hero(team: int, spawn: Vector3, is_player: bool, index: int) -> void:
	var body := CharacterBody3D.new()
	body.name = ("Blue" if team == BLUE else "Red") + "_Hero_" + str(index + 1)
	body.position = spawn

	var team_color := Color(0.10, 0.42, 1.0) if team == BLUE else Color(0.95, 0.16, 0.12)
	var armor_color := Color(0.055, 0.09, 0.15)
	var skin_color := Color(0.78, 0.57, 0.40)
	var visual := Node3D.new()
	visual.name = "HumanoidVisual"
	body.add_child(visual)

	# Five original hero silhouettes: warrior, mage, guardian, ranger and assassin.
	var accents := [
		Color(0.92, 0.68, 0.22), Color(0.42, 0.78, 1.0),
		Color(0.42, 0.88, 0.62), Color(0.92, 0.48, 0.25),
		Color(0.76, 0.52, 0.96)
	]
	var accent: Color = accents[index % accents.size()]
	var torso := CapsuleMesh.new()
	torso.radius = 0.31 if index != 2 else 0.37
	torso.height = 0.82 if index != 2 else 0.92
	_add_hero_part(visual, torso, Vector3(0, 0.12, 0), team_color)
	var chest := BoxMesh.new()
	chest.size = Vector3(0.43, 0.28, 0.13) if index != 2 else Vector3(0.56, 0.34, 0.16)
	_add_hero_part(visual, chest, Vector3(0, 0.22, -0.285), armor_color)
	var chest_gem := SphereMesh.new()
	chest_gem.radius = 0.105
	chest_gem.height = 0.18
	_add_hero_part(visual, chest_gem, Vector3(0, 0.23, -0.37), accent)
	var head := SphereMesh.new()
	head.radius = 0.235
	head.height = 0.47
	_add_hero_part(visual, head, Vector3(0, 0.76, 0), skin_color)
	var helmet := SphereMesh.new()
	helmet.radius = 0.25 if index != 2 else 0.30
	helmet.height = 0.24 if index != 2 else 0.34
	_add_hero_part(visual, helmet, Vector3(0, 0.91, 0), team_color)
	# Role-specific crest, hood or crown gives each hero a readable head shape.
	if index == 0:
		var crest := BoxMesh.new()
		crest.size = Vector3(0.10, 0.42, 0.12)
		_add_hero_part(visual, crest, Vector3(0, 1.17, 0), accent, Vector3(0, 0, -12))
	elif index == 1:
		var hood := SphereMesh.new()
		hood.radius = 0.31
		hood.height = 0.58
		_add_hero_part(visual, hood, Vector3(0, 0.80, 0.04), accent)
	elif index == 2:
		var crown := BoxMesh.new()
		crown.size = Vector3(0.48, 0.13, 0.36)
		_add_hero_part(visual, crown, Vector3(0, 1.10, 0), accent)
	elif index == 3:
		var feather := BoxMesh.new()
		feather.size = Vector3(0.12, 0.50, 0.10)
		_add_hero_part(visual, feather, Vector3(0.17, 1.16, 0), accent, Vector3(0, 0, -24))
	else:
		var mask := BoxMesh.new()
		mask.size = Vector3(0.34, 0.13, 0.12)
		_add_hero_part(visual, mask, Vector3(0, 0.76, -0.22), accent)
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.115 if index != 2 else 0.15
	arm_mesh.height = 0.66
	var left_arm := _add_hero_part(visual, arm_mesh, Vector3(-0.40, 0.10, 0), team_color, Vector3(0, 0, 18))
	var right_arm := _add_hero_part(visual, arm_mesh, Vector3(0.40, 0.10, 0), team_color, Vector3(0, 0, -18))
	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.145
	leg_mesh.height = 0.72
	var left_leg := _add_hero_part(visual, leg_mesh, Vector3(-0.18, -0.48, 0), armor_color)
	var right_leg := _add_hero_part(visual, leg_mesh, Vector3(0.18, -0.48, 0), armor_color)
	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(0.27, 0.16, 0.38)
	_add_hero_part(visual, boot_mesh, Vector3(-0.18, -0.78, -0.07), armor_color)
	_add_hero_part(visual, boot_mesh, Vector3(0.18, -0.78, -0.07), armor_color)
	var shoulder_mesh := SphereMesh.new()
	shoulder_mesh.radius = 0.18 if index != 2 else 0.27
	shoulder_mesh.height = 0.30 if index != 2 else 0.42
	_add_hero_part(visual, shoulder_mesh, Vector3(-0.40, 0.40, 0), accent if index == 2 else team_color)
	_add_hero_part(visual, shoulder_mesh, Vector3(0.40, 0.40, 0), accent if index == 2 else team_color)
	# Distinct equipment: sword, arcane staff, tower shield, bow-like frame, twin blades.
	if index == 0:
		var blade := BoxMesh.new()
		blade.size = Vector3(0.075, 0.72, 0.09)
		_add_hero_part(visual, blade, Vector3(0.57, 0.10, -0.02), Color(0.78, 0.88, 1.0), Vector3(0, 0, -22))
		var hilt := BoxMesh.new()
		hilt.size = Vector3(0.28, 0.075, 0.12)
		_add_hero_part(visual, hilt, Vector3(0.56, -0.18, -0.02), accent, Vector3(0, 0, -22))
	elif index == 1:
		var staff := CylinderMesh.new()
		staff.top_radius = 0.045
		staff.bottom_radius = 0.065
		staff.height = 1.35
		_add_hero_part(visual, staff, Vector3(0.58, 0.12, 0), accent, Vector3(0, 0, -8))
		var orb := SphereMesh.new()
		orb.radius = 0.20
		orb.height = 0.40
		_add_hero_part(visual, orb, Vector3(0.68, 0.78, 0), Color(0.35, 0.78, 1.0))
	elif index == 2:
		var shield := BoxMesh.new()
		shield.size = Vector3(0.18, 0.88, 0.62)
		_add_hero_part(visual, shield, Vector3(-0.58, 0.08, -0.08), accent, Vector3(0, 0, 8))
		var shield_mark := BoxMesh.new()
		shield_mark.size = Vector3(0.05, 0.48, 0.08)
		_add_hero_part(visual, shield_mark, Vector3(-0.69, 0.08, -0.12), Color(0.92, 0.91, 0.72))
	elif index == 3:
		var bow := TorusMesh.new()
		bow.inner_radius = 0.32
		bow.outer_radius = 0.39
		_add_hero_part(visual, bow, Vector3(0.62, 0.18, 0), accent, Vector3(0, 0, 90))
		var arrow := BoxMesh.new()
		arrow.size = Vector3(0.045, 0.78, 0.045)
		_add_hero_part(visual, arrow, Vector3(0.62, 0.18, -0.04), Color(0.90, 0.84, 0.66))
	else:
		var dagger := BoxMesh.new()
		dagger.size = Vector3(0.07, 0.48, 0.08)
		_add_hero_part(visual, dagger, Vector3(-0.53, 0.06, -0.02), accent, Vector3(0, 0, 20))
		_add_hero_part(visual, dagger, Vector3(0.53, 0.06, -0.02), accent, Vector3(0, 0, -20))
	# Stronger silhouettes make each class readable at normal battle zoom.
	if index == 0:
		# FIGHTER: balanced heavy armor, reinforced forearms and a broad greatsword.
		var fighter_pauldron := SphereMesh.new()
		fighter_pauldron.radius = 0.25
		fighter_pauldron.height = 0.34
		_add_hero_part(visual, fighter_pauldron, Vector3(-0.43, 0.48, 0.02), accent)
		var fighter_guard := BoxMesh.new()
		fighter_guard.size = Vector3(0.18, 0.34, 0.22)
		_add_hero_part(visual, fighter_guard, Vector3(0.48, -0.02, -0.02), accent.lightened(0.12))
		var sword_glow := BoxMesh.new()
		sword_glow.size = Vector3(0.035, 0.58, 0.035)
		_add_hero_part(visual, sword_glow, Vector3(0.59, 0.12, -0.075), Color(1.0, 0.88, 0.55), Vector3(0, 0, -22))
	elif index == 1:
		# MAGE: long robe silhouette and floating arcane rune above the staff.
		var robe := CylinderMesh.new()
		robe.top_radius = 0.28
		robe.bottom_radius = 0.48
		robe.height = 0.72
		_add_hero_part(visual, robe, Vector3(0, -0.28, 0.02), Color(0.16, 0.22, 0.48))
		var rune_ring := TorusMesh.new()
		rune_ring.inner_radius = 0.19
		rune_ring.outer_radius = 0.25
		_add_hero_part(visual, rune_ring, Vector3(0.68, 1.08, 0), Color(0.35, 0.88, 1.0), Vector3(90, 0, 0))
	elif index == 2:
		# TANK: wider plated torso, oversized pauldrons and a reinforced shield.
		var tank_chest := BoxMesh.new()
		tank_chest.size = Vector3(0.62, 0.48, 0.20)
		_add_hero_part(visual, tank_chest, Vector3(0, 0.20, -0.31), accent.darkened(0.12))
		var tank_pauldron := SphereMesh.new()
		tank_pauldron.radius = 0.30
		tank_pauldron.height = 0.42
		_add_hero_part(visual, tank_pauldron, Vector3(0.42, 0.48, 0), accent)
		var shield_rim := BoxMesh.new()
		shield_rim.size = Vector3(0.24, 1.02, 0.72)
		_add_hero_part(visual, shield_rim, Vector3(-0.61, 0.08, -0.08), Color(0.82, 0.88, 0.82), Vector3(0, 0, 8))
	elif index == 3:
		# MARKSMAN: light shoulder armor and a clear bowstring line.
		var quiver := CylinderMesh.new()
		quiver.top_radius = 0.09
		quiver.bottom_radius = 0.13
		quiver.height = 0.58
		_add_hero_part(visual, quiver, Vector3(-0.28, 0.16, 0.34), Color(0.48, 0.27, 0.12), Vector3(12, 0, -8))
		var bowstring := BoxMesh.new()
		bowstring.size = Vector3(0.025, 0.66, 0.025)
		_add_hero_part(visual, bowstring, Vector3(0.62, 0.18, 0.035), Color(0.94, 0.90, 0.72))
	else:
		# ASSASSIN: narrow hooded silhouette, dark mantle and twin curved blades.
		var assassin_hood := SphereMesh.new()
		assassin_hood.radius = 0.34
		assassin_hood.height = 0.62
		_add_hero_part(visual, assassin_hood, Vector3(0, 0.82, 0.12), Color(0.12, 0.09, 0.20))
		var assassin_cape := BoxMesh.new()
		assassin_cape.size = Vector3(0.52, 0.88, 0.16)
		_add_hero_part(visual, assassin_cape, Vector3(0, -0.03, 0.38), Color(0.10, 0.075, 0.16), Vector3(8, 0, 0))
		for blade_side in [-1.0, 1.0]:
			var curved_blade := BoxMesh.new()
			curved_blade.size = Vector3(0.09, 0.58, 0.10)
			_add_hero_part(visual, curved_blade, Vector3(blade_side * 0.57, 0.02, -0.10), Color(0.78, 0.72, 0.96), Vector3(0, 0, blade_side * -28.0))
	# A short back mantle adds a unique outline without heavy polygon cost.
	if index == 1 or index == 4:
		var mantle := BoxMesh.new()
		mantle.size = Vector3(0.58, 0.78, 0.12)
		_add_hero_part(visual, mantle, Vector3(0, -0.02, 0.34), armor_color, Vector3(8, 0, 0))

	var hp_fill := _create_unit_hp_bar(body, 1.72, 1.25)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.75
	collider.shape = shape
	body.add_child(collider)
	battlefield_root.add_child(body)
	if is_player:
		player_attack_ring = _create_range_ring(body, PLAYER_BASIC_ATTACK_RANGE, Color(0.22, 0.86, 1.0, 0.42))
		player_attack_ring.name = "PlayerAttackRange"
	heroes.append({
		"node": body, "team": team, "player": is_player, "index": index,
		"hp": HERO_MAX_HP, "max_hp": HERO_MAX_HP, "level": 1, "xp": 0.0, "gold": HERO_BASE_GOLD, "attack_bonus": 1.0, "defense_bonus": 0.0, "magic_bonus": 1.0, "movement_bonus": 1.0, "attack_speed_bonus": 1.0, "items": [], "cooldown": 0.0, "skill_cd": 0.0, "ultimate_cd": 0.0,
		"respawn": 0.0, "spawn": spawn,
		"recall_time": 0.0, "recall_cooldown": 0.0,
		"visual": visual, "left_arm": left_arm, "right_arm": right_arm,
		"left_leg": left_leg, "right_leg": right_leg,
		"hp_fill": hp_fill, "hp_bar_width": 1.25,
		"walk_phase": randf_range(0.0, TAU), "attack_pulse": 0.0
	})

func _add_hero_part(parent: Node3D, mesh: Mesh, pos: Vector3, tint: Color, rotation_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.rotation_degrees = rotation_deg
	part.material_override = _material(tint)
	parent.add_child(part)
	return part

func _update_heroes(delta: float) -> void:
	for hero in heroes:
		hero["cooldown"] = maxf(0.0, float(hero["cooldown"]) - delta)
		hero["skill_cd"] = maxf(0.0, float(hero["skill_cd"]) - delta)
		hero["ultimate_cd"] = maxf(0.0, float(hero["ultimate_cd"]) - delta)
		hero["recall_cooldown"] = maxf(0.0, float(hero.get("recall_cooldown", 0.0)) - delta)
		_auto_buy_ai_item(hero)
		if float(hero["hp"]) <= 0.0:
			hero["respawn"] = float(hero["respawn"]) - delta
			if float(hero["respawn"]) <= 0.0:
				hero["hp"] = float(hero.get("max_hp", HERO_MAX_HP))
				(hero["node"] as Node3D).position = _base_safe_spawn(int(hero["team"]), int(hero["index"]))
				(hero["node"] as Node3D).visible = true
			continue
		var body: Node3D = hero["node"]
		if bool(hero["player"]) and player_attack_ring != null:
			var nearby_target := _nearest_target(body.global_position, int(hero["team"]), true)
			var has_attack_target := false
			if not nearby_target.is_empty():
				var target_node := nearby_target["node"] as Node3D
				var target_distance := body.global_position.distance_to(target_node.global_position)
				has_attack_target = target_distance <= PLAYER_BASIC_ATTACK_RANGE * ARENA_SCALE
			player_attack_ring.visible = has_attack_target
		var previous_position := body.position
		var home := (Vector3(-15.0, 0.9, 15.0) if int(hero["team"]) == BLUE else Vector3(15.0, 0.9, -15.0)) * ARENA_SCALE
		if body.global_position.distance_to(home) <= BASE_HEAL_RADIUS:
			hero["hp"] = minf(float(hero.get("max_hp", HERO_MAX_HP)), float(hero["hp"]) + BASE_HEAL_PER_SECOND * delta)
		if bool(hero["player"]):
			if recall_requested and float(hero["recall_cooldown"]) <= 0.0 and float(hero["recall_time"]) <= 0.0:
				hero["recall_time"] = RECALL_CHANNEL_TIME
				recall_requested = false
			var move := joystick_smoothed
			if move.length() < 0.05:
				move = Vector2(
					Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
					Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
				)
			if float(hero["recall_time"]) > 0.0:
				if move.length() > 0.12 or attack_requested or skill_requested or ultimate_requested:
					hero["recall_time"] = 0.0
				else:
					hero["recall_time"] = maxf(0.0, float(hero["recall_time"]) - delta)
					if float(hero["recall_time"]) <= 0.0:
						body.position = _base_safe_spawn(int(hero["team"]), int(hero["index"]))
						hero["hp"] = float(hero.get("max_hp", HERO_MAX_HP))
						hero["recall_cooldown"] = RECALL_COOLDOWN
						if recall_button != null:
							recall_button.text = "RECALL"
					continue
				if float(hero["recall_time"]) > 0.0:
					continue
			# Make joystick directions camera-relative so up/right on the screen
			# always move up/right on the displayed diamond battlefield.
			var camera_right := battlefield_camera.global_transform.basis.x
			camera_right.y = 0.0
			camera_right = camera_right.normalized()
			var camera_forward := -battlefield_camera.global_transform.basis.z
			camera_forward.y = 0.0
			camera_forward = camera_forward.normalized()
			var arena_move := camera_right * move.x - camera_forward * move.y
			if arena_move.length() > 0.001:
				_move_unit_with_wall_collision(body, arena_move.normalized() * move.length() * 6.8 * float(hero.get("movement_bonus", 1.0)) * delta)
			if attack_requested:
				_deal_attack(hero, 1.0)
			if skill_requested and float(hero["skill_cd"]) <= 0.0:
				if _cast_hero_ability(hero, false):
					hero["skill_cd"] = 7.0
			if ultimate_requested and float(hero["ultimate_cd"]) <= 0.0:
				if _cast_hero_ability(hero, true):
					hero["ultimate_cd"] = 35.0
		else:
			_ai_hero(hero, delta)
		body.position.x = clampf(body.position.x, -20.5, 20.5)
		body.position.z = clampf(body.position.z, -20.5, 20.5)
		_animate_hero(hero, delta, body.position.distance_to(previous_position) > 0.01)
	attack_requested = false
	skill_requested = false
	ultimate_requested = false
	recall_requested = false


func _animate_hero(hero: Dictionary, delta: float, moving: bool) -> void:
	var phase := match_seconds * 9.0 + float(hero["walk_phase"])
	var swing := sin(phase) * 0.58 if moving else 0.0
	var arm_swing := swing * 0.72
	var attack_pulse := maxf(0.0, float(hero.get("attack_pulse", 0.0)) - delta)
	hero["attack_pulse"] = attack_pulse
	var visual := hero["visual"] as Node3D
	var idle_breath := sin(match_seconds * 2.4 + float(hero["walk_phase"])) * 0.018
	visual.position.y = (absf(sin(phase * 2.0)) * 0.045 if moving else idle_breath)
	var left_arm: Node3D = hero["left_arm"]
	var right_arm: Node3D = hero["right_arm"]
	var left_leg: Node3D = hero["left_leg"]
	var right_leg: Node3D = hero["right_leg"]
	left_leg.rotation.z = lerp_angle(left_leg.rotation.z, swing, delta * 12.0)
	right_leg.rotation.z = lerp_angle(right_leg.rotation.z, -swing, delta * 12.0)
	left_arm.rotation.z = lerp_angle(left_arm.rotation.z, deg_to_rad(18.0) - arm_swing, delta * 12.0)
	var attack_angle := -0.82 if attack_pulse > 0.0 else deg_to_rad(-18.0) + arm_swing
	right_arm.rotation.z = lerp_angle(right_arm.rotation.z, attack_angle, delta * (22.0 if attack_pulse > 0.0 else 12.0))

func _ai_hero(hero: Dictionary, delta: float) -> void:
	var body: Node3D = hero["node"]
	var team := int(hero["team"])
	var role := int(hero["index"])
	var lane_id := 1
	match role:
		0: lane_id = 2 # Warrior: EXP lane frontline.
		1: lane_id = 1 # Mage: Mid lane burst and wave clear.
		2: lane_id = 1 # Guardian: roam and protect teammates.
		3: lane_id = 0 # Ranger: Gold lane farming and turret pressure.
		4: lane_id = 0 # Assassin: jungle routes and enemy backline.
	var target := _ai_choose_target(hero, lane_id)
	var desired_range := 2.7
	var move_speed := 3.0
	match role:
		0:
			desired_range = 2.6
			move_speed = 3.15
		1:
			desired_range = 6.5
			move_speed = 2.8
		2:
			desired_range = 3.8
			move_speed = 2.9
		3:
			desired_range = 8.0
			move_speed = 2.75
		4:
			desired_range = 2.8
			move_speed = 3.45
	move_speed *= float(hero.get("movement_bonus", 1.0))
	# Low-health heroes disengage toward their own base instead of feeding repeatedly.
	var health_ratio := float(hero["hp"]) / maxf(float(hero.get("max_hp", HERO_MAX_HP)), 1.0)
	if health_ratio < (0.30 if role == 2 else 0.22):
		var home := Vector3(-15.0, 0.9, 15.0) if team == BLUE else Vector3(15.0, 0.9, -15.0)
		var retreat := home - body.position
		retreat.y = 0.0
		if retreat.length() > 1.0:
			_move_unit_with_wall_collision(body, retreat.normalized() * move_speed * 1.25 * delta)
		return
	if target.is_empty():
		return
	var target_node: Node3D = target["node"]
	var direction := target_node.global_position - body.global_position
	direction.y = 0.0
	var distance := direction.length()
	# Guardian stays close to a threatened ally; ranged roles kite instead of face-tanking.
	if role == 2:
		var ally := _ai_weakest_ally(body.position, team)
		if not ally.is_empty() and distance > 5.0:
			var ally_node: Node3D = ally["node"]
			var support_direction := ally_node.global_position - body.global_position
			support_direction.y = 0.0
			if support_direction.length() > 2.8:
				_move_unit_with_wall_collision(body, support_direction.normalized() * move_speed * delta)
		elif distance > desired_range:
			_move_unit_with_wall_collision(body, direction.normalized() * move_speed * delta)
	elif role in [1, 3] and distance < desired_range * 0.62:
		_move_unit_with_wall_collision(body, -direction.normalized() * move_speed * 0.85 * delta)
	elif distance > desired_range:
		_move_unit_with_wall_collision(body, direction.normalized() * move_speed * delta)
	# Role-specific ability timing: mage/ranger engage from range, assassin saves burst for heroes.
	var is_hero_target: bool = str(target.get("kind", "")) == "hero"
	var skill_range := 5.5
	var ultimate_range := 7.0
	if role == 1:
		skill_range = 8.0
		ultimate_range = 10.0
	elif role == 3:
		skill_range = 10.0
		ultimate_range = 14.0
	elif role == 2:
		skill_range = 5.0
		ultimate_range = 6.0
	elif role == 4:
		skill_range = 6.0
		ultimate_range = 7.0
	if float(hero["skill_cd"]) <= 0.0 and distance <= skill_range and (role != 4 or is_hero_target):
		if _cast_hero_ability(hero, false):
			hero["skill_cd"] = 7.5
	if float(hero["ultimate_cd"]) <= 0.0 and distance <= ultimate_range and (is_hero_target or role == 2 or role == 1):
		if _cast_hero_ability(hero, true):
			hero["ultimate_cd"] = 36.0
	var attack_range := 2.7 if role in [0, 2, 4] else (8.0 if role == 1 else 9.5)
	if distance <= attack_range and float(hero["cooldown"]) <= 0.0:
		var damage := 18.0 * float(hero.get("attack_bonus", 1.0))
		if role == 0:
			damage = 22.0 * float(hero.get("attack_bonus", 1.0))
		elif role == 3:
			damage = 16.0 * float(hero.get("attack_bonus", 1.0))
		elif role == 4 and is_hero_target:
			damage = 26.0 * float(hero.get("attack_bonus", 1.0))
		damage *= float(hero.get("attack_bonus", 1.0))
		_apply_damage(target, damage)
		hero["cooldown"] = (0.82 if role != 3 else 0.95) / float(hero.get("attack_speed_bonus", 1.0))


func _ai_choose_target(hero: Dictionary, lane_id: int) -> Dictionary:
	var body: Node3D = hero["node"]
	var team := int(hero["team"])
	var role := int(hero["index"])
	var best: Dictionary = {}
	var best_score := 99999.0
	for enemy in heroes:
		if int(enemy["team"]) == team or float(enemy["hp"]) <= 0.0:
			continue
		var enemy_node := enemy["node"] as Node3D
		var distance := body.position.distance_to(enemy_node.position)
		var score := distance
		if role == 4:
			score -= 5.0 # Assassin actively seeks exposed enemy heroes.
		elif role == 2:
			score -= 2.5 # Guardian peels for nearby allies.
		elif role == 0:
			score -= 1.5
		if score < best_score and distance < (15.0 if role == 4 else 11.0):
			best_score = score
			best = {"kind": "hero", "node": enemy_node, "data": enemy}
	# Attack enemy minions on the assigned lane to create a real push window.
	for minion in minions:
		if int(minion["team"]) == team or int(minion["lane_id"]) != lane_id or float(minion["hp"]) <= 0.0:
			continue
		var minion_node := minion["node"] as Node3D
		var distance := body.position.distance_to(minion_node.position)
		var score := distance + (0.0 if best.is_empty() else 2.0)
		if score < best_score:
			best_score = score
			best = {"kind": "minion", "node": minion_node, "data": minion}
	# Assassin periodically clears neutral camps when no nearby fight is available.
	if role == 4 and best_score > 8.0:
		for monster in neutral_monsters:
			if float(monster["hp"]) <= 0.0:
				continue
			var monster_node := monster["node"] as Node3D
			var distance := body.position.distance_to(monster_node.position)
			if distance < best_score:
				best_score = distance
				best = {"kind": "neutral", "node": monster_node, "data": monster}
	# Lane roles help siege the correct turret, then the Nexus, rather than wandering randomly.
	var push_target := _lane_push_target(team, lane_id)
	if not push_target.is_empty():
		var push_node: Node3D = push_target["node"]
		var push_distance := body.position.distance_to(push_node.position)
		var siege_score := push_distance + (4.0 if not best.is_empty() else 0.0)
		if siege_score < best_score or best.is_empty():
			best = push_target
	return best


func _ai_weakest_ally(origin: Vector3, own_team: int) -> Dictionary:
	var weakest: Dictionary = {}
	var lowest_ratio := 1.1
	for ally in heroes:
		if int(ally["team"]) != own_team or float(ally["hp"]) <= 0.0:
			continue
		var distance := origin.distance_to((ally["node"] as Node3D).position)
		var ratio := float(ally["hp"]) / maxf(float(ally.get("max_hp", HERO_MAX_HP)), 1.0)
		if distance < 8.0 and ratio < lowest_ratio:
			lowest_ratio = ratio
			weakest = ally
	return weakest


func _cast_hero_ability(hero: Dictionary, ultimate: bool) -> bool:
	var body: Node3D = hero["node"]
	var team := int(hero["team"])
	var role := int(hero["index"])
	var target := _nearest_unit_target(body.position, team)
	if target.is_empty():
		target = _nearest_target(body.position, team, true)
	if target.is_empty():
		return false
	var target_node: Node3D = target["node"]
	var distance := body.global_position.distance_to(target_node.global_position)
	var power := 1.0
	var reach := 5.5
	var radius := 0.0
	match role:
		0: # Warrior: heavy close-range cleave.
			power = 2.5 if not ultimate else 4.0
			reach = 5.5 if not ultimate else 6.5
			radius = 2.2 if ultimate else 0.0
		1: # Mage: ranged arcane burst and larger ultimate blast.
			power = 1.8 if not ultimate else 3.0
			reach = 8.0 if not ultimate else 10.0
			radius = 3.2 if not ultimate else 5.0
		2: # Guardian: restore some health, then shock nearby enemies.
			if not ultimate:
				power = 1.5
				reach = 5.0
				radius = 2.5
			else:
				power = 2.8
				reach = 6.0
				radius = 5.0
		3: # Ranger: long-range piercing shot.
			power = 2.0 if not ultimate else 4.2
			reach = 10.0 if not ultimate else 14.0
		4: # Assassin: high single-target burst.
			power = 2.8 if not ultimate else 4.8
			reach = 6.0 if not ultimate else 7.0
	reach *= ARENA_SCALE
	radius *= ARENA_SCALE
	if distance > reach:
		return false
	if role == 2 and not ultimate:
		hero["hp"] = minf(float(hero.get("max_hp", HERO_MAX_HP)), float(hero["hp"]) + 32.0)
	if radius > 0.0:
		var targets: Array[Dictionary] = []
		for enemy in heroes:
			if int(enemy["team"]) != team and float(enemy["hp"]) > 0.0:
				if (enemy["node"] as Node3D).global_position.distance_to(target_node.global_position) <= radius:
					targets.append({"kind": "hero", "node": enemy["node"], "data": enemy})
		for enemy_minion in minions:
			if int(enemy_minion["team"]) != team and float(enemy_minion["hp"]) > 0.0:
				if (enemy_minion["node"] as Node3D).global_position.distance_to(target_node.global_position) <= radius:
					targets.append({"kind": "minion", "node": enemy_minion["node"], "data": enemy_minion})
		if targets.is_empty():
			targets.append(target)
		for hit in targets:
			_apply_damage(hit, (34.0 if hit["kind"] == "hero" else 38.0) * power * float(hero.get("attack_bonus", 1.0)) * float(hero.get("magic_bonus", 1.0)))
	else:
		_apply_damage(target, (34.0 if target["kind"] == "hero" else 38.0) * power * float(hero.get("attack_bonus", 1.0)) * float(hero.get("magic_bonus", 1.0)))
	return true


func _deal_attack(hero: Dictionary, multiplier: float) -> void:
	if float(hero["cooldown"]) > 0.0 and multiplier < 2.0:
		return
	var body: Node3D = hero["node"]
	# Manual attack prioritizes enemy heroes, then enemy minions.
	var target := _nearest_unit_target(body.position, int(hero["team"]))
	if target.is_empty():
		target = _nearest_target(body.position, int(hero["team"]), true)
	if target.is_empty():
		return
	var target_node: Node3D = target["node"]
	var attack_range := (5.2 if multiplier > 1.5 else PLAYER_BASIC_ATTACK_RANGE) * ARENA_SCALE
	if body.global_position.distance_to(target_node.global_position) > attack_range:
		return
	_fire_laser(body.global_position + Vector3(0, 0.82, 0), target_node.global_position + Vector3(0, 0.72, 0), int(hero["team"]))
	var base_damage := 26.0 if target["kind"] == "hero" else 30.0
	_apply_damage(target, base_damage * multiplier * float(hero.get("attack_bonus", 1.0)))
	hero["cooldown"] = 0.70 / float(hero.get("attack_speed_bonus", 1.0))
	hero["attack_pulse"] = 0.20

func _nearest_unit_target(origin: Vector3, own_team: int) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := 9999.0
	for hero in heroes:
		if int(hero["team"]) == own_team or float(hero["hp"]) <= 0.0:
			continue
		var d := origin.distance_to((hero["node"] as Node3D).position)
		if d < nearest_distance:
			nearest_distance = d
			nearest = {"kind": "hero", "node": hero["node"], "data": hero}
	for minion in minions:
		if int(minion["team"]) == own_team or float(minion["hp"]) <= 0.0:
			continue
		var d := origin.distance_to((minion["node"] as Node3D).position)
		if d < nearest_distance:
			nearest_distance = d
			nearest = {"kind": "minion", "node": minion["node"], "data": minion}
	return nearest

func _nearest_target(origin: Vector3, own_team: int, include_minions: bool) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := 9999.0
	for hero in heroes:
		if int(hero["team"]) == own_team or float(hero["hp"]) <= 0.0:
			continue
		var d := origin.distance_to((hero["node"] as Node3D).position)
		if d < nearest_distance:
			nearest_distance = d
			nearest = {"kind": "hero", "node": hero["node"], "data": hero}
	if include_minions:
		for minion in minions:
			if int(minion["team"]) == own_team or float(minion["hp"]) <= 0.0:
				continue
			var d := origin.distance_to((minion["node"] as Node3D).position)
			if d < nearest_distance:
				nearest_distance = d
				nearest = {"kind": "minion", "node": minion["node"], "data": minion}
	for monster in neutral_monsters:
		if float(monster["hp"]) <= 0.0:
			continue
		var d := origin.distance_to((monster["node"] as Node3D).position)
		if d < nearest_distance:
			nearest_distance = d
			nearest = {"kind": "neutral", "node": monster["node"], "data": monster}
	for structure in structures:
		if int(structure["team"]) == own_team or float(structure["hp"]) <= 0.0:
			continue
		var d := origin.distance_to((structure["node"] as Node3D).position)
		if d < nearest_distance:
			nearest_distance = d
			nearest = {"kind": "structure", "node": structure["node"], "data": structure}
	return nearest

func _create_unit_hp_bar(parent: Node3D, height: float, width: float) -> MeshInstance3D:
	var holder := Node3D.new()
	holder.position = Vector3(0.0, height, 0.0)
	parent.add_child(holder)
	var background := MeshInstance3D.new()
	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(width, 0.085, 0.055)
	background.mesh = back_mesh
	background.material_override = _material(Color(0.035, 0.035, 0.04))
	holder.add_child(background)
	var fill := MeshInstance3D.new()
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(width - 0.035, 0.052, 0.065)
	fill.mesh = fill_mesh
	fill.position.z = -0.012
	fill.material_override = _material(Color(0.18, 0.88, 0.30))
	holder.add_child(fill)
	fill.set_meta("full_width", width - 0.035)
	return fill

func _update_unit_health_bars() -> void:
	# Health bars belong only to heroes and structures (turrets / Nexuses).
	# Minions keep their HP values for combat but never show an overhead indicator.
	for unit in heroes + structures:
		if not unit.has("hp_fill"):
			continue
		var fill: MeshInstance3D = unit["hp_fill"]
		var holder := fill.get_parent() as Node3D
		# Keep the bar horizontal in screen space and readable from the active camera.
		if holder != null and battlefield_camera != null:
			holder.global_basis = battlefield_camera.global_basis
		var width := float(unit["hp_bar_width"])
		var max_hp := float(unit.get("max_hp", HERO_MAX_HP))
		var ratio := clampf(float(unit["hp"]) / max_hp, 0.0, 1.0)
		fill.scale.x = ratio
		fill.position.x = -(width - 0.035) * (1.0 - ratio) * 0.5
		var should_show := ratio > 0.0 and (unit["node"] as Node3D).visible
		# Turret HP is shown only while an enemy enters its effective attack range.
		if String(unit.get("kind", "")) == "turret":
			should_show = should_show and _has_enemy_in_turret_range(unit)
		fill.visible = should_show
		var material := fill.material_override as StandardMaterial3D
		if material != null:
			material.albedo_color = Color(0.18, 0.88, 0.30)

func _has_enemy_in_turret_range(turret: Dictionary) -> bool:
	var body := turret["node"] as Node3D
	var max_distance := TURRET_ATTACK_RANGE * ARENA_SCALE
	for enemy_minion in minions:
		if int(enemy_minion["team"]) == int(turret["team"]) or int(enemy_minion["lane_id"]) != int(turret["lane_id"]) or float(enemy_minion["hp"]) <= 0.0:
			continue
		var enemy_node := enemy_minion["node"] as Node3D
		if Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(enemy_node.global_position.x, enemy_node.global_position.z)) <= max_distance:
			return true
	for enemy_hero in heroes:
		if int(enemy_hero["team"]) == int(turret["team"]) or float(enemy_hero["hp"]) <= 0.0 or _is_hero_in_safe_base(enemy_hero):
			continue
		var enemy_node := enemy_hero["node"] as Node3D
		if Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(enemy_node.global_position.x, enemy_node.global_position.z)) <= max_distance:
			return true
	return false

func _is_hero_in_safe_base(hero_data: Dictionary) -> bool:
	var hero_node := hero_data["node"] as Node3D
	var base_position := (Vector3(-15.0, 0.9, 15.0) if int(hero_data["team"]) == BLUE else Vector3(15.0, 0.9, -15.0)) * ARENA_SCALE
	return Vector2(hero_node.global_position.x, hero_node.global_position.z).distance_to(Vector2(base_position.x, base_position.z)) <= BASE_HEAL_RADIUS

func _build_item_shop(layer: CanvasLayer) -> void:
	shop_panel = PanelContainer.new()
	shop_panel.name = "InMatchItemShop"
	shop_panel.anchor_left = 0.5
	shop_panel.anchor_top = 0.5
	shop_panel.anchor_right = 0.5
	shop_panel.anchor_bottom = 0.5
	shop_panel.offset_left = -190.0
	shop_panel.offset_top = -168.0
	shop_panel.offset_right = 190.0
	shop_panel.offset_bottom = 168.0
	shop_panel.visible = false
	shop_panel.z_index = 30
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.065, 0.09, 0.98)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.76, 0.66, 0.34)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	shop_panel.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	shop_panel.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := Label.new()
	title.text = "TOKO PERLENGKAPAN"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	header.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.custom_minimum_size = Vector2(38, 32)
	close.pressed.connect(_toggle_item_shop)
	header.add_child(close)
	shop_status_label = Label.new()
	shop_status_label.text = "Pilih item. Pembelian hanya tersedia di area markas."
	shop_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_status_label.add_theme_font_size_override("font_size", 12)
	content.add_child(shop_status_label)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	for item in ITEM_CATALOG:
		var buy := Button.new()
		buy.custom_minimum_size = Vector2(166, 66)
		buy.text = "%s\n%s • %d Gold" % [str(item["name"]), str(item["desc"]), int(item["price"])]
		buy.add_theme_font_size_override("font_size", 12)
		buy.pressed.connect(_buy_item.bind(str(item["id"])))
		grid.add_child(buy)
	layer.add_child(shop_panel)

func _toggle_item_shop() -> void:
	if shop_panel == null:
		return
	shop_panel.visible = not shop_panel.visible
	_update_item_shop()

func _buy_item(item_id: String) -> void:
	if heroes.is_empty():
		return
	var player: Dictionary = heroes[0]
	var item: Dictionary = {}
	for entry in ITEM_CATALOG:
		if str(entry["id"]) == item_id:
			item = entry
			break
	if item.is_empty():
		return
	if not _is_hero_in_safe_base(player):
		shop_status_label.text = "Kembali ke area markas untuk membeli item."
		return
	var owned: Array = player.get("items", [])
	if owned.has(item_id):
		shop_status_label.text = "Item ini sudah dimiliki. Pilih perlengkapan lain."
		return
	if owned.size() >= HERO_ITEM_SLOT_COUNT:
		shop_status_label.text = "Enam slot item sudah penuh. Tidak bisa membeli lagi."
		return
	var price := int(item["price"])
	if int(player.get("gold", HERO_BASE_GOLD)) < price:
		shop_status_label.text = "Gold belum cukup. Butuh %d Gold." % price
		return
	player["gold"] = int(player.get("gold", HERO_BASE_GOLD)) - price
	owned.append(item_id)
	player["items"] = owned
	player["attack_bonus"] = float(player.get("attack_bonus", 1.0)) + float(item.get("attack", 0.0))
	player["defense_bonus"] = float(player.get("defense_bonus", 0.0)) + float(item.get("defense", 0.0))
	player["magic_bonus"] = float(player.get("magic_bonus", 1.0)) + float(item.get("magic", 0.0))
	player["movement_bonus"] = float(player.get("movement_bonus", 1.0)) + float(item.get("movement", 0.0))
	player["attack_speed_bonus"] = float(player.get("attack_speed_bonus", 1.0)) + float(item.get("haste", 0.0))
	if float(item.get("health", 0.0)) > 0.0:
		player["max_hp"] = float(player.get("max_hp", HERO_MAX_HP)) + float(item["health"])
		player["hp"] = float(player["hp"]) + float(item["health"])
	shop_status_label.text = "%s berhasil dibeli!" % str(item["name"])
	_update_item_shop()
	_update_ui()

func _update_item_shop() -> void:
	if heroes.is_empty() or shop_status_label == null:
		return
	var player: Dictionary = heroes[0]
	var owned: Array = player.get("items", [])
	var gold := int(player.get("gold", HERO_BASE_GOLD))
	if not _is_hero_in_safe_base(player):
		shop_status_label.text = "Toko markas • Gold %d • Dekati markas untuk membeli" % gold
	else:
		shop_status_label.text = "Gold %d • Slot item %d/%d" % [gold, owned.size(), HERO_ITEM_SLOT_COUNT]

func _auto_buy_ai_item(hero: Dictionary) -> void:
	if bool(hero.get("player", false)) or int(hero.get("items", []).size()) >= HERO_ITEM_SLOT_COUNT:
		return
	var body := hero["node"] as Node3D
	var home := Vector3(-15.0, 0.9, 15.0) if int(hero["team"]) == BLUE else Vector3(15.0, 0.9, -15.0)
	if body.global_position.distance_to(home * ARENA_SCALE) > BASE_HEAL_RADIUS:
		return
	var role := int(hero["index"])
	var preference := ["blade", "armor", "arcane", "boots", "vitality", "haste"]
	if role == 1:
		preference = ["arcane", "boots", "vitality", "armor", "haste", "blade"]
	elif role == 2:
		preference = ["armor", "vitality", "boots", "haste", "blade", "arcane"]
	elif role == 3:
		preference = ["blade", "haste", "boots", "vitality", "armor", "arcane"]
	elif role == 4:
		preference = ["blade", "boots", "haste", "vitality", "armor", "arcane"]
	for wanted in preference:
		for item in ITEM_CATALOG:
			if str(item["id"]) == wanted and int(hero.get("gold", HERO_BASE_GOLD)) >= int(item["price"]) and not hero.get("items", []).has(wanted):
				_apply_item_to_hero(hero, item)
				return

func _apply_item_to_hero(hero: Dictionary, item: Dictionary) -> void:
	var owned: Array = hero.get("items", [])
	if owned.size() >= HERO_ITEM_SLOT_COUNT or owned.has(str(item["id"])):
		return
	hero["gold"] = int(hero.get("gold", HERO_BASE_GOLD)) - int(item["price"])
	owned.append(str(item["id"]))
	hero["items"] = owned
	hero["attack_bonus"] = float(hero.get("attack_bonus", 1.0)) + float(item.get("attack", 0.0))
	hero["defense_bonus"] = float(hero.get("defense_bonus", 0.0)) + float(item.get("defense", 0.0))
	hero["magic_bonus"] = float(hero.get("magic_bonus", 1.0)) + float(item.get("magic", 0.0))
	hero["movement_bonus"] = float(hero.get("movement_bonus", 1.0)) + float(item.get("movement", 0.0))
	hero["attack_speed_bonus"] = float(hero.get("attack_speed_bonus", 1.0)) + float(item.get("haste", 0.0))
	if float(item.get("health", 0.0)) > 0.0:
		hero["max_hp"] = float(hero.get("max_hp", HERO_MAX_HP)) + float(item["health"])
		hero["hp"] = float(hero["hp"]) + float(item["health"])

func _xp_needed_for_level(level: int) -> float:
	return 100.0 + float(maxi(level - 1, 0)) * 55.0

func _award_nearby_team_progression(team: int, defeated_position: Vector3, xp_reward: float, gold_reward: int) -> void:
	# Share rewards with allied heroes close enough to participate in the fight.
	for hero in heroes:
		if int(hero["team"]) != team or float(hero["hp"]) <= 0.0:
			continue
		var hero_node := hero["node"] as Node3D
		if hero_node.global_position.distance_to(defeated_position) > 12.0 * ARENA_SCALE:
			continue
		hero["gold"] = int(hero.get("gold", HERO_BASE_GOLD)) + gold_reward
		_auto_buy_ai_item(hero)
		if int(hero.get("level", 1)) >= HERO_MAX_LEVEL:
			continue
		hero["xp"] = float(hero.get("xp", 0.0)) + xp_reward
		while int(hero["level"]) < HERO_MAX_LEVEL and float(hero["xp"]) >= _xp_needed_for_level(int(hero["level"])):
			hero["xp"] = float(hero["xp"]) - _xp_needed_for_level(int(hero["level"]))
			hero["level"] = int(hero["level"]) + 1
			var new_max_hp := HERO_MAX_HP + float(int(hero["level"]) - 1) * 18.0
			hero["max_hp"] = new_max_hp
			hero["hp"] = minf(new_max_hp, float(hero["hp"]) + 45.0)
			hero["attack_bonus"] = 1.0 + float(int(hero["level"]) - 1) * 0.035

func _apply_damage(target: Dictionary, amount: float) -> void:
	var data: Dictionary = target["data"]
	if target["kind"] == "hero":
		if _is_hero_in_safe_base(data):
			return
		if float(data.get("recall_time", 0.0)) > 0.0:
			data["recall_time"] = 0.0
	var final_damage := amount
	if target["kind"] == "hero":
		var defense := maxf(0.0, float(data.get("defense_bonus", 0.0)))
		final_damage *= 100.0 / (100.0 + defense)
	data["hp"] = maxf(0.0, float(data["hp"]) - final_damage)
	if float(data["hp"]) <= 0.0:
		var defeated_team := int(data.get("team", -1))
		if target["kind"] == "neutral":
			_award_nearby_team_progression(BLUE, (data["node"] as Node3D).global_position, 80.0, 35)
			_award_nearby_team_progression(RED, (data["node"] as Node3D).global_position, 80.0, 35)
		elif defeated_team in [BLUE, RED]:
			var xp_reward := 180.0 if target["kind"] == "hero" else (25.0 if target["kind"] == "minion" else 100.0)
			var gold_reward := 120 if target["kind"] == "hero" else (12 if target["kind"] == "minion" else 80)
			_award_nearby_team_progression(1 - defeated_team, (data["node"] as Node3D).global_position, xp_reward, gold_reward)
		if target["kind"] == "hero":
			data["respawn"] = HERO_RESPAWN_TIME
			(data["node"] as Node3D).visible = false
		elif target["kind"] == "structure" or target["kind"] == "neutral":
			(data["node"] as Node3D).visible = false
			if data.has("hp_fill"):
				(data["hp_fill"] as MeshInstance3D).visible = false

func _spawn_wave() -> void:
	# One minion lane group on each of the three routes per wave.
	for team in [BLUE, RED]:
		for lane_x in [-11.0, 0.0, 11.0]:
			var direction := 1.0 if team == BLUE else -1.0
			var lane_id := [-11.0, 0.0, 11.0].find(lane_x)
			var progress := 0.025 if team == BLUE else 0.975
			var spawn := _lane_point(lane_id, progress)
			var body := Node3D.new()
			body.position = spawn
			var team_color := Color(0.20, 0.58, 0.98) if team == BLUE else Color(0.95, 0.30, 0.22)
			var armor_color := Color(0.10, 0.25, 0.42) if team == BLUE else Color(0.40, 0.12, 0.10)
			var legs := MeshInstance3D.new()
			var leg_mesh := BoxMesh.new()
			leg_mesh.size = Vector3(0.18, 0.30, 0.20)
			legs.mesh = leg_mesh
			legs.position = Vector3(0, 0.15, 0)
			legs.material_override = _material(armor_color)
			body.add_child(legs)
			var torso := MeshInstance3D.new()
			var torso_mesh := CapsuleMesh.new()
			torso_mesh.radius = 0.31
			torso_mesh.height = 0.68
			torso.mesh = torso_mesh
			torso.position.y = 0.48
			torso.material_override = _material(team_color)
			body.add_child(torso)
			var shoulder := MeshInstance3D.new()
			var shoulder_mesh := BoxMesh.new()
			shoulder_mesh.size = Vector3(0.76, 0.16, 0.48)
			shoulder.mesh = shoulder_mesh
			shoulder.position.y = 0.68
			shoulder.material_override = _material(armor_color.lightened(0.22))
			body.add_child(shoulder)
			var belt := MeshInstance3D.new()
			var belt_mesh := BoxMesh.new()
			belt_mesh.size = Vector3(0.48, 0.12, 0.45)
			belt.mesh = belt_mesh
			belt.position.y = 0.30
			belt.material_override = _material(Color(0.78, 0.66, 0.34))
			body.add_child(belt)
			var chest_plate := MeshInstance3D.new()
			var chest_mesh := BoxMesh.new()
			chest_mesh.size = Vector3(0.48, 0.28, 0.46)
			chest_plate.mesh = chest_mesh
			chest_plate.position = Vector3(0, 0.49, -0.035)
			chest_plate.material_override = _material(armor_color.lightened(0.28))
			body.add_child(chest_plate)
			var head := MeshInstance3D.new()
			var head_mesh := SphereMesh.new()
			head_mesh.radius = 0.22
			head_mesh.height = 0.42
			head.mesh = head_mesh
			head.position = Vector3(0, 0.88, 0)
			head.material_override = _material(Color(0.78, 0.65, 0.48))
			body.add_child(head)
			var helmet := MeshInstance3D.new()
			var helmet_mesh := SphereMesh.new()
			helmet_mesh.radius = 0.25
			helmet_mesh.height = 0.24
			helmet.mesh = helmet_mesh
			helmet.position = Vector3(0, 1.02, 0)
			helmet.material_override = _material(armor_color.lightened(0.25))
			body.add_child(helmet)
			var weapon := MeshInstance3D.new()
			var weapon_mesh := BoxMesh.new()
			weapon_mesh.size = Vector3(0.10, 0.62, 0.12)
			weapon.mesh = weapon_mesh
			weapon.position = Vector3(0.40, 0.54, -0.02)
			weapon.rotation.z = -0.32
			weapon.material_override = _material(Color(0.72, 0.76, 0.78))
			body.add_child(weapon)
			battlefield_root.add_child(body)
			minions.append({"node": body, "team": team, "hp": MINION_MAX_HP, "direction": direction, "lane_id": lane_id, "progress": progress, "cooldown": 0.0})

func _update_minions(delta: float) -> void:
	for minion in minions:
		if float(minion["hp"]) <= 0.0:
			(minion["node"] as Node3D).queue_free()
			continue
		minion["cooldown"] = maxf(0.0, float(minion["cooldown"]) - delta)
		var body := minion["node"] as Node3D
		var team := int(minion["team"])
		var lane_id := int(minion["lane_id"])
		var progress := float(minion["progress"])
		# Minions only fight enemy minions on their own lane. They never chase
		# heroes or neutral jungle monsters away from the marked lane path.
		var target := _nearest_lane_enemy_minion(body.global_position, team, lane_id)
		if target.is_empty():
			target = _lane_push_target(team, lane_id)
		var attack_range := 2.1 * ARENA_SCALE
		if not target.is_empty() and body.global_position.distance_to((target["node"] as Node3D).global_position) <= attack_range:
			if float(minion["cooldown"]) <= 0.0:
				_apply_damage(target, 10.0 if target["kind"] == "minion" else (8.0 if target["kind"] == "hero" else 12.0))
				minion["cooldown"] = 1.15
		else:
			# Advance only along this minion's Gold / Mid / EXP spline.
			var next_progress := clampf(progress + float(minion["direction"]) * (1.25 / 42.0) * delta, 0.0, 1.0)
			minion["progress"] = next_progress
			var next_position := _lane_point(lane_id, next_progress) * ARENA_SCALE
			_move_unit_with_wall_collision(body, next_position - body.global_position)
	minions = minions.filter(func(m): return float(m["hp"]) > 0.0)

func _nearest_lane_enemy_minion(origin: Vector3, own_team: int, lane_id: int) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := 2.1 * ARENA_SCALE
	for enemy_minion in minions:
		if int(enemy_minion["team"]) == own_team or int(enemy_minion["lane_id"]) != lane_id or float(enemy_minion["hp"]) <= 0.0:
			continue
		var enemy_node := enemy_minion["node"] as Node3D
		var distance := origin.distance_to(enemy_node.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = {"kind": "minion", "node": enemy_node, "data": enemy_minion}
	return nearest

func _lane_push_target(own_team: int, lane_id: int) -> Dictionary:
	# Each lane must destroy its defending turret before it can damage the Nexus.
	# Blue attacks the RED turret at 70% lane progress; RED attacks BLUE at 30%.
	for turret in turrets:
		if int(turret["team"]) != own_team and int(turret["lane_id"]) == lane_id and float(turret["hp"]) > 0.0:
			return {"kind": "structure", "node": turret["node"], "data": turret}
	for structure in structures:
		if structure["kind"] == "nexus" and int(structure["team"]) != own_team and float(structure["hp"]) > 0.0:
			return {"kind": "structure", "node": structure["node"], "data": structure}
	return {}

func _add_turret(pos: Vector3, team: int, lane_id: int) -> void:
	var tint := Color(0.22, 0.56, 0.96) if team == BLUE else Color(0.94, 0.28, 0.20)
	var dark_tint := Color(0.12, 0.25, 0.38) if team == BLUE else Color(0.38, 0.15, 0.12)
	var body := Node3D.new()
	body.name = "Turret_%s_Lane_%d" % ["Blue" if team == BLUE else "Red", lane_id]
	body.position = pos
	battlefield_root.add_child(body)
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 1.0
	base_mesh.bottom_radius = 1.22
	base_mesh.height = 0.42
	base.mesh = base_mesh
	base.position.y = 0.22
	base.material_override = _material(Color(0.34, 0.36, 0.35))
	body.add_child(base)
	var pedestal := MeshInstance3D.new()
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.top_radius = 0.72
	pedestal_mesh.bottom_radius = 0.92
	pedestal_mesh.height = 0.78
	pedestal.mesh = pedestal_mesh
	pedestal.position.y = 0.78
	pedestal.material_override = _material(dark_tint)
	body.add_child(pedestal)
	var tower := MeshInstance3D.new()
	var tower_mesh := CylinderMesh.new()
	tower_mesh.top_radius = 0.56
	tower_mesh.bottom_radius = 0.72
	tower_mesh.height = 1.25
	tower.mesh = tower_mesh
	tower.position.y = 1.62
	tower.material_override = _material(tint)
	body.add_child(tower)
	for side in [-1.0, 1.0]:
		var armor := MeshInstance3D.new()
		armor.name = "Curved turret side armor"
		armor.mesh = _organic_sphere_mesh(0.07, int(side * 3.0 + lane_id))
		armor.scale = Vector3(0.18, 0.48, 0.50)
		armor.position = Vector3(side * 0.52, 1.62, 0)
		armor.material_override = _material(Color(0.62, 0.68, 0.72) if team == BLUE else Color(0.68, 0.48, 0.40))
		body.add_child(armor)
	var crown := MeshInstance3D.new()
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.20
	crown_mesh.bottom_radius = 0.62
	crown_mesh.height = 0.38
	crown.mesh = crown_mesh
	crown.position.y = 2.42
	crown.material_override = _material(tint.lightened(0.18))
	body.add_child(crown)
	var crystal := MeshInstance3D.new()
	crystal.mesh = _organic_sphere_mesh(0.035, lane_id + team * 5)
	crystal.scale = Vector3(0.72, 1.25, 0.72)
	crystal.position.y = 2.83
	crystal.material_override = _emissive_material(tint.lightened(0.48), 0.62)
	body.add_child(crystal)
	var range_ring := _create_range_ring(body, TURRET_ATTACK_RANGE, Color(1.0, 0.24, 0.16, 0.48))
	range_ring.name = "TurretAttackRange"
	var turret_data := {"node": body, "team": team, "lane_id": lane_id, "hp": 650.0, "max_hp": 650.0, "cooldown": 0.0, "kind": "turret", "name": "Turret", "range_ring": range_ring}
	turret_data["hp_fill"] = _create_unit_hp_bar(body, 3.25, 1.55)
	turret_data["hp_bar_width"] = 1.55
	turrets.append(turret_data)
	structures.append(turret_data)

func _update_turrets(delta: float) -> void:
	for turret in turrets:
		turret["cooldown"] = maxf(0.0, float(turret["cooldown"]) - delta)
		if float(turret["hp"]) <= 0.0:
			(turret["node"] as Node3D).visible = false
			continue
		var body := turret["node"] as Node3D
		var target: Dictionary = {}
		var nearest_distance := TURRET_ATTACK_RANGE * ARENA_SCALE
		for enemy_minion in minions:
			if int(enemy_minion["team"]) == int(turret["team"]) or int(enemy_minion["lane_id"]) != int(turret["lane_id"]) or float(enemy_minion["hp"]) <= 0.0:
				continue
			var enemy_node := enemy_minion["node"] as Node3D
			var distance := Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(enemy_node.global_position.x, enemy_node.global_position.z))
			if distance <= nearest_distance:
				nearest_distance = distance
				target = {"kind": "minion", "node": enemy_node, "data": enemy_minion}
		if target.is_empty():
			for enemy_hero in heroes:
				if int(enemy_hero["team"]) == int(turret["team"]) or float(enemy_hero["hp"]) <= 0.0:
					continue
				# Do not acquire targets protected by their own Nexus courtyard.
				if _is_hero_in_safe_base(enemy_hero):
					continue
				var enemy_node := enemy_hero["node"] as Node3D
				var distance := Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(enemy_node.global_position.x, enemy_node.global_position.z))
				if distance <= nearest_distance:
					nearest_distance = distance
					target = {"kind": "hero", "node": enemy_node, "data": enemy_hero}
		if not target.is_empty() and float(turret["cooldown"]) <= 0.0:
			var target_node := target["node"] as Node3D
			_fire_laser(body.global_position + Vector3(0, 2.78, 0), target_node.global_position + Vector3(0, 0.75, 0), int(turret["team"]))
			_apply_damage(target, 18.0 if target["kind"] == "minion" else 32.0)
			turret["cooldown"] = 1.35

func _fire_laser(from: Vector3, to: Vector3, team: int) -> void:
	# Attack positions arrive in world space; convert them before parenting
	# effects under the scaled battlefield root to avoid a second scale factor.
	var local_from := battlefield_root.to_local(from)
	var local_to := battlefield_root.to_local(to)
	var direction := local_to - local_from
	var distance := direction.length()
	if distance <= 0.01:
		return
	var tint := Color(0.30, 0.82, 1.0) if team == BLUE else Color(1.0, 0.34, 0.20)
	var beam := MeshInstance3D.new()
	beam.name = "AttackBeam"
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.035
	beam_mesh.bottom_radius = 0.055
	beam_mesh.height = 1.0
	beam.mesh = beam_mesh
	beam.material_override = _emissive_material(tint, 3.2)
	beam.position = (local_from + local_to) * 0.5
	beam.basis = Basis(Quaternion(Vector3.UP, direction.normalized()))
	beam.scale = Vector3(1.0, distance, 1.0)
	battlefield_root.add_child(beam)
	var impact := MeshInstance3D.new()
	impact.name = "AttackImpactFlash"
	var impact_mesh := SphereMesh.new()
	impact_mesh.radius = 0.14
	impact_mesh.height = 0.28
	impact.mesh = impact_mesh
	impact.position = local_to
	impact.material_override = _emissive_material(tint.lightened(0.24), 2.6)
	battlefield_root.add_child(impact)
	var cleanup := get_tree().create_timer(0.18)
	cleanup.timeout.connect(func():
		if is_instance_valid(beam):
			beam.queue_free()
		if is_instance_valid(impact):
			impact.queue_free()
	)

func _create_range_ring(parent: Node3D, radius: float, tint: Color) -> MeshInstance3D:
	# A very thin, flat ground indicator (not a vertical dome or force field).
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.035
	torus.outer_radius = radius
	ring.mesh = torus
	# TorusMesh is already aligned to the ground plane (XZ).
	ring.position.y = 0.025
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.roughness = 1.0
	ring.material_override = material
	ring.visible = false
	parent.add_child(ring)
	return ring

func _check_match_end() -> void:
	for structure in structures:
		if structure["kind"] != "nexus" or float(structure["hp"]) > 0.0:
			continue
		game_over = true
		var player_won := int(structure["team"]) == RED
		_show_match_result(player_won)
		return

func _show_match_result(player_won: bool) -> void:
	if result_overlay != null:
		return
	result_overlay = Control.new()
	result_overlay.name = "MatchResultOverlay"
	result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.045, 0.82)
	result_overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -210.0
	panel.offset_top = -145.0
	panel.offset_right = 210.0
	panel.offset_bottom = 145.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.085, 0.12, 0.98)
	panel_style.border_width_left = 3
	panel_style.border_width_top = 3
	panel_style.border_width_right = 3
	panel_style.border_width_bottom = 3
	panel_style.border_color = Color(0.95, 0.72, 0.20) if player_won else Color(0.82, 0.20, 0.18)
	panel_style.corner_radius_top_left = 18
	panel_style.corner_radius_top_right = 18
	panel_style.corner_radius_bottom_left = 18
	panel_style.corner_radius_bottom_right = 18
	panel.add_theme_stylebox_override("panel", panel_style)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var title := Label.new()
	title.text = "MENANG!" if player_won else "KALAH!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.24) if player_won else Color(1.0, 0.30, 0.25))
	content.add_child(title)
	var detail := Label.new()
	detail.text = "Markas lawan berhasil dihancurkan" if player_won else "Markas tim biru telah dihancurkan"
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 17)
	detail.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	content.add_child(detail)
	var hint := Label.new()
	hint.text = "DURASI %02d:%02d  •  PERTANDINGAN SELESAI" % [int(match_seconds) / 60, int(match_seconds) % 60]
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.62, 0.72, 0.82))
	content.add_child(hint)
	var replay_button := Button.new()
	replay_button.text = "MAIN LAGI"
	replay_button.custom_minimum_size = Vector2(190, 48)
	replay_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	replay_button.add_theme_font_size_override("font_size", 19)
	replay_button.pressed.connect(_restart_match)
	content.add_child(replay_button)
	var layer := get_node_or_null("MatchResultLayer") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "MatchResultLayer"
		layer.layer = 20
		add_child(layer)
	layer.add_child(result_overlay)

func _restart_match() -> void:
	get_tree().reload_current_scene()

func _update_ui() -> void:
	# Initialization yields between stages; avoid reading the player before teams spawn.
	if heroes.is_empty() or player_hp_bar == null or hud == null or status_label == null:
		return
	var blue_alive := 0
	var red_alive := 0
	for hero in heroes:
		if float(hero["hp"]) > 0.0:
			if int(hero["team"]) == BLUE:
				blue_alive += 1
			else:
				red_alive += 1
	var player := heroes[0]
	player_hp_bar.max_value = float(player.get("max_hp", HERO_MAX_HP))
	player_hp_bar.value = float(player["hp"])
	if progression_label != null:
		progression_label.text = "LV %d  •  XP %.0f/%.0f  •  GOLD %d" % [int(player.get("level", 1)), float(player.get("xp", 0.0)), _xp_needed_for_level(int(player.get("level", 1))), int(player.get("gold", HERO_BASE_GOLD))]
	if item_slots_label != null:
		var items: Array = player.get("items", [])
		item_slots_label.text = "ITEM %d/%d  %s" % [items.size(), HERO_ITEM_SLOT_COUNT, " | ".join(items)]
	if float(player["hp"]) <= 0.0:
		status_label.text = "HERO TUMBANG • BANGKIT DALAM %02d DETIK" % int(ceil(float(player["respawn"])))
	else:
		status_label.text = "Markas BIRU / MERAH • Recall dan pemulihan HP aktif"
	if shop_panel != null and shop_panel.visible:
		_update_item_shop()
	if recall_button != null:
		var recall_left := float(player.get("recall_cooldown", 0.0))
		if recall_left > 0.0:
			recall_button.text = "CD %ds" % int(ceil(recall_left))
			recall_button.disabled = true
		elif float(player.get("recall_time", 0.0)) > 0.0:
			recall_button.text = "KEMBALI %.1fs" % float(player["recall_time"])
			recall_button.disabled = true
		else:
			recall_button.text = "RECALL"
			recall_button.disabled = false
	hud.text = "TATA MOBA 5v5   |   BIRU %d/5   MERAH %d/5   |   %02d:%02d" % [blue_alive, red_alive, int(match_seconds) / 60, int(match_seconds) % 60]
	if not game_over and float(player["hp"]) > 0.0:
		var blue_core_hp := 0.0
		var red_core_hp := 0.0
		for structure in structures:
			if structure["kind"] == "nexus":
				if int(structure["team"]) == BLUE:
					blue_core_hp = float(structure["hp"])
				else:
					red_core_hp = float(structure["hp"])
		status_label.text = "Markas BIRU %.0f  |  MERAH %.0f   •   Joystick: gerak  •  SERANG / SKILL" % [blue_core_hp, red_core_hp]

func _add_box(label: String, pos: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	item.mesh = mesh
	item.position = pos
	item.material_override = _stone_surface_material() if label.contains("Stone") or label.contains("stone") else _material(tint)
	battlefield_root.add_child(item)
	return item

func _add_cylinder(label: String, pos: Vector3, radius: float, height: float, tint: Color) -> Node3D:
	var item := MeshInstance3D.new()
	item.name = label
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.82
	mesh.bottom_radius = radius
	mesh.height = height
	item.mesh = mesh
	item.position = pos
	item.material_override = _material(tint)
	battlefield_root.add_child(item)
	return item

func _add_team_base_light(pos: Vector3, tint: Color) -> void:
	var glow := OmniLight3D.new()
	glow.name = "Team base ambient glow"
	glow.position = pos
	glow.light_color = tint
	glow.light_energy = 0.8
	glow.omni_range = 7.5
	glow.shadow_enabled = false
	battlefield_root.add_child(glow)

func _add_ambient_mist(pos: Vector3, dimensions: Vector2, angle: float, strength: float) -> void:
	var mist := MeshInstance3D.new()
	mist.name = "AmbientRiverJungleMist"
	var plane := PlaneMesh.new()
	plane.size = dimensions
	mist.mesh = plane
	mist.position = pos
	mist.rotation.y = angle
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float mist_strength = 0.14;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(2.0, 2.0);
	float edge = exp(-dot(p, p) * 2.35);
	float drift_a = sin(UV.x * 17.0 + TIME * 0.22 + sin(UV.y * 9.0) * 0.7);
	float drift_b = sin(UV.y * 23.0 - TIME * 0.16 + UV.x * 6.0);
	float wisps = 0.68 + drift_a * 0.12 + drift_b * 0.10;
	float alpha = edge * wisps * mist_strength;
	ALBEDO = vec3(0.56, 0.69, 0.72);
	ALPHA = alpha;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("mist_strength", strength * 0.14)
	mist.material_override = material
	battlefield_root.add_child(mist)

func _water_material() -> ShaderMaterial:
	# Lightweight animated river shader: layered current lines, soft ripples,
	# shallow turquoise highlights and darker depth toward the channel center.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

void fragment() {
	vec2 uv = UV;
	float flow_a = sin(uv.y * 30.0 - TIME * 1.45 + sin(uv.x * 13.0 + TIME * 0.55) * 0.65);
	float flow_b = sin(uv.y * 17.0 - TIME * 0.92 + uv.x * 8.0);
	float ripple = sin(length((uv - vec2(0.5, 0.5)) * vec2(1.0, 1.8)) * 42.0 - TIME * 1.8);
	float shimmer = clamp(flow_a * 0.10 + flow_b * 0.07 + ripple * 0.035, -0.16, 0.20);
	float bank_light = smoothstep(0.50, 0.22, abs(uv.x - 0.5));
	vec3 deep_water = vec3(0.012, 0.16, 0.25);
	vec3 shallow_water = vec3(0.035, 0.39, 0.52);
	vec3 water_color = mix(deep_water, shallow_water, bank_light * 0.72 + 0.12);
	water_color += vec3(0.10, 0.22, 0.24) * max(shimmer, 0.0);
	ALBEDO = water_color;
	ROUGHNESS = 0.24;
	METALLIC = 0.12;
	EMISSION = vec3(0.005, 0.045, 0.065) + max(shimmer, 0.0) * vec3(0.012, 0.045, 0.055);
	ALPHA = 0.94;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _emissive_material(tint: Color, energy: float) -> StandardMaterial3D:
	var material := _material(tint)
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	material.roughness = 0.34
	return material

func _material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.82
	material.metallic = 0.0
	material.specular = 0.32
	return material
