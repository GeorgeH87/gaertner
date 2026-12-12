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
	elif ev is InputEventKey and ev.pressed:
		var k: int = ev.physical_keycode
		if k == KEY_SPACE or k == KEY_E:
			if not ev.echo:
				act(floori(P["pos"].x / T), floori(P["pos"].y / T), false)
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
	if dir != Vector2.ZERO:
		P["target"] = null
		P["pos"] += dir.normalized() * sp * dt
		P["dir"] = dir.normalized()
		if dir.x != 0:
			P["face"] = int(signf(dir.x))
		P["walk"] += dt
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

var cam: Camera3D
var cam_focus := Vector3.ZERO
var mats := {}
var plot_nodes: Array = []
var bot_nodes: Array = []
var player_node: Node3D
var sl_locked: Node3D
var sl_built: Node3D
var sl_label: Label3D
var sl_bar_bg: MeshInstance3D
var sl_bar: MeshInstance3D
var cursor: MeshInstance3D
var target_mark: MeshInstance3D


func w3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x / T, y, p.y / T)


func mat(col) -> StandardMaterial3D:
	var c := Color(col)
	var key := c.to_html()
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.85
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[key] = m
	return mats[key]


func mesh(parent: Node3D, m: Mesh, pos: Vector3, col) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat(col)
	if Color(col).a < 1.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func box(parent: Node3D, size: Vector3, pos: Vector3, col) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(parent, m, pos, col)


func sph(parent: Node3D, r: float, pos: Vector3, col, hs := 1.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = 2 * r * hs
	m.radial_segments = 16
	m.rings = 8
	return mesh(parent, m, pos, col)


func cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, col, seg := 14) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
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


func build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a8dcf0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.85
	sun.light_color = Color("#fff4e0")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 42
	add_child(cam)
	cam_focus = w3(P["pos"]) + Vector3(2, 0, 0)
	_place_cam(1.0)

	var world := Node3D.new()
	add_child(world)
	# Boden: große Wiese, Spielfeld im Schachbrettmuster
	box(world, Vector3(C + 60, 0.2, R + 60), Vector3(C / 2.0, -0.11, R / 2.0), "#79bd57")
	box(world, Vector3(C, 0.02, R), Vector3(C / 2.0, -0.01, R / 2.0), "#8fd16a")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var tile := BoxMesh.new()
	tile.size = Vector3(1, 0.02, 1)
	mm.mesh = tile
	mm.instance_count = C * R / 2
	var n := 0
	for r in R:
		for c in C:
			if (r + c) % 2:
				mm.set_instance_transform(n, Transform3D(Basis(), Vector3(c + .5, -0.005, r + .5)))
				n += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat("#86c962")
	world.add_child(mmi)
	for p in PATHS:
		box(world, Vector3(p.size.x, 0.03, p.size.y), Vector3(p.position.x + p.size.x / 2, 0.0, p.position.y + p.size.y / 2), "#e6c88c")
	# Zaun um die Welt
	for i in range(0, C + 1, 2):
		for zz in [0.1, R - 0.1]:
			cyl(world, .06, .06, .7, Vector3(i, .35, zz), "#a8794a", 6)
	for i in range(0, R + 1, 2):
		for xx in [0.1, C - 0.1]:
			cyl(world, .06, .06, .7, Vector3(xx, .35, i), "#a8794a", 6)
	for zz in [0.1, R - 0.1]:
		box(world, Vector3(C, .07, .05), Vector3(C / 2.0, .5, zz), "#c99a62")
		box(world, Vector3(C, .07, .05), Vector3(C / 2.0, .25, zz), "#c99a62")
	for xx in [0.1, C - 0.1]:
		box(world, Vector3(.05, .07, R), Vector3(xx, .5, R / 2.0), "#c99a62")
		box(world, Vector3(.05, .07, R), Vector3(xx, .25, R / 2.0), "#c99a62")

	# Teich
	var pc := Vector3(POND.position.x + POND.size.x / 2.0, 0.01, POND.position.y + POND.size.y / 2.0)
	var pond := cyl(world, 1.0, 1.0, 0.04, pc, "#5cb6e6", 28)
	pond.scale = Vector3(POND.size.x / 2.0, 1, POND.size.y / 2.0)
	var rim := cyl(world, 1.0, 1.0, 0.03, pc - Vector3(0, 0.01, 0), "#c8b98a", 28)
	rim.scale = Vector3(POND.size.x / 2.0 + .25, 1, POND.size.y / 2.0 + .25)
	sph(world, .18, pc + Vector3(-.6, .05, .2), "#3d9b4f", .4)
	sph(world, .14, pc + Vector3(.7, .05, -.3), "#3d9b4f", .4)

	# Bäume, Blumen, Steine (fest verteilt, damit die Welt immer gleich aussieht)
	for r in R:
		for c in C:
			var h := hash(Vector2i(c, r)) % 23
			if in_farm(c, r):
				continue
			var border := c == 0 or r == 0 or c == C - 1 or r == R - 1
			if (border and (c + r) % 2 == 0) or h == 0 or h == 5:
				tree(world, Vector3(c + .5, 0, r + .5), 0.8 + (h % 4) * 0.12, h % 3 == 0)
			elif h == 9:
				sph(world, .22, Vector3(c + .3, .06, r + .6), "#a7a7a0", .6)
			elif h % 4 == 1:
				for k in 3:
					var fc: String = ["#ffffff", "#ffd84d", "#ff8fb1"][(h + k) % 3]
					var hk := hash(Vector3i(c, r, k))
					sph(world, .05, Vector3(c + .1 + (hk % 80) / 100.0, .05, r + .1 + (hk / 100 % 80) / 100.0), fc)
	house(world)
	market(world)
	slaughter(world)
	garage(world)

	# Beete
	for i in S["plots"].size():
		var p: Dictionary = S["plots"][i]
		var root := Node3D.new()
		root.position = Vector3(p["c"] + .5, 0, p["r"] + .5)
		world.add_child(root)
		var soil := Node3D.new()
		root.add_child(soil)
		box(soil, Vector3(.88, .12, .88), Vector3(0, .06, 0), "#8a5a35")
		for k in 3:
			box(soil, Vector3(.7, .02, .05), Vector3(0, .125, -.24 + k * .24), "#76492a")
		var lock := box(root, Vector3(.82, .02, .82), Vector3(0, .01, 0), Color(1, 1, 1, .3))
		var holder := Node3D.new()
		holder.position.y = .12
		root.add_child(holder)
		var bar_bg := box(root, Vector3(.72, .03, .07), Vector3(0, .14, .38), Color(0, 0, 0, .4))
		var bar := box(root, Vector3(.72, .04, .07), Vector3(0, .15, .38), "#ffd36b")
		var spark := sph(root, .06, Vector3(.32, .6, -.32), "#fff6a8")
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#fff6a8")
		sm.emission_enabled = true
		sm.emission = Color("#fff6a8")
		sm.emission_energy_multiplier = 1.5
		spark.material_override = sm
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plot_nodes.append({"soil": soil, "lock": lock, "holder": holder, "kind": "", "produce": null, "pump": null, "bar_bg": bar_bg, "bar": bar, "spark": spark})

	player_node = person(world, "#3d9b4f", "straw", true)
	cursor = box(world, Vector3(.96, .02, .96), Vector3.ZERO, Color(1, 1, 1, .35))
	target_mark = sph(world, .08, Vector3.ZERO, Color(1, 1, 1, .8))
	target_mark.visible = false


func tree(parent: Node3D, pos: Vector3, s: float, pine: bool) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * s
	t.rotation.y = pos.x * 1.7
	parent.add_child(t)
	cyl(t, .1, .14, .6, Vector3(0, .3, 0), "#8a5a35", 8)
	if pine:
		cyl(t, 0, .55, .9, Vector3(0, .9, 0), "#2f8a43", 10)
		cyl(t, 0, .42, .75, Vector3(0, 1.35, 0), "#3d9b4f", 10)
	else:
		sph(t, .5, Vector3(0, 1.0, 0), "#3d9b4f")
		sph(t, .32, Vector3(-.22, 1.3, .15), "#4fb35f")
		sph(t, .28, Vector3(.25, 1.2, -.1), "#47a957")


func house(parent: Node3D) -> void:
	var o := Vector3(HOUSE.position.x + 1.5, 0, HOUSE.position.y + 1.6)
	box(parent, Vector3(2.6, 1.3, 1.9), o + Vector3(0, .65, 0), "#f4e3c3")
	var rf := roof(parent, Vector3(2.9, 1.0, 2.2), o + Vector3(0, 1.8, 0), "#d9534f")
	rf.rotation.y = 0
	box(parent, Vector3(.5, .85, .06), o + Vector3(0, .43, .96), "#8a5a35")
	box(parent, Vector3(.5, .4, .06), o + Vector3(-.8, .8, .96), "#9fd8ff")
	box(parent, Vector3(.5, .4, .06), o + Vector3(.8, .8, .96), "#9fd8ff")
	box(parent, Vector3(.3, .6, .3), o + Vector3(.7, 2.0, -.3), "#b5523b")


func market(parent: Node3D) -> void:
	var o := Vector3(MARKET.position.x + 1, 0, MARKET.position.y + 1)
	box(parent, Vector3(1.7, .7, .8), o + Vector3(0, .35, .1), "#b07a45")
	for x in [-.8, .8]:
		for z in [-.35, .45]:
			box(parent, Vector3(.08, 1.5, .08), o + Vector3(x, .75, z), "#8a5a35")
	for i in 5:
		var st := box(parent, Vector3(1.8 / 5, .06, 1.1), o + Vector3(-.72 + i * .36, 1.5, .05), "#ffffff" if i % 2 else "#e8553d")
		st.rotation.x = -0.2
	sph(parent, .14, o + Vector3(-.4, .82, .2), "#ff7a1a")
	sph(parent, .14, o + Vector3(-.1, .82, .25), "#ff8f3a")
	sph(parent, .2, o + Vector3(.35, .86, .2), "#f39c12")
	label3d(parent, "Markt", o + Vector3(0, 2.0, .2), 44)


func slaughter(parent: Node3D) -> void:
	var o := Vector3(SL.position.x + 1, 0, SL.position.y + 1)
	sl_locked = Node3D.new()
	parent.add_child(sl_locked)
	box(sl_locked, Vector3(1.8, .02, 1.8), o, Color(1, 1, 1, .3))
	box(sl_locked, Vector3(.08, 1.1, .08), o + Vector3(0, .55, 0), "#8a5a35")
	box(sl_locked, Vector3(1.2, .45, .06), o + Vector3(0, 1.05, .05), "#c99a62")
	label3d(sl_locked, "Schlachtstätte\n60 €", o + Vector3(0, 1.1, .2), 34)
	sl_built = Node3D.new()
	parent.add_child(sl_built)
	box(sl_built, Vector3(1.6, 1.0, 1.4), o + Vector3(0, .5, 0), "#f6f6f2")
	roof(sl_built, Vector3(1.85, .7, 1.6), o + Vector3(0, 1.35, 0), "#b5523b")
	box(sl_built, Vector3(.5, .7, .06), o + Vector3(0, .35, .71), "#8a5a35")
	sph(sl_built, .28, o + Vector3(0, .82, .74), "#d9534f", .5)
	sph(sl_built, .07, o + Vector3(-.3, .82, .74), "#b33d39")
	sph(sl_built, .07, o + Vector3(.3, .82, .74), "#b33d39")
	sl_label = label3d(sl_built, "", o + Vector3(0, 2.1, 0), 34)
	sl_bar_bg = box(sl_built, Vector3(1.5, .05, .1), o + Vector3(0, .03, .95), Color(0, 0, 0, .35))
	sl_bar = box(sl_built, Vector3(1.5, .06, .1), o + Vector3(0, .04, .95), "#ff7a1a")


func garage(parent: Node3D) -> void:
	var o := Vector3(GAR.position.x + 1, 0, GAR.position.y + 1)
	box(parent, Vector3(1.9, .05, 1.9), o + Vector3(0, .025, 0), "#c9c3b5")
	for i in 3:
		box(parent, Vector3(1.6, .01, .04), o + Vector3(0, .055, -.5 + i * .5), "#b0a998")


func person(parent: Node3D, shirt: String, hat: String, apron: bool) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var b := Node3D.new()
	b.name = "body"
	root.add_child(b)
	for x in [-.08, .08]:
		cyl(b, .06, .06, .24, Vector3(x, .12, 0), "#3b4a6b", 8)
	var cap := CapsuleMesh.new()
	cap.radius = .19
	cap.height = .56
	mesh(b, cap, Vector3(0, .5, 0), shirt)
	if apron:
		box(b, Vector3(.3, .34, .03), Vector3(0, .47, .18), "#ffffff")
		box(b, Vector3(.31, .04, .035), Vector3(0, .52, .18), "#e8553d")
		box(b, Vector3(.31, .04, .035), Vector3(0, .42, .18), "#e8553d")
	sph(b, .18, Vector3(0, .93, 0), "#f6c9a0")
	sph(b, .025, Vector3(-.07, .96, .16), "#222222")
	sph(b, .025, Vector3(.07, .96, .16), "#222222")
	if hat == "straw":
		cyl(b, .32, .32, .03, Vector3(0, 1.05, 0), "#f2cd5c", 18)
		cyl(b, .14, .16, .16, Vector3(0, 1.13, 0), "#f2cd5c")
		cyl(b, .165, .165, .04, Vector3(0, 1.08, 0), "#d9534f")
	else:
		sph(b, .19, Vector3(0, 1.0, 0), "#2e86de", .7)
		box(b, Vector3(.22, .03, .16), Vector3(0, 1.0, .2), "#2e86de")
	return root


func machine(parent: Node3D, type: String) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var b := Node3D.new()
	b.name = "body"
	root.add_child(b)
	var col := "#e8553d" if type == "ernter" else "#2e86de"
	box(b, Vector3(.5, .3, .7), Vector3(0, .32, 0), col)
	box(b, Vector3(.36, .28, .3), Vector3(0, .6, -.08), "#bfe6ff")
	box(b, Vector3(.4, .04, .34), Vector3(0, .76, -.08), col)
	for x in [-.29, .29]:
		for z in [-.22, .22]:
			var w := cyl(b, .15, .15, .1, Vector3(x, .15, z), "#333333", 12)
			w.rotation.z = PI / 2
	if type == "ernter":
		box(b, Vector3(.75, .16, .12), Vector3(0, .2, .42), "#ffd36b")
	else:
		box(b, Vector3(.34, .22, .22), Vector3(0, .58, .25), "#8a5a35")
	return root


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
	var lh := .35 if kind == "kuerbis" else .5
	for a in [-.45, 0.0, .45]:
		var l := box(h, Vector3(.05, lh, .05), Vector3(sin(a) * lh * .4, lh / 2, 0), leaf)
		l.rotation.z = -a
	match kind:
		"karotte":
			var c := cyl(h, .13, 0, .3, Vector3(0, -.06, 0), "#ff7a1a", 10)
			e["produce"] = c
		"kuerbis":
			var pmp := sph(h, .25, Vector3(.05, .18, .1), "#9cc95a", .8)
			e["pump"] = pmp
		_:
			var beet := Node3D.new()
			h.add_child(beet)
			sph(beet, .17, Vector3(0, .1, 0), "#f7e6ea")
			sph(beet, .17, Vector3(0, .18, 0), "#d97a9a", .4)
			e["produce"] = beet


func _place_cam(k: float) -> void:
	var tgt := w3(P["pos"])
	tgt.x = clampf(tgt.x, 6.0, C - 6.0)
	tgt.z = clampf(tgt.z, 4.0, R - 3.0)
	# Totzone: Die Kamera fährt erst nach, wenn der Gärtner sich vom Bildmittelpunkt entfernt.
	var d := tgt - cam_focus
	var want := tgt - Vector3(clampf(d.x, -3.0, 3.0), 0, clampf(d.z, -2.0, 2.0))
	cam_focus = cam_focus.lerp(want, k)
	# Die Kamera blickt von schräg oben; das Bild wird nach links verschoben, weil rechts der Laden steht.
	var look := cam_focus + Vector3(2.2, 0, 0)
	cam.position = look + Vector3(0, 12.5, 9.5)
	cam.look_at(look, Vector3.UP)


func _orient(node: Node3D, o: Dictionary, dt: float) -> void:
	var d: Vector2 = o.get("dir", Vector2(0, 1))
	var want := atan2(d.x, d.y)
	node.rotation.y = lerp_angle(node.rotation.y, want, minf(1.0, dt * 12))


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
			h.scale = Vector3.ONE * (0.3 + 0.7 * g)
			h.position.y = .12 + (absf(sin(t * 5 + i)) * .03 if rp else 0.0)
			if e["produce"] != null:
				e["produce"].visible = rp
			if e["pump"] != null:
				e["pump"].material_override = mat("#f39c12" if rp else "#9cc95a")
		e["bar_bg"].visible = has and not rp
		e["bar"].visible = has and not rp
		if has and not rp:
			var bar: MeshInstance3D = e["bar"]
			bar.scale.x = maxf(.04, g)
			bar.position.x = -.36 * (1 - bar.scale.x)
		e["spark"].visible = rp
		if rp:
			e["spark"].position.y = .55 + sin(t * 4 + i) * .08
			e["spark"].scale = Vector3.ONE * (0.7 + 0.5 * absf(sin(t * 6 + i)))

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
	player_node.get_node("body").position.y = absf(sin(P["walk"] * 12)) * .05
	while bot_nodes.size() > bots.size():
		bot_nodes.pop_back().queue_free()
	while bot_nodes.size() < bots.size():
		var b: Dictionary = bots[bot_nodes.size()]
		var parent := player_node.get_parent()
		bot_nodes.append(person(parent, "#2e86de", "cap", false) if b["type"] == "helfer" else machine(parent, b["type"]))
	for j in bots.size():
		var b: Dictionary = bots[j]
		var nd: Node3D = bot_nodes[j]
		nd.position = w3(b["pos"])
		_orient(nd, b, dt)
		var body: Node3D = nd.get_node("body")
		if b["type"] == "helfer":
			body.position.y = absf(sin(b["walk"] * 12)) * .05
		else:
			body.position.y = sin(t * 40) * .015 if b["work"] > 0 else 0.0

	var pc := floori(P["pos"].x / T)
	var pr := floori(P["pos"].y / T)
	cursor.position = Vector3(pc + .5, .135 if plot_at(pc, pr) >= 0 and plot_at(pc, pr) < n else .02, pr + .5)
	target_mark.visible = P["target"] != null
	if P["target"] != null:
		target_mark.position = w3(P["target"]["pos"], .3 + sin(t * 6) * .05)

	# Schwebende Texte
	var parent3 := player_node.get_parent()
	for f in floats:
		if f["node"] == null:
			f["node"] = label3d(parent3, f["txt"], Vector3.ZERO, 40, f["col"])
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
	var keys := _lbl("Klicken: hinlaufen und pflanzen/ernten. Tastatur: Pfeiltasten oder WASD laufen, Leertaste benutzt das Feld unter dir, 1–3 wählt den Samen.", 13, Color("#cfe8cf"))
	keys.position = Vector2(14, 34)
	keys.size = Vector2(856, 20)
	hint_box.add_child(keys)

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
		h = "Klick auf ein [b]braunes Beet[/b], um Karotten zu pflanzen (1 € Samen)."
	elif not S["harvested"]:
		h = "Karotten wachsen in [b]5 Sekunden[/b]. Wenn es funkelt, klick nochmal drauf zum Ernten."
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
