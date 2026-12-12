extends Node2D
## Gärtner & Metzger – Godot-Version des HTML-Prototyps.
## Alles (Spiellogik, Zeichnen, Oberfläche) steckt bewusst in diesem einen Skript,
## damit der Prototyp leicht zu lesen und zu ändern ist.

const T := 48
const C := 36
const R := 24
const W := C * T
const H := R * T
const FC := 13
const FR := 8
const FW := 8
const FH := 8
const SAVE_PATH := "user://gaertner-v1.json"

const CROPS := {
	"karotte": {"name": "Karotte", "seed": 1, "dur": 5.0, "unlock": 0, "info": "5 s · 3 €"},
	"kuerbis": {"name": "Kürbis", "seed": 4, "dur": 15.0, "unlock": 25, "info": "15 s · 14 €"},
	"ruebe": {"name": "Zuckerrübe", "seed": 3, "dur": 20.0, "unlock": 50, "info": "20 s · 2 Zucker"},
}
const ORDER := ["karotte", "kuerbis", "ruebe"]
const PRICE := {"karotte": 3, "kuerbis": 14, "zucker": 5, "fleisch": 20}
const MARKET := Rect2i(9, 10, 2, 2)
const SL := Rect2i(24, 7, 2, 2)
const GAR := Rect2i(24, 14, 2, 2)
const HOUSE := Rect2i(8, 4, 3, 3)
const START := Vector2(11.5 * 48, 9.5 * 48)
# Wege (in Feldern): x, y, Breite, Höhe
const PATHS := [Rect2(11.2, 6.0, 0.6, 11.8), Rect2(11.2, 17.2, 11.6, 0.6), Rect2(22.2, 7.7, 0.6, 10.1), Rect2(22.2, 7.7, 1.8, 0.6), Rect2(22.2, 14.7, 1.8, 0.6), Rect2(10.9, 10.7, 0.6, 0.6), Rect2(11.0, 7.2, 1.5, 0.6), Rect2(12.4, 7.2, 0.6, 0.6)]

const SHOP := [
	{"cat": "Maschinen", "id": "ernter", "name": "Erntemaschine", "desc": "Fährt herum und erntet reife Pflanzen. Pflanzen kann sie nicht.", "price": [80, 160, 320]},
	{"cat": "Maschinen", "id": "pflanzer", "name": "Pflanzmaschine", "desc": "Sät leere Beete mit deinem gewählten Samen.", "price": [200, 400], "req": "ernter", "reqTxt": "Erst Erntemaschine"},
	{"cat": "Helfer", "id": "helfer", "name": "Helfer-Gärtner", "desc": "Pflanzt und erntet für dich.", "price": [120, 200, 300, 450]},
	{"cat": "Helfer", "id": "feld", "name": "Mehr Beete", "desc": "8 neue Beete zum Bepflanzen.", "price": [30, 60, 100, 150, 220, 300, 400]},
	{"cat": "Gärtner-Werkzeug", "id": "stiefel", "name": "Gummistiefel", "desc": "Du läufst schneller.", "price": [30]},
	{"cat": "Gärtner-Werkzeug", "id": "kanne", "name": "Gießkanne", "desc": "Alles wächst 25 % schneller.", "price": [45]},
	{"cat": "Gärtner-Werkzeug", "id": "sichel", "name": "Große Sichel", "desc": "Du erntest 3 × 3 Beete auf einmal.", "price": [90]},
	{"cat": "Metzgerei", "id": "schlacht", "name": "Schlachtstätte", "desc": "Macht aus 4 Pflanzen (Tierfutter) 1 Fleisch.", "price": [60]},
	{"cat": "Metzger-Werkzeug", "id": "messer", "name": "Scharfes Messer", "desc": "Die Schlachtstätte arbeitet doppelt so schnell.", "price": [50], "req": "schlacht", "reqTxt": "Erst Schlachtstätte"},
	{"cat": "Metzger-Werkzeug", "id": "wolf", "name": "Fleischwolf", "desc": "2 Fleisch statt 1 pro Durchgang.", "price": [120], "req": "schlacht", "reqTxt": "Erst Schlachtstätte"},
]

const MHOME := [Vector2(24.5, 14.5), Vector2(25.5, 14.5), Vector2(24.5, 15.5), Vector2(25.5, 15.5), Vector2(23.5, 15.5)]
const HHOME := [Vector2(7.5, 7.5), Vector2(8.5, 7.5), Vector2(9.5, 7.5), Vector2(10.5, 7.5)]
const POND := Rect2i(3, 15, 4, 3)

# Farben
const ACC := Color("#ff7a1a")
const ACC2 := Color("#fff1e4")
const INK := Color("#1d2a1f")
const SOFT := Color("#5b6b5c")
const LINE := Color("#e2e8df")

var S := {}
var claims: Array = []
var P := {"pos": START, "dir": Vector2(0, 1), "face": 1, "target": null, "walk": 0.0, "inM": false}
var bots: Array = []
var floats: Array = []
var flowers: Array = []

var font_r: Font
var font_b: Font

# UI-Referenzen
var ui_res := {}
var ui_seeds := {}
var ui_shop := {}
var ui_hint: RichTextLabel
var ui_reset: Button
var reset_arm := 0
var refresh_acc := 0.0
var save_acc := 0.0


# ---------------------------------------------------------------- Zustand

func fresh() -> Dictionary:
	var plots := []
	for r in FH:
		for c in FW:
			plots.append({"c": FC + c, "r": FR + r, "crop": "", "t": 0.0, "dur": 0.0})
	return {"money": 10.0, "inv": {"karotte": 0, "kuerbis": 0, "zucker": 0, "fleisch": 0},
		"own": {}, "seeds": {"karotte": true}, "sel": "karotte", "plots": plots,
		"slQ": 0, "slT": 0.0, "harvested": 0, "sold": 0}


func load_game() -> void:
	S = fresh()
	if FileAccess.file_exists(SAVE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if d is Dictionary and d.has("plots") and d["plots"] is Array and d["plots"].size() == 64:
			for k in d:
				S[k] = d[k]
			# JSON kennt nur Kommazahlen: Ganzzahlen wiederherstellen
			for k in S["inv"]:
				S["inv"][k] = int(S["inv"][k])
			for k in S["own"]:
				S["own"][k] = int(S["own"][k])
			for j in S["plots"].size():
				var p: Dictionary = S["plots"][j]
				p["c"] = FC + j % FW
				p["r"] = FR + j / FW
				if p["crop"] == null:
					p["crop"] = ""
			for k in ["slQ", "harvested", "sold"]:
				S[k] = int(S[k])
			S["money"] = float(S["money"])
	claims.resize(64)
	claims.fill(null)


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(S))
		f.close()


func own(id: String) -> int:
	return int(S["own"].get(id, 0))


func fields() -> int:
	return 8 * (1 + own("feld"))


func plot_at(c: int, r: int) -> int:
	if c >= FC and c < FC + FW and r >= FR and r < FR + FH:
		return (r - FR) * FW + (c - FC)
	return -1


func ripe(i: int) -> bool:
	var p: Dictionary = S["plots"][i]
	return p["crop"] != "" and p["t"] >= p["dur"]


func plants_n() -> int:
	return S["inv"]["karotte"] + S["inv"]["kuerbis"]


func flt(pos: Vector2, txt: String, col := Color.WHITE) -> void:
	floats.append({"pos": pos, "txt": txt, "col": col, "life": 1.3, "node": null})


func plant(i: int, kind: String, quiet := false) -> bool:
	var cr: Dictionary = CROPS[kind]
	var p: Dictionary = S["plots"][i]
	if S["money"] < cr["seed"]:
		if not quiet:
			flt(Vector2((p["c"] + .5) * T, p["r"] * T), "Zu wenig Geld", Color("#ffd0c8"))
		return false
	S["money"] -= cr["seed"]
	p["crop"] = kind
	p["t"] = 0.0
	p["dur"] = cr["dur"] * (0.75 if own("kanne") else 1.0)
	fx_burst(Vector3(p["c"] + .5, .15, p["r"] + .5), Color("#6b4024"), 8, 1.2)
	return true


func harvest(i: int) -> void:
	var p: Dictionary = S["plots"][i]
	var k: String = p["crop"]
	var pos := Vector2((p["c"] + .5) * T, p["r"] * T)
	if k == "ruebe":
		S["inv"]["zucker"] += 2
		flt(pos, "+2 Zucker")
	else:
		S["inv"][k] += 1
		flt(pos, "+1 " + CROPS[k]["name"])
	p["crop"] = ""
	p["t"] = 0.0
	S["harvested"] += 1
	fx_burst(Vector3(p["c"] + .5, .3, p["r"] + .5), Color("#ff9a3a") if k == "karotte" else (Color("#f39c12") if k == "kuerbis" else Color("#e7a6c0")))
	fx_burst(Vector3(p["c"] + .5, .3, p["r"] + .5), Color("#5aae4a"), 8, 1.6)


func sell(quiet: bool) -> void:
	var inv: Dictionary = S["inv"]
	var tot: int = inv["karotte"] * PRICE["karotte"] + inv["kuerbis"] * PRICE["kuerbis"] + inv["zucker"] * PRICE["zucker"] + inv["fleisch"] * PRICE["fleisch"]
	var pos := Vector2(2 * T, MARKET.position.y * T)
	if tot == 0:
		if not quiet:
			flt(pos, "Nichts zu verkaufen", Color("#ffffee"))
		return
	S["money"] += tot
	S["sold"] += tot
	for k in inv:
		inv[k] = 0
	flt(pos, "+%d €" % tot, Color("#ffd36b"))
	fx_burst(Vector3(MARKET.position.x + 1, 1.0, MARKET.position.y + 1.3), Color("#ffd23a"), 24, 3.0)


func feed() -> void:
	var pos := Vector2((SL.position.x + 1) * T, SL.position.y * T)
	if not own("schlacht"):
		flt(pos, "Im Laden kaufen", Color("#ffffee"))
		return
	if S["slQ"] >= 5:
		flt(pos, "Schlachtstätte ist voll", Color("#ffffee"))
		return
	if plants_n() < 4:
		flt(pos, "Bring 4 Pflanzen", Color("#ffffee"))
		return
	for n in 4:
		if S["inv"]["karotte"] > 0:
			S["inv"]["karotte"] -= 1
		else:
			S["inv"]["kuerbis"] -= 1
	S["slQ"] += 1
	flt(pos, "-4 Pflanzen", Color("#ffffee"))


func act(c: int, r: int, tap: bool) -> void:
	var cell := Vector2i(c, r)
	if MARKET.has_point(cell):
		sell(tap)
		return
	if SL.has_point(cell):
		feed()
		return
	var i := plot_at(c, r)
	if i < 0:
		return
	var pos := Vector2((c + .5) * T, r * T)
	if i >= fields():
		flt(pos, "Mehr Beete im Laden", Color("#ffffee"))
		return
	var p: Dictionary = S["plots"][i]
	if p["crop"] == "":
		plant(i, S["sel"])
		return
	if not ripe(i):
		flt(pos, "wächst noch %d s" % ceili(p["dur"] - p["t"]), Color("#ffffee"))
		return
	if own("sichel"):
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var q := plot_at(c + dx, r + dy)
				if q >= 0 and q < fields() and ripe(q):
					harvest(q)
	else:
		harvest(i)


# ---------------------------------------------------------------- Helfer & Maschinen

func sync_bots() -> void:
	for type in ["ernter", "pflanzer", "helfer"]:
		while bots.filter(func(b): return b["type"] == type).size() < own(type):
			var is_h: bool = type == "helfer"
			var list: Array = HHOME if is_h else MHOME
			var i: int = bots.filter(func(b): return (b["type"] == "helfer") == is_h).size()
			var home: Vector2 = list[i % list.size()] * T
			bots.append({"type": type, "pos": home, "home": home, "tgt": -1, "work": 0.0, "face": 1, "dir": Vector2(0, 1), "walk": 0.0})


func valid(b: Dictionary, i: int) -> bool:
	if i >= fields():
		return false
	var p: Dictionary = S["plots"][i]
	var can_plant: bool = p["crop"] == "" and S["money"] >= CROPS[S["sel"]]["seed"]
	match b["type"]:
		"ernter":
			return ripe(i)
		"pflanzer":
			return can_plant
	return ripe(i) or can_plant


func find_target(b: Dictionary) -> int:
	var best := -1
	var bd := 1e9
	for i in fields():
		if claims[i] != null or not valid(b, i):
			continue
		var p: Dictionary = S["plots"][i]
		var d: float = b["pos"].distance_to(Vector2((p["c"] + .5) * T, (p["r"] + .5) * T)) + (0.0 if ripe(i) else T * 2.0)
		if d < bd:
			bd = d
			best = i
	return best


func move_to(o: Dictionary, target: Vector2, sp: float, dt: float) -> bool:
	var d: Vector2 = target - o["pos"]
	var dist := d.length()
	if dist <= sp * dt:
		o["pos"] = target
		return true
	o["pos"] += d / dist * sp * dt
	if absf(d.x) > 1:
		o["face"] = 1 if d.x > 0 else -1
	o["dir"] = d / dist
	o["walk"] += dt
	return false


# ---------------------------------------------------------------- Steuerung per Stick

var joystick: Joystick


## Bildschirm-Joystick: mit Finger oder Maus ziehen. value ist ein Vektor mit Länge 0..1.
class Joystick extends Control:
	var value := Vector2.ZERO
	var active := false
	const RAD := 70.0

	func _init() -> void:
		custom_minimum_size = Vector2(RAD * 2, RAD * 2)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			active = ev.pressed
			if active:
				_set_from(ev.position)
			else:
				value = Vector2.ZERO
			accept_event()
			queue_redraw()
		elif ev is InputEventMouseMotion and active:
			_set_from(ev.position)
			accept_event()

	func _set_from(p: Vector2) -> void:
		var v := (p - size / 2) / RAD
		value = v.limit_length(1.0)
		queue_redraw()

	func _draw() -> void:
		var c := size / 2
		draw_circle(c, RAD, Color(0.08, 0.22, 0.11, 0.45), true, -1, true)
		draw_circle(c, RAD - 2, Color(1, 1, 1, 0.55), false, 3, true)
		for a in 4:
			var d := Vector2.RIGHT.rotated(a * PI / 2)
			draw_colored_polygon(PackedVector2Array([c + d * (RAD - 10), c + d * (RAD - 22) + d.orthogonal() * 8, c + d * (RAD - 22) - d.orthogonal() * 8]), Color(1, 1, 1, 0.6))
		draw_circle(c + value * (RAD - 26), 30, Color(1, 1, 1, 0.92 if active else 0.75), true, -1, true)
		draw_circle(c + value * (RAD - 26), 30, Color("#ff7a1a"), false, 4, true)


func stick_vec() -> Vector2:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if v.length() < 0.2:
		v = Vector2.ZERO
	var dp := Vector2(
		float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)))
	if dp != Vector2.ZERO:
		v = dp.normalized()
	if joystick != null and joystick.value.length() > 0.15:
		v = joystick.value
	return v.limit_length(1.0)


func use_here() -> void:
	act(floori(P["pos"].x / T), floori(P["pos"].y / T), false)


func cycle_seed(d: int) -> void:
	var opts := ORDER.filter(func(k): return S["seeds"].get(k, false))
	var i := opts.find(S["sel"])
	S["sel"] = opts[(i + d + opts.size()) % opts.size()]
	refresh()


# ---------------------------------------------------------------- Ablauf

func _ready() -> void:
	font_r = _make_font(400)
	font_b = _make_font(600)
	load_game()
	sync_bots()
	build_world()
	_build_ui()
	refresh()


func _make_font(weight: int) -> Font:
	var base: FontFile = load("res://fonts/Fredoka.ttf")
	var fv := FontVariation.new()
	fv.base_font = base
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	return fv


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var from := cam.project_ray_origin(ev.position)
		var ray := cam.project_ray_normal(ev.position)
		if ray.y >= -0.01:
			return
		var hit := from + ray * (-from.y / ray.y)
		var c := floori(hit.x)
		var r := floori(hit.z)
		if c < 0 or r < 0 or c >= C or r >= R:
			return
		P["target"] = {"c": c, "r": r, "pos": Vector2((c + .5) * T, (r + .5) * T)}
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_A, JOY_BUTTON_X:
				use_here()
			JOY_BUTTON_LEFT_SHOULDER:
				cycle_seed(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				cycle_seed(1)
	elif ev is InputEventKey and ev.pressed:
		var k: int = ev.physical_keycode
		if k == KEY_SPACE or k == KEY_E:
			if not ev.echo:
				use_here()
			get_viewport().set_input_as_handled()
		elif k >= KEY_1 and k <= KEY_3:
			var s: String = ORDER[k - KEY_1]
			if S["seeds"].get(s, false):
				S["sel"] = s
				refresh()


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	update(dt)
	sync_world(dt)
	refresh_acc += dt
	save_acc += dt
	if refresh_acc > 0.15:
		refresh_acc = 0.0
		refresh()
	if save_acc > 3.0:
		save_acc = 0.0
		save_game()


func update(dt: float) -> void:
	for p in S["plots"]:
		if p["crop"] != "" and p["t"] < p["dur"]:
			p["t"] = minf(p["dur"], p["t"] + dt)
	var sp := (4.6 if own("stiefel") else 3.2) * T
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		dir.x -= 1
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		dir.x += 1
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		dir.y -= 1
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		dir.y += 1
	var mag := 1.0
	var stick := stick_vec()
	if stick != Vector2.ZERO:
		dir = stick
		mag = minf(1.0, stick.length())
	if dir != Vector2.ZERO:
		P["target"] = null
		P["pos"] += dir.normalized() * sp * dt * mag
		P["dir"] = dir.normalized()
		if dir.x != 0:
			P["face"] = int(signf(dir.x))
		P["walk"] += dt * mag
	elif P["target"] != null:
		var t: Dictionary = P["target"]
		if move_to(P, t["pos"], sp, dt):
			P["target"] = null
			act(t["c"], t["r"], true)
	P["pos"] = Vector2(clampf(P["pos"].x, T * .4, W - T * .4), clampf(P["pos"].y, T * .5, H - T * .3))
	var in_m := MARKET.has_point(Vector2i(floori(P["pos"].x / T), floori(P["pos"].y / T)))
	if in_m and not P["inM"]:
		sell(true)
	P["inM"] = in_m

	if own("schlacht") and S["slQ"] > 0:
		S["slT"] += dt
		if S["slT"] >= (4.0 if own("messer") else 8.0):
			S["slT"] = 0.0
			S["slQ"] -= 1
			var n := 2 if own("wolf") else 1
			S["inv"]["fleisch"] += n
			fx_burst(Vector3(SL.position.x + 1, 1.0, SL.position.y + 1.8), Color("#e0574f"), 12, 2.0)
			flt(Vector2((SL.position.x + 1) * T, SL.position.y * T), "+%d Fleisch" % n, Color("#ffd0c8"))

	for b in bots:
		if b["work"] > 0:
			b["work"] -= dt
			if b["work"] <= 0:
				var i: int = b["tgt"]
				if i >= 0 and valid(b, i):
					if ripe(i):
						harvest(i)
					elif S["plots"][i]["crop"] == "":
						plant(i, S["sel"], true)
				if i >= 0:
					claims[i] = null
				b["tgt"] = -1
			continue
		if b["tgt"] >= 0 and not valid(b, b["tgt"]):
			claims[b["tgt"]] = null
			b["tgt"] = -1
		if b["tgt"] < 0:
			b["tgt"] = find_target(b)
			if b["tgt"] >= 0:
				claims[b["tgt"]] = b
		var spd: float = (1.9 if b["type"] == "helfer" else (2.4 if b["type"] == "ernter" else 2.1)) * T
		if b["tgt"] >= 0:
			var p: Dictionary = S["plots"][b["tgt"]]
			if move_to(b, Vector2((p["c"] + .5) * T, (p["r"] + .5) * T), spd, dt):
				b["work"] = 0.4
		else:
			move_to(b, b["home"], spd, dt)

	for f in floats:
		f["life"] -= dt
		if f["life"] <= 0 and f["node"] != null:
			f["node"].queue_free()
	floats = floats.filter(func(f): return f["life"] > 0)


# ---------------------------------------------------------------- 3D-Welt
# Spiellogik rechnet in Pixeln (1 Feld = T = 48). Die 3D-Welt nutzt 1 Feld = 1 Meter:
# Spielposition (x, y) -> 3D (x / T, Höhe, y / T).

const SH_GROUND := preload("res://shaders/ground.gdshader")
const SH_GRASS := preload("res://shaders/grass.gdshader")
const SH_WATER := preload("res://shaders/water.gdshader")
const SH_FOLIAGE := preload("res://shaders/foliage.gdshader")
const SH_PATTERN := preload("res://shaders/pattern.gdshader")

var cam: Camera3D
var cam_focus := Vector3.ZERO
var world_root: Node3D
var noise_tex: Texture2D
var mats := {}
var plot_nodes: Array = []
var bot_nodes: Array = []
var player_node: Node3D
var player_dust: CPUParticles3D
var sl_locked: Node3D
var sl_built: Node3D
var sl_label: Label3D
var sl_bar_bg: MeshInstance3D
var sl_bar: MeshInstance3D
var cursor: MeshInstance3D
var target_mark: MeshInstance3D
var butterflies: Array = []


func w3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x / T, y, p.y / T)


func mat(col) -> Material:
	var c := Color(col)
	var key := c.to_html()
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[key] = m
	return mats[key]


func smat(shader: Shader, params: Dictionary) -> ShaderMaterial:
	var key := str(shader.get_instance_id()) + str(params)
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("noise", noise_tex)
		for k in params:
			m.set_shader_parameter(k, params[k])
		mats[key] = m
	return mats[key]


func wood(col) -> Material:
	return smat(SH_PATTERN, {"albedo": Color(col), "mode": 0})


func leaves(col) -> Material:
	return smat(SH_FOLIAGE, {"albedo": Color(col)})


func glow_mat(col, energy := 2.0) -> Material:
	var key := "glow" + Color(col).to_html() + str(energy)
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col)
		m.emission_enabled = true
		m.emission = Color(col)
		m.emission_energy_multiplier = energy
		mats[key] = m
	return mats[key]


func mesh(parent: Node3D, m: Mesh, pos: Vector3, col) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = col if col is Material else mat(col)
	if not (col is Material) and Color(col).a < 1.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func box(parent: Node3D, size: Vector3, pos: Vector3, col) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(parent, m, pos, col)


func sph(parent: Node3D, r: float, pos: Vector3, col, hs := 1.0, seg := 16) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = 2 * r * hs
	m.radial_segments = seg
	m.rings = seg / 2
	return mesh(parent, m, pos, col)


func cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, col, seg := 14) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return mesh(parent, m, pos, col)


func capsule(parent: Node3D, r: float, h: float, pos: Vector3, col) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 6
	return mesh(parent, m, pos, col)


func roof(parent: Node3D, size: Vector3, pos: Vector3, col) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	return mesh(parent, m, pos, col)


func label3d(parent: Node3D, txt: String, pos: Vector3, size := 40, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = font_b
	l.font_size = size
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.55)
	l.modulate = col
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	parent.add_child(l)
	return l


func in_farm(c: int, r: int) -> bool:
	return Rect2i(6, 2, 22, 18).has_point(Vector2i(c, r)) or POND.grow(1).has_point(Vector2i(c, r))


func blocked(x: float, z: float) -> bool:
	# Wo kein Gras wachsen soll: Wege, Gebäude, Beete, Teich
	var p := Vector2(x, z)
	for r in PATHS:
		if r.grow(0.1).has_point(p):
			return true
	for z2 in [HOUSE, MARKET, SL, GAR, POND]:
		if Rect2(z2).grow(0.15).has_point(p):
			return true
	if Rect2(FC - .1, FR - .1, FW + .2, FH + .2).has_point(p):
		return true
	return x < .3 or z < .3 or x > C - .3 or z > R - .3


# ---------------------------------------------------------------- Aufbau

func build_world() -> void:
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	var img := fn.get_seamless_image(256, 256)
	img.generate_mipmaps()
	noise_tex = ImageTexture.create_from_image(img)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4d9be6")
	sky_mat.sky_horizon_color = Color("#cfe8f2")
	sky_mat.ground_horizon_color = Color("#cfe8f2")
	sky_mat.ground_bottom_color = Color("#6a9a55")
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8d4e8")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color("#cfe3ee")
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.1
	sun.light_color = Color("#fff1d6")
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.85
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 32.0
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam_focus = w3(P["pos"]) + Vector3(2, 0, 0)
	_place_cam(1.0)

	world_root = Node3D.new()
	add_child(world_root)
	var world := world_root

	# Boden: Wiese außen, Spielfeld etwas heller; Wege aus Erde
	var outer := PlaneMesh.new()
	outer.size = Vector2(C + 80, R + 80)
	mesh(world, outer, Vector3(C / 2.0, -0.02, R / 2.0), smat(SH_GROUND, {"c1": Color("#4f8a34"), "c2": Color("#679f40"), "c3": Color("#3f7a2c"), "scale": 0.03}))
	var inner := PlaneMesh.new()
	inner.size = Vector2(C, R)
	mesh(world, inner, Vector3(C / 2.0, 0, R / 2.0), smat(SH_GROUND, {"c1": Color("#5c9a3a"), "c2": Color("#7cb84a"), "c3": Color("#4d8a33")}))
	var dirt := smat(SH_GROUND, {"c1": Color("#c9a26b"), "c2": Color("#e0c28c"), "c3": Color("#a9844f"), "scale": 0.25})
	for p in PATHS:
		box(world, Vector3(p.size.x, 0.03, p.size.y), Vector3(p.position.x + p.size.x / 2, 0.0, p.position.y + p.size.y / 2), dirt)
		# Kiesel am Wegrand
		for k in int(p.size.x + p.size.y) * 2:
			var hk := hash(Vector3i(int(p.position.x * 10), int(p.position.y * 10), k))
			var px: float = p.position.x + (hk % 1000) / 1000.0 * p.size.x
			var pz: float = p.position.y + (hk / 1000 % 1000) / 1000.0 * p.size.y
			sph(world, .03 + (hk % 3) * .01, Vector3(px, .03, pz), "#b9ab90", .6, 6)

	_build_grass(world)
	_build_flowers(world)
	_build_fence(world)
	_build_pond(world)

	# Bäume, Büsche, Steine
	for r in R:
		for c in C:
			if in_farm(c, r):
				continue
			var h := hash(Vector2i(c, r)) % 23
			var border := c == 0 or r == 0 or c == C - 1 or r == R - 1
			var pos := Vector3(c + .5 + (h % 5 - 2) * .08, 0, r + .5 + (h % 7 - 3) * .06)
			if (border and (c + r) % 2 == 0) or h == 0 or h == 5:
				tree(world, pos, 0.85 + (h % 4) * 0.14, h % 3 == 0, h)
			elif h == 9:
				rock(world, pos, h)
			elif h == 13 or h == 17:
				bush(world, pos, h)
	house(world)
	market(world)
	slaughter(world)
	garage(world)
	well(world, Vector3(7.2, 0, 9.3))

	# Beete
	for i in S["plots"].size():
		var p: Dictionary = S["plots"][i]
		var root := Node3D.new()
		root.position = Vector3(p["c"] + .5, 0, p["r"] + .5)
		world.add_child(root)
		var soil := Node3D.new()
		root.add_child(soil)
		box(soil, Vector3(.8, .12, .8), Vector3(0, .06, 0), smat(SH_GROUND, {"c1": Color("#5e3b22"), "c2": Color("#7a4e2e"), "c3": Color("#4a2e1a"), "scale": 0.5, "furrows": 1.0}))
		var wd := wood("#a8794a")
		box(soil, Vector3(.92, .16, .06), Vector3(0, .08, -.43), wd)
		box(soil, Vector3(.92, .16, .06), Vector3(0, .08, .43), wd)
		box(soil, Vector3(.06, .16, .8), Vector3(-.43, .08, 0), wd)
		box(soil, Vector3(.06, .16, .8), Vector3(.43, .08, 0), wd)
		var lock := box(root, Vector3(.82, .02, .82), Vector3(0, .02, 0), Color(1, 1, 1, .25))
		var holder := Node3D.new()
		holder.position.y = .12
		root.add_child(holder)
		var bar_bg := box(root, Vector3(.72, .03, .07), Vector3(0, .17, .47), Color(0, 0, 0, .45))
		var bar := box(root, Vector3(.72, .04, .07), Vector3(0, .18, .47), glow_mat("#ffd36b", 0.6))
		var spark := sph(root, .06, Vector3(.3, .6, -.3), glow_mat("#fff6a8", 4.0), 1.0, 8)
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plot_nodes.append({"soil": soil, "lock": lock, "holder": holder, "kind": "", "produce": null, "pump": null, "bar_bg": bar_bg, "bar": bar, "spark": spark})

	player_node = person(world, "#3d9b4f", "straw", true)
	player_dust = particles(player_node, Color("#d8c39a", .6), 10, 0.6, Vector3(0, 0.05, 0))
	player_dust.direction = Vector3(0, 1, 0)
	player_dust.spread = 60
	player_dust.initial_velocity_min = 0.2
	player_dust.initial_velocity_max = 0.5
	player_dust.gravity = Vector3(0, -0.3, 0)
	player_dust.emitting = false
	cursor = box(world, Vector3(.96, .02, .96), Vector3.ZERO, Color(1, 1, 1, .28))
	target_mark = cyl(world, .18, .18, .02, Vector3.ZERO, glow_mat("#ffffff", 1.2), 20)
	target_mark.visible = false
	for k in 7:
		butterflies.append(butterfly(world, k))


func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := k * 1.3
		var off := Vector3(cos(a * 2.1) * .07, 0, sin(a * 1.7) * .07)
		var side := Vector3(cos(a), 0, sin(a)) * .025
		var hgt := .18 + (k % 3) * .06
		var tip := off + Vector3(sin(a) * .04, hgt, cos(a) * .04)
		st.set_normal(Vector3.UP)
		st.add_vertex(off - side)
		st.add_vertex(off + side)
		st.add_vertex(tip)
	return st.commit()


func _build_grass(world: Node3D) -> void:
	var pts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for k in 9000:
		var x := rng.randf() * C
		var z := rng.randf() * R
		if not blocked(x, z):
			pts.append(Vector3(x, 0, z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _blade_mesh()
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rng.randf_range(0.8, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pts[i]))
		mm.set_instance_color(i, Color("#8fd15a").lerp(Color("#c4e06a"), rng.randf() * 0.7))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = smat(SH_GRASS, {"base_col": Color("#4f8f35")})
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mmi)


func _build_flowers(world: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var pts: Array = []
	for k in 900:
		var x := rng.randf() * C
		var z := rng.randf() * R
		# Blumen wachsen in kleinen Gruppen
		if not blocked(x, z) and noise_tex.get_image().get_pixel(int(x * 7) % 256, int(z * 7) % 256).r > 0.6:
			pts.append(Vector3(x, 0, z))
	var stem := CylinderMesh.new()
	stem.top_radius = .008
	stem.bottom_radius = .01
	stem.height = .22
	stem.radial_segments = 4
	var head := SphereMesh.new()
	head.radius = .045
	head.height = .06
	head.radial_segments = 8
	head.rings = 4
	var cols := [Color("#ffffff"), Color("#ffd84d"), Color("#ff8fb1"), Color("#b78cff"), Color("#ff6b5b")]
	for part in [[stem, .11, false], [head, .23, true]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = part[2]
		mm.mesh = part[0]
		mm.instance_count = pts.size()
		for i in pts.size():
			mm.set_instance_transform(i, Transform3D(Basis(), pts[i] + Vector3(0, part[1], 0)))
			if part[2]:
				mm.set_instance_color(i, cols[i % cols.size()])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = part[2]
		m.albedo_color = Color.WHITE if part[2] else Color("#3d8a2f")
		m.roughness = 0.7
		mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mmi)


func _build_fence(world: Node3D) -> void:
	var wd := wood("#b5874f")
	for i in range(0, C + 1, 2):
		for zz in [0.1, R - 0.1]:
			box(world, Vector3(.1, .75, .1), Vector3(i, .37, zz), wd)
	for i in range(0, R + 1, 2):
		for xx in [0.1, C - 0.1]:
			box(world, Vector3(.1, .75, .1), Vector3(xx, .37, i), wd)
	for zz in [0.1, R - 0.1]:
		for yy in [.25, .55]:
			box(world, Vector3(C, .08, .04), Vector3(C / 2.0, yy, zz), wd)
	for xx in [0.1, C - 0.1]:
		for yy in [.25, .55]:
			box(world, Vector3(.04, .08, R), Vector3(xx, yy, R / 2.0), wd)


func _build_pond(world: Node3D) -> void:
	var pc := Vector3(POND.position.x + POND.size.x / 2.0, 0, POND.position.y + POND.size.y / 2.0)
	var sx := POND.size.x / 2.0
	var sz := POND.size.y / 2.0
	var bed := cyl(world, 1.0, 1.0, 0.02, pc + Vector3(0, -0.005, 0), "#5c7a4a", 32)
	bed.scale = Vector3(sx + .3, 1, sz + .3)
	var water := cyl(world, 1.0, 1.0, 0.02, pc + Vector3(0, 0.02, 0), smat(SH_WATER, {}), 32)
	water.scale = Vector3(sx, 1, sz)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ufersteine, Schilf, Seerosen
	for k in 18:
		var a := TAU * k / 18.0
		var hk := hash(k * 31)
		var s := sph(world, .1 + (hk % 4) * .03, pc + Vector3(cos(a) * (sx + .2), .02, sin(a) * (sz + .2)), "#9a9a92" if k % 2 else "#b4b0a4", .55, 8)
		s.rotation.y = a
	for k in 9:
		var a := 2.2 + k * .18
		var base := pc + Vector3(cos(a) * (sx - .15), 0, sin(a) * (sz - .15))
		cyl(world, .015, .02, .6 + (k % 3) * .15, base + Vector3((k % 3) * .05, .3, 0), "#5b8a3a", 5)
		capsule(world, .03, .14, base + Vector3((k % 3) * .05, .62 + (k % 3) * .08, 0), "#7a5232")
	for k in 4:
		var lp := pc + Vector3(-1.0 + k * .6, .035, -.3 + (k % 2) * .6)
		cyl(world, .16, .16, .01, lp, "#3f9a45", 12)
		if k % 2 == 0:
			sph(world, .05, lp + Vector3(0, .03, 0), "#ffb6d0", .7, 8)


func tree(parent: Node3D, pos: Vector3, s: float, pine: bool, h: int) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * s
	t.rotation.y = h * 0.7
	parent.add_child(t)
	cyl(t, .08, .14, .8, Vector3(0, .4, 0), wood("#7a5030"), 8)
	var greens := ["#3d8f3f", "#4aa24a", "#2f7a3a", "#5aae4a"]
	if pine:
		for k in 3:
			cyl(t, 0, .6 - k * .14, .65, Vector3(0, .75 + k * .38, 0), leaves(greens[(h + k) % 2 + 2]), 10)
	else:
		sph(t, .52, Vector3(0, 1.15, 0), leaves(greens[h % 4]))
		sph(t, .36, Vector3(-.28, 1.35, .15), leaves(greens[(h + 1) % 4]))
		sph(t, .32, Vector3(.3, 1.3, -.12), leaves(greens[(h + 2) % 4]))
		sph(t, .3, Vector3(.05, 1.6, .05), leaves(greens[(h + 3) % 4]))
		if h % 4 == 0:
			for k in 4:
				sph(t, .05, Vector3(cos(k * 1.6) * .45, 1.0 + k * .1, sin(k * 1.6) * .45), "#e0423a", 1.0, 8)


func bush(parent: Node3D, pos: Vector3, h: int) -> void:
	for k in 3:
		sph(parent, .22 - k * .03, pos + Vector3(cos(k * 2.1) * .15, .16, sin(k * 2.1) * .15), leaves("#3f8f3a" if k % 2 else "#4ea445"), .85, 12)
	if h == 13:
		for k in 5:
			sph(parent, .035, pos + Vector3(cos(k * 1.3) * .2, .3, sin(k * 1.3) * .2), "#ffffff", 1.0, 6)


func rock(parent: Node3D, pos: Vector3, h: int) -> void:
	var r := sph(parent, .28, pos + Vector3(0, .06, 0), smat(SH_GROUND, {"c1": Color("#8d8d86"), "c2": Color("#a9a8a0"), "c3": Color("#6f6f68"), "scale": 1.5}), .6, 10)
	r.scale = Vector3(1.2, 1, .9)
	r.rotation.y = h
	sph(parent, .14, pos + Vector3(.3, .03, .15), "#9b9a92", .6, 8)


func house(parent: Node3D) -> void:
	var o := Vector3(HOUSE.position.x + 1.5, 0, HOUSE.position.y + 1.6)
	var wall := smat(SH_GROUND, {"c1": Color("#f1dfbd"), "c2": Color("#f8ead0"), "c3": Color("#e6d0a8"), "scale": 0.8})
	box(parent, Vector3(2.7, .25, 2.0), o + Vector3(0, .12, 0), "#a59c8c")
	box(parent, Vector3(2.6, 1.3, 1.9), o + Vector3(0, .9, 0), wall)
	var beam := wood("#6b4426")
	for x in [-1.28, 1.28]:
		box(parent, Vector3(.1, 1.3, .1), o + Vector3(x, .9, .96), beam)
	box(parent, Vector3(2.66, .1, .1), o + Vector3(0, 1.52, .96), beam)
	var rf := roof(parent, Vector3(3.1, 1.1, 2.35), o + Vector3(0, 2.1, 0), smat(SH_PATTERN, {"albedo": Color("#c8463c"), "mode": 1}))
	rf.rotation.y = 0
	box(parent, Vector3(.35, .8, .35), o + Vector3(.75, 2.4, -.35), "#9c4a38")
	box(parent, Vector3(.42, .08, .42), o + Vector3(.75, 2.82, -.35), "#7c3a2c")
	# Tür, Fenster mit Läden, Blumenkästen, Vordach
	box(parent, Vector3(.55, .95, .06), o + Vector3(0, .72, .97), wood("#7a4a28"))
	sph(parent, .03, o + Vector3(.18, .72, 1.01), "#e2c35a", 1.0, 6)
	for x in [-.85, .85]:
		box(parent, Vector3(.55, .45, .04), o + Vector3(x, 1.0, .97), glow_mat("#bfe6ff", 0.25))
		box(parent, Vector3(.6, .05, .06), o + Vector3(x, 1.0, .99), "#ffffff")
		box(parent, Vector3(.05, .5, .06), o + Vector3(x, 1.0, .99), "#ffffff")
		for sx in [-.36, .36]:
			box(parent, Vector3(.14, .5, .04), o + Vector3(x + sx, 1.0, .98), "#3f7fbf")
		box(parent, Vector3(.6, .12, .14), o + Vector3(x, .72, 1.03), wood("#8a5a35"))
		for k in 4:
			sph(parent, .045, o + Vector3(x - .2 + k * .13, .82, 1.04), ["#ff6b8b", "#ffd84d", "#ffffff", "#ff8a3d"][k], 1.0, 6)
	var porch := box(parent, Vector3(1.0, .05, .5), o + Vector3(0, 1.32, 1.2), wood("#8a5a35"))
	porch.rotation.x = 0.25
	box(parent, Vector3(.9, .06, .5), o + Vector3(0, .03, 1.25), "#b9ab90")
	particles_smoke(parent, o + Vector3(.75, 2.9, -.35))


func market(parent: Node3D) -> void:
	var o := Vector3(MARKET.position.x + 1, 0, MARKET.position.y + 1)
	var wd := wood("#b07a45")
	box(parent, Vector3(1.7, .7, .8), o + Vector3(0, .35, .1), wd)
	box(parent, Vector3(1.8, .06, .9), o + Vector3(0, .72, .1), wood("#8a5a35"))
	for x in [-.82, .82]:
		for z in [-.3, .5]:
			box(parent, Vector3(.08, 1.6, .08), o + Vector3(x, .8, z), wood("#7a4a28"))
	for i in 6:
		var st := box(parent, Vector3(1.9 / 6, .05, 1.15), o + Vector3(-.79 + i * .316, 1.62, .1), "#ffffff" if i % 2 else "#e8553d")
		st.rotation.x = -0.22
	for i in 6:
		var fl := box(parent, Vector3(1.9 / 6 - .02, .14, .02), o + Vector3(-.79 + i * .316, 1.47, .72), "#e8553d" if i % 2 else "#ffffff")
		fl.rotation.x = 0.1
	# Kisten mit Gemüse
	for k in 3:
		var cx := -.5 + k * .5
		box(parent, Vector3(.4, .16, .3), o + Vector3(cx, .83, .15), wood("#c99a62"))
		var col: String = ["#ff7a1a", "#f39c12", "#f7e6ea"][k]
		for j in 4:
			sph(parent, .08 if k != 1 else .1, o + Vector3(cx - .1 + (j % 2) * .2, .94, .1 + (j / 2) * .1), col, .9, 10)
	box(parent, Vector3(.4, .3, .3), o + Vector3(-1.0, .15, .6), wood("#c99a62"))
	box(parent, Vector3(.35, .3, .3), o + Vector3(1.05, .15, .55), wood("#c99a62"))
	label3d(parent, "Markt", o + Vector3(0, 2.15, .2), 44)


func slaughter(parent: Node3D) -> void:
	var o := Vector3(SL.position.x + 1, 0, SL.position.y + 1)
	sl_locked = Node3D.new()
	parent.add_child(sl_locked)
	box(sl_locked, Vector3(1.8, .02, 1.8), o + Vector3(0, .01, 0), Color(1, 1, 1, .25))
	box(sl_locked, Vector3(.1, 1.1, .1), o + Vector3(0, .55, 0), wood("#7a4a28"))
	box(sl_locked, Vector3(1.25, .5, .06), o + Vector3(0, 1.05, .06), wood("#c99a62"))
	label3d(sl_locked, "Schlachtstätte\n60 €", o + Vector3(0, 1.1, .25), 34)
	sl_built = Node3D.new()
	parent.add_child(sl_built)
	box(sl_built, Vector3(1.7, .15, 1.5), o + Vector3(0, .07, 0), "#a59c8c")
	box(sl_built, Vector3(1.6, 1.0, 1.4), o + Vector3(0, .65, 0), "#f6f4ee")
	var beam := wood("#5e3a22")
	for x in [-.78, 0.0, .78]:
		box(sl_built, Vector3(.08, 1.0, .08), o + Vector3(x, .65, .71), beam)
	box(sl_built, Vector3(1.62, .08, .08), o + Vector3(0, 1.1, .71), beam)
	var d1 := box(sl_built, Vector3(.08, .7, .08), o + Vector3(-.4, .7, .71), beam)
	d1.rotation.z = .6
	roof(sl_built, Vector3(1.95, .75, 1.7), o + Vector3(0, 1.52, 0), smat(SH_PATTERN, {"albedo": Color("#8e4a35"), "mode": 1}))
	box(sl_built, Vector3(.5, .75, .06), o + Vector3(.35, .52, .72), wood("#7a4a28"))
	var sign := sph(sl_built, .26, o + Vector3(-.35, 1.32, .8), "#d9534f", .55, 12)
	sign.scale = Vector3(1.2, 1, .4)
	sph(sl_built, .07, o + Vector3(-.62, 1.32, .82), "#f4efe6", 1.0, 8)
	sl_label = label3d(sl_built, "", o + Vector3(0, 2.3, 0), 34)
	sl_bar_bg = box(sl_built, Vector3(1.5, .05, .1), o + Vector3(0, .17, .95), Color(0, 0, 0, .4))
	sl_bar = box(sl_built, Vector3(1.5, .06, .1), o + Vector3(0, .18, .95), glow_mat("#ff7a1a", 0.8))


func garage(parent: Node3D) -> void:
	var o := Vector3(GAR.position.x + 1, 0, GAR.position.y + 1)
	box(parent, Vector3(1.9, .05, 1.9), o + Vector3(0, .025, 0), smat(SH_GROUND, {"c1": Color("#b9b4a8"), "c2": Color("#cfcabe"), "c3": Color("#a6a194"), "scale": 0.6}))
	var wd := wood("#8a5a35")
	for x in [-.9, .9]:
		box(parent, Vector3(.1, 1.3, .1), o + Vector3(x, .65, -.9), wd)
	var rf := box(parent, Vector3(2.0, .06, 1.0), o + Vector3(0, 1.32, -.55), smat(SH_PATTERN, {"albedo": Color("#6f7f8f"), "mode": 1}))
	rf.rotation.x = 0.35
	box(parent, Vector3(.5, .4, .3), o + Vector3(-.6, .2, -.75), "#c0392b")
	cyl(parent, .15, .15, .4, o + Vector3(.65, .2, -.75), "#4f6f8f", 10)


func well(parent: Node3D, o: Vector3) -> void:
	cyl(parent, .4, .42, .5, o + Vector3(0, .25, 0), smat(SH_GROUND, {"c1": Color("#8d8d86"), "c2": Color("#b0afa6"), "c3": Color("#77766f"), "scale": 2.0}), 14)
	cyl(parent, .32, .32, .02, o + Vector3(0, .45, 0), smat(SH_WATER, {}), 14)
	for x in [-.36, .36]:
		box(parent, Vector3(.07, .9, .07), o + Vector3(x, .85, 0), wood("#7a4a28"))
	roof(parent, Vector3(1.0, .35, .8), o + Vector3(0, 1.45, 0), smat(SH_PATTERN, {"albedo": Color("#b5523b"), "mode": 1}))
	var crank := cyl(parent, .05, .05, .7, o + Vector3(0, 1.1, 0), wood("#a8794a"), 8)
	crank.rotation.z = PI / 2


func person(parent: Node3D, shirt: String, hat: String, apron: bool) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var b := Node3D.new()
	b.name = "body"
	root.add_child(b)
	for x in [-.08, .08]:
		var leg := Node3D.new()
		leg.name = "legL" if x < 0 else "legR"
		leg.position = Vector3(x, .26, 0)
		b.add_child(leg)
		cyl(leg, .055, .05, .24, Vector3(0, -.12, 0), "#3b4a6b", 8)
		box(leg, Vector3(.1, .06, .16), Vector3(0, -.24, .03), "#5a3a22")
	capsule(b, .18, .52, Vector3(0, .52, 0), shirt)
	box(b, Vector3(.38, .05, .3), Vector3(0, .3, 0), "#6b4a2b")
	if apron:
		box(b, Vector3(.28, .34, .03), Vector3(0, .47, .17), "#ffffff")
		box(b, Vector3(.29, .03, .035), Vector3(0, .5, .175), "#e8553d")
		box(b, Vector3(.29, .03, .035), Vector3(0, .42, .175), "#e8553d")
	for x in [-.22, .22]:
		var arm := Node3D.new()
		arm.name = "armL" if x < 0 else "armR"
		arm.position = Vector3(x, .7, 0)
		b.add_child(arm)
		capsule(arm, .055, .34, Vector3(0, -.14, 0), shirt)
		sph(arm, .05, Vector3(0, -.31, 0), "#f2c29a", 1.0, 8)
	sph(b, .19, Vector3(0, .95, 0), "#f6c9a0")
	sph(b, .035, Vector3(0, .93, .19), "#eab08a", 1.0, 8)
	for x in [-.07, .07]:
		sph(b, .028, Vector3(x, .98, .16), "#222222", 1.0, 6)
		sph(b, .03, Vector3(x * 1.6, .9, .15), "#ffb3a0", .6, 6)
	for x in [-.18, .18]:
		sph(b, .04, Vector3(x, .95, 0), "#eab08a", 1.0, 6)
	if hat == "straw":
		sph(b, .19, Vector3(0, 1.0, -.03), "#6b4024", .8)
		cyl(b, .34, .34, .025, Vector3(0, 1.08, 0), "#f2cd5c", 20)
		cyl(b, .15, .17, .17, Vector3(0, 1.17, 0), "#f2cd5c")
		cyl(b, .172, .172, .04, Vector3(0, 1.11, 0), "#d9534f")
	else:
		sph(b, .2, Vector3(0, 1.02, 0), "#2e86de", .75)
		box(b, Vector3(.24, .03, .17), Vector3(0, 1.01, .2), "#2e86de")
		sph(b, .035, Vector3(0, 1.17, 0), "#ffffff", 1.0, 6)
	return root


func machine(parent: Node3D, type: String) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var b := Node3D.new()
	b.name = "body"
	root.add_child(b)
	var col := "#d84432" if type == "ernter" else "#2e78c8"
	box(b, Vector3(.5, .28, .72), Vector3(0, .34, 0), col)
	box(b, Vector3(.44, .18, .3), Vector3(0, .5, .2), col)
	box(b, Vector3(.38, .3, .32), Vector3(0, .63, -.1), glow_mat("#bfe6ff", 0.2))
	for x in [-.19, .19]:
		box(b, Vector3(.03, .32, .03), Vector3(x, .64, .06), "#333333")
	box(b, Vector3(.44, .04, .38), Vector3(0, .8, -.1), col)
	cyl(b, .03, .03, .28, Vector3(.16, .72, .25), "#444444", 6)
	for z in [-.2, .22]:
		var r := .17 if z < 0 else .12
		for x in [-.3, .3]:
			var w := cyl(b, r, r, .12, Vector3(x, r, z), "#2b2b2b", 14)
			w.rotation.z = PI / 2
			var hub := cyl(b, r * .5, r * .5, .13, Vector3(x, r, z), "#ffd36b", 10)
			hub.rotation.z = PI / 2
	sph(b, .04, Vector3(-.15, .4, .37), glow_mat("#fff6c8", 2.0), 1.0, 6)
	sph(b, .04, Vector3(.15, .4, .37), glow_mat("#fff6c8", 2.0), 1.0, 6)
	if type == "ernter":
		box(b, Vector3(.85, .14, .14), Vector3(0, .2, .48), "#ffd36b")
		for k in 5:
			box(b, Vector3(.03, .12, .08), Vector3(-.36 + k * .18, .14, .56), "#999999")
	else:
		box(b, Vector3(.36, .24, .24), Vector3(0, .62, -.42), wood("#8a5a35"))
		for k in 3:
			cyl(b, .02, .02, .14, Vector3(-.12 + k * .12, .1, -.42), "#777777", 6)
	var smoke := particles(b, Color(.4, .4, .4, .45), 6, 1.2, Vector3(.16, .88, .25))
	smoke.direction = Vector3(0, 1, 0)
	smoke.spread = 15
	smoke.initial_velocity_min = .3
	smoke.initial_velocity_max = .5
	smoke.gravity = Vector3(0, .1, 0)
	return root


func butterfly(parent: Node3D, k: int) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)
	var col: String = ["#ffd84d", "#ffffff", "#ff8fb1", "#8fd0ff"][k % 4]
	var wings := []
	for s in [-1, 1]:
		var w := Node3D.new()
		root.add_child(w)
		var wm := box(w, Vector3(.1, .005, .08), Vector3(s * .05, 0, 0), col)
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wings.append(w)
	box(root, Vector3(.015, .015, .07), Vector3.ZERO, "#333333")
	var c := Vector3(3 + (k * 37) % 30, 0, 2 + (k * 53) % 20)
	return {"node": root, "wings": wings, "center": c, "phase": k * 1.7}


func particles(parent: Node3D, col: Color, amount: int, life: float, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = .04
	m.height = .08
	m.radial_segments = 6
	m.rings = 3
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.vertex_color_use_as_albedo = true
	if col.a < 1.0:
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if col.a < 1.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.material = sm
	p.mesh = m
	p.amount = amount
	p.lifetime = life
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Gradient.new()
	g.set_color(0, Color(col, col.a))
	g.set_color(1, Color(col, 0.0))
	p.color_ramp = g
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = curve
	parent.add_child(p)
	return p


func particles_smoke(parent: Node3D, pos: Vector3) -> void:
	var p := particles(parent, Color(0.92, 0.92, 0.92, 0.55), 14, 3.0, pos)
	p.direction = Vector3(0.3, 1, 0)
	p.spread = 12
	p.initial_velocity_min = .25
	p.initial_velocity_max = .4
	p.gravity = Vector3(0.12, 0.05, 0)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5


func fx_burst(pos3: Vector3, col: Color, n := 14, speed := 2.2) -> void:
	if world_root == null:
		return
	var p := particles(world_root, col, n, 0.9, pos3)
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 55
	p.initial_velocity_min = speed * .6
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = .8
	p.scale_amount_max = 1.4
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func build_crop(i: int, kind: String) -> void:
	var e: Dictionary = plot_nodes[i]
	var h: Node3D = e["holder"]
	for ch in h.get_children():
		ch.queue_free()
	e["produce"] = null
	e["pump"] = null
	e["kind"] = kind
	if kind == "":
		return
	var leaf := "#2f8a43" if kind == "ruebe" else "#3d9b4f"
	var lh := .3 if kind == "kuerbis" else .45
	var count := 5 if kind != "kuerbis" else 4
	for k in count:
		var a := TAU * k / count
		var l := Node3D.new()
		h.add_child(l)
		l.rotation = Vector3(.35, a, 0)
		if kind == "karotte":
			for j in 3:
				sph(l, .05, Vector3(0, lh * (.35 + j * .25), .04 + j * .02), leaves(leaf), 1.0, 6)
			cyl(l, .01, .015, lh, Vector3(0, lh / 2, 0), leaf, 5)
		elif kind == "kuerbis":
			var lf := cyl(l, .14, .14, .02, Vector3(0, .12, .2), leaves("#4f9a3a"), 8)
			lf.rotation.x = .4
		else:
			var lf := sph(l, .07, Vector3(0, lh * .55, .03), leaves(leaf), 2.5, 8)
			lf.scale = Vector3(1, 1, .35)
	match kind:
		"karotte":
			var c := Node3D.new()
			h.add_child(c)
			cyl(c, .1, .01, .3, Vector3(0, -.08, 0), "#ff7a1a", 10)
			sph(c, .1, Vector3(0, .06, 0), "#ff8a2a", .4, 10)
			e["produce"] = c
		"kuerbis":
			var pmp := Node3D.new()
			pmp.position = Vector3(.03, .16, .06)
			h.add_child(pmp)
			for k in 5:
				var seg := sph(pmp, .17, Vector3(cos(TAU * k / 5) * .08, 0, sin(TAU * k / 5) * .08), "#9cc95a", .85, 12)
				seg.name = "seg%d" % k
			cyl(pmp, .02, .03, .1, Vector3(0, .15, 0), "#5a7a2a", 6)
			e["pump"] = pmp
		_:
			var beet := Node3D.new()
			h.add_child(beet)
			sph(beet, .16, Vector3(0, .06, 0), "#f7e6ea", 1.1, 12)
			sph(beet, .15, Vector3(0, .16, 0), "#d97a9a", .45, 12)
			e["produce"] = beet


func _place_cam(k: float) -> void:
	var tgt := w3(P["pos"])
	tgt.x = clampf(tgt.x, 6.0, C - 6.0)
	tgt.z = clampf(tgt.z, 4.0, R - 3.0)
	# Totzone: Die Kamera fährt erst nach, wenn der Gärtner sich vom Bildmittelpunkt entfernt.
	var d := tgt - cam_focus
	var want := tgt - Vector3(clampf(d.x, -3.0, 3.0), 0, clampf(d.z, -2.0, 2.0))
	cam_focus = cam_focus.lerp(want, k)
	var look := cam_focus + Vector3(2.2, 0, 0)
	cam.position = look + Vector3(0, 11.0, 9.5)
	cam.look_at(look + Vector3(0, .5, 0), Vector3.UP)


func _orient(node: Node3D, o: Dictionary, dt: float) -> void:
	var d: Vector2 = o.get("dir", Vector2(0, 1))
	var want := atan2(d.x, d.y)
	node.rotation.y = lerp_angle(node.rotation.y, want, minf(1.0, dt * 12))


func _animate_person(node: Node3D, walk: float, moving: bool, working: bool, t: float) -> void:
	var b: Node3D = node.get_node("body")
	var sw := sin(walk * 11) * (0.7 if moving else 0.0)
	b.position.y = absf(sin(walk * 11)) * .04 if moving else 0.0
	b.get_node("legL").rotation.x = sw
	b.get_node("legR").rotation.x = -sw
	if working:
		b.get_node("armL").rotation.x = -1.0 + sin(t * 18) * .4
		b.get_node("armR").rotation.x = -1.0 - sin(t * 18) * .4
	else:
		b.get_node("armL").rotation.x = -sw
		b.get_node("armR").rotation.x = sw


var _last_walk := {}


func sync_world(dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var n := fields()
	for i in plot_nodes.size():
		var p: Dictionary = S["plots"][i]
		var e: Dictionary = plot_nodes[i]
		e["soil"].visible = i < n
		e["lock"].visible = i >= n and i < n + 8
		if e["kind"] != p["crop"]:
			build_crop(i, p["crop"])
		var has: bool = p["crop"] != "" and i < n
		var g: float = minf(1.0, p["t"] / p["dur"]) if has else 0.0
		var rp := has and g >= 1.0
		var h: Node3D = e["holder"]
		h.visible = has
		if has:
			h.scale = Vector3.ONE * (0.25 + 0.75 * g)
			h.rotation.z = sin(t * 1.5 + i) * .04
			h.position.y = .12 + (absf(sin(t * 4 + i)) * .025 if rp else 0.0)
			if e["produce"] != null:
				e["produce"].visible = g > .6
			if e["pump"] != null:
				var pc: Color = Color("#9cc95a").lerp(Color("#f39c12"), clampf((g - .5) * 2.0, 0.0, 1.0))
				var m := mat(Color(snappedf(pc.r, .05), snappedf(pc.g, .05), snappedf(pc.b, .05)))
				for k in 5:
					e["pump"].get_node("seg%d" % k).material_override = m
		e["bar_bg"].visible = has and not rp
		e["bar"].visible = has and not rp
		if has and not rp:
			var bar: MeshInstance3D = e["bar"]
			bar.scale.x = maxf(.04, g)
			bar.position.x = -.36 * (1 - bar.scale.x)
		e["spark"].visible = rp
		if rp:
			e["spark"].position.y = .6 + sin(t * 4 + i) * .08
			e["spark"].scale = Vector3.ONE * (0.6 + 0.6 * absf(sin(t * 6 + i)))

	# Schlachtstätte
	var built := own("schlacht") > 0
	sl_locked.visible = not built
	sl_built.visible = built
	if built:
		var q: int = S["slQ"]
		sl_label.text = ("%d im Gang" % q) if q > 0 else ""
		sl_bar_bg.visible = q > 0
		sl_bar.visible = q > 0
		var k: float = clampf(S["slT"] / (4.0 if own("messer") else 8.0), .03, 1.0)
		sl_bar.scale.x = k
		sl_bar.position.x = SL.position.x + 1 - .75 * (1 - k)

	# Figuren
	player_node.position = w3(P["pos"])
	_orient(player_node, P, dt)
	var moving: bool = _last_walk.get("p", 0.0) != P["walk"]
	_last_walk["p"] = P["walk"]
	_animate_person(player_node, P["walk"], moving, false, t)
	player_dust.emitting = moving
	while bot_nodes.size() > bots.size():
		bot_nodes.pop_back().queue_free()
	while bot_nodes.size() < bots.size():
		var b: Dictionary = bots[bot_nodes.size()]
		bot_nodes.append(person(world_root, "#2e86de", "cap", false) if b["type"] == "helfer" else machine(world_root, b["type"]))
	for j in bots.size():
		var b: Dictionary = bots[j]
		var nd: Node3D = bot_nodes[j]
		nd.position = w3(b["pos"])
		_orient(nd, b, dt)
		var bm: bool = _last_walk.get(j, 0.0) != b["walk"]
		_last_walk[j] = b["walk"]
		if b["type"] == "helfer":
			_animate_person(nd, b["walk"], bm, b["work"] > 0, t)
		else:
			nd.get_node("body").position.y = sin(t * 40) * .012 if (b["work"] > 0 or bm) else 0.0

	var pc2 := floori(P["pos"].x / T)
	var pr := floori(P["pos"].y / T)
	var on_plot := plot_at(pc2, pr) >= 0 and plot_at(pc2, pr) < n
	cursor.position = Vector3(pc2 + .5, .175 if on_plot else .03, pr + .5)
	target_mark.visible = P["target"] != null
	if P["target"] != null:
		target_mark.position = w3(P["target"]["pos"], .2)
		target_mark.scale = Vector3.ONE * (1.0 + sin(t * 6) * .15)

	# Schmetterlinge
	for bf in butterflies:
		var ph: float = bf["phase"]
		var c: Vector3 = bf["center"]
		var pos := c + Vector3(sin(t * .3 + ph) * 2.5, .6 + sin(t * 1.7 + ph) * .25, sin(t * .23 + ph * 2) * 1.8)
		var node: Node3D = bf["node"]
		var dirv := pos - node.position
		node.position = pos
		if dirv.length() > .0001:
			node.rotation.y = atan2(dirv.x, dirv.z)
		var flap := sin(t * 22 + ph) * .9
		bf["wings"][0].rotation.z = flap
		bf["wings"][1].rotation.z = -flap

	# Schwebende Texte
	for f in floats:
		if f["node"] == null:
			f["node"] = label3d(world_root, f["txt"], Vector3.ZERO, 40, f["col"])
		var l: Label3D = f["node"]
		l.position = w3(f["pos"], 1.3 + (1.3 - f["life"]) * .8)
		var a: float = minf(1.0, f["life"] * 1.5)
		l.modulate.a = a
		l.outline_modulate.a = .55 * a

	_place_cam(minf(1.0, dt * 4))


# ---------------------------------------------------------------- Oberfläche

class Icon extends Control:
	var kind := ""

	func _init(k: String, s: float) -> void:
		kind = k
		custom_minimum_size = Vector2(s, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _leaves(col: Color, top: float) -> void:
		draw_line(Vector2(16, 12), Vector2(9, top + 2), col, 3, true)
		draw_line(Vector2(16, 12), Vector2(17, top - 2), col, 3, true)
		draw_line(Vector2(16, 12), Vector2(24, top + 2), col, 3, true)

	func _draw() -> void:
		var s := size.x / 32.0
		draw_set_transform(Vector2.ZERO, 0, Vector2(s, s))
		match kind:
			"geld":
				draw_circle(Vector2(16, 16), 12, Color("#ffc83d"), true, -1, true)
				draw_circle(Vector2(16, 16), 12, Color("#d99a12"), false, 3, true)
				draw_line(Vector2(16, 9), Vector2(16, 23), Color("#b37a0c"), 2.5, true)
			"karotte":
				draw_colored_polygon(PackedVector2Array([Vector2(10, 12), Vector2(22, 12), Vector2(16, 29)]), Color("#ff7a1a"))
				_leaves(Color("#3d9b4f"), 6)
			"kuerbis":
				_ell(Vector2(16, 19), 12, 9, Color("#f39c12"))
				draw_line(Vector2(16, 10), Vector2(16, 28), Color("#d27c0a"), 2, true)
				draw_line(Vector2(16, 10), Vector2(19, 4), Color("#3d9b4f"), 3, true)
			"ruebe":
				_leaves(Color("#2f8a43"), 5)
				_ell(Vector2(16, 20), 8, 9, Color("#f7e6ea"))
				_ell(Vector2(16, 14), 8, 3, Color("#d97a9a"))
			"fleisch":
				_ell(Vector2(13, 14), 9, 8, Color("#d9534f"))
				_ell(Vector2(12, 13), 5, 4, Color("#f08a80"))
				draw_line(Vector2(19, 19), Vector2(26, 26), Color("#f4efe6"), 4, true)
				draw_circle(Vector2(27, 25), 2.5, Color("#f4efe6"))
				draw_circle(Vector2(25, 27), 2.5, Color("#f4efe6"))
			"zucker":
				var pts := PackedVector2Array([Vector2(6, 11), Vector2(16, 6), Vector2(26, 11), Vector2(26, 22), Vector2(16, 27), Vector2(6, 22)])
				draw_colored_polygon(pts, Color.WHITE)
				pts.append(pts[0])
				draw_polyline(pts, Color("#9fb3c8"), 2, true)
				draw_polyline(PackedVector2Array([Vector2(6, 11), Vector2(16, 16), Vector2(26, 11)]), Color("#9fb3c8"), 2, true)
				draw_line(Vector2(16, 16), Vector2(16, 27), Color("#9fb3c8"), 2, true)


func _style(bg: Color, radius: int, border := Color(0, 0, 0, 0), bw := 0, pad := Vector4(10, 8, 10, 8)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	sb.anti_aliasing = true
	return sb


func _lbl(text: String, size := 16, col := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font:
		l.add_theme_font_override("font", font)
	return l


func _clickable(pc: Control, cb: Callable) -> void:
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pc.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
			pc.accept_event())


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.size = Vector2(1240, 744)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font_r
	th.default_font_size = 16
	root.theme = th
	layer.add_child(root)

	var title := _lbl("Gärtner & Metzger", 36, Color.WHITE, font_b)
	title.position = Vector2(18, 8)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.25, 0.12, 0.6))
	root.add_child(title)

	var hint_box := Panel.new()
	hint_box.position = Vector2(16, 670)
	hint_box.size = Vector2(884, 60)
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_box.add_theme_stylebox_override("panel", _style(Color(0.08, 0.22, 0.11, 0.82), 16))
	root.add_child(hint_box)
	ui_hint = RichTextLabel.new()
	ui_hint.bbcode_enabled = true
	ui_hint.fit_content = true
	ui_hint.scroll_active = false
	ui_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_hint.position = Vector2(14, 7)
	ui_hint.size = Vector2(856, 26)
	ui_hint.add_theme_font_override("bold_font", font_b)
	ui_hint.add_theme_font_size_override("normal_font_size", 16)
	ui_hint.add_theme_font_size_override("bold_font_size", 16)
	hint_box.add_child(ui_hint)
	var keys := _lbl("Stick oder Gamepad: laufen · Benutzen / A: pflanzen, ernten, verkaufen · geht auch: Klick auf den Boden, WASD + Leertaste", 13, Color("#cfe8cf"))
	keys.position = Vector2(14, 34)
	keys.size = Vector2(856, 20)
	hint_box.add_child(keys)

	joystick = Joystick.new()
	joystick.position = Vector2(28, 500)
	root.add_child(joystick)
	var use := Button.new()
	use.text = "Benutzen"
	use.focus_mode = Control.FOCUS_NONE
	use.position = Vector2(196, 556)
	use.size = Vector2(110, 84)
	use.add_theme_font_override("font", font_b)
	use.add_theme_font_size_override("font_size", 18)
	for st in ["normal", "hover", "pressed"]:
		var sb := _style(ACC if st != "pressed" else Color("#e0650c"), 42, Color(1, 1, 1, 0.85), 3)
		use.add_theme_stylebox_override(st, sb)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		use.add_theme_color_override(st, Color.WHITE)
	use.button_down.connect(use_here)
	root.add_child(use)

	var side := Panel.new()
	side.position = Vector2(916, 16)
	side.size = Vector2(308, 714)
	side.add_theme_stylebox_override("panel", _style(Color.WHITE, 20))
	root.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 12)
	scroll.size = Vector2(284, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	# Ressourcen
	var res := HBoxContainer.new()
	res.add_theme_constant_override("separation", 6)
	vb.add_child(res)
	for e in [["geld", "Geld"], ["karotte", "Pflanzen"], ["fleisch", "Fleisch"], ["zucker", "Zucker"]]:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", _style(ACC2, 12, Color(0, 0, 0, 0), 0, Vector4(2, 6, 2, 6)))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.add_child(Icon.new(e[0], 26))
		var val := _lbl("0", 20, INK, font_b)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(val)
		var nm := _lbl(e[1], 13, SOFT)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(nm)
		box.add_child(col)
		res.add_child(box)
		ui_res[e[0]] = val

	vb.add_child(_lbl("Samen", 18, INK, font_b))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	for k in ORDER:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := _style(Color.WHITE, 12, LINE, 2, Vector4(4, 6, 4, 6))
		card.add_theme_stylebox_override("panel", sb)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.add_child(Icon.new(k, 30))
		var nm := _lbl(CROPS[k]["name"], 15, INK)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(nm)
		var info := _lbl("", 12, SOFT)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(info)
		card.add_child(col)
		grid.add_child(card)
		_clickable(card, _on_seed.bind(k))
		ui_seeds[k] = {"card": card, "sb": sb, "info": info}

	vb.add_child(_lbl("Laden", 18, INK, font_b))
	var last_cat := ""
	for s in SHOP:
		if s["cat"] != last_cat:
			last_cat = s["cat"]
			vb.add_child(_lbl(last_cat, 14, SOFT))
		var card := PanelContainer.new()
		var sb := _style(ACC2, 12)
		card.add_theme_stylebox_override("panel", sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.add_theme_constant_override("separation", 0)
		txt.add_child(_lbl(s["name"], 16, INK, font_b))
		var ds := _lbl(s["desc"], 13, SOFT)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_child(ds)
		hb.add_child(txt)
		var pr := _lbl("", 14, Color.WHITE, font_b)
		pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var psb := _style(ACC, 99, Color(0, 0, 0, 0), 0, Vector4(10, 3, 10, 3))
		pr.add_theme_stylebox_override("normal", psb)
		hb.add_child(pr)
		card.add_child(hb)
		vb.add_child(card)
		_clickable(card, _on_buy.bind(s["id"]))
		ui_shop[s["id"]] = {"card": card, "price": pr, "psb": psb}

	ui_reset = Button.new()
	ui_reset.flat = true
	ui_reset.focus_mode = Control.FOCUS_NONE
	ui_reset.text = "Spielstand löschen und neu anfangen"
	ui_reset.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ui_reset.add_theme_font_size_override("font_size", 14)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		ui_reset.add_theme_color_override(st, SOFT)
	ui_reset.pressed.connect(_on_reset)
	vb.add_child(ui_reset)


func _on_seed(k: String) -> void:
	if S["seeds"].get(k, false):
		S["sel"] = k
	elif S["money"] >= CROPS[k]["unlock"]:
		S["money"] -= CROPS[k]["unlock"]
		S["seeds"][k] = true
		S["sel"] = k
		save_game()
	refresh()


func _on_buy(id: String) -> void:
	var s: Dictionary
	for x in SHOP:
		if x["id"] == id:
			s = x
	var n := own(id)
	if n >= s["price"].size():
		return
	var pr: int = s["price"][n]
	if S["money"] < pr or (s.has("req") and not own(s["req"])):
		return
	S["money"] -= pr
	S["own"][id] = n + 1
	sync_bots()
	save_game()
	refresh()


func _on_reset() -> void:
	var now := Time.get_ticks_msec()
	if now - reset_arm > 4000:
		reset_arm = now
		ui_reset.text = "Wirklich alles löschen? Nochmal klicken."
		return
	S = fresh()
	claims.fill(null)
	bots.clear()
	floats.clear()
	P["pos"] = START
	P["target"] = null
	save_game()
	ui_reset.text = "Spielstand löschen und neu anfangen"
	reset_arm = 0
	refresh()


func refresh() -> void:
	ui_res["geld"].text = "%d €" % floori(S["money"])
	ui_res["karotte"].text = str(plants_n())
	ui_res["fleisch"].text = str(S["inv"]["fleisch"])
	ui_res["zucker"].text = str(S["inv"]["zucker"])

	for k in ORDER:
		var u: bool = S["seeds"].get(k, false)
		var e: Dictionary = ui_seeds[k]
		var sb: StyleBoxFlat = e["sb"]
		var on: bool = S["sel"] == k
		sb.border_color = ACC if on else LINE
		sb.bg_color = ACC2 if on else Color.WHITE
		e["info"].text = ("%d € Samen\n%s" % [CROPS[k]["seed"], CROPS[k]["info"]]) if u else ("Freischalten\n%d €" % CROPS[k]["unlock"])
		e["card"].modulate.a = 1.0 if (u or S["money"] >= CROPS[k]["unlock"]) else 0.5

	for s in SHOP:
		var e: Dictionary = ui_shop[s["id"]]
		var n := own(s["id"])
		var prices: Array = s["price"]
		var psb: StyleBoxFlat = e["psb"]
		var card: Control = e["card"]
		if n >= prices.size():
			e["price"].text = ("Alle %d" % n) if prices.size() > 1 else "Gekauft"
			psb.bg_color = Color("#3d9b4f")
			card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		elif s.has("req") and not own(s["req"]):
			e["price"].text = s["reqTxt"]
			psb.bg_color = Color("#9aa59a")
			card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			var pr: int = prices[n]
			e["price"].text = ("Nr. %d · " % (n + 1) if n > 0 and prices.size() > 1 else "") + "%d €" % pr
			var ok: bool = S["money"] >= pr
			psb.bg_color = ACC if ok else Color("#9aa59a")
			card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok else Control.CURSOR_ARROW

	var growing := false
	for p in S["plots"]:
		if p["crop"] != "":
			growing = true
			break
	var h := ""
	if not S["harvested"] and not growing:
		h = "Lauf zu einem [b]braunen Beet[/b] und drück [b]Benutzen[/b] (oder klick drauf): Karotten pflanzen, 1 € Samen."
	elif not S["harvested"]:
		h = "Karotten wachsen in [b]5 Sekunden[/b]. Wenn es funkelt, nochmal [b]Benutzen[/b] zum Ernten."
	elif not S["sold"]:
		h = "Bring deine Ernte zum [b]Marktstand[/b] links und verkaufe sie."
	elif not own("ernter"):
		h = "Spar auf die [b]Erntemaschine[/b] (80 €). Sie erntet ganz von allein!"
	elif not S["seeds"].get("kuerbis", false):
		h = "Schalte [b]Kürbisse[/b] frei. Die bringen viel mehr Geld."
	elif not own("schlacht"):
		h = "Kauf die [b]Schlachtstätte[/b] rechts vom Feld: Aus 4 Pflanzen wird 1 Fleisch (20 €)."
	elif not S["seeds"].get("ruebe", false):
		h = "Mit [b]Zuckerrüben[/b] bekommst du Zucker."
	elif not own("helfer"):
		h = "Ein [b]Helfer-Gärtner[/b] pflanzt und erntet für dich."
	else:
		h = "Deine Farm läuft! Kauf mehr Beete, Maschinen und Werkzeuge."
	h = h.replace("[b]", "[b][color=#ffd36b]").replace("[/b]", "[/color][/b]")
	if ui_hint.text != h:
		ui_hint.text = h
