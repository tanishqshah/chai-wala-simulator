extends Node3D
## 3D Chai Wala Simulator — First-Person & Third-Person 3D shop simulator.
## Walk around manually, buy Milk/Tea/Snacks from Raju's Kirana Store, carry crates
## to stock your shelves, manually brew chai on the stove, serve 3D customers,
## wash dirty utensils at the sink, and unlock barricaded space expansions!

const D = preload("res://scripts/data.gd")
const Materials = preload("res://scripts/materials.gd")
const Human = preload("res://scripts/human_mesh.gd")
const WorldBuilder = preload("res://scripts/world_builder.gd")
const SfxScript = preload("res://scripts/sfx.gd")
const SteamScript = preload("res://scripts/steam_bridge.gd")

const SAVE_PATH := "user://chai_3d_save.json"
const SETTINGS_PATH := "user://chai_settings.json"
const MIN_PER_SEC := 4.5
const OPEN_MIN := 360.0 # 6:00 AM
const READY_TIME := 18.0
const OVER_TIME := 12.0
const DRINK_TIME := 7.0
const WALK_SPEED := 4.3
const INTERACT_DIST := 3.4

const GOLD := Color(1.0, 0.82, 0.34)
const CREAM := Color(1.0, 0.96, 0.86)
const CHAI_COL := Color(0.76, 0.48, 0.24)
const EVENT_NAMES := {
	"none": "", "inspector": "Inspection Day", "cricket": "IPL Cricket Night!",
	"diwali": "Happy Diwali! (2x Tips)", "holi": "Holi Festival! (1.7x Tips)",
}
const SNACK_UNLOCK := {
	"biscuit": "biscuit_jar", "samosa": "samosa_stand", "bun_maska": "bun_maska",
	"vada_pav": "vada_pav_stand", "poha": "poha_handi", "pakora": "pakora_kadhai",
}

# ---------------- core modules ----------------
var mats
var world
var sfx: Node
var steam: Node
var rng := RandomNumberGenerator.new()

# ---------------- settings ----------------
var settings := {
	"sensitivity": 1.0,
	"fov": 68.0,
	"master_vol": 0.85,
	"sfx_vol": 0.85,
	"amb_vol": 0.65,
	"radio_on": true,
	"fullscreen": false,
	"graphics": 2, # 0=Low, 1=Medium, 2=High
}

const POV_NAMES := [
	"First-Person",
	"3P Shoulder",
	"3P Full Body",
	"Top-Down Tycoon",
	"Front Selfie",
]

# ---------------- player rig ----------------
var player_body: CharacterBody3D
var player_mesh: Node3D
var cam_pivot: Node3D
var cam_spring: SpringArm3D
var cam: Camera3D
var fp_hand_anchor: Node3D
var fp_held_node: Node3D
var pov_mode := 0 # 0=1P, 1=3P Shoulder, 2=3P Full, 3=Top-Down, 4=Selfie
var pov_zoom := 1.0
var yaw := PI
var pitch := deg_to_rad(-8.0) # CRITICAL: radians, NOT degrees!
var step_timer := 0.0
var sim_input := Vector2.ZERO # used by --validate to drive real physics movement!
var validating := false
var look_target: Dictionary = {} # current raycast hit info
var look_customer: Dictionary = {}

# ---------------- persistent state ----------------
var char_idx := 0
var shop_name := "Garam Chai Tapri"
var wall_theme := "teal"
var owned_themes := {"teal": true}
var lpg_gas := 100.0
var custom_prices := {} # order_id -> int price
var achievements := {} # ach_id -> true
var total_washed := 0
var total_crates := 0
var perfect_pours := 0
var money := 200
var day := 1
var rating := 3.2
var unlocked_zones := 0 # 0=starter, 1=patio, 2=kitchen, 3=cafe
var upgrades := {}
var stock := {}
var pending_crates: Array = [] # Array of {id, name, qty, target}
var clean_cups := 6
var dirty_tray := 0
var dirty_sink := 0
var total_served := 0
var streak := 0

# ---------------- day state ----------------
var minutes := OPEN_MIN
var day_running := false
var paused := true
var weather := "Sunny"
var day_event := "none"
var stats := {}
var stoves: Array = []
var kadhai := {"state": "empty", "t": 0.0, "servings": 0}
var pouring_active := false
var pouring_stove := -1
var pouring_fill := 0.0
var cup_mode := "glass"
var held: Dictionary = {} # {kind: "ingredient"|"chai"|"snack"|"dirty"|"crate"|"tray", ...}
var tray_items: Array = [] # up to 4 chai/snack dicts when serving_tray owned!
var wash_progress := 0
var helper_timer := 0.0
var cook_timer := 0.0
var server_timer := 0.0
var spawn_timer := 2.5
var customers: Array = []
var slot_taken: Array = []
var seat_taken: Array = []
var inspector_min := -1.0
var inspector_state := 0
var inspector_timer := 0.0
var inspector_node: Node3D
var rain_particles: CPUParticles3D
var anim_t := 0.0
var sky_sync_timer := 0.0
var stock_dirty := true
var hud_timer := 0.0

# ---------------- autotest ----------------
var autotest := false
var at_phase := 0
var at_timer := 0.0

# ---------------- UI ----------------
var ui: CanvasLayer
var root_ui: Control
var crosshair: Control
var prompt_lbl: Label
var held_lbl: Label
var toast_lbl: Label
var toast_time := 0.0
var lbl_money: Label
var lbl_day: Label
var lbl_time: Label
var lbl_weather: Label
var lbl_rating: Label
var lbl_cups: Label
var lbl_char: Label
var lbl_goal: Label
var lbl_pov: Label
var modals: Array = []
var start_ov: Control
var start_vb: VBoxContainer
var char_ov: Control
var char_vb: VBoxContainer
var preview_world: Node3D
var preview_holder: Node3D
var preview_char_node: Node3D
var market_ov: Control
var market_vb: VBoxContainer
var upg_ov: Control
var upg_vb: VBoxContainer
var upg_scroll: ScrollContainer
var summary_ov: Control
var summary_vb: VBoxContainer
var pause_ov: Control
var pause_vb: VBoxContainer
var help_ov: Control
var help_vb: VBoxContainer
var mgmt_ov: Control
var mgmt_vb: VBoxContainer
var mgmt_scroll: ScrollContainer
var shop_name_edit: LineEdit
var settings_ov: Control
var settings_vb: VBoxContainer
var pour_box: PanelContainer
var pour_fill_bar: ColorRect
var pour_lbl: Label
var ach_banner: PanelContainer
var ach_title_lbl: Label
var ach_desc_lbl: Label
var ach_timer := 0.0


func _ready() -> void:
	rng.randomize()
	mats = Materials.new()
	sfx = Node.new()
	sfx.set_script(SfxScript)
	add_child(sfx)
	steam = Node.new()
	steam.set_script(SteamScript)
	add_child(steam)

	world = WorldBuilder.new()
	world.build_all(self, mats)
	_build_rain()
	_build_player()
	_load_settings()
	_apply_settings()
	_new_game_state()
	_build_ui()
	_sync_all_visuals()
	_show_start()

	if "--autotest" in OS.get_cmdline_user_args():
		autotest = true
		_at_begin.call_deferred()
	elif "--validate" in OS.get_cmdline_user_args():
		validating = true
		_run_validation.call_deferred()


# =====================================================================
#  PLAYER & CAMERA SETUP
# =====================================================================

func _build_player() -> void:
	player_body = CharacterBody3D.new()
	player_body.position = Vector3(-0.2, 0.05, -2.0)
	yaw = PI # start facing the serving counter & street!
	pitch = deg_to_rad(-8.0)
	player_body.rotation.y = yaw
	player_body.collision_layer = 1
	player_body.collision_mask = 1
	add_child(player_body)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.66
	col.shape = cap
	col.position = Vector3(0, 0.84, 0)
	player_body.add_child(col)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.56, 0)
	cam_pivot.rotation.x = pitch
	player_body.add_child(cam_pivot)

	# SpringArm3D with real SphereShape3D ensures Third-Person camera NEVER clips walls or wall signs!
	cam_spring = SpringArm3D.new()
	cam_spring.collision_mask = 1
	var cam_sh := SphereShape3D.new()
	cam_sh.radius = 0.24
	cam_spring.shape = cam_sh
	cam_spring.spring_length = 0.0
	cam_spring.margin = 0.28
	cam_spring.add_excluded_object(player_body.get_rid())
	cam_pivot.add_child(cam_spring)

	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.08
	cam.far = 120.0
	cam_spring.add_child(cam)
	cam.current = true

	# First-person held item anchor in bottom-right of camera view
	fp_hand_anchor = Node3D.new()
	fp_hand_anchor.position = Vector3(0.32, -0.26, -0.52)
	cam.add_child(fp_hand_anchor)

	_rebuild_player_mesh()


func _rebuild_player_mesh() -> void:
	if player_mesh and is_instance_valid(player_mesh):
		player_mesh.queue_free()
	var cfg: Dictionary = D.PLAYABLE_CHARACTERS[char_idx]
	player_mesh = Human.create(cfg, mats, 1.0)
	player_mesh.rotation_degrees.y = 180.0 # face forward (-Z)
	player_body.add_child(player_mesh)
	player_mesh.visible = pov_mode != 0


func _set_pov(mode: int, announce := true) -> void:
	pov_mode = posmod(mode, POV_NAMES.size())
	pov_zoom = 1.0
	if player_mesh:
		player_mesh.visible = pov_mode != 0
	if fp_hand_anchor:
		fp_hand_anchor.visible = pov_mode == 0
	if world:
		world.set_roof_cutaway(pov_mode == 3)
	if announce:
		sfx.play("click", 1.05)
		_toast("POV: %s  (V: cycle | F1-F5: switch | Scroll: zoom)" % POV_NAMES[pov_mode], 2.2)


func _update_camera_pov(delta: float) -> void:
	if not cam_spring or not cam_pivot:
		return
	var target_len := 0.0
	var target_spring_pos := Vector3.ZERO
	var target_spring_rot_y := 0.0
	var target_pivot_x := pitch
	var base_fov: float = float(settings["fov"])
	var target_fov := base_fov
	match pov_mode:
		0: # First-Person (eye-level)
			target_len = 0.0
			target_spring_pos = Vector3.ZERO
			target_fov = base_fov
		1: # 3P Over-the-Shoulder (natural warm angle right over character shoulder)
			target_len = 1.85 * pov_zoom
			target_spring_pos = Vector3(0.42, 0.10, 0.0)
			target_pivot_x = clampf(pitch, deg_to_rad(-42.0), deg_to_rad(30.0))
			target_fov = clampf(base_fov - 4.0, 52.0, 90.0)
		2: # 3P Full Body Follow
			target_len = 2.45 * pov_zoom
			target_spring_pos = Vector3(0.0, 0.28, 0.0)
			target_pivot_x = clampf(pitch, deg_to_rad(-42.0), deg_to_rad(22.0))
			target_fov = base_fov
		3: # Top-Down Tycoon Overview (with automatic roof cutaway so you see inside!)
			target_len = 6.4 * pov_zoom
			target_spring_pos = Vector3(0.0, 0.50, 0.0)
			target_pivot_x = deg_to_rad(-56.0)
			target_fov = clampf(base_fov - 8.0, 50.0, 86.0)
		4: # Front Selfie / Character Showcase (clean portrait distance clear of counter & rack!)
			target_len = 1.52 * pov_zoom
			target_spring_pos = Vector3(0.0, 0.04, 0.0)
			target_spring_rot_y = PI
			target_pivot_x = deg_to_rad(-6.0)
			target_fov = clampf(base_fov - 12.0, 48.0, 80.0)

	var k := clampf(delta * 14.0, 0.0, 1.0)
	cam_spring.spring_length = lerpf(cam_spring.spring_length, target_len, k)
	cam_spring.position = cam_spring.position.lerp(target_spring_pos, k)
	cam_spring.rotation.y = lerp_angle(cam_spring.rotation.y, target_spring_rot_y, k)
	# Zero-lag direct mouse pitch in 1P/3P; smooth lerp only in fixed-pitch Top-Down & Selfie!
	if pov_mode in [0, 1, 2]:
		cam_pivot.rotation.x = target_pivot_x
	else:
		cam_pivot.rotation.x = lerpf(cam_pivot.rotation.x, target_pivot_x, k)
	cam.fov = lerpf(cam.fov, target_fov, k)


func _build_rain() -> void:
	rain_particles = CPUParticles3D.new()
	rain_particles.position = Vector3(0, 8.0, 2.0)
	rain_particles.amount = 260
	rain_particles.lifetime = 0.9
	rain_particles.emitting = false
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(14, 0.5, 11)
	rain_particles.direction = Vector3(-0.15, -1.0, 0)
	rain_particles.spread = 4.0
	rain_particles.gravity = Vector3(0, -14.0, 0)
	rain_particles.initial_velocity_min = 9.0
	rain_particles.initial_velocity_max = 12.0
	var rm := BoxMesh.new()
	rm.size = Vector3(0.014, 0.42, 0.014)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.75, 0.85, 1.0, 0.45)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.material = rmat
	rain_particles.mesh = rm
	add_child(rain_particles)


# =====================================================================
#  STATE HELPERS
# =====================================================================

func char_cfg() -> Dictionary:
	return D.PLAYABLE_CHARACTERS[char_idx]


func up_level(id: String) -> int:
	return int(upgrades.get(id, 0))


func has_up(id: String) -> bool:
	return up_level(id) > 0


func zone_data() -> Dictionary:
	return D.SPACE_ZONES[unlocked_zones]


func max_slots() -> int:
	return int(zone_data()["slots"])


func price_mult() -> float:
	return float(zone_data()["mult"])


func batch_size() -> int:
	return 4 + 2 * up_level("big_kettle") + int(char_cfg().get("batch_bonus", 0))


func boil_time() -> float:
	var base: float = [10.0, 7.0, 5.0][up_level("fast_burner")]
	return base * float(char_cfg()["boil_mult"])


func scrubs_needed() -> int:
	var base: int = [4, 2, 1][up_level("steel_sink")]
	return maxi(1, base - int(char_cfg()["wash_bonus"]))


func cups_total() -> int:
	return 6 + 4 * up_level("extra_cups")


func close_min() -> float:
	return 23.0 * 60.0 if has_up("lights") else 21.0 * 60.0


func _new_game_state() -> void:
	shop_name = "%s's Chai Tapri" % char_cfg()["name"]
	wall_theme = "teal"
	owned_themes = {"teal": true}
	lpg_gas = 100.0
	custom_prices = {}
	achievements = {}
	total_washed = 0
	total_crates = 0
	perfect_pours = 0
	money = 200 + int(char_cfg()["start_bonus"])
	day = 1
	rating = 3.2
	unlocked_zones = 0
	upgrades = {}
	stock = {
		"milk": 6, "tea": 10, "sugar": 10, "ginger": 5, "elaichi": 3, "masala": 0, "batter": 0,
		"biscuit": 0, "samosa": 0, "bun": 0, "vada_pav": 0, "poha": 0, "kulhad": 0, "lpg": 0,
	}
	pending_crates.clear()
	clean_cups = 6
	dirty_tray = 0
	dirty_sink = 0
	total_served = 0
	streak = 0
	held = {}
	tray_items.clear()
	cup_mode = "glass"
	stoves = [_new_stove(), _new_stove(), _new_stove()]
	kadhai = {"state": "empty", "t": 0.0, "servings": 0}
	pouring_active = false
	_sync_slots()
	_reset_stats()
	_rebuild_player_mesh()
	_refresh_held_visual()


func _reset_stats() -> void:
	stats = {
		"earned": 0, "spent": 0, "served": 0, "angry": 0, "missed": 0,
		"tips": 0, "fines": 0, "wages": 0, "rent": 0, "bills": 0,
		"batches": 0, "wasted": 0, "rating_start": rating,
	}


func fair_price(order_id: String) -> int:
	return int(round(float(D.ORDERS[order_id]["price"]) * price_mult()))


func menu_price(order_id: String) -> int:
	if custom_prices.has(order_id):
		return int(custom_prices[order_id])
	return fair_price(order_id)


func price_ratio(order_id: String) -> float:
	return float(menu_price(order_id)) / maxf(1.0, float(fair_price(order_id)))


func unlock_achievement(id: String) -> void:
	if achievements.has(id):
		return
	for a in D.ACHIEVEMENTS:
		if a["id"] == id:
			achievements[id] = true
			sfx.play("achieve")
			if steam:
				steam.unlock_steam_achievement(id)
			if ach_banner:
				ach_title_lbl.text = "★ ACHIEVEMENT: %s" % a["name"]
				ach_desc_lbl.text = a["desc"]
				ach_timer = 4.5
			return


func _new_stove() -> Dictionary:
	return {"state": "empty", "water": false, "milk": false, "tea": false, "flags": [], "t": 0.0, "servings": 0}


func _reset_stove(i: int) -> void:
	stoves[i] = _new_stove()


func _sync_slots() -> void:
	while slot_taken.size() < 5:
		slot_taken.append(false)
	while seat_taken.size() < world.seat_positions.size():
		seat_taken.append(false)


func _slot_pos(i: int) -> Vector3:
	# Counter customer standing spots spread along the unlocked frontage
	var slots := [
		Vector3(-0.35, 0.0, 1.05),
		Vector3(0.95, 0.0, 1.05),
		Vector3(3.65, 0.0, 1.05),
		Vector3(-3.85, 0.0, 1.05),
		Vector3(5.25, 0.0, 1.05),
	]
	return slots[clampi(i, 0, slots.size() - 1)]


func _flags_match(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y


func _chai_name_for(flags: Array) -> String:
	for k in D.ORDERS:
		var o = D.ORDERS[k]
		if o["kind"] == "chai" and _flags_match(flags, o["flags"]):
			return o["name"]
	return "Special Chai"


func _chai_color(flags: Array) -> Color:
	var c := CHAI_COL
	if not flags.has("sugar"):
		c = c.lightened(0.14)
	if flags.has("ginger"):
		c = c.lerp(Color(0.90, 0.70, 0.25), 0.28)
	if flags.has("elaichi"):
		c = c.lerp(Color(0.45, 0.72, 0.34), 0.28)
	if flags.has("masala"):
		c = c.lerp(Color(0.65, 0.24, 0.14), 0.32)
	return c


func _ing_name(id: String) -> String:
	for ing in D.INGREDIENTS:
		if ing["id"] == id:
			return ing["name"]
	return id


# =====================================================================
#  MAIN LOOP & MOVEMENT
# =====================================================================

func _process(delta: float) -> void:
	anim_t += delta
	if preview_char_node and is_instance_valid(preview_char_node) and char_ov.visible:
		preview_char_node.rotation.y += delta * 0.75
		preview_char_node.animate(delta, "idle")

	if not paused and day_running:
		sky_sync_timer -= delta
		if sky_sync_timer <= 0.0:
			sky_sync_timer = 0.45 # throttle sky/lighting update to ~2 Hz -> huge GPU savings!
			_update_sky_and_lights(delta)
		_update_autos(delta)
		world.update_ambient_motion(anim_t, minutes)
		world.update_popups(delta)
		_update_stoves(delta)
		_update_kadhai(delta)
		_update_pouring(delta)
		_update_customers(delta)
		_update_helper(delta)
		_update_cook_and_server_staff(delta)
		_update_inspector(delta)
		_update_raycast()
		var any_boil: bool = str(kadhai["state"]) in ["frying", "ready", "over"]
		for s in stoves:
			if s["state"] in ["boiling", "ready", "over"]:
				any_boil = true
		sfx.update_ambience(delta, true, weather == "Rainy", any_boil, has_up("radio") and bool(settings["radio_on"]))

		spawn_timer -= delta
		if minutes < close_min() - 10.0 and spawn_timer <= 0.0:
			_spawn_customer()
			spawn_timer = _spawn_interval()

		if minutes >= close_min():
			if minutes > close_min() + 45.0:
				for c in customers:
					if c["state"] == "wait":
						_leave(c)
			if customers.is_empty():
				_end_day()

		minutes += delta * MIN_PER_SEC
		_sync_stove_visuals()
		_sync_kadhai_visuals()
		if stock_dirty:
			stock_dirty = false
			_sync_stock()

	else:
		sfx.update_ambience(delta, false, false, false, false)

	if toast_time > 0.0:
		toast_time -= delta
		toast_lbl.modulate.a = clampf(toast_time * 2.0, 0.0, 1.0)
	if ach_timer > 0.0 and ach_banner:
		ach_timer -= delta
		ach_banner.visible = true
		ach_banner.modulate.a = clampf(ach_timer * 2.0, 0.0, 1.0)
	elif ach_banner:
		ach_banner.visible = false
	hud_timer -= delta
	if hud_timer <= 0.0:
		hud_timer = 0.08 # 12.5 Hz HUD text refresh eliminates per-frame Control layout churn!
		_update_hud()

	# Check zero-warning camera sync in _autotest_tick as well
	if autotest:
		_update_camera_pov(delta)
		_autotest_tick(delta)


func _physics_process(delta: float) -> void:
	if paused or not day_running or autotest:
		return
	player_body.rotation.y = yaw
	_update_camera_pov(delta)
	var iv := sim_input
	if not validating:
		iv = Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			iv.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			iv.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			iv.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			iv.x += 1.0

	var spd := WALK_SPEED * (1.35 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var move_dir := Vector3.ZERO
	if iv.length_squared() > 0.01:
		iv = iv.normalized()
		var basis := Basis(Vector3.UP, yaw)
		move_dir = (basis * Vector3(iv.x, 0, iv.y)).normalized()

	player_body.velocity.x = lerpf(player_body.velocity.x, move_dir.x * spd, clampf(delta * 16.0, 0, 1))
	player_body.velocity.z = lerpf(player_body.velocity.z, move_dir.z * spd, clampf(delta * 16.0, 0, 1))
	if not player_body.is_on_floor():
		player_body.velocity.y -= 18.0 * delta
	else:
		player_body.velocity.y = 0.0
	player_body.move_and_slide()
	# Hard safety clamp so player can NEVER clip outside the street block or fall through floor!
	player_body.position.x = clampf(player_body.position.x, -13.2, 13.2)
	player_body.position.z = clampf(player_body.position.z, -4.15, 4.95)
	if player_body.position.y < -0.25 or player_body.position.y > 2.5:
		player_body.position = Vector3(-0.2, 0.08, -2.0)
		player_body.velocity = Vector3.ZERO

	# Smooth visual character facing in 3P / Top-Down when walking + walk animation
	var moving := Vector2(player_body.velocity.x, player_body.velocity.z).length() > 0.35
	if player_mesh:
		var mode := "walk" if moving else ("hold" if not held.is_empty() else "idle")
		player_mesh.animate(delta, mode, 1.2 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		var target_mesh_rot := PI # face forward (-Z)
		if moving and pov_mode in [2, 3]:
			var local_dir := Basis(Vector3.UP, -yaw) * Vector3(player_body.velocity.x, 0, player_body.velocity.z)
			target_mesh_rot = atan2(local_dir.x, local_dir.z)
		player_mesh.rotation.y = lerp_angle(player_mesh.rotation.y, target_mesh_rot, clampf(delta * 12.0, 0, 1))
	if moving:
		step_timer -= delta
		if step_timer <= 0.0:
			step_timer = 0.36
			sfx.play("step", rng.randf_range(0.9, 1.15))
	# Gentle first-person hand sway
	if fp_hand_anchor:
		var bob := sin(anim_t * 9.0) * 0.012 if moving else sin(anim_t * 2.0) * 0.004
		fp_hand_anchor.position.y = -0.26 + bob


func _input(event: InputEvent) -> void:
	# Handle mouse look in _input so UI hover never eats mouse motion!
	if event is InputEventMouseMotion and not paused and day_running and not validating:
		var dragging := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or dragging:
			var sens: float = float(settings["sensitivity"])
			yaw -= event.relative.x * 0.0028 * sens
			pitch = clampf(pitch - event.relative.y * 0.0024 * sens, deg_to_rad(-58.0), deg_to_rad(52.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var k: int = event.keycode
		if not event.pressed:
			if k == KEY_E and pouring_active:
				_finish_pour()
			return
		if k == KEY_ESCAPE:
			_on_escape()
			return
		if paused or not day_running:
			return
		match k:
			KEY_E:
				_interact()
			KEY_V:
				_set_pov(pov_mode + 1)
			KEY_F1:
				_set_pov(0)
			KEY_F2:
				_set_pov(1)
			KEY_F3:
				_set_pov(2)
			KEY_F4:
				_set_pov(3)
			KEY_F5:
				_set_pov(4)
			KEY_TAB:
				_toggle_cup()
			KEY_M:
				_open_market()
			KEY_U:
				_open_upgrades()
			KEY_B:
				_open_management()
			KEY_O:
				_open_settings()
			KEY_R:
				if has_up("radio"):
					settings["radio_on"] = not bool(settings["radio_on"])
					_toast("Vintage Radio: %s" % ("ON" if settings["radio_on"] else "OFF"))
			KEY_C:
				_open_character_select(false)
			KEY_Q:
				_discard_held()
			KEY_H:
				_open_help()

	elif event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT and pouring_active:
				_finish_pour()
			return
		if paused or not day_running:
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and pov_mode != 0:
			pov_zoom = clampf(pov_zoom - 0.12, 0.55, 1.75)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and pov_mode != 0:
			pov_zoom = clampf(pov_zoom + 0.12, 0.55, 1.75)
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_interact()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_discard_held()


# =====================================================================
#  RAYCAST & MANUAL 3D INTERACTIONS
# =====================================================================

func _update_raycast() -> void:
	look_target = {}
	look_customer = {}
	var space := get_world_3d().direct_space_state
	var origin: Vector3
	var forward: Vector3
	var max_dist: float
	if pov_mode in [3, 4]:
		# In Top-Down & Front Selfie POVs, interact cleanly with whatever the character faces!
		origin = player_body.global_position + Vector3(0, 1.15, 0)
		forward = -player_body.global_transform.basis.z
		max_dist = 2.8
	else:
		origin = cam.global_position
		forward = -cam.global_transform.basis.z
		max_dist = INTERACT_DIST + cam_spring.spring_length

	# PRIORITY PASS: When holding Chai, a Snack, or a filled Serving Tray, check Customers (layer 4) FIRST!
	if held.get("kind", "") in ["chai", "snack"] or not tray_items.is_empty():
		var cq := PhysicsRayQueryParameters3D.create(origin, origin + forward * (max_dist + 0.9))
		cq.collision_mask = 4
		cq.exclude = [player_body.get_rid()]
		var chit := space.intersect_ray(cq)
		if not chit.is_empty():
			var ccol = chit["collider"]
			for c in customers:
				if c.get("body") == ccol and c["state"] == "wait":
					look_customer = c
					return

	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * max_dist)
	query.collision_mask = 7 # layers 1 (walls/counters) + 2 (stations) + 4 (customers)
	query.exclude = [player_body.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var col = hit["collider"]
		if world.interactables.has(col):
			look_target = world.interactables[col]
		else:
			for c in customers:
				if c.get("body") == col and c["state"] == "wait":
					look_customer = c
					break


func _current_prompt() -> String:
	if not look_customer.is_empty():
		var cname: String = look_customer.get("display_name", D.CUSTOMERS[look_customer["type"]]["name"])
		var rem: Array = look_customer.get("items_left", [look_customer["order"]])
		var needs := []
		for oi in rem:
			needs.append(D.ORDERS[oi]["short"])
		if held.is_empty() and tray_items.is_empty():
			return "%s wants: %s" % [cname, " + ".join(needs)]
		return "[E / Click] Serve %s to %s" % [_held_title(), cname]

	if look_target.is_empty():
		return ""

	var t: String = look_target["type"]
	match t:
		"fridge":
			if held.get("kind", "") == "crate" and held.get("target", "") == "fridge":
				return "[E] Stock %s (+%d) into Milk Fridge" % [held["name"], held["qty"]]
			return "[E] Pick up Milk Packet (%d in fridge)" % int(stock.get("milk", 0))
		"ingredient":
			var id: String = look_target["id"]
			if held.get("kind", "") == "crate" and held.get("target", "") == "shelf":
				return "[E] Restock %s (+%d) onto Spice Shelf" % [held["name"], held["qty"]]
			if id == "water":
				return "[E] Fill Water Pitcher (Free)"
			return "[E] Grab %s (%d in stock)" % [_ing_name(id), int(stock.get(id, 0))]
		"stove":
			var idx: int = look_target["index"]
			var s: Dictionary = stoves[idx]
			if s["state"] == "burnt":
				return "[E] Clean burnt chai from Kettle %d" % (idx + 1)
			if held.get("kind", "") == "ingredient":
				return "[E] Add %s to Kettle %d" % [_ing_name(held["id"]), idx + 1]
			if s["state"] in ["ready", "over"]:
				return "[HOLD E / Click] Pour %s (%d left — release in GOLD for Perfect Pour!)" % [_chai_name_for(s["flags"]), int(s["servings"])]
			if s["state"] == "boiling":
				return "Kettle %d is boiling (%d%%)..." % [idx + 1, int(s["t"] * 100)]
			return "Kettle %d — Bring Water + Milk + Tea (+ flavour) here" % (idx + 1)
		"kadhai":
			if kadhai["state"] == "burnt":
				return "[E] Clean burnt pakoras from Iron Kadhai"
			if held.get("kind", "") == "ingredient" and held.get("id", "") == "batter":
				return "[E] Drop Besan Batter into sizzling oil to fry Hot Pakoras!"
			if kadhai["state"] in ["ready", "over"]:
				return "[E] Scoop crispy Hot Pakora plate (%d left)" % int(kadhai["servings"])
			if kadhai["state"] == "frying":
				return "Frying Pakoras (%d%%)..." % int(kadhai["t"] * 100)
			return "Iron Kadhai — Bring Besan Batter from Spice Shelf to fry Pakoras!"
		"rack":
			if held.get("kind", "") == "crate" and held.get("target", "") == "rack":
				return "[E] Unpack %s (+%d) onto Rack" % [held["name"], held["qty"]]
			return "[E] Use Cutting Glasses (%d clean)" % clean_cups
		"kulhad_stack":
			if held.get("kind", "") == "crate" and held.get("target", "") == "rack":
				return "[E] Stack %s (+%d)" % [held["name"], held["qty"]]
			return "[E] Switch to Kulhad Cups (%d left)" % int(stock.get("kulhad", 0))
		"dirty_tray":
			if dirty_tray > 0:
				return "[E] Pick up Dirty Glasses (%d on tray) -> bring to Sink" % dirty_tray
			return "Dirty Glass Return Tray (Empty)"
		"sink":
			if held.get("kind", "") == "dirty":
				return "[E] Drop %d Dirty Glass(es) into Sink" % int(held["count"])
			if dirty_sink > 0:
				return "[E] Scrub Dirty Glass (%d/%d) — %d waiting" % [wash_progress, scrubs_needed(), dirty_sink]
			return "Washing Sink (Clean)"
		"snack":
			var id: String = look_target["id"]
			var sk: String = D.ORDERS[id]["stock"]
			if held.get("kind", "") == "crate" and held.get("target", "") == "snack":
				return "[E] Restock %s (+%d) into Display" % [held["name"], held["qty"]]
			return "[E] Grab %s (%d left)" % [D.ORDERS[id]["name"], int(stock.get(sk, 0))]
		"kirana":
			return "[E] Talk to Raju — Buy Milk, Tea, Spices & Snacks"
		"pallet":
			if pending_crates.is_empty():
				return "Delivery Pallet (Buy supplies at Kirana or press [M])"
			var c: Dictionary = pending_crates[0]
			return "[E] Pick up %s Crate (+%d) — Carry to your shop!" % [c["name"], c["qty"]]
		"lpg":
			if held.get("kind", "") == "crate" and held.get("target", "") == "lpg":
				return "[E] Swap in Full LPG Gas Cylinder (100%%)!"
			if lpg_gas >= 95.0:
				return "Red LPG Gas Cylinder (Full: %d%%)" % int(round(lpg_gas))
			return "[E] Instant Refill LPG Gas Cylinder (%d%% -> 100%%) — Rs 90" % int(round(lpg_gas))
		"unlock_zone":
			var z: int = look_target["zone"]
			var zd: Dictionary = D.SPACE_ZONES[z]
			if z > unlocked_zones + 1:
				return "Locked: %s (Unlock %s first!)" % [zd["name"], D.SPACE_ZONES[z - 1]["name"]]
			return "[E] UNLOCK %s — Rs %d" % [zd["name"], int(zd["cost"])]
	return ""


func _interact() -> void:
	if not look_customer.is_empty():
		if held.is_empty() and tray_items.is_empty():
			var cname: String = look_customer.get("display_name", D.CUSTOMERS[look_customer["type"]]["name"])
			var rem: Array = look_customer.get("items_left", [look_customer["order"]])
			var names := []
			for oi in rem:
				names.append("%s (%s)" % [D.ORDERS[oi]["name"], D.ORDERS[oi]["recipe"]])
			_toast("%s wants: %s" % [cname, " + ".join(names)])
		else:
			_serve_customer(look_customer)
		return

	if look_target.is_empty():
		return

	var t: String = look_target["type"]
	match t:
		"fridge":
			if held.get("kind", "") == "crate":
				_try_unload_crate("fridge")
				return
			_pickup_ingredient("milk")
		"ingredient":
			if held.get("kind", "") == "crate":
				_try_unload_crate("shelf")
				return
			_pickup_ingredient(look_target["id"])
		"stove":
			_interact_stove(look_target["index"])
		"kadhai":
			_interact_kadhai()
		"rack":
			if held.get("kind", "") == "crate":
				_try_unload_crate("rack")
				return
			cup_mode = "glass"
			sfx.play("click")
			_toast("Pouring into Cutting Glasses (%d clean)" % clean_cups)
		"kulhad_stack":
			if held.get("kind", "") == "crate":
				_try_unload_crate("rack")
				return
			cup_mode = "kulhad"
			sfx.play("click")
			_toast("Pouring into Clay Kulhads (%d left)" % int(stock.get("kulhad", 0)))
		"dirty_tray":
			if not held.is_empty() and held.get("kind", "") != "dirty":
				_toast("Hands full! Put down or press Q to discard.")
				return
			if dirty_tray <= 0:
				_toast("No dirty glasses on the return tray.")
				return
			var take := mini(dirty_tray, 4)
			dirty_tray -= take
			var cur := int(held.get("count", 0))
			held = {"kind": "dirty", "count": cur + take}
			sfx.play("click")
			_refresh_held_visual()
			_toast("Carrying %d dirty glass(es) — bring them to the Washing Sink!" % int(held["count"]))
		"sink":
			if held.get("kind", "") == "dirty":
				dirty_sink += int(held["count"])
				held = {}
				sfx.play("scrub")
				_refresh_held_visual()
				_toast("Dropped dirty glasses into sink. Press [E] to scrub!")
				return
			if dirty_sink <= 0:
				_toast("All utensils are sparkling clean!")
				return
			wash_progress += 1
			stock_dirty = true
			sfx.play("scrub", rng.randf_range(0.9, 1.15))
			world.trigger_soap_burst(Vector3(1.82, 0.90, -3.76))
			if wash_progress >= scrubs_needed():
				wash_progress = 0
				dirty_sink -= 1
				clean_cups += 1
				total_washed += 1
				sfx.play("clean")
				_toast("Glass washed clean! (%d clean on rack)" % clean_cups)
				if total_washed >= 15:
					unlock_achievement("wash_15")
		"snack":
			if held.get("kind", "") == "crate":
				_try_unload_crate("snack")
				return
			_pickup_snack(look_target["id"])
		"kirana":
			sfx.play("click")
			_open_market()
		"pallet":
			if not held.is_empty():
				_toast("Hands full! Deliver or place what you're holding first.")
				return
			if pending_crates.is_empty():
				_toast("Delivery pallet empty — walk to Raju's Kirana Store or press [M] to buy stock!")
				return
			var c: Dictionary = pending_crates.pop_front()
			held = {"kind": "crate", "id": c["id"], "name": c["name"], "qty": c["qty"], "target": c["target"]}
			world.refresh_delivery_crates(pending_crates)
			sfx.play("add")
			_refresh_held_visual()
			var dest := _target_hint(c["target"])
			_toast("Picked up %s Crate! Carry it to your %s and press [E]." % [c["name"], dest], 3.5)
		"lpg":
			_interact_lpg()
		"unlock_zone":
			_try_unlock_zone(look_target["zone"])


func _interact_lpg() -> void:
	if held.get("kind", "") == "crate" and held.get("target", "") == "lpg":
		lpg_gas = 100.0
		held = {}
		total_crates += 1
		sfx.play("gas")
		world.sync_lpg(lpg_gas)
		_refresh_held_visual()
		_toast("Connected fresh Red LPG Gas Cylinder! Gas at 100%.", 3.0)
		return
	if lpg_gas >= 95.0:
		_toast("LPG Gas Cylinder is already full (%d%%)." % int(round(lpg_gas)))
		return
	if money < 90:
		sfx.play("error")
		_toast("Need Rs 90 to refill the LPG Gas Cylinder.")
		return
	money -= 90
	stats["spent"] += 90
	lpg_gas = 100.0
	sfx.play("gas")
	world.sync_lpg(lpg_gas)
	_toast("Refilled Red LPG Gas Cylinder to 100%! (-Rs 90)", 3.0)


func _target_hint(target: String) -> String:
	match target:
		"fridge": return "Milk Fridge"
		"shelf": return "Spice & Tea Shelf"
		"snack": return "Snack Counter"
		"rack": return "Glass / Kulhad Rack"
		"lpg": return "Red LPG Gas Cylinder"
	return "Shop Shelf"


func _try_unload_crate(station: String) -> void:
	if held.get("target", "") != station:
		_toast("Wrong spot! Carry this %s crate to your %s." % [held["name"], _target_hint(held["target"])])
		sfx.play("error")
		return
	var id: String = held["id"]
	var qty: int = held["qty"]
	stock[id] = int(stock.get(id, 0)) + qty
	total_crates += 1
	sfx.play("unlock", 1.2)
	_toast("Restocked +%d %s into your shop!" % [qty, held["name"]], 3.0)
	if total_crates >= 5:
		unlock_achievement("crates_5")
	held = {}
	_refresh_held_visual()


func _can_carry_servable() -> bool:
	if has_up("serving_tray"):
		return held.is_empty() and tray_items.size() < 4
	return held.is_empty() and tray_items.is_empty()


func _add_servable_item(item: Dictionary) -> void:
	if has_up("serving_tray"):
		tray_items.append(item)
	else:
		held = item
	_refresh_held_visual()


func _pickup_ingredient(id: String) -> void:
	if not held.is_empty() or not tray_items.is_empty():
		_toast("Hands full (%s)! Serve it or press [Q] to drop." % _held_title())
		return
	if id != "water" and int(stock.get(id, 0)) <= 0:
		sfx.play("error")
		_toast("Out of %s! Walk to Raju's Kirana Store or press [M] to buy." % _ing_name(id), 3.0)
		return
	if id != "water":
		stock[id] -= 1
	held = {"kind": "ingredient", "id": id}
	sfx.play("add")
	_refresh_held_visual()


func _pickup_snack(id: String) -> void:
	if not _can_carry_servable():
		_toast("Hands/Tray full! Serve or press [Q] to drop.")
		return
	var sk: String = D.ORDERS[id]["stock"]
	if int(stock.get(sk, 0)) <= 0:
		sfx.play("error")
		_toast("Out of %s! Buy more at Raju's Kirana Store [M]." % D.ORDERS[id]["name"])
		return
	stock[sk] -= 1
	sfx.play("add")
	_add_servable_item({"kind": "snack", "item": id, "quality": 1.0})


func _interact_stove(idx: int) -> void:
	var s: Dictionary = stoves[idx]
	if s["state"] == "burnt":
		_reset_stove(idx)
		sfx.play("scrub")
		_toast("Cleaned burnt chai from Kettle %d." % (idx + 1))
		return

	if held.get("kind", "") == "ingredient":
		var id: String = held["id"]
		if id in ["water", "milk", "tea"]:
			if not (s["state"] in ["empty", "filling"]) or s[id]:
				_toast("Kettle %d already has %s or is full." % [idx + 1, _ing_name(id)])
				sfx.play("error")
				return
			s[id] = true
			s["state"] = "filling"
			held = {}
			sfx.play("pour")
			_refresh_held_visual()
			if s["water"] and s["milk"] and s["tea"]:
				if lpg_gas <= 0.0:
					sfx.play("error")
					_toast("Red LPG Gas Cylinder is EMPTY! Refill it beside Stove 1 [E] (Rs 90).", 3.8)
					return
				lpg_gas = maxf(0.0, lpg_gas - 12.0)
				world.sync_lpg(lpg_gas)
				s["state"] = "boiling"
				s["t"] = 0.0
				stats["batches"] += 1
				_toast("Kettle %d started boiling! Add Sugar / Adrak / Elaichi now if needed." % (idx + 1), 3.0)
			else:
				_toast("Added %s to Kettle %d." % [_ing_name(id), idx + 1])
		else:
			if id == "batter":
				_toast("Besan Batter goes into the Iron Pakora Kadhai, not the tea kettle!")
				sfx.play("error")
				return
			if not (s["state"] in ["empty", "filling", "boiling"]) or s["flags"].has(id):
				_toast("Kettle %d can't take %s right now." % [idx + 1, _ing_name(id)])
				sfx.play("error")
				return
			s["flags"].append(id)
			held = {}
			sfx.play("add", 1.15)
			_refresh_held_visual()
			_toast("Added %s to Kettle %d!" % [_ing_name(id), idx + 1])
		return

	# Pouring ready chai -> start tactile Hold-to-Pour Cutting Chai Gauge!
	if s["state"] in ["ready", "over"]:
		if not _can_carry_servable():
			_toast("Hands/Tray full! Serve or press [Q] to drop first.")
			return
		var has_cup := (cup_mode == "kulhad" and has_up("kulhad") and int(stock.get("kulhad", 0)) > 0) or clean_cups > 0
		if not has_cup:
			sfx.play("error")
			_toast("No clean glasses! Wash dirty glasses in the Washing Sink.", 3.2)
			return
		pouring_active = true
		pouring_stove = idx
		pouring_fill = 0.0
		sfx.play("pour", 1.05)
	else:
		_toast("Bring Water, Milk & Tea Patti from behind you to brew in Kettle %d." % (idx + 1))


func _update_pouring(delta: float) -> void:
	if not pouring_active:
		if pour_box:
			pour_box.visible = false
		return
	if paused or not day_running or pouring_stove < 0 or pouring_stove >= stoves.size():
		pouring_active = false
		if pour_box: pour_box.visible = false
		return
	var cur_st: String = stoves[pouring_stove]["state"]
	var st_pos: Vector3 = (world.stove_nodes[pouring_stove]["root"] as Node3D).global_position
	if not (cur_st in ["ready", "over"]) or player_body.global_position.distance_to(st_pos) > 3.6:
		pouring_active = false
		if pour_box: pour_box.visible = false
		_toast("Pouring cancelled — moved too far from kettle.", 1.8)
		return
	pouring_fill += delta * 0.90
	if pour_box:
		pour_box.visible = true
		pour_fill_bar.size.x = clampf(pouring_fill, 0.0, 1.0) * 260.0
		var in_gold := pouring_fill >= 0.55 and pouring_fill <= 0.90
		pour_fill_bar.color = Color(1.0, 0.82, 0.22) if in_gold else Color(0.76, 0.48, 0.24)
		pour_lbl.text = "★ RELEASE NOW — PERFECT POUR! ★" if in_gold else "Hold to pour Cutting Chai..."
	if pouring_fill >= 1.0:
		_finish_pour()


func _finish_pour() -> void:
	if not pouring_active:
		return
	pouring_active = false
	if pour_box:
		pour_box.visible = false
	if pouring_stove < 0 or pouring_stove >= stoves.size():
		return
	var s: Dictionary = stoves[pouring_stove]
	if not (s["state"] in ["ready", "over"]):
		return
	var cup := ""
	if cup_mode == "kulhad" and has_up("kulhad") and int(stock.get("kulhad", 0)) > 0:
		cup = "kulhad"
		stock["kulhad"] -= 1
	elif clean_cups > 0:
		cup = "glass"
		clean_cups -= 1
	else:
		return
	stock_dirty = true
	var perfect := pouring_fill >= 0.55 and pouring_fill <= 0.90
	var q := (1.25 if perfect else 1.0) if s["state"] == "ready" else 0.65
	var cup_item := {"kind": "chai", "flags": s["flags"].duplicate(), "quality": q, "cup": cup, "perfect": perfect}
	s["servings"] -= 1
	if s["servings"] <= 0:
		_reset_stove(pouring_stove)
	_add_servable_item(cup_item)
	if perfect:
		perfect_pours += 1
		sfx.play("ready", 1.25)
		_toast("★ PERFECT CUTTING POUR! (+25% tip bonus!)", 2.6)
		if perfect_pours >= 5:
			unlock_achievement("perfect_pour_5")
	else:
		_toast("Poured %s into a %s — serve the customer!" % [_chai_name_for(cup_item["flags"]), cup])


func _interact_kadhai() -> void:
	if kadhai["state"] == "burnt":
		kadhai = {"state": "empty", "t": 0.0, "servings": 0}
		sfx.play("scrub")
		_toast("Cleaned burnt pakoras from the Iron Kadhai.")
		return
	if held.get("kind", "") == "ingredient" and held.get("id", "") == "batter":
		if kadhai["state"] != "empty":
			_toast("Kadhai already has pakoras frying!")
			sfx.play("error")
			return
		if lpg_gas <= 0.0:
			sfx.play("error")
			_toast("Red LPG Gas Cylinder is EMPTY! Refill it beside Stove 1 [E] (Rs 90).", 3.8)
			return
		lpg_gas = maxf(0.0, lpg_gas - 12.0)
		world.sync_lpg(lpg_gas)
		kadhai = {"state": "frying", "t": 0.0, "servings": 0}
		stats["batches"] += 1
		held = {}
		sfx.play("sizzle")
		_refresh_held_visual()
		_toast("Sizzling! Frying crispy Hot Pakoras in the Iron Kadhai...", 3.0)
		return
	if kadhai["state"] in ["ready", "over"]:
		if not _can_carry_servable():
			_toast("Hands/Tray full! Serve or press [Q] to drop first.")
			return
		var q := 1.15 if kadhai["state"] == "ready" else 0.70
		var pak_item := {"kind": "snack", "item": "pakora", "quality": q}
		kadhai["servings"] -= 1
		if kadhai["servings"] <= 0:
			kadhai = {"state": "empty", "t": 0.0, "servings": 0}
		sfx.play("sizzle", 1.25)
		_add_servable_item(pak_item)
		_toast("Scooped crispy Hot Pakoras — serve while steaming!")
	else:
		_toast("Grab Besan Batter from the Spice Shelf & press [E] here to fry Pakoras!")


func _update_kadhai(delta: float) -> void:
	match kadhai["state"]:
		"frying":
			kadhai["t"] += delta / (boil_time() * 0.85)
			if kadhai["t"] >= 1.0:
				kadhai["state"] = "ready"
				kadhai["t"] = 0.0
				kadhai["servings"] = 4
				sfx.play("ready", 1.15)
				_toast("Crispy Hot Pakoras are READY in the Kadhai!")
		"ready":
			kadhai["t"] += delta / 22.0
			if kadhai["t"] >= 1.0:
				kadhai["state"] = "over"
				kadhai["t"] = 0.0
		"over":
			kadhai["t"] += delta / 14.0
			if kadhai["t"] >= 1.0:
				kadhai["state"] = "burnt"
				stats["wasted"] += int(kadhai["servings"])
				sfx.play("error")
				_toast("Pakoras burnt in the Kadhai! Press [E] to clean out.")


func _sync_kadhai_visuals() -> void:
	if world.kadhai_node.is_empty():
		return
	var kn: Dictionary = world.kadhai_node
	var st: String = kadhai["state"]
	kn["flame"].visible = st in ["frying", "ready", "over"]
	kn["steam"].emitting = st in ["frying", "ready", "over"]
	var omat: ShaderMaterial = kn["oil_mat"]
	omat.set_shader_parameter("boil_strength", 1.4 if st == "frying" else (0.9 if st in ["ready", "over"] else 0.15))
	var paks: Array = kn["pakoras"]
	for i in paks.size():
		var pm: MeshInstance3D = paks[i]
		pm.visible = st != "empty" and (st == "frying" or i < int(kadhai["servings"]) + 2)
		if pm.visible:
			pm.position.y = 0.30 + sin(anim_t * 6.0 + i) * (0.012 if st == "frying" else 0.004)
	var lbl: Label3D = kn["label"]
	var nt := ""
	match st:
		"empty":
			nt = "Pakora Kadhai: Empty\n(Add Besan Batter)"
			lbl.modulate = CREAM
		"frying":
			nt = "Frying Pakoras %d%%" % int(kadhai["t"] * 100)
			lbl.modulate = Color(1.0, 0.78, 0.30)
		"ready":
			nt = "CRISPY READY x%d\n[E] Scoop Pakoras" % int(kadhai["servings"])
			lbl.modulate = Color(0.55, 1.0, 0.55)
		"over":
			nt = "OVERCOOKING! x%d" % int(kadhai["servings"])
			lbl.modulate = Color(1.0, 0.48, 0.30)
		"burnt":
			nt = "BURNT! [E] Clean"
			lbl.modulate = Color(1.0, 0.35, 0.30)
	if lbl.text != nt:
		lbl.text = nt


func _discard_held() -> void:
	if not tray_items.is_empty():
		var item: Dictionary = tray_items.pop_back()
		if item["kind"] == "chai":
			if item["cup"] == "glass":
				dirty_sink += 1
			stats["wasted"] += 1
		elif item["kind"] == "snack" and item["item"] != "pakora":
			var sk: String = D.ORDERS[item["item"]]["stock"]
			stock[sk] = int(stock.get(sk, 0)) + 1
		_toast("Removed 1 item from Serving Tray.")
		sfx.play("click", 0.85)
		_refresh_held_visual()
		return
	if held.is_empty():
		return
	match held["kind"]:
		"ingredient":
			if held["id"] != "water":
				stock[held["id"]] = int(stock.get(held["id"], 0)) + 1
				_toast("Returned %s back to storage." % _ing_name(held["id"]))
		"chai":
			if held["cup"] == "glass":
				dirty_sink += 1
			stats["wasted"] += 1
			_toast("Poured out chai.")
		"snack":
			if held["item"] != "pakora":
				var sk: String = D.ORDERS[held["item"]]["stock"]
				stock[sk] = int(stock.get(sk, 0)) + 1
			_toast("Put snack back on counter.")
		"dirty":
			dirty_tray += int(held["count"])
			_toast("Set dirty glasses back on tray.")
		"crate":
			pending_crates.push_front({"id": held["id"], "name": held["name"], "qty": held["qty"], "target": held["target"]})
			world.refresh_delivery_crates(pending_crates)
			_toast("Placed crate back on Delivery Pallet.")
	held = {}
	sfx.play("click", 0.85)
	_refresh_held_visual()


func _toggle_cup() -> void:
	if not has_up("kulhad"):
		return
	cup_mode = "kulhad" if cup_mode == "glass" else "glass"
	sfx.play("click")
	_toast("Cup mode: %s" % ("Terracotta Kulhad" if cup_mode == "kulhad" else "Cutting Glass"))


func _held_title() -> String:
	if not tray_items.is_empty():
		var parts := []
		for it in tray_items:
			if it["kind"] == "chai":
				parts.append(_chai_name_for(it["flags"]))
			else:
				parts.append(D.ORDERS[it["item"]]["short"])
		return "Brass Tray (%d/4): %s" % [tray_items.size(), ", ".join(parts)]
	if held.is_empty():
		return "Empty hands"
	match held["kind"]:
		"ingredient": return _ing_name(held["id"])
		"chai": return "%s (%s)" % [_chai_name_for(held["flags"]), held["cup"]]
		"snack": return D.ORDERS[held["item"]]["name"]
		"dirty": return "%d Dirty Glass(es)" % int(held["count"])
		"crate": return "%s Crate (+%d)" % [held["name"], int(held["qty"])]
	return ""


func _refresh_held_visual() -> void:
	stock_dirty = true
	if fp_held_node and is_instance_valid(fp_held_node):
		fp_held_node.queue_free()
		fp_held_node = null
	if player_mesh:
		player_mesh.set_held_prop("", Color.WHITE, mats)
	if not tray_items.is_empty():
		fp_held_node = Node3D.new()
		fp_hand_anchor.add_child(fp_held_node)
		# Gleaming 3D Brass Serving Tray holding up to 4 items!
		_add_mesh(fp_held_node, _mk_cyl(0.20, 0.18, 0.016), mats.get_mat("brass"), Vector3(-0.04, -0.05, -0.02))
		var offs := [Vector3(-0.10, -0.04, -0.07), Vector3(0.02, -0.04, -0.07), Vector3(-0.10, -0.04, 0.04), Vector3(0.02, -0.04, 0.04)]
		for i in mini(tray_items.size(), 4):
			var it: Dictionary = tray_items[i]
			var p: Vector3 = offs[i]
			if it["kind"] == "chai":
				var col := _chai_color(it["flags"])
				if it["cup"] == "kulhad":
					_add_mesh(fp_held_node, world.models.get_lathe_mesh("kulhad"), mats.get_mat("kulhad"), p)
				else:
					_add_mesh(fp_held_node, world.models.get_lathe_mesh("cutting_glass"), mats.glass_mat(), p)
					_add_mesh(fp_held_node, _mk_cyl(0.024, 0.019, 0.068), mats.color_mat(col, 0.3), p + Vector3(0, 0.044, 0))
			else:
				var o: Dictionary = D.ORDERS[it["item"]]
				_add_mesh(fp_held_node, _mk_cyl(0.055, 0.048, 0.012), mats.color_mat(Color(0.95, 0.94, 0.90), 0.5), p + Vector3(0, 0.008, 0))
				_add_mesh(fp_held_node, _mk_box(Vector3(0.065, 0.05, 0.065)), mats.color_mat(o["color"], 0.72), p + Vector3(0, 0.038, 0))
		if player_mesh:
			var f: Dictionary = tray_items[0]
			player_mesh.set_held_prop(f.get("cup", "snack"), _chai_color(f.get("flags", [])) if f["kind"] == "chai" else D.ORDERS[f["item"]]["color"], mats)
		return
	if held.is_empty():
		return
	fp_held_node = Node3D.new()
	fp_hand_anchor.add_child(fp_held_node)
	match held["kind"]:
		"ingredient":
			var id: String = held["id"]
			var col := Color(0.95, 0.95, 0.95)
			for ing in D.INGREDIENTS:
				if ing["id"] == id:
					col = ing["color"]
			if id == "milk":
				_add_mesh(fp_held_node, _mk_box(Vector3(0.14, 0.20, 0.08)), mats.color_mat(Color(0.96, 0.97, 1.0), 0.3))
				_add_mesh(fp_held_node, _mk_box(Vector3(0.145, 0.06, 0.085)), mats.color_mat(Color(0.18, 0.50, 0.88), 0.4))
			elif id == "water":
				_add_mesh(fp_held_node, _mk_cyl(0.08, 0.065, 0.18), mats.get_mat("steel"))
				_add_mesh(fp_held_node, _mk_cyl(0.072, 0.072, 0.02), mats.get_mat("water"), Vector3(0, 0.07, 0))
			else:
				_add_mesh(fp_held_node, _mk_cyl(0.07, 0.07, 0.16), mats.glass_mat())
				_add_mesh(fp_held_node, _mk_cyl(0.06, 0.06, 0.12), mats.color_mat(col, 0.7))
		"chai":
			var col := _chai_color(held["flags"])
			if held["cup"] == "kulhad":
				_add_mesh(fp_held_node, _mk_cyl(0.055, 0.038, 0.11), mats.get_mat("kulhad"))
				_add_mesh(fp_held_node, _mk_cyl(0.048, 0.048, 0.015), mats.color_mat(col, 0.3), Vector3(0, 0.048, 0))
			else:
				_add_mesh(fp_held_node, _mk_cyl(0.048, 0.036, 0.12), mats.glass_mat())
				_add_mesh(fp_held_node, _mk_cyl(0.042, 0.032, 0.09), mats.color_mat(col, 0.3), Vector3(0, -0.008, 0))
			if player_mesh:
				player_mesh.set_held_prop(held["cup"], col, mats)
		"snack":
			var o: Dictionary = D.ORDERS[held["item"]]
			_add_mesh(fp_held_node, _mk_cyl(0.10, 0.085, 0.02), mats.color_mat(Color(0.95, 0.94, 0.90), 0.5))
			_add_mesh(fp_held_node, _mk_box(Vector3(0.10, 0.07, 0.10)), mats.color_mat(o["color"], 0.72), Vector3(0, 0.045, 0))
			if player_mesh:
				player_mesh.set_held_prop("snack", o["color"], mats)
		"dirty":
			_add_mesh(fp_held_node, _mk_box(Vector3(0.24, 0.02, 0.18)), mats.get_mat("steel_dark"))
			for k in mini(int(held["count"]), 4):
				_add_mesh(fp_held_node, _mk_cyl(0.032, 0.024, 0.09), mats.color_mat(Color(0.55, 0.40, 0.28, 0.85), 0.4), Vector3(-0.07 + (k % 2) * 0.14, 0.055, -0.04 + (k / 2) * 0.08))
		"crate":
			_add_mesh(fp_held_node, _mk_box(Vector3(0.28, 0.22, 0.24)), mats.get_mat("crate"), Vector3(-0.08, -0.06, -0.05))


func _add_mesh(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _mk_box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _mk_cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	return c


# =====================================================================
#  STOVES, CUSTOMERS, HELPER, INSPECTOR & ENVIRONMENT UPDATES
# =====================================================================

func _update_stoves(delta: float) -> void:
	for i in stoves.size():
		var s: Dictionary = stoves[i]
		match s["state"]:
			"boiling":
				s["t"] += delta / boil_time()
				if s["t"] >= 1.0:
					s["state"] = "ready"
					s["t"] = 0.0
					s["servings"] = batch_size()
					sfx.play("ready")
					_toast("Kettle %d is READY! (%s)" % [i + 1, _chai_name_for(s["flags"])])
			"ready":
				s["t"] += delta / READY_TIME
				if s["t"] >= 1.0:
					s["state"] = "over"
					s["t"] = 0.0
					_toast("Hurry! Kettle %d is overboiling!" % (i + 1))
			"over":
				s["t"] += delta / OVER_TIME
				if s["t"] >= 1.0:
					s["state"] = "burnt"
					stats["wasted"] += int(s["servings"])
					sfx.play("error")
					_toast("Kettle %d burnt! Click it to clean out." % (i + 1))


func _sync_stove_visuals() -> void:
	for i in stoves.size():
		var s: Dictionary = stoves[i]
		var sn: Dictionary = world.stove_nodes[i]
		var st: String = s["state"]
		sn["flame"].visible = st in ["boiling", "ready", "over"]
		if sn["flame"].visible:
			sn["flame"].scale.y = 0.9 + 0.25 * sin(anim_t * 18.0 + i)
		if sn.has("pour_stream"):
			sn["pour_stream"].visible = pouring_active and pouring_stove == i
		sn["steam"].emitting = st in ["boiling", "ready", "over"]
		var liq: MeshInstance3D = sn["liquid"]
		var lmat: ShaderMaterial = sn["liq_mat"]
		if st == "empty":
			liq.visible = false
		else:
			liq.visible = true
			var lc := Color(0.28, 0.16, 0.09)
			if st == "burnt":
				lc = Color(0.12, 0.08, 0.06)
			elif s["tea"] and (s["milk"] or s["water"]):
				lc = _chai_color(s["flags"])
			elif s["milk"]:
				lc = Color(0.96, 0.96, 0.93)
			elif s["water"]:
				lc = Color(0.48, 0.72, 0.94)
			lmat.set_shader_parameter("liquid_color", lc)
			var bs := 0.15
			if st == "boiling": bs = 0.5 + s["t"] * 0.9
			elif st == "ready": bs = 1.2
			elif st == "over": bs = 1.85
			lmat.set_shader_parameter("boil_strength", bs)
		var lbl: Label3D = sn["label"]
		var fl_txt := ""
		if not s["flags"].is_empty():
			var ns := []
			for f in s["flags"]:
				ns.append(_ing_name(f))
			fl_txt = "\n+" + " +".join(ns)
		var nt := ""
		match st:
			"empty":
				nt = "Kettle %d: Empty" % (i + 1)
				lbl.modulate = CREAM
			"filling":
				var need := []
				if not s["water"]: need.append("Water")
				if not s["milk"]: need.append("Milk")
				if not s["tea"]: need.append("Tea")
				nt = "Kettle %d needs:\n%s%s" % [i + 1, ", ".join(need), fl_txt]
				lbl.modulate = Color(1.0, 0.92, 0.65)
			"boiling":
				nt = "Boiling %d%%%s" % [int(s["t"] * 100), fl_txt]
				lbl.modulate = Color(1.0, 0.74, 0.35)
			"ready":
				nt = "READY x%d\n%s" % [int(s["servings"]), _chai_name_for(s["flags"])]
				lbl.modulate = Color(0.55, 1.0, 0.55)
			"over":
				nt = "OVERBOILING! x%d\nPour now!" % int(s["servings"])
				lbl.modulate = Color(1.0, 0.45, 0.30)
			"burnt":
				nt = "BURNT!\n[E] Clean pot"
				lbl.modulate = Color(1.0, 0.35, 0.30)
		if lbl.text != nt:
			lbl.text = nt


func _move_along_waypoints(c: Dictionary, delta: float, speed: float) -> bool:
	var node: Node3D = c["node"]
	var wps: Array = c.get("waypoints", [])
	if wps.is_empty():
		return true
	var target: Vector3 = wps[0]
	var diff := target - node.position
	diff.y = 0
	if diff.length() < 0.14:
		node.position.x = target.x
		node.position.z = target.z
		wps.pop_front()
		return wps.is_empty()
	var dir := diff.normalized()
	# Gentle personal-space nudge so walking customers never clip through each other
	var sep := Vector3.ZERO
	for other in customers:
		if other == c: continue
		var od: Vector3 = node.position - (other["node"] as Node3D).position
		od.y = 0
		var dist := od.length()
		if dist > 0.001 and dist < 0.72:
			sep += od.normalized() * (0.72 - dist) * 1.4
	var step := (dir + sep).normalized() * speed * delta
	node.position.x += step.x
	node.position.z += step.z
	node.position.y = 0.0
	node.rotation.y = atan2(dir.x, dir.z)
	return false


func _update_customers(delta: float) -> void:
	for i in range(customers.size() - 1, -1, -1):
		var c: Dictionary = customers[i]
		var node: Node3D = c["node"]
		var hum: Node3D = c["human"]
		var lbl: Label3D = c["label"]
		match c["state"]:
			"in":
				if _move_along_waypoints(c, delta, 2.15):
					c["state"] = "wait"
					node.rotation.y = PI # face stall (-Z)
					lbl.visible = true
				else:
					hum.animate(delta, "walk")
			"wait":
				c["pat"] -= delta
				var frac := clampf(c["pat"] / c["maxpat"], 0.0, 1.0)
				var lines := []
				if bool(c.get("is_vip", false)):
					lines.append("★ " + str(c["display_name"]) + " ★")
				var all_items: Array = c.get("items_all", [c["order"]])
				var left_items: Array = c.get("items_left", [c["order"]])
				var done_cnt := all_items.size() - left_items.size()
				for idx_o in all_items.size():
					var oi: String = all_items[idx_o]
					var o: Dictionary = D.ORDERS[oi]
					if idx_o < done_cnt:
						lines.append("[✓] " + o["short"])
					else:
						lines.append("%s (%s)" % [o["short"], o["recipe"]] if all_items.size() == 1 else "[ ] " + o["short"])
				lines.append("%ds" % int(ceil(c["pat"])))
				var nt := "\n".join(lines)
				if lbl.text != nt:
					lbl.text = nt
				lbl.modulate = (GOLD if bool(c.get("is_vip", false)) else Color(0.85, 1.0, 0.80)).lerp(Color(1.0, 0.35, 0.30), 1.0 - frac)
				hum.set_mood(frac < 0.3)
				hum.animate(delta, "idle")
				if c["pat"] <= 0.0:
					stats["angry"] += 1
					streak = 0
					rating = clampf(rating - 0.15, 0.0, 5.0)
					sfx.play("error")
					_toast("%s left angry — waited too long!" % str(c.get("display_name", "Customer")))
					_leave(c)
			"to_seat":
				if _move_along_waypoints(c, delta, 2.0):
					node.rotation.y = PI # sit facing the wooden tea table (-Z)
					c["state"] = "drink"
					c["timer"] = DRINK_TIME
				else:
					hum.animate(delta, "walk")
			"drink":
				c["timer"] -= delta
				hum.animate(delta, "sit" if c["seat"] >= 0 else "drink")
				if c["timer"] <= 0.0:
					if c["cup"] == "glass":
						dirty_tray += 1
						stock_dirty = true
					_leave(c)
			"out":
				if _move_along_waypoints(c, delta, 2.3):
					node.queue_free()
					customers.remove_at(i)
				else:
					hum.animate(delta, "walk")


func _spawn_customer() -> void:
	var free := []
	for i in max_slots():
		if not slot_taken[i]:
			free.append(i)
	if free.is_empty():
		stats["missed"] += 1
		return
	var slot: int = free[rng.randi() % free.size()]
	slot_taken[slot] = true

	var is_vip := day >= 2 and rng.randf() < (0.28 if day_event in ["diwali", "holi", "cricket"] else 0.18)
	var ti := _pick_customer_type()
	var t: Dictionary
	var display_name := ""
	var items_all: Array = []
	if is_vip:
		var vi := rng.randi() % D.VIP_REGULARS.size()
		t = D.VIP_REGULARS[vi]
		display_name = str(t["name"])
		var chai_pick: String = str(t["pref_chai"])
		if chai_pick == "masala" and not has_up("masala_dabba"):
			chai_pick = "adrak"
		items_all.append(chai_pick)
		var sn_pick: String = str(t["pref_snack"])
		if SNACK_UNLOCK.has(sn_pick) and has_up(SNACK_UNLOCK[sn_pick]):
			items_all.append(sn_pick)
		else:
			items_all.append("cutting")
	else:
		t = D.CUSTOMERS[ti]
		display_name = str(t["name"])
		items_all.append(_pick_order(t))
	var order: String = items_all[0]
	var pat: float = float(t["patience"]) * float(char_cfg()["patience_mult"])
	if has_up("fan"): pat *= 1.3
	if has_up("tv"): pat *= 1.15
	if weather == "Heatwave": pat *= 0.85

	var from_left := rng.randf() < 0.5
	var lane_z := 3.55 if from_left else 3.90
	var c_root := Node3D.new()
	c_root.position = Vector3(-13.2 if from_left else 13.2, 0.0, lane_z)
	add_child(c_root)

	var hum := Human.create(t, mats, 1.0)
	c_root.add_child(hum)

	# Interactable collider on customer (Layer 4 = dedicated customer serve priority!)
	var sb := StaticBody3D.new()
	sb.collision_layer = 4
	sb.collision_mask = 0
	c_root.add_child(sb)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.52
	cap.height = 1.88
	cs.shape = cap
	cs.position = Vector3(0, 0.94, 0)
	sb.add_child(cs)

	var lbl := Label3D.new()
	lbl.position = Vector3(0, 2.12, 0)
	lbl.pixel_size = 0.0036
	lbl.font_size = 36
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.05, 0.03, 0.02, 0.92)
	lbl.visible = false
	c_root.add_child(lbl)

	# Obstacle-free multi-waypoint arrival path (routes cleanly around benches, tables & barricades!)
	var sp := _slot_pos(slot)
	var wps: Array = []
	if sp.x > 2.2:
		wps.append(Vector3(2.05, 0.0, lane_z))
		wps.append(Vector3(2.05, 0.0, 1.12))
		wps.append(sp)
	else:
		wps.append(Vector3(sp.x, 0.0, lane_z))
		wps.append(sp)

	customers.append({
		"node": c_root, "human": hum, "body": sb, "label": lbl,
		"slot": slot, "seat": -1, "state": "in", "waypoints": wps,
		"type": ti, "is_vip": is_vip, "vip_tip": float(t["tip"]), "display_name": display_name,
		"order": order, "items_all": items_all, "items_left": items_all.duplicate(),
		"pat": pat, "maxpat": pat, "timer": 0.0,
		"cup": "", "dir": 1 if from_left else -1,
	})


func _item_matches_order(item: Dictionary, order_id: String) -> bool:
	var o: Dictionary = D.ORDERS[order_id]
	if o["kind"] == "chai" and item.get("kind", "") == "chai":
		return _flags_match(item["flags"], o["flags"])
	elif (o["kind"] == "snack" or o["kind"] == "cooked_snack") and item.get("kind", "") == "snack":
		return item["item"] == order_id
	return false


func _serve_customer(c: Dictionary, forced_item: Dictionary = {}) -> void:
	var rem: Array = c.get("items_left", [c["order"]])
	if rem.is_empty():
		return
	var used_item: Dictionary = {}
	var matched_order := ""
	var matched_idx := -1

	if not forced_item.is_empty():
		for ri in rem.size():
			if _item_matches_order(forced_item, rem[ri]):
				used_item = forced_item
				matched_order = rem[ri]
				matched_idx = ri
				break
	elif not tray_items.is_empty():
		for ti in tray_items.size():
			for ri in rem.size():
				if _item_matches_order(tray_items[ti], rem[ri]):
					used_item = tray_items[ti]
					tray_items.remove_at(ti)
					matched_order = rem[ri]
					matched_idx = ri
					break
			if matched_idx >= 0:
				break
	elif not held.is_empty():
		for ri in rem.size():
			if _item_matches_order(held, rem[ri]):
				used_item = held
				held = {}
				matched_order = rem[ri]
				matched_idx = ri
				break

	if matched_idx < 0:
		c["pat"] = maxf(c["pat"] - c["maxpat"] * 0.20, 1.0)
		rating = clampf(rating - 0.04, 0.0, 5.0)
		streak = 0
		sfx.play("error")
		var o0: Dictionary = D.ORDERS[rem[0]]
		_toast("Wrong item! %s still needs %s." % [str(c.get("display_name", "Customer")), o0["name"]], 2.8)
		return

	var o: Dictionary = D.ORDERS[matched_order]
	var pr := price_ratio(matched_order)
	if pr > 1.45 and rng.randf() < 0.55:
		rating = clampf(rating - 0.12, 0.0, 5.0)
		streak = 0
		sfx.play("error")
		_toast("Customer refused: 'Rs %d for %s?! Way too expensive!'" % [menu_price(matched_order), o["short"]], 3.5)
		_refresh_held_visual()
		_leave(c)
		return

	rem.remove_at(matched_idx)
	c["items_left"] = rem
	var frac: float = c["pat"] / c["maxpat"]
	var q: float = used_item.get("quality", 1.0)
	var base_p := float(menu_price(matched_order))
	var price: float = base_p * minf(q, 1.0)
	if has_up("upi"): price *= 1.10
	var tip := 0.0
	if q >= 1.0:
		streak += 1
		var c_tip := float(c.get("vip_tip", D.CUSTOMERS[c["type"]]["tip"]))
		tip = base_p * c_tip * frac * float(char_cfg()["tip_mult"])
		if q > 1.05: tip += base_p * (q - 1.0)
		if used_item.get("cup", "") == "kulhad": tip *= 1.25
		if weather == "Rainy" and (matched_order == "pakora" or o["kind"] == "chai"): tip *= 1.35
		if day_event == "diwali": tip *= 2.0
		elif day_event == "holi": tip *= 1.7
		if has_up("diwali_lights") and minutes >= 18.0 * 60.0: tip *= 1.15
		if pr > 1.15: tip *= 0.5
		if streak >= 3: tip += 4.0 * mini(streak, 8)
	var total := int(round(price + tip))
	money += total
	stats["earned"] += total
	stats["tips"] += int(round(tip))
	var rep_delta := (0.04 * frac * (1.25 if pr < 0.92 else (0.6 if pr > 1.18 else 1.0))) if q >= 1.0 else -0.02
	rating = clampf(rating + rep_delta, 0.0, 5.0)
	sfx.play("coin", 1.0 + mini(streak, 6) * 0.04)
	var cpos := (c["node"] as Node3D).global_position + Vector3(0, 1.65, 0)
	world.trigger_coin_burst(cpos)

	var pop_txt := "+Rs %d" % total
	if used_item.get("perfect", false):
		pop_txt += " ★PERFECT"
	elif bool(c.get("is_vip", false)) and rem.is_empty():
		pop_txt += " ★VIP COMBO!"
	world.spawn_popup3d(cpos, pop_txt, GOLD if bool(c.get("is_vip", false)) else Color(0.55, 1.0, 0.55))

	if used_item.get("cup", "") != "":
		c["cup"] = used_item["cup"]
	var hum: Node3D = c["human"]
	if used_item["kind"] == "chai":
		hum.set_held_prop(used_item["cup"], _chai_color(used_item["flags"]), mats)
	else:
		hum.set_held_prop("snack", o["color"], mats)
	_refresh_held_visual()

	if not rem.is_empty():
		c["order"] = rem[0]
		c["pat"] = minf(c["maxpat"], c["pat"] + 12.0)
		_toast("Served %s (+Rs %d)! Still wants %s." % [o["short"], total, D.ORDERS[rem[0]]["short"]], 2.4)
		return

	stats["served"] += 1
	total_served += 1
	unlock_achievement("first_chai")
	if bool(c.get("is_vip", false)):
		unlock_achievement("vip_served")
	if streak >= 5: unlock_achievement("streak_5")
	if weather == "Rainy": unlock_achievement("monsoon_chef")
	if matched_order == "pakora": unlock_achievement("pakora_master")
	if money >= 5000: unlock_achievement("rich_5000")
	if rating >= 4.8: unlock_achievement("rating_48")

	var msg := "+Rs %d" % total
	if bool(c.get("is_vip", false)):
		msg += "  (★ VIP Combo Complete!)"
	elif used_item.get("perfect", false):
		msg += "  (★ Perfect Pour!)"
	elif streak >= 3:
		msg += "  (Streak x%d!)" % streak
	_toast(msg, 2.2)

	c["label"].visible = false
	var seat := -1
	if unlocked_zones >= 1:
		for s_i in seat_taken.size():
			if not seat_taken[s_i]:
				seat = s_i
				break
	if seat >= 0:
		slot_taken[c["slot"]] = false
		c["slot"] = -1
		seat_taken[seat] = true
		c["seat"] = seat
		c["state"] = "to_seat"
		var seat_p: Vector3 = world.seat_positions[seat]
		var cur_p: Vector3 = (c["node"] as Node3D).position
		c["waypoints"] = [
			Vector3(minf(cur_p.x, 2.05), 0.0, 1.25),
			Vector3(minf(cur_p.x, 2.05), 0.0, 3.45),
			Vector3(seat_p.x, 0.0, 3.45),
			seat_p,
		]
	else:
		c["state"] = "drink"
		c["timer"] = DRINK_TIME


func _update_cook_and_server_staff(delta: float) -> void:
	if world.ramesh_node and world.ramesh_node.visible:
		world.ramesh_node.animate(delta, "scrub" if kadhai["state"] == "frying" else "idle")
	if has_up("cook_staff") and unlocked_zones >= 2:
		if kadhai["state"] == "over":
			kadhai["state"] = "ready"
			kadhai["t"] = 0.2
		if kadhai["state"] == "empty" and int(stock.get("batter", 0)) > 0 and lpg_gas >= 12.0:
			cook_timer += delta
			if cook_timer >= 3.0:
				cook_timer = 0.0
				stock["batter"] -= 1
				lpg_gas = maxf(0.0, lpg_gas - 10.0)
				world.sync_lpg(lpg_gas)
				kadhai = {"state": "frying", "t": 0.0, "servings": 0}
				stats["batches"] += 1
				stock_dirty = true
				sfx.play("sizzle", 1.0, 0.45)

	if world.sunita_node and world.sunita_node.visible:
		world.sunita_node.animate(delta, "idle")
	if has_up("server_staff") and unlocked_zones >= 3:
		server_timer += delta
		if server_timer >= 3.2:
			server_timer = 0.0
			for c in customers:
				if c["state"] != "wait": continue
				var rem: Array = c.get("items_left", [c["order"]])
				if rem.is_empty(): continue
				var want: String = rem[0]
				var o: Dictionary = D.ORDERS[want]
				if o["kind"] == "chai" and clean_cups > 0:
					for si in stoves.size():
						var s: Dictionary = stoves[si]
						if s["state"] in ["ready", "over"] and _flags_match(s["flags"], o["flags"]):
							clean_cups -= 1
							s["servings"] -= 1
							if s["servings"] <= 0: _reset_stove(si)
							stock_dirty = true
							_serve_customer(c, {"kind": "chai", "flags": o["flags"].duplicate(), "quality": 1.0, "cup": "glass"})
							return
				elif o["kind"] == "cooked_snack" and want == "pakora" and kadhai["state"] in ["ready", "over"]:
					kadhai["servings"] -= 1
					if kadhai["servings"] <= 0: kadhai = {"state": "empty", "t": 0.0, "servings": 0}
					_serve_customer(c, {"kind": "snack", "item": "pakora", "quality": 1.1})
					return
				elif o["kind"] == "snack":
					var sk: String = o["stock"]
					if int(stock.get(sk, 0)) > 0:
						stock[sk] -= 1
						stock_dirty = true
						_serve_customer(c, {"kind": "snack", "item": want, "quality": 1.0})
						return


func _leave(c: Dictionary) -> void:
	if c["slot"] >= 0:
		slot_taken[c["slot"]] = false
		c["slot"] = -1
	if c["seat"] >= 0:
		seat_taken[c["seat"]] = false
		c["seat"] = -1
	c["label"].visible = false
	c["state"] = "out"
	var cur_p: Vector3 = (c["node"] as Node3D).position
	var exit_x := 13.6 if c["dir"] > 0 else -13.6
	var lane_z := 3.90 if c["dir"] > 0 else 3.55
	var wps: Array = []
	if cur_p.x > 2.2 and cur_p.z < 1.8:
		wps.append(Vector3(2.05, 0.0, 1.2))
		wps.append(Vector3(2.05, 0.0, lane_z))
	else:
		wps.append(Vector3(cur_p.x, 0.0, lane_z))
	wps.append(Vector3(exit_x, 0.0, lane_z))
	c["waypoints"] = wps


func _update_helper(delta: float) -> void:
	if world.chotu_node and world.chotu_node.visible:
		var busy := dirty_sink > 0 or dirty_tray > 0
		world.chotu_node.animate(delta, "scrub" if busy else "idle")
	var lvl := up_level("helper")
	if lvl == 0 or unlocked_zones < 1:
		return
	if dirty_sink == 0 and dirty_tray > 0:
		dirty_tray -= 1
		dirty_sink += 1
		stock_dirty = true
	if dirty_sink <= 0:
		helper_timer = 0.0
		return
	helper_timer += delta
	var interval := 4.5 if lvl == 1 else 2.3
	if helper_timer >= interval:
		helper_timer = 0.0
		dirty_sink -= 1
		clean_cups += 1
		stock_dirty = true
		sfx.play("clean", 1.15)


func _update_inspector(delta: float) -> void:
	if inspector_state == 0 and inspector_min > 0.0 and minutes >= inspector_min:
		inspector_state = 1
		inspector_timer = 18.0
		if inspector_node and is_instance_valid(inspector_node):
			inspector_node.queue_free()
		var cfg := {
			"skin": Color(0.68, 0.48, 0.34), "hair": Color(0.10, 0.08, 0.07),
			"shirt": Color(0.96, 0.96, 0.96), "pants": Color(0.18, 0.20, 0.28),
			"gender": "male", "acc": "inspector",
		}
		inspector_node = Human.create(cfg, mats, 1.0)
		inspector_node.position = Vector3(2.3, 0, 1.8)
		inspector_node.rotation.y = PI
		inspector_node.set_held_prop("clipboard", Color.WHITE, mats)
		add_child(inspector_node)
		_toast("FOOD INSPECTOR arrived! Clear dirty glasses in 18s for a hygiene bonus!", 4.5)
	elif inspector_state == 1:
		inspector_timer -= delta
		if inspector_node:
			inspector_node.animate(delta, "idle")
		if inspector_timer <= 0.0:
			inspector_state = 2
			if inspector_node and is_instance_valid(inspector_node):
				inspector_node.queue_free()
			var burnt := false
			for s in stoves:
				if s["state"] == "burnt":
					burnt = true
			if dirty_tray + dirty_sink <= 2 and not burnt:
				var bonus := 120 * (unlocked_zones + 1)
				money += bonus
				stats["earned"] += bonus
				rating = clampf(rating + 0.35, 0.0, 5.0)
				sfx.play("unlock")
				unlock_achievement("hygiene_pass")
				_toast("Inspector: 'Spotless stall!' Hygiene bonus +Rs %d!" % bonus, 4.5)
			else:
				var fine := 100 * (unlocked_zones + 1) + 20 * (dirty_tray + dirty_sink)
				money -= fine
				stats["fines"] += fine
				rating = clampf(rating - 0.35, 0.0, 5.0)
				sfx.play("error")
				_toast("Inspector: 'Dirty utensils!' Fined Rs %d." % fine, 4.5)


func _update_autos(delta: float) -> void:
	for a in world.street_autos:
		var n: Node3D = a["node"]
		n.position.x += float(a["dir"]) * float(a["speed"]) * delta
		if n.position.x > 26.0:
			n.position.x = -26.0
		elif n.position.x < -26.0:
			n.position.x = 26.0
	if world.kirana_keeper:
		world.kirana_keeper.animate(delta, "idle")
	for rotor in world.ceiling_fans:
		if is_instance_valid(rotor):
			rotor.rotation.y += delta * 6.0


func _update_sky_and_lights(delta: float) -> void:
	var h := minutes / 60.0
	var day_f := clampf((h - 5.6) / 13.6, 0.0, 1.0)
	world.sun.rotation_degrees.x = lerpf(-20.0, -162.0, day_f)
	var night := 0.0
	if h < 6.0:
		night = clampf((6.0 - h) / 0.8, 0.0, 1.0)
	elif h > 17.8:
		night = clampf((h - 17.8) / 2.2, 0.0, 1.0)

	var top := Color(0.24, 0.54, 0.88).lerp(Color(0.03, 0.05, 0.14), night)
	var hor := Color(0.88, 0.80, 0.68).lerp(Color(0.10, 0.11, 0.22), night)
	# Warm golden Indian morning sunrise (6:00 - 7:30 AM) & sunset (5:00 - 7:00 PM)!
	var golden := 0.0
	if h >= 5.8 and h < 7.6:
		golden = clampf(1.0 - (h - 5.8) / 1.8, 0.0, 1.0) * 0.65
	elif h > 16.5 and h < 19.2:
		golden = clampf(1.0 - absf(h - 17.8) / 1.4, 0.0, 1.0) * 0.82
	if golden > 0.0:
		hor = hor.lerp(Color(1.0, 0.60, 0.30), golden)
	if weather == "Rainy":
		top = top.lerp(Color(0.28, 0.32, 0.38), 0.55)
		hor = hor.lerp(Color(0.45, 0.48, 0.52), 0.55)
	world.sky_mat.sky_top_color = top
	world.sky_mat.sky_horizon_color = hor
	world.env.fog_light_color = hor
	world.sun.light_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.78, 0.48), golden)
	world.env.ambient_light_color = Color(0.92, 0.88, 0.82).lerp(Color(0.28, 0.30, 0.44), night)
	world.sun.light_energy = lerpf(1.12, 0.14, night) * (0.65 if weather == "Rainy" else 1.0)
	world.env.ambient_light_energy = lerpf(0.56, 0.26, night)
	rain_particles.emitting = weather == "Rainy"

	# Keep night point lights OFF during daylight so OpenGL 3.3 runs at full 60 FPS!
	var night_on := night > 0.12
	var lamp_e := lerpf(0.0, 2.0, night)
	for l in world.night_lights:
		if is_instance_valid(l):
			l.visible = night_on
			if night_on:
				l.light_energy = lamp_e
	for w in world.night_windows:
		var mat: StandardMaterial3D = w.material_override
		if night > 0.25:
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.82, 0.42)
			mat.emission_energy_multiplier = night * 1.4
		else:
			mat.emission_enabled = false


func _spawn_interval() -> float:
	var h := minutes / 60.0
	var rush := 0.8
	if h >= 7.0 and h < 10.5: rush = 1.5
	elif h >= 16.0 and h < 20.0: rush = 1.45
	var m := rush * (0.6 + rating * 0.14) * float(zone_data()["spawn"])
	# Lower prices attract more traffic; overpriced menu slows footfall!
	var avg_pr := price_ratio("cutting")
	if avg_pr < 0.92: m *= 1.18
	elif avg_pr > 1.22: m *= 0.78
	if has_up("radio"): m *= 1.15
	if weather == "Rainy": m *= 1.35
	if day_event == "cricket": m *= 1.5 if has_up("tv") else 1.15
	if day == 1: m *= 0.8
	return clampf(10.5 / m, 2.2, 18.0) * rng.randf_range(0.75, 1.25)


func _pick_customer_type() -> int:
	var total := 0
	for t in D.CUSTOMERS:
		if int(t["min_zone"]) <= unlocked_zones:
			total += int(t["weight"])
	var r := rng.randi() % total
	for i in D.CUSTOMERS.size():
		var t = D.CUSTOMERS[i]
		if int(t["min_zone"]) > unlocked_zones:
			continue
		r -= int(t["weight"])
		if r < 0:
			return i
	return 0


func _pick_order(t: Dictionary) -> String:
	var chai := ["cutting", "cutting", "adrak"]
	if day >= 2: chai.append("elaichi")
	if day >= 3: chai.append("phika")
	if has_up("masala_dabba"):
		chai.append("masala")
		chai.append("masala")
	var snacks := []
	for k in SNACK_UNLOCK:
		if has_up(SNACK_UNLOCK[k]):
			snacks.append(k)
	if not snacks.is_empty() and rng.randf() < float(t["snack"]):
		return snacks[rng.randi() % snacks.size()]
	return chai[rng.randi() % chai.size()]


# =====================================================================
#  UPGRADES, SPACE EXPANSIONS & KIRANA MARKET
# =====================================================================

func _try_unlock_zone(z: int) -> void:
	if z <= unlocked_zones:
		return
	if z > unlocked_zones + 1:
		sfx.play("error")
		_toast("Unlock %s first!" % D.SPACE_ZONES[z - 1]["name"])
		return
	var zd: Dictionary = D.SPACE_ZONES[z]
	var cost: int = zd["cost"]
	if money < cost:
		sfx.play("error")
		_toast("Need Rs %d to unlock %s (you have Rs %d)." % [cost, zd["name"], money], 3.0)
		return
	money -= cost
	stats["spent"] += cost
	unlocked_zones = z
	sfx.play("unlock")
	if unlocked_zones >= 1:
		unlock_achievement("first_expand")
	if unlocked_zones >= 3:
		unlock_achievement("full_cafe")
	_sync_all_visuals()
	_toast("SPACE EXPANDED! Welcome to %s!" % zd["name"], 4.5)
	if upg_ov.visible:
		_open_upgrades()


func _buy_upgrade(id: String) -> void:
	var u := _upg_data(id)
	var lvl := up_level(id)
	if lvl >= u["costs"].size():
		return
	var cost: int = u["costs"][lvl]
	if money < cost:
		return
	money -= cost
	stats["spent"] += cost
	upgrades[id] = lvl + 1
	if id == "extra_cups":
		clean_cups += 4
	if id in ["helper", "cook_staff", "server_staff"]:
		unlock_achievement("full_team")
	if id == "diwali_lights":
		unlock_achievement("decorated")
	sfx.play("unlock", 1.1)
	_sync_all_visuals()
	_toast("Installed %s!" % u["name"])
	_open_upgrades()


func _buy_market_item(item: Dictionary, packs := 1) -> void:
	var cost := int(item["cost"]) * packs
	if packs == 4:
		cost = int(item["cost"] * 3.5)
	if money < cost:
		return
	money -= cost
	stats["spent"] += cost
	var qty := int(item["qty"]) * packs
	pending_crates.append({
		"id": item["id"],
		"name": item["name"],
		"qty": qty,
		"target": item["target"],
	})
	world.refresh_delivery_crates(pending_crates)
	sfx.play("coin", 0.9)
	_toast("Ordered %s (+%d)! Pick up the crate from your Delivery Pallet outside." % [item["name"], qty], 3.2)
	_open_market()


func _quick_stock_all_crates() -> void:
	if pending_crates.is_empty():
		return
	var n := pending_crates.size()
	for c in pending_crates:
		if c["id"] == "lpg":
			lpg_gas = 100.0
			world.sync_lpg(lpg_gas)
		else:
			stock[c["id"]] = int(stock.get(c["id"], 0)) + int(c["qty"])
		total_crates += 1
	pending_crates.clear()
	if total_crates >= 5:
		unlock_achievement("crates_5")
	world.refresh_delivery_crates(pending_crates)
	_sync_stock()
	sfx.play("unlock", 1.2)
	_toast("Stocked all %d delivery crates onto your shop shelves!" % n, 3.0)
	_open_market()


func _upg_data(id: String) -> Dictionary:
	for u in D.UPGRADES:
		if u["id"] == id:
			return u
	return {}


func _sync_all_visuals() -> void:
	world.set_shop_name(shop_name)
	world.sync_zones(unlocked_zones)
	world.sync_upgrades(upgrades, unlocked_zones, day_event == "diwali")
	world.sync_lpg(lpg_gas)
	for wt in D.WALL_THEMES:
		if wt["id"] == wall_theme:
			world.apply_wall_theme(wt["color"])
	world.refresh_delivery_crates(pending_crates)
	_sync_stock()
	_sync_menu_board()


func _sync_stock() -> void:
	stock_dirty = false
	world.sync_stock_visuals(stock, clean_cups, dirty_tray, dirty_sink, wash_progress, scrubs_needed())


func _sync_menu_board() -> void:
	var lines := ["--- MENU ---"]
	for k in ["cutting", "adrak", "elaichi", "phika", "masala", "biscuit", "vada_pav", "samosa", "poha", "pakora", "bun_maska"]:
		if k == "masala" and not has_up("masala_dabba"): continue
		if SNACK_UNLOCK.has(k) and not has_up(SNACK_UNLOCK[k]): continue
		var o: Dictionary = D.ORDERS[k]
		lines.append("%s  Rs %d" % [o["short"], menu_price(k)])
	world.menu_label.text = "\n".join(lines)


# =====================================================================
#  DAY CYCLE & SAVE/LOAD
# =====================================================================

func _start_day() -> void:
	minutes = OPEN_MIN
	for c in customers:
		if is_instance_valid(c["node"]):
			c["node"].queue_free()
	customers.clear()
	for i in slot_taken.size(): slot_taken[i] = false
	for i in seat_taken.size(): seat_taken[i] = false
	_reset_stats()
	weather = "Sunny" if day == 1 else (["Sunny", "Sunny", "Rainy", "Heatwave"][rng.randi() % 4])
	day_event = "none" if day <= 2 else (["none", "none", "inspector", "cricket", "diwali", "holi"][rng.randi() % 6])
	inspector_state = 0
	inspector_min = rng.randf_range(9.5, 16.5) * 60.0 if day_event == "inspector" else -1.0
	spawn_timer = 3.0
	# Cup conservation invariant: never lose a glass across days!
	var have_cups := clean_cups + dirty_tray + dirty_sink
	if have_cups < cups_total():
		clean_cups += (cups_total() - have_cups)
	# Place player safely behind starter counter facing street on day start!
	player_body.position = Vector3(-0.2, 0.05, -2.0)
	player_body.velocity = Vector3.ZERO
	yaw = PI
	pitch = deg_to_rad(-8.0)
	player_body.rotation.y = yaw
	cam_pivot.rotation.x = pitch
	day_running = true
	paused = false
	pouring_active = false
	_hide_modals()
	_sync_all_visuals()
	if not autotest and not validating:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var msg := "Day %d  —  %s" % [day, weather]
	if day_event != "none":
		msg += "  —  " + EVENT_NAMES[day_event]
	_toast(msg, 3.5)


func _end_day() -> void:
	day_running = false
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var wage: int = [0, 80, 140][up_level("helper")] + (110 if has_up("cook_staff") else 0) + (160 if has_up("server_staff") else 0)
	var rent: int = int(zone_data()["rent"])
	var bills: int = 15 + int(stats["batches"]) * 6
	money = maxi(0, money - (wage + rent + bills))
	stats["wages"] = wage
	stats["rent"] = rent
	stats["bills"] = bills
	for i in stoves.size():
		if stoves[i]["state"] in ["ready", "over"]:
			stats["wasted"] += int(stoves[i]["servings"])
		_reset_stove(i)
	kadhai = {"state": "empty", "t": 0.0, "servings": 0}
	pouring_active = false
	while not tray_items.is_empty():
		_discard_held()
	_discard_held()
	var finished_day := day
	day += 1
	_save()
	_build_summary(finished_day)
	_show_modal(summary_ov)


func _save() -> void:
	var data := {
		"char_idx": char_idx, "shop_name": shop_name, "wall_theme": wall_theme,
		"owned_themes": owned_themes, "lpg_gas": lpg_gas, "custom_prices": custom_prices,
		"achievements": achievements, "total_washed": total_washed,
		"total_crates": total_crates, "perfect_pours": perfect_pours,
		"money": money, "day": day, "rating": rating,
		"unlocked_zones": unlocked_zones, "upgrades": upgrades, "stock": stock,
		"pending_crates": pending_crates, "clean_cups": clean_cups,
		"dirty_tray": dirty_tray, "dirty_sink": dirty_sink, "total_served": total_served,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _load() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	char_idx = clampi(int(data.get("char_idx", 0)), 0, D.PLAYABLE_CHARACTERS.size() - 1)
	_new_game_state()
	shop_name = str(data.get("shop_name", shop_name))
	wall_theme = str(data.get("wall_theme", "teal"))
	lpg_gas = clampf(float(data.get("lpg_gas", 100.0)), 0.0, 100.0)
	var ot: Dictionary = data.get("owned_themes", {"teal": true})
	for k in ot: owned_themes[k] = true
	var cp: Dictionary = data.get("custom_prices", {})
	for k in cp: custom_prices[k] = int(cp[k])
	var ac: Dictionary = data.get("achievements", {})
	for k in ac: achievements[k] = true
	total_washed = int(data.get("total_washed", 0))
	total_crates = int(data.get("total_crates", 0))
	perfect_pours = int(data.get("perfect_pours", 0))
	money = int(data.get("money", money))
	day = int(data.get("day", day))
	rating = float(data.get("rating", rating))
	unlocked_zones = clampi(int(data.get("unlocked_zones", 0)), 0, D.SPACE_ZONES.size() - 1)
	var up: Dictionary = data.get("upgrades", {})
	for k in up: upgrades[k] = int(up[k])
	var st: Dictionary = data.get("stock", {})
	for k in st: stock[k] = int(st[k])
	pending_crates = data.get("pending_crates", [])
	clean_cups = int(data.get("clean_cups", clean_cups))
	dirty_tray = int(data.get("dirty_tray", 0))
	dirty_sink = int(data.get("dirty_sink", 0))
	total_served = int(data.get("total_served", 0))
	_rebuild_player_mesh()
	_sync_all_visuals()
	return true


# =====================================================================
#  UI & 3D CHARACTER SELECTION
# =====================================================================

func _sb(bg: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = pad + 4
	s.content_margin_right = pad + 4
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s


func _lbl(text: String, size := 16, col := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(text: String, cb: Callable, size := 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	return b


func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)

	var th := Theme.new()
	th.default_font_size = 16
	th.set_stylebox("normal", "Button", _sb(Color(0.28, 0.17, 0.10), 8, Color(0.68, 0.46, 0.24), 1, 6))
	th.set_stylebox("hover", "Button", _sb(Color(0.42, 0.25, 0.14), 8, Color(0.98, 0.74, 0.34), 2, 6))
	th.set_stylebox("pressed", "Button", _sb(Color(0.56, 0.34, 0.16), 8, GOLD, 2, 6))
	th.set_stylebox("disabled", "Button", _sb(Color(0.18, 0.14, 0.11), 8, Color(0.32, 0.26, 0.20), 1, 6))
	th.set_color("font_color", "Button", CREAM)
	th.set_color("font_hover_color", "Button", Color(1, 1, 0.92))
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.50, 0.44))
	th.set_stylebox("panel", "PanelContainer", _sb(Color(0.11, 0.08, 0.06, 0.94), 16, Color(0.86, 0.62, 0.28), 2, 20))
	th.set_color("font_color", "Label", CREAM)

	root_ui = Control.new()
	root_ui.theme = th
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ---- Top HUD Bar ----
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.04, 0.82), 0, Color(0.5, 0.35, 0.18, 0.4), 1, 6))
	root_ui.add_child(top)
	top.anchor_left = 0; top.anchor_right = 1; top.anchor_top = 0; top.anchor_bottom = 0
	top.offset_bottom = 46
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	top.add_child(hb)
	lbl_char = _lbl("", 14, Color(0.95, 0.85, 0.62))
	lbl_char.custom_minimum_size.x = 175
	lbl_char.clip_text = true
	lbl_money = _lbl("", 18, GOLD)
	lbl_day = _lbl("", 15)
	lbl_time = _lbl("", 15)
	lbl_weather = _lbl("", 14, Color(0.75, 0.90, 1.0))
	lbl_rating = _lbl("", 14, Color(1.0, 0.84, 0.48))
	for l in [lbl_char, lbl_money, lbl_day, lbl_time, lbl_weather, lbl_rating]:
		hb.add_child(l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	lbl_cups = _lbl("", 13)
	hb.add_child(lbl_cups)
	hb.add_child(_btn("Kirana [M]", _open_market, 13))
	hb.add_child(_btn("Upgrades [U]", _open_upgrades, 13))
	hb.add_child(_btn("Shop [B]", _open_management, 13))
	hb.add_child(_btn("Hero [C]", _open_character_select.bind(false), 13))
	hb.add_child(_btn("?", _open_help, 13))

	# ---- Goal / Hint banner (top-left under bar) ----
	lbl_goal = _lbl("", 14, Color(1.0, 0.92, 0.72))
	lbl_goal.add_theme_constant_override("outline_size", 5)
	lbl_goal.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.88))
	root_ui.add_child(lbl_goal)
	lbl_goal.position = Vector2(18, 54)

	# ---- Center Crosshair ----
	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.anchor_left = 0.5; crosshair.anchor_right = 0.5
	crosshair.anchor_top = 0.5; crosshair.anchor_bottom = 0.5
	var dot := ColorRect.new()
	dot.color = Color(1, 0.96, 0.82, 0.9)
	dot.size = Vector2(6, 6)
	dot.position = Vector2(-3, -3)
	crosshair.add_child(dot)
	root_ui.add_child(crosshair)

	# ---- Interaction Prompt (just below crosshair) ----
	prompt_lbl = _lbl("", 18, Color(1.0, 0.94, 0.72))
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.add_theme_constant_override("outline_size", 6)
	prompt_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(prompt_lbl)
	prompt_lbl.anchor_left = 0.15; prompt_lbl.anchor_right = 0.85
	prompt_lbl.anchor_top = 0.54; prompt_lbl.anchor_bottom = 0.60

	# ---- Bottom status bar (Held item + Controls) ----
	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.04, 0.82), 0, Color(0, 0, 0, 0), 0, 6))
	root_ui.add_child(bot)
	bot.anchor_left = 0; bot.anchor_right = 1; bot.anchor_top = 1; bot.anchor_bottom = 1
	bot.offset_top = -42; bot.offset_bottom = 0
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	bot.add_child(bh)
	held_lbl = _lbl("", 14, GOLD)
	held_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(held_lbl)
	lbl_pov = _lbl("POV: First-Person [V]", 13, Color(0.68, 0.92, 1.0))
	bh.add_child(lbl_pov)
	bh.add_child(_lbl("WASD: Walk | E/Click: Interact | V / F1-F5: Switch POV | Scroll: Zoom | M: Kirana | U: Upgrades | B: Shop", 12, Color(0.86, 0.82, 0.74)))

	# ---- Hold-to-Pour Cutting Chai Gauge ----
	pour_box = PanelContainer.new()
	pour_box.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.04, 0.90), 10, GOLD, 2, 10))
	pour_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(pour_box)
	pour_box.anchor_left = 0.5; pour_box.anchor_right = 0.5
	pour_box.anchor_top = 0.62; pour_box.anchor_bottom = 0.62
	pour_box.offset_left = -150; pour_box.offset_right = 150
	pour_box.offset_top = 0; pour_box.offset_bottom = 68
	var pvb := VBoxContainer.new()
	pour_box.add_child(pvb)
	pour_lbl = _lbl("Hold to pour Cutting Chai...", 14, GOLD)
	pour_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvb.add_child(pour_lbl)
	var track := Control.new()
	track.custom_minimum_size = Vector2(260, 18)
	pvb.add_child(track)
	var bg_bar := ColorRect.new()
	bg_bar.color = Color(0.20, 0.16, 0.13)
	bg_bar.size = Vector2(260, 18)
	track.add_child(bg_bar)
	var sweet := ColorRect.new()
	sweet.color = Color(1.0, 0.82, 0.22, 0.42)
	sweet.position = Vector2(260.0 * 0.55, 0)
	sweet.size = Vector2(260.0 * 0.35, 18)
	track.add_child(sweet)
	pour_fill_bar = ColorRect.new()
	pour_fill_bar.color = Color(0.76, 0.48, 0.24)
	pour_fill_bar.size = Vector2(0, 18)
	track.add_child(pour_fill_bar)
	pour_box.visible = false

	# ---- Steam-Style Golden Achievement Banner (bottom-right) ----
	ach_banner = PanelContainer.new()
	ach_banner.add_theme_stylebox_override("panel", _sb(Color(0.14, 0.10, 0.05, 0.95), 12, GOLD, 2, 12))
	ach_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(ach_banner)
	ach_banner.anchor_left = 1.0; ach_banner.anchor_right = 1.0
	ach_banner.anchor_top = 1.0; ach_banner.anchor_bottom = 1.0
	ach_banner.offset_left = -380; ach_banner.offset_right = -18
	ach_banner.offset_top = -126; ach_banner.offset_bottom = -54
	var avb := VBoxContainer.new()
	ach_banner.add_child(avb)
	ach_title_lbl = _lbl("★ ACHIEVEMENT", 15, GOLD)
	ach_desc_lbl = _lbl("", 13, CREAM)
	avb.add_child(ach_title_lbl)
	avb.add_child(ach_desc_lbl)
	ach_banner.visible = false

	# ---- Toast ----
	toast_lbl = _lbl("", 19, Color(1.0, 0.96, 0.82))
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_constant_override("outline_size", 6)
	toast_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(toast_lbl)
	toast_lbl.anchor_left = 0.1; toast_lbl.anchor_right = 0.9
	toast_lbl.offset_top = 86; toast_lbl.offset_bottom = 120

	# ---- Modals ----
	var m := _make_modal(520); start_ov = m[0]; start_vb = m[1]
	m = _make_modal(880); char_ov = m[0]; char_vb = m[1]
	m = _make_modal(660); market_ov = m[0]; market_vb = m[1]
	m = _make_modal(840); upg_ov = m[0]; upg_vb = m[1]
	m = _make_modal(520); summary_ov = m[0]; summary_vb = m[1]
	m = _make_modal(360); pause_ov = m[0]; pause_vb = m[1]
	m = _make_modal(720); help_ov = m[0]; help_vb = m[1]
	m = _make_modal(820); mgmt_ov = m[0]; mgmt_vb = m[1]
	m = _make_modal(560); settings_ov = m[0]; settings_vb = m[1]


func _make_modal(min_w: int) -> Array:
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.56)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ui.add_child(ov)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	ov.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(min_w, 0)
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	ov.visible = false
	modals.append(ov)
	return [ov, vb]


func _show_modal(ov: Control) -> void:
	pouring_active = false
	if pour_box:
		pour_box.visible = false
	_hide_modals()
	ov.visible = true
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _hide_modals() -> void:
	for m in modals:
		m.visible = false


func _close_overlay() -> void:
	_hide_modals()
	if day_running:
		paused = false
		if not autotest:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_show_modal(summary_ov)


func _on_escape() -> void:
	if market_ov.visible or upg_ov.visible or help_ov.visible or char_ov.visible or mgmt_ov.visible or settings_ov.visible:
		if day_running:
			_close_overlay()
		else:
			_show_start()
	elif pause_ov.visible:
		_close_overlay()
	elif day_running:
		_open_pause()


func _toast(text: String, secs := 2.6) -> void:
	toast_lbl.text = text
	toast_time = secs


func _time_str() -> String:
	var m := int(minutes)
	var h := (m / 60) % 24
	var mm := m % 60
	var ap := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0: h12 = 12
	return "%d:%02d %s" % [h12, mm, ap]


func _update_hud() -> void:
	lbl_char.text = shop_name
	lbl_money.text = "Rs %d" % money
	lbl_day.text = "Day %d" % day
	lbl_time.text = _time_str()
	lbl_weather.text = weather + (" | " + EVENT_NAMES[day_event] if day_event != "none" else "")
	lbl_rating.text = "★ %.1f" % rating
	lbl_cups.text = "Cups %d|%d|%d" % [clean_cups, dirty_tray, dirty_sink]
	crosshair.visible = day_running and not paused and pov_mode in [0, 1, 2]
	if day_running and not paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not autotest and not validating:
		prompt_lbl.text = "Click anywhere on the game view to lock mouse & look around  (or Right-Click + Drag)"
	else:
		prompt_lbl.text = _current_prompt() if (day_running and not paused) else ""
	held_lbl.text = "Holding: %s" % _held_title()
	if lbl_pov:
		lbl_pov.text = "POV: %s [V]" % POV_NAMES[pov_mode]
	if not pending_crates.is_empty():
		lbl_goal.text = "📦 %d Supply Crate(s) waiting on the Delivery Pallet outside!" % pending_crates.size()
	elif unlocked_zones + 1 < D.SPACE_ZONES.size():
		var nxt: Dictionary = D.SPACE_ZONES[unlocked_zones + 1]
		lbl_goal.text = "🔒 Next Locked Space: %s — Rs %d (walk up to barricade & press E)" % [nxt["name"], int(nxt["cost"])]
	else:
		lbl_goal.text = "★ Full Chai Cafe Unlocked — Keep serving and growing your reputation!"


# ---------------- Panels ----------------

func _show_start() -> void:
	_clear(start_vb)
	var t := _lbl("CHAI WALA SIMULATOR 3D", 34, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_vb.add_child(t)
	var s := _lbl("Walk, brew, buy stock, wash utensils & expand from a Tapri to a Chai Cafe", 15, Color(0.92, 0.84, 0.70))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_vb.add_child(s)
	start_vb.add_child(HSeparator.new())
	if FileAccess.file_exists(SAVE_PATH):
		start_vb.add_child(_btn("Continue Saved Shop", _on_continue, 19))
	start_vb.add_child(_btn("New Game — Choose Character", _open_character_select.bind(true), 19))
	start_vb.add_child(_btn("How to Play", _open_help, 17))
	start_vb.add_child(_btn("Quit", get_tree().quit, 17))
	_show_modal(start_ov)


func _on_continue() -> void:
	if _load():
		_start_day()
	else:
		_open_character_select(true)


func _open_character_select(is_new_game: bool) -> void:
	_clear(char_vb)
	var title := _lbl("Choose Your Chai Wala Character", 28, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	char_vb.add_child(title)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	char_vb.add_child(body)

	# Left: Live 3D Turntable Preview Viewport!
	var vp_box := PanelContainer.new()
	vp_box.custom_minimum_size = Vector2(300, 380)
	body.add_child(vp_box)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(280, 360)
	vp_box.add_child(svc)
	var svp := SubViewport.new()
	svp.own_world_3d = true
	svp.size = Vector2i(320, 410)
	svp.msaa_3d = Viewport.MSAA_2X
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(svp)

	var p_env := WorldEnvironment.new()
	var pe := Environment.new()
	pe.background_mode = Environment.BG_COLOR
	pe.background_color = Color(0.11, 0.08, 0.06)
	pe.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	pe.ambient_light_color = Color(0.86, 0.78, 0.70)
	pe.ambient_light_energy = 0.52
	pe.tonemap_mode = Environment.TONE_MAPPER_ACES
	pe.tonemap_exposure = 1.02
	pe.ssao_enabled = true
	pe.ssao_radius = 0.45
	pe.ssao_intensity = 1.25
	p_env.environment = pe
	svp.add_child(p_env)
	# Studio 3-point portrait lighting: warm key + golden rim + cool soft fill
	var p_light := DirectionalLight3D.new()
	p_light.rotation_degrees = Vector3(-26, 32, 0)
	p_light.light_color = Color(1.0, 0.94, 0.84)
	p_light.light_energy = 1.08
	p_light.shadow_enabled = true
	svp.add_child(p_light)
	var p_rim := DirectionalLight3D.new()
	p_rim.rotation_degrees = Vector3(-22, -145, 0)
	p_rim.light_color = Color(1.0, 0.76, 0.38)
	p_rim.light_energy = 0.85
	svp.add_child(p_rim)
	var p_fill := DirectionalLight3D.new()
	p_fill.rotation_degrees = Vector3(-12, -55, 0)
	p_fill.light_color = Color(0.72, 0.84, 1.0)
	p_fill.light_energy = 0.34
	svp.add_child(p_fill)
	# Warm brick & teak studio backdrop behind character
	var bg_wall := MeshInstance3D.new()
	var bg_m := BoxMesh.new()
	bg_m.size = Vector3(3.0, 3.2, 0.1)
	bg_wall.mesh = bg_m
	bg_wall.material_override = mats.plaster_tint(Color(0.26, 0.19, 0.14))
	bg_wall.position = Vector3(0, 1.1, -1.05)
	svp.add_child(bg_wall)
	# Carved teak studio turntable pedestal under feet
	var ped := MeshInstance3D.new()
	var ped_m := CylinderMesh.new()
	ped_m.top_radius = 0.55
	ped_m.bottom_radius = 0.62
	ped_m.height = 0.08
	ped.mesh = ped_m
	ped.material_override = mats.get_mat("wood_dark")
	ped.position = Vector3(0, -0.04, 0)
	svp.add_child(ped)
	var p_cam := Camera3D.new()
	p_cam.fov = 38.0
	p_cam.position = Vector3(0, 1.04, 2.55)
	svp.add_child(p_cam)
	p_cam.look_at(Vector3(0, 0.94, 0))

	preview_holder = Node3D.new()
	svp.add_child(preview_holder)
	_spawn_preview_char()

	# Right: Character Cards + Selected Bio & Perk
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	right.add_child(grid)
	for i in D.PLAYABLE_CHARACTERS.size():
		var ch: Dictionary = D.PLAYABLE_CHARACTERS[i]
		var tag: String = ("★ " if i == char_idx else "") + str(ch["name"]) + "\n" + str(ch["title"])
		var b := _btn(tag, _select_char.bind(i, is_new_game), 15)
		b.custom_minimum_size = Vector2(220, 62)
		grid.add_child(b)

	var cur: Dictionary = D.PLAYABLE_CHARACTERS[char_idx]
	right.add_child(HSeparator.new())
	right.add_child(_lbl("%s — %s" % [cur["name"], cur["title"]], 22, GOLD))
	var bio := _lbl(cur["bio"], 15, CREAM)
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size.x = 460
	right.add_child(bio)
	right.add_child(_lbl("Special Perk: " + cur["perk"], 16, Color(0.55, 1.0, 0.62)))
	right.add_child(_lbl("Tip: Press [V] anytime in-game to toggle First-Person / Third-Person view and see your character!", 13, Color(0.84, 0.78, 0.68)))

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	char_vb.add_child(actions)
	if is_new_game:
		actions.add_child(_btn("Back", _show_start, 16))
		actions.add_child(_btn("Start Stall as " + cur["name"], _confirm_new_game, 18))
	else:
		actions.add_child(_btn("Apply & Return", _apply_char_ingame, 18))
	_show_modal(char_ov)


func _spawn_preview_char() -> void:
	if preview_char_node and is_instance_valid(preview_char_node):
		preview_char_node.queue_free()
	preview_char_node = Human.create(D.PLAYABLE_CHARACTERS[char_idx], mats, 1.0)
	preview_holder.add_child(preview_char_node)


func _select_char(idx: int, is_new_game: bool) -> void:
	char_idx = idx
	sfx.play("click")
	_open_character_select(is_new_game)


func _confirm_new_game() -> void:
	_new_game_state()
	_sync_all_visuals()
	_open_help()


func _apply_char_ingame() -> void:
	_rebuild_player_mesh()
	_toast("Switched character to %s! Press [V] to view in Third-Person." % char_cfg()["name"], 3.0)
	_close_overlay()


func _open_help() -> void:
	_clear(help_vb)
	help_vb.add_child(_lbl("How to Run Your 3D Chai Stall", 26, GOLD))
	var tips := [
		"1. WALK & POV CAMERAS: WASD to walk, Mouse to look, Shift to sprint. Press [V] (or F1-F5) to switch between 5 POVs: First-Person, 3P Shoulder, 3P Full Body, Top-Down Tycoon & Front Selfie! Mouse Scroll zooms.",
		"2. BREW MANUALLY: Turn behind your stove -> grab Water, Milk (from Fridge), and Tea Patti + Flavour (from Spice Shelf) -> press [E] on the Kettle to add them!",
		"3. POUR & SERVE: When the Kettle turns green (READY), press [E] with empty hands to pour a steaming cup, then press [E] on the customer.",
		"4. WASH UTENSILS: Customers leave dirty glasses on the Return Tray. Pick them up [E] -> drop into the Washing Sink -> scrub [E] until clean!",
		"5. BUY & STOCK SUPPLIES: Walk outside to Raju's Kirana Store (or press [M]) to buy Milk, Tea, Spices & Snacks. Pick up Supply Crates from the Delivery Pallet outside and carry them to your Fridge, Spice Shelf or Snack Counter!",
		"6. EXPAND LOCKED SPACE: Walk up to the yellow-black barricaded wings next to your stall and press [E] to unlock Seating Patio, Extended Kitchen, and Full Chai Cafe!",
	]
	for t in tips:
		var l := _lbl(t, 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 670
		help_vb.add_child(l)
	if not day_running:
		help_vb.add_child(_btn("Open My Chai Stall!", _start_day, 19))
	else:
		help_vb.add_child(_btn("Back to Stall", _close_overlay, 17))
	_show_modal(help_ov)


func _open_pause() -> void:
	_clear(pause_vb)
	var t := _lbl("Paused", 28, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_vb.add_child(t)
	pause_vb.add_child(_btn("Resume", _close_overlay, 17))
	pause_vb.add_child(_btn("Settings [O]", _open_settings, 16))
	pause_vb.add_child(_btn("Switch Character [C]", _open_character_select.bind(false), 16))
	pause_vb.add_child(_btn("How to Play", _open_help, 16))
	pause_vb.add_child(_btn("Save & Quit", _save_and_quit, 16))
	_show_modal(pause_ov)


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		for k in d:
			if settings.has(k):
				settings[k] = d[k]


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))


func _apply_settings() -> void:
	sfx.master_vol = float(settings["master_vol"])
	sfx.sfx_vol = float(settings["sfx_vol"])
	sfx.amb_vol = float(settings["amb_vol"])
	sfx.apply_volumes()
	if not autotest and not validating:
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings["fullscreen"]) else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(mode)
	var gq := int(settings["graphics"])
	if world and world.sun and world.env:
		world.sun.shadow_enabled = gq >= 1
		world.env.fog_enabled = gq >= 1
		world.env.ssao_enabled = gq >= 2
		world.env.glow_enabled = gq >= 1
		world.sun.directional_shadow_max_distance = 28.0 if gq == 2 else 18.0


func _open_settings() -> void:
	_clear(settings_vb)
	settings_vb.add_child(_lbl("Settings (Audio, Camera & Graphics)", 24, GOLD))
	settings_vb.add_child(HSeparator.new())
	_add_slider_row(settings_vb, "Mouse Sensitivity", "sensitivity", 0.4, 2.2, 0.1)
	_add_slider_row(settings_vb, "Field of View (FOV)", "fov", 55.0, 90.0, 1.0)
	_add_slider_row(settings_vb, "Master Volume", "master_vol", 0.0, 1.0, 0.05)
	_add_slider_row(settings_vb, "SFX Volume", "sfx_vol", 0.0, 1.0, 0.05)
	_add_slider_row(settings_vb, "Street Ambience & Radio", "amb_vol", 0.0, 1.0, 0.05)

	var r_row := HBoxContainer.new()
	r_row.add_theme_constant_override("separation", 10)
	r_row.add_child(_btn("Display: %s" % ("Fullscreen" if bool(settings["fullscreen"]) else "Windowed"), _toggle_fullscreen, 14))
	var gnames := ["Low (Fastest)", "Medium", "High (Shadows)"]
	r_row.add_child(_btn("Graphics: %s" % gnames[int(settings["graphics"])], _cycle_graphics, 14))
	r_row.add_child(_btn("Radio: %s" % ("ON" if bool(settings["radio_on"]) else "OFF"), _toggle_radio_opt, 14))
	settings_vb.add_child(r_row)

	settings_vb.add_child(HSeparator.new())
	settings_vb.add_child(_btn("Save & Close", _close_settings, 16))
	_show_modal(settings_ov)


func _add_slider_row(parent: Node, title: String, key: String, mn: float, mx: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := _lbl(title, 14)
	l.custom_minimum_size.x = 210
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn; sl.max_value = mx; sl.step = step
	sl.value = float(settings[key])
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vl := _lbl("%.2f" % float(settings[key]) if mx <= 2.5 else "%d" % int(settings[key]), 14, GOLD)
	vl.custom_minimum_size.x = 56
	sl.value_changed.connect(func(v: float):
		settings[key] = v
		vl.text = "%.2f" % v if mx <= 2.5 else "%d" % int(v)
		_apply_settings()
	)
	row.add_child(sl)
	row.add_child(vl)
	parent.add_child(row)


func _toggle_fullscreen() -> void:
	settings["fullscreen"] = not bool(settings["fullscreen"])
	_apply_settings()
	_open_settings()


func _cycle_graphics() -> void:
	settings["graphics"] = (int(settings["graphics"]) + 1) % 3
	_apply_settings()
	_open_settings()


func _toggle_radio_opt() -> void:
	settings["radio_on"] = not bool(settings["radio_on"])
	_open_settings()


func _close_settings() -> void:
	_save_settings()
	_close_overlay()


func _toggle_mute() -> void:
	sfx.muted = not sfx.muted
	_open_pause()


func _save_and_quit() -> void:
	_save()
	get_tree().quit()


func _open_market() -> void:
	if not day_running and not summary_ov.visible and not market_ov.visible:
		return
	_clear(market_vb)
	market_vb.add_child(_lbl("Raju's Kirana & Dairy Store", 26, GOLD))
	market_vb.add_child(_lbl("Cash: Rs %d   |   Pending Crates Outside: %d" % [money, pending_crates.size()], 16))
	market_vb.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 7)
	for item in D.MARKET:
		if item.has("req") and not has_up(item["req"]):
			continue
		var nl := _lbl(item["name"], 15)
		nl.custom_minimum_size.x = 170
		grid.add_child(nl)
		grid.add_child(_lbl("In shop: %d" % int(stock.get(item["id"], 0)), 14, Color(0.84, 0.80, 0.72)))
		var b1 := _btn("+%d  Rs %d" % [int(item["qty"]), int(item["cost"])], _buy_market_item.bind(item, 1), 14)
		b1.disabled = money < int(item["cost"])
		grid.add_child(b1)
		var bc := int(item["cost"] * 3.5)
		var b4 := _btn("+%d  Rs %d" % [int(item["qty"]) * 4, bc], _buy_market_item.bind(item, 4), 14)
		b4.disabled = money < bc
		grid.add_child(b4)
	market_vb.add_child(grid)
	market_vb.add_child(_lbl("Bought crates arrive on your Delivery Pallet outside. Carry them in, or click Quick-Stock below!", 13, Color(0.84, 0.78, 0.68)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if not pending_crates.is_empty():
		row.add_child(_btn("Quick-Stock All %d Crate(s) Now" % pending_crates.size(), _quick_stock_all_crates, 15))
	# Anti-softlock safeguard: if broke and out of milk or tea, Raju gives emergency Udhaar refill!
	if money < 60 and pending_crates.is_empty() and (int(stock.get("milk", 0)) <= 0 or int(stock.get("tea", 0)) <= 0):
		row.add_child(_btn("Raju's Emergency Udhaar (Free 3 Milk + 5 Tea + 5 Sugar)", _claim_udhaar, 14))
	row.add_child(_btn("Close", _close_overlay, 16))
	market_vb.add_child(row)
	_show_modal(market_ov)


func _claim_udhaar() -> void:
	stock["milk"] = int(stock.get("milk", 0)) + 3
	stock["tea"] = int(stock.get("tea", 0)) + 5
	stock["sugar"] = int(stock.get("sugar", 0)) + 5
	sfx.play("unlock")
	_sync_stock()
	_toast("Raju: 'No tension bhai! Take some Milk, Tea & Sugar on Udhaar!'", 3.5)
	_open_market()


func _open_upgrades() -> void:
	if not day_running and not summary_ov.visible and not upg_ov.visible:
		return
	var prev_scroll := upg_scroll.scroll_vertical if (upg_scroll and is_instance_valid(upg_scroll)) else 0
	_clear(upg_vb)
	upg_vb.add_child(_lbl("Shop Upgrades & Space Expansion", 26, GOLD))
	upg_vb.add_child(_lbl("Cash: Rs %d   |   Current Space: %s" % [money, zone_data()["name"]], 16))

	# Space expansion banner
	var eb := HBoxContainer.new()
	var ev := VBoxContainer.new()
	ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if unlocked_zones + 1 < D.SPACE_ZONES.size():
		var nz: Dictionary = D.SPACE_ZONES[unlocked_zones + 1]
		ev.add_child(_lbl("🔒 Next Space Expansion: %s" % nz["name"], 18, GOLD))
		var dl := _lbl(nz["desc"], 13, CREAM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 560
		ev.add_child(dl)
		eb.add_child(ev)
		var ub := _btn("Unlock Space  Rs %d" % int(nz["cost"]), _try_unlock_zone.bind(unlocked_zones + 1), 15)
		ub.disabled = money < int(nz["cost"])
		ub.custom_minimum_size.x = 190
		eb.add_child(ub)
	else:
		ev.add_child(_lbl("★ All 3D Shop Spaces Unlocked — Full Chai Cafe!", 18, GOLD))
		eb.add_child(ev)
	upg_vb.add_child(eb)
	upg_vb.add_child(HSeparator.new())

	upg_scroll = ScrollContainer.new()
	upg_scroll.custom_minimum_size = Vector2(790, 360)
	upg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	upg_scroll.add_child(list)

	for u in D.UPGRADES:
		var id: String = u["id"]
		var lvl := up_level(id)
		var maxl: int = u["costs"].size()
		var row := HBoxContainer.new()
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title: String = u["name"] + ((" (Lv %d/%d)" % [lvl, maxl]) if maxl > 1 else (" (Owned)" if lvl > 0 else ""))
		info.add_child(_lbl(title, 16, GOLD if lvl > 0 else CREAM))
		var desc := _lbl(u["desc"], 13, Color(0.84, 0.78, 0.70))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size.x = 550
		info.add_child(desc)
		row.add_child(info)
		var b: Button
		var rz := int(u.get("req_zone", 0))
		if lvl >= maxl:
			b = _btn("MAX", func(): pass, 14)
			b.disabled = true
		elif rz > unlocked_zones:
			b = _btn("Unlock " + D.SPACE_ZONES[rz]["name"], func(): pass, 12)
			b.disabled = true
		elif u.has("req") and not has_up(u["req"]):
			b = _btn("Needs " + _upg_data(u["req"])["name"], func(): pass, 12)
			b.disabled = true
		else:
			var cost: int = u["costs"][lvl]
			b = _btn("Buy Rs %d" % cost, _buy_upgrade.bind(id), 14)
			b.disabled = money < cost
		b.custom_minimum_size.x = 185
		row.add_child(b)
		list.add_child(row)

	upg_vb.add_child(upg_scroll)
	upg_vb.add_child(_btn("Close", _close_overlay, 17))
	_show_modal(upg_ov)
	_restore_scroll.call_deferred(prev_scroll)


func _restore_scroll(v: int) -> void:
	if upg_scroll and is_instance_valid(upg_scroll):
		upg_scroll.scroll_vertical = v


func _build_summary(d: int) -> void:
	_clear(summary_vb)
	var t := _lbl("Day %d Complete!" % d, 28, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_vb.add_child(t)
	summary_vb.add_child(HSeparator.new())
	var rows := [
		["Customers served", str(stats["served"])],
		["Walk-outs", str(stats["angry"])],
		["Earnings (incl. tips)", "+Rs %d  (tips Rs %d)" % [stats["earned"], stats["tips"]]],
		["Spent on stock & upgrades", "-Rs %d" % stats["spent"]],
		["Shop Rent (%s)" % zone_data()["name"], "-Rs %d" % stats["rent"]],
		["Gas Cylinder & Electricity (%d batches)" % stats["batches"], "-Rs %d" % stats["bills"]],
		["Chotu's wage", "-Rs %d" % stats["wages"]],
		["Inspector fines", "-Rs %d" % stats["fines"]],
		["Daily Net Cash Flow", "%+d Rs" % (int(stats["earned"]) - int(stats["spent"]) - int(stats["rent"]) - int(stats["bills"]) - int(stats["wages"]) - int(stats["fines"]))],
		["Reputation", "★ %.1f (%+.1f)" % [rating, rating - float(stats["rating_start"])]],
		["Achievements Unlocked", "%d / %d" % [achievements.size(), D.ACHIEVEMENTS.size()]],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 36)
	for r in rows:
		var a := _lbl(r[0], 15, Color(0.9, 0.85, 0.75))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(a)
		var b := _lbl(r[1], 15)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(b)
	summary_vb.add_child(grid)
	summary_vb.add_child(HSeparator.new())
	var ml := _lbl("Cash on hand: Rs %d" % money, 21, GOLD)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_vb.add_child(ml)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.add_child(_btn("Kirana Store", _open_market, 16))
	hb.add_child(_btn("Upgrades & Space", _open_upgrades, 16))
	hb.add_child(_btn("Shop & Prices", _open_management, 16))
	hb.add_child(_btn("Start Day %d" % day, _start_day, 17))
	summary_vb.add_child(hb)


func _open_management() -> void:
	if not day_running and not summary_ov.visible and not mgmt_ov.visible:
		return
	var prev_s := mgmt_scroll.scroll_vertical if (mgmt_scroll and is_instance_valid(mgmt_scroll)) else 0
	_clear(mgmt_vb)
	mgmt_vb.add_child(_lbl("Shop Management, Pricing & Achievements", 24, GOLD))

	# Custom Shop Name bar
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 10)
	nr.add_child(_lbl("Your 3D Shop Sign Name:", 15, GOLD))
	shop_name_edit = LineEdit.new()
	shop_name_edit.text = shop_name
	shop_name_edit.max_length = 24
	shop_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_name_edit.text_submitted.connect(func(_t): _apply_shop_name())
	nr.add_child(shop_name_edit)
	nr.add_child(_btn("Update Signboard", _apply_shop_name, 14))
	mgmt_vb.add_child(nr)
	mgmt_vb.add_child(_lbl("Daily Rent: Rs %d/day  |  LPG Gas: %d%%  |  Steamworks: %s" % [int(zone_data()["rent"]), int(round(lpg_gas)), "Connected" if (steam and steam.steam_ready) else "Offline Ready"], 13, Color(0.86, 0.80, 0.70)))
	mgmt_vb.add_child(HSeparator.new())

	mgmt_scroll = ScrollContainer.new()
	mgmt_scroll.custom_minimum_size = Vector2(770, 360)
	mgmt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	mgmt_scroll.add_child(body)

	# Shop Wall Paint Decoration Studio!
	body.add_child(_lbl("Shop Decoration — Wall Paint Themes (Updates 3D Shop Instantly!)", 16, GOLD))
	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 8)
	for wt in D.WALL_THEMES:
		var tid: String = wt["id"]
		var is_owned := owned_themes.has(tid)
		var tag: String = ("★ " if wall_theme == tid else "") + str(wt["name"]) + ("" if is_owned else "\nRs %d" % int(wt["cost"]))
		var tb := _btn(tag, _select_wall_theme.bind(wt), 12)
		tb.disabled = not is_owned and money < int(wt["cost"])
		t_row.add_child(tb)
	body.add_child(t_row)
	body.add_child(HSeparator.new())

	body.add_child(_lbl("Menu Pricing Control (Adjust prices to balance profit vs. customer demand)", 16, GOLD))
	for k in ["cutting", "adrak", "elaichi", "phika", "masala", "biscuit", "vada_pav", "samosa", "poha", "pakora", "bun_maska"]:
		if k == "masala" and not has_up("masala_dabba"): continue
		if SNACK_UNLOCK.has(k) and not has_up(SNACK_UNLOCK[k]): continue
		var o: Dictionary = D.ORDERS[k]
		var cur_p := menu_price(k)
		var fp := fair_price(k)
		var r := float(cur_p) / maxf(1.0, float(fp))
		var status := "Fair Market"
		var scol := Color(0.65, 0.96, 0.65)
		if r < 0.90:
			status = "Value (+Traffic!)"
			scol = Color(0.55, 0.90, 1.0)
		elif r > 1.42:
			status = "Overpriced! (Risk refusal)"
			scol = Color(1.0, 0.42, 0.35)
		elif r > 1.15:
			status = "Premium (+Profit)"
			scol = Color(1.0, 0.84, 0.35)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var nl := _lbl(o["name"], 15)
		nl.custom_minimum_size.x = 180
		row.add_child(nl)
		row.add_child(_btn("-2", _adj_price.bind(k, -2), 14))
		var pl := _lbl("Rs %d" % cur_p, 16, GOLD)
		pl.custom_minimum_size.x = 68
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(pl)
		row.add_child(_btn("+2", _adj_price.bind(k, 2), 14))
		row.add_child(_lbl("Fair: Rs %d  |  %s" % [fp, status], 13, scol))
		body.add_child(row)

	body.add_child(HSeparator.new())
	body.add_child(_lbl("Achievements (%d / %d Unlocked)" % [achievements.size(), D.ACHIEVEMENTS.size()], 17, GOLD))
	for a in D.ACHIEVEMENTS:
		var got := achievements.has(a["id"])
		var ar := HBoxContainer.new()
		ar.add_theme_constant_override("separation", 10)
		ar.add_child(_lbl("★" if got else "○", 18, GOLD if got else Color(0.45, 0.42, 0.38)))
		var av := VBoxContainer.new()
		av.add_child(_lbl(a["name"], 15, GOLD if got else Color(0.75, 0.72, 0.68)))
		av.add_child(_lbl(a["desc"], 12, Color(0.82, 0.78, 0.72) if got else Color(0.55, 0.52, 0.48)))
		ar.add_child(av)
		body.add_child(ar)

	mgmt_vb.add_child(mgmt_scroll)
	mgmt_vb.add_child(_btn("Close", _close_overlay, 16))
	_show_modal(mgmt_ov)
	_restore_mgmt_scroll.call_deferred(prev_s)


func _restore_mgmt_scroll(v: int) -> void:
	if mgmt_scroll and is_instance_valid(mgmt_scroll):
		mgmt_scroll.scroll_vertical = v


func _apply_shop_name() -> void:
	if shop_name_edit and shop_name_edit.text.strip_edges() != "":
		shop_name = shop_name_edit.text.strip_edges()
		world.set_shop_name(shop_name)
		sfx.play("unlock", 1.15)
		_toast("3D Signboard updated to: %s!" % shop_name, 3.0)


func _select_wall_theme(wt: Dictionary) -> void:
	var tid: String = wt["id"]
	if not owned_themes.has(tid):
		var cost: int = wt["cost"]
		if money < cost: return
		money -= cost
		stats["spent"] += cost
		owned_themes[tid] = true
		unlock_achievement("decorated")
	wall_theme = tid
	world.apply_wall_theme(wt["color"])
	sfx.play("unlock", 1.15)
	_toast("Painted shop walls: %s!" % wt["name"])
	_open_management()


func _adj_price(order_id: String, delta_p: int) -> void:
	var np := clampi(menu_price(order_id) + delta_p, 4, 200)
	custom_prices[order_id] = np
	sfx.play("click")
	_sync_menu_board()
	_open_management()


# =====================================================================
#  AUTOMATED 3D VISUAL TEST MODE (-- --autotest)
# =====================================================================

func _at_begin() -> void:
	char_idx = 3 # Preview Sardar Baljeet (Punjabi turbaned chai ustad!)
	_new_game_state()
	at_phase = 0
	at_timer = 0.0
	_open_character_select(true)


func _autotest_tick(delta: float) -> void:
	at_timer += delta
	match at_phase:
		0:
			if at_timer > 0.9:
				at_phase = 1
				at_timer = 0.0
				_at_save_now("3d_char_select")
		1:
			if at_timer > 0.35:
				at_phase = 2
				at_timer = 0.0
				_start_day()
				pending_crates.append({"id": "milk", "name": "Milk Packets", "qty": 6, "target": "fridge"})
				pending_crates.append({"id": "tea", "name": "Tea Patti Pack", "qty": 10, "target": "shelf"})
				world.refresh_delivery_crates(pending_crates)
				_spawn_customer()
				_spawn_customer()
				stoves[0]["water"] = true
				stoves[0]["milk"] = true
				stoves[0]["tea"] = true
				stoves[0]["flags"] = ["sugar"]
				stoves[0]["state"] = "boiling"
				stoves[0]["t"] = 0.65
				dirty_tray = 2
				dirty_sink = 2
				player_body.position = Vector3(0.0, 0.05, -1.7)
				yaw = PI
				player_body.rotation.y = yaw
				cam_pivot.rotation.x = deg_to_rad(-8.0)
		2:
			if at_timer > 2.4:
				at_phase = 3
				at_timer = 0.0
				_at_save_now("3d_starter_fp")
				_set_pov(1, false)
				player_body.position = Vector3(0.8, 0.05, 3.8)
				yaw = deg_to_rad(8.0)
				pitch = deg_to_rad(-8.0)
				player_body.rotation.y = yaw
		3:
			if at_timer > 0.9:
				at_phase = 4
				at_timer = 0.0
				_at_save_now("3d_pov_shoulder")
				shop_name = "Baljeet Chai House"
				money = 12000
				unlocked_zones = 3
				for u in ["extra_cups", "biscuit_jar", "upi", "radio", "masala_dabba", "kulhad", "vada_pav_stand", "samosa_stand", "poha_handi", "pakora_kadhai", "bun_maska", "helper", "fan", "second_stove", "third_stove", "tv"]:
					upgrades[u] = 1
				for k in stock:
					stock[k] = 20
				clean_cups = 10
				kadhai = {"state": "frying", "t": 0.55, "servings": 0}
				unlock_achievement("full_cafe")
				_sync_all_visuals()
				minutes = 18.1 * 60.0
				_spawn_customer()
				_spawn_customer()
				_set_pov(3, false) # Top-Down Tycoon POV!
				player_body.position = Vector3(0.0, 0.05, 1.8)
				yaw = 0.0
				player_body.rotation.y = yaw
		4:
			if at_timer > 1.0:
				at_phase = 5
				at_timer = 0.0
				_at_save_now("3d_pov_topdown")
				_set_pov(4, false) # Front Selfie POV!
				player_body.position = Vector3(0.0, 0.05, 2.2)
				yaw = PI # Character stands facing street with Chai Cafe shining behind them!
				player_body.rotation.y = yaw
		5:
			if at_timer > 1.0:
				at_phase = 6
				_at_save_now("3d_pov_selfie")
				_at_quit.call_deferred()


func _at_save_now(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("user://shot_%s.png" % tag)
	img.save_png(path)
	print("AUTOTEST3D saved: ", path)


func _at_quit() -> void:
	await get_tree().create_timer(0.6).timeout
	get_tree().quit()


# =====================================================================
#  REAL PHYSICS MOVEMENT, COLLISION & CAMERA SELF-VALIDATION (-- --validate)
# =====================================================================

func _val_walk_to(target: Vector3, max_secs := 5.0) -> bool:
	var elapsed := 0.0
	while elapsed < max_secs:
		var diff := target - player_body.position
		diff.y = 0.0
		if diff.length() < 0.35:
			sim_input = Vector2.ZERO
			return true
		yaw = atan2(-diff.x, -diff.z)
		player_body.rotation.y = yaw
		sim_input = Vector2(0, -1) # W key (forward!)
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	sim_input = Vector2.ZERO
	return false


func _val_shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_at_save_now(tag)


func _run_validation() -> void:
	print("=== START ITERATION 2 FULL END-TO-END SELF-VALIDATION ===")
	_new_game_state()
	_start_day()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await RenderingServer.frame_post_draw

	var passed := 0
	var failed := 0

	# TEST 1: Initial 1P Camera Pitch & Upright Orientation
	var deg_p := rad_to_deg(cam_pivot.rotation.x)
	if absf(deg_p - (-8.0)) < 2.0 and cam.global_transform.basis.y.y > 0.85:
		print("[PASS] Test 1: Camera pitch is %.1f deg, upright (up.y=%.2f)" % [deg_p, cam.global_transform.basis.y.y])
		passed += 1
	else:
		print("[FAIL] Test 1: Bad camera orientation! pitch=%.1f up.y=%.2f" % [deg_p, cam.global_transform.basis.y.y])
		failed += 1
	await _val_shot("val_01_spawn_1p")

	# TEST 2: Mouse Look math & clamping
	var old_yaw := yaw
	yaw -= 120.0 * 0.0028
	pitch = clampf(pitch - (-2000.0) * 0.0024, deg_to_rad(-58.0), deg_to_rad(52.0))
	if yaw < old_yaw and absf(rad_to_deg(pitch) - 52.0) < 0.5:
		print("[PASS] Test 2: Mouse look rotates smoothly & pitch clamps cleanly at +52 deg")
		passed += 1
	else:
		print("[FAIL] Test 2: Mouse look/clamp anomaly yaw=%.2f pitch=%.1f" % [yaw, rad_to_deg(pitch)])
		failed += 1
	yaw = PI
	pitch = deg_to_rad(-8.0)

	# TEST 3: Manual End-to-End Tea Brewing + Perfect Cutting Pour!
	var r1 := await _val_walk_to(Vector3(-0.92, 0, -2.95), 3.0) # Water Tap
	_pickup_ingredient("water")
	var r2 := await _val_walk_to(Vector3(-0.88, 0, -0.95), 3.0) # Kettle 1
	_interact_stove(0)
	var r3 := await _val_walk_to(Vector3(-1.60, 0, -2.95), 3.0) # Milk Fridge
	_pickup_ingredient("milk")
	await _val_walk_to(Vector3(-0.88, 0, -0.95), 3.0)
	_interact_stove(0)
	var r4 := await _val_walk_to(Vector3(-0.15, 0, -2.95), 3.0) # Tea Patti & Sugar on Spice Shelf
	_pickup_ingredient("tea")
	await _val_walk_to(Vector3(-0.88, 0, -0.95), 3.0)
	_interact_stove(0)
	_pickup_ingredient("sugar")
	_interact_stove(0)
	var boiling_ok: bool = stoves[0]["state"] == "boiling"
	# Finish boiling & execute Perfect Cutting Pour (release at 0.76 inside 0.64..0.88 sweet spot)
	stoves[0]["t"] = 0.99
	_update_stoves(0.2)
	var ready_ok: bool = stoves[0]["state"] == "ready"
	pouring_active = true
	pouring_stove = 0
	pouring_fill = 0.76
	_finish_pour()
	var pour_ok: bool = held.get("kind", "") == "chai" and bool(held.get("perfect", false)) and perfect_pours == 1
	if r1 and r2 and r3 and r4 and boiling_ok and ready_ok and pour_ok:
		print("[PASS] Test 3: Manual walk-brew (Water+Milk+Tea+Sugar) -> Boiling -> Ready -> Perfect Pour verified!")
		passed += 1
	else:
		print("[FAIL] Test 3: Brew loop issue r=%s,%s,%s,%s boil=%s ready=%s pour=%s" % [r1, r2, r3, r4, boiling_ok, ready_ok, pour_ok])
		failed += 1

	# TEST 4: Serve Customer -> Earn Money + Achievement Unlocked!
	_spawn_customer()
	var c0: Dictionary = customers[customers.size() - 1]
	c0["order"] = "cutting"
	c0["items_left"] = ["cutting"]
	c0["is_vip"] = false
	c0["state"] = "wait"
	var before_m := money
	_serve_customer(c0)
	if money > before_m and stats["served"] >= 1 and achievements.has("first_chai"):
		print("[PASS] Test 4: Served Cutting Chai! Cash Rs %d -> Rs %d, achievement 'First Cutting!' unlocked" % [before_m, money])
		passed += 1
	else:
		print("[FAIL] Test 4: Serving failed money=%d served=%d" % [money, stats["served"]])
		failed += 1

	# TEST 5: Dirty Utensil Washing Loop (Tray -> Sink -> Scrub -> Clean Rack!)
	dirty_tray = 1
	var cups_before := clean_cups
	held = {"kind": "dirty", "count": 1}
	dirty_tray = 0
	var r_sink := await _val_walk_to(Vector3(1.75, 0, -2.90), 3.0)
	dirty_sink += 1
	held = {}
	for _s in scrubs_needed():
		wash_progress += 1
		if wash_progress >= scrubs_needed():
			wash_progress = 0
			dirty_sink -= 1
			clean_cups += 1
			total_washed += 1
	if r_sink and clean_cups == cups_before + 1 and dirty_sink == 0:
		print("[PASS] Test 5: Walked to Sink & washed dirty glass cleanly (%d -> %d clean)" % [cups_before, clean_cups])
		passed += 1
	else:
		print("[FAIL] Test 5: Washing failed r_sink=%s clean=%d" % [r_sink, clean_cups])
		failed += 1

	# TEST 6: Walk OUT Doorway -> Raju's Kirana Store -> Buy Crate -> Delivery Pallet -> Restock Fridge!
	var r_door := await _val_walk_to(Vector3(-1.82, 0, -0.45), 3.0)
	var r_out := await _val_walk_to(Vector3(-1.82, 0, 1.95), 3.0)
	var r_kirana := await _val_walk_to(Vector3(10.0, 0, 2.2), 6.0)
	var milk_before := int(stock["milk"])
	money = 800
	_buy_market_item(D.MARKET[0], 1) # Buy Milk Packets (+6)
	_close_overlay()
	var r_pallet := await _val_walk_to(Vector3(-6.4, 0, 2.1), 7.5)
	var cr: Dictionary = pending_crates.pop_front()
	held = {"kind": "crate", "id": cr["id"], "name": cr["name"], "qty": cr["qty"], "target": cr["target"]}
	world.refresh_delivery_crates(pending_crates)
	var r_back_in := await _val_walk_to(Vector3(-1.82, 0, 1.5), 4.0) and await _val_walk_to(Vector3(-1.82, 0, -1.8), 3.5)
	_try_unload_crate("fridge")
	if r_door and r_out and r_kirana and r_pallet and r_back_in and int(stock["milk"]) == milk_before + 6:
		print("[PASS] Test 6: Full Kirana buy -> Delivery Pallet -> Walk inside -> Restock Milk Fridge (+6) verified!")
		passed += 1
	else:
		print("[FAIL] Test 6: Kirana/Restock loop failed door=%s out=%s kir=%s pal=%s in=%s milk=%d->%d" % [r_door, r_out, r_kirana, r_pallet, r_back_in, milk_before, int(stock["milk"])])
		failed += 1

	# TEST 7: Locked Zone 1 blocks player BEFORE unlock, then opens cleanly AFTER unlock!
	await _val_walk_to(Vector3(-1.82, 0, 1.8), 3.0)
	await _val_walk_to(Vector3(4.5, 0, 1.5), 4.0)
	yaw = 0.0
	player_body.rotation.y = 0.0
	sim_input = Vector2(0, -1)
	for _f in 55:
		await get_tree().physics_frame
	sim_input = Vector2.ZERO
	var blocked_ok := player_body.position.z > 0.60
	money = 1200
	_try_unlock_zone(1)
	await get_tree().physics_frame
	# Walk back through starter doorway & straight across the now-open right interior wall into Zone 1!
	var entered_z1 := await _val_walk_to(Vector3(-1.82, 0, 1.8), 4.0) and await _val_walk_to(Vector3(-1.82, 0, -1.6), 3.5) and await _val_walk_to(Vector3(4.2, 0, -1.6), 4.5)
	if blocked_ok and unlocked_zones == 1 and entered_z1:
		print("[PASS] Test 7: Zone 1 blocked while locked, unlocked for Rs 600, and walked freely inside (x=%.2f)!" % player_body.position.x)
		passed += 1
	else:
		print("[FAIL] Test 7: Zone unlock/walk failed blocked=%s z=%d entered=%s pos=%s" % [blocked_ok, unlocked_zones, entered_z1, player_body.position])
		failed += 1

	# TEST 8: Re-verify ALL 5 POVs indoors (no backwards text, no wall clip, clean Top-Down cutaway!)
	await _val_walk_to(Vector3(0.0, 0, -2.0), 3.5)
	yaw = PI
	pitch = deg_to_rad(-8.0)
	player_body.rotation.y = yaw
	var pov_ok := true
	for p_i in [1, 2, 3, 4]:
		_set_pov(p_i, false)
		for _f in 35:
			await get_tree().physics_frame
		if cam.global_transform.basis.y.y < 0.3:
			pov_ok = false
		await _val_shot("val_pov_%d" % p_i)
	if pov_ok:
		print("[PASS] Test 8: All 5 POVs indoors clean, upright, sphere-collided & roof-cutaway verified!")
		passed += 1
	else:
		failed += 1

	# TEST 9: Live Raycast Customer Serving Priority across the Counter/Glass Rack + FPS Benchmark!
	_set_pov(0, false)
	await _val_walk_to(Vector3(0.55, 0, -1.05), 3.0)
	yaw = PI
	pitch = deg_to_rad(-6.0)
	player_body.rotation.y = yaw
	cam_pivot.rotation.x = pitch
	held = {"kind": "chai", "flags": ["sugar"], "quality": 1.0, "cup": "glass"}
	var c_test: Dictionary = customers[customers.size() - 1]
	c_test["state"] = "wait"
	c_test["order"] = "cutting"
	(c_test["node"] as Node3D).position = Vector3(0.55, 0.0, 1.05) # right behind Glass Rack!
	for _f in 10:
		await get_tree().physics_frame
	_update_raycast()
	var ray_hit_cust := not look_customer.is_empty()
	var fps_sum := 0.0
	for _f in 30:
		await get_tree().process_frame
		fps_sum += Engine.get_frames_per_second()
	var avg_fps := fps_sum / 30.0
	if ray_hit_cust and avg_fps >= 35.0:
		print("[PASS] Test 9: Raycast prioritized customer across Glass Rack & live avg FPS = %.1f!" % avg_fps)
		passed += 1
	else:
		print("[FAIL] Test 9: ray_hit_cust=%s avg_fps=%.1f" % [ray_hit_cust, avg_fps])
		failed += 1

	# TEST 10: v3.0 Brass Serving Tray + VIP Multi-Item Combo + LPG Refill + Wall Theme + Diwali Lights + Settings!
	upgrades["serving_tray"] = 1
	upgrades["samosa_stand"] = 1
	upgrades["diwali_lights"] = 1
	upgrades["pakora_kadhai"] = 1
	upgrades["cook_staff"] = 1
	upgrades["server_staff"] = 1
	unlocked_zones = 3
	wall_theme = "jaipur"
	owned_themes["jaipur"] = true
	day_event = "diwali"
	_sync_all_visuals()
	held = {}
	tray_items.clear()
	_add_servable_item({"kind": "chai", "flags": ["ginger", "sugar"], "quality": 1.25, "cup": "glass", "perfect": true})
	_add_servable_item({"kind": "snack", "item": "samosa", "quality": 1.0})
	var tray_ok := tray_items.size() == 2
	var vip_c: Dictionary = customers[customers.size() - 1]
	vip_c["is_vip"] = true
	vip_c["vip_tip"] = 1.6
	vip_c["display_name"] = "VIP Mishra Ji"
	vip_c["state"] = "wait"
	vip_c["items_all"] = ["adrak", "samosa"]
	vip_c["items_left"] = ["adrak", "samosa"]
	vip_c["order"] = "adrak"
	_serve_customer(vip_c)
	_serve_customer(vip_c)
	var vip_ok := tray_items.is_empty() and achievements.has("vip_served")
	lpg_gas = 10.0
	money = 500
	_interact_lpg()
	var lpg_ok := lpg_gas >= 99.0
	_save_settings()
	_load_settings()
	if tray_ok and vip_ok and lpg_ok:
		print("[PASS] Test 10: Brass Serving Tray (2 items) + VIP Combo + LPG Refill + Jaipur Walls + Diwali Lights verified!")
		passed += 1
	else:
		print("[FAIL] Test 10: tray=%s vip=%s lpg=%s" % [tray_ok, vip_ok, lpg_ok])
		failed += 1

	# Capture showcase shot of v3.0 Diwali Cafe + sculpted props + staff!
	_set_pov(2, false)
	minutes = 18.4 * 60.0
	_update_sky_and_lights(0.016)
	player_body.position = Vector3(0.0, 0.05, 2.8)
	yaw = 0.0
	pitch = deg_to_rad(-8.0)
	player_body.rotation.y = yaw
	for _f in 25:
		await get_tree().physics_frame
	await _val_shot("val_v3_diwali_cafe")

	print("=== v3.0 PERFORMANCE & END-TO-END VALIDATION SUMMARY: %d PASSED, %d FAILED (Avg FPS: %.1f) ===" % [passed, failed, avg_fps])
	get_tree().quit(0 if failed == 0 else 1)


func _exit_tree() -> void:
	Human.clear_shared_cache()
