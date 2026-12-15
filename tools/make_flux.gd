extends SceneTree

# Kosmetische Ego-Modelle. Erzeugen mit Godot --headless -s res://tools/make_flux.gd
var mesh := ArrayMesh.new()
var surfaces := {}

func paint(id: String, color: Color, glow := 0.0):
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.45
	m.roughness = 0.38
	if glow > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	surfaces[id] = st

func face(id, a, b, c):
	var st: SurfaceTool = surfaces[id]
	st.set_normal((c-a).cross(b-a).normalized())
	for v in [a,b,c]:
		st.add_vertex(v * 0.001)

# Ringe und facettierte Verkleidungen entlang der lokalen Z-Achse.
func shell(id, z, end, w, h, cut, y=0, x=0, taper=1.0):
	var near := []
	var far := []
	for p in [Vector2(-w+cut,-h),Vector2(w-cut,-h),Vector2(w,-h+cut),Vector2(w,h-cut),Vector2(w-cut,h),Vector2(-w+cut,h),Vector2(-w,h-cut),Vector2(-w,-h+cut)]:
		near.append(Vector3(x+p.x,y+p.y,z))
		far.append(Vector3(x+p.x*taper,y+p.y*taper,end))
	for i in 8:
		var j=(i+1)%8
		face(id,near[i],far[j],near[j])
		face(id,near[i],far[i],far[j])
		face(id,Vector3(x,y,z),near[i],near[j])
		face(id,Vector3(x,y,end),far[j],far[i])

func _initialize():
	for design in [flux, shotgun, plasma, rocket_launcher, lightning, railgun, shock_rifle]:
		mesh = ArrayMesh.new()
		surfaces.clear()
		design.call()
		for st in surfaces.values():
			st.index()
			st.commit(mesh)
		assert(mesh.get_surface_count() >= 3 and mesh.get_aabb().size.z > 0.5)
		var path := "res://assets/weapons/%s.res" % design.get_method()
		var err := ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error(path + ": " + error_string(err))
			quit(err)
			return
	quit()

func flux():
	paint("carbon",Color("273044"))
	paint("alloy",Color("73859a"))
	paint("ivory",Color("dad7c7"))
	paint("amber",Color("ff7826"),0.95)
	paint("ice",Color("49edff"),0.85)
	paint("paint",Color("fa5717"))
	shell("carbon",-590,-192,31,28,10)
	shell("carbon",-270,-151,43,33,9,-36)
	shell("alloy",-266,-148,8,21,5,-12,-45)
	shell("paint",-256,-209,2,4,1,-12,-53)
	shell("alloy",-485,-365,32,27,9,-18)
	shell("alloy",-580,-533,44,40,15)
	shell("amber",-534,-526,40,36,13)
	shell("carbon",-524,-470,45,38,12)
	for i in 4:
		shell("alloy",-518+i*11,-513+i*11,48,41,14)
	shell("ivory",-470,-304,48,43,14,4)
	shell("paint",-341,-324,49,44,14,4)
	shell("carbon",-309,-285,51,46,16,4)
	shell("ice",-284,-278,44,40,13,4)
	shell("alloy",-276,-157,30,27,10,10)
	for i in 5:
		shell("carbon",-269+i*21,-257+i*21,36,33,12,10)
		shell("amber",-256+i*21,-252+i*21,34,31,12,10)
	shell("carbon",-157,-141,37,34,12,10)
	shell("ivory",-142,-101,34,29,10,10,0,0.7)
	shell("carbon",-102,60,18,17,6,12,0,0.78)
	for side in [-1,1]:
		shell("carbon",-450,-356,5,14,3,7,side*48)
		for j in 5:
			shell("amber",-443+j*17,-433+j*17,3,8,2,7,side*53)
		shell("alloy",-303,-145,4,4,1,26,side*33)
		shell("carbon",-295,-143,5,5,2,-8,side*33)
		shell("paint",-139,-129,2,8,1,9,side*33)
	shell("carbon",-451,-314,18,4,2,48)
	shell("ice",-435,-349,3,2,1,52)
	shell("alloy",-312,-290,28,5,2,51)
	shell("carbon",-150,-101,17,7,2,37)
	for i in 3:
		shell("ice",-144+i*14,-137+i*14,12-i*2,2,1,44)

func palette(enamel, light):
	paint("dark",Color("202538"))
	paint("steel",Color("788897"))
	paint("coat",Color(enamel))
	paint("lit",Color(light),0.66)

func shotgun():
	palette("b63523","ffb22c")
	shell("dark",-540,50,43,44,10,-16,0,0.8)
	for s in [-1,1]:
		shell("steel",-620,-262,31,31,18,16,s*33)
		shell("dark",-603,-563,34,34,19,16,s*33)
		shell("lit",-561,-551,32,32,18,16,s*33)
		shell("coat",-392,-241,34,35,13,16,s*33)
		for i in 4:
			shell("dark",-368+i*24,-358+i*24,16,3,2,51,s*33)
	shell("dark",-260,-192,66,47,14,2)
	shell("coat",-191,-60,64,44,12,2,0,0.7)
	shell("lit",-225,-211,47,3,2,49)

func plasma():
	palette("dae8fb","189aff")
	shell("dark",-590,60,37,42,18,-22)
	shell("coat",-572,-453,59,48,22,10)
	for i in 13:
		var z := -535+i*26
		var r := 37+40*sin(PI*i/12.0)
		shell("lit" if i%3==1 else "dark",z,z+27,r,r,r*0.58,2)
		if i%3==0:
			shell("steel",z,z+7,r+4,r+4,r*0.6,2)
	for s in [-1,1]:
		shell("coat",-471,-268,21,35,15,-9,59*s)
	shell("coat",-210,-60,69,60,32,0,0,0.63)
	shell("dark",-219,-112,25,11,6,47)
	shell("lit",-205,-128,10,3,2,58)

func rocket_launcher():
	palette("e14b19","ff3411")
	shell("dark",-620,70,80,74,40,-23)
	shell("steel",-608,-538,93,88,49,-18)
	shell("coat",-526,-306,97,88,45,-17)
	for i in 3:
		shell("dark",-481+i*34,-462+i*34,99,90,46,-17)
	shell("steel",-297,-260,101,95,54,-17)
	shell("lit",-259,-244,94,88,47,-17)
	shell("dark",-243,-105,100,92,42,-17)
	for s in [-1,1]:
		shell("coat",-224,-112,15,28,8,36,65*s)
	for i in 4:
		shell("lit",-218+i*22,-207+i*22,23,3,2,76)

func lightning():
	palette("4543ae","ad9aff")
	shell("dark",-426,60,40,44,17,-32)
	shell("steel",-374,-158,51,40,18,-6)
	for s in [-1,1]:
		shell("coat",-550,-285,16,29,9,23,49*s,1.35)
		shell("lit",-540,-300,6,7,3,52,49*s)
		for i in 4:
			shell("steel",-473+i*40,-458+i*40,24,40,12,23,49*s)
	shell("lit",-392,-102,7,10,5,38)
	shell("coat",-260,-115,49,26,10,10)
	for i in 4:
		shell("lit",-247+i*34,-240+i*34,50,27,11,10)

func railgun():
	palette("187a73","35ffac")
	shell("dark",-820,70,22,25,8,-7)
	shell("steel",-512,-70,30,32,8,-32)
	for s in [-1,1]:
		shell("coat",-793,-265,9,17,5,18,23*s)
		shell("lit",-782,-268,3,2,1,35,23*s)
	shell("dark",-314,-158,39,37,13,0)
	shell("coat",-154,-67,36,33,12,0,0,0.7)
	shell("lit",-302,-178,4,2,1,37)
	for i in 3:
		shell("steel",-598+i*109,-582+i*109,36,26,8,11)

func shock_rifle():
	palette("83265f","ff41bd")
	shell("dark",-750,70,31,33,15,-14)
	shell("steel",-450,-210,45,38,19,-18)
	shell("lit",-611,-162,20,20,11,25)
	for i in 7:
		var z := -536+i*55
		var r := 46+19*sin(PI*i/6.0)
		shell("coat",z,z+24,r,r,r*0.58)
		shell("lit",z+24,z+27,r-6,r-6,r*0.58)
	shell("dark",-195,-100,41,38,15,0)
	for s in [-1,1]:
		shell("steel",-359,-94,8,12,5,21,43*s,0.6)
		shell("lit",-188,-106,4,3,2,30,43*s)
