extends Node3D

# Optik nach dem Navmesh-Bau, ohne Kollisionskoerper. Nummern entsprechen den beiden Shadern.
const THEMES := {
	"orbital_void": [1, "63dcff"],
	"sky_yard": [2, "ffad57"],
	"duck_17": [3, "ffbc40"],
	"twin_spires": [4, "878aff"],
	"camp_ground": [5, "a8cd65"],
	"nova_complex": [6, "29ffb7"],
	"test_arena": [7, "27dfff"],
}
var accent: Color

static func install(arena: Node3D, id: String) -> void:
	if not THEMES.has(id):
		return
	var decor = new()
	decor.name = "Scenery"
	arena.add_child(decor)
	decor.accent = Color(THEMES[id][1])
	decor._build(arena, THEMES[id][0])
	var ambience := AudioStreamPlayer.new()
	ambience.name = "Ambience"
	ambience.bus = &"SFX"
	ambience.volume_db = -31.0 if id in ["nova_complex","orbital_void","test_arena"] else -24.0
	var stream := load("res://assets/sounds/ambient_%s.wav" % id) as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
	ambience.stream = stream
	decor.add_child(ambience)
	ambience.play()

func _build(arena: Node3D, theme: int) -> void:
	var env: Environment = arena.get_node("WorldEnvironment").environment
	env.sky.sky_material.set_shader_parameter("district", theme)
	env.ambient_light_color = env.ambient_light_color.lerp(accent,0.18)
	if theme in [2,5]:
		env.ambient_light_energy = 1.15
		env.volumetric_fog_albedo = Color("ffe6c4")
		arena.get_node("DirectionalLight3D").light_color = Color("ffe0b5")
	var variants := {}
	var grid := preload("res://assets/shaders/arena_grid.gdshader")
	var wear: Texture2D = preload("res://assets/map_materials/neon/foundry_plate.tres").get_shader_parameter("wear")
	for item: MeshInstance3D in arena.get_node("NavigationRegion3D").find_children("*","MeshInstance3D",true,false):
		if not item.mesh:
			continue
		for i in item.mesh.get_surface_count():
			var base := item.get_active_material(i) as ShaderMaterial
			if not base or base.shader != grid:
				continue
			if not variants.has(base):
				var mat := base.duplicate() as ShaderMaterial
				mat.set_shader_parameter("district", theme)
				mat.set_shader_parameter("patina", wear)
				mat.set_shader_parameter("trim", accent)
				variants[base] = mat
			item.set_surface_override_material(i, variants[base])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1782
	match theme:
		1:
			for s in [-1,1]:
				_sign("ORBIT   /   09",Vector3(0,-0.5,s*13.04),0 if s>0 else PI,0.008)
			var belt := Node3D.new()
			add_child(belt)
			var rock := SphereMesh.new()
			rock.radial_segments = 7
			rock.rings = 4
			rock.material = _mat(Color("645a66"))
			for i in 36:
				var p := Vector3(rng.randf_range(89,135),rng.randf_range(-18,20),0).rotated(Vector3.UP,i*2.4)
				var stone := _mesh(belt,rock,p)
				stone.scale = Vector3(1.7,1,1.3)*rng.randf_range(1.2,7)
				stone.rotation = p
			belt.create_tween().set_loops().tween_property(belt,"rotation:y",TAU,320.0).from(0.0)
		2:
			for side in [-1,1]:
				_sign("YARD   /   A" if side>0 else "YARD   /   B",Vector3(0,5.5,side*42.95),PI if side>0 else 0.0,0.008)
				for z in [-60,0,60]:
					var hub := Vector3(66*side,13,z)
					_box(hub-Vector3.UP*26,Vector3(2,52,2),Color("7c8990"))
					var rotor := Node3D.new()
					add_child(rotor)
					rotor.position = hub
					rotor.rotation.y = side*1.1
					for j in 3:
						var a := j*TAU/3
						var blade := BoxMesh.new()
						blade.size = Vector3(1.3,15,0.6)
						blade.material = _mat(Color("dad7bf"))
						_mesh(rotor,blade,Vector3.UP.rotated(Vector3.BACK,a)*8).rotation.z = a
					rotor.create_tween().set_loops().tween_property(rotor,"rotation:z",TAU,11.0).from(0.0)
		3:
			for s in [-1,1]:
				_sign("D 17",Vector3(-s*14,18,s*34.8),PI if s>0 else 0.0,0.052)
				_sign("KÜHLWERK",Vector3(s*14,18,s*34.8),PI if s>0 else 0.0,0.032)
				for x in [-36,-18,0,18,36]:
					_box(Vector3(x,24,24*s),Vector3(1.5,1.6,46),Color("343645"))
					var bar := _box(Vector3(x,23,20*s),Vector3(0.55,0.3,14),accent,2.0)
					if x == 18:
						var blink := bar.create_tween().set_loops()
						blink.tween_interval(3.2)
						blink.tween_property(bar,"visible",false,0.0)
						blink.tween_interval(0.16)
						blink.tween_property(bar,"visible",true,0.0)
		4:
			for s in [-1,1]:
				var c := Color("40cdff") if s>0 else Color("ff427e")
				for z in [-6,6]:
					_box(Vector3(s*80,23,z),Vector3(0.35,25,0.35),c,1.8)
				_sign("A" if s>0 else "B", Vector3(s*56.6,10,0),-s*PI/2,0.06,c)
		5:
			var tree := CylinderMesh.new()
			tree.top_radius = 0
			tree.bottom_radius = 4.5
			tree.height = 8
			tree.radial_segments = 8
			tree.material = _mat(Color("375e3c"),0.28)
			var grove := MultiMeshInstance3D.new()
			grove.multimesh = MultiMesh.new()
			grove.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			grove.multimesh.mesh = tree
			grove.multimesh.instance_count = 64*4
			grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(grove)
			for i in 64:
				var pos := Vector3(47,12,rng.randf_range(-42,42)).rotated(Vector3.UP,(i%4)*PI/2)
				var height := rng.randf_range(0.55,1.35)
				for j in 4:
					var width := 1.15-j*0.19
					var xf := Transform3D(Basis.from_scale(Vector3(width,height,width)),pos+Vector3.UP*j*3.1*height)
					grove.multimesh.set_instance_transform(i*4+j,xf)
			_sign("CAMP   /   06",Vector3(4,10,-39.8),0,0.04)
		6:
			var core := SphereMesh.new()
			core.material = _mat(accent,2.5)
			var orb := _mesh(self,core,Vector3(0,31,0))
			orb.scale = Vector3.ONE*7
			var pulse := orb.create_tween().set_loops()
			pulse.tween_property(orb,"scale",Vector3.ONE*9,1.6)
			pulse.tween_property(orb,"scale",Vector3.ONE*7,1.6)
			for i in 3:
				var ring := TorusMesh.new()
				ring.inner_radius = 6+i*2
				ring.outer_radius = 6.35+i*2
				ring.material = _mat(accent if i!=1 else Color("ffe587"),1.5)
				var halo := _mesh(self,ring,orb.position)
				halo.rotation.z = 0.5+i
				halo.create_tween().set_loops().tween_property(halo,"rotation:y",TAU,12.0+i*6).from(0.0)
			for s in [-1,1]:
				_sign("NOVA   /   03",Vector3(0,4,6.08*s),0 if s>0 else PI,0.014)
		7:
			for i in 4:
				var a := i*PI/2
				_sign(["NORD","WEST","SÜD","OST"][i]+"   /   SIM  01",Vector3(0,5,-43.7).rotated(Vector3.UP,a),a,0.042)
				_box(Vector3(0,8.15,-45).rotated(Vector3.UP,a),Vector3(90,0.14,0.2),accent,1.6).rotation.y = a

func _sign(title: String, pos: Vector3, yaw: float, size: float, color := Color.WHITE) -> void:
	var signpost := Label3D.new()
	signpost.text = title
	signpost.pixel_size = size
	signpost.font_size = 96
	signpost.outline_size = 3
	signpost.modulate = color
	signpost.position = pos
	signpost.rotation.y = yaw
	add_child(signpost)

func _mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	return mat

func _mesh(parent: Node3D, shape: Mesh, pos: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _box(pos: Vector3, size: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = _mat(color,glow)
	return _mesh(self,box,pos)
