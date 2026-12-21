extends RefCounted
## High-resolution PBR material library loading 256px-1024px Albedo + Normal + Roughness
## maps and hand-painted Indian signage/packaging textures from res://assets/textures/,
## plus custom animated GLSL 3D shaders for boiling chai, sizzling frying oil,
## flickering gas flames, and shimmering sink water.

const TEX_DIR := "res://assets/textures/"

var cache := {}
var tex_cache := {}


func _tex(file: String) -> Texture2D:
	if tex_cache.has(file):
		return tex_cache[file]
	var path := TEX_DIR + file
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	tex_cache[file] = t
	return t


func get_mat(key: String) -> Material:
	if cache.has(key):
		return cache[key]
	var m := _build(key)
	cache[key] = m
	return m


func color_mat(col: Color, rough := 0.72, metal := 0.0, emission := Color(0, 0, 0), em_energy := 0.0) -> StandardMaterial3D:
	var k := "col_%s_%.2f_%.2f_%s_%.1f" % [col.to_html(), rough, metal, emission.to_html(), em_energy]
	if cache.has(k):
		return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = em_energy
	cache[k] = m
	return m


func cloth_mat(col: Color, rough := 0.88, uv_tile := 3.5) -> StandardMaterial3D:
	var k := "cloth_%s_%.2f_%.1f" % [col.to_html(), rough, uv_tile]
	if cache.has(k):
		return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _tex("fabric_albedo.png")
	var nt := _tex("fabric_normal.png")
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = 0.55
	m.uv1_scale = Vector3(uv_tile, uv_tile, 1.0)
	m.roughness = rough
	m.metallic = 0.0
	cache[k] = m
	return m


func skin_mat(col: Color) -> StandardMaterial3D:
	var k := "skin_" + col.to_html()
	if cache.has(k):
		return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.54
	m.metallic = 0.0
	m.metallic_specular = 0.36
	var nt := _tex("plaster_normal.png")
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = 0.06
		m.uv1_scale = Vector3(4.0, 4.0, 1.0)
	cache[k] = m
	return m


func plaster_tint(col: Color) -> StandardMaterial3D:
	var k := "plaster_tint_" + col.to_html()
	if cache.has(k):
		return cache[k]
	var m := _pbr("plaster", Vector3(0.45, 0.45, 0.45), 1.0, 0.0, 0.85, true, col, true, true)
	cache[k] = m
	return m


func glass_mat(col := Color(0.84, 0.94, 1.0, 0.30)) -> StandardMaterial3D:
	var k := "glass_" + col.to_html()
	if cache.has(k):
		return cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.16
	m.metallic_specular = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	cache[k] = m
	return m


func _pbr(prefix: String, uv_scale: Vector3, rough: float, metal: float, norm_scale: float, has_rough: bool, tint: Color, triplanar: bool, world_triplanar: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _tex(prefix + "_albedo.png")
	var nt := _tex(prefix + "_normal.png")
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = norm_scale
	if has_rough:
		var rt := _tex(prefix + "_rough.png")
		if rt:
			m.roughness_texture = rt
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = uv_scale
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = world_triplanar
	return m


func _art_mat(file: String, rough := 0.55, metal := 0.0, uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(file)
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = uv_scale
	return m


func make_boil_shader(base_col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 liquid_color : source_color = vec4(0.76, 0.48, 0.24, 1.0);
uniform float boil_strength : hint_range(0.0, 2.0) = 0.4;
void vertex() {
	float r = length(VERTEX.xz);
	float w = sin(r * 36.0 - TIME * (4.0 + boil_strength * 8.0)) * 0.004 * boil_strength;
	float w2 = cos((VERTEX.x - VERTEX.z) * 28.0 + TIME * 7.0) * 0.003 * boil_strength;
	VERTEX.y += w + w2;
}
void fragment() {
	vec2 p = UV * 10.0;
	float bub = sin(p.x * 2.4 + TIME * 4.5) * cos(p.y * 2.4 - TIME * 3.8);
	float foam = smoothstep(0.55, 0.92, bub) * clamp(boil_strength, 0.0, 1.0) * 0.38;
	ALBEDO = mix(liquid_color.rgb, vec3(0.98, 0.93, 0.84), foam);
	ROUGHNESS = mix(0.16, 0.44, foam);
	SPECULAR = 0.72;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("liquid_color", base_col)
	sm.set_shader_parameter("boil_strength", 0.2)
	return sm


func _make_flame_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;
void vertex() {
	float a = atan(VERTEX.z, VERTEX.x);
	float flick = sin(a * 7.0 + TIME * 24.0) * 0.015 + cos(a * 11.0 - TIME * 19.0) * 0.01;
	VERTEX.y += max(0.0, VERTEX.y) * (0.35 + flick * 18.0);
}
void fragment() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	vec3 blue = vec3(0.18, 0.56, 1.0);
	vec3 tip = vec3(1.0, 0.62, 0.14);
	ALBEDO = mix(blue, tip, smoothstep(0.55, 0.95, h)) * 1.9;
	ALPHA = (0.85 - h * 0.45);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _make_water_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 16.0 + TIME * 3.2) * 0.005 + cos(VERTEX.z * 14.0 - TIME * 2.8) * 0.005;
}
void fragment() {
	float rip = 0.5 + 0.5 * sin(UV.x * 26.0 + TIME * 3.0) * cos(UV.y * 26.0 - TIME * 2.5);
	ALBEDO = mix(vec3(0.22, 0.58, 0.80), vec3(0.70, 0.90, 0.99), rip * 0.36);
	ROUGHNESS = 0.07;
	METALLIC = 0.12;
	ALPHA = 0.78;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _build(key: String) -> Material:
	if key == "flame_blue":
		return _make_flame_shader()
	if key == "water":
		return _make_water_shader()

	match key:
		"asphalt":
			# UV-aligned so weathered tire tracks, dusty curbs & dashed center line run along the road!
			return _pbr("asphalt", Vector3(11.0, 1.0, 1.0), 1.0, 0.0, 0.65, true, Color.WHITE, false, false)
		"footpath":
			return _pbr("pavers", Vector3(0.45, 0.45, 0.45), 1.0, 0.0, 1.05, true, Color.WHITE, true, true)
		"shop_floor":
			return _pbr("shop_tile", Vector3(0.55, 0.55, 0.55), 1.0, 0.0, 0.85, true, Color.WHITE, true, true)
		"cafe_floor":
			return _pbr("wood_teak", Vector3(0.70, 0.70, 0.70), 0.78, 0.0, 0.80, true, Color(0.86, 0.76, 0.66), true, true)
		"wood_warm":
			return _pbr("wood_teak", Vector3(0.85, 0.85, 0.85), 0.96, 0.0, 0.95, true, Color.WHITE, true, false)
		"wood_dark":
			return _pbr("wood_dark", Vector3(0.85, 0.85, 0.85), 0.92, 0.0, 0.90, true, Color.WHITE, true, false)
		"brick":
			return _pbr("brick", Vector3(0.75, 0.75, 0.75), 1.0, 0.0, 1.30, true, Color.WHITE, true, true)
		"plaster_cream":
			return _pbr("plaster", Vector3(0.45, 0.45, 0.45), 1.0, 0.0, 0.85, true, Color(0.94, 0.88, 0.76), true, true)
		"plaster_teal":
			return _pbr("plaster", Vector3(0.45, 0.45, 0.45), 1.0, 0.0, 0.85, true, Color(0.24, 0.50, 0.54), true, true)
		"plaster_ochre":
			return _pbr("plaster", Vector3(0.45, 0.45, 0.45), 1.0, 0.0, 0.85, true, Color(0.89, 0.69, 0.39), true, true)
		"tin_roof":
			return _pbr("tin", Vector3(0.80, 0.80, 0.80), 0.95, 0.52, 1.35, true, Color.WHITE, true, false)
		"marble":
			return _pbr("granite", Vector3(0.90, 0.90, 0.90), 0.95, 0.05, 0.55, true, Color.WHITE, true, true)
		"kulhad":
			return _pbr("terracotta", Vector3(2.0, 2.0, 1.0), 0.84, 0.0, 1.05, false, Color.WHITE, false, false)
		"foliage":
			return _pbr("foliage", Vector3(1.6, 1.6, 1.6), 0.88, 0.0, 1.25, false, Color.WHITE, true, false)
		"crate":
			return _pbr("wood_teak", Vector3(1.4, 1.4, 1.4), 1.0, 0.0, 1.05, true, Color(1.16, 1.06, 0.90), true, false)
		"steel":
			var ms := StandardMaterial3D.new()
			ms.albedo_texture = _tex("steel_albedo.png")
			ms.roughness_texture = _tex("steel_rough.png")
			ms.roughness = 0.86
			ms.metallic = 0.90
			ms.uv1_triplanar = true
			ms.uv1_scale = Vector3(1.2, 1.2, 1.2)
			return ms
		"steel_dark":
			var md := StandardMaterial3D.new()
			md.albedo_color = Color(0.28, 0.30, 0.33)
			md.albedo_texture = _tex("steel_albedo.png")
			md.roughness_texture = _tex("steel_rough.png")
			md.roughness = 1.0
			md.metallic = 0.68
			md.uv1_triplanar = true
			return md
		"iron":
			var mi := StandardMaterial3D.new()
			mi.albedo_color = Color(0.18, 0.18, 0.20)
			mi.albedo_texture = _tex("steel_albedo.png")
			mi.normal_enabled = true
			mi.normal_texture = _tex("plaster_normal.png")
			mi.normal_scale = 0.35
			mi.metallic = 0.74
			mi.roughness = 0.46
			mi.uv1_triplanar = true
			return mi
		"brass":
			var mb := StandardMaterial3D.new()
			mb.albedo_color = Color(0.92, 0.72, 0.28)
			mb.albedo_texture = _tex("steel_albedo.png")
			mb.roughness_texture = _tex("steel_rough.png")
			mb.metallic = 0.90
			mb.roughness = 0.78
			mb.uv1_triplanar = true
			return mb
		"gamchha":
			var mg := StandardMaterial3D.new()
			mg.albedo_texture = _tex("gamchha_albedo.png")
			mg.normal_enabled = true
			mg.normal_texture = _tex("fabric_normal.png")
			mg.normal_scale = 0.65
			mg.uv1_scale = Vector3(1.6, 1.6, 1.0)
			mg.roughness = 0.90
			return mg
		# ---- HAND-PAINTED INDIAN PROP & SIGNAGE ARTWORK ----
		"poster_chai":
			return _art_mat("poster_chai.png", 0.68)
		"upi_qr":
			return _art_mat("upi_qr.png", 0.32)
		"auto_back":
			return _art_mat("auto_back.png", 0.45, 0.12)
		"milk_pouch":
			return _art_mat("milk_pouch.png", 0.28)
		"parleg_pack":
			return _art_mat("parleg_pack.png", 0.45)
		"lpg_label":
			return _art_mat("lpg_label.png", 0.36, 0.24, Vector3(2.0, 1.0, 1.0))
		"chalkboard_bg":
			return _art_mat("chalkboard_bg.png", 0.94)
		"steam_puff":
			var mst := StandardMaterial3D.new()
			mst.albedo_texture = _tex("steam_puff.png")
			mst.albedo_color = Color(1.0, 0.99, 0.96, 0.50)
			mst.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mst.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mst.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mst.no_depth_test = false
			return mst
		"caution":
			var mc := StandardMaterial3D.new()
			mc.albedo_texture = ImageTexture.create_from_image(_img_stripes(Color(0.95, 0.74, 0.12), Color(0.14, 0.13, 0.12)))
			mc.uv1_scale = Vector3(4, 1, 1)
			mc.roughness = 0.65
			return mc
		"canopy_stripes":
			var mcs := StandardMaterial3D.new()
			mcs.albedo_texture = ImageTexture.create_from_image(_img_stripes(Color(0.84, 0.20, 0.18), Color(0.96, 0.84, 0.36)))
			mcs.normal_enabled = true
			mcs.normal_texture = _tex("fabric_normal.png")
			mcs.normal_scale = 0.55
			mcs.uv1_scale = Vector3(3, 1, 1)
			mcs.roughness = 0.86
			return mcs
		"neon_warm":
			var mn := StandardMaterial3D.new()
			mn.albedo_color = Color(1.0, 0.68, 0.28)
			mn.emission_enabled = true
			mn.emission = Color(1.0, 0.58, 0.18)
			mn.emission_energy_multiplier = 2.4
			return mn
		"bulb_warm":
			var mbu := StandardMaterial3D.new()
			mbu.albedo_color = Color(1.0, 0.95, 0.78)
			mbu.emission_enabled = true
			mbu.emission = Color(1.0, 0.85, 0.50)
			mbu.emission_energy_multiplier = 2.0
			return mbu
		_:
			var fallback := StandardMaterial3D.new()
			fallback.albedo_color = Color(0.7, 0.7, 0.7)
			return fallback


func _img_stripes(a: Color, b: Color) -> Image:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var c := a if ((x + y) / 16) % 2 == 0 else b
			img.set_pixel(x, y, c)
	return img
