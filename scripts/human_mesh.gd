extends Node3D
## Sculpted, articulated 3D human character rig using organic lofted anatomical
## meshes (contoured head, male/female torsos, tapered limbs, pleated kurtas/sarees),
## woven cotton PBR cloth textures, detailed realistic faces with eye catchlights,
## authentic Indian attire, and smooth procedural animations.

const Models3D = preload("res://scripts/models_3d.gd")

static var _shared_models: RefCounted = null

var hip_pivot: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var l_arm: Node3D
var r_arm: Node3D
var l_forearm: Node3D
var r_forearm: Node3D
var l_leg: Node3D
var r_leg: Node3D
var l_shin: Node3D
var r_shin: Node3D
var hand_anchor: Node3D
var brow_l: MeshInstance3D
var brow_r: MeshInstance3D
var held_prop: Node3D

var anim_time := 0.0
var is_female := false
var is_saree := false
var char_scale := 1.0


static func _get_models():
	if _shared_models == null:
		_shared_models = Models3D.new()
	return _shared_models


static func clear_shared_cache() -> void:
	_shared_models = null


static func create(cfg: Dictionary, mats, scale_mult := 1.0) -> Node3D:
	var script := load("res://scripts/human_mesh.gd")
	var h: Node3D = Node3D.new()
	h.set_script(script)
	h.char_scale = scale_mult
	h._build(cfg, mats)
	return h


func _mesh(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, cast_sh := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 14
	c.rings = 5
	return c


func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 10
	return s


func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = 16
	return c


func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _build(cfg: Dictionary, mats) -> void:
	var mdl = _get_models()
	scale = Vector3.ONE * char_scale
	is_female = cfg.get("gender", "male") == "female"
	var acc: String = cfg.get("acc", "")
	is_saree = acc == "saree"

	var skin: Color = cfg.get("skin", Color(0.68, 0.48, 0.34))
	var hair_c: Color = cfg.get("hair", Color(0.09, 0.07, 0.06))
	var shirt_c: Color = cfg.get("shirt", Color(0.75, 0.55, 0.25))
	var pants_c: Color = cfg.get("pants", Color(0.22, 0.22, 0.26))
	var vest_c: Color = cfg.get("vest", Color(0, 0, 0, 0))
	var dup_c: Color = cfg.get("dupatta", Color(0, 0, 0, 0))

	# Rich PBR materials: soft warm skin + woven cotton handloom cloth!
	var m_skin: Material = mats.skin_mat(skin)
	var m_hair: Material = mats.color_mat(hair_c, 0.72)
	var m_shirt: Material = mats.cloth_mat(shirt_c, 0.86, 3.6)
	var m_shirt_dark: Material = mats.cloth_mat(shirt_c.darkened(0.18), 0.88, 3.6)
	var m_pants: Material = mats.cloth_mat(pants_c, 0.90, 3.2)
	var m_shoe: Material = mats.color_mat(Color(0.14, 0.09, 0.06), 0.46)
	var m_eye_w: Material = mats.color_mat(Color(0.95, 0.94, 0.92), 0.18)
	var m_iris: Material = mats.color_mat(Color(0.20, 0.12, 0.07), 0.12)
	var m_pupil: Material = mats.color_mat(Color(0.03, 0.02, 0.02), 0.08)
	var m_catch: Material = mats.color_mat(Color(1.0, 1.0, 1.0), 0.05, 0.0, Color(0.95, 0.97, 1.0), 0.8)
	var m_lash: Material = mats.color_mat(Color(0.08, 0.06, 0.05), 0.75)
	var m_lip: Material = mats.color_mat(skin.darkened(0.24).lerp(Color(0.56, 0.24, 0.22), 0.48), 0.46)
	var m_gold: Material = mats.get_mat("brass")

	# Soft ground contact shadow disc (reinforces SSAO under feet)
	var sh_m := CylinderMesh.new()
	sh_m.top_radius = 0.26
	sh_m.bottom_radius = 0.26
	sh_m.height = 0.005
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.02, 0.01, 0.01, 0.28)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh(self, sh_m, sh_mat, Vector3(0, 0.004, 0))

	hip_pivot = Node3D.new()
	hip_pivot.position = Vector3(0, 0.88, 0)
	add_child(hip_pivot)

	# Contoured pelvis blend
	var hip_w := 0.168 if is_female else 0.160
	_mesh(hip_pivot, _sph(hip_w), m_pants, Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1.04, 0.68, 0.74))

	# Legs
	var leg_x := 0.092
	l_leg = Node3D.new()
	l_leg.position = Vector3(-leg_x, -0.015, 0)
	hip_pivot.add_child(l_leg)
	r_leg = Node3D.new()
	r_leg.position = Vector3(leg_x, -0.015, 0)
	hip_pivot.add_child(r_leg)

	if is_saree:
		# Sculpted pleated silk saree skirt with woven golden zari hem border
		_mesh(hip_pivot, mdl.get_organic_mesh("saree_skirt"), m_shirt, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3.ONE, true)
		_mesh(hip_pivot, _cyl(0.238, 0.246, 0.062), m_gold, Vector3(0, -0.785, 0.004), Vector3.ZERO, Vector3(1.0, 1.0, 0.86))
		l_shin = Node3D.new()
		r_shin = Node3D.new()
		l_leg.add_child(l_shin)
		r_leg.add_child(r_shin)
		_mesh(l_shin, _cap(0.042, 0.16), m_shoe, Vector3(0, -0.835, 0.04), Vector3(90, 0, 0))
		_mesh(r_shin, _cap(0.042, 0.16), m_shoe, Vector3(0, -0.835, 0.04), Vector3(90, 0, 0))
	else:
		var leg_mat: Material = m_skin if acc == "hat" else m_pants
		for side in [[-1, l_leg], [1, r_leg]]:
			var lg: Node3D = side[1]
			_mesh(lg, mdl.get_organic_mesh("limb_upper"), m_pants, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, true)
			_mesh(lg, _sph(0.056), leg_mat, Vector3(0, -0.42, 0))
			var sh_p := Node3D.new()
			sh_p.position = Vector3(0, -0.415, 0)
			lg.add_child(sh_p)
			if side[0] < 0:
				l_shin = sh_p
			else:
				r_shin = sh_p
			_mesh(sh_p, mdl.get_organic_mesh("limb_lower"), leg_mat, Vector3.ZERO)
			# Sculpted leather sandal / shoe with sole
			_mesh(sh_p, _cap(0.045, 0.185), m_shoe, Vector3(0, -0.405, 0.042), Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.72))

	# Anatomical Sculpted Torso
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0, 0.055, 0)
	hip_pivot.add_child(torso_pivot)

	var torso_mesh: ArrayMesh = mdl.get_organic_mesh("torso_female" if is_female else "torso_male")
	_mesh(torso_pivot, torso_mesh, m_shirt, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, true)

	# Pleated Kurta tunic hem OR leather belt with brass buckle
	if vest_c.a > 0.1 or is_female or acc == "old":
		_mesh(torso_pivot, mdl.get_organic_mesh("kurta_skirt"), m_shirt, Vector3(0, 0.03, 0))
	else:
		var waist_w := 0.148
		_mesh(torso_pivot, _cyl(waist_w * 1.04, waist_w * 1.04, 0.042), mats.color_mat(Color(0.16, 0.10, 0.06), 0.44), Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.02, 1.0, 0.72))
		_mesh(torso_pivot, _box(Vector3(0.044, 0.040, 0.018)), m_gold, Vector3(0, 0.02, 0.108))

	# Nehru/Mandarin collar & placket seam
	_mesh(torso_pivot, _cyl(0.068, 0.082, 0.058), m_shirt_dark, Vector3(0, 0.478, 0.002))
	_mesh(torso_pivot, _box(Vector3(0.026, 0.22, 0.012)), m_shirt_dark, Vector3(0, 0.35, 0.122))

	# Tailored Nehru Waistcoat / Modi Jacket (dedicated outer loft with zero clipping!)
	if vest_c.a > 0.1:
		var m_vest: Material = mats.cloth_mat(vest_c, 0.82, 4.0)
		var vest_mesh: ArrayMesh = mdl.get_organic_mesh("vest_female" if is_female else "vest_male")
		_mesh(torso_pivot, vest_mesh, m_vest, Vector3.ZERO)
		# Brass buttons + chest pocket square
		for k in 4:
			_mesh(torso_pivot, _sph(0.009), m_gold, Vector3(0, 0.38 - k * 0.082, 0.142))
		_mesh(torso_pivot, _box(Vector3(0.048, 0.016, 0.012)), m_shirt_dark, Vector3(0.084, 0.35, 0.132))

	# Barista / Halwai canvas apron (Kabir & Ramesh Bhaiya)
	if cfg.get("apron", false):
		var m_apr: Material = mats.cloth_mat(Color(0.15, 0.18, 0.24), 0.88, 4.5)
		var m_strap: Material = mats.color_mat(Color(0.38, 0.21, 0.10), 0.55)
		_mesh(torso_pivot, _box(Vector3(0.27, 0.56, 0.024)), m_apr, Vector3(0, 0.10, 0.126))
		_mesh(torso_pivot, _box(Vector3(0.19, 0.11, 0.030)), m_apr, Vector3(0, -0.02, 0.130))
		_mesh(torso_pivot, _box(Vector3(0.022, 0.20, 0.018)), m_strap, Vector3(-0.082, 0.42, 0.112), Vector3(0, 0, -10))
		_mesh(torso_pivot, _box(Vector3(0.022, 0.20, 0.018)), m_strap, Vector3(0.082, 0.42, 0.112), Vector3(0, 0, 10))

	# Draped Dupatta / Saree Pallu (woven cloth with gold edge trim!)
	if dup_c.a > 0.1 or is_saree:
		var dc := dup_c if dup_c.a > 0.1 else shirt_c.lightened(0.22)
		var m_dup: Material = mats.cloth_mat(dc, 0.78, 4.0)
		_mesh(torso_pivot, _box(Vector3(0.11, 0.56, 0.026)), m_dup, Vector3(-0.02, 0.22, 0.128), Vector3(0, 0, 31))
		_mesh(torso_pivot, _box(Vector3(0.018, 0.56, 0.028)), m_gold, Vector3(0.025, 0.22, 0.130), Vector3(0, 0, 31))
		_mesh(torso_pivot, _box(Vector3(0.09, 0.36, 0.026)), m_dup, Vector3(-0.115, 0.31, -0.112), Vector3(0, 0, -14))

	# Classic Indian red-and-white checkered woven cotton Gamchha over shoulder!
	if bool(cfg.get("gamchha", false)):
		var m_gam: Material = mats.get_mat("gamchha")
		_mesh(torso_pivot, _box(Vector3(0.105, 0.44, 0.028)), m_gam, Vector3(-0.132, 0.27, 0.116), Vector3(5, 0, 5))
		_mesh(torso_pivot, _box(Vector3(0.105, 0.08, 0.23)), m_gam, Vector3(-0.132, 0.455, 0.0))
		_mesh(torso_pivot, _box(Vector3(0.105, 0.36, 0.028)), m_gam, Vector3(-0.132, 0.29, -0.114), Vector3(-5, 0, 5))

	# College backpack / Office leather sling bag / Tourist DSLR camera
	if bool(cfg.get("backpack", false)):
		var m_bp: Material = mats.cloth_mat(Color(0.16, 0.20, 0.28), 0.85, 5.0)
		_mesh(torso_pivot, _box(Vector3(0.28, 0.38, 0.14)), m_bp, Vector3(0, 0.23, -0.16))
		_mesh(torso_pivot, _box(Vector3(0.22, 0.16, 0.06)), mats.cloth_mat(Color(0.84, 0.36, 0.16), 0.82, 5.0), Vector3(0, 0.16, -0.23))
	if bool(cfg.get("sling_bag", false)):
		var m_bag: Material = mats.color_mat(Color(0.32, 0.18, 0.10), 0.48)
		_mesh(torso_pivot, _box(Vector3(0.038, 0.58, 0.022)), m_bag, Vector3(0.0, 0.22, 0.132), Vector3(0, 0, -34))
		_mesh(torso_pivot, _box(Vector3(0.08, 0.24, 0.28)), m_bag, Vector3(0.21, -0.02, 0.02))
	if bool(cfg.get("camera", false)):
		var m_cam: Material = mats.get_mat("steel_dark")
		_mesh(torso_pivot, _box(Vector3(0.12, 0.08, 0.06)), m_cam, Vector3(0, 0.24, 0.155))
		_mesh(torso_pivot, _cyl(0.026, 0.028, 0.055), m_cam, Vector3(0, 0.24, 0.195), Vector3(90, 0, 0))

	# Articulated Tapered Organic Arms
	var sh_x := 0.168 if is_female else 0.198
	var sleeve_mat: Material = m_shirt
	for side in [[-1, "L"], [1, "R"]]:
		var sx: float = side[0]
		var arm := Node3D.new()
		arm.position = Vector3(sx * sh_x, 0.398, 0.002)
		torso_pivot.add_child(arm)
		if sx < 0:
			l_arm = arm
		else:
			r_arm = arm
		_mesh(arm, _sph(0.048), sleeve_mat, Vector3(-sx * 0.016, -0.008, 0))
		_mesh(arm, mdl.get_organic_mesh("arm_upper"), sleeve_mat, Vector3.ZERO)
		var fa := Node3D.new()
		fa.position = Vector3(0, -0.255, 0)
		arm.add_child(fa)
		if sx < 0:
			l_forearm = fa
		else:
			r_forearm = fa
		var rolled: bool = (acc == "cap" or acc == "hat" or acc == "saree" or bool(cfg.get("apron", false)) or vest_c.a > 0.1 or is_female)
		var fa_mat: Material = m_skin if rolled else m_shirt
		if rolled:
			_mesh(fa, _cyl(0.048, 0.045, 0.046), m_shirt_dark, Vector3(0, -0.012, 0))
		_mesh(fa, mdl.get_organic_mesh("arm_lower"), fa_mat, Vector3.ZERO)
		# Colorful Indian glass bangles (Choodiyan) or red Kalava sacred wrist thread
		if bool(cfg.get("bangles", false)):
			var bcols := [Color(0.92, 0.18, 0.24), Color(0.95, 0.76, 0.18), Color(0.18, 0.68, 0.42)]
			for bi in 3:
				_mesh(fa, _cyl(0.036, 0.036, 0.011), mats.color_mat(bcols[bi], 0.26, 0.38), Vector3(0, -0.185 - bi * 0.014, 0))
		elif sx > 0 and not is_female:
			_mesh(fa, _cyl(0.034, 0.034, 0.013), mats.color_mat(Color(0.88, 0.16, 0.12), 0.72), Vector3(0, -0.20, 0))
		# Sculpted palm + subtle thumb hint
		_mesh(fa, _sph(0.038), m_skin, Vector3(0, -0.262, 0.008), Vector3.ZERO, Vector3(0.78, 1.12, 0.56))
		_mesh(fa, _cap(0.011, 0.036), m_skin, Vector3(-sx * 0.024, -0.254, 0.022), Vector3(25, 0, sx * 22))
		# Dadaji's wooden walking cane in left hand
		if sx < 0 and bool(cfg.get("cane", false)):
			_mesh(fa, _cyl(0.014, 0.012, 0.82), mats.get_mat("wood_dark"), Vector3(0, -0.62, 0.05))
			_mesh(fa, _box(Vector3(0.028, 0.028, 0.11)), mats.get_mat("brass"), Vector3(0, -0.22, 0.08))
		if sx > 0:
			hand_anchor = Node3D.new()
			hand_anchor.position = Vector3(0, -0.27, 0.048)
			fa.add_child(hand_anchor)

	# Sculpted Organic Neck & Anatomical Head
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 0.492, 0)
	torso_pivot.add_child(head_pivot)
	_mesh(head_pivot, _cyl(0.058, 0.068, 0.108), m_skin, Vector3(0, 0.042, 0))
	_mesh(head_pivot, mdl.get_organic_mesh("head_organic"), m_skin, Vector3(0, 0.068, 0), Vector3.ZERO, Vector3.ONE, true)

	# Ears tucked naturally at sides
	for ex in [-0.100, 0.100]:
		_mesh(head_pivot, _sph(0.024), m_skin, Vector3(ex, 0.174, -0.004), Vector3(0, 0, -8 * signf(ex)), Vector3(0.48, 1.18, 0.78))

	# Sculpted nose bridge & soft tip
	_mesh(head_pivot, _cap(0.011, 0.038), m_skin, Vector3(0, 0.168, 0.111), Vector3(-16, 0, 0), Vector3(0.95, 1.0, 0.85))
	_mesh(head_pivot, _sph(0.013), m_skin, Vector3(0, 0.151, 0.116), Vector3.ZERO, Vector3(1.18, 0.76, 0.85))

	# Lifelike Almond Eyes: sclera + warm brown iris + dark pupil + specular catchlight + upper lash arc!
	for ex in [-0.036, 0.036]:
		var sx := signf(ex)
		_mesh(head_pivot, _sph(0.015), m_eye_w, Vector3(ex, 0.185, 0.098), Vector3.ZERO, Vector3(1.22, 0.68, 0.55))
		_mesh(head_pivot, _sph(0.0095), m_iris, Vector3(ex, 0.185, 0.1045), Vector3.ZERO, Vector3(0.95, 0.95, 0.45))
		_mesh(head_pivot, _sph(0.0055), m_pupil, Vector3(ex, 0.185, 0.1072), Vector3.ZERO, Vector3(0.95, 0.95, 0.40))
		_mesh(head_pivot, _sph(0.0024), m_catch, Vector3(ex + 0.0032, 0.1878, 0.1095))
		# Upper eyelid crease / lash line
		_mesh(head_pivot, _box(Vector3(0.031, 0.0042, 0.008)), m_lash, Vector3(ex, 0.1945, 0.1055), Vector3(0, -sx * 14, -sx * 6))

	# Natural shaped eyebrows (mood-animated)
	brow_l = _mesh(head_pivot, _box(Vector3(0.034, 0.0075, 0.010)), m_hair, Vector3(-0.036, 0.207, 0.107), Vector3(0, 12, 5))
	brow_r = _mesh(head_pivot, _box(Vector3(0.034, 0.0075, 0.010)), m_hair, Vector3(0.036, 0.207, 0.107), Vector3(0, -12, -5))

	# Sculpted upper & lower lips
	_mesh(head_pivot, _cap(0.006, 0.034), m_lip, Vector3(0, 0.121, 0.101), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.72))
	_mesh(head_pivot, _cap(0.0065, 0.028), m_lip, Vector3(0, 0.114, 0.100), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.78))

	# Layered Hair
	_mesh(head_pivot, _sph(0.114), m_hair, Vector3(0, 0.228, -0.014), Vector3.ZERO, Vector3(0.96, 0.88, 1.02))
	if is_female:
		# Swept side-parted hair + neatly tied low bun + white jasmine gajra beads + bindi + gold jhumkas
		_mesh(head_pivot, _sph(0.092), m_hair, Vector3(0, 0.218, -0.052), Vector3.ZERO, Vector3(1.08, 0.92, 0.96))
		_mesh(head_pivot, _sph(0.068), m_hair, Vector3(0, 0.168, -0.126), Vector3.ZERO, Vector3(1.05, 0.90, 0.92))
		var m_jas: Material = mats.color_mat(Color(0.98, 0.97, 0.92), 0.72)
		for k in 7:
			var ang := -1.2 + k * 0.4
			_mesh(head_pivot, _sph(0.012), m_jas, Vector3(sin(ang) * 0.064, 0.178 + cos(ang) * 0.038, -0.104))
		# Traditional red bindi
		_mesh(head_pivot, _sph(0.0075), mats.color_mat(Color(0.82, 0.09, 0.11), 0.35), Vector3(0, 0.209, 0.112), Vector3.ZERO, Vector3(1, 1, 0.35))
		# Gold Jhumka bell earrings
		for ex in [-0.104, 0.104]:
			_mesh(head_pivot, _cyl(0.005, 0.013, 0.022), m_gold, Vector3(ex, 0.145, -0.002))
	else:
		# Natural volume crown + side hair taper
		_mesh(head_pivot, _sph(0.088), m_hair, Vector3(0, 0.278, 0.015), Vector3.ZERO, Vector3(1.02, 0.44, 0.96))
		for ex in [-0.094, 0.094]:
			_mesh(head_pivot, _box(Vector3(0.016, 0.062, 0.030)), m_hair, Vector3(ex, 0.200, 0.012))

	# Sculpted Facial Hair (sleek jaw-hugging beard & curved mustache)
	if cfg.get("beard", false):
		_mesh(head_pivot, mdl.get_organic_mesh("beard_full"), m_hair, Vector3(0, 0.002, 0))
		for ex in [-0.088, 0.088]:
			_mesh(head_pivot, _box(Vector3(0.018, 0.056, 0.036)), m_hair, Vector3(ex, 0.165, 0.022))
	if cfg.get("mustache", false) or acc in ["mustache", "old", "inspector"]:
		_mesh(head_pivot, _cap(0.0085, 0.032), m_hair, Vector3(-0.015, 0.136, 0.107), Vector3(0, 14, 80))
		_mesh(head_pivot, _cap(0.0085, 0.032), m_hair, Vector3(0.015, 0.136, 0.107), Vector3(0, -14, -80))

	# Spectacles / Reading Glasses
	if cfg.get("glasses", false) or acc in ["glasses", "old", "inspector"]:
		var m_frame: Material = mats.get_mat("steel_dark")
		var m_lens: Material = mats.glass_mat(Color(0.88, 0.95, 1.0, 0.25))
		for ex in [-0.036, 0.036]:
			var tor := TorusMesh.new()
			tor.inner_radius = 0.018
			tor.outer_radius = 0.023
			_mesh(head_pivot, tor, m_frame, Vector3(ex, 0.185, 0.118), Vector3(90, 0, 0))
			_mesh(head_pivot, _cyl(0.019, 0.019, 0.003), m_lens, Vector3(ex, 0.185, 0.118), Vector3(90, 0, 0))
		_mesh(head_pivot, _box(Vector3(0.028, 0.004, 0.005)), m_frame, Vector3(0, 0.188, 0.120))

	# Woven Headwear (Punjabi Pagdi Turban, Gandhi Topi, Cap, Sun Hat)
	var turb_c: Color = cfg.get("turban", Color(0, 0, 0, 0))
	if turb_c.a > 0.1:
		var m_turb: Material = mats.cloth_mat(turb_c, 0.84, 4.2)
		var m_turb2: Material = mats.cloth_mat(turb_c.darkened(0.14), 0.86, 4.2)
		_mesh(head_pivot, _sph(0.138), m_turb, Vector3(0, 0.265, -0.006), Vector3.ZERO, Vector3(1.06, 0.85, 1.08))
		_mesh(head_pivot, _cyl(0.132, 0.140, 0.052), m_turb2, Vector3(0, 0.252, 0.010), Vector3(11, 0, 14))
		_mesh(head_pivot, _cyl(0.130, 0.138, 0.052), m_turb, Vector3(0, 0.264, 0.010), Vector3(11, 0, -14))
		_mesh(head_pivot, _sph(0.090), m_turb2, Vector3(0, 0.352, -0.012), Vector3.ZERO, Vector3(1.08, 0.56, 1.04))
		_mesh(head_pivot, _sph(0.013), m_gold, Vector3(0, 0.285, 0.136))
	elif acc == "old":
		var m_topi: Material = mats.cloth_mat(Color(0.96, 0.95, 0.90), 0.88, 4.0)
		_mesh(head_pivot, _box(Vector3(0.13, 0.082, 0.21)), m_topi, Vector3(0, 0.300, -0.004))
	elif acc == "cap":
		var m_cap: Material = mats.cloth_mat(shirt_c.darkened(0.24), 0.85, 4.0)
		_mesh(head_pivot, _sph(0.122), m_cap, Vector3(0, 0.248, -0.008), Vector3.ZERO, Vector3(0.98, 0.64, 1.04))
		_mesh(head_pivot, _box(Vector3(0.17, 0.014, 0.125)), m_cap, Vector3(0, 0.242, 0.102), Vector3(10, 0, 0))
	elif acc == "hat":
		var m_hat: Material = mats.cloth_mat(Color(0.88, 0.78, 0.56), 0.88, 5.0)
		_mesh(head_pivot, _cyl(0.23, 0.24, 0.016), m_hat, Vector3(0, 0.256, -0.004))
		_mesh(head_pivot, _cyl(0.106, 0.124, 0.095), m_hat, Vector3(0, 0.304, -0.004))
		_mesh(head_pivot, _cyl(0.126, 0.126, 0.020), mats.cloth_mat(Color(0.48, 0.24, 0.14), 0.82), Vector3(0, 0.270, -0.004))


func set_held_prop(kind: String, col: Color, mats) -> void:
	if held_prop and is_instance_valid(held_prop):
		held_prop.queue_free()
		held_prop = null
	if kind == "" or hand_anchor == null:
		return
	var mdl = _get_models()
	held_prop = Node3D.new()
	hand_anchor.add_child(held_prop)
	match kind:
		"glass":
			_mesh(held_prop, mdl.get_lathe_mesh("cutting_glass"), mats.glass_mat(), Vector3(0, -0.01, 0))
			_mesh(held_prop, _cyl(0.025, 0.020, 0.068), mats.color_mat(col, 0.28), Vector3(0, 0.042, 0))
		"kulhad":
			_mesh(held_prop, mdl.get_lathe_mesh("kulhad"), mats.get_mat("kulhad"), Vector3(0, -0.01, 0))
			_mesh(held_prop, _cyl(0.036, 0.034, 0.012), mats.color_mat(col, 0.28), Vector3(0, 0.066, 0))
		"snack":
			_mesh(held_prop, _cyl(0.065, 0.052, 0.014), mats.color_mat(Color(0.92, 0.90, 0.86), 0.6), Vector3(0, 0.01, 0))
			_mesh(held_prop, _sph(0.035), mats.color_mat(col, 0.78), Vector3(0, 0.035, 0), Vector3.ZERO, Vector3(1.1, 0.8, 1.0))
		"clipboard":
			_mesh(held_prop, _box(Vector3(0.18, 0.24, 0.015)), mats.get_mat("wood_warm"), Vector3(0, 0.05, 0.04), Vector3(-25, 0, 0))
			_mesh(held_prop, _box(Vector3(0.15, 0.20, 0.018)), mats.color_mat(Color(0.97, 0.96, 0.92), 0.9), Vector3(0, 0.05, 0.042), Vector3(-25, 0, 0))


func set_mood(angry: bool) -> void:
	if brow_l and brow_r:
		brow_l.rotation_degrees.z = -16.0 if angry else 5.0
		brow_r.rotation_degrees.z = 16.0 if angry else -5.0


func animate(delta: float, mode: String, walk_speed := 1.0) -> void:
	anim_time += delta
	var target_hip_y := 0.88
	var t_l_leg := 0.0
	var t_r_leg := 0.0
	var t_l_shin := 0.0
	var t_r_shin := 0.0
	var t_l_arm := 0.0
	var t_r_arm := 0.0
	var t_l_fa := 6.0
	var t_r_fa := 6.0
	var t_torso_x := 0.0
	var t_head_y := sin(anim_time * 0.9) * 8.0

	match mode:
		"walk":
			var s := sin(anim_time * 7.5 * walk_speed)
			var c := cos(anim_time * 7.5 * walk_speed)
			target_hip_y = 0.88 + absf(s) * 0.032
			t_l_leg = s * 32.0
			t_r_leg = -s * 32.0
			t_l_shin = maxf(0.0, -c) * 38.0
			t_r_shin = maxf(0.0, c) * 38.0
			t_l_arm = -s * 24.0
			t_r_arm = s * 24.0
			t_l_fa = -18.0
			t_r_fa = -18.0
			t_head_y = 0.0
		"idle":
			target_hip_y = 0.88 + sin(anim_time * 2.2) * 0.008
			t_l_arm = sin(anim_time * 1.4) * 3.0
			t_r_arm = -sin(anim_time * 1.4) * 3.0
		"drink":
			target_hip_y = 0.88 + sin(anim_time * 2.0) * 0.006
			var sip := 0.5 + 0.5 * sin(anim_time * 2.1)
			t_r_arm = lerpf(-35.0, -72.0, sip)
			t_r_fa = lerpf(-55.0, -75.0, sip)
		"sit":
			target_hip_y = 0.56
			t_l_leg = -86.0
			t_r_leg = -86.0
			t_l_shin = 84.0
			t_r_shin = 84.0
			var sip := 0.5 + 0.5 * sin(anim_time * 2.2)
			t_r_arm = lerpf(-35.0, -74.0, sip)
			t_r_fa = lerpf(-50.0, -76.0, sip)
			t_l_arm = -18.0
			t_l_fa = -35.0
		"scrub":
			target_hip_y = 0.85
			t_torso_x = 16.0
			var sc := sin(anim_time * 12.0)
			t_l_arm = -50.0 + sc * 12.0
			t_r_arm = -50.0 - sc * 12.0
			t_l_fa = -45.0
			t_r_fa = -45.0
			t_head_y = sc * 6.0
		"hold":
			target_hip_y = 0.88 + sin(anim_time * 2.4) * 0.008
			t_r_arm = -42.0
			t_r_fa = -46.0
			t_l_arm = -18.0
			t_l_fa = -25.0

	var k := clampf(delta * 10.0, 0.0, 1.0)
	hip_pivot.position.y = lerpf(hip_pivot.position.y, target_hip_y, k)
	torso_pivot.rotation_degrees.x = lerpf(torso_pivot.rotation_degrees.x, t_torso_x, k)
	head_pivot.rotation_degrees.y = lerpf(head_pivot.rotation_degrees.y, t_head_y, k)
	l_leg.rotation_degrees.x = lerpf(l_leg.rotation_degrees.x, t_l_leg, k)
	r_leg.rotation_degrees.x = lerpf(r_leg.rotation_degrees.x, t_r_leg, k)
	if not is_saree:
		l_shin.rotation_degrees.x = lerpf(l_shin.rotation_degrees.x, t_l_shin, k)
		r_shin.rotation_degrees.x = lerpf(r_shin.rotation_degrees.x, t_r_shin, k)
	l_arm.rotation_degrees.x = lerpf(l_arm.rotation_degrees.x, t_l_arm, k)
	r_arm.rotation_degrees.x = lerpf(r_arm.rotation_degrees.x, t_r_arm, k)
	l_forearm.rotation_degrees.x = lerpf(l_forearm.rotation_degrees.x, t_l_fa, k)
	r_forearm.rotation_degrees.x = lerpf(r_forearm.rotation_degrees.x, t_r_fa, k)
