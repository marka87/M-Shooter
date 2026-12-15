extends RefCounted
class_name Oil

## Robo-Gore: Figuren bluten dunkles, bernsteinfarben schimmerndes Oel. Treffer spritzen Tropfen und hinterlassen Flecken
## an Boden und Waenden (in Schussrichtung), Tote eine Lache. Grosse Treffer zerlegen die Figur in Teile
## (Kopf, Arme, Beine, Rumpf), die herumspringen, und rundherum spritzt es. Flecken teilen sich einen Pool.

const LEVELS := ["Aus", "Nur Öl", "Voll"]
const FULL := 2
static var level := FULL
const POOL_SIZE := 90
const STAY_SECONDS := 40.0
## Hoechstens so viele Spritzer-Partikel gleichzeitig (MG-Dauerfeuer auf viele Bots)
const MAX_SPRAYS := 24
const PART_SECONDS := 10.0
const MAX_PARTS := 88
## Koerperteile beim Zerlegen: Mesh, Groesse, Hoehe ueber den Fuessen
const PARTS := [
	["sphere", Vector3(0.32, 0.32, 0.32), 1.65], ["box", Vector3(0.42, 0.34, 0.24), 1.3], ["box", Vector3(0.36, 0.3, 0.22), 1.0],
	["arm", Vector3(0.09, 0.67, 0.09), 1.3], ["arm", Vector3(0.09, 0.67, 0.09), 1.3],
	["box", Vector3(0.15, 0.16, 0.1), 1.0], ["box", Vector3(0.15, 0.16, 0.1), 1.0],
	["capsule", Vector3(0.12, 0.43, 0.12), 0.68], ["capsule", Vector3(0.12, 0.43, 0.12), 0.68],
	["box", Vector3(0.18, 0.39, 0.2), 0.3], ["box", Vector3(0.18, 0.39, 0.2), 0.3],
]

static var _pool: Array[Decal] = []
static var _sprays: int = 0
static var _splat_tex: GradientTexture2D
static var _glow_tex: GradientTexture2D
static var _drop_mesh: SphereMesh


## Treffer: Tropfen in Schussrichtung, Flecken dort, wo sie auftreffen (Wand dahinter, Boden darunter)
static func spray(parent: Node, pos: Vector3, dir: Vector3, amount: float) -> void:
	if level == 0 or not parent.is_inside_tree():
		return
	var d := dir.normalized() if dir.length_squared() > 0.01 else Vector3.UP
	if _sprays < MAX_SPRAYS:
		_spawn_drops(parent, pos, d, clampi(int(amount / 3.0), 6, 40))
	var space := parent.get_viewport().find_world_3d().direct_space_state
	var reach: float = clampf(amount / 20.0, 1.5, 5.0)
	var size: float = clampf(amount / 60.0, 0.35, 1.0)
	for ray in [d * reach, (d + Vector3.DOWN).normalized() * reach, Vector3.DOWN * 2.5]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos + ray, Layers.WORLD))
		if hit:
			splat(parent, hit.position, hit.normal, size * randf_range(0.7, 1.3))


## Lache unter einer Leiche (Boden bis 3 m darunter)
static func pool(parent: Node, pos: Vector3) -> void:
	if level == 0:
		return
	var space := parent.get_viewport().find_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0, Layers.WORLD))
	if hit:
		splat(parent, hit.position, hit.normal, randf_range(1.6, 2.2))


## Zerlegen: Koerperteile in der Farbe der Figur fliegen weg (Schwung push), Oel spritzt rundherum
static func gib(parent: Node, feet: Vector3, color: Color, push: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.12)
	mat.metallic = 0.7
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.5
	var old := parent.get_tree().get_nodes_in_group(&"robot_debris")
	for i in maxi(0, old.size() + PARTS.size() - MAX_PARTS):
		old[i].remove_from_group(&"robot_debris")
		old[i].queue_free()
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 0.42
	var angle := randf() * TAU
	for part in PARTS:
		var body := RigidBody3D.new()
		body.add_to_group(&"robot_debris")
		body.physics_material_override = bounce
		body.contact_monitor = true
		body.max_contacts_reported = 1
		body.body_entered.connect(_impact.bind(body), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		body.collision_layer = 0  # niemand stolpert darueber, Schuesse fliegen durch
		body.collision_mask = Layers.WORLD | Layers.PROPS
		var mesh_inst := MeshInstance3D.new()
		var shape := CollisionShape3D.new()
		var s: Vector3 = part[1]
		match part[0]:
			"sphere":
				mesh_inst.mesh = SphereMesh.new()
				mesh_inst.mesh.radius = s.x / 2.0
				mesh_inst.mesh.height = s.x
				shape.shape = SphereShape3D.new()
				shape.shape.radius = s.x / 2.0
			"arm", "capsule":
				mesh_inst.mesh = CapsuleMesh.new()
				mesh_inst.mesh.radius = s.x
				mesh_inst.mesh.height = s.y
				shape.shape = CapsuleShape3D.new()
				shape.shape.radius = s.x
				shape.shape.height = s.y
				if part[0] == "arm":
					body.add_to_group(&"robot_arms")
					var joint := MeshInstance3D.new()
					var ball := SphereMesh.new()
					ball.radius = 0.13
					ball.height = 0.26
					joint.mesh = ball
					joint.position.y = 0.23
					var sleeve := MeshInstance3D.new()
					var shell := BoxMesh.new()
					shell.size = Vector3(0.2, 0.26, 0.21)
					sleeve.mesh = shell
					sleeve.position.y = -0.17
					sleeve.material_override = mat
					for piece in [joint, sleeve]:
						piece.layers = BulletHole.DYNAMIC_LAYER
						mesh_inst.add_child(piece)
			_:
				mesh_inst.mesh = BoxMesh.new()
				mesh_inst.mesh.size = s
				shape.shape = BoxShape3D.new()
				shape.shape.size = s
		mesh_inst.material_override = mat
		mesh_inst.layers = BulletHole.DYNAMIC_LAYER
		body.add_child(mesh_inst)
		body.add_child(shape)
		parent.add_child(body)
		body.global_position = feet + Vector3(randf_range(-0.2, 0.2), part[2], randf_range(-0.2, 0.2))
		body.rotation = Vector3(randf(), randf(), randf()) * TAU
		# Die beiden Spuren sind bereits ueber MAX_PARTS begrenzt.
		if part[0] == "arm":
			_spawn_drops(body, body.global_position, Vector3.DOWN, 26, 45.0, true)
		angle += TAU / PARTS.size()
		var out := Vector3(cos(angle), randf_range(0.55, 1.15), sin(angle))
		body.linear_velocity = push * 0.5 + out * randf_range(5.0, 9.0)
		body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 10.0
		var tween := body.create_tween()
		tween.tween_interval(PART_SECONDS)
		tween.tween_property(mesh_inst, "scale", Vector3.ZERO, 0.6)
		tween.tween_callback(body.queue_free)
	var center := feet + Vector3.UP * 1.0
	_spawn_drops(parent, center, Vector3.UP, 36, 90.0, false, true)
	if _sprays < MAX_SPRAYS:
		_spawn_drops(parent, center, Vector3.UP, 60, 70.0)
	var space := parent.get_viewport().find_world_3d().direct_space_state
	for i in 10:
		var ray := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 0.3), randf_range(-1.0, 1.0)).normalized() * 4.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center, center + ray, Layers.WORLD))
		if hit:
			splat(parent, hit.position, hit.normal, randf_range(0.6, 1.4))
	pool(parent, feet)


static func _impact(_surface: Node, part: RigidBody3D) -> void:
	if not is_instance_valid(part) or not part.is_inside_tree():
		return
	part.contact_monitor = false
	if level != FULL:
		return
	var pos := part.global_position
	if _sprays < MAX_SPRAYS:
		_spawn_drops(part.get_parent(), pos, Vector3.UP, 9, 75.0)
	var hit := part.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * 0.55, Layers.WORLD))
	if hit:
		splat(part.get_parent(), hit.position, hit.normal, randf_range(0.35, 0.8))


## Ein Oelfleck auf einer Flaeche; bei vollem Pool wandert der aelteste an die neue Stelle
static func splat(parent: Node, pos: Vector3, normal: Vector3, radius: float) -> void:
	if normal.length_squared() < 0.001:
		return
	_pool = _pool.filter(func(d): return is_instance_valid(d))
	var decal: Decal
	if _pool.size() >= POOL_SIZE:
		decal = _pool.pop_front()
		if decal.get_parent() != parent:
			decal.reparent(parent, false)
	else:
		decal = Decal.new()
		decal.texture_albedo = _texture()
		# Schwaches Schimmern: auf den schwarzen Neon-Boeden waere reines Schwarz unsichtbar
		decal.texture_emission = _texture(true)
		decal.emission_energy = 1.3
		decal.modulate = Color(1, 1, 1, 1)
		decal.cull_mask = 1  # nicht auf Figuren und Kisten (BulletHole.DYNAMIC_LAYER)
		decal.upper_fade = 0.05
		decal.lower_fade = 0.05
		parent.add_child(decal)
	_pool.append(decal)
	decal.global_position = pos + normal * 0.03
	decal.global_basis = BulletHole.basis_on(normal)
	# Laenglich und unregelmaessig gross, damit nicht jeder Fleck ein Kreis ist
	decal.size = Vector3(radius * randf_range(0.7, 1.4), 0.5, radius * randf_range(0.7, 1.0))
	decal.modulate.a = 1.0
	var tween := decal.create_tween()
	tween.tween_interval(STAY_SECONDS)
	tween.tween_property(decal, "modulate:a", 0.0, 3.0)


## Runder Fleck: gleiche Farbe, nur die Deckkraft laeuft aus (sonst leuchtet der Rand als Ring).
## glow: fuer das Leuchten, das die Deckkraft ignoriert, laeuft stattdessen die Farbe auf Schwarz aus.
static func _texture(glow: bool = false) -> GradientTexture2D:
	if (_glow_tex if glow else _splat_tex) == null:
		var oil := Color(0.32, 0.16, 0.04)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
		var fade: Array = [0.97, 0.9, 0.45, 0.0]
		g.colors = PackedColorArray(fade.map(func(a): return oil * a if glow else Color(oil, a)))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		if glow:
			_glow_tex = tex
		else:
			_splat_tex = tex
	return _glow_tex if glow else _splat_tex


## Glaenzende schwarze Tropfen als einmaliger Partikelstoss
static func _spawn_drops(parent: Node, pos: Vector3, dir: Vector3, count: int, spread: float = 30.0, trail := false, sparks := false) -> void:
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.035
		_drop_mesh.height = 0.07
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.03, 0.02, 0.01)
		mat.metallic = 0.9
		mat.roughness = 0.12
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.2, 0.05)
		mat.emission_energy_multiplier = 1.2
		_drop_mesh.material = mat
	var drops := GPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 0.0 if trail else 0.95
	drops.amount = count
	drops.lifetime = 0.9
	drops.layers = BulletHole.DYNAMIC_LAYER
	drops.draw_pass_1 = _drop_mesh
	var process := ParticleProcessMaterial.new()
	if sparks:
		var ember := BoxMesh.new()
		ember.size = Vector3(0.022, 0.16, 0.022)
		ember.material = preload("res://assets/map_materials/neon/glow_orange.tres")
		drops.draw_pass_1 = ember
		process.particle_flag_align_y = true
		drops.lifetime = 0.5
	drops.visibility_aabb = AABB(Vector3(-12, -16, -12), Vector3(24, 28, 24))
	process.direction = dir
	process.spread = spread
	process.initial_velocity_min = 2.5
	process.initial_velocity_max = 7.0
	process.gravity = Vector3(0, -18, 0)
	process.scale_min = 0.6
	process.scale_max = 1.6
	drops.process_material = process
	parent.add_child(drops)
	drops.global_position = pos
	drops.emitting = true
	if not trail and not sparks:
		_sprays += 1
		drops.tree_exiting.connect(func(): _sprays -= 1)
	# Ohne Renderer kommt kein finished. Auch bei Kartenwechsel raeumt der Elternknoten auf.
	var cleanup := drops.create_tween()
	cleanup.tween_interval(drops.lifetime * (2.0 if trail else 1.1))
	cleanup.tween_callback(drops.queue_free)
