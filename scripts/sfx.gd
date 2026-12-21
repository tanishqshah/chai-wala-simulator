extends Node
## Procedural sound effects + Ambient Indian Street Soundscape
## (rain patter loop, simmering kettle/kadhai hiss, vintage radio raga loop,
## occasional distant auto-rickshaw horn, plus Master/SFX/Ambience volume sliders).

const RATE := 22050
var muted := false
var master_vol := 0.85
var sfx_vol := 0.85
var amb_vol := 0.65

var streams := {}
var players: Array[AudioStreamPlayer] = []
var cursor := 0

# Looping ambient channels
var rain_player: AudioStreamPlayer
var boil_player: AudioStreamPlayer
var radio_player: AudioStreamPlayer
var street_horn_timer := 14.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

	# One-shot SFX
	streams["coin"] = _make_tone([880.0, 1320.0], 0.16, 0.35, "sine")
	streams["pour"] = _make_noise(0.32, 0.22, 950.0)
	streams["add"] = _make_tone([420.0, 560.0], 0.09, 0.28, "triangle")
	streams["scrub"] = _make_noise(0.14, 0.25, 1800.0)
	streams["clean"] = _make_tone([660.0, 990.0], 0.16, 0.25, "sine")
	streams["ready"] = _make_tone([523.25, 587.33, 659.25, 783.99], 0.34, 0.28, "sine")
	streams["unlock"] = _make_tone([261.63, 329.63, 392.00, 440.00, 523.25], 0.55, 0.34, "triangle")
	streams["error"] = _make_tone([220.0, 175.0], 0.18, 0.30, "saw")
	streams["click"] = _make_tone([600.0], 0.05, 0.18, "sine")
	streams["step"] = _make_noise(0.06, 0.10, 400.0)
	streams["sizzle"] = _make_noise(0.45, 0.24, 3400.0)
	streams["achieve"] = _make_tone([523.25, 659.25, 783.99, 1046.5], 0.55, 0.34, "sine")
	streams["horn"] = _make_double_horn()
	streams["bell"] = _make_tone([784.0, 1046.5], 0.42, 0.16, "sine")
	streams["gas"] = _make_noise(0.28, 0.20, 2200.0)

	# Looping Ambience
	rain_player = _make_loop_player(_make_loop_noise(2.2, 0.16, 1300.0))
	boil_player = _make_loop_player(_make_loop_noise(1.6, 0.14, 2400.0))
	radio_player = _make_loop_player(_make_raga_loop())
	apply_volumes()


func _make_loop_player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = stream.data.size() / 2
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -60.0
	add_child(p)
	return p


func apply_volumes() -> void:
	var sfx_db := -80.0 if (muted or master_vol * sfx_vol < 0.01) else linear_to_db(master_vol * sfx_vol * 0.48)
	for p in players:
		p.volume_db = sfx_db


func update_ambience(delta: float, active: bool, is_rainy: bool, is_boiling: bool, radio_on: bool) -> void:
	var target_scale := 0.0 if (muted or not active) else (master_vol * amb_vol)
	_fade_loop(rain_player, delta, 0.55 * target_scale if is_rainy else 0.0)
	_fade_loop(boil_player, delta, 0.42 * target_scale if is_boiling else 0.0)
	_fade_loop(radio_player, delta, 0.36 * target_scale if radio_on else 0.0)

	if active and not muted and target_scale > 0.05:
		street_horn_timer -= delta
		if street_horn_timer <= 0.0:
			street_horn_timer = rng.randf_range(16.0, 32.0)
			if rng.randf() < 0.7:
				play("horn", rng.randf_range(0.92, 1.12), 0.35)
			else:
				play("bell", rng.randf_range(0.95, 1.05), 0.35)


func _fade_loop(p: AudioStreamPlayer, delta: float, target_lin: float) -> void:
	if target_lin > 0.01:
		if not p.playing:
			p.play()
		var tdb := linear_to_db(target_lin)
		p.volume_db = lerpf(p.volume_db, tdb, clampf(delta * 3.0, 0.0, 1.0))
	else:
		if p.playing:
			p.volume_db = lerpf(p.volume_db, -60.0, clampf(delta * 4.0, 0.0, 1.0))
			if p.volume_db < -50.0:
				p.stop()


func play(id: String, pitch := 1.0, vol_mult := 1.0) -> void:
	if muted or not streams.has(id) or master_vol * sfx_vol < 0.01:
		return
	var p := players[cursor]
	cursor = (cursor + 1) % players.size()
	p.stream = streams[id]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(master_vol * sfx_vol * 0.48 * vol_mult)
	p.play()


func _make_tone(freqs: Array, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var fi := mini(int(t * freqs.size()), freqs.size() - 1)
		var f: float = freqs[fi]
		phase += TAU * f / float(RATE)
		var s := 0.0
		match wave:
			"sine": s = sin(phase)
			"triangle": s = absf(fmod(phase / PI, 2.0) - 1.0) * 2.0 - 1.0
			"saw": s = fmod(phase / PI, 2.0) - 1.0
		var env := minf(t * 25.0, 1.0) * pow(1.0 - t, 1.4)
		var v := int(clampf(s * amp * env, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func _make_double_horn() -> AudioStreamWAV:
	# Soft distant Indian auto-rickshaw "peep-peep!" horn
	var dur := 0.42
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var on := (t >= 0.02 and t <= 0.14) or (t >= 0.20 and t <= 0.36)
		var env := 1.0 if on else 0.0
		p1 += TAU * 440.0 / float(RATE)
		p2 += TAU * 554.37 / float(RATE)
		var s := (sin(p1) * 0.6 + sin(p2) * 0.4 + sin(p1 * 2.0) * 0.25) * 0.22 * env
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func _make_noise(dur: float, amp: float, cutoff: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = int(cutoff)
	var prev := 0.0
	var alpha := clampf(cutoff / float(RATE) * 2.5, 0.05, 0.95)
	for i in n:
		var t := float(i) / float(n)
		prev = prev + alpha * (r.randf_range(-1.0, 1.0) - prev)
		var env := sin(t * PI)
		var v := int(clampf(prev * amp * env, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func _make_loop_noise(dur: float, amp: float, cutoff: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = int(cutoff) + 77
	var prev := 0.0
	var alpha := clampf(cutoff / float(RATE) * 2.2, 0.04, 0.90)
	for i in n:
		prev = prev + alpha * (r.randf_range(-1.0, 1.0) - prev)
		# Smooth crossfade edges so loop clicks are zero
		var edge := 1.0
		if i < 600: edge = float(i) / 600.0
		elif i > n - 600: edge = float(n - i) / 600.0
		var v := int(clampf(prev * amp * edge, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func _make_raga_loop() -> AudioStreamWAV:
	# Gentle vintage radio plucked Raga Bhupali melody + soft tanpura drone
	var notes := [261.63, 293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66,
		329.63, 392.00, 523.25, 440.00, 392.00, 329.63, 293.66, 261.63]
	var note_dur := 0.42
	var dur := notes.size() * note_dur
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var dp := 0.0
	var dp2 := 0.0
	var mp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var ni := mini(int(t / note_dur), notes.size() - 1)
		var nt := fmod(t, note_dur) / note_dur
		var f: float = notes[ni]
		dp += TAU * 130.81 / float(RATE)
		dp2 += TAU * 196.00 / float(RATE)
		mp += TAU * f / float(RATE)
		var drone := (sin(dp) * 0.55 + sin(dp2) * 0.35) * 0.07
		var pluck_env := minf(nt * 18.0, 1.0) * pow(1.0 - nt, 1.9)
		var mel := (sin(mp) * 0.7 + sin(mp * 2.0) * 0.25) * 0.15 * pluck_env
		var v := int(clampf(drone + mel, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
