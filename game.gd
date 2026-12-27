extends Node3D

const LANES := [-2.4, 0.0, 2.4]
const SEGMENT_LENGTH := 24.0
const SEGMENT_COUNT := 7

var player: Node3D
var camera: Camera3D
var ui: CanvasLayer
var score_label: Label
var hint_label: Label
var game_over_panel: PanelContainer
var lane := 1
var speed := 13.0
var score := 0.0
var coins := 0
var alive := true
var world_items: Array[Node3D] = []
var spawn_distance := 28.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	_make_environment()
	_make_track()
	_make_player()
	_make_camera()
	_make_ui()
	for i in range(10):
		_spawn_item(-35.0 - float(i) * 17.0)

func _process(delta: float) -> void:
	if not alive:
		return
	score += delta * speed
	speed = min(23.0, 13.0 + score / 180.0)
	score_label.text = "DISTANCE  %04d m     COINS  %d" % [int(score), coins]
	player.position.x = lerp(player.position.x, LANES[lane], min(1.0, delta * 12.0))
	for item in world_items:
		item.position.z += speed * delta
		if item.position.z > 9.0:
			item.queue_free()
	for i in range(world_items.size() - 1, -1, -1):
		if not is_instance_valid(world_items[i]):
			world_items.remove_at(i)
	if world_items.size() < 15:
		_spawn_item(-spawn_distance)
		spawn_distance = rng.randf_range(17.0, 25.0)
	_check_collisions()

func _unhandled_input(event: InputEvent) -> void:
	if not alive:
		if event is InputEventScreenTouch and event.pressed:
			_restart()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			_restart()
		return
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_LEFT, KEY_A]:
			_change_lane(-1)
		elif event.keycode in [KEY_RIGHT, KEY_D]:
			_change_lane(1)
		elif event.keycode in [KEY_UP, KEY_W, KEY_SPACE]:
			_jump()
		elif event.keycode in [KEY_DOWN, KEY_S]:
			_slide()
	if event is InputEventScreenTouch and event.pressed:
		_touch_start = event.position
	if event is InputEventScreenTouch and not event.pressed:
		var diff: Vector2 = event.position - _touch_start
		if diff.length() > 35:
			if abs(diff.x) > abs(diff.y):
				_change_lane(1 if diff.x > 0 else -1)
			elif diff.y < 0:
				_jump()
			else:
				_slide()

var _touch_start := Vector2.ZERO
var jumping := false
var sliding := false
var jump_time := 0.0

func _physics_process(delta: float) -> void:
	if jumping:
		jump_time += delta
		player.position.y = 0.15 + sin(min(1.0, jump_time / 0.72) * PI) * 2.1
		if jump_time >= 0.72:
			jumping = false
			player.position.y = 0.15

func _change_lane(dir: int) -> void:
	lane = clampi(lane + dir, 0, 2)

func _jump() -> void:
	if not jumping and alive:
		jumping = true
		jump_time = 0.0

func _slide() -> void:
	if alive:
		sliding = true
		player.scale.y = 0.55
		await get_tree().create_timer(0.65).timeout
		if is_instance_valid(player):
			player.scale.y = 1.0
		sliding = false

func _make_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.42, 0.72)
	sky_mat.sky_horizon_color = Color(0.78, 0.84, 0.88)
	sky_mat.ground_bottom_color = Color(0.12, 0.18, 0.14)
	sky_mat.ground_horizon_color = Color(0.35, 0.42, 0.32)
	e.sky.sky_material = sky_mat
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.78, 0.86)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.25
	add_child(sun)

func _make_track() -> void:
	_add_box(self, Vector3(0, -0.35, -65), Vector3(10, 0.5, 155), Color(0.22, 0.24, 0.25))
	for x in LANES:
		_add_box(self, Vector3(x, -0.02, -65), Vector3(0.12, 0.12, 155), Color(0.78, 0.76, 0.68))
	for side in [-1, 1]:
		_add_box(self, Vector3(side * 5.8, 0.0, -65), Vector3(1.5, 0.3, 155), Color(0.32, 0.34, 0.31))
		for z in range(-130, 15, 5):
			_add_box(self, Vector3(side * 4.6, 0.05, float(z)), Vector3(0.35, 0.15, 1.8), Color(0.42, 0.27, 0.17))
		for z in range(-130, 15, 16):
			_add_box(self, Vector3(side * 8.0, 2.2, float(z)), Vector3(0.25, 4.4, 0.25), Color(0.28, 0.30, 0.32))
			_add_box(self, Vector3(side * 8.0, 4.5, float(z)), Vector3(4.0, 0.18, 0.18), Color(0.28, 0.30, 0.32))
	# Distant Mumbai-style buildings
	for i in range(18):
		var side := -1 if i % 2 == 0 else 1
		var z := -20.0 - float(i) * 9.0
		var h := rng.randf_range(7.0, 18.0)
		var w := rng.randf_range(3.0, 6.0)
		var b := _add_box(self, Vector3(side * rng.randf_range(11.0, 17.0), h / 2.0 - 0.2, z), Vector3(w, h, 5.0), Color(0.48, 0.51, 0.52))
		b.name = "CityBuilding"

func _make_player() -> void:
	player = Node3D.new()
	player.position = Vector3(0, 0.15, 2.0)
	add_child(player)
	# Stylized starter avatar: sky-blue kurta, dark hair and trousers.
	_add_box(player, Vector3(0, 1.05, 0), Vector3(0.85, 1.05, 0.42), Color(0.20, 0.72, 0.92))
	_add_box(player, Vector3(0, 1.65, 0), Vector3(0.46, 0.48, 0.43), Color(0.58, 0.36, 0.25))
	_add_box(player, Vector3(0, 1.91, -0.01), Vector3(0.49, 0.16, 0.46), Color(0.08, 0.07, 0.07))
	_add_box(player, Vector3(-0.23, 0.35, 0), Vector3(0.25, 0.72, 0.28), Color(0.12, 0.15, 0.19))
	_add_box(player, Vector3(0.23, 0.35, 0), Vector3(0.25, 0.72, 0.28), Color(0.12, 0.15, 0.19))
	_add_box(player, Vector3(-0.54, 1.05, 0), Vector3(0.22, 0.88, 0.25), Color(0.20, 0.72, 0.92))
	_add_box(player, Vector3(0.54, 1.05, 0), Vector3(0.22, 0.88, 0.25), Color(0.20, 0.72, 0.92))

func _make_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 5.0, 9.5)
	camera.rotation_degrees = Vector3(-18, 0, 0)
	camera.fov = 70
	add_child(camera)
	camera.current = true

func _make_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	score_label = Label.new()
	score_label.position = Vector2(22, 22)
	score_label.add_theme_font_size_override("font_size", 25)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	ui.add_child(score_label)
	hint_label = Label.new()
	hint_label.text = "SWIPE  ←  →  TO MOVE     ↑ JUMP     ↓ SLIDE"
	hint_label.position = Vector2(20, 76)
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_color_override("font_color", Color.WHITE)
	ui.add_child(hint_label)
	var controls := HBoxContainer.new()
	controls.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -100
	controls.offset_bottom = -20
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 18)
	ui.add_child(controls)
	for item in [["◀", -1], ["JUMP", 2], ["SLIDE", 3], ["▶", 1]]:
		var btn := Button.new()
		btn.text = item[0]
		btn.custom_minimum_size = Vector2(130, 72)
		btn.add_theme_font_size_override("font_size", 22)
		btn.pressed.connect(_button_action.bind(item[1]))
		controls.add_child(btn)

func _button_action(action: int) -> void:
	if action == -1 or action == 1:
		_change_lane(action)
	elif action == 2:
		_jump()
	else:
		_slide()

func _spawn_item(z: float) -> void:
	var lane_index := rng.randi_range(0, 2)
	var x := LANES[lane_index]
	var is_coin := rng.randf() < 0.48
	var node := Node3D.new()
	node.position = Vector3(x, 0.0, z)
	add_child(node)
	if is_coin:
		var coin := _add_box(node, Vector3(0, 1.15, 0), Vector3(0.48, 0.48, 0.12), Color(1.0, 0.78, 0.12))
		coin.rotation_degrees.z = 45
		node.set_meta("kind", "coin")
	else:
		var obstacle_type := rng.randi_range(0, 2)
		if obstacle_type == 0:
			_add_box(node, Vector3(0, 0.85, 0), Vector3(1.65, 1.7, 2.2), Color(0.12, 0.42, 0.78))
			node.set_meta("kind", "train")
		elif obstacle_type == 1:
			_add_box(node, Vector3(0, 0.55, 0), Vector3(1.7, 1.1, 0.9), Color(0.9, 0.35, 0.12))
			node.set_meta("kind", "barrier")
		else:
			_add_box(node, Vector3(0, 1.85, 0), Vector3(1.7, 0.25, 0.9), Color(0.85, 0.72, 0.22))
			node.set_meta("kind", "overhead")
	world_items.append(node)

func _check_collisions() -> void:
	for item in world_items:
		if abs(item.position.z - player.position.z) < 1.05 and abs(item.position.x - player.position.x) < 0.9:
			var kind: String = item.get_meta("kind", "")
			if kind == "coin":
				coins += 1
				item.queue_free()
			elif kind == "overhead" and sliding:
				continue
			elif kind == "barrier" and jumping:
				continue
			elif kind == "train":
				_end_game()
			elif kind == "barrier" or kind == "overhead":
				_end_game()

func _end_game() -> void:
	alive = false
	game_over_panel = PanelContainer.new()
	game_over_panel.set_anchors_preset(Control.PRESET_CENTER)
	game_over_panel.position = Vector2(-220, -120)
	game_over_panel.custom_minimum_size = Vector2(440, 240)
	ui.add_child(game_over_panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	game_over_panel.add_child(box)
	var title := Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)
	var result := Label.new()
	result.text = "Distance: %d m     Coins: %d" % [int(score), coins]
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(result)
	var retry := Button.new()
	retry.text = "TAP / ENTER TO PLAY AGAIN"
	retry.custom_minimum_size = Vector2(400, 65)
	retry.pressed.connect(_restart)
	box.add_child(retry)

func _restart() -> void:
	get_tree().reload_current_scene()

func _add_box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.08
	mat.roughness = 0.68
	instance.material_override = mat
	parent.add_child(instance)
	return instance
