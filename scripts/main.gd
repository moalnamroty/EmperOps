extends Node

var player: CharacterBody3D
var camera: Camera3D
var enemies = []
var score = 0
var health = 100.0
var shoot_cooldown = 0.0

# واجهة المستخدم (HUD)
var hud: CanvasLayer
var health_label: Label
var score_label: Label
var crosshair: Label
var joy_center = Vector2(150, 400)
var joy_pos = Vector2(150, 400)
var joy_active = false
var joy_radius = 80.0

func _ready():
	# 1. إعداد البيئة والإضاءة
	var env = WorldEnvironment.new()
	var env_res = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.2, 0.25, 0.3)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.environment = env_res
	add_child(env)
	
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -45, 0)
	light.shadow_enabled = true
	add_child(light)

	# 2. بناء الأرض (Ground)
	var ground = StaticBody3D.new()
	var mesh = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(100, 100)
	mesh.mesh = plane
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.35, 0.3)
	mesh.material_override = mat
	ground.add_child(mesh)
	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(100, 1, 100)
	col.shape = shape
	col.position.y = -0.5
	ground.add_child(col)
	add_child(ground)

	# 3. بناء اللاعب (Player)
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1, 0)
	
	var p_col = CollisionShape3D.new()
	var p_shape = CapsuleShape3D.new()
	p_shape.height = 1.8
	p_shape.radius = 0.4
	p_col.shape = p_shape
	player.add_child(p_col)
	
	camera = Camera3D.new()
	camera.position = Vector3(0, 0.6, 0)
	player.add_child(camera)
	add_child(player)

	# 4. بناء الأعداء (Enemies)
	for i in range(5):
		spawn_enemy(Vector3(randf_range(-20, 20), 1, randf_range(-20, 20)))

	# 5. بناء واجهة التحكم (HUD)
	build_hud()
	
func build_hud():
	hud = CanvasLayer.new()
	add_child(hud)
	
	health_label = Label.new()
	health_label.text = "الصحة: 100"
	health_label.position = Vector2(20, 20)
	health_label.add_theme_font_size_override("font_size", 24)
	hud.add_child(health_label)
	
	score_label = Label.new()
	score_label.text = "القتلى: 0"
	score_label.position = Vector2(20, 60)
	score_label.add_theme_font_size_override("font_size", 24)
	hud.add_child(score_label)
	
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 40)
	crosshair.position = get_viewport().get_visible_rect().size / 2 - Vector2(15, 20)
	hud.add_child(crosshair)

func spawn_enemy(pos: Vector3):
	var enemy = CharacterBody3D.new()
	enemy.position = pos
	
	var e_col = CollisionShape3D.new()
	var e_shape = CapsuleShape3D.new()
	e_shape.height = 1.5
	e_shape.radius = 0.4
	e_col.shape = e_shape
	enemy.add_child(e_col)
	
	var e_mesh = MeshInstance3D.new()
	var capsule = CapsuleMesh.new()
	e_mesh.mesh = capsule
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.1, 0.1)
	e_mesh.material_override = mat
	enemy.add_child(e_mesh)
	
	enemy.set_meta("health", 100.0)
	add_child(enemy)
	enemies.append(enemy)

func _physics_process(delta):
	if not player or not is_instance_valid(player): return
	
	var dir = Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): dir.z -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.z += 1
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	
	if joy_active:
		var joy_dir = (joy_pos - joy_center) / joy_radius
		dir.x += joy_dir.x
		dir.z += joy_dir.y
		
	if dir.length() > 0:
		dir = dir.normalized()
		var speed = 6.0
		player.velocity.x = dir.x * speed
		player.velocity.z = dir.z * speed
		var target_angle = atan2(-dir.x, -dir.z)
		player.rotation.y = lerp_angle(player.rotation.y, target_angle, delta * 10)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0, 20 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0, 20 * delta)
	
	player.velocity.y -= 9.8 * delta
	player.move_and_slide()

	for e in enemies:
		if is_instance_valid(e):
			var e_dir = player.global_position - e.global_position
			e_dir.y = 0
			if e_dir.length() > 2.0:
				e_dir = e_dir.normalized()
				e.global_position += e_dir * 2.0 * delta
			if e_dir.length() < 2.5:
				health -= 10 * delta
				health_label.text = "الصحة: " + str(int(health))
				if health <= 0:
					health_label.text = "لقد مِت! (Game Over)"
					player.queue_free()

	if Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		shoot()

func shoot():
	if shoot_cooldown > 0 or not is_instance_valid(player): return
	shoot_cooldown = 0.2
	
	var space_state = player.get_world_3d().direct_space_state
	var from = camera.global_position
	var to = from + -camera.global_transform.basis.z * 100
	
	var query = PhysicsRayQueryParameters3D.create(from, to)
	var result = space_state.intersect_ray(query)
	
	if result and result.collider in enemies:
		var enemy = result.collider
		var e_health = enemy.get_meta("health") - 50
		enemy.set_meta("health", e_health)
		if e_health <= 0:
			enemies.erase(enemy)
			enemy.queue_free()
			score += 1
			score_label.text = "القتلى: " + str(score)

func _process(delta):
	shoot_cooldown -= delta

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.distance_to(Vector2(150, 400)) < 100:
				joy_active = true
				joy_pos = event.position
			elif event.position.x > get_viewport().get_visible_rect().size.x / 2:
				shoot()
		else:
			joy_active = false
			joy_pos = joy_center
			
	elif event is InputEventScreenDrag and joy_active:
		joy_pos = event.position
