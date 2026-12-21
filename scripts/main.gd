extends Node2D
## Chai Wala Simulator - main controller.
## World art, UI and gameplay are all built in code so the project stays tiny
## and easy to modify. Balance numbers live in data.gd.

const D = preload("res://scripts/data.gd")

const W := 1280.0
const H := 720.0
const COUNTER_Y := 440.0
const FEET_Y := 655.0
const SEAT_Y := 612.0
const MIN_PER_SEC := 5.0
const OPEN_MIN := 360.0
const WALK_SPEED := 150.0
const READY_TIME := 14.0
const OVER_TIME := 10.0
const DRINK_TIME := 5.0
const STOVE_X := [140.0, 290.0, 440.0]
const RACK_RECT := Rect2(530, 335, 140, 105)
const KULHAD_RECT := Rect2(682, 360, 62, 80)
const SNACK_RECTS := {
	"biscuit": Rect2(760, 345, 62, 95),
	"samosa": Rect2(832, 385, 82, 55),
	"bun_maska": Rect2(924, 380, 76, 60),
}
const SNACK_UNLOCK := {"biscuit": "biscuit_jar", "samosa": "samosa_stand", "bun_maska": "bun_maska"}
const SINK_RECT := Rect2(1040, 520, 150, 100)
const SAVE_PATH := "user://chai_save.json"
const EVENT_NAMES := {"none": "", "inspector": "Inspection Day", "cricket": "Cricket Match!", "festival": "Festival Day"}

const CHAI_COLOR := Color(0.78, 0.52, 0.30)
const GOLD := Color(1.0, 0.82, 0.35)
const CREAM := Color(1.0, 0.95, 0.85)
const DARK := Color(0.12, 0.08, 0.06)

# ---------------- persistent state ----------------
var money := 150
var day := 1
var rating := 3.0
var expansion := 0
var upgrades := {}
var stock := {}
var clean_cups := 6
var dirty_cups := 0
var total_served := 0

# ---------------- day state ----------------
var minutes := OPEN_MIN
var day_running := false
var weather := "Sunny"
var day_event := "none"
var stats := {}
var stoves: Array = []
var selected_stove := 0
var held: Dictionary = {}
var cup_mode := "glass"
var customers: Array = []
var slot_taken: Array = []
var bench_taken: Array = []
var spawn_timer := 2.0
var wash_progress := 0
var helper_timer := 0.0
var inspector_min := -1.0
var inspector_state := 0
var inspector_timer := 0.0
var floaters: Array = []
var steam: Array = []
var rain: Array = []
var vehicles: Array = []
var vehicle_timer := 3.0
var buildings: Array = []
var stars: Array = []
var anim_t := 0.0
var paused := true
var rng := RandomNumberGenerator.new()

# ---------------- autotest (run with: -- --autotest) ----------------
var autotest := false
var at_tick := 0.0
var at_shot := 0
var at_marks := [480.0, 640.0, 820.0, 1000.0, 1180.0]

# ---------------- UI ----------------
var font: Font
var sb_bubble: StyleBoxFlat
var sb_tag: StyleBoxFlat
var ui: CanvasLayer
var root: Control
var lbl_money: Label
var lbl_day: Label
var lbl_time: Label
var lbl_weather: Label
var lbl_rating: Label
var lbl_cups: Label
var lbl_hint: Label
var toast_lbl: Label
var toast_time := 0.0
var ing_buttons := {}
var cup_btn: Button
var modals: Array = []
var start_ov: Control
var start_vb: VBoxContainer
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


func _ready() -> void:
	rng.randomize()
	font = ThemeDB.fallback_font
	_make_styles()
	_gen_city()
	_new_game_state()
	_build_ui()
	_show_start()
	if "--autotest" in OS.get_cmdline_user_args():
		autotest = true
		Engine.time_scale = 3.0
		_at_begin.call_deferred()


# =====================================================================
#  STATE HELPERS
# =====================================================================

func _new_game_state() -> void:
	money = 150
	day = 1
	rating = 3.0
	expansion = 0
	upgrades = {}
	stock = {"milk": 5, "tea": 8, "sugar": 8, "ginger": 4, "elaichi": 2, "masala": 0,
		"biscuit": 0, "samosa": 0, "bun": 0, "kulhad": 0}
	clean_cups = 6
	dirty_cups = 0
	total_served = 0
	held = {}
	cup_mode = "glass"
	stoves = []
	_sync_stoves()
	_sync_slots()
	_reset_stats()


func _reset_stats() -> void:
	stats = {"earned": 0, "spent": 0, "served": 0, "angry": 0, "missed": 0, "tips": 0,
		"fines": 0, "wages": 0, "wasted": 0, "rating_start": rating}


func up_level(id: String) -> int:
	return int(upgrades.get(id, 0))


func has_up(id: String) -> bool:
	return up_level(id) > 0


func exp_data() -> Dictionary:
	return D.EXPANSIONS[expansion]


func max_slots() -> int:
	return int(exp_data()["slots"])


func price_mult() -> float:
	return float(exp_data()["mult"])


func stove_count() -> int:
	return 1 + up_level("second_stove") + up_level("third_stove")


func batch_size() -> int:
	return 4 + 2 * up_level("big_kettle")


func boil_time() -> float:
	var t := [10.0, 7.0, 5.0]
	return t[up_level("fast_burner")]


func scrubs_needed() -> int:
	var s := [4, 2, 1]
	return s[up_level("steel_sink")]


func cups_total() -> int:
	return 6 + 4 * up_level("extra_cups")


func close_min() -> float:
	return 23.0 * 60.0 if has_up("lights") else 21.0 * 60.0


func bench_seats() -> int:
	var s := [0, 3, 6]
	return s[up_level("bench")]


func slot_x(i: int) -> float:
	return lerpf(340.0, 990.0, (float(i) + 0.5) / float(max_slots()))


func seat_x(i: int) -> float:
	return 55.0 + i * 38.0


func _sync_stoves() -> void:
	while stoves.size() < stove_count():
		stoves.append(_new_stove())


func _new_stove() -> Dictionary:
	return {"state": "empty", "water": false, "milk": false, "tea": false, "flags": [], "t": 0.0, "servings": 0}


func _reset_stove(i: int) -> void:
	stoves[i] = _new_stove()


func _sync_slots() -> void:
	while slot_taken.size() < max_slots():
		slot_taken.append(false)
	while bench_taken.size() < bench_seats():
		bench_taken.append(false)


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
	return "Mystery Chai"


func _chai_color(flags: Array) -> Color:
	var c := CHAI_COLOR
	if not flags.has("sugar"):
		c = c.lightened(0.15)
	if flags.has("ginger"):
		c = c.lerp(Color(0.9, 0.7, 0.25), 0.25)
	if flags.has("elaichi"):
		c = c.lerp(Color(0.55, 0.7, 0.35), 0.25)
	if flags.has("masala"):
		c = c.lerp(Color(0.6, 0.25, 0.15), 0.3)
	return c


# =====================================================================
#  MAIN LOOP
# =====================================================================

func _process(delta: float) -> void:
	anim_t += delta
	if not paused and day_running:
		_update_game(delta)
		_update_particles(delta)
	_update_floaters(delta)
	if toast_time > 0.0:
		toast_time -= delta
		toast_lbl.modulate.a = clampf(toast_time * 2.0, 0.0, 1.0)
	_update_hud()
	queue_redraw()
	if autotest:
		_autotest_step(delta)


func _update_game(delta: float) -> void:
	minutes += delta * MIN_PER_SEC
	_update_stoves(delta)
	_update_customers(delta)
	_update_helper(delta)
	_update_inspector(delta)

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
					_float(Vector2(STOVE_X[i], 300), "Ready!", Color(0.5, 1.0, 0.5))
			"ready":
				s["t"] += delta / READY_TIME
				if s["t"] >= 1.0:
					s["state"] = "over"
					s["t"] = 0.0
			"over":
				s["t"] += delta / OVER_TIME
				if s["t"] >= 1.0:
					s["state"] = "burnt"
					stats["wasted"] += int(s["servings"])
					_float(Vector2(STOVE_X[i], 300), "Burnt!", Color(1, 0.4, 0.3))


func _update_customers(delta: float) -> void:
	for i in range(customers.size() - 1, -1, -1):
		var c: Dictionary = customers[i]
		c["t"] += delta
		match c["state"]:
			"in":
				c["x"] = move_toward(c["x"], c["tx"], WALK_SPEED * delta)
				if absf(c["x"] - c["tx"]) < 1.0:
					c["state"] = "wait"
			"wait":
				c["pat"] -= delta
				if c["pat"] <= 0.0:
					stats["angry"] += 1
					rating = clampf(rating - 0.15, 0.0, 5.0)
					_float(Vector2(c["x"], FEET_Y - 240), "Too slow!", Color(1, 0.45, 0.4))
					_leave(c)
			"to_bench":
				c["x"] = move_toward(c["x"], c["tx"], WALK_SPEED * delta)
				if absf(c["x"] - c["tx"]) < 1.0:
					c["state"] = "drink"
					c["timer"] = DRINK_TIME
			"drink":
				c["timer"] -= delta
				if c["timer"] <= 0.0:
					if c["cup"] == "glass":
						dirty_cups += 1
					_leave(c)
			"out":
				c["x"] = move_toward(c["x"], c["tx"], WALK_SPEED * delta)
				if absf(c["x"] - c["tx"]) < 1.0:
					customers.remove_at(i)


func _leave(c: Dictionary) -> void:
	_free_slot(c)
	_free_seat(c)
	c["state"] = "out"
	c["tx"] = W + 80.0 if c["dir"] > 0 else -80.0


func _free_slot(c: Dictionary) -> void:
	if c["slot"] >= 0:
		slot_taken[c["slot"]] = false
		c["slot"] = -1


func _free_seat(c: Dictionary) -> void:
	if c["seat"] >= 0:
		bench_taken[c["seat"]] = false
		c["seat"] = -1


func _update_helper(delta: float) -> void:
	var lvl := up_level("helper")
	if lvl == 0 or dirty_cups <= 0:
		helper_timer = 0.0
		return
	helper_timer += delta
	var interval := 4.0 if lvl == 1 else 2.2
	if helper_timer >= interval:
		helper_timer = 0.0
		_wash_one()


func _update_inspector(delta: float) -> void:
	if inspector_state == 0 and inspector_min > 0.0 and minutes >= inspector_min:
		inspector_state = 1
		inspector_timer = 15.0
		_toast("Food Inspector is coming in 15 seconds! Wash those dirty glasses!", 4.0)
	elif inspector_state == 1:
		inspector_timer -= delta
		if inspector_timer <= 0.0:
			inspector_state = 2
			var burnt := false
			for s in stoves:
				if s["state"] == "burnt":
					burnt = true
			if dirty_cups <= 2 and not burnt:
				var reward := 100 * (expansion + 1)
				money += reward
				stats["earned"] += reward
				rating = clampf(rating + 0.4, 0.0, 5.0)
				_toast("Inspector: 'Very clean stall!' Hygiene bonus Rs %d, reputation up." % reward, 4.0)
			else:
				var fine := 100 * (expansion + 1) + 20 * dirty_cups
				money -= fine
				stats["fines"] += fine
				rating = clampf(rating - 0.4, 0.0, 5.0)
				_toast("Inspector: 'Dirty utensils!' Fined Rs %d." % fine, 4.0)


func _update_particles(delta: float) -> void:
	for i in range(steam.size() - 1, -1, -1):
		var st: Dictionary = steam[i]
		st["p"] += st["v"] * delta
		st["t"] += delta
		if st["t"] > 1.6:
			steam.remove_at(i)
	for i in stoves.size():
		var state: String = stoves[i]["state"]
		if state in ["boiling", "ready", "over"] and rng.randf() < delta * 9.0:
			var sx: float = STOVE_X[i]
			steam.append({"p": Vector2(sx + rng.randf_range(-24, 24), 348), "v": Vector2(rng.randf_range(-8, 8), -38), "t": 0.0})
	if weather == "Rainy":
		if rain.size() < 170:
			for k in 170:
				rain.append(Vector2(rng.randf_range(0, W + 200), rng.randf_range(0, H)))
		for i in rain.size():
			var r: Vector2 = rain[i] + Vector2(-140, 760) * delta
			if r.y > H:
				r = Vector2(rng.randf_range(0, W + 200), -10)
			rain[i] = r
	vehicle_timer -= delta
	if vehicle_timer <= 0.0:
		vehicle_timer = rng.randf_range(4.0, 10.0)
		var d := 1 if rng.randf() < 0.5 else -1
		var cols := [Color(0.95, 0.8, 0.1), Color(0.2, 0.65, 0.3), Color(0.9, 0.9, 0.85)]
		vehicles.append({"x": -120.0 if d > 0 else W + 120.0, "dir": d, "col": cols[rng.randi() % cols.size()], "spd": rng.randf_range(160, 260)})
	for i in range(vehicles.size() - 1, -1, -1):
		var v: Dictionary = vehicles[i]
		v["x"] += v["dir"] * v["spd"] * delta
		if v["x"] < -200 or v["x"] > W + 200:
			vehicles.remove_at(i)


func _update_floaters(delta: float) -> void:
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f["t"] += delta
		f["p"] += Vector2(0, -32) * delta
		if f["t"] > 1.6:
			floaters.remove_at(i)


# =====================================================================
#  CUSTOMERS
# =====================================================================

func _spawn_interval() -> float:
	var h := minutes / 60.0
	var rush := 0.7
	if h >= 7.0 and h < 10.0:
		rush = 1.6
	elif h >= 10.0 and h < 12.0:
		rush = 1.0
	elif h >= 12.0 and h < 14.5:
		rush = 1.2
	elif h >= 16.0 and h < 19.5:
		rush = 1.5
	var m := rush * _weather_mult() * (0.55 + rating * 0.15) * float(exp_data()["spawn"])
	if has_up("radio"):
		m *= 1.15
	if has_up("signboard"):
		m *= 1.2
	if day_event == "cricket":
		m *= 1.6 if has_up("tv") else 1.15
	elif day_event == "festival":
		m *= 1.3
	if day == 1:
		m *= 0.75
	return clampf(9.0 / m, 1.4, 20.0) * rng.randf_range(0.7, 1.3)


func _weather_mult() -> float:
	match weather:
		"Cloudy":
			return 1.1
		"Rainy":
			return 1.5
		"Foggy":
			return 1.3
		"Heatwave":
			return 0.7
	return 1.0


func _pick_type() -> int:
	var total := 0
	for t in D.CUSTOMERS:
		if int(t["min_exp"]) <= expansion:
			total += int(t["weight"])
	var r := rng.randi() % total
	for i in D.CUSTOMERS.size():
		var t = D.CUSTOMERS[i]
		if int(t["min_exp"]) > expansion:
			continue
		r -= int(t["weight"])
		if r < 0:
			return i
	return 0


func _pick_order(t: Dictionary) -> String:
	var chai := ["cutting", "cutting", "adrak"]
	if day >= 2:
		chai.append("elaichi")
	if day >= 3:
		chai.append("phika")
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


func _spawn_customer() -> void:
	var free := []
	for i in max_slots():
		if not slot_taken[i]:
			free.append(i)
	if free.is_empty():
		stats["missed"] += 1
		return
	var slot: int = free[rng.randi() % free.size()]
	var ti := _pick_type()
	var t: Dictionary = D.CUSTOMERS[ti]
	var from_left := rng.randf() < 0.5
	var shirt: Color = t["shirt"]
	if t["acc"] == "cap":
		shirt = D.SHIRTS[rng.randi() % D.SHIRTS.size()]
	var skin: Color = D.SKINS[rng.randi() % D.SKINS.size()]
	if t["acc"] == "hat":
		skin = Color(0.96, 0.82, 0.72)
	var hair := Color(0.1, 0.08, 0.07)
	if t["acc"] == "old":
		hair = Color(0.9, 0.9, 0.9)
	elif t["acc"] == "hat":
		hair = Color(0.85, 0.65, 0.3)
	var pat: float = t["patience"]
	if has_up("fan"):
		pat *= 1.3
	if has_up("tv"):
		pat *= 1.1
	if weather == "Heatwave":
		pat *= 0.85
	var c := {
		"x": -60.0 if from_left else W + 60.0, "tx": slot_x(slot), "slot": slot, "seat": -1,
		"state": "in", "order": _pick_order(t), "pat": pat, "maxpat": pat, "type": ti,
		"t": rng.randf() * 10.0, "timer": 0.0, "cup": "", "dir": 1 if from_left else -1,
		"look": {"skin": skin, "hair": hair, "shirt": shirt, "pants": t["pants"], "acc": t["acc"],
			"cap": D.SHIRTS[rng.randi() % D.SHIRTS.size()]},
	}
	slot_taken[slot] = true
	customers.append(c)


func _serve(c: Dictionary) -> void:
	var o: Dictionary = D.ORDERS[c["order"]]
	var ok := false
	if o["kind"] == "chai" and held["kind"] == "chai":
		ok = _flags_match(held["flags"], o["flags"])
	elif o["kind"] == "snack" and held["kind"] == "snack":
		ok = held["item"] == c["order"]
	if not ok:
		c["pat"] = maxf(c["pat"] - c["maxpat"] * 0.25, 0.5)
		rating = clampf(rating - 0.05, 0.0, 5.0)
		_float(Vector2(c["x"], FEET_Y - 240), "Wrong order! I want %s" % o["short"], Color(1, 0.45, 0.4))
		_discard_held()
		return
	var frac: float = c["pat"] / c["maxpat"]
	var q: float = held.get("quality", 1.0)
	var mult := price_mult()
	var price: float = o["price"] * mult * q
	if has_up("upi"):
		price *= 1.1
	var tip := 0.0
	if q >= 1.0:
		tip = o["price"] * mult * float(D.CUSTOMERS[c["type"]]["tip"]) * frac
		if held.get("cup", "") == "kulhad":
			tip *= 1.25
		if day_event == "festival":
			tip *= 2.0
	var total := int(round(price + tip))
	money += total
	stats["earned"] += total
	stats["tips"] += int(round(tip))
	stats["served"] += 1
	total_served += 1
	var label := "+Rs %d" % total
	if tip >= 3.0:
		label += "  (tip!)"
	if q < 1.0:
		label += "  'too strong...'"
	_float(Vector2(c["x"], FEET_Y - 240), label, Color(0.55, 1.0, 0.5))
	var gain := (0.02 + 0.04 * frac) * (1.3 if has_up("signboard") else 1.0)
	if q < 1.0:
		gain = -0.03
	rating = clampf(rating + gain, 0.0, 5.0)
	c["cup"] = held.get("cup", "")
	c["item"] = held["kind"]
	c["chai_col"] = _chai_color(held.get("flags", []))
	held = {}
	# Move to bench if available, otherwise drink at the counter.
	var seat := -1
	for i in bench_taken.size():
		if not bench_taken[i]:
			seat = i
			break
	if seat >= 0:
		_free_slot(c)
		bench_taken[seat] = true
		c["seat"] = seat
		c["state"] = "to_bench"
		c["tx"] = seat_x(seat)
	else:
		c["state"] = "drink"
		c["timer"] = DRINK_TIME


# =====================================================================
#  PLAYER ACTIONS
# =====================================================================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ESCAPE:
			_on_escape()
			return
		if paused or not day_running:
			return
		if k >= KEY_1 and k <= KEY_7:
			var idx := k - KEY_1
			if idx < D.INGREDIENTS.size():
				add_ingredient(D.INGREDIENTS[idx]["id"])
		elif k == KEY_TAB:
			_toggle_cup()
		elif k == KEY_Q:
			_select_stove(0)
		elif k == KEY_W:
			_select_stove(1)
		elif k == KEY_E:
			_select_stove(2)
	elif event is InputEventMouseButton and event.pressed:
		if paused or not day_running:
			return
		var p := get_global_mouse_position()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.shift_pressed:
				_discard_held()
			else:
				_click_world(p)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_discard_held()


func _click_world(p: Vector2) -> void:
	for i in range(customers.size() - 1, -1, -1):
		var c: Dictionary = customers[i]
		if c["state"] == "wait" and Rect2(c["x"] - 42, FEET_Y - 222, 84, 222).has_point(p):
			if held.is_empty():
				var o = D.ORDERS[c["order"]]
				_toast("%s wants %s (%s)" % [D.CUSTOMERS[c["type"]]["name"], o["name"], o["recipe"]])
			else:
				_serve(c)
			return
	for i in stove_count():
		var sx: float = STOVE_X[i]
		if Rect2(sx - 62, 296, 124, 146).has_point(p):
			_click_stove(i)
			return
	if SINK_RECT.grow(12).has_point(p):
		_wash_click()
		return
	if has_up("kulhad") and KULHAD_RECT.grow(6).has_point(p):
		cup_mode = "kulhad"
		_toast("Serving in kulhad cups")
		return
	if RACK_RECT.has_point(p):
		cup_mode = "glass"
		_toast("Serving in glasses")
		return
	for k in SNACK_RECTS:
		if has_up(SNACK_UNLOCK[k]) and SNACK_RECTS[k].grow(6).has_point(p):
			_take_snack(k)
			return


func _select_stove(i: int) -> void:
	if i < stove_count():
		selected_stove = i


func _click_stove(i: int) -> void:
	var s: Dictionary = stoves[i]
	selected_stove = i
	match s["state"]:
		"ready", "over":
			_pour(i)
		"burnt":
			_reset_stove(i)
			_toast("Threw away the burnt chai. Don't let it overboil!")


func _pour(i: int) -> void:
	var s: Dictionary = stoves[i]
	if not held.is_empty():
		_toast("Hands full! Serve it, or right-click to throw it away.")
		return
	var cup := ""
	if cup_mode == "kulhad" and has_up("kulhad") and int(stock["kulhad"]) > 0:
		cup = "kulhad"
		stock["kulhad"] -= 1
	elif clean_cups > 0:
		cup = "glass"
		clean_cups -= 1
	else:
		_toast("No clean glasses! Click the sink to wash dirty ones.")
		return
	held = {"kind": "chai", "flags": s["flags"].duplicate(), "quality": 1.0 if s["state"] == "ready" else 0.6, "cup": cup}
	s["servings"] -= 1
	if s["servings"] <= 0:
		_reset_stove(i)


func _take_snack(k: String) -> void:
	if not held.is_empty():
		_toast("Hands full! Serve it, or right-click to throw it away.")
		return
	var sk: String = D.ORDERS[k]["stock"]
	if int(stock[sk]) <= 0:
		_toast("Out of %s! Buy more in the Market." % D.ORDERS[k]["name"])
		return
	stock[sk] -= 1
	held = {"kind": "snack", "item": k}


func _discard_held() -> void:
	if held.is_empty():
		return
	if held.get("cup", "") == "glass":
		dirty_cups += 1
	stats["wasted"] += 1
	held = {}


func _wash_click() -> void:
	if dirty_cups <= 0:
		_toast("No dirty glasses. Sparkling clean!")
		return
	wash_progress += 1
	if wash_progress >= scrubs_needed():
		wash_progress = 0
		_wash_one()


func _wash_one() -> void:
	if dirty_cups <= 0:
		return
	dirty_cups -= 1
	clean_cups += 1
	_float(Vector2(SINK_RECT.get_center().x - 40, SINK_RECT.position.y - 40), "Clean!", Color(0.6, 0.9, 1.0))


func _toggle_cup() -> void:
	if not has_up("kulhad"):
		return
	cup_mode = "kulhad" if cup_mode == "glass" else "glass"
	_toast("Serving in %s" % ("kulhad cups" if cup_mode == "kulhad" else "glasses"))


func _stove_accepts(s: Dictionary, id: String) -> bool:
	if id in ["water", "milk", "tea"]:
		return s["state"] in ["empty", "filling"] and not s[id]
	return s["state"] in ["empty", "filling", "boiling"] and not s["flags"].has(id)


func add_ingredient(id: String) -> void:
	if not day_running or paused:
		return
	if id != "water" and int(stock.get(id, 0)) <= 0:
		_toast("Out of %s! Buy more in the Market (M)." % _ing_name(id))
		return
	var si := -1
	if selected_stove < stoves.size() and _stove_accepts(stoves[selected_stove], id):
		si = selected_stove
	else:
		for i in stoves.size():
			if _stove_accepts(stoves[i], id):
				si = i
				break
	if si < 0:
		_toast("No kettle can take %s right now." % _ing_name(id))
		return
	selected_stove = si
	var s: Dictionary = stoves[si]
	if id != "water":
		stock[id] -= 1
	if id in ["water", "milk", "tea"]:
		s[id] = true
		s["state"] = "filling"
		if s["water"] and s["milk"] and s["tea"]:
			s["state"] = "boiling"
			s["t"] = 0.0
	else:
		s["flags"].append(id)


func _ing_name(id: String) -> String:
	for ing in D.INGREDIENTS:
		if ing["id"] == id:
			return ing["name"]
	return id


func _float(p: Vector2, text: String, col: Color) -> void:
	floaters.append({"p": p, "text": text, "col": col, "t": 0.0})


func _toast(text: String, secs := 2.5) -> void:
	toast_lbl.text = text
	toast_time = secs


# =====================================================================
#  DAY CYCLE + SAVE
# =====================================================================

func _start_day() -> void:
	minutes = OPEN_MIN
	customers.clear()
	for i in slot_taken.size():
		slot_taken[i] = false
	for i in bench_taken.size():
		bench_taken[i] = false
	_sync_stoves()
	_sync_slots()
	_reset_stats()
	weather = _pick_weather()
	day_event = _pick_event()
	inspector_state = 0
	inspector_min = rng.randf_range(9.0, 17.0) * 60.0 if day_event == "inspector" else -1.0
	rain.clear()
	steam.clear()
	spawn_timer = 3.0
	day_running = true
	_hide_modals()
	paused = false
	var msg := "Day %d  -  %s" % [day, weather]
	if day_event != "none":
		msg += "  -  " + EVENT_NAMES[day_event]
	_toast(msg, 3.5)


func _pick_weather() -> String:
	if day == 1:
		return "Sunny"
	var r := rng.randf()
	if r < 0.35:
		return "Sunny"
	elif r < 0.55:
		return "Cloudy"
	elif r < 0.75:
		return "Rainy"
	elif r < 0.88:
		return "Foggy"
	return "Heatwave"


func _pick_event() -> String:
	if day <= 2:
		return "none"
	var r := rng.randf()
	if r < 0.5:
		return "none"
	elif r < 0.7:
		return "inspector"
	elif r < 0.85:
		return "cricket"
	return "festival"


func _end_day() -> void:
	day_running = false
	var wage := 0
	match up_level("helper"):
		1:
			wage = 80
		2:
			wage = 150
	money -= wage
	stats["wages"] = wage
	for i in stoves.size():
		if stoves[i]["state"] in ["ready", "over"]:
			stats["wasted"] += int(stoves[i]["servings"])
		_reset_stove(i)
	_discard_held()
	var finished_day := day
	day += 1
	_save()
	_build_summary(finished_day)
	_show_modal(summary_ov)


func _save() -> void:
	var data := {"money": money, "day": day, "rating": rating, "expansion": expansion,
		"upgrades": upgrades, "stock": stock, "clean_cups": clean_cups, "dirty_cups": dirty_cups,
		"total_served": total_served}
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
	_new_game_state()
	money = int(data.get("money", money))
	day = int(data.get("day", day))
	rating = float(data.get("rating", rating))
	expansion = int(data.get("expansion", expansion))
	var up: Dictionary = data.get("upgrades", {})
	for k in up:
		upgrades[k] = int(up[k])
	var st: Dictionary = data.get("stock", {})
	for k in st:
		stock[k] = int(st[k])
	clean_cups = int(data.get("clean_cups", clean_cups))
	dirty_cups = int(data.get("dirty_cups", dirty_cups))
	total_served = int(data.get("total_served", 0))
	_sync_stoves()
	_sync_slots()
	return true


# =====================================================================
#  SHOP LOGIC
# =====================================================================

func _upg_data(id: String) -> Dictionary:
	for u in D.UPGRADES:
		if u["id"] == id:
			return u
	return {}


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
	_sync_stoves()
	_sync_slots()
	_toast("Bought %s!" % u["name"])
	_open_upgrades()


func _buy_expansion() -> void:
	if expansion + 1 >= D.EXPANSIONS.size():
		return
	var n: Dictionary = D.EXPANSIONS[expansion + 1]
	if money < int(n["cost"]):
		return
	money -= int(n["cost"])
	stats["spent"] += int(n["cost"])
	expansion += 1
	_sync_slots()
	if expansion == D.EXPANSIONS.size() - 1:
		_toast("You built a %s! From thela to cafe - a true Chai Empire!" % n["name"], 5.0)
	else:
		_toast("Welcome to your new %s!" % n["name"], 3.5)
	_open_upgrades()


func _buy_stock(id: String, qty: int, cost: int) -> void:
	if money < cost:
		return
	money -= cost
	stats["spent"] += cost
	stock[id] = int(stock.get(id, 0)) + qty
	_open_market()


# =====================================================================
#  UI
# =====================================================================

func _make_styles() -> void:
	sb_bubble = StyleBoxFlat.new()
	sb_bubble.bg_color = Color(1, 0.98, 0.94)
	sb_bubble.set_corner_radius_all(10)
	sb_bubble.border_color = Color(0.3, 0.2, 0.12)
	sb_bubble.set_border_width_all(2)
	sb_tag = StyleBoxFlat.new()
	sb_tag.bg_color = Color(0.08, 0.05, 0.03, 0.78)
	sb_tag.set_corner_radius_all(6)


func _sb(bg: Color, radius := 8, border := Color(0, 0, 0, 0), bw := 0, margin := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = margin + 4
	s.content_margin_right = margin + 4
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	return s


func _label(text: String, size := 16, col := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, cb: Callable, size := 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	return b


func _noop() -> void:
	pass


func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var th := Theme.new()
	th.default_font_size = 16
	th.set_stylebox("normal", "Button", _sb(Color(0.30, 0.18, 0.10), 8, Color(0.62, 0.42, 0.22), 1, 5))
	th.set_stylebox("hover", "Button", _sb(Color(0.42, 0.26, 0.14), 8, Color(0.95, 0.70, 0.35), 1, 5))
	th.set_stylebox("pressed", "Button", _sb(Color(0.55, 0.34, 0.16), 8, Color(1, 0.8, 0.4), 1, 5))
	th.set_stylebox("disabled", "Button", _sb(Color(0.20, 0.15, 0.12), 8, Color(0.35, 0.28, 0.22), 1, 5))
	th.set_color("font_color", "Button", CREAM)
	th.set_color("font_hover_color", "Button", Color(1, 1, 0.9))
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.45))
	th.set_stylebox("panel", "PanelContainer", _sb(Color(0.13, 0.09, 0.06, 0.96), 16, Color(0.85, 0.6, 0.3), 2, 22))
	th.set_color("font_color", "Label", CREAM)

	root = Control.new()
	root.theme = th
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ---- top bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.07, 0.05, 0.9), 0, Color(0, 0, 0, 0), 0, 6))
	root.add_child(top)
	top.anchor_left = 0
	top.anchor_right = 1
	top.anchor_top = 0
	top.anchor_bottom = 0
	top.offset_left = 0
	top.offset_right = 0
	top.offset_top = 0
	top.offset_bottom = 44
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	top.add_child(hb)
	lbl_money = _label("", 20, GOLD)
	lbl_day = _label("", 18)
	lbl_time = _label("", 18)
	lbl_weather = _label("", 16, Color(0.75, 0.9, 1.0))
	lbl_rating = _label("", 16, Color(1, 0.85, 0.5))
	for l in [lbl_money, lbl_day, lbl_time, lbl_weather, lbl_rating]:
		hb.add_child(l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	lbl_cups = _label("", 15)
	hb.add_child(lbl_cups)
	hb.add_child(_button("Market (M)", _open_market, 15))
	hb.add_child(_button("Upgrades (U)", _open_upgrades, 15))
	hb.add_child(_button("?", _open_help, 15))
	hb.add_child(_button("II", _open_pause, 15))

	# ---- bottom bar
	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.07, 0.05, 0.92), 0, Color(0, 0, 0, 0), 0, 6))
	root.add_child(bot)
	bot.anchor_left = 0
	bot.anchor_right = 1
	bot.anchor_top = 1
	bot.anchor_bottom = 1
	bot.offset_left = 0
	bot.offset_right = 0
	bot.offset_top = -58
	bot.offset_bottom = 0
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	bot.add_child(bh)
	bh.add_child(_label("Add to kettle:", 15, GOLD))
	for i in D.INGREDIENTS.size():
		var ing = D.INGREDIENTS[i]
		var b := _button(ing["name"], add_ingredient.bind(ing["id"]), 15)
		b.tooltip_text = "Key %d" % (i + 1)
		ing_buttons[ing["id"]] = b
		bh.add_child(b)
	cup_btn = _button("Cup: Glass", _toggle_cup, 15)
	bh.add_child(cup_btn)
	lbl_hint = _label("", 14, Color(0.9, 0.85, 0.75))
	lbl_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_hint.clip_text = true
	bh.add_child(lbl_hint)

	# ---- toast
	toast_lbl = _label("", 18, Color(1, 0.95, 0.8))
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_constant_override("outline_size", 6)
	toast_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	root.add_child(toast_lbl)
	toast_lbl.anchor_left = 0
	toast_lbl.anchor_right = 1
	toast_lbl.offset_top = 56
	toast_lbl.offset_bottom = 86
	toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# ---- modals
	var m := _make_modal(560)
	start_ov = m[0]
	start_vb = m[1]
	m = _make_modal(560)
	market_ov = m[0]
	market_vb = m[1]
	m = _make_modal(820)
	upg_ov = m[0]
	upg_vb = m[1]
	m = _make_modal(520)
	summary_ov = m[0]
	summary_vb = m[1]
	m = _make_modal(360)
	pause_ov = m[0]
	pause_vb = m[1]
	m = _make_modal(700)
	help_ov = m[0]
	help_vb = m[1]


func _make_modal(min_w: int) -> Array:
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.55)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(ov)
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
	_hide_modals()
	ov.visible = true
	paused = true


func _hide_modals() -> void:
	for m in modals:
		m.visible = false


func _any_modal() -> bool:
	for m in modals:
		if m.visible:
			return true
	return false


func _close_shop() -> void:
	_hide_modals()
	if day_running:
		paused = false
	else:
		_show_modal(summary_ov)


func _on_escape() -> void:
	if market_ov.visible or upg_ov.visible or help_ov.visible:
		_close_shop()
	elif pause_ov.visible:
		_resume()
	elif day_running and not _any_modal():
		_open_pause()


func _resume() -> void:
	_hide_modals()
	paused = not day_running


func _update_hud() -> void:
	lbl_money.text = "Rs %d" % money
	lbl_day.text = "Day %d" % day
	lbl_time.text = _time_str()
	var w := weather
	if day_event != "none":
		w += "  |  " + EVENT_NAMES[day_event]
	lbl_weather.text = w
	lbl_rating.text = "Reputation %.1f / 5" % rating
	lbl_cups.text = "Glasses: %d clean, %d dirty" % [clean_cups, dirty_cups]
	for id in ing_buttons:
		var b: Button = ing_buttons[id]
		if id == "water":
			b.text = "Water"
		else:
			b.text = "%s (%d)" % [_ing_name(id), int(stock.get(id, 0))]
			b.disabled = int(stock.get(id, 0)) <= 0
		if id == "masala":
			b.visible = has_up("masala_dabba")
	cup_btn.visible = has_up("kulhad")
	cup_btn.text = "Cup: Glass" if cup_mode == "glass" else "Cup: Kulhad (%d)" % int(stock["kulhad"])
	if not held.is_empty():
		if held["kind"] == "chai":
			lbl_hint.text = "Holding %s in a %s - click a customer. Right-click to throw." % [_chai_name_for(held["flags"]), held["cup"]]
		else:
			lbl_hint.text = "Holding %s - click a customer. Right-click to throw." % D.ORDERS[held["item"]]["name"]
	else:
		lbl_hint.text = "Kettle %d selected  |  Right-click: throw  |  Esc: pause" % (selected_stove + 1)


func _time_str() -> String:
	var m := int(minutes)
	var h := (m / 60) % 24
	var mm := m % 60
	var ap := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, ap]


# ---------------- panels ----------------

func _show_start() -> void:
	_clear(start_vb)
	var t := _label("CHAI WALA SIMULATOR", 38, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_vb.add_child(t)
	var s := _label("From a humble thela to a Chai Empire", 18, Color(0.9, 0.8, 0.65))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_vb.add_child(s)
	start_vb.add_child(HSeparator.new())
	if FileAccess.file_exists(SAVE_PATH):
		start_vb.add_child(_button("Continue", _on_continue, 20))
	start_vb.add_child(_button("New Game", _on_new_game, 20))
	start_vb.add_child(_button("How to Play", _open_help, 18))
	start_vb.add_child(_button("Quit", get_tree().quit, 18))
	_show_modal(start_ov)


func _on_continue() -> void:
	if _load():
		_start_day()
	else:
		_on_new_game()


func _on_new_game() -> void:
	_new_game_state()
	_open_help()


func _open_help() -> void:
	_clear(help_vb)
	help_vb.add_child(_label("How to run your chai stall", 26, GOLD))
	var lines := [
		"1. BREW: Select a kettle (click it, or Q/W/E), then add Water + Milk + Tea Patti (keys 1-3). It starts boiling.",
		"2. FLAVOUR: Add Sugar / Adrak / Elaichi / Masala to match orders. 'No Sugar' means add nothing extra.",
		"3. POUR: When the kettle says READY, click it to pour into a clean glass. Don't let it overboil - burnt chai is wasted!",
		"4. SERVE: Click the customer whose order matches what you hold. Faster service = bigger tips.",
		"5. WASH: Customers leave dirty glasses. Click the sink to scrub them clean. No clean glasses = no sales!",
		"6. GROW: Buy ingredients in the Market, spend profits on Upgrades and expand from Thela to Chai Cafe.",
		"Recipes: Cutting = Sugar | Adrak = Sugar + Adrak | Elaichi = Sugar + Elaichi | Masala = Sugar + Masala",
		"Right-click throws away what you hold. Tab switches glass / kulhad. Esc pauses.",
	]
	for line in lines:
		var l := _label(line, 15)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 650
		help_vb.add_child(l)
	if not day_running:
		help_vb.add_child(_button("Open the stall!", _start_day, 20))
	else:
		help_vb.add_child(_button("Back to work", _close_shop, 18))
	_show_modal(help_ov)


func _open_pause() -> void:
	if not day_running:
		return
	_clear(pause_vb)
	var t := _label("Paused", 28, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_vb.add_child(t)
	pause_vb.add_child(_button("Resume", _resume, 18))
	pause_vb.add_child(_button("How to Play", _open_help, 18))
	pause_vb.add_child(_button("Quit Game", get_tree().quit, 18))
	pause_vb.add_child(_label("Progress saves automatically at the end of each day.", 13, Color(0.8, 0.75, 0.65)))
	_show_modal(pause_ov)


func _open_market() -> void:
	if not day_running and not summary_ov.visible and not market_ov.visible:
		return
	_clear(market_vb)
	market_vb.add_child(_label("Raju's Kirana Store", 26, GOLD))
	market_vb.add_child(_label("Money: Rs %d" % money, 18))
	market_vb.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	for item in D.MARKET:
		if item.has("req") and not has_up(item["req"]):
			continue
		var id: String = item["id"]
		var qty: int = item["qty"]
		var cost: int = item["cost"]
		var nl := _label(item["name"], 16)
		nl.custom_minimum_size.x = 180
		grid.add_child(nl)
		grid.add_child(_label("Have %d" % int(stock.get(id, 0)), 15, Color(0.85, 0.8, 0.7)))
		var b1 := _button("+%d  Rs %d" % [qty, cost], _buy_stock.bind(id, qty, cost), 15)
		b1.disabled = money < cost
		grid.add_child(b1)
		var bulk_cost := int(cost * 3.5)
		var b2 := _button("+%d  Rs %d" % [qty * 4, bulk_cost], _buy_stock.bind(id, qty * 4, bulk_cost), 15)
		b2.disabled = money < bulk_cost
		b2.tooltip_text = "Bulk deal: 4 packs for the price of 3.5"
		grid.add_child(b2)
	market_vb.add_child(grid)
	market_vb.add_child(_label("Each batch uses 1 milk + 1 tea patti (+1 of each flavour).", 13, Color(0.8, 0.75, 0.65)))
	market_vb.add_child(_button("Close", _close_shop, 18))
	_show_modal(market_ov)


func _open_upgrades() -> void:
	if not day_running and not summary_ov.visible and not upg_ov.visible:
		return
	var prev_scroll := 0
	if upg_scroll and is_instance_valid(upg_scroll):
		prev_scroll = upg_scroll.scroll_vertical
	_clear(upg_vb)
	upg_vb.add_child(_label("Upgrades & Expansion", 26, GOLD))
	upg_vb.add_child(_label("Money: Rs %d" % money, 18))
	var e := exp_data()
	var eb := HBoxContainer.new()
	var ev := VBoxContainer.new()
	ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev.add_child(_label("Your stall: %s" % e["name"], 19, GOLD))
	eb.add_child(ev)
	if expansion + 1 < D.EXPANSIONS.size():
		var n: Dictionary = D.EXPANSIONS[expansion + 1]
		ev.add_child(_label("Next: %s - %s" % [n["name"], n["desc"]], 14))
		var b := _button("Expand  Rs %d" % int(n["cost"]), _buy_expansion, 16)
		b.disabled = money < int(n["cost"])
		b.custom_minimum_size.x = 180
		eb.add_child(b)
	else:
		ev.add_child(_label("Max expansion reached - you run a Chai Empire!", 14))
	upg_vb.add_child(eb)
	upg_vb.add_child(HSeparator.new())
	upg_scroll = ScrollContainer.new()
	upg_scroll.custom_minimum_size = Vector2(770, 380)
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
		var title: String = u["name"]
		if maxl > 1:
			title += "   (Lv %d/%d)" % [lvl, maxl]
		elif lvl > 0:
			title += "   (Owned)"
		info.add_child(_label(title, 17, GOLD if lvl > 0 else CREAM))
		var dl := _label(u["desc"], 13, Color(0.85, 0.8, 0.7))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 540
		info.add_child(dl)
		row.add_child(info)
		var b: Button
		var req_exp := int(u.get("req_exp", 0))
		if lvl >= maxl:
			b = _button("MAX", _noop, 15)
			b.disabled = true
		elif req_exp > expansion:
			b = _button("Needs " + D.EXPANSIONS[req_exp]["name"], _noop, 14)
			b.disabled = true
		elif u.has("req") and not has_up(u["req"]):
			b = _button("Needs " + _upg_data(u["req"])["name"], _noop, 14)
			b.disabled = true
		else:
			var cost: int = u["costs"][lvl]
			b = _button("Buy  Rs %d" % cost, _buy_upgrade.bind(id), 15)
			b.disabled = money < cost
		b.custom_minimum_size.x = 180
		row.add_child(b)
		list.add_child(row)
	upg_vb.add_child(upg_scroll)
	upg_vb.add_child(_button("Close", _close_shop, 18))
	_show_modal(upg_ov)
	_restore_scroll.call_deferred(prev_scroll)


func _restore_scroll(v: int) -> void:
	if upg_scroll and is_instance_valid(upg_scroll):
		upg_scroll.scroll_vertical = v


func _build_summary(d: int) -> void:
	_clear(summary_vb)
	var t := _label("Day %d complete!" % d, 30, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_vb.add_child(t)
	summary_vb.add_child(HSeparator.new())
	var rows := [
		["Customers served", str(stats["served"])],
		["Angry walk-outs", str(stats["angry"])],
		["Missed (stall full)", str(stats["missed"])],
		["Cups wasted", str(stats["wasted"])],
		["Earnings", "Rs %d" % stats["earned"]],
		["  of which tips", "Rs %d" % stats["tips"]],
		["Spent on stock & upgrades", "Rs %d" % stats["spent"]],
		["Chotu's wage", "Rs %d" % stats["wages"]],
		["Inspector fines", "Rs %d" % stats["fines"]],
		["Reputation", "%.1f  (%+.1f)" % [rating, rating - float(stats["rating_start"])]],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	for r in rows:
		var a := _label(r[0], 16, Color(0.9, 0.85, 0.75))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(a)
		var b := _label(r[1], 16)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(b)
	summary_vb.add_child(grid)
	summary_vb.add_child(HSeparator.new())
	var mlabel := _label("Money: Rs %d" % money, 22, GOLD)
	mlabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_vb.add_child(mlabel)
	var low := []
	for k in ["milk", "tea", "sugar"]:
		if int(stock[k]) < 3:
			low.append(_ing_name(k))
	if not low.is_empty():
		summary_vb.add_child(_label("Running low on: " + ", ".join(low), 15, Color(1, 0.6, 0.5)))
	if dirty_cups > 0:
		summary_vb.add_child(_label("%d dirty glasses still in the sink." % dirty_cups, 15, Color(1, 0.75, 0.5)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(_button("Market", _open_market, 17))
	hb.add_child(_button("Upgrades", _open_upgrades, 17))
	hb.add_child(_button("Start Day %d" % day, _start_day, 18))
	summary_vb.add_child(hb)


# =====================================================================
#  AUTOTEST BOT - plays a day automatically and saves screenshots
# =====================================================================

func _at_begin() -> void:
	_new_game_state()
	money = 99999
	for id in ["extra_cups", "biscuit_jar", "kulhad", "masala_dabba", "radio", "upi"]:
		upgrades[id] = 1
	clean_cups = cups_total()
	for k in stock:
		stock[k] = 40
	day = 3
	_start_day()


func _autotest_step(delta: float) -> void:
	if not day_running:
		if summary_ov.visible and at_shot < 99:
			at_shot = 99
			_at_screenshot("summary")
			_at_quit.call_deferred()
		return
	if at_marks.size() > 0 and minutes >= at_marks[0]:
		at_marks.pop_front()
		_at_screenshot("exp%d_%d" % [expansion, int(minutes)])
		if expansion < 3:
			expansion += 1
			for id in ["second_stove", "bench", "helper", "samosa_stand", "fan"]:
				upgrades[id] = 1
			if expansion >= 2:
				upgrades["third_stove"] = 1
				upgrades["bun_maska"] = 1
			_sync_stoves()
			_sync_slots()
	at_tick += delta
	if at_tick < 0.25:
		return
	at_tick = 0.0
	var waiting := []
	for c in customers:
		if c["state"] == "wait":
			waiting.append(c)
	for i in stoves.size():
		if stoves[i]["state"] == "burnt":
			_click_stove(i)
	# serve what we hold
	if not held.is_empty():
		for c in waiting:
			var o = D.ORDERS[c["order"]]
			if held["kind"] == "chai" and o["kind"] == "chai" and _flags_match(held["flags"], o["flags"]):
				_serve(c)
				return
			if held["kind"] == "snack" and held["item"] == c["order"]:
				_serve(c)
				return
		_discard_held()
		return
	if dirty_cups > 0 and up_level("helper") == 0:
		_wash_click()
	# pick something up for a waiting customer
	for c in waiting:
		var o = D.ORDERS[c["order"]]
		if o["kind"] == "snack":
			_take_snack(c["order"])
			return
		for i in stoves.size():
			var s: Dictionary = stoves[i]
			if s["state"] in ["ready", "over"] and _flags_match(s["flags"], o["flags"]):
				_pour(i)
				return
	# start a batch for an unmet order
	for c in waiting:
		var o = D.ORDERS[c["order"]]
		if o["kind"] != "chai":
			continue
		var covered := false
		for s in stoves:
			if s["state"] != "empty" and _flags_match(s["flags"], o["flags"]):
				covered = true
		if covered:
			continue
		for i in stoves.size():
			if stoves[i]["state"] == "empty":
				selected_stove = i
				for ing in ["water", "milk", "tea"] + o["flags"]:
					add_ingredient(ing)
				return


func _at_screenshot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("user://shot_%s.png" % tag)
	img.save_png(path)
	print("AUTOTEST screenshot: ", path, "  money=", money, " served=", stats["served"], " angry=", stats["angry"])


func _at_quit() -> void:
	await get_tree().create_timer(1.0).timeout
	print("AUTOTEST done. stats=", stats)
	get_tree().quit()


# =====================================================================
#  DRAWING
# =====================================================================

func _gen_city() -> void:
	var x := -20.0
	while x < W + 20:
		var w := rng.randf_range(70, 150)
		var h := rng.randf_range(110, 290)
		var r := Rect2(x, 470 - h, w, h)
		var col := Color(0.55, 0.5, 0.48).lerp(Color(0.75, 0.62, 0.5), rng.randf())
		var wins := []
		var wy := r.position.y + 14
		while wy < 455:
			var wx := r.position.x + 10
			while wx < r.end.x - 18:
				wins.append({"r": Rect2(wx, wy, 12, 16), "lit": rng.randf() < 0.45})
				wx += 24
			wy += 30
		buildings.append({"r": r, "c": col, "wins": wins})
		x += w + rng.randf_range(-10, 8)
	for i in 60:
		stars.append(Vector2(rng.randf_range(0, W), rng.randf_range(50, 300)))


func _night() -> float:
	var h := minutes / 60.0
	if h < 6.5:
		return clampf((6.5 - h) / 1.0, 0.0, 1.0)
	if h > 18.0:
		return clampf((h - 18.0) / 2.0, 0.0, 1.0)
	return 0.0


func _sky_colors() -> Array:
	var keys := [
		[300.0, Color(0.05, 0.07, 0.16), Color(0.12, 0.14, 0.28)],
		[390.0, Color(0.30, 0.38, 0.70), Color(0.98, 0.68, 0.45)],
		[540.0, Color(0.35, 0.62, 0.90), Color(0.75, 0.88, 0.96)],
		[990.0, Color(0.35, 0.62, 0.90), Color(0.75, 0.88, 0.96)],
		[1110.0, Color(0.30, 0.22, 0.50), Color(0.98, 0.55, 0.35)],
		[1230.0, Color(0.05, 0.07, 0.16), Color(0.14, 0.15, 0.30)],
	]
	var top: Color = keys[0][1]
	var bot: Color = keys[0][2]
	if minutes >= keys[keys.size() - 1][0]:
		top = keys[keys.size() - 1][1]
		bot = keys[keys.size() - 1][2]
	else:
		for i in keys.size() - 1:
			var a = keys[i]
			var b = keys[i + 1]
			if minutes >= a[0] and minutes < b[0]:
				var f: float = (minutes - a[0]) / (b[0] - a[0])
				top = (a[1] as Color).lerp(b[1], f)
				bot = (a[2] as Color).lerp(b[2], f)
	if weather in ["Rainy", "Cloudy", "Foggy"]:
		var g := Color(0.45, 0.48, 0.52)
		var amt := 0.55 if weather == "Rainy" else 0.35
		top = top.lerp(g * Color(top.v + 0.3, top.v + 0.3, top.v + 0.3), amt)
		bot = bot.lerp(g * Color(bot.v + 0.3, bot.v + 0.3, bot.v + 0.3), amt)
	elif weather == "Heatwave":
		bot = bot.lerp(Color(1.0, 0.75, 0.4), 0.35)
	return [top, bot]


func _txt(p: Vector2, t: String, size: int, col: Color, center := false) -> void:
	if center:
		p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _txt_outline(p: Vector2, t: String, size: int, col: Color, center := true) -> void:
	if center:
		p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, col.a * 0.85))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, c, d]), col)


func _draw() -> void:
	_draw_sky()
	_draw_city()
	_draw_road()
	_draw_stall_back()
	_draw_menu_board()
	_draw_counter_top()
	for i in stove_count():
		_draw_stove(i)
	_draw_rack()
	_draw_snacks()
	_draw_steam()
	_draw_counter_front()
	_draw_bench()
	_draw_sink_area()
	_draw_customers()
	_draw_inspector()
	_draw_weather_fx()
	_draw_night()
	_draw_floaters()
	_draw_held()


func _draw_sky() -> void:
	var sc := _sky_colors()
	var top: Color = sc[0]
	var bot: Color = sc[1]
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, 480), Vector2(0, 480)]),
		PackedColorArray([top, top, bot, bot]))
	var n := _night()
	if n > 0.0:
		for s in stars:
			draw_circle(s, 1.3, Color(1, 1, 0.9, n * (0.5 + 0.5 * sin(anim_t * 2.0 + s.x))))
	var h := minutes / 60.0
	if weather != "Rainy":
		if h > 5.8 and h < 18.8:
			var f := (h - 5.8) / 13.0
			var p := Vector2(lerpf(80, W - 80, f), 300 - sin(f * PI) * 230)
			var sun_col := Color(1.0, 0.85, 0.4) if h > 8 and h < 17 else Color(1.0, 0.55, 0.3)
			draw_circle(p, 46, Color(sun_col, 0.18))
			draw_circle(p, 30, sun_col)
		elif n > 0.3:
			var mp := Vector2(1050, 110)
			draw_circle(mp, 26, Color(0.95, 0.95, 0.85, n))
			draw_circle(mp + Vector2(10, -6), 22, Color(top, n))
	if weather in ["Cloudy", "Rainy"]:
		var cc := Color(0.75, 0.78, 0.82, 0.85) if weather == "Cloudy" else Color(0.45, 0.48, 0.52, 0.9)
		for i in 6:
			var cx := fmod(i * 260.0 + anim_t * 8.0, W + 300) - 150
			var cy := 90.0 + (i % 3) * 35
			_ellipse(Vector2(cx, cy), 90, 28, cc)
			_ellipse(Vector2(cx + 45, cy - 18), 55, 26, cc)
			_ellipse(Vector2(cx - 40, cy - 10), 45, 22, cc)


func _draw_city() -> void:
	var n := _night()
	for b in buildings:
		var r: Rect2 = b["r"]
		var col: Color = (b["c"] as Color).darkened(0.25 + 0.45 * n)
		draw_rect(r, col)
		draw_rect(Rect2(r.position.x - 3, r.position.y - 6, r.size.x + 6, 6), col.darkened(0.2))
		for w in b["wins"]:
			var wc := Color(0.25, 0.3, 0.38).darkened(0.3 * n)
			if w["lit"] and n > 0.2:
				wc = Color(1.0, 0.85, 0.45, 0.4 + 0.6 * n)
			draw_rect(w["r"], wc)
	# neem tree on the left
	draw_rect(Rect2(14, 300, 18, 180), Color(0.35, 0.22, 0.14).darkened(0.4 * n))
	for p in [Vector2(23, 280), Vector2(-10, 300), Vector2(60, 300), Vector2(25, 245)]:
		draw_circle(p, 46, Color(0.22, 0.48, 0.24).darkened(0.45 * n))


func _draw_road() -> void:
	var n := _night()
	draw_rect(Rect2(0, 468, W, 72), Color(0.24, 0.24, 0.26).darkened(0.4 * n))
	for i in 14:
		draw_rect(Rect2(i * 100 + 20, 502, 50, 4), Color(0.9, 0.9, 0.8, 0.6 - 0.3 * n))
	for v in vehicles:
		_draw_auto(v["x"], 528, v["dir"], v["col"])
	# footpath (foreground)
	draw_rect(Rect2(0, 540, W, H - 540), Color(0.62, 0.58, 0.52).darkened(0.35 * n))
	draw_rect(Rect2(0, 540, W, 8), Color(0.75, 0.72, 0.66).darkened(0.35 * n))
	for i in 17:
		draw_line(Vector2(i * 80, 548), Vector2(i * 80 - 40, H), Color(0, 0, 0, 0.08), 2)


func _draw_auto(x: float, y: float, d: int, col: Color) -> void:
	var s := float(d)
	_quad(Vector2(x - 40 * s, y - 8), Vector2(x + 40 * s, y - 8), Vector2(x + 34 * s, y - 40), Vector2(x - 30 * s, y - 40), col)
	draw_rect(Rect2(x - 32, y - 52, 64, 14), Color(0.1, 0.1, 0.1))
	_quad(Vector2(x + 34 * s, y - 40), Vector2(x + 44 * s, y - 10), Vector2(x + 40 * s, y - 8), Vector2(x + 30 * s, y - 38), Color(0.6, 0.8, 0.9, 0.7))
	draw_circle(Vector2(x - 24 * s, y - 4), 8, Color(0.08, 0.08, 0.08))
	draw_circle(Vector2(x + 28 * s, y - 4), 8, Color(0.08, 0.08, 0.08))


func _draw_stall_back() -> void:
	var n := _night()
	var dk := 0.35 * n
	match expansion:
		0:
			# umbrella canopy
			draw_line(Vector2(80, 160), Vector2(80, 440), Color(0.4, 0.26, 0.15).darkened(dk), 6)
			draw_line(Vector2(980, 160), Vector2(980, 440), Color(0.4, 0.26, 0.15).darkened(dk), 6)
			for k in 12:
				var x0 := 40.0 + k * 82.0
				var col := Color(0.88, 0.22, 0.2) if k % 2 == 0 else Color(1.0, 0.82, 0.25)
				_quad(Vector2(x0, 175), Vector2(x0 + 82, 175), Vector2(530 + (x0 + 82 - 530) * 0.6, 110), Vector2(530 + (x0 - 530) * 0.6, 110), col.darkened(dk))
			for k in 24:
				draw_circle(Vector2(57 + k * 41, 176), 20, Color(0.88, 0.22, 0.2).darkened(dk) if k % 2 == 0 else Color(1.0, 0.82, 0.25).darkened(dk))
			draw_line(Vector2(530, 110), Vector2(530, 92), Color(0.3, 0.2, 0.1), 4)
		1:
			draw_rect(Rect2(60, 165, 940, 270), Color(0.18, 0.42, 0.62).darkened(dk))
			for k in 9:
				draw_line(Vector2(60 + k * 117, 165), Vector2(60 + k * 117, 435), Color(0, 0, 0, 0.12), 3)
			draw_line(Vector2(50, 130), Vector2(50, 440), Color(0.35, 0.25, 0.18).darkened(dk), 8)
			draw_line(Vector2(1010, 130), Vector2(1010, 440), Color(0.35, 0.25, 0.18).darkened(dk), 8)
			_quad(Vector2(20, 168), Vector2(1040, 168), Vector2(1010, 112), Vector2(50, 112), Color(0.55, 0.6, 0.65).darkened(dk))
			for k in 40:
				draw_line(Vector2(50 + k * 24.5, 112), Vector2(22 + k * 25.5, 168), Color(0.4, 0.45, 0.5).darkened(dk), 2)
			# hanging chips packets
			draw_line(Vector2(70, 180), Vector2(990, 180), Color(0.2, 0.2, 0.2), 1)
			var pcols := [Color(0.95, 0.3, 0.2), Color(0.2, 0.6, 0.95), Color(0.98, 0.8, 0.2), Color(0.3, 0.8, 0.4)]
			for k in 30:
				var px := 80.0 + k * 31.0
				draw_rect(Rect2(px, 182 + sin(anim_t * 1.5 + k) * 1.5, 22, 30), (pcols[k % 4] as Color).darkened(dk))
			# posters
			draw_rect(Rect2(90, 230, 60, 80), Color(0.95, 0.85, 0.3).darkened(dk))
			draw_rect(Rect2(96, 236, 48, 40), Color(0.8, 0.3, 0.3).darkened(dk))
			draw_rect(Rect2(620, 225, 70, 90), Color(0.3, 0.75, 0.6).darkened(dk))
			_txt(Vector2(628, 300), "CHAI", 18, Color(1, 1, 0.9).darkened(dk))
			_board(Vector2(530, 128), "CHAI TAPRI", Color(0.95, 0.75, 0.2), Color(0.5, 0.1, 0.1), 24, dk)
		2:
			draw_rect(Rect2(60, 170, 940, 266), Color(0.94, 0.80, 0.46).darkened(dk))
			draw_rect(Rect2(60, 170, 940, 18), Color(0.55, 0.58, 0.6).darkened(dk))
			for k in 4:
				draw_line(Vector2(60, 172 + k * 4), Vector2(1000, 172 + k * 4), Color(0.4, 0.42, 0.45).darkened(dk), 1)
			for sy in [240.0, 300.0]:
				draw_rect(Rect2(90, sy, 400, 6), Color(0.5, 0.32, 0.18).darkened(dk))
				for k in 8:
					var jc := Color(0.85, 0.5, 0.2) if k % 2 == 0 else Color(0.9, 0.85, 0.3)
					draw_rect(Rect2(100 + k * 48, sy - 34, 30, 34), Color(0.8, 0.9, 0.95, 0.6).darkened(dk))
					draw_rect(Rect2(102 + k * 48, sy - 22, 26, 22), jc.darkened(dk))
					draw_rect(Rect2(100 + k * 48, sy - 38, 30, 6), Color(0.8, 0.2, 0.2).darkened(dk))
			_bricks(Rect2(20, 92, 40, 466), dk)
			_bricks(Rect2(1000, 92, 40, 466), dk)
			_bricks(Rect2(20, 92, 1020, 78), dk)
			_board(Vector2(530, 132), "CHAI WALA  -  SINCE TODAY", Color(1, 0.95, 0.85), Color(0.75, 0.15, 0.12), 26, dk)
		3:
			for ty in range(170, 436, 22):
				for tx in range(60, 1000, 44):
					var off := 22 if (ty / 22) % 2 == 0 else 0
					var c := Color(0.82, 0.9, 0.88) if ((tx + off) / 44) % 2 == 0 else Color(0.72, 0.84, 0.82)
					draw_rect(Rect2(tx + off - 22, ty, 43, 21), c.darkened(dk))
			draw_rect(Rect2(20, 92, 40, 466), Color(0.28, 0.17, 0.1))
			draw_rect(Rect2(1000, 92, 40, 466), Color(0.28, 0.17, 0.1))
			draw_rect(Rect2(20, 92, 1020, 78), Color(0.2, 0.12, 0.08))
			var glow := 0.75 + 0.25 * sin(anim_t * 3.0)
			_txt_outline(Vector2(530, 145), "CHAI  CAFE", 40, Color(1.0, 0.55, 0.2, glow))
			for lx in [200.0, 530.0, 860.0]:
				draw_line(Vector2(lx, 170), Vector2(lx, 215), Color(0.15, 0.15, 0.15), 2)
				_quad(Vector2(lx - 18, 230), Vector2(lx + 18, 230), Vector2(lx + 8, 212), Vector2(lx - 8, 212), Color(0.2, 0.35, 0.3))
				draw_circle(Vector2(lx, 232), 30, Color(1, 0.85, 0.5, 0.12 + 0.2 * n))
				draw_circle(Vector2(lx, 232), 6, Color(1, 0.9, 0.6))
			for px in [75.0, 975.0]:
				_quad(Vector2(px - 14, 436), Vector2(px + 14, 436), Vector2(px + 18, 405), Vector2(px - 18, 405), Color(0.7, 0.35, 0.2))
				for k in 5:
					draw_circle(Vector2(px + (k - 2) * 8, 395 - abs(k - 2) * -6 - 20), 13, Color(0.2, 0.55, 0.25))
	# hanging bulb (all levels)
	if expansion < 3:
		draw_line(Vector2(530, 110 if expansion == 0 else 170), Vector2(530, 205), Color(0.1, 0.1, 0.1), 2)
		draw_circle(Vector2(530, 210), 8, Color(1, 0.92, 0.6) if n > 0.1 else Color(0.9, 0.9, 0.85))


func _board(c: Vector2, text: String, bg: Color, fg: Color, size: int, dk: float) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 40
	draw_rect(Rect2(c.x - w / 2, c.y - size, w, size * 1.6), bg.darkened(dk))
	draw_rect(Rect2(c.x - w / 2, c.y - size, w, size * 1.6), fg.darkened(dk), false, 3)
	_txt(Vector2(c.x, c.y + size * 0.35), text, size, fg.darkened(dk), true)


func _bricks(r: Rect2, dk: float) -> void:
	draw_rect(r, Color(0.66, 0.3, 0.2).darkened(dk))
	var row := 0
	var y := r.position.y
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.85, 0.75, 0.65, 0.5).darkened(dk), 1)
		var x := r.position.x + (0.0 if row % 2 == 0 else 10.0)
		while x < r.end.x:
			draw_line(Vector2(x, y), Vector2(x, minf(y + 12, r.end.y)), Color(0.85, 0.75, 0.65, 0.5).darkened(dk), 1)
			x += 20
		y += 12
		row += 1


func _draw_menu_board() -> void:
	var r := Rect2(712, 192, 288, 140)
	if expansion == 0:
		r = Rect2(700, 196, 270, 136)
		draw_line(Vector2(r.position.x + 30, 176), Vector2(r.position.x + 30, r.position.y), Color(0.2, 0.2, 0.2), 1)
		draw_line(Vector2(r.end.x - 30, 176), Vector2(r.end.x - 30, r.position.y), Color(0.2, 0.2, 0.2), 1)
	draw_rect(r, Color(0.45, 0.28, 0.15))
	draw_rect(r.grow(-5), Color(0.13, 0.18, 0.15))
	_txt(Vector2(r.get_center().x, r.position.y + 22), "MENU", 16, Color(1, 0.9, 0.5), true)
	var y := r.position.y + 42
	var shown := 0
	for k in ["cutting", "adrak", "elaichi", "phika", "masala", "biscuit", "samosa", "bun_maska"]:
		if k == "elaichi" and day < 2:
			continue
		if k == "phika" and day < 3:
			continue
		if k == "masala" and not has_up("masala_dabba"):
			continue
		if SNACK_UNLOCK.has(k) and not has_up(SNACK_UNLOCK[k]):
			continue
		if shown >= 6:
			break
		var o = D.ORDERS[k]
		var price := int(round(o["price"] * price_mult()))
		_txt(Vector2(r.position.x + 14, y), "%s  Rs %d" % [o["short"], price], 13, Color(0.95, 0.95, 0.9))
		if o["kind"] == "chai":
			_txt(Vector2(r.position.x + 150, y), o["recipe"], 12, Color(0.7, 0.85, 0.75))
		y += 16
		shown += 1


func _draw_counter_top() -> void:
	var cols := [Color(0.62, 0.42, 0.24), Color(0.55, 0.38, 0.22), Color(0.78, 0.8, 0.82), Color(0.4, 0.24, 0.14)]
	draw_rect(Rect2(36, 430, 988, 14), (cols[expansion] as Color).darkened(0.25 * _night()))


func _draw_stove(i: int) -> void:
	var x: float = STOVE_X[i]
	var s: Dictionary = stoves[i]
	var state: String = s["state"]
	draw_rect(Rect2(x - 50, 414, 100, 18), Color(0.2, 0.2, 0.22))
	draw_rect(Rect2(x - 46, 418, 8, 12), Color(0.5, 0.1, 0.1))
	if state in ["boiling", "ready", "over"]:
		for k in 7:
			var fx := x - 30 + k * 10
			var fh := 10.0 + 6.0 * sin(anim_t * 20.0 + k * 1.7)
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 5, 414), Vector2(fx + 5, 414), Vector2(fx, 414 - fh)]), Color(0.3, 0.55, 1.0, 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 2, 414), Vector2(fx + 2, 414), Vector2(fx, 414 - fh * 0.5)]), Color(1, 0.8, 0.3, 0.9))
	# pot
	var steel := Color(0.72, 0.74, 0.78)
	if state == "burnt":
		steel = Color(0.35, 0.33, 0.32)
	_quad(Vector2(x - 38, 352), Vector2(x + 38, 352), Vector2(x + 34, 408), Vector2(x - 34, 408), steel)
	draw_rect(Rect2(x - 26, 356, 8, 48), Color(1, 1, 1, 0.25))
	draw_rect(Rect2(x - 42, 346, 84, 8), steel.lightened(0.2))
	draw_line(Vector2(x + 42, 360), Vector2(x + 70, 352), Color(0.25, 0.2, 0.18), 5)
	# contents
	var liquid := Color(0, 0, 0, 0)
	if state == "burnt":
		liquid = Color(0.15, 0.1, 0.07)
	elif s["tea"] and (s["milk"] or s["water"]):
		liquid = _chai_color(s["flags"])
	elif s["milk"]:
		liquid = Color(0.96, 0.96, 0.93)
	elif s["water"]:
		liquid = Color(0.55, 0.72, 0.92)
	elif s["tea"]:
		liquid = Color(0.3, 0.18, 0.1)
	if liquid.a > 0:
		_ellipse(Vector2(x, 350), 36, 4, liquid)
		if state in ["boiling", "ready", "over"]:
			for k in 3:
				draw_circle(Vector2(x - 20 + k * 20, 349 + sin(anim_t * 8 + k) * 1.5), 3, liquid.lightened(0.2))
	# selection
	if i == selected_stove:
		draw_rect(Rect2(x - 60, 296, 120, 144), Color(1, 0.85, 0.3, 0.8), false, 2)
	# status tag
	var tag := ""
	var col := CREAM
	var bar := -1.0
	var bar_col := Color.WHITE
	match state:
		"empty":
			tag = "Kettle %d: empty" % (i + 1)
		"filling":
			var need := []
			if not s["water"]:
				need.append("Water")
			if not s["milk"]:
				need.append("Milk")
			if not s["tea"]:
				need.append("Tea")
			tag = "Need: " + ", ".join(need)
		"boiling":
			tag = "Boiling..."
			bar = s["t"]
			bar_col = Color(1, 0.6, 0.2)
		"ready":
			tag = "READY  x%d" % s["servings"]
			col = Color(0.55, 1, 0.5)
			bar = 1.0 - s["t"]
			bar_col = Color(0.4, 0.9, 0.4)
		"over":
			tag = "OVERBOILING! x%d" % s["servings"]
			col = Color(1, 0.5, 0.35)
			bar = 1.0 - s["t"]
			bar_col = Color(1, 0.3, 0.2)
		"burnt":
			tag = "BURNT - click"
			col = Color(1, 0.4, 0.3)
	var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14
	draw_style_box(sb_tag, Rect2(x - tw / 2, 298, tw, 20))
	_txt(Vector2(x, 313), tag, 13, col, true)
	if bar >= 0.0:
		draw_rect(Rect2(x - 40, 321, 80, 5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(x - 40, 321, 80 * clampf(bar, 0, 1), 5), bar_col)
	var fl: Array = s["flags"]
	if not fl.is_empty():
		var names := []
		for f in fl:
			names.append(_ing_name(f))
		_txt_outline(Vector2(x, 342), "+" + " +".join(names), 11, Color(1, 0.95, 0.75))


func _draw_glass(p: Vector2, s: float, liquid: Color, dirty := false) -> void:
	var tw := 9.0 * s
	var bw := 6.5 * s
	var h := 24.0 * s
	_quad(Vector2(p.x - bw, p.y), Vector2(p.x + bw, p.y), Vector2(p.x + tw, p.y - h), Vector2(p.x - tw, p.y - h), Color(0.85, 0.95, 1.0, 0.35))
	if liquid.a > 0:
		var lh := h * 0.75
		var lw := bw + (tw - bw) * 0.75
		_quad(Vector2(p.x - bw, p.y), Vector2(p.x + bw, p.y), Vector2(p.x + lw, p.y - lh), Vector2(p.x - lw, p.y - lh), liquid)
	if dirty:
		_quad(Vector2(p.x - bw, p.y), Vector2(p.x + bw, p.y), Vector2(p.x + bw + 1, p.y - h * 0.3), Vector2(p.x - bw - 1, p.y - h * 0.3), Color(0.5, 0.35, 0.2, 0.6))
	draw_polyline(PackedVector2Array([Vector2(p.x - tw, p.y - h), Vector2(p.x - bw, p.y), Vector2(p.x + bw, p.y), Vector2(p.x + tw, p.y - h)]), Color(0.9, 0.97, 1.0, 0.9), 1.5)


func _draw_kulhad(p: Vector2, s: float, liquid: Color) -> void:
	var tw := 10.0 * s
	var bw := 7.0 * s
	var h := 20.0 * s
	_quad(Vector2(p.x - bw, p.y), Vector2(p.x + bw, p.y), Vector2(p.x + tw, p.y - h), Vector2(p.x - tw, p.y - h), Color(0.66, 0.34, 0.18))
	draw_rect(Rect2(p.x - tw, p.y - h, tw * 2, 3 * s), Color(0.55, 0.27, 0.14))
	if liquid.a > 0:
		_ellipse(Vector2(p.x, p.y - h + 1), tw - 1, 2.5 * s, liquid)


func _draw_rack() -> void:
	var r := RACK_RECT
	var hi := cup_mode == "glass"
	_txt_outline(Vector2(r.get_center().x, r.position.y - 4), "Glasses %d" % clean_cups, 13, GOLD if hi else CREAM)
	draw_rect(r, Color(0.55, 0.57, 0.6), false, 2)
	var total := cups_total()
	var rows := int(ceil(total / 6.0))
	for k in total:
		var row := k / 6
		var colm := k % 6
		var p := Vector2(r.position.x + 14 + colm * 22.5, r.end.y - 6 - row * 33)
		if k < clean_cups:
			_draw_glass(p, 1.0, Color(0, 0, 0, 0))
		else:
			draw_rect(Rect2(p.x - 7, p.y - 2, 14, 2), Color(1, 1, 1, 0.2))
	for k in rows + 1:
		draw_line(Vector2(r.position.x, r.end.y - 4 - k * 33), Vector2(r.end.x, r.end.y - 4 - k * 33), Color(0.55, 0.57, 0.6), 2)
	if has_up("kulhad"):
		var kr := KULHAD_RECT
		var cnt := int(stock["kulhad"])
		for k in mini(cnt, 6):
			_draw_kulhad(Vector2(kr.get_center().x, kr.end.y - k * 9), 1.3, Color(0, 0, 0, 0))
		_txt_outline(Vector2(kr.get_center().x, kr.position.y - 4), "Kulhad %d" % cnt, 13, GOLD if cup_mode == "kulhad" else CREAM)


func _draw_snacks() -> void:
	if has_up("biscuit_jar"):
		var r: Rect2 = SNACK_RECTS["biscuit"]
		var cnt := int(stock["biscuit"])
		draw_rect(r, Color(0.8, 0.92, 1.0, 0.35))
		draw_rect(Rect2(r.position.x - 3, r.position.y - 8, r.size.x + 6, 10), Color(0.85, 0.2, 0.2))
		for k in mini(cnt, 10):
			draw_rect(Rect2(r.position.x + 6 + (k % 2) * 25, r.end.y - 12 - (k / 2) * 14, 22, 11), Color(0.95, 0.72, 0.3))
		_txt_outline(Vector2(r.get_center().x, r.position.y - 12), "Parle-G %d" % cnt, 12, CREAM)
	if has_up("samosa_stand"):
		var r: Rect2 = SNACK_RECTS["samosa"]
		var cnt := int(stock["samosa"])
		_ellipse(Vector2(r.get_center().x, r.end.y - 4), r.size.x / 2, 7, Color(0.8, 0.8, 0.82))
		for k in mini(cnt, 6):
			var sx := r.position.x + 14 + (k % 3) * 25
			var sy := r.end.y - 8 - (k / 3) * 16
			draw_colored_polygon(PackedVector2Array([Vector2(sx - 11, sy), Vector2(sx + 11, sy), Vector2(sx, sy - 18)]), Color(0.86, 0.6, 0.24))
		_txt_outline(Vector2(r.get_center().x, r.position.y - 4), "Samosa %d" % cnt, 12, CREAM)
	if has_up("bun_maska"):
		var r: Rect2 = SNACK_RECTS["bun_maska"]
		var cnt := int(stock["bun"])
		_ellipse(Vector2(r.get_center().x, r.end.y - 4), r.size.x / 2, 7, Color(0.9, 0.9, 0.92))
		for k in mini(cnt, 4):
			var bx := r.position.x + 20 + (k % 2) * 34
			var by := r.end.y - 14 - (k / 2) * 18
			_ellipse(Vector2(bx, by), 15, 10, Color(0.85, 0.6, 0.3))
			draw_rect(Rect2(bx - 13, by - 1, 26, 3), Color(1, 0.95, 0.6))
		_txt_outline(Vector2(r.get_center().x, r.position.y - 4), "Bun Maska %d" % cnt, 12, CREAM)


func _draw_steam() -> void:
	for st in steam:
		var t: float = st["t"]
		draw_circle(st["p"], 5.0 + t * 8.0, Color(1, 1, 1, 0.35 * (1.0 - t / 1.6)))


func _draw_counter_front() -> void:
	var n := _night()
	var dk := 0.3 * n
	var r := Rect2(40, 444, 980, 116)
	match expansion:
		0:
			draw_circle(Vector2(150, 585), 42, Color(0.25, 0.16, 0.1).darkened(dk))
			draw_circle(Vector2(150, 585), 30, Color(0.45, 0.3, 0.18).darkened(dk))
			draw_circle(Vector2(910, 585), 42, Color(0.25, 0.16, 0.1).darkened(dk))
			draw_circle(Vector2(910, 585), 30, Color(0.45, 0.3, 0.18).darkened(dk))
			draw_rect(r, Color(0.6, 0.4, 0.22).darkened(dk))
			for k in 5:
				draw_line(Vector2(40, 444 + k * 23), Vector2(1020, 444 + k * 23), Color(0.35, 0.22, 0.12).darkened(dk), 2)
			_txt(Vector2(530, 520), "GARAM CHAI", 34, Color(1, 0.85, 0.3).darkened(dk), true)
		1:
			draw_rect(r, Color(0.2, 0.46, 0.32).darkened(dk))
			draw_rect(Rect2(40, 444, 980, 10), Color(0.15, 0.35, 0.24).darkened(dk))
			_txt(Vector2(530, 520), "* SPECIAL CHAI *", 34, Color(1, 0.88, 0.35).darkened(dk), true)
		2:
			draw_rect(r, Color(0.78, 0.8, 0.83).darkened(dk))
			for k in 7:
				draw_rect(Rect2(50 + k * 139, 456, 129, 92), Color(0.7, 0.72, 0.76).darkened(dk), false, 2)
			draw_rect(Rect2(40, 444, 980, 10), Color(0.8, 0.15, 0.12).darkened(dk))
			_txt(Vector2(530, 520), "CHAI WALA", 36, Color(0.75, 0.12, 0.1).darkened(dk), true)
		3:
			draw_rect(r, Color(0.36, 0.2, 0.12).darkened(dk))
			draw_rect(Rect2(40, 444, 980, 6), Color(0.85, 0.65, 0.3))
			for k in 6:
				draw_rect(Rect2(60 + k * 160, 462, 140, 82), Color(0.3, 0.17, 0.1).darkened(dk), false, 3)
			_txt(Vector2(530, 520), "CHAI CAFE", 36, Color(0.95, 0.75, 0.4), true)


func _draw_bench() -> void:
	if bench_seats() == 0:
		return
	var wood := Color(0.55, 0.36, 0.2).darkened(0.3 * _night())
	var w := 140.0 if bench_seats() <= 3 else 240.0
	draw_rect(Rect2(30, SEAT_Y - 4, w, 10), wood)
	draw_rect(Rect2(38, SEAT_Y + 6, 8, FEET_Y - SEAT_Y - 6), wood.darkened(0.2))
	draw_rect(Rect2(30 + w - 16, SEAT_Y + 6, 8, FEET_Y - SEAT_Y - 6), wood.darkened(0.2))


func _draw_sink_area() -> void:
	var r := SINK_RECT
	# water drum
	draw_rect(Rect2(1198, 480, 64, 150), Color(0.2, 0.45, 0.8))
	draw_rect(Rect2(1194, 476, 72, 10), Color(0.15, 0.35, 0.65))
	draw_rect(Rect2(1194, 540, 72, 6), Color(0.15, 0.35, 0.65))
	draw_line(Vector2(1198, 600), Vector2(1186, 600), Color(0.6, 0.6, 0.6), 4)
	# chotu
	if has_up("helper"):
		var scrub := dirty_cups > 0
		var look := {"skin": Color(0.62, 0.43, 0.3), "hair": Color(0.1, 0.08, 0.07), "shirt": Color(0.95, 0.55, 0.2),
			"pants": Color(0.25, 0.25, 0.3), "acc": "kid", "cap": Color.WHITE}
		_draw_person(r.get_center().x + 30, 578, look, 0, anim_t, "scrub" if scrub else "", 0.78)
		_txt_outline(Vector2(r.get_center().x + 30, 452), "Chotu", 12, CREAM)
	# legs + tub
	draw_line(Vector2(r.position.x + 12, r.position.y + 40), Vector2(r.position.x + 12, FEET_Y), Color(0.4, 0.4, 0.42), 5)
	draw_line(Vector2(r.end.x - 12, r.position.y + 40), Vector2(r.end.x - 12, FEET_Y), Color(0.4, 0.4, 0.42), 5)
	_quad(Vector2(r.position.x, r.position.y + 14), Vector2(r.end.x, r.position.y + 14), Vector2(r.end.x - 10, r.position.y + 58), Vector2(r.position.x + 10, r.position.y + 58), Color(0.68, 0.7, 0.74))
	_ellipse(Vector2(r.get_center().x, r.position.y + 14), r.size.x / 2, 9, Color(0.5, 0.52, 0.56))
	_ellipse(Vector2(r.get_center().x, r.position.y + 16), r.size.x / 2 - 8, 6, Color(0.55, 0.7, 0.85))
	for k in mini(dirty_cups, 7):
		_draw_glass(Vector2(r.position.x + 22 + k * 17, r.position.y + 16 - (k % 2) * 4), 0.8, Color(0, 0, 0, 0), true)
	if wash_progress > 0:
		for k in 5:
			draw_circle(Vector2(r.position.x + 30 + k * 22, r.position.y + 8 + sin(anim_t * 6 + k) * 3), 5, Color(1, 1, 1, 0.7))
	var label := "Sink: %d dirty" % dirty_cups
	_txt_outline(Vector2(r.get_center().x, r.position.y - 24), label, 14, Color(1, 0.7, 0.5) if dirty_cups > 0 else CREAM)
	if dirty_cups > 0:
		_txt_outline(Vector2(r.get_center().x, r.position.y - 8), "click to scrub", 12, Color(0.85, 0.9, 1.0))
		if wash_progress > 0:
			draw_rect(Rect2(r.position.x + 25, r.position.y - 4, 100, 5), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(r.position.x + 25, r.position.y - 4, 100.0 * wash_progress / scrubs_needed(), 5), Color(0.5, 0.85, 1.0))


func _draw_customers() -> void:
	for pass_i in 2:
		for c in customers:
			var sitting: bool = c["seat"] >= 0 and c["state"] == "drink"
			if (pass_i == 0) != sitting:
				continue
			var mode := 0
			if c["state"] in ["in", "out", "to_bench"]:
				mode = 1
			if sitting:
				mode = 2
			var hold := ""
			if c["state"] == "drink":
				hold = "eat" if c.get("item", "") == "snack" else c["cup"]
			var look: Dictionary = c["look"]
			look["chai_col"] = c.get("chai_col", CHAI_COLOR)
			look["sad"] = c["state"] == "wait" and c["pat"] / c["maxpat"] < 0.3
			_draw_person(c["x"], FEET_Y, look, mode, c["t"], hold, 1.0)
			if c["state"] == "wait":
				_draw_bubble(c)


func _draw_bubble(c: Dictionary) -> void:
	var o: Dictionary = D.ORDERS[c["order"]]
	var x: float = c["x"]
	var r := Rect2(x - 50, FEET_Y - 224, 100, 46)
	draw_style_box(sb_bubble, r)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 7, r.end.y - 1), Vector2(x + 7, r.end.y - 1), Vector2(x, r.end.y + 9)]), Color(1, 0.98, 0.94))
	if o["kind"] == "chai":
		_draw_glass(Vector2(r.position.x + 16, r.position.y + 30), 0.8, o["color"] if c["order"] != "cutting" else CHAI_COLOR)
	else:
		draw_circle(Vector2(r.position.x + 16, r.position.y + 20), 8, o["color"])
	_txt(Vector2(r.position.x + 30, r.position.y + 24), o["short"], 14, DARK)
	var frac: float = c["pat"] / c["maxpat"]
	draw_rect(Rect2(r.position.x + 8, r.position.y + 33, 84, 6), Color(0.85, 0.82, 0.78))
	draw_rect(Rect2(r.position.x + 8, r.position.y + 33, 84 * frac, 6), Color(0.9, 0.25, 0.2).lerp(Color(0.3, 0.8, 0.3), frac))


func _draw_person(x: float, feet: float, look: Dictionary, mode: int, t: float, hold: String, s: float) -> void:
	var skin: Color = look["skin"]
	var hair: Color = look["hair"]
	var shirt: Color = look["shirt"]
	var pants: Color = look["pants"]
	var acc: String = look["acc"]
	var bob := 0.0
	var sw := 0.0
	if mode == 1:
		bob = absf(sin(t * 9.0)) * 3.0 * s
		sw = sin(t * 9.0) * 7.0 * s
	var hip := feet - 55.0 * s
	if mode == 2:
		hip = SEAT_Y
	hip -= bob
	# legs
	if acc == "saree":
		_quad(Vector2(x - 16 * s, hip - 4), Vector2(x + 16 * s, hip - 4), Vector2(x + 20 * s, feet), Vector2(x - 20 * s, feet), shirt)
		draw_line(Vector2(x - 19 * s, feet - 8 * s), Vector2(x + 19 * s, feet - 8 * s), GOLD, 3)
	elif acc == "old":
		_quad(Vector2(x - 14 * s, hip - 4), Vector2(x + 14 * s, hip - 4), Vector2(x + 13 * s, feet - 4), Vector2(x - 13 * s, feet - 4), pants)
		draw_rect(Rect2(x - 13 * s, feet - 5, 11 * s, 5), Color(0.4, 0.25, 0.15))
		draw_rect(Rect2(x + 2 * s, feet - 5, 11 * s, 5), Color(0.4, 0.25, 0.15))
	else:
		draw_line(Vector2(x - 7 * s, hip), Vector2(x - 7 * s + sw, feet), pants, 9 * s)
		draw_line(Vector2(x + 7 * s, hip), Vector2(x + 7 * s - sw, feet), pants, 9 * s)
		draw_rect(Rect2(x - 13 * s + sw, feet - 4, 11 * s, 5), Color(0.15, 0.1, 0.08))
		draw_rect(Rect2(x + 2 * s - sw, feet - 4, 11 * s, 5), Color(0.15, 0.1, 0.08))
	# torso
	var top := hip - 58.0 * s
	draw_rect(Rect2(x - 17 * s, top + 6 * s, 34 * s, 56 * s), shirt)
	draw_circle(Vector2(x - 11 * s, top + 10 * s), 7 * s, shirt)
	draw_circle(Vector2(x + 11 * s, top + 10 * s), 7 * s, shirt)
	if acc == "saree":
		draw_line(Vector2(x - 14 * s, top + 6 * s), Vector2(x + 15 * s, hip), shirt.lightened(0.35), 7 * s)
	elif acc == "old":
		draw_rect(Rect2(x - 17 * s, hip - 4, 34 * s, 16 * s), shirt)
	elif acc == "hat":
		draw_rect(Rect2(x - 6 * s, top + 8 * s, 12 * s, 50 * s), Color(0.2, 0.5, 0.75))
	# arms
	var arm_c := shirt.darkened(0.12)
	var ls := Vector2(x - 18 * s, top + 12 * s)
	var rs := Vector2(x + 18 * s, top + 12 * s)
	draw_line(ls, Vector2(x - 22 * s - sw * 0.5, top + 48 * s), arm_c, 7 * s)
	draw_circle(Vector2(x - 22 * s - sw * 0.5, top + 49 * s), 4 * s, skin)
	var rh := Vector2(x + 22 * s + sw * 0.5, top + 48 * s)
	if hold in ["glass", "kulhad", "eat"]:
		var sip := 0.5 + 0.5 * sin(t * 2.0)
		rh = Vector2(x + 16 * s, top + lerpf(30.0, 8.0, sip) * s)
	elif hold == "scrub":
		rh = Vector2(x + 10 * s + sin(t * 14.0) * 10 * s, top + 40 * s)
	elif hold == "clip":
		rh = Vector2(x + 14 * s, top + 30 * s)
	draw_line(rs, rh, arm_c, 7 * s)
	draw_circle(rh, 4 * s, skin)
	match hold:
		"glass":
			_draw_glass(rh + Vector2(4 * s, 8 * s), 0.8 * s, look.get("chai_col", CHAI_COLOR))
		"kulhad":
			_draw_kulhad(rh + Vector2(4 * s, 8 * s), 0.85 * s, look.get("chai_col", CHAI_COLOR))
		"eat":
			draw_circle(rh + Vector2(3 * s, -3 * s), 6 * s, Color(0.9, 0.65, 0.3))
		"clip":
			draw_rect(Rect2(rh.x - 2, rh.y - 18, 16 * s, 22 * s), Color(0.55, 0.35, 0.2))
			draw_rect(Rect2(rh.x, rh.y - 15, 12 * s, 17 * s), Color(0.98, 0.98, 0.95))
	# head
	var head := Vector2(x, top - 12 * s)
	draw_rect(Rect2(x - 4 * s, top - 2 * s, 8 * s, 10 * s), skin.darkened(0.08))
	if acc == "saree":
		draw_circle(head + Vector2(0, -13 * s), 8 * s, hair)
	draw_circle(head + Vector2(0, -3 * s), 16 * s, hair)
	draw_circle(head + Vector2(0, 2 * s), 14.5 * s, skin)
	var eye := Color(0.08, 0.06, 0.05)
	draw_circle(head + Vector2(-5 * s, 1 * s), 1.8 * s, eye)
	draw_circle(head + Vector2(5 * s, 1 * s), 1.8 * s, eye)
	if look.get("sad", false):
		draw_arc(head + Vector2(0, 12 * s), 4 * s, PI * 1.15, PI * 1.85, 8, Color(0.4, 0.12, 0.1), 1.5)
		draw_line(head + Vector2(-8 * s, -4 * s), head + Vector2(-3 * s, -2 * s), eye, 1.5)
		draw_line(head + Vector2(8 * s, -4 * s), head + Vector2(3 * s, -2 * s), eye, 1.5)
	else:
		draw_arc(head + Vector2(0, 5 * s), 4 * s, PI * 0.15, PI * 0.85, 8, Color(0.4, 0.12, 0.1), 1.5)
	match acc:
		"cap":
			var cc: Color = look.get("cap", Color(0.8, 0.2, 0.2))
			draw_rect(Rect2(head.x - 15 * s, head.y - 17 * s, 30 * s, 9 * s), cc)
			draw_rect(Rect2(head.x - 2 * s, head.y - 10 * s, 20 * s, 4 * s), cc.darkened(0.2))
		"glasses", "old":
			draw_arc(head + Vector2(-5 * s, 1 * s), 4.5 * s, 0, TAU, 12, eye, 1.5)
			draw_arc(head + Vector2(5 * s, 1 * s), 4.5 * s, 0, TAU, 12, eye, 1.5)
			draw_line(head + Vector2(-0.5 * s, 1 * s), head + Vector2(0.5 * s, 1 * s), eye, 1.5)
			if acc == "old":
				draw_rect(Rect2(head.x - 7 * s, head.y + 6 * s, 14 * s, 3 * s), Color(0.92, 0.92, 0.92))
		"mustache":
			draw_rect(Rect2(head.x - 6 * s, head.y + 5 * s, 12 * s, 3 * s), eye)
		"saree":
			draw_circle(head + Vector2(0, -5 * s), 1.8 * s, Color(0.85, 0.1, 0.1))
		"hat":
			_ellipse(head + Vector2(0, -12 * s), 24 * s, 5 * s, Color(0.9, 0.82, 0.6))
			draw_rect(Rect2(head.x - 12 * s, head.y - 24 * s, 24 * s, 12 * s), Color(0.9, 0.82, 0.6))
			draw_rect(Rect2(head.x - 12 * s, head.y - 16 * s, 24 * s, 3 * s), Color(0.5, 0.3, 0.2))
		"inspector":
			draw_arc(head + Vector2(-5 * s, 1 * s), 4.5 * s, 0, TAU, 12, eye, 1.5)
			draw_arc(head + Vector2(5 * s, 1 * s), 4.5 * s, 0, TAU, 12, eye, 1.5)
			draw_rect(Rect2(head.x - 6 * s, head.y + 6 * s, 12 * s, 3 * s), eye)


func _draw_inspector() -> void:
	if inspector_state != 1:
		return
	var look := {"skin": Color(0.7, 0.5, 0.36), "hair": Color(0.1, 0.08, 0.07), "shirt": Color(0.95, 0.95, 0.95),
		"pants": Color(0.25, 0.25, 0.3), "acc": "inspector", "cap": Color.WHITE}
	_draw_person(1000, FEET_Y, look, 0, anim_t, "clip", 1.0)
	_txt_outline(Vector2(1000, FEET_Y - 200), "FOOD INSPECTOR  %ds" % int(ceil(inspector_timer)), 14, Color(1, 0.5, 0.4))


func _draw_weather_fx() -> void:
	match weather:
		"Rainy":
			for r in rain:
				draw_line(r, r + Vector2(-5, 18), Color(0.75, 0.82, 0.95, 0.45), 1.5)
		"Foggy":
			draw_rect(Rect2(0, 0, W, H), Color(0.85, 0.88, 0.9, 0.18))
		"Heatwave":
			draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.6, 0.2, 0.06))


func _draw_night() -> void:
	var n := _night()
	if n <= 0.0:
		return
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.03, 0.1, 0.38 * n))
	var lamps := [Vector2(530, 210)]
	if expansion == 3:
		lamps = [Vector2(200, 232), Vector2(530, 232), Vector2(860, 232)]
	for lp in lamps:
		for k in 5:
			draw_circle(lp, 60.0 + k * 55.0, Color(1.0, 0.8, 0.45, 0.035 * n))


func _draw_floaters() -> void:
	for f in floaters:
		var a := clampf(1.6 - f["t"], 0.0, 1.0)
		var col: Color = f["col"]
		_txt_outline(f["p"], f["text"], 17, Color(col, a))


func _draw_held() -> void:
	if held.is_empty() or paused:
		return
	var p := get_global_mouse_position() + Vector2(20, 30)
	if held["kind"] == "chai":
		var col := _chai_color(held["flags"])
		if held["cup"] == "kulhad":
			_draw_kulhad(p, 1.6, col)
		else:
			_draw_glass(p, 1.4, col)
	else:
		var o: Dictionary = D.ORDERS[held["item"]]
		draw_circle(p + Vector2(0, -10), 12, o["color"])
		_txt_outline(p + Vector2(0, 14), o["short"], 12, CREAM)
