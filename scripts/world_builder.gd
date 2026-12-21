extends RefCounted
## Builds the entire 3D Indian street corner, starter Chai Tapri,
## walkable Kirana supply store, dynamic props, and 3 physically locked space expansion zones.

const D = preload("res://scripts/data.gd")
const Human = preload("res://scripts/human_mesh.gd")
const Models3D = preload("res://scripts/models_3d.gd")

var root: Node3D
var mats
var models
var interactables := {} # StaticBody3D -> Dictionary {type, id, ...}

# Dynamic references returned to main_3d.gd
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var night_lights: Array[Light3D] = []
var night_windows: Array[MeshInstance3D] = []
var ceiling_fans: Array[Node3D] = []

var stove_nodes: Array = [] # Array of dicts with pot, liquid, flame, steam, label, burner_root
var glass_rack_meshes: Array[MeshInstance3D] = []
var kulhad_meshes: Array[MeshInstance3D] = []
var dirty_tray_meshes: Array[MeshInstance3D] = []
var sink_dirty_meshes: Array[MeshInstance3D] = []
var sink_foam: MeshInstance3D
var sink_label: Label3D
var tray_label: Label3D
var fridge_milk_meshes: Array[MeshInstance3D] = []
var shelf_visuals := {} # id -> {meshes, label, root}
var snack_visuals := {} # id -> {root, meshes, label}
var upgrade_props := {} # id -> Node3D
var zone_locked_nodes := {} # zone_idx -> Node3D (barricades + colliders)
var zone_unlocked_nodes := {} # zone_idx -> Node3D (new rooms/furniture)
var cafe_roof_old: Node3D
var roof_cutaway_nodes: Array[Node3D] = []
var crate_pallet_root: Node3D
var crate_meshes: Array[Node3D] = []
var crate_label: Label3D
var menu_label: Label3D
var chotu_node: Node3D
var ramesh_node: Node3D
var sunita_node: Node3D
var kirana_keeper: Node3D
var street_autos: Array = []
var seat_positions: Array[Vector3] = []
var tapri_sign_label: Label3D
var cafe_sign_label: Label3D
var clock_hour_hand: Node3D
var clock_min_hand: Node3D
var kadhai_node: Dictionary = {}
var tree_crowns: Array[Node3D] = []
var street_cow: Node3D
var soap_burst: CPUParticles3D
var coin_burst: CPUParticles3D
var lpg_label: Label3D
var diwali_deco_root: Node3D
var diwali_bulbs: Array[MeshInstance3D] = []
var starter_wall_mesh: MeshInstance3D
var popups3d: Array = []


func build_all(parent: Node3D, materials) -> void:
	root = parent
	mats = materials
	models = Models3D.new()
	_build_environment()
	_build_ground_and_street()
	_build_neighbourhood()
	_build_kirana_store()
	_build_starter_shop()
	_build_zone1_patio()
	_build_zone2_kitchen()
	_build_zone3_cafe()
	_build_delivery_pallet()
	_build_autos()


# =====================================================================
#  HELPERS
# =====================================================================

func _m(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = 16
	return c


func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _quad(w: float, h: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	return q


func _solid_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3, interact := {}, rot := Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot
	parent.add_child(sb)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	sb.add_child(col)
	if mat != null:
		_m(sb, _box(sz), mat, Vector3.ZERO, Vector3.ZERO, sz.y > 0.75)
	if not interact.is_empty():
		interactables[sb] = interact
	return sb


func _interact_trigger(parent: Node3D, sz: Vector3, pos: Vector3, interact: Dictionary) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 2 # layer 2 = interact ray only (doesn't block walking if desired)
	sb.collision_mask = 0
	parent.add_child(sb)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	sb.add_child(col)
	interactables[sb] = interact
	return sb


func _lbl3d(parent: Node3D, text: String, pos: Vector3, px := 0.005, col := Color(1, 0.96, 0.85), billboard := true, outline := 10, max_dist := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.pixel_size = px
	l.font_size = 36
	l.modulate = col
	l.outline_size = outline
	l.outline_modulate = Color(0.06, 0.04, 0.03, 0.92)
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	else:
		l.double_sided = false
	if max_dist > 0.0:
		l.visibility_range_end = max_dist
		l.visibility_range_end_margin = 0.8
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	l.no_depth_test = false
	parent.add_child(l)
	return l


func _warm_light(parent: Node3D, pos: Vector3, col := Color(1.0, 0.84, 0.56), energy := 1.4, rng := 7.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	night_lights.append(l)
	return l


# =====================================================================
#  ENVIRONMENT & SKY
# =====================================================================

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.52, 0.86)
	sky_mat.sky_horizon_color = Color(0.86, 0.78, 0.66)
	sky_mat.ground_bottom_color = Color(0.20, 0.17, 0.14)
	sky_mat.ground_horizon_color = Color(0.68, 0.60, 0.50)
	sky_mat.sun_angle_max = 28.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	# Use COLOR ambient instead of SKY ambient so updating sky colors NEVER triggers expensive cubemap rebaking!
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.84, 0.80)
	env.ambient_light_energy = 0.54
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 2.4
	# Vulkan Forward+ Screen-Space Ambient Occlusion (contact shadows in corners, under kettles & furniture!)
	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.40
	env.ssao_power = 1.6
	env.ssao_detail = 0.5
	env.ssao_horizon = 0.08
	# High-threshold subtle glow so ONLY tungsten bulbs, gas flames & neon bloom warmly!
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.45
	env.glow_bloom = 0.05
	env.glow_intensity = 0.28
	env.glow_strength = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.84, 0.79, 0.72)
	env.fog_density = 0.0052
	we.environment = env
	root.add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.12
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 28.0
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	root.add_child(sun)


# =====================================================================
#  GROUND, ROAD & NEIGHBOURHOOD
# =====================================================================

func _build_ground_and_street() -> void:
	# Main walkable ground slab
	_solid_box(root, Vector3(60, 0.4, 38), mats.get_mat("footpath"), Vector3(0, -0.2, 6.0))
	# Shop floor pad (slightly raised warm tile pad)
	_m(root, _box(Vector3(14.8, 0.04, 7.6)), mats.get_mat("shop_floor"), Vector3(0.0, 0.02, -3.4), Vector3.ZERO, false)
	# Asphalt Indian road in front of the stall
	_m(root, _box(Vector3(60, 0.03, 6.8)), mats.get_mat("asphalt"), Vector3(0, 0.015, 8.8), Vector3.ZERO, false)
	# Stone road curbs
	_m(root, _box(Vector3(60, 0.12, 0.25)), mats.color_mat(Color(0.75, 0.72, 0.65), 0.88), Vector3(0, 0.06, 5.35))
	_m(root, _box(Vector3(60, 0.12, 0.25)), mats.color_mat(Color(0.75, 0.72, 0.65), 0.88), Vector3(0, 0.06, 12.25))
	# Invisible world boundary walls so player stays cleanly on the block
	_solid_box(root, Vector3(0.5, 4, 24), null, Vector3(-13.8, 2, 2.0))
	_solid_box(root, Vector3(0.5, 4, 24), null, Vector3(13.8, 2, 2.0))
	_solid_box(root, Vector3(30, 4, 0.5), null, Vector3(0, 2, 12.1))
	_solid_box(root, Vector3(30, 4, 0.5), null, Vector3(0, 2, -4.65))
	# Low road curb barrier so player stays on footpath while Third-Person SpringArm has clean clearance!
	_solid_box(root, Vector3(30, 3, 0.5), null, Vector3(0, 1.5, 6.2))


func _build_neighbourhood() -> void:
	var n := Node3D.new()
	n.name = "Neighbourhood"
	root.add_child(n)

	# Across-the-street Indian Bazaar Buildings with shop shutters, colourful awnings & Jharokha balconies!
	var bldg_specs := [
		[-12.5, 16.5, 6.2, 7.5, 4.8, "plaster_ochre", "NEW INDIA MEDICAL", Color(0.12, 0.48, 0.28), Color(0.96, 0.96, 0.92)],
		[-5.5, 17.0, 6.8, 9.2, 5.0, "plaster_cream", "GUPTA SWEETS & CHAAT", Color(0.84, 0.22, 0.14), Color(1.0, 0.88, 0.34)],
		[2.0, 16.8, 6.4, 8.2, 5.0, "brick", "SHARMA TAILORS", Color(0.16, 0.34, 0.64), Color(0.98, 0.92, 0.72)],
		[9.2, 17.0, 6.8, 7.8, 4.8, "plaster_teal", "PCO • STD • XEROX", Color(0.92, 0.72, 0.14), Color(0.12, 0.10, 0.08)],
		[-13.0, -5.5, 5.5, 7.0, 5.0, "plaster_cream", "", Color.WHITE, Color.WHITE],
		[15.2, -5.0, 5.5, 6.8, 5.2, "plaster_ochre", "", Color.WHITE, Color.WHITE],
	]
	for b in bldg_specs:
		var bx: float = b[0]
		var bz: float = b[1]
		var bw: float = b[2]
		var bh: float = b[3]
		var bd: float = b[4]
		_m(n, _box(Vector3(bw, bh, bd)), mats.get_mat(b[5]), Vector3(bx, bh * 0.5, bz))
		# Decorative Indian cornice + roof parapet + black Sintex water tank
		_m(n, _box(Vector3(bw + 0.30, 0.35, bd + 0.30)), mats.color_mat(Color(0.55, 0.50, 0.45), 0.85), Vector3(bx, bh + 0.15, bz))
		_m(n, _cyl(0.55, 0.55, 1.1), mats.color_mat(Color(0.10, 0.12, 0.14), 0.5), Vector3(bx + bw * 0.22, bh + 0.8, bz))
		# Ground-floor Bazaar shopfront with signboard, awning struts & vertical drainpipe!
		var face_z := bz - bd * 0.5 - 0.04 if bz > 0 else bz + bd * 0.5 + 0.04
		var face_dir := -signf(bz) if bz != 0.0 else 1.0
		var shop_title: String = b[6]
		if shop_title != "":
			var s_bg: Color = b[7]
			var s_fg: Color = b[8]
			# Rolled corrugated steel shop shutter + sloped awning + metal support struts
			_m(n, _box(Vector3(bw * 0.74, 2.35, 0.12)), mats.get_mat("tin_roof"), Vector3(bx, 1.18, face_z))
			_m(n, _box(Vector3(bw * 0.82, 0.10, 1.08)), mats.cloth_mat(s_bg, 0.82, 4.0), Vector3(bx, 2.52, face_z + face_dir * 0.46), Vector3(-18 * face_dir, 0, 0))
			for sx_off in [-bw * 0.38, bw * 0.38]:
				_m(n, _cyl(0.02, 0.02, 1.05), mats.get_mat("steel_dark"), Vector3(bx + sx_off, 2.28, face_z + face_dir * 0.42), Vector3(60 * face_dir, 0, 0))
			_m(n, _box(Vector3(bw * 0.78, 0.62, 0.14)), mats.color_mat(s_bg, 0.48), Vector3(bx, 2.95, face_z + face_dir * 0.06))
			var slbl := _lbl3d(n, shop_title, Vector3(bx, 2.95, face_z + face_dir * 0.16), 0.0055, s_fg, false, 4)
			slbl.rotation_degrees.y = 180.0
			# Vertical weathered PVC rainwater drainpipe down building edge
			_m(n, _cyl(0.05, 0.05, bh), mats.color_mat(Color(0.42, 0.44, 0.46), 0.65), Vector3(bx + bw * 0.47, bh * 0.5, face_z + face_dir * 0.04))
		# Recessed upper windows with wooden mullions, shutters, chhajja shade & AC outdoor units!
		var rows := int(bh / 2.2)
		var m_wood_f: Material = mats.get_mat("wood_dark")
		var m_ac_w: Material = mats.color_mat(Color(0.88, 0.87, 0.84), 0.55)
		for r in range(2 if shop_title != "" else 1, rows):
			for c in [-1, 0, 1]:
				var wx: float = bx + float(c) * (bw * 0.26)
				var wy := r * 2.1 + 0.4
				# Wooden recessed window frame surround + glass pane + central cross mullions
				_m(n, _box(Vector3(1.02, 1.24, 0.12)), m_wood_f, Vector3(wx, wy, face_z), Vector3.ZERO, false)
				var wmat := StandardMaterial3D.new()
				wmat.albedo_color = Color(0.18, 0.26, 0.36)
				wmat.roughness = 0.14
				wmat.metallic = 0.25
				var wmi := _m(n, _box(Vector3(0.86, 1.10, 0.06)), wmat, Vector3(wx, wy, face_z + face_dir * 0.04), Vector3.ZERO, false)
				night_windows.append(wmi)
				_m(n, _box(Vector3(0.05, 1.10, 0.08)), m_wood_f, Vector3(wx, wy, face_z + face_dir * 0.05), Vector3.ZERO, false)
				_m(n, _box(Vector3(0.86, 0.05, 0.08)), m_wood_f, Vector3(wx, wy, face_z + face_dir * 0.05), Vector3.ZERO, false)
				# Coloured window sunshade chhajja + concrete balcony ledge & iron railing
				_m(n, _box(Vector3(1.18, 0.10, 0.40)), mats.plaster_tint(Color(0.75, 0.68, 0.58)), Vector3(wx, wy + 0.64, face_z + face_dir * 0.18))
				_m(n, _box(Vector3(1.16, 0.12, 0.46)), mats.plaster_tint(Color(0.75, 0.72, 0.68)), Vector3(wx, wy - 0.64, face_z + face_dir * 0.20))
				_m(n, _box(Vector3(1.12, 0.04, 0.04)), mats.get_mat("steel_dark"), Vector3(wx, wy - 0.26, face_z + face_dir * 0.40))
				for bbar in 5:
					_m(n, _cyl(0.014, 0.014, 0.34), mats.get_mat("steel_dark"), Vector3(wx - 0.48 + bbar * 0.24, wy - 0.44, face_z + face_dir * 0.40))
				# Authentic white Indian split-AC outdoor compressor unit under alternating balconies!
				if r == 2 and c == 1 and shop_title != "":
					_m(n, _box(Vector3(0.68, 0.46, 0.28)), m_ac_w, Vector3(wx + 0.56, wy - 0.42, face_z + face_dir * 0.18))
					_m(n, _cyl(0.16, 0.16, 0.04), mats.get_mat("steel_dark"), Vector3(wx + 0.44, wy - 0.42, face_z + face_dir * 0.32), Vector3(90, 0, 0))

	# Distant Sacred Temple Shikhara (spire with fluttering saffron flag) in skyline!
	var tmp := Node3D.new()
	tmp.position = Vector3(-1.8, 0, 22.8)
	n.add_child(tmp)
	var m_sand: Material = mats.color_mat(Color(0.95, 0.84, 0.64), 0.75)
	_m(tmp, _box(Vector3(4.2, 7.5, 4.2)), m_sand, Vector3(0, 3.75, 0))
	_m(tmp, _cyl(1.4, 2.2, 3.2), m_sand, Vector3(0, 9.0, 0))
	_m(tmp, _cyl(0.5, 1.4, 2.6), mats.color_mat(Color(0.96, 0.68, 0.32), 0.72), Vector3(0, 11.8, 0))
	_m(tmp, _sph(0.42), mats.get_mat("brass"), Vector3(0, 13.3, 0))
	_m(tmp, _cyl(0.03, 0.03, 2.0), mats.get_mat("brass"), Vector3(0, 14.3, 0))
	_m(tmp, _box(Vector3(1.1, 0.55, 0.04)), mats.color_mat(Color(0.98, 0.42, 0.06), 0.7), Vector3(0.55, 14.9, 0))

	# Sacred Peepal Tree on a traditional red-and-white painted Chabutra platform (tucked cleanly off sidewalk lane!)
	_build_sacred_tree(n, Vector3(-10.2, 0, 4.65))
	# Other lush Neem Trees framing the street
	for tp in [Vector3(-10.5, 0, 13.5), Vector3(6.8, 0, 13.5), Vector3(13.2, 0, 4.4)]:
		_build_neem_tree(n, tp)

	# Peaceful Indian Street Cow (Desi Gaumata) resting in shade off the main walkway!
	_build_street_cow(n, Vector3(-9.8, 0, 1.85))

	# Iconic Red Indian Post Box (Dak Dibba) & Parked Vintage Bajaj-style Scooter (tucked along curb!)
	_build_postbox(n, Vector3(7.5, 0, 4.65))
	_build_vintage_scooter(n, Vector3(8.7, 0, 4.45))

	# Overhead Indian festive bunting flags (Jhandi) & utility wires across the street!
	_build_street_bunting(n)

	# Streetlamps casting warm evening glow (positioned left & right so storefront is never blocked!)
	for lx in [-8.6, 7.8]:
		var pole := Node3D.new()
		pole.position = Vector3(lx, 0, 5.1)
		n.add_child(pole)
		_m(pole, _cyl(0.06, 0.09, 4.6), mats.get_mat("steel_dark"), Vector3(0, 2.3, 0))
		_m(pole, _box(Vector3(0.08, 0.08, 1.1)), mats.get_mat("steel_dark"), Vector3(0, 4.55, 0.45))
		_m(pole, _sph(0.18), mats.get_mat("bulb_warm"), Vector3(0, 4.42, 0.92), Vector3.ZERO, false)
		_warm_light(pole, Vector3(0, 4.1, 0.92), Color(1.0, 0.78, 0.45), 1.8, 12.0)


func _build_sacred_tree(parent: Node3D, pos: Vector3) -> void:
	_build_neem_tree(parent, pos)
	# Traditional circular whitewashed Chabutra platform with solid collider!
	var ch := Node3D.new()
	ch.position = pos
	parent.add_child(ch)
	_solid_box(ch, Vector3(2.3, 1.8, 2.3), null, Vector3(0, 0.9, 0))
	_m(ch, _cyl(1.15, 1.22, 0.48), mats.color_mat(Color(0.95, 0.93, 0.88), 0.85), Vector3(0, 0.24, 0))
	_m(ch, _cyl(1.19, 1.20, 0.11), mats.color_mat(Color(0.82, 0.18, 0.14), 0.82), Vector3(0, 0.34, 0))
	_m(ch, _cyl(1.22, 1.23, 0.08), mats.color_mat(Color(0.82, 0.18, 0.14), 0.82), Vector3(0, 0.10, 0))
	# Saffron cloth wrap around lower tree trunk + glowing clay diya!
	_m(ch, _cyl(0.28, 0.29, 0.38), mats.color_mat(Color(0.96, 0.46, 0.08), 0.85), Vector3(0, 0.88, 0))
	_m(ch, _cyl(0.07, 0.04, 0.04), mats.get_mat("kulhad"), Vector3(0.75, 0.50, 0.42))
	_m(ch, _sph(0.03), mats.get_mat("neon_warm"), Vector3(0.75, 0.54, 0.42), Vector3.ZERO, false)


func _build_street_cow(parent: Node3D, pos: Vector3) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation_degrees.y = 42.0
	parent.add_child(c)
	street_cow = c
	_solid_box(c, Vector3(0.95, 1.1, 1.65), null, Vector3(0, 0.55, 0.15))
	var m_coat: Material = mats.cloth_mat(Color(0.93, 0.90, 0.83), 0.86, 5.0)
	var m_spot: Material = mats.cloth_mat(Color(0.54, 0.36, 0.22), 0.88, 5.0)
	var m_horn: Material = mats.color_mat(Color(0.30, 0.26, 0.22), 0.48)
	var m_hoof: Material = mats.color_mat(Color(0.14, 0.12, 0.10), 0.42)
	var m_eye: Material = mats.color_mat(Color(0.06, 0.04, 0.03), 0.12)
	# Organic sculpted resting body + iconic Zebu shoulder hump + hanging dewlap!
	_m(c, models.get_organic_mesh("cow_body"), m_coat, Vector3.ZERO, Vector3.ZERO, true)
	var hump := _m(c, _sph(0.24), m_coat, Vector3(0, 0.62, 0.26), Vector3.ZERO, true)
	hump.scale = Vector3(0.78, 0.96, 1.12)
	var spot := _m(c, _sph(0.26), m_spot, Vector3(0.22, 0.40, -0.14))
	spot.scale = Vector3(0.75, 0.92, 1.15)
	# Tucked resting legs & dark hooves
	for lx in [-0.30, 0.30]:
		var fl := _m(c, _cyl(0.068, 0.056, 0.52), m_coat, Vector3(lx, 0.08, 0.34), Vector3(90, 0, 0))
		fl.scale.x = 1.1
		_m(c, _cyl(0.068, 0.058, 0.50), m_coat, Vector3(lx, 0.08, -0.34), Vector3(90, 0, 0))
		_m(c, _box(Vector3(0.09, 0.07, 0.09)), m_hoof, Vector3(lx, 0.05, 0.60))
	# Curved muscular neck, dewlap fold, sculpted head, eyes, wet muzzle & curved horns
	_m(c, _cyl(0.15, 0.22, 0.46), m_coat, Vector3(0, 0.56, 0.60), Vector3(34, 0, 0), true)
	var dew := _m(c, _sph(0.13), m_coat, Vector3(0, 0.43, 0.64))
	dew.scale = Vector3(0.55, 1.35, 0.95)
	var head := _m(c, _sph(0.16), m_coat, Vector3(0, 0.74, 0.80), Vector3(16, 0, 0), true)
	head.scale = Vector3(0.88, 0.90, 1.38)
	var snout := _m(c, _sph(0.105), mats.color_mat(Color(0.26, 0.21, 0.19), 0.38), Vector3(0, 0.68, 1.00))
	snout.scale = Vector3(1.05, 0.78, 0.75)
	for ex in [-0.125, 0.125]:
		_m(c, _sph(0.022), m_eye, Vector3(ex, 0.77, 0.84))
		var ear := _m(c, _sph(0.085), m_coat, Vector3(ex * 1.45, 0.79, 0.70), Vector3(0, 0, -26 * signf(ex)))
		ear.scale = Vector3(1.15, 0.42, 0.55)
		# Two-segment curved Indian cow horns
		_m(c, _cyl(0.024, 0.034, 0.14), m_horn, Vector3(ex * 0.72, 0.88, 0.73), Vector3(-16, 0, -34 * signf(ex)))
		_m(c, _cyl(0.008, 0.023, 0.14), m_horn, Vector3(ex * 1.15, 0.98, 0.70), Vector3(-4, 0, -10 * signf(ex)))
	# Resting tail tucked neatly at rear
	_m(c, _cyl(0.020, 0.014, 0.48), m_coat, Vector3(0.14, 0.14, -0.62), Vector3(72, 0, 22))
	_m(c, _sph(0.045), m_spot, Vector3(0.24, 0.07, -0.82))
	# Festive marigold flower garland gently around neck!
	var m_mo: Material = mats.color_mat(Color(0.98, 0.52, 0.08), 0.78)
	var m_my: Material = mats.color_mat(Color(0.98, 0.80, 0.14), 0.78)
	for g in 10:
		var ang := float(g) * TAU / 10.0
		_m(c, _sph(0.036), m_mo if g % 2 == 0 else m_my, Vector3(sin(ang) * 0.19, 0.55 + cos(ang) * 0.12, 0.62 + cos(ang) * 0.14))


func _build_postbox(parent: Node3D, pos: Vector3) -> void:
	var pb := Node3D.new()
	pb.position = pos
	parent.add_child(pb)
	_solid_box(pb, Vector3(0.62, 1.5, 0.62), null, Vector3(0, 0.75, 0))
	var m_red: Material = mats.color_mat(Color(0.76, 0.11, 0.09), 0.36, 0.28)
	var m_blk: Material = mats.get_mat("steel_dark")
	_m(pb, models.get_lathe_mesh("postbox_dome"), m_red, Vector3.ZERO, Vector3.ZERO, true)
	_m(pb, _cyl(0.278, 0.278, 0.09), m_blk, Vector3(0, 1.15, 0))
	_m(pb, _box(Vector3(0.24, 0.06, 0.06)), m_blk, Vector3(0, 0.96, -0.23))
	_m(pb, _box(Vector3(0.20, 0.03, 0.04)), mats.get_mat("brass"), Vector3(0, 0.97, -0.25))


func _build_vintage_scooter(parent: Node3D, pos: Vector3) -> void:
	var sc := Node3D.new()
	sc.position = pos
	sc.rotation_degrees.y = -36.0
	parent.add_child(sc)
	_solid_box(sc, Vector3(0.75, 1.2, 1.55), null, Vector3(0, 0.6, 0.05))
	var m_body: Material = mats.color_mat(Color(0.22, 0.56, 0.52), 0.26, 0.36)
	var m_trim: Material = mats.get_mat("steel")
	var m_blk: Material = mats.color_mat(Color(0.11, 0.11, 0.12), 0.62)
	var m_seat: Material = mats.color_mat(Color(0.20, 0.13, 0.09), 0.52)
	# Iconic curved Bajaj Chetak teardrop rear cowl + spare wheel bump + floorboard!
	_m(sc, models.get_organic_mesh("scooter_cowl"), m_body, Vector3.ZERO, Vector3.ZERO, true)
	_m(sc, _box(Vector3(0.46, 0.07, 0.58)), m_body, Vector3(0, 0.28, 0.26), Vector3.ZERO, true)
	# Rubber floorboard grip strips
	for rx in [-0.14, 0.0, 0.14]:
		_m(sc, _box(Vector3(0.03, 0.02, 0.44)), m_blk, Vector3(rx, 0.32, 0.24))
	# Curved front leg shield + chrome rim + sculpted front mudguard
	_m(sc, _box(Vector3(0.50, 0.70, 0.08)), m_body, Vector3(0, 0.65, 0.55), Vector3(-16, 0, 0), true)
	_m(sc, _box(Vector3(0.53, 0.72, 0.04)), m_trim, Vector3(0, 0.65, 0.53), Vector3(-16, 0, 0))
	var mud := _m(sc, _sph(0.22), m_body, Vector3(0, 0.34, 0.62))
	mud.scale = Vector3(0.70, 0.72, 1.20)
	# Stepped brown leather saddle + rear chrome grab rail + spare tire cover
	_m(sc, _box(Vector3(0.30, 0.11, 0.66)), m_seat, Vector3(0, 0.77, -0.24), Vector3(3, 0, 0))
	_m(sc, _cyl(0.16, 0.16, 0.09), m_blk, Vector3(0, 0.52, -0.78), Vector3(90, 0, 0))
	_m(sc, _cyl(0.09, 0.09, 0.10), m_trim, Vector3(0, 0.52, -0.78), Vector3(90, 0, 0))
	# Steering column, handlebars, rubber grips, twin mirrors & chrome-bezel round headlamp!
	_m(sc, _cyl(0.035, 0.042, 0.34), m_body, Vector3(0, 0.90, 0.48), Vector3(-14, 0, 0))
	_m(sc, _cyl(0.022, 0.022, 0.62), m_trim, Vector3(0, 1.04, 0.46), Vector3(0, 0, 90))
	for gx in [-0.27, 0.27]:
		_m(sc, _cyl(0.028, 0.028, 0.12), m_blk, Vector3(gx, 1.04, 0.46), Vector3(0, 0, 90))
		_m(sc, _cyl(0.008, 0.008, 0.16), m_trim, Vector3(gx * 0.78, 1.12, 0.46), Vector3(0, 0, -14 * signf(gx)))
		_m(sc, _cyl(0.045, 0.045, 0.014), m_trim, Vector3(gx * 0.85, 1.20, 0.46), Vector3(90, 0, 0))
	_m(sc, _cyl(0.088, 0.082, 0.07), m_trim, Vector3(0, 1.04, 0.54), Vector3(90, 0, 0))
	_m(sc, _sph(0.072), mats.get_mat("bulb_warm"), Vector3(0, 1.04, 0.57), Vector3.ZERO, false)
	# Front & rear wheels with silver hubs
	for wz in [-0.48, 0.58]:
		_m(sc, _cyl(0.20, 0.20, 0.11), m_blk, Vector3(0, 0.20, wz), Vector3(0, 0, 90), true)
		_m(sc, _cyl(0.11, 0.11, 0.12), m_trim, Vector3(0, 0.20, wz), Vector3(0, 0, 90))


func _build_street_bunting(parent: Node3D) -> void:
	# Overhead sagging catenary utility power cables + colorful festive Jhandi flags high above street!
	var m_wire: Material = mats.get_mat("steel_dark")
	for w_off in [[4.52, 0.30], [4.38, 0.45]]:
		var wy: float = w_off[0]
		var wsag: float = w_off[1]
		for seg in 14:
			var t0 := float(seg) / 14.0
			var t1 := float(seg + 1) / 14.0
			var x0 := lerpf(-8.6, 7.8, t0)
			var x1 := lerpf(-8.6, 7.8, t1)
			var y0 := wy - sin(t0 * PI) * wsag
			var y1 := wy - sin(t1 * PI) * wsag
			var p0 := Vector3(x0, y0, 5.1)
			var p1 := Vector3(x1, y1, 5.1)
			var mid := (p0 + p1) * 0.5
			var diff := p1 - p0
			var ang := rad_to_deg(atan2(diff.y, diff.x))
			_m(parent, _cyl(0.010, 0.010, diff.length() + 0.02), m_wire, mid, Vector3(0, 0, 90.0 + ang), false)
	var fcols := [Color(0.96, 0.46, 0.08), Color(0.96, 0.80, 0.14), Color(0.86, 0.16, 0.24), Color(0.18, 0.66, 0.32), Color(0.20, 0.52, 0.86)]
	for k in 28:
		var t := float(k) / 27.0
		var fx := lerpf(-8.4, 7.6, t)
		var sag := sin(t * PI) * 0.45
		var tri := CylinderMesh.new()
		tri.top_radius = 0.13
		tri.bottom_radius = 0.005
		tri.height = 0.25
		tri.radial_segments = 3
		_m(parent, tri, mats.cloth_mat(fcols[k % fcols.size()], 0.82), Vector3(fx, 4.24 - sag, 5.1), Vector3.ZERO, false)


func _build_neem_tree(parent: Node3D, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	parent.add_child(t)
	_solid_box(t, Vector3(0.55, 2.6, 0.55), null, Vector3(0, 1.3, 0))
	var m_bark: Material = mats.get_mat("wood_dark")
	# Flared roots + tapered main trunk splitting into 5 natural angled limbs!
	_m(t, _cyl(0.24, 0.36, 0.42), m_bark, Vector3(0, 0.21, 0), Vector3.ZERO, true)
	_m(t, _cyl(0.17, 0.26, 2.35), m_bark, Vector3(0, 1.38, 0), Vector3.ZERO, true)
	var limbs := [
		[Vector3(-0.42, 2.65, 0.18), Vector3(14, 0, 34), 1.35],
		[Vector3(0.45, 2.72, -0.16), Vector3(-12, 0, -36), 1.40],
		[Vector3(0.10, 2.68, 0.44), Vector3(36, 0, -8), 1.30],
		[Vector3(-0.18, 2.78, -0.40), Vector3(-32, 0, 14), 1.25],
		[Vector3(0.02, 2.95, 0.02), Vector3(4, 0, -6), 1.15],
	]
	for lb in limbs:
		_m(t, _cyl(0.065, 0.115, float(lb[2])), m_bark, lb[0], lb[1], true)
	# Lush multi-layered organic bumpy foliage canopy!
	var crown := Node3D.new()
	crown.position = Vector3(0, 2.75, 0)
	t.add_child(crown)
	var fmat: Material = mats.get_mat("foliage")
	var blob: ArrayMesh = models.get_organic_mesh("foliage_blob")
	var clusters := [
		[Vector3(0.0, 1.15, 0.0), Vector3(1.18, 1.05, 1.18), 0.0, true],
		[Vector3(-0.98, 0.55, 0.38), Vector3(0.95, 0.85, 0.92), 42.0, true],
		[Vector3(1.02, 0.62, -0.32), Vector3(0.98, 0.88, 0.94), 118.0, true],
		[Vector3(0.24, 0.52, 0.96), Vector3(0.92, 0.82, 0.90), 210.0, false],
		[Vector3(-0.36, 0.68, -0.92), Vector3(0.94, 0.86, 0.88), 295.0, false],
		[Vector3(-0.78, 1.05, -0.58), Vector3(0.84, 0.78, 0.84), 68.0, false],
		[Vector3(0.76, 1.08, 0.60), Vector3(0.82, 0.78, 0.82), 155.0, false],
		[Vector3(-0.22, 1.62, 0.14), Vector3(0.86, 0.72, 0.84), 320.0, false],
		[Vector3(0.46, 1.48, -0.34), Vector3(0.74, 0.68, 0.76), 12.0, false],
		[Vector3(-0.55, 0.25, 0.82), Vector3(0.68, 0.62, 0.68), 88.0, false],
		[Vector3(0.68, 0.28, 0.58), Vector3(0.66, 0.60, 0.66), 192.0, false],
	]
	for cl in clusters:
		var cm := _m(crown, blob, fmat, cl[0], Vector3(0, float(cl[2]), 0), bool(cl[3]))
		cm.scale = cl[1]
	tree_crowns.append(crown)


# =====================================================================
#  RAJU'S KIRANA STORE (WALKABLE SUPPLY SHOP)
# =====================================================================

func _build_kirana_store() -> void:
	var k := Node3D.new()
	k.name = "KiranaStore"
	k.position = Vector3(10.6, 0, -1.2)
	root.add_child(k)

	# Structure
	_solid_box(k, Vector3(4.2, 3.2, 0.25), mats.get_mat("plaster_ochre"), Vector3(0, 1.6, -2.0))
	_solid_box(k, Vector3(0.25, 3.2, 3.8), mats.get_mat("plaster_ochre"), Vector3(2.0, 1.6, -0.2))
	_solid_box(k, Vector3(0.25, 3.2, 3.8), mats.get_mat("plaster_ochre"), Vector3(-2.0, 1.6, -0.2))
	_m(k, _box(Vector3(4.6, 0.2, 4.6)), mats.get_mat("tin_roof"), Vector3(0, 3.25, -0.1), Vector3(5, 0, 0))
	# Striped green-yellow awning
	_m(k, _box(Vector3(4.5, 0.1, 1.4)), mats.color_mat(Color(0.18, 0.56, 0.30), 0.85), Vector3(0, 2.75, 2.0), Vector3(20, 0, 0))
	# Signboard
	_m(k, _box(Vector3(3.8, 0.65, 0.14)), mats.color_mat(Color(0.95, 0.80, 0.22), 0.5), Vector3(0, 3.35, 1.85))
	_lbl3d(k, "RAJU'S KIRANA & DAIRY", Vector3(0, 3.42, 1.94), 0.0055, Color(0.55, 0.08, 0.06), false, 4)
	_lbl3d(k, "Buy Milk, Tea & Snacks", Vector3(0, 3.16, 1.94), 0.0038, Color(0.15, 0.10, 0.05), false, 2)

	# Counter (interactable to open market!)
	_solid_box(k, Vector3(3.6, 0.95, 0.75), mats.get_mat("wood_warm"), Vector3(0, 0.475, 1.25), {"type": "kirana"})
	_lbl3d(k, "[E] Buy Supplies", Vector3(0, 1.65, 1.35), 0.0045, Color(1.0, 0.90, 0.42), true)

	# Stocked visual shelves inside Kirana store
	for sy in [1.0, 1.75, 2.45]:
		_m(k, _box(Vector3(3.4, 0.08, 0.45)), mats.get_mat("wood_dark"), Vector3(0, sy, -1.65))
		var cols := [Color(0.95, 0.95, 0.95), Color(0.85, 0.25, 0.2), Color(0.95, 0.78, 0.22), Color(0.25, 0.62, 0.35), Color(0.25, 0.48, 0.85)]
		for j in 8:
			_m(k, _box(Vector3(0.30, 0.34, 0.26)), mats.color_mat(cols[(j + int(sy * 3)) % cols.size()], 0.6), Vector3(-1.4 + j * 0.4, sy + 0.21, -1.65))

	# Friendly Kirana Shopkeeper standing behind counter
	var keeper_cfg := {
		"skin": Color(0.66, 0.47, 0.34), "hair": Color(0.15, 0.13, 0.12),
		"shirt": Color(0.92, 0.86, 0.72), "vest": Color(0.22, 0.42, 0.28),
		"pants": Color(0.25, 0.25, 0.28), "gender": "male", "mustache": true, "glasses": true,
	}
	kirana_keeper = Human.create(keeper_cfg, mats, 1.0)
	kirana_keeper.position = Vector3(0, 0, 0.25)
	k.add_child(kirana_keeper)
	_warm_light(k, Vector3(0, 2.7, 0.6), Color(1.0, 0.90, 0.65), 1.6, 8.0)


# =====================================================================
#  DELIVERY PALLET (OUTSIDE YOUR STALL)
# =====================================================================

func _build_delivery_pallet() -> void:
	crate_pallet_root = Node3D.new()
	crate_pallet_root.position = Vector3(-7.6, 0, 1.85)
	root.add_child(crate_pallet_root)
	# Wooden pallet
	_solid_box(crate_pallet_root, Vector3(1.5, 0.14, 1.2), mats.get_mat("wood_dark"), Vector3(0, 0.07, 0), {"type": "pallet"})
	crate_label = _lbl3d(crate_pallet_root, "Delivery Zone\n(Buy supplies at Kirana or [M])", Vector3(0, 1.25, 0), 0.0038, Color(1.0, 0.92, 0.65), true, 10, 9.5)


func refresh_delivery_crates(crates: Array) -> void:
	for cm in crate_meshes:
		if is_instance_valid(cm):
			cm.queue_free()
	crate_meshes.clear()
	for i in mini(crates.size(), 9):
		var c: Dictionary = crates[i]
		var box := Node3D.new()
		var col_i := i % 3
		var row_i := (i / 3) % 2
		var stack_i := i / 6
		box.position = Vector3(-0.42 + col_i * 0.42, 0.30 + stack_i * 0.34, -0.25 + row_i * 0.46)
		crate_pallet_root.add_child(box)
		_m(box, _box(Vector3(0.36, 0.30, 0.36)), mats.get_mat("crate"), Vector3.ZERO)
		# Colored label band showing what's inside
		var band_col := Color(0.95, 0.95, 0.95)
		match c["id"]:
			"milk": band_col = Color(0.30, 0.62, 0.95)
			"tea": band_col = Color(0.45, 0.25, 0.12)
			"sugar": band_col = Color(0.96, 0.94, 0.88)
			"ginger": band_col = Color(0.88, 0.70, 0.32)
			"elaichi": band_col = Color(0.42, 0.72, 0.34)
			"masala": band_col = Color(0.82, 0.28, 0.16)
			"biscuit", "samosa", "bun": band_col = Color(0.95, 0.72, 0.22)
			"kulhad": band_col = Color(0.72, 0.36, 0.20)
		_m(box, _box(Vector3(0.37, 0.09, 0.37)), mats.color_mat(band_col, 0.55), Vector3(0, 0.04, 0))
		crate_meshes.append(box)
	if crates.is_empty():
		crate_label.text = "Delivery Pallet\n(Empty)"
	else:
		var top_c: Dictionary = crates[0]
		crate_label.text = "Supply Crates: %d\n[E] Pick up %s (+%d)" % [crates.size(), top_c["name"], top_c["qty"]]


# =====================================================================
#  ZONE 0 — STARTER CHAI TAPRI CORE (ALWAYS UNLOCKED)
# =====================================================================

func _build_starter_shop() -> void:
	var s := Node3D.new()
	s.name = "StarterTapri"
	root.add_child(s)

	# Back wall of starter stall pushed cleanly back to Z = -4.35 for spacious interior walking!
	var bw_sb := _solid_box(s, Vector3(4.9, 3.1, 0.22), null, Vector3(0, 1.55, -4.35))
	starter_wall_mesh = _m(bw_sb, _box(Vector3(4.9, 3.1, 0.22)), mats.get_mat("plaster_teal"), Vector3.ZERO, Vector3.ZERO, true)
	# Starter canopy roof (hidden once full cafe is built, or in Top-Down cutaway POV!)
	cafe_roof_old = Node3D.new()
	s.add_child(cafe_roof_old)
	for px in [-2.35, 2.35]:
		_m(cafe_roof_old, _cyl(0.06, 0.07, 3.0), mats.get_mat("wood_dark"), Vector3(px, 1.5, -0.05))
	var r_starter := Node3D.new()
	cafe_roof_old.add_child(r_starter)
	roof_cutaway_nodes.append(r_starter)
	_m(r_starter, _box(Vector3(5.3, 0.14, 5.2)), mats.get_mat("tin_roof"), Vector3(0, 3.08, -2.15), Vector3(5, 0, 0))
	_m(r_starter, _box(Vector3(5.2, 0.08, 1.1)), mats.get_mat("canopy_stripes"), Vector3(0, 2.72, 0.75), Vector3(18, 0, 0))
	# Hand-painted starter signboard + festive Indian marigold garland (Toran) + Shubh Labh plaques!
	_m(r_starter, _box(Vector3(3.8, 0.64, 0.12)), mats.color_mat(Color(0.96, 0.76, 0.18), 0.55), Vector3(0, 3.24, 0.45))
	_m(r_starter, _box(Vector3(3.92, 0.08, 0.14)), mats.color_mat(Color(0.76, 0.14, 0.10), 0.6), Vector3(0, 3.56, 0.45))
	tapri_sign_label = _lbl3d(r_starter, "★ GARAM CHAI TAPRI ★", Vector3(0, 3.30, 0.54), 0.0052, Color(0.58, 0.08, 0.06), false, 4)
	_lbl3d(r_starter, "Cutting • Adrak • Elaichi • Masala", Vector3(0, 3.04, 0.54), 0.0030, Color(0.14, 0.10, 0.06), false, 2)
	# Auspicious red "Shubh" & "Labh" pillar plaques + hanging colorful snack packet ladi
	_lbl3d(cafe_roof_old, "SHUBH", Vector3(-2.34, 2.25, 0.06), 0.0026, Color(0.98, 0.30, 0.12), false, 4)
	_lbl3d(cafe_roof_old, "LABH", Vector3(2.34, 2.25, 0.06), 0.0026, Color(0.98, 0.30, 0.12), false, 4)
	var ladi_cols := [Color(0.92, 0.22, 0.18), Color(0.96, 0.78, 0.16), Color(0.18, 0.64, 0.34), Color(0.20, 0.50, 0.86)]
	for k in 7:
		_m(cafe_roof_old, _box(Vector3(0.15, 0.18, 0.04)), mats.color_mat(ladi_cols[k % 4], 0.6), Vector3(2.18, 2.48 - k * 0.21, 0.02))
	var m_marigold_o: Material = mats.color_mat(Color(0.96, 0.46, 0.08), 0.78)
	var m_marigold_y: Material = mats.color_mat(Color(0.98, 0.78, 0.12), 0.78)
	for g in 19:
		var gx := -2.25 + g * 0.25
		var sag := sin(float(g) / 18.0 * PI) * 0.24
		_m(r_starter, _sph(0.075), m_marigold_o if g % 2 == 0 else m_marigold_y, Vector3(gx, 2.74 - sag, 0.42), Vector3.ZERO, false)
	# Iconic red & blue sculpted plastic roadside tea stools (Modha) clear of the doorway!
	for st_i in [[Vector3(-3.35, 0, 1.05), Color(0.84, 0.18, 0.16)], [Vector3(-2.82, 0, 1.15), Color(0.18, 0.44, 0.82)]]:
		var sp: Vector3 = st_i[0]
		var sc: Color = st_i[1]
		var smat: Material = mats.color_mat(sc, 0.42)
		_solid_box(s, Vector3(0.42, 0.50, 0.42), null, sp + Vector3(0, 0.25, 0))
		_m(s, models.get_lathe_mesh("stool"), smat, sp)

	# ---- RED INDIAN LPG GAS CYLINDER WITH LABEL + RUBBER HOSE INTO STOVE #1! ----
	var lpg := Node3D.new()
	lpg.position = Vector3(-1.38, 0, -0.52)
	s.add_child(lpg)
	var m_lpg: Material = mats.color_mat(Color(0.78, 0.13, 0.11), 0.34, 0.30)
	_m(lpg, models.get_lathe_mesh("lpg_cylinder"), m_lpg, Vector3.ZERO, Vector3.ZERO, true)
	# Printed "DESI LPG GAS • 14.2 KG" cylinder label band facing cleanly toward stall!
	_m(lpg, _cyl(0.182, 0.182, 0.30), mats.get_mat("lpg_label"), Vector3(0, 0.30, 0), Vector3(0, 145, 0))
	_m(lpg, _cyl(0.032, 0.032, 0.10), mats.get_mat("brass"), Vector3(0, 0.68, 0))
	_m(lpg, _cyl(0.048, 0.048, 0.035), mats.color_mat(Color(0.16, 0.36, 0.68), 0.45), Vector3(0, 0.72, 0))
	# Curved black braided rubber LPG gas hose connecting regulator (0, 0.72, 0) -> Stove #1 (0.50, 1.03, 0.47)!
	var m_hose: Material = mats.color_mat(Color(0.12, 0.11, 0.10), 0.72)
	var hose_pts := [
		Vector3(0.04, 0.72, 0.02), Vector3(0.18, 0.76, 0.08),
		Vector3(0.32, 0.72, 0.18), Vector3(0.42, 0.84, 0.28),
		Vector3(0.47, 0.99, 0.38), Vector3(0.50, 1.03, 0.44),
	]
	for hi in hose_pts.size() - 1:
		var hp0: Vector3 = hose_pts[hi]
		var hp1: Vector3 = hose_pts[hi + 1]
		var hmid := (hp0 + hp1) * 0.5
		var hdiff := hp1 - hp0
		var hnode := Node3D.new()
		hnode.transform = Transform3D(Basis.looking_at(hdiff.normalized(), Vector3.UP), hmid)
		lpg.add_child(hnode)
		var hm := _m(hnode, _cyl(0.013, 0.013, hdiff.length() + 0.015), m_hose, Vector3.ZERO)
		hm.rotation_degrees = Vector3(90, 0, 0)
	_interact_trigger(lpg, Vector3(0.55, 0.85, 0.55), Vector3(0, 0.42, 0), {"type": "lpg"})
	lpg_label = _lbl3d(lpg, "LPG Gas: 100%", Vector3(0, 0.94, 0), 0.0022, Color(1.0, 0.88, 0.55), true, 8, 3.6)

	# ---- DIWALI FAIRY LIGHTS & SCULPTED BRASS DIYAS (Upgrade / Festival decoration!) ----
	diwali_deco_root = Node3D.new()
	s.add_child(diwali_deco_root)
	upgrade_props["diwali_lights"] = diwali_deco_root
	var bcols := [Color(1.0, 0.82, 0.22), Color(1.0, 0.42, 0.12), Color(1.0, 0.95, 0.55), Color(0.98, 0.28, 0.36)]
	for k in 25:
		var fx := -6.2 + k * 0.52
		var sag := absf(sin(float(k) * 0.65)) * 0.26
		var bm := _m(diwali_deco_root, _sph(0.055), mats.color_mat(bcols[k % bcols.size()], 0.2, 0.0, bcols[k % bcols.size()], 1.8), Vector3(fx, 2.95 - sag, 0.52))
		diwali_bulbs.append(bm)
	# Sculpted brass/clay Diyas with warm glowing flames along the counter front edge!
	for dx in [-1.15, 0.10, 1.45, 2.20]:
		_m(diwali_deco_root, models.get_lathe_mesh("diya"), mats.get_mat("brass"), Vector3(dx, 0.98, 0.28))
		_m(diwali_deco_root, _sph(0.025), mats.get_mat("neon_warm"), Vector3(dx, 1.03, 0.28))
	# Framed vintage hand-painted Indian wall poster ("GARAM MASALA CHAI - CHAI PE CHARCHA!")
	_m(s, _box(Vector3(0.78, 0.98, 0.035)), mats.get_mat("wood_dark"), Vector3(1.55, 2.15, -4.21))
	_m(s, _quad(0.70, 0.90), mats.get_mat("poster_chai"), Vector3(1.55, 2.15, -4.188))

	# Live Working Analog Indian Shop Wall Clock!
	var clk := Node3D.new()
	clk.position = Vector3(-1.55, 2.32, -4.20)
	s.add_child(clk)
	_m(clk, _cyl(0.24, 0.24, 0.05), mats.get_mat("wood_dark"), Vector3.ZERO, Vector3(90, 0, 0))
	_m(clk, _cyl(0.20, 0.20, 0.056), mats.color_mat(Color(0.98, 0.96, 0.90), 0.4), Vector3.ZERO, Vector3(90, 0, 0))
	for htick in 12:
		var ang := float(htick) * TAU / 12.0
		_m(clk, _box(Vector3(0.014, 0.032, 0.01)), mats.color_mat(Color(0.12, 0.10, 0.08), 0.5), Vector3(sin(ang) * 0.16, cos(ang) * 0.16, 0.032), Vector3(0, 0, -rad_to_deg(ang)))
	clock_hour_hand = Node3D.new()
	clock_hour_hand.position = Vector3(0, 0, 0.036)
	clk.add_child(clock_hour_hand)
	_m(clock_hour_hand, _box(Vector3(0.018, 0.10, 0.008)), mats.color_mat(Color(0.1, 0.08, 0.06), 0.5), Vector3(0, 0.045, 0))
	clock_min_hand = Node3D.new()
	clock_min_hand.position = Vector3(0, 0, 0.042)
	clk.add_child(clock_min_hand)
	_m(clock_min_hand, _box(Vector3(0.012, 0.145, 0.008)), mats.color_mat(Color(0.75, 0.14, 0.12), 0.5), Vector3(0, 0.068, 0))

	# Hanging Steel Utensil Rail (Tea Strainer / Chhanni + Brass Ladle)
	_m(s, _cyl(0.012, 0.012, 1.15), mats.get_mat("steel"), Vector3(-1.45, 1.80, -4.18), Vector3(0, 0, 90))
	_m(s, _cyl(0.065, 0.045, 0.05), mats.get_mat("steel"), Vector3(-1.68, 1.56, -4.16), Vector3(90, 0, 0))
	_m(s, _box(Vector3(0.018, 0.16, 0.012)), mats.get_mat("steel_dark"), Vector3(-1.68, 1.68, -4.16))
	_m(s, _sph(0.055), mats.get_mat("brass"), Vector3(-1.26, 1.52, -4.16))
	_m(s, _box(Vector3(0.018, 0.22, 0.012)), mats.get_mat("brass"), Vector3(-1.26, 1.66, -4.16))

	# Reusable 3D Particle Bursts (Soap Suds + Golden Coin Sparkles!)
	soap_burst = _make_burst(s, Color(0.92, 0.98, 1.0, 0.85), 0.045, 14)
	coin_burst = _make_burst(s, Color(1.0, 0.84, 0.22, 1.0), 0.05, 18)

	# Hanging tungsten bulb inside starter stall (moves under cafe roof when upgraded)
	_m(r_starter, _cyl(0.012, 0.012, 0.55), mats.get_mat("steel_dark"), Vector3(0, 2.75, -1.7))
	_m(r_starter, _sph(0.09), mats.get_mat("bulb_warm"), Vector3(0, 2.46, -1.7), Vector3.ZERO, false)
	_warm_light(s, Vector3(0, 2.35, -1.7), Color(1.0, 0.85, 0.52), 1.9, 9.0)

	# Chalkboard Menu on back wall (textured dusty slate + teak chalk ledge!)
	_m(s, _box(Vector3(1.58, 1.12, 0.055)), mats.get_mat("wood_warm"), Vector3(-0.15, 2.15, -4.21))
	_m(s, _quad(1.44, 0.98), mats.get_mat("chalkboard_bg"), Vector3(-0.15, 2.15, -4.178))
	_m(s, _box(Vector3(1.54, 0.04, 0.10)), mats.get_mat("wood_dark"), Vector3(-0.15, 1.59, -4.16))
	_m(s, _cyl(0.008, 0.008, 0.065), mats.color_mat(Color(0.96, 0.95, 0.92), 0.9), Vector3(-0.52, 1.62, -4.14), Vector3(0, 0, 90))
	menu_label = _lbl3d(s, "CHAI MENU", Vector3(-0.15, 2.18, -4.155), 0.0021, Color(0.96, 0.94, 0.85), false, 3)

	# Front Serving Counter — wide, effortless 1.10m walkout doorway on the left (X = -2.38..-1.28)!
	_solid_box(s, Vector3(3.66, 0.94, 0.72), mats.get_mat("wood_warm"), Vector3(0.55, 0.47, -0.05))
	_m(s, _box(Vector3(3.72, 0.06, 0.78)), mats.get_mat("marble"), Vector3(0.55, 0.95, -0.05))

	# ---- STOVE #1 (Index 0) on Starter Counter ----
	_build_stove(s, 0, Vector3(-0.88, 0.98, -0.05))

	# ---- GLASS RACK (Chhikka) on Starter Counter ----
	var rack := Node3D.new()
	rack.position = Vector3(0.55, 0.98, -0.05)
	s.add_child(rack)
	_m(rack, _box(Vector3(0.76, 0.03, 0.34)), mats.get_mat("steel"), Vector3(0, 0.015, 0))
	_m(rack, _box(Vector3(0.76, 0.03, 0.34)), mats.get_mat("steel"), Vector3(0, 0.19, 0))
	for rx in [-0.36, 0.36]:
		for rz in [-0.15, 0.15]:
			_m(rack, _cyl(0.012, 0.012, 0.38), mats.get_mat("steel"), Vector3(rx, 0.19, rz))
	_interact_trigger(rack, Vector3(0.80, 0.45, 0.45), Vector3(0, 0.22, 0), {"type": "rack"})
	_lbl3d(rack, "Glass Rack", Vector3(0, 0.50, 0), 0.0024, Color(0.86, 0.95, 1.0), true, 8, 3.4)
	for g in 18:
		var row := g / 9
		var col := g % 9
		var gx := -0.30 + col * 0.075
		var gy := 0.028 + row * 0.175
		var gm := _m(rack, models.get_lathe_mesh("cutting_glass"), mats.glass_mat(), Vector3(gx, gy, 0.0))
		glass_rack_meshes.append(gm)

	# ---- KULHAD STACK (sculpted flared clay kulhads!) ----
	var kr := Node3D.new()
	kr.position = Vector3(1.18, 0.98, -0.05)
	s.add_child(kr)
	upgrade_props["kulhad"] = kr
	_interact_trigger(kr, Vector3(0.36, 0.40, 0.36), Vector3(0, 0.18, 0), {"type": "kulhad_stack"})
	_lbl3d(kr, "Kulhad", Vector3(0, 0.46, 0), 0.0030, Color(0.96, 0.72, 0.48), true, 10, 3.8)
	for k in 8:
		var km := _m(kr, models.get_lathe_mesh("kulhad"), mats.get_mat("kulhad"), Vector3(-0.06 + (k % 2) * 0.12, 0.0 + (k / 2) * 0.056, 0))
		kulhad_meshes.append(km)

	# ---- DIRTY GLASS RETURN TRAY (Front right of counter) ----
	var dt := Node3D.new()
	dt.position = Vector3(1.85, 0.98, 0.05)
	s.add_child(dt)
	_m(dt, _box(Vector3(0.48, 0.035, 0.38)), mats.get_mat("steel_dark"), Vector3(0, 0.018, 0))
	_interact_trigger(dt, Vector3(0.54, 0.35, 0.44), Vector3(0, 0.16, 0), {"type": "dirty_tray"})
	tray_label = _lbl3d(dt, "Return Tray", Vector3(0, 0.40, 0), 0.0022, Color(1.0, 0.78, 0.55), true, 8, 3.4)
	for d in 6:
		var dm := _m(dt, models.get_lathe_mesh("cutting_glass"), mats.color_mat(Color(0.55, 0.42, 0.30, 0.85), 0.4), Vector3(-0.14 + (d % 3) * 0.14, 0.035, -0.07 + (d / 3) * 0.14))
		dirty_tray_meshes.append(dm)

	# ---- PARLE-G BISCUIT JAR on counter (printed biscuit wrappers inside glass!) ----
	var bj := Node3D.new()
	bj.position = Vector3(-0.18, 0.98, 0.06)
	s.add_child(bj)
	upgrade_props["biscuit_jar"] = bj
	_m(bj, _cyl(0.13, 0.13, 0.32), mats.glass_mat(Color(0.88, 0.96, 1.0, 0.26)), Vector3(0, 0.16, 0))
	_m(bj, _cyl(0.135, 0.135, 0.04), mats.color_mat(Color(0.82, 0.18, 0.16), 0.36), Vector3(0, 0.33, 0))
	var b_meshes: Array[MeshInstance3D] = []
	for k in 5:
		b_meshes.append(_m(bj, _box(Vector3(0.135, 0.044, 0.092)), mats.get_mat("parleg_pack"), Vector3(0, 0.042 + k * 0.052, 0), Vector3(0, k * 14.0, 0)))
	_interact_trigger(bj, Vector3(0.34, 0.42, 0.34), Vector3(0, 0.20, 0), {"type": "snack", "id": "biscuit"})
	var blbl := _lbl3d(bj, "Parle-G", Vector3(0, 0.50, 0), 0.0028, Color(1.0, 0.90, 0.45), true, 10, 3.8)
	snack_visuals["biscuit"] = {"root": bj, "meshes": b_meshes, "label": blbl}

	# ---- UPI QR SOUNDBOX (crisp printed QR standee) & VINTAGE RADIO (upgrades) ----
	var upi := Node3D.new()
	upi.position = Vector3(-0.55, 0.98, 0.22)
	s.add_child(upi)
	upgrade_props["upi"] = upi
	_m(upi, _box(Vector3(0.17, 0.025, 0.09)), mats.color_mat(Color(0.10, 0.44, 0.78), 0.35), Vector3(0, 0.012, 0))
	_m(upi, _box(Vector3(0.16, 0.22, 0.024)), mats.color_mat(Color(0.12, 0.52, 0.85), 0.32), Vector3(0, 0.12, 0), Vector3(-14, 0, 0))
	_m(upi, _quad(0.145, 0.205), mats.get_mat("upi_qr"), Vector3(0, 0.122, 0.014), Vector3(-14, 0, 0))
	_lbl3d(upi, "UPI QR", Vector3(0, 0.28, 0), 0.0022, Color(0.55, 0.92, 1.0), true, 10, 3.4)

	var rad := Node3D.new()
	rad.position = Vector3(-0.55, 0.98, -0.25)
	s.add_child(rad)
	upgrade_props["radio"] = rad
	_m(rad, _box(Vector3(0.28, 0.18, 0.12)), mats.get_mat("wood_dark"), Vector3(0, 0.09, 0))
	_m(rad, _box(Vector3(0.14, 0.10, 0.125)), mats.get_mat("brass"), Vector3(-0.04, 0.09, 0))
	_m(rad, _cyl(0.005, 0.005, 0.36), mats.get_mat("steel"), Vector3(0.10, 0.30, 0), Vector3(0, 0, -18))

	# ---- BACK WALL PREP STATIONS (aligned cleanly along spacious back wall Z = -3.75!) ----
	# 1. MILK FRIDGE / COOLER (real 5-sided open-front glass cabinet showing LED-lit Taaza Milk pouches!)
	var fr := Node3D.new()
	fr.position = Vector3(-1.92, 0, -3.78)
	s.add_child(fr)
	var m_fr_body: Material = mats.color_mat(Color(0.90, 0.93, 0.96), 0.26, 0.16)
	var m_fr_in: Material = mats.color_mat(Color(0.82, 0.89, 0.94), 0.38)
	# Invisible solid collision box for walking & [E] interaction
	_solid_box(fr, Vector3(0.84, 1.48, 0.68), null, Vector3(0, 0.74, 0), {"type": "fridge"})
	# 5-sided hollow cooler shell: bottom base, top header, back wall, left & right walls!
	_m(fr, _box(Vector3(0.84, 0.34, 0.68)), m_fr_body, Vector3(0, 0.17, 0))
	_m(fr, _box(Vector3(0.84, 0.18, 0.68)), m_fr_body, Vector3(0, 1.39, 0), Vector3.ZERO, true)
	_m(fr, _box(Vector3(0.84, 1.00, 0.14)), m_fr_body, Vector3(0, 0.84, -0.27))
	_m(fr, _box(Vector3(0.08, 1.00, 0.68)), m_fr_body, Vector3(-0.38, 0.84, 0))
	_m(fr, _box(Vector3(0.08, 1.00, 0.68)), m_fr_body, Vector3(0.38, 0.84, 0))
	# Cool LED interior backing, top light bar & wire shelves
	_m(fr, _box(Vector3(0.66, 0.92, 0.02)), m_fr_in, Vector3(0, 0.84, -0.18))
	_m(fr, _box(Vector3(0.62, 0.028, 0.06)), mats.color_mat(Color(0.88, 0.97, 1.0), 0.2, 0.0, Color(0.82, 0.96, 1.0), 1.8), Vector3(0, 1.28, 0.12))
	for rsy in [0.42, 0.82]:
		_m(fr, _box(Vector3(0.66, 0.018, 0.42)), mats.get_mat("steel"), Vector3(0, rsy, 0.05))
	for k in 6:
		var mx := -0.20 + (k % 3) * 0.20
		var my := 0.54 + (k / 3) * 0.40
		var mm := _m(fr, _box(Vector3(0.16, 0.22, 0.10)), mats.color_mat(Color(0.95, 0.97, 0.99), 0.28), Vector3(mx, my, 0.12))
		_m(mm, _quad(0.155, 0.215), mats.get_mat("milk_pouch"), Vector3(0, 0, 0.052))
		fridge_milk_meshes.append(mm)
	# Clear framed glass cooler door + chrome vertical handle
	_m(fr, _box(Vector3(0.68, 0.96, 0.02)), mats.glass_mat(Color(0.82, 0.94, 1.0, 0.20)), Vector3(0, 0.84, 0.33))
	_m(fr, _cyl(0.014, 0.014, 0.44), mats.get_mat("steel"), Vector3(0.34, 0.86, 0.37))
	_lbl3d(fr, "Milk Fridge", Vector3(0, 1.72, 0.2), 0.0028, Color(0.78, 0.92, 1.0), true, 8, 3.8)

	# 2. WATER TAP & SCULPTED 2-TIER INDIAN STEEL WATER FILTER DRUM
	var wt := Node3D.new()
	wt.position = Vector3(-1.14, 0, -3.82)
	s.add_child(wt)
	_solid_box(wt, Vector3(0.58, 0.82, 0.58), mats.get_mat("wood_warm"), Vector3(0, 0.41, 0), {"type": "ingredient", "id": "water"})
	_m(wt, models.get_lathe_mesh("water_filter"), mats.get_mat("steel"), Vector3(0, 0.82, 0), Vector3.ZERO, true)
	_m(wt, _cyl(0.016, 0.016, 0.12), mats.get_mat("brass"), Vector3(0, 0.94, 0.21), Vector3(90, 0, 0))
	_m(wt, _cyl(0.012, 0.012, 0.05), mats.get_mat("brass"), Vector3(0, 0.92, 0.26))
	_lbl3d(wt, "Water Tap\n(Free)", Vector3(0, 1.66, 0.1), 0.0034, Color(0.55, 0.86, 1.0), true, 10, 4.2)

	# 3. SPICE & TEA SHELF (Tea Patti, Sugar, Adrak, Elaichi, Masala, Besan Batter)
	var sh := Node3D.new()
	sh.position = Vector3(0.18, 0, -3.82)
	s.add_child(sh)
	_solid_box(sh, Vector3(1.96, 0.86, 0.58), mats.get_mat("wood_warm"), Vector3(0, 0.43, 0))
	_m(sh, _box(Vector3(2.02, 0.05, 0.64)), mats.get_mat("wood_dark"), Vector3(0, 0.88, 0))
	var shelf_items := [
		["tea", "Tea Patti", Color(0.32, 0.18, 0.10), -0.80],
		["sugar", "Sugar", Color(0.95, 0.94, 0.90), -0.48],
		["ginger", "Adrak", Color(0.84, 0.66, 0.34), -0.16],
		["elaichi", "Elaichi", Color(0.42, 0.68, 0.32), 0.16],
		["masala", "Masala", Color(0.78, 0.26, 0.16), 0.48],
		["batter", "Besan Batter", Color(0.94, 0.78, 0.26), 0.80],
	]
	for si in shelf_items:
		var id: String = si[0]
		var snode := Node3D.new()
		snode.position = Vector3(si[3], 0.90, 0.0)
		sh.add_child(snode)
		var col: Color = si[2]
		var jar_mat: Material = mats.get_mat("brass") if id == "masala" else (mats.get_mat("steel") if id == "batter" else mats.glass_mat(Color(0.9, 0.95, 1.0, 0.35)))
		_m(snode, _cyl(0.10, 0.095, 0.24), jar_mat, Vector3(0, 0.12, 0))
		var fill := _m(snode, _cyl(0.088, 0.085, 0.18), mats.color_mat(col, 0.72), Vector3(0, 0.10, 0))
		_m(snode, _cyl(0.105, 0.105, 0.04), mats.color_mat(col.darkened(0.25), 0.45), Vector3(0, 0.25, 0))
		_interact_trigger(snode, Vector3(0.30, 0.44, 0.44), Vector3(0, 0.20, 0), {"type": "ingredient", "id": id})
		var lbl := _lbl3d(snode, si[1], Vector3(0, 0.44, 0.04), 0.0026, Color(1.0, 0.94, 0.80), true, 10, 3.8)
		shelf_visuals[id] = {"root": snode, "fill": fill, "label": lbl}
		if id == "masala":
			upgrade_props["masala_dabba"] = snode
		elif id == "batter":
			upgrade_props["batter_bowl"] = snode

	# 4. WASHING TUB & BLUE WATER DRUM (tucked neatly against back-right wall so hallway stays 100% open!)
	var sk := Node3D.new()
	sk.position = Vector3(1.82, 0, -3.76)
	s.add_child(sk)
	_solid_box(sk, Vector3(1.02, 0.78, 0.68), mats.get_mat("steel"), Vector3(0, 0.39, 0), {"type": "sink"})
	# Water basin top (animated rippling water shader!)
	_m(sk, _box(Vector3(0.88, 0.06, 0.56)), mats.get_mat("water"), Vector3(0, 0.77, 0))
	# Blue water drum tucked beside right end of sink
	_m(sk, _cyl(0.22, 0.22, 0.88), mats.color_mat(Color(0.14, 0.42, 0.78), 0.45), Vector3(0.42, 0.44, -0.18))
	_m(sk, _box(Vector3(0.18, 0.05, 0.05)), mats.get_mat("steel"), Vector3(0.26, 0.92, -0.18))
	# Foam bubbles when scrubbing
	sink_foam = _m(sk, _sph(0.20), mats.color_mat(Color(0.96, 0.98, 1.0, 0.82), 0.3), Vector3(-0.04, 0.82, 0.0))
	sink_foam.scale = Vector3(1.5, 0.35, 1.1)
	sink_foam.visible = false
	for k in 6:
		var dm := _m(sk, _cyl(0.028, 0.021, 0.09), mats.color_mat(Color(0.55, 0.40, 0.28, 0.85), 0.4), Vector3(-0.32 + (k % 3) * 0.22, 0.81, -0.10 + (k / 3) * 0.20))
		sink_dirty_meshes.append(dm)
	sink_label = _lbl3d(sk, "Washing Sink\n0 dirty", Vector3(0, 1.38, 0), 0.0034, Color(0.72, 0.92, 1.0), true, 10, 4.2)

	# Chotu Helper standing right in front of sink facing the basin!
	var chotu_cfg := {
		"skin": Color(0.64, 0.45, 0.32), "hair": Color(0.08, 0.07, 0.06),
		"shirt": Color(0.92, 0.48, 0.18), "pants": Color(0.22, 0.24, 0.32),
		"gender": "male", "acc": "cap", "gamchha": true,
	}
	chotu_node = Human.create(chotu_cfg, mats, 0.84)
	chotu_node.position = Vector3(1.78, 0, -3.10)
	chotu_node.rotation_degrees.y = 180.0
	s.add_child(chotu_node)
	upgrade_props["helper"] = chotu_node


func _build_stove(parent: Node3D, idx: int, pos: Vector3) -> void:
	var st := Node3D.new()
	st.position = pos
	parent.add_child(st)
	# Gas stove body + stainless drip ring + 4-prong cast-iron pot support bars!
	_m(st, _box(Vector3(0.64, 0.11, 0.56)), mats.get_mat("steel_dark"), Vector3(0, 0.055, 0))
	_m(st, _cyl(0.21, 0.22, 0.015), mats.get_mat("steel"), Vector3(0, 0.112, 0))
	_m(st, _cyl(0.15, 0.17, 0.028), mats.get_mat("brass"), Vector3(0, 0.122, 0))
	for p_ang in [0.0, 45.0, 90.0, 135.0]:
		_m(st, _box(Vector3(0.42, 0.018, 0.022)), mats.get_mat("iron"), Vector3(0, 0.132, 0), Vector3(0, p_ang, 0))
	# Red gas regulator knob & steel bezel
	_m(st, _cyl(0.032, 0.032, 0.015), mats.get_mat("steel"), Vector3(-0.22, 0.055, 0.282), Vector3(90, 0, 0))
	_m(st, _cyl(0.022, 0.024, 0.04), mats.color_mat(Color(0.82, 0.16, 0.14), 0.32), Vector3(-0.22, 0.055, 0.296), Vector3(90, 0, 0))
	# Glowing blue gas flame ring
	var flame := _m(st, _cyl(0.15, 0.17, 0.06), mats.get_mat("flame_blue"), Vector3(0, 0.14, 0), Vector3.ZERO, false)
	flame.visible = false
	# Sculpted stainless steel Indian Patila / Chai Kettle (supports custom .glb override!)
	var pot: Node3D
	var custom_pot: Node3D = models.try_load_glb("kettle")
	if custom_pot:
		custom_pot.position = Vector3(0, 0.14, 0)
		st.add_child(custom_pot)
		pot = custom_pot
	else:
		pot = _m(st, models.get_lathe_mesh("patila"), mats.get_mat("steel"), Vector3(0, 0.135, 0))
	# Long wooden handle
	_m(st, _box(Vector3(0.28, 0.035, 0.04)), mats.get_mat("wood_dark"), Vector3(0.30, 0.34, 0), Vector3(0, 0, 12))
	# Visible Golden Chai Pouring Stream (shown when pouring into glass!)
	var pour_stream := _m(st, _cyl(0.014, 0.009, 0.28), mats.color_mat(Color(0.78, 0.48, 0.22), 0.25), Vector3(-0.18, 0.22, -0.14), Vector3(14, 0, -18))
	pour_stream.visible = false
	# Dynamic liquid inside kettle (animated boiling shader!)
	var liq_mat: ShaderMaterial = mats.make_boil_shader(Color(0.55, 0.75, 0.95))
	var lmesh := CylinderMesh.new()
	lmesh.top_radius = 0.175
	lmesh.bottom_radius = 0.165
	lmesh.height = 0.03
	lmesh.radial_segments = 24
	lmesh.rings = 4
	var liquid := _m(st, lmesh, liq_mat, Vector3(0, 0.34, 0), Vector3.ZERO, false)
	liquid.visible = false
	# Rising Wispy 3D Steam Billboards!
	var steam := _make_steam_emitter(st, Vector3(0, 0.40, 0), 9)

	var lbl := _lbl3d(st, "Kettle %d: Empty" % (idx + 1), Vector3(0, 0.62, 0), 0.0025, Color(1, 0.96, 0.85), true, 8, 4.0)
	_interact_trigger(st, Vector3(0.70, 0.62, 0.64), Vector3(0, 0.28, 0), {"type": "stove", "index": idx})

	while stove_nodes.size() <= idx:
		stove_nodes.append({})
	stove_nodes[idx] = {
		"root": st,
		"pot": pot,
		"liquid": liquid,
		"liq_mat": liq_mat,
		"flame": flame,
		"pour_stream": pour_stream,
		"steam": steam,
		"label": lbl,
	}


# =====================================================================
#  LOCKED SPACE EXPANSION ZONE 1: SEATING PATIO & SNACK WING (RIGHT)
# =====================================================================

func _build_zone1_patio() -> void:
	# ---- LOCKED BARRICADE ----
	var lk := Node3D.new()
	lk.name = "Zone1_Locked"
	root.add_child(lk)
	zone_locked_nodes[1] = lk
	# Physical barrier walls sealing X = +2.45..+6.8
	_solid_box(lk, Vector3(0.18, 2.2, 5.1), mats.get_mat("caution"), Vector3(2.50, 1.1, -1.9), {"type": "unlock_zone", "zone": 1})
	_solid_box(lk, Vector3(4.3, 1.4, 0.18), mats.get_mat("caution"), Vector3(4.65, 0.7, 0.55), {"type": "unlock_zone", "zone": 1})
	# Wooden posts & giant glowing padlock sign
	for px in [2.55, 4.65, 6.70]:
		_m(lk, _box(Vector3(0.16, 1.9, 0.16)), mats.get_mat("wood_dark"), Vector3(px, 0.95, 0.55))
	_m(lk, _box(Vector3(1.8, 0.95, 0.12)), mats.color_mat(Color(0.14, 0.10, 0.08), 0.6), Vector3(4.5, 1.75, 0.65))
	_lbl3d(lk, "LOCKED SPACE\nSeating Patio & Snack Wing\n[E] Unlock - Rs 600", Vector3(4.5, 1.78, 0.75), 0.0042, Color(1.0, 0.82, 0.30), false, 8)
	_lbl3d(lk, "LOCKED WING\n[E] Unlock - Rs 600", Vector3(2.38, 1.65, -1.2), 0.0038, Color(1.0, 0.82, 0.30), true, 10, 4.5)

	# ---- UNLOCKED PATIO & SNACK WING ----
	var ul := Node3D.new()
	ul.name = "Zone1_Unlocked"
	root.add_child(ul)
	zone_unlocked_nodes[1] = ul

	# Solid right outer pillar + back wall of Patio
	_solid_box(ul, Vector3(4.4, 3.1, 0.22), mats.get_mat("plaster_ochre"), Vector3(4.6, 1.55, -4.35))
	_solid_box(ul, Vector3(0.22, 3.1, 4.4), mats.get_mat("plaster_ochre"), Vector3(6.75, 1.55, -2.15))
	var r_patio := Node3D.new()
	ul.add_child(r_patio)
	roof_cutaway_nodes.append(r_patio)
	_m(r_patio, _box(Vector3(4.6, 0.12, 5.1)), mats.get_mat("tin_roof"), Vector3(4.6, 3.05, -2.1), Vector3(4, 0, 0))
	_m(ul, _cyl(0.06, 0.07, 3.0), mats.get_mat("wood_dark"), Vector3(6.72, 1.5, -0.05))
	# Snack Display Counter
	_solid_box(ul, Vector3(3.9, 0.94, 0.72), mats.get_mat("wood_warm"), Vector3(4.5, 0.47, -0.05))
	_m(ul, _box(Vector3(3.96, 0.06, 0.78)), mats.get_mat("marble"), Vector3(4.5, 0.95, -0.05))
	_warm_light(ul, Vector3(4.5, 2.4, -0.8), Color(1.0, 0.84, 0.50), 1.5, 8.0)

	# ---- MUMBAI VADA PAV GLASS SHOWCASE (Zone 1 Snack Wing) ----
	var vp := Node3D.new()
	vp.position = Vector3(2.86, 0.98, -0.05)
	ul.add_child(vp)
	upgrade_props["vada_pav_stand"] = vp
	_m(vp, _box(Vector3(0.68, 0.42, 0.44)), mats.glass_mat(Color(0.95, 0.94, 0.88, 0.28)), Vector3(0, 0.21, 0))
	_m(vp, _box(Vector3(0.70, 0.04, 0.46)), mats.get_mat("steel"), Vector3(0, 0.02, 0))
	var vp_meshes: Array[MeshInstance3D] = []
	for k in 4:
		var vx := -0.15 + (k % 2) * 0.30
		var vz := -0.08 + (k / 2) * 0.16
		var bun := _m(vp, _box(Vector3(0.16, 0.11, 0.14)), mats.color_mat(Color(0.88, 0.66, 0.34), 0.78), Vector3(vx, 0.10, vz))
		_m(bun, _sph(0.052), mats.color_mat(Color(0.86, 0.50, 0.12), 0.72), Vector3(0, 0.0, 0.03))
		_m(bun, _cyl(0.010, 0.006, 0.09), mats.color_mat(Color(0.18, 0.68, 0.20), 0.55), Vector3(0.06, 0.06, 0.02), Vector3(0, 0, 55))
		vp_meshes.append(bun)
	_interact_trigger(vp, Vector3(0.74, 0.52, 0.52), Vector3(0, 0.24, 0), {"type": "snack", "id": "vada_pav"})
	var vplbl := _lbl3d(vp, "Vada Pav", Vector3(0, 0.58, 0), 0.0032, Color(1.0, 0.88, 0.46), true, 10, 4.2)
	snack_visuals["vada_pav"] = {"root": vp, "meshes": vp_meshes, "label": vplbl}

	# Glass Samosa Warmer (upgrade inside Zone 1)
	var sm := Node3D.new()
	sm.position = Vector3(3.82, 0.98, -0.05)
	ul.add_child(sm)
	upgrade_props["samosa_stand"] = sm
	_m(sm, _box(Vector3(0.76, 0.46, 0.44)), mats.glass_mat(Color(0.95, 0.92, 0.82, 0.28)), Vector3(0, 0.23, 0))
	_m(sm, _box(Vector3(0.78, 0.04, 0.46)), mats.get_mat("steel"), Vector3(0, 0.02, 0))
	_m(sm, _box(Vector3(0.78, 0.04, 0.46)), mats.get_mat("brass"), Vector3(0, 0.47, 0))
	var sm_meshes: Array[MeshInstance3D] = []
	for k in 6:
		var sx := -0.22 + (k % 3) * 0.22
		var sz := -0.08 + (k / 3) * 0.16
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.075
		cone.height = 0.11
		cone.radial_segments = 4
		sm_meshes.append(_m(sm, cone, mats.color_mat(Color(0.86, 0.56, 0.18), 0.75), Vector3(sx, 0.10, sz)))
	_interact_trigger(sm, Vector3(0.82, 0.55, 0.54), Vector3(0, 0.26, 0), {"type": "snack", "id": "samosa"})
	var slbl := _lbl3d(sm, "Hot Samosas", Vector3(0, 0.64, 0), 0.0032, Color(1.0, 0.86, 0.42), true, 10, 4.2)
	snack_visuals["samosa"] = {"root": sm, "meshes": sm_meshes, "label": slbl}

	# Bun Maska Grill & Counter (upgrade inside Zone 1/2)
	var bm := Node3D.new()
	bm.position = Vector3(4.92, 0.98, -0.05)
	ul.add_child(bm)
	upgrade_props["bun_maska"] = bm
	_m(bm, _box(Vector3(0.72, 0.05, 0.44)), mats.get_mat("wood_dark"), Vector3(0, 0.025, 0))
	var bm_meshes: Array[MeshInstance3D] = []
	for k in 4:
		var bx := -0.16 + (k % 2) * 0.32
		var bz := -0.08 + (k / 2) * 0.18
		var bun := _m(bm, _sph(0.085), mats.color_mat(Color(0.84, 0.58, 0.28), 0.75), Vector3(bx, 0.09, bz))
		bun.scale = Vector3(1.15, 0.68, 1.0)
		bm_meshes.append(bun)
	_interact_trigger(bm, Vector3(0.78, 0.45, 0.52), Vector3(0, 0.22, 0), {"type": "snack", "id": "bun_maska"})
	var blbl := _lbl3d(bm, "Bun Maska", Vector3(0, 0.48, 0), 0.0032, Color(1.0, 0.92, 0.60), true, 10, 4.2)
	snack_visuals["bun_maska"] = {"root": bm, "meshes": bm_meshes, "label": blbl}

	# ---- STEAMING SCULPTED BRASS INDORI POHA HANDI (Zone 1 Snack Wing) ----
	var ph := Node3D.new()
	ph.position = Vector3(5.96, 0.98, -0.05)
	ul.add_child(ph)
	upgrade_props["poha_handi"] = ph
	_m(ph, models.get_lathe_mesh("handi"), mats.get_mat("brass"), Vector3(0, 0.0, 0))
	var ph_meshes: Array[MeshInstance3D] = []
	var poha_m := _m(ph, _cyl(0.25, 0.24, 0.04), mats.color_mat(Color(0.95, 0.80, 0.18), 0.82), Vector3(0, 0.24, 0))
	for k in 5:
		_m(poha_m, _sph(0.022), mats.color_mat(Color(0.18, 0.64, 0.22), 0.8), Vector3(-0.12 + k * 0.06, 0.025, sin(k * 2.1) * 0.1))
	ph_meshes.append(poha_m)
	var ph_steam := _make_steam_emitter(ph, Vector3(0, 0.30, 0), 8)
	ph_steam.emitting = true
	_interact_trigger(ph, Vector3(0.68, 0.48, 0.62), Vector3(0, 0.22, 0), {"type": "snack", "id": "poha"})
	var phlbl := _lbl3d(ph, "Indori Poha", Vector3(0, 0.56, 0), 0.0032, Color(1.0, 0.94, 0.42), true, 10, 4.2)
	snack_visuals["poha"] = {"root": ph, "meshes": ph_meshes, "label": phlbl}

	# Ceiling Fan upgrade prop
	var fan := Node3D.new()
	fan.position = Vector3(2.2, 2.75, -1.6)
	ul.add_child(fan)
	upgrade_props["fan"] = fan
	_m(fan, _cyl(0.03, 0.03, 0.45), mats.get_mat("steel_dark"), Vector3(0, 0.22, 0))
	var rotor := Node3D.new()
	fan.add_child(rotor)
	_m(rotor, _cyl(0.12, 0.12, 0.08), mats.get_mat("brass"), Vector3.ZERO)
	for b in 3:
		var ang := b * 120.0
		var blade := Node3D.new()
		blade.rotation_degrees.y = ang
		rotor.add_child(blade)
		_m(blade, _box(Vector3(0.85, 0.02, 0.14)), mats.color_mat(Color(0.32, 0.20, 0.12), 0.5), Vector3(0.45, 0, 0))
	ceiling_fans.append(rotor)

	# Outdoor Wooden Tea Benches & Tables (Customers sit here to sip!)
	seat_positions.clear()
	for tb_x in [3.5, 5.7]:
		_solid_box(ul, Vector3(1.1, 0.06, 0.62), mats.get_mat("wood_warm"), Vector3(tb_x, 0.72, 2.05))
		for lx in [-0.45, 0.45]:
			_m(ul, _box(Vector3(0.07, 0.72, 0.07)), mats.get_mat("wood_dark"), Vector3(tb_x + lx, 0.36, 2.05))
		# Wooden bench facing the table
		_solid_box(ul, Vector3(1.35, 0.07, 0.36), mats.get_mat("wood_warm"), Vector3(tb_x, 0.46, 2.72))
		for lx in [-0.55, 0.55]:
			_m(ul, _box(Vector3(0.07, 0.46, 0.28)), mats.get_mat("wood_dark"), Vector3(tb_x + lx, 0.23, 2.72))
		seat_positions.append(Vector3(tb_x - 0.35, 0.0, 2.72))
		seat_positions.append(Vector3(tb_x + 0.35, 0.0, 2.72))


# =====================================================================
#  LOCKED SPACE EXPANSION ZONE 2: EXTENDED KITCHEN BAY (LEFT)
# =====================================================================

func _build_zone2_kitchen() -> void:
	var lk := Node3D.new()
	lk.name = "Zone2_Locked"
	root.add_child(lk)
	zone_locked_nodes[2] = lk
	# Corrugated shutter & caution barrier blocking X = -2.45..-6.8
	_solid_box(lk, Vector3(0.20, 2.5, 4.5), mats.get_mat("tin_roof"), Vector3(-2.48, 1.25, -2.15), {"type": "unlock_zone", "zone": 2})
	_solid_box(lk, Vector3(4.3, 1.5, 0.20), mats.get_mat("caution"), Vector3(-4.65, 0.75, 0.15), {"type": "unlock_zone", "zone": 2})
	_m(lk, _box(Vector3(1.9, 0.95, 0.12)), mats.color_mat(Color(0.14, 0.10, 0.08), 0.6), Vector3(-4.6, 1.75, 0.25))
	_lbl3d(lk, "LOCKED SPACE\nExtended Kitchen & Storage\n[E] Unlock - Rs 2,200", Vector3(-4.6, 1.78, 0.35), 0.0042, Color(1.0, 0.82, 0.30), false, 8)
	_lbl3d(lk, "LOCKED KITCHEN\n[E] Unlock - Rs 2,200", Vector3(-2.32, 1.65, -1.6), 0.0038, Color(1.0, 0.82, 0.30), true, 10, 4.5)

	# ---- UNLOCKED KITCHEN WING ----
	var ul := Node3D.new()
	ul.name = "Zone2_Unlocked"
	root.add_child(ul)
	zone_unlocked_nodes[2] = ul
	_solid_box(ul, Vector3(4.4, 3.1, 0.22), mats.get_mat("brick"), Vector3(-4.6, 1.55, -4.35))
	_solid_box(ul, Vector3(0.22, 3.1, 4.5), mats.get_mat("brick"), Vector3(-6.75, 1.55, -2.15))
	var r_kit := Node3D.new()
	ul.add_child(r_kit)
	roof_cutaway_nodes.append(r_kit)
	_m(r_kit, _box(Vector3(4.6, 0.14, 5.1)), mats.get_mat("tin_roof"), Vector3(-4.6, 3.05, -2.1), Vector3(4, 0, 0))
	# Extended Stove Counter
	_solid_box(ul, Vector3(3.8, 0.94, 0.72), mats.get_mat("wood_warm"), Vector3(-4.65, 0.47, -0.05))
	_m(ul, _box(Vector3(3.86, 0.06, 0.78)), mats.get_mat("marble"), Vector3(-4.65, 0.95, -0.05))
	_warm_light(ul, Vector3(-4.6, 2.4, -1.2), Color(1.0, 0.86, 0.56), 1.6, 8.5)

	# Extra Storage Shelving Rack on back kitchen wall
	for sy in [0.6, 1.3, 2.0]:
		_m(ul, _box(Vector3(3.2, 0.08, 0.52)), mats.get_mat("wood_dark"), Vector3(-4.7, sy, -3.92))
		for k in 5:
			_m(ul, _box(Vector3(0.42, 0.34, 0.36)), mats.get_mat("crate"), Vector3(-5.9 + k * 0.60, sy + 0.21, -3.92))

	# STOVE #2 & STOVE #3 + IRON PAKORA KADHAI (Indices 1, 2 & Fryer in Extended Kitchen!)
	_build_stove(ul, 1, Vector3(-4.25, 0.98, -0.05))
	_build_stove(ul, 2, Vector3(-5.75, 0.98, -0.05))
	upgrade_props["second_stove"] = stove_nodes[1]["root"]
	upgrade_props["third_stove"] = stove_nodes[2]["root"]
	_build_pakora_kadhai(ul, Vector3(-2.95, 0.98, -0.05))

	# Hireable Fry Cook Staff: Ramesh Bhaiya standing right behind the Iron Pakora Kadhai!
	var ramesh_cfg := {
		"skin": Color(0.66, 0.46, 0.32), "hair": Color(0.10, 0.08, 0.07),
		"shirt": Color(0.94, 0.90, 0.82), "pants": Color(0.24, 0.22, 0.20),
		"gender": "male", "mustache": true, "apron": true, "gamchha": true,
	}
	ramesh_node = Human.create(ramesh_cfg, mats, 0.96)
	ramesh_node.position = Vector3(-2.95, 0, -0.95)
	ramesh_node.rotation_degrees.y = 0.0
	ul.add_child(ramesh_node)
	upgrade_props["cook_staff"] = ramesh_node


# =====================================================================
#  LOCKED SPACE EXPANSION ZONE 3: FULL CHAI CAFE LOUNGE
# =====================================================================

func _build_zone3_cafe() -> void:
	var lk := Node3D.new()
	lk.name = "Zone3_Locked"
	root.add_child(lk)
	zone_locked_nodes[3] = lk
	# Locked Cafe expansion banner visible once Zone 1 or 2 is open (or outside right side)
	_solid_box(lk, Vector3(2.2, 1.5, 0.22), mats.get_mat("caution"), Vector3(6.8, 0.75, -1.8), {"type": "unlock_zone", "zone": 3}, Vector3(0, 90, 0))
	_lbl3d(lk, "LOCKED EXPANSION\nFull Chai Cafe Lounge\n[E] Unlock - Rs 6,500", Vector3(6.6, 1.85, -1.8), 0.0040, Color(1.0, 0.74, 0.32), true)

	var ul := Node3D.new()
	ul.name = "Zone3_Unlocked"
	root.add_child(ul)
	zone_unlocked_nodes[3] = ul

	# Full Brick & Teak Cafe Architecture spanning entire shop!
	_m(ul, _box(Vector3(14.8, 0.06, 8.2)), mats.get_mat("cafe_floor"), Vector3(0, 0.035, -3.7), Vector3.ZERO, false)
	var r_cafe := Node3D.new()
	ul.add_child(r_cafe)
	roof_cutaway_nodes.append(r_cafe)
	_m(r_cafe, _box(Vector3(14.8, 0.28, 5.5)), mats.get_mat("wood_dark"), Vector3(0, 3.25, -2.0))
	# Brick columns across front facade
	for cx in [-6.8, -2.4, 2.4, 6.8]:
		_m(ul, _box(Vector3(0.36, 3.25, 0.36)), mats.get_mat("brick"), Vector3(cx, 1.62, 0.25))
	# Glowing NEON "CHAI CAFE" marquee!
	_m(r_cafe, _box(Vector3(6.4, 0.92, 0.24)), mats.get_mat("wood_dark"), Vector3(0, 3.65, 0.58))
	_m(r_cafe, _box(Vector3(6.1, 0.06, 0.26)), mats.get_mat("neon_warm"), Vector3(0, 4.06, 0.58), Vector3.ZERO, false)
	_m(r_cafe, _box(Vector3(6.1, 0.06, 0.26)), mats.get_mat("neon_warm"), Vector3(0, 3.24, 0.58), Vector3.ZERO, false)
	cafe_sign_label = _lbl3d(r_cafe, "★  CHAI  CAFE  ★", Vector3(0, 3.66, 0.74), 0.0082, Color(1.0, 0.72, 0.28), false, 8)
	# Warm copper pendant lamps
	for lx in [-4.4, -1.2, 1.8, 4.8]:
		_m(r_cafe, _cyl(0.012, 0.012, 0.72), mats.get_mat("steel_dark"), Vector3(lx, 2.86, 0.0))
		_m(r_cafe, _cyl(0.08, 0.22, 0.18), mats.get_mat("brass"), Vector3(lx, 2.46, 0.0))
		_m(r_cafe, _sph(0.07), mats.get_mat("bulb_warm"), Vector3(lx, 2.36, 0.0), Vector3.ZERO, false)
		_warm_light(ul, Vector3(lx, 2.22, 0.1), Color(1.0, 0.76, 0.42), 1.7, 8.5)
	# Potted indoor plants (with solid colliders so nobody clips through them)
	for px in [-6.3, 6.3]:
		_solid_box(ul, Vector3(0.65, 1.0, 0.65), null, Vector3(px, 0.5, 0.72))
		_m(ul, _cyl(0.24, 0.18, 0.42), mats.get_mat("kulhad"), Vector3(px, 0.21, 0.72))
		_m(ul, _sph(0.36), mats.get_mat("foliage"), Vector3(px, 0.65, 0.72))
	# Side wall closing right edge of expanded Cafe / Patio nicely
	_solid_box(ul, Vector3(0.22, 3.1, 4.5), mats.get_mat("brick"), Vector3(6.82, 1.55, -2.15))
	# Wall Cricket TV (upgrade)
	var tv := Node3D.new()
	tv.position = Vector3(4.6, 2.25, -4.18)
	ul.add_child(tv)
	upgrade_props["tv"] = tv
	_m(tv, _box(Vector3(1.55, 0.92, 0.08)), mats.get_mat("steel_dark"), Vector3.ZERO)
	_m(tv, _box(Vector3(1.42, 0.80, 0.09)), mats.color_mat(Color(0.18, 0.56, 0.24), 0.2, 0.0, Color(0.22, 0.65, 0.28), 0.8), Vector3(0, 0, 0.01))
	_lbl3d(tv, "LIVE CRICKET", Vector3(0, 0.0, 0.08), 0.0038, Color(1, 1, 0.9), false, 4)

	# Hireable Cafe Server Staff: Sunita standing behind the Cafe Counter!
	var sunita_cfg := {
		"skin": Color(0.72, 0.52, 0.37), "hair": Color(0.08, 0.06, 0.06),
		"shirt": Color(0.62, 0.14, 0.24), "dupatta": Color(0.96, 0.78, 0.24),
		"pants": Color(0.45, 0.12, 0.18), "gender": "female", "bangles": true, "acc": "kurti",
	}
	sunita_node = Human.create(sunita_cfg, mats, 0.95)
	sunita_node.position = Vector3(3.15, 0, -0.95)
	sunita_node.rotation_degrees.y = 0.0
	ul.add_child(sunita_node)
	upgrade_props["server_staff"] = sunita_node


# =====================================================================
#  ANIMATED 3D AUTO-RICKSHAWS ON THE ROAD
# =====================================================================

func _build_autos() -> void:
	# Authentic Indian Bajaj RE Auto-Rickshaws (Green+Yellow Delhi/Pune & Kaali-Peeli Mumbai!)
	var liveries := [
		[Color(0.09, 0.44, 0.20), Color(0.96, 0.78, 0.12)],
		[Color(0.12, 0.12, 0.13), Color(0.96, 0.78, 0.12)],
	]
	var m_canvas: Material = mats.cloth_mat(Color(0.13, 0.13, 0.14), 0.90, 4.0)
	var m_tire: Material = mats.color_mat(Color(0.09, 0.09, 0.10), 0.78)
	var m_chrome: Material = mats.get_mat("steel")
	var m_seat: Material = mats.color_mat(Color(0.34, 0.17, 0.10), 0.62)
	var m_tail: Material = mats.color_mat(Color(0.88, 0.12, 0.10), 0.25, 0.0, Color(0.95, 0.15, 0.10), 1.4)
	var m_ind: Material = mats.color_mat(Color(0.96, 0.56, 0.08), 0.25, 0.0, Color(1.0, 0.58, 0.08), 0.9)
	for i in 2:
		var a := Node3D.new()
		var dir := 1.0 if i == 0 else -1.0
		a.position = Vector3(-16.0 if dir > 0 else 16.0, 0.0, 7.2 if i == 0 else 10.3)
		a.rotation_degrees.y = 90.0 if dir > 0 else -90.0
		root.add_child(a)
		var m_lower: Material = mats.color_mat(liveries[i][0], 0.30, 0.28)
		var m_upper: Material = mats.color_mat(liveries[i][1], 0.32, 0.24)
		# Lower chassis tub + rear engine hood + tapered nose cowl + front mudguard
		_m(a, _box(Vector3(1.22, 0.42, 2.02)), m_lower, Vector3(0, 0.46, -0.06), Vector3.ZERO, true)
		_m(a, _box(Vector3(1.20, 0.26, 0.88)), m_upper, Vector3(0, 0.78, -0.62), Vector3.ZERO, true)
		_m(a, _box(Vector3(1.14, 0.46, 0.58)), m_upper, Vector3(0, 0.72, 0.88), Vector3(-12, 0, 0), true)
		var fmud := _m(a, _sph(0.24), m_lower, Vector3(0, 0.40, 1.06))
		fmud.scale = Vector3(0.85, 0.75, 1.25)
		# Front & rear metallic bumpers
		_m(a, _box(Vector3(1.18, 0.07, 0.08)), m_chrome, Vector3(0, 0.32, 1.18))
		_m(a, _box(Vector3(1.24, 0.07, 0.08)), m_chrome, Vector3(0, 0.30, -1.10))
		# Open passenger cabin floor, driver seat + cushioned rear passenger bench + handlebar
		_m(a, _box(Vector3(1.06, 0.14, 0.46)), m_seat, Vector3(0, 0.68, -0.58))
		_m(a, _box(Vector3(1.06, 0.42, 0.12)), m_seat, Vector3(0, 0.96, -0.82))
		_m(a, _box(Vector3(0.42, 0.12, 0.36)), m_seat, Vector3(0, 0.70, 0.26))
		_m(a, _cyl(0.02, 0.02, 0.54), m_chrome, Vector3(0, 0.94, 0.68), Vector3(0, 0, 90))
		# Sloped framed windshield + wiper + 4 tubular canopy roof pillars
		_m(a, _box(Vector3(1.14, 0.56, 0.06)), m_upper, Vector3(0, 1.22, 0.94), Vector3(-14, 0, 0))
		_m(a, _box(Vector3(1.00, 0.44, 0.07)), mats.glass_mat(Color(0.80, 0.92, 0.98, 0.34)), Vector3(0, 1.23, 0.95), Vector3(-14, 0, 0))
		_m(a, _box(Vector3(0.02, 0.26, 0.02)), m_tire, Vector3(0.06, 1.18, 1.00), Vector3(-14, 0, 22))
		for pp in [Vector3(-0.55, 1.24, 0.84), Vector3(0.55, 1.24, 0.84), Vector3(-0.56, 1.24, -0.96), Vector3(0.56, 1.24, -0.96)]:
			_m(a, _cyl(0.022, 0.022, 0.74), m_chrome, pp)
		# Smooth sculpted arched canvas roof canopy + rear canvas back drape!
		_m(a, models.get_organic_mesh("auto_canopy"), m_canvas, Vector3(0, 1.56, -0.06), Vector3.ZERO, true)
		_m(a, _box(Vector3(1.16, 0.68, 0.06)), m_canvas, Vector3(0, 1.24, -1.02))
		# Iconic Printed "HORN OK PLEASE • MH 01 CH 2026" Rear Panel!
		_m(a, _quad(1.06, 0.52), mats.get_mat("auto_back"), Vector3(0, 0.62, -1.085), Vector3(0, 180, 0))
		# 3 Wheels with metallic hubs
		for wp in [Vector3(0, 0.24, 0.94), Vector3(-0.58, 0.24, -0.72), Vector3(0.58, 0.24, -0.72)]:
			_m(a, _cyl(0.24, 0.24, 0.14), m_tire, wp, Vector3(0, 0, 90), true)
			_m(a, _cyl(0.13, 0.13, 0.15), m_chrome, wp, Vector3(0, 0, 90))
		# Chrome-bezel central headlamp + twin front turn signals + twin red tail-lights!
		_m(a, _cyl(0.11, 0.10, 0.08), m_chrome, Vector3(0, 0.68, 1.15), Vector3(90, 0, 0))
		_m(a, _sph(0.088), mats.get_mat("bulb_warm"), Vector3(0, 0.68, 1.19), Vector3.ZERO, false)
		for lx in [-0.46, 0.46]:
			_m(a, _box(Vector3(0.10, 0.06, 0.05)), m_ind, Vector3(lx, 0.72, 1.12))
			_m(a, _box(Vector3(0.14, 0.08, 0.05)), m_tail, Vector3(lx, 0.52, -1.08))
		street_autos.append({"node": a, "dir": dir, "speed": 5.5 + i * 1.4})


# =====================================================================
#  SYNC VISUALS WITH GAME STATE
# =====================================================================

func sync_zones(unlocked_zones: int) -> void:
	for z in [1, 2, 3]:
		var is_open: bool = unlocked_zones >= int(z)
		var lk: Node3D = zone_locked_nodes[z]
		var ul: Node3D = zone_unlocked_nodes[z]
		_set_branch_enabled(lk, not is_open)
		_set_branch_enabled(ul, is_open)
	if cafe_roof_old:
		cafe_roof_old.visible = unlocked_zones < 3


func _set_branch_enabled(node: Node3D, enabled: bool) -> void:
	node.visible = enabled
	for child in node.get_children():
		if child is CollisionShape3D:
			child.disabled = not enabled
		elif child is Node3D:
			_set_branch_enabled(child, enabled)


func _build_pakora_kadhai(parent: Node3D, pos: Vector3) -> void:
	var kd := Node3D.new()
	kd.position = pos
	parent.add_child(kd)
	upgrade_props["pakora_kadhai"] = kd
	# Heavy iron burner & sculpted deep curved Indian Kadhai wok!
	_m(kd, _box(Vector3(0.68, 0.11, 0.58)), mats.get_mat("steel_dark"), Vector3(0, 0.055, 0))
	var flame := _m(kd, _cyl(0.18, 0.20, 0.07), mats.get_mat("flame_blue"), Vector3(0, 0.14, 0), Vector3.ZERO, false)
	flame.visible = false
	_m(kd, models.get_lathe_mesh("kadhai"), mats.get_mat("iron"), Vector3(0, 0.125, 0))
	# Twin iron loop handles
	for sx in [-0.29, 0.29]:
		_m(kd, _box(Vector3(0.08, 0.03, 0.12)), mats.get_mat("iron"), Vector3(sx, 0.30, 0))
	# Sizzling golden mustard oil shader surface
	var oil_mat: ShaderMaterial = mats.make_boil_shader(Color(0.86, 0.62, 0.14))
	var oil_m := CylinderMesh.new()
	oil_m.top_radius = 0.25
	oil_m.bottom_radius = 0.24
	oil_m.height = 0.025
	oil_m.radial_segments = 24
	oil_m.rings = 4
	_m(kd, oil_m, oil_mat, Vector3(0, 0.28, 0), Vector3.ZERO, false)
	# Floating Pakoras inside oil (visible while frying/ready)
	var pakoras: Array[MeshInstance3D] = []
	for k in 6:
		var ang := float(k) * TAU / 6.0
		var pm := _m(kd, _sph(0.048), mats.color_mat(Color(0.92, 0.72, 0.24), 0.72), Vector3(cos(ang) * 0.12, 0.30, sin(ang) * 0.12))
		pm.scale = Vector3(1.2, 0.75, 0.95)
		pm.visible = false
		pakoras.append(pm)
	# Brass slotted skimmer (Jhaara) resting on rim
	_m(kd, _box(Vector3(0.025, 0.34, 0.015)), mats.get_mat("brass"), Vector3(0.24, 0.38, -0.06), Vector3(0, 0, -32))
	var steam := _make_steam_emitter(kd, Vector3(0, 0.36, 0), 14)
	var lbl := _lbl3d(kd, "Pakora Kadhai: Empty", Vector3(0, 0.66, 0), 0.0034, Color(1.0, 0.90, 0.56), true, 10, 4.6)
	_interact_trigger(kd, Vector3(0.76, 0.64, 0.68), Vector3(0, 0.28, 0), {"type": "kadhai"})
	kadhai_node = {
		"root": kd, "flame": flame, "oil_mat": oil_mat, "pakoras": pakoras,
		"steam": steam, "label": lbl,
	}


func _make_steam_emitter(parent: Node3D, pos: Vector3, amt: int) -> CPUParticles3D:
	var steam := CPUParticles3D.new()
	steam.position = pos
	steam.amount = amt
	steam.lifetime = 1.6
	steam.emitting = false
	steam.direction = Vector3(0, 1, 0)
	steam.spread = 18.0
	steam.gravity = Vector3(0.03, 0.14, 0)
	steam.initial_velocity_min = 0.18
	steam.initial_velocity_max = 0.34
	steam.scale_amount_min = 0.75
	steam.scale_amount_max = 1.45
	var smesh := QuadMesh.new()
	smesh.size = Vector2(0.26, 0.26)
	smesh.material = mats.get_mat("steam_puff")
	steam.mesh = smesh
	parent.add_child(steam)
	return steam


func _make_burst(parent: Node3D, col: Color, r: float, amt: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amt
	p.lifetime = 0.65
	p.emitting = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 65.0
	p.gravity = Vector3(0, -4.5, 0)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	var smat := StandardMaterial3D.new()
	smat.albedo_color = col
	smat.emission_enabled = true
	smat.emission = col
	smat.emission_energy_multiplier = 1.4
	sm.material = smat
	p.mesh = sm
	parent.add_child(p)
	return p


func trigger_coin_burst(pos: Vector3) -> void:
	if coin_burst:
		coin_burst.global_position = pos
		coin_burst.restart()
		coin_burst.emitting = true


func trigger_soap_burst(pos: Vector3) -> void:
	if soap_burst:
		soap_burst.global_position = pos
		soap_burst.restart()
		soap_burst.emitting = true


func set_roof_cutaway(hide_roof: bool) -> void:
	for rn in roof_cutaway_nodes:
		if is_instance_valid(rn):
			rn.visible = not hide_roof


func set_shop_name(shop_name: String) -> void:
	var clean := shop_name.strip_edges()
	if clean == "":
		clean = "GARAM CHAI TAPRI"
	if tapri_sign_label:
		tapri_sign_label.text = "★ %s ★" % clean.to_upper()
	if cafe_sign_label:
		cafe_sign_label.text = "★  %s  ★" % clean.to_upper()


func update_ambient_motion(t: float, mins: float) -> void:
	for i in tree_crowns.size():
		tree_crowns[i].rotation_degrees.z = sin(t * 1.1 + i * 1.7) * 2.2
		tree_crowns[i].rotation_degrees.x = cos(t * 0.9 + i * 1.3) * 1.6
	if street_cow:
		street_cow.scale.y = 1.0 + sin(t * 1.8) * 0.018
	if clock_hour_hand and clock_min_hand:
		var m := fmod(mins, 60.0)
		var h := fmod(mins / 60.0, 12.0)
		clock_min_hand.rotation_degrees.z = -(m / 60.0) * 360.0
		clock_hour_hand.rotation_degrees.z = -(h / 12.0) * 360.0


func apply_wall_theme(col: Color) -> void:
	if starter_wall_mesh:
		starter_wall_mesh.material_override = mats.plaster_tint(col)


func spawn_popup3d(pos: Vector3, text: String, col: Color) -> void:
	var l := _lbl3d(root, text, pos, 0.0044, col, true, 10)
	popups3d.append({"lbl": l, "t": 0.0})


func update_popups(delta: float) -> void:
	for i in range(popups3d.size() - 1, -1, -1):
		var p: Dictionary = popups3d[i]
		p["t"] += delta
		var l: Label3D = p["lbl"]
		if is_instance_valid(l):
			l.position.y += delta * 0.72
			l.modulate.a = clampf(1.3 - float(p["t"]), 0.0, 1.0)
			if p["t"] >= 1.3:
				l.queue_free()
				popups3d.remove_at(i)
		else:
			popups3d.remove_at(i)


func sync_lpg(gas_pct: float) -> void:
	if lpg_label:
		var pct := int(round(gas_pct))
		var txt := "LPG Gas: %d%%" % pct
		if pct <= 0:
			txt = "LPG EMPTY!\n[E] Refill Rs 90"
			lpg_label.modulate = Color(1.0, 0.35, 0.28)
		elif pct <= 25:
			txt = "LPG LOW (%d%%)\n[E] Refill Rs 90" % pct
			lpg_label.modulate = Color(1.0, 0.65, 0.28)
		else:
			lpg_label.modulate = Color(0.82, 0.96, 0.82)
		_set_l3d(lpg_label, txt)


func sync_upgrades(upgrades: Dictionary, unlocked_zones: int, force_diwali := false) -> void:
	for k in upgrade_props:
		var node: Node3D = upgrade_props[k]
		if is_instance_valid(node):
			var show := int(upgrades.get(k, 0)) > 0
			if k == "diwali_lights":
				show = show or force_diwali
			elif k == "batter_bowl":
				show = int(upgrades.get("pakora_kadhai", 0)) > 0
			elif k in ["second_stove", "third_stove", "pakora_kadhai", "cook_staff"]:
				show = show and unlocked_zones >= 2
			elif k in ["samosa_stand", "bun_maska", "vada_pav_stand", "poha_handi", "fan", "helper"]:
				show = show and unlocked_zones >= 1
			elif k in ["tv", "server_staff"]:
				show = show and unlocked_zones >= 3
			_set_branch_enabled(node, show)


func _set_l3d(lbl: Label3D, txt: String) -> void:
	if lbl and lbl.text != txt:
		lbl.text = txt


func sync_stock_visuals(stock: Dictionary, clean_cups: int, dirty_tray: int, dirty_sink: int, wash_prog: int, scrubs: int) -> void:
	for i in glass_rack_meshes.size():
		glass_rack_meshes[i].visible = i < clean_cups
	var kh := int(stock.get("kulhad", 0))
	for i in kulhad_meshes.size():
		kulhad_meshes[i].visible = i < mini(kh, kulhad_meshes.size())
	for i in dirty_tray_meshes.size():
		dirty_tray_meshes[i].visible = i < dirty_tray
	_set_l3d(tray_label, "Dirty Tray (%d)\n[E] Pick up" % dirty_tray if dirty_tray > 0 else "Return Tray")
	for i in sink_dirty_meshes.size():
		sink_dirty_meshes[i].visible = i < dirty_sink
	sink_foam.visible = wash_prog > 0
	if dirty_sink > 0:
		_set_l3d(sink_label, "Washing Sink (%d dirty)\n[E] Scrub (%d/%d)" % [dirty_sink, wash_prog, scrubs])
	else:
		_set_l3d(sink_label, "Washing Sink\nSparkling Clean!")
	var milk_n := int(stock.get("milk", 0))
	for i in fridge_milk_meshes.size():
		fridge_milk_meshes[i].visible = i < mini(milk_n, fridge_milk_meshes.size())
	for id in shelf_visuals:
		var sv: Dictionary = shelf_visuals[id]
		var cnt := int(stock.get(id, 0))
		sv["fill"].visible = cnt > 0
		sv["fill"].scale.y = clampf(float(cnt) / 8.0, 0.25, 1.0)
		var pretty: String = str(id).capitalize()
		match id:
			"tea": pretty = "Tea Patti"
			"ginger": pretty = "Adrak"
			"batter": pretty = "Besan Batter"
		_set_l3d(sv["label"], "%s (%d)" % [pretty, cnt])
	for k in snack_visuals:
		var sv: Dictionary = snack_visuals[k]
		var sk: String = D.ORDERS[k]["stock"]
		var cnt := int(stock.get(sk, 0))
		var ms: Array = sv["meshes"]
		for i in ms.size():
			ms[i].visible = i < mini(cnt, ms.size())
		_set_l3d(sv["label"], "%s (%d)" % [D.ORDERS[k]["short"], cnt])
