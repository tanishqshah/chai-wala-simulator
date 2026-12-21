extends RefCounted
## Sculpted smooth-shaded 3D geometry generator:
## - Lathe-revolved pottery, fluted cutting glasses, curved Indian kettles,
##   red LPG gas cylinders, brass diyas, steel water filters
## - Lofted organic human anatomical meshes (head, male/female torsos, limbs,
##   pleated kurta/saree cloth) and sculpted cow / vehicle / foliage geometry
## - Full tangent generation so PBR normal maps render crisply on every mesh
## - Automatic .glb model override loader from res://assets/models/<name>.glb

var mesh_cache := {}
var glb_cache := {}


func try_load_glb(model_name: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_name
	if not ResourceLoader.exists(path):
		return null
	if not glb_cache.has(path):
		glb_cache[path] = load(path)
	var packed = glb_cache[path]
	if packed is PackedScene:
		return packed.instantiate()
	return null


func get_lathe_mesh(id: String) -> ArrayMesh:
	if mesh_cache.has(id):
		return mesh_cache[id]
	var profile: Array = []
	var segs := 20
	match id:
		"cutting_glass":
			# Classic faceted/fluted Indian cutting chai glass silhouette!
			segs = 12
			profile = [
				Vector2(0.001, 0.0), Vector2(0.020, 0.0), Vector2(0.022, 0.015),
				Vector2(0.024, 0.045), Vector2(0.028, 0.088), Vector2(0.030, 0.094),
				Vector2(0.026, 0.094), Vector2(0.022, 0.020), Vector2(0.001, 0.018),
			]
		"kulhad":
			# Authentic flared, lipped Indian terracotta clay kulhad!
			segs = 20
			profile = [
				Vector2(0.001, 0.0), Vector2(0.024, 0.0), Vector2(0.026, 0.012),
				Vector2(0.035, 0.042), Vector2(0.042, 0.072), Vector2(0.045, 0.084),
				Vector2(0.041, 0.086), Vector2(0.036, 0.070), Vector2(0.026, 0.016),
				Vector2(0.001, 0.014),
			]
		"patila":
			# Sculpted curved Indian steel chai patila / saucepan with rolled rim!
			segs = 24
			profile = [
				Vector2(0.001, 0.0), Vector2(0.155, 0.0), Vector2(0.172, 0.025),
				Vector2(0.178, 0.14), Vector2(0.188, 0.225), Vector2(0.206, 0.242),
				Vector2(0.200, 0.248), Vector2(0.180, 0.232), Vector2(0.168, 0.030),
				Vector2(0.001, 0.022),
			]
		"kadhai":
			# Deep curved Indian cast-iron deep-frying Kadhai wok!
			segs = 24
			profile = [
				Vector2(0.001, 0.0), Vector2(0.12, 0.005), Vector2(0.20, 0.045),
				Vector2(0.265, 0.115), Vector2(0.295, 0.185), Vector2(0.305, 0.195),
				Vector2(0.285, 0.196), Vector2(0.245, 0.115), Vector2(0.17, 0.042),
				Vector2(0.001, 0.018),
			]
		"lpg_cylinder":
			# Iconic Indian domestic red LPG Gas Cylinder with shroud ring & valve collar!
			segs = 24
			profile = [
				Vector2(0.001, 0.0), Vector2(0.155, 0.0), Vector2(0.158, 0.055),
				Vector2(0.175, 0.085), Vector2(0.180, 0.44), Vector2(0.168, 0.51),
				Vector2(0.115, 0.565), Vector2(0.055, 0.585), Vector2(0.055, 0.63),
				Vector2(0.112, 0.635), Vector2(0.118, 0.72), Vector2(0.105, 0.72),
				Vector2(0.098, 0.645), Vector2(0.032, 0.63), Vector2(0.001, 0.62),
			]
		"handi":
			# Sculpted round-bellied Indian Brass Poha Handi!
			segs = 24
			profile = [
				Vector2(0.001, 0.0), Vector2(0.19, 0.0), Vector2(0.27, 0.065),
				Vector2(0.295, 0.155), Vector2(0.255, 0.235), Vector2(0.295, 0.265),
				Vector2(0.285, 0.275), Vector2(0.240, 0.235), Vector2(0.25, 0.075),
				Vector2(0.001, 0.02),
			]
		"diya":
			# Traditional Indian clay/brass Diwali Diya oil lamp!
			segs = 18
			profile = [
				Vector2(0.001, 0.0), Vector2(0.034, 0.0), Vector2(0.062, 0.022),
				Vector2(0.072, 0.042), Vector2(0.064, 0.044), Vector2(0.044, 0.018),
				Vector2(0.001, 0.014),
			]
		"stool":
			# Classic tapered Indian plastic roadside stool (Modha)!
			segs = 20
			profile = [
				Vector2(0.22, 0.0), Vector2(0.20, 0.20), Vector2(0.185, 0.40),
				Vector2(0.205, 0.43), Vector2(0.19, 0.445), Vector2(0.001, 0.445),
			]
		"water_filter":
			# Classic 2-chamber Indian stainless-steel water filter drum with domed knob lid!
			segs = 22
			profile = [
				Vector2(0.001, 0.0), Vector2(0.18, 0.0), Vector2(0.185, 0.24),
				Vector2(0.198, 0.255), Vector2(0.188, 0.27), Vector2(0.185, 0.49),
				Vector2(0.202, 0.505), Vector2(0.188, 0.52), Vector2(0.12, 0.545),
				Vector2(0.032, 0.56), Vector2(0.028, 0.585), Vector2(0.001, 0.59),
			]
		"postbox_dome":
			# Iconic rounded cast-iron Indian Dak Dibba (Post Box) body & cap!
			segs = 22
			profile = [
				Vector2(0.001, 0.0), Vector2(0.27, 0.0), Vector2(0.26, 0.14),
				Vector2(0.245, 0.18), Vector2(0.242, 1.08), Vector2(0.285, 1.12),
				Vector2(0.285, 1.19), Vector2(0.245, 1.22), Vector2(0.18, 1.32),
				Vector2(0.08, 1.38), Vector2(0.025, 1.42), Vector2(0.001, 1.43),
			]
		_:
			profile = [Vector2(0.001, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 0.2), Vector2(0.001, 0.2)]

	var mesh := _build_lathe(profile, segs)
	mesh_cache[id] = mesh
	return mesh


func get_organic_mesh(id: String) -> ArrayMesh:
	var key := "org_" + id
	if mesh_cache.has(key):
		return mesh_cache[key]
	var mesh: ArrayMesh
	match id:
		"head_organic":
			# Sculpted human head: chin -> jawline -> cheekbones -> forehead -> crown
			# Ring format: [y, rx, rz, z_off, ripple_amp, ripple_freq]
			var rings := [
				[0.000, 0.004, 0.004, 0.024, 0.0, 0.0],
				[0.012, 0.034, 0.036, 0.024, 0.0, 0.0],
				[0.034, 0.068, 0.074, 0.018, 0.0, 0.0],
				[0.066, 0.088, 0.095, 0.012, 0.0, 0.0],
				[0.104, 0.100, 0.106, 0.008, 0.0, 0.0],
				[0.144, 0.102, 0.110, 0.003, 0.0, 0.0],
				[0.182, 0.101, 0.112, -0.004, 0.0, 0.0],
				[0.214, 0.088, 0.098, -0.008, 0.0, 0.0],
				[0.236, 0.056, 0.064, -0.009, 0.0, 0.0],
				[0.248, 0.005, 0.005, -0.008, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 22)
		"torso_male":
			# Anatomical male torso: tapered waist -> ribcage -> broad chest -> sloped shoulders -> collar base
			var rings := [
				[0.000, 0.005, 0.005, 0.000, 0.0, 0.0],
				[0.010, 0.150, 0.104, 0.000, 0.0, 0.0],
				[0.090, 0.154, 0.108, 0.004, 0.0, 0.0],
				[0.210, 0.172, 0.118, 0.008, 0.0, 0.0],
				[0.330, 0.194, 0.126, 0.010, 0.0, 0.0],
				[0.415, 0.198, 0.114, 0.002, 0.0, 0.0],
				[0.460, 0.132, 0.086, -0.002, 0.0, 0.0],
				[0.482, 0.072, 0.066, 0.000, 0.0, 0.0],
				[0.488, 0.005, 0.005, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 22)
		"torso_female":
			# Anatomical female torso: gentle waist taper -> sculpted chest -> smooth shoulders -> collar
			var rings := [
				[0.000, 0.005, 0.005, 0.000, 0.0, 0.0],
				[0.010, 0.152, 0.106, -0.004, 0.0, 0.0],
				[0.095, 0.132, 0.096, 0.002, 0.0, 0.0],
				[0.200, 0.150, 0.114, 0.012, 0.0, 0.0],
				[0.300, 0.166, 0.120, 0.014, 0.0, 0.0],
				[0.395, 0.168, 0.098, 0.002, 0.0, 0.0],
				[0.445, 0.116, 0.078, -0.002, 0.0, 0.0],
				[0.470, 0.064, 0.060, 0.000, 0.0, 0.0],
				[0.476, 0.005, 0.005, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 22)
		"vest_male":
			# Tailored Indian Nehru Waistcoat sitting cleanly outside torso_male & kurta_skirt (zero hem clipping!)
			var rings := [
				[0.005, 0.174, 0.126, 0.000, 0.0, 0.0],
				[0.090, 0.172, 0.124, 0.004, 0.0, 0.0],
				[0.210, 0.186, 0.132, 0.008, 0.0, 0.0],
				[0.330, 0.206, 0.138, 0.010, 0.0, 0.0],
				[0.418, 0.204, 0.126, 0.002, 0.0, 0.0],
				[0.462, 0.140, 0.096, -0.002, 0.0, 0.0],
				[0.486, 0.078, 0.072, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 22)
		"vest_female":
			# Tailored female waistcoat sitting cleanly outside torso_female
			var rings := [
				[0.005, 0.172, 0.126, -0.004, 0.0, 0.0],
				[0.095, 0.148, 0.112, 0.002, 0.0, 0.0],
				[0.200, 0.164, 0.128, 0.012, 0.0, 0.0],
				[0.300, 0.179, 0.134, 0.014, 0.0, 0.0],
				[0.398, 0.177, 0.112, 0.002, 0.0, 0.0],
				[0.448, 0.124, 0.088, -0.002, 0.0, 0.0],
				[0.474, 0.070, 0.066, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 22)
		"beard_full":
			# Sleek groomed jaw-hugging Indian/Punjabi beard fitted seamlessly to head_organic!
			var rings := [
				[0.052, 0.005, 0.005, 0.032, 0.0, 0.0],
				[0.066, 0.044, 0.046, 0.028, 0.0, 0.0],
				[0.092, 0.074, 0.080, 0.020, 0.0, 0.0],
				[0.122, 0.092, 0.096, 0.014, 0.0, 0.0],
				[0.146, 0.096, 0.096, 0.010, 0.0, 0.0],
				[0.156, 0.088, 0.084, 0.006, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 20)
		"kurta_skirt":
			# Gently pleated kurta tunic hem with natural cloth fold ripples
			var rings := [
				[-0.220, 0.212, 0.156, 0.000, 0.008, 6.0],
				[-0.120, 0.194, 0.140, 0.000, 0.005, 6.0],
				[-0.020, 0.172, 0.122, 0.000, 0.002, 6.0],
				[0.060, 0.156, 0.110, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 24)
		"saree_skirt":
			# Full-length draped silk saree skirt with soft fabric pleats
			var rings := [
				[-0.840, 0.242, 0.205, 0.004, 0.012, 7.0],
				[-0.580, 0.222, 0.184, 0.002, 0.009, 7.0],
				[-0.280, 0.202, 0.158, 0.000, 0.006, 7.0],
				[-0.020, 0.174, 0.126, 0.000, 0.002, 7.0],
				[0.040, 0.160, 0.114, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 24)
		"limb_upper":
			# Sculpted tapered thigh with smooth knee overlap (length 0.45 down -Y from joint at 0)
			var rings := [
				[0.025, 0.005, 0.005, 0.000, 0.0, 0.0],
				[0.000, 0.072, 0.074, 0.002, 0.0, 0.0],
				[-0.120, 0.076, 0.078, 0.004, 0.0, 0.0],
				[-0.260, 0.068, 0.070, 0.002, 0.0, 0.0],
				[-0.390, 0.059, 0.061, 0.000, 0.0, 0.0],
				[-0.445, 0.055, 0.057, 0.000, 0.0, 0.0],
				[-0.468, 0.005, 0.005, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 16)
		"limb_lower":
			# Sculpted calf with smooth knee joint overlap (length 0.40 down -Y from knee at 0)
			var rings := [
				[0.028, 0.005, 0.005, 0.000, 0.0, 0.0],
				[0.008, 0.056, 0.058, 0.000, 0.0, 0.0],
				[-0.110, 0.060, 0.064, -0.005, 0.0, 0.0],
				[-0.250, 0.049, 0.051, -0.002, 0.0, 0.0],
				[-0.388, 0.039, 0.041, 0.000, 0.0, 0.0],
				[-0.408, 0.005, 0.005, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 16)
		"arm_upper":
			# Sculpted upper arm / sleeve (length 0.27 down -Y)
			var rings := [
				[0.032, 0.005, 0.005, 0.000, 0.0, 0.0],
				[0.000, 0.052, 0.054, 0.000, 0.0, 0.0],
				[-0.095, 0.050, 0.052, 0.002, 0.0, 0.0],
				[-0.200, 0.044, 0.045, 0.000, 0.0, 0.0],
				[-0.265, 0.039, 0.040, 0.000, 0.0, 0.0],
				[-0.280, 0.005, 0.005, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 14)
		"arm_lower":
			# Sculpted forearm tapering to wrist (length 0.25 down -Y)
			var rings := [
				[0.022, 0.005, 0.005, 0.000, 0.0, 0.0],
				[0.000, 0.042, 0.043, 0.000, 0.0, 0.0],
				[-0.080, 0.043, 0.044, 0.000, 0.0, 0.0],
				[-0.180, 0.034, 0.034, 0.000, 0.0, 0.0],
				[-0.245, 0.028, 0.027, 0.000, 0.0, 0.0],
				[-0.260, 0.005, 0.005, 0.000, 0.0, 0.0],
			]
			mesh = _build_loft_y(rings, 14)
		"cow_body":
			# Sculpted organic resting Desi Zebu cow torso along Z axis (rump to chest + hump!)
			# Ring format along Z: [z, rx, ry, y_off]
			var zrings := [
				[-0.68, 0.01, 0.01, 0.30],
				[-0.60, 0.24, 0.22, 0.30],
				[-0.36, 0.36, 0.29, 0.32],
				[-0.05, 0.39, 0.32, 0.34],
				[0.24, 0.36, 0.35, 0.38],
				[0.44, 0.31, 0.31, 0.36],
				[0.62, 0.21, 0.23, 0.34],
				[0.68, 0.01, 0.01, 0.34],
			]
			mesh = _build_loft_z(zrings, 20)
		"scooter_cowl":
			# Iconic rounded teardrop rear body of vintage Bajaj Chetak scooter!
			var zrings := [
				[-0.78, 0.02, 0.02, 0.48],
				[-0.68, 0.19, 0.16, 0.50],
				[-0.45, 0.29, 0.22, 0.52],
				[-0.18, 0.28, 0.23, 0.53],
				[0.06, 0.22, 0.19, 0.48],
				[0.18, 0.12, 0.12, 0.40],
				[0.22, 0.01, 0.01, 0.38],
			]
			mesh = _build_loft_z(zrings, 18)
		"auto_canopy":
			# Smooth arched auto-rickshaw canvas canopy roof!
			mesh = _build_arched_canopy(1.20, 0.26, 1.96, 12)
		"foliage_blob":
			# Multi-lobed bumpy organic tree foliage cluster (never looks like a smooth ball!)
			mesh = _build_foliage_blob(1.0, 14, 10)
		_:
			mesh = _build_foliage_blob(0.5, 10, 8)
	mesh_cache[key] = mesh
	return mesh


func _build_lathe(profile: Array, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows := profile.size()
	for r in rows - 1:
		var p0: Vector2 = profile[r]
		var p1: Vector2 = profile[r + 1]
		var v0 := 1.0 - float(r) / float(rows - 1)
		var v1 := 1.0 - float(r + 1) / float(rows - 1)
		for s in segs:
			var a0 := float(s) * TAU / float(segs)
			var a1 := float(s + 1) * TAU / float(segs)
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var b0 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var b1 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var t0 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var t1 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(b1)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(t1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(t1)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(t0)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_loft_y(rings: Array, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows := rings.size()
	for r in rows - 1:
		var r0: Array = rings[r]
		var r1: Array = rings[r + 1]
		var v0 := 1.0 - float(r) / float(rows - 1)
		var v1 := 1.0 - float(r + 1) / float(rows - 1)
		for s in segs:
			var a0 := float(s) * TAU / float(segs)
			var a1 := float(s + 1) * TAU / float(segs)
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var b0 := _loft_y_pt(r0, a0)
			var b1 := _loft_y_pt(r0, a1)
			var t0 := _loft_y_pt(r1, a0)
			var t1 := _loft_y_pt(r1, a1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(b1)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(t1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(t1)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(t0)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _loft_y_pt(ring: Array, ang: float) -> Vector3:
	var y: float = ring[0]
	var rx: float = ring[1]
	var rz: float = ring[2]
	var z_off: float = ring[3]
	var amp: float = ring[4]
	var freq: float = ring[5]
	var rip := 1.0 + (cos(ang * freq) * amp / maxf(rx, 0.01)) if amp > 0.0 else 1.0
	return Vector3(cos(ang) * rx * rip, y, sin(ang) * rz * rip + z_off)


func _build_loft_z(zrings: Array, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows := zrings.size()
	for r in rows - 1:
		var r0: Array = zrings[r]
		var r1: Array = zrings[r + 1]
		var v0 := float(r) / float(rows - 1)
		var v1 := float(r + 1) / float(rows - 1)
		for s in segs:
			var a0 := float(s) * TAU / float(segs)
			var a1 := float(s + 1) * TAU / float(segs)
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var b0 := Vector3(cos(a0) * float(r0[1]), sin(a0) * float(r0[2]) + float(r0[3]), float(r0[0]))
			var b1 := Vector3(cos(a1) * float(r0[1]), sin(a1) * float(r0[2]) + float(r0[3]), float(r0[0]))
			var t0 := Vector3(cos(a0) * float(r1[1]), sin(a0) * float(r1[2]) + float(r1[3]), float(r1[0]))
			var t1 := Vector3(cos(a1) * float(r1[1]), sin(a1) * float(r1[2]) + float(r1[3]), float(r1[0]))
			st.set_uv(Vector2(u0, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(t1)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(b1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(b0)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(t0)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(t1)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_arched_canopy(w: float, arch_h: float, length: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var hw := w * 0.5
	var hl := length * 0.5
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var x0 := lerpf(-hw, hw, t0)
		var x1 := lerpf(-hw, hw, t1)
		var y0 := sin(t0 * PI) * arch_h
		var y1 := sin(t1 * PI) * arch_h
		var a := Vector3(x0, y0, -hl)
		var b := Vector3(x1, y1, -hl)
		var c := Vector3(x1, y1, hl)
		var d := Vector3(x0, y0, hl)
		# Top face
		st.set_uv(Vector2(t0, 0)); st.add_vertex(a)
		st.set_uv(Vector2(t1, 1)); st.add_vertex(c)
		st.set_uv(Vector2(t1, 0)); st.add_vertex(b)
		st.set_uv(Vector2(t0, 0)); st.add_vertex(a)
		st.set_uv(Vector2(t0, 1)); st.add_vertex(d)
		st.set_uv(Vector2(t1, 1)); st.add_vertex(c)
		# Underside so canopy isn't invisible from inside/below
		st.set_uv(Vector2(t0, 0)); st.add_vertex(a)
		st.set_uv(Vector2(t1, 0)); st.add_vertex(b)
		st.set_uv(Vector2(t1, 1)); st.add_vertex(c)
		st.set_uv(Vector2(t0, 0)); st.add_vertex(a)
		st.set_uv(Vector2(t1, 1)); st.add_vertex(c)
		st.set_uv(Vector2(t0, 1)); st.add_vertex(d)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_foliage_blob(radius: float, segs: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for r in rings:
		var phi0 := float(r) * PI / float(rings)
		var phi1 := float(r + 1) * PI / float(rings)
		var v0 := float(r) / float(rings)
		var v1 := float(r + 1) / float(rings)
		for s in segs:
			var th0 := float(s) * TAU / float(segs)
			var th1 := float(s + 1) * TAU / float(segs)
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var p00 := _blob_pt(radius, phi0, th0)
			var p10 := _blob_pt(radius, phi0, th1)
			var p01 := _blob_pt(radius, phi1, th0)
			var p11 := _blob_pt(radius, phi1, th1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _blob_pt(r: float, phi: float, theta: float) -> Vector3:
	var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
	var bump := 1.0 + 0.16 * sin(theta * 3.0 + phi * 2.0) * sin(phi) + 0.10 * cos(theta * 5.0 - phi * 3.0)
	return Vector3(dir.x * r * bump, dir.y * r * 0.78 * bump, dir.z * r * bump)
