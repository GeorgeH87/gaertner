extends Node2D
## Gärtner & Metzger – Godot-Version des HTML-Prototyps.
## Alles (Spiellogik, Zeichnen, Oberfläche) steckt bewusst in diesem einen Skript,
## damit der Prototyp leicht zu lesen und zu ändern ist.

const T := 48
const C := 18
const R := 12
const W := C * T
const H := R * T
const FC := 5
const FR := 2
const FW := 8
const FH := 8
const SAVE_PATH := "user://gaertner-v1.json"
const WORLD_POS := Vector2(26, 74)

const CROPS := {
	"karotte": {"name": "Karotte", "seed": 1, "dur": 5.0, "unlock": 0, "info": "5 s · 3 €"},
	"kuerbis": {"name": "Kürbis", "seed": 4, "dur": 15.0, "unlock": 25, "info": "15 s · 14 €"},
	"ruebe": {"name": "Zuckerrübe", "seed": 3, "dur": 20.0, "unlock": 50, "info": "20 s · 2 Zucker"},
}
const ORDER := ["karotte", "kuerbis", "ruebe"]
const PRICE := {"karotte": 3, "kuerbis": 14, "zucker": 5, "fleisch": 20}
const MARKET := Rect2i(1, 5, 2, 2)
const SL := Rect2i(15, 2, 2, 2)
const GAR := Rect2i(15, 8, 2, 2)
const HOUSE := Rect2i(0, 0, 3, 3)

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

const MHOME := [Vector2(15.5, 8.5), Vector2(16.5, 8.5), Vector2(15.5, 9.5), Vector2(16.5, 9.5), Vector2(14.5, 9.5)]
const HHOME := [Vector2(3.5, 1.5), Vector2(3.5, 2.5), Vector2(3.5, 3.5), Vector2(2.5, 3.5)]
const TREES := [Vector2i(4, 0), Vector2i(8, 0), Vector2i(11, 0), Vector2i(14, 0), Vector2i(17, 0), Vector2i(17, 5), Vector2i(0, 9), Vector2i(0, 11), Vector2i(5, 11), Vector2i(9, 11), Vector2i(13, 11), Vector2i(17, 11)]

# Farben
const ACC := Color("#ff7a1a")
const ACC2 := Color("#fff1e4")
const INK := Color("#1d2a1f")
const SOFT := Color("#5b6b5c")
const LINE := Color("#e2e8df")

var S := {}
var claims: Array = []
var P := {"pos": Vector2(3.5 * T, 6.5 * T), "face": 1, "target": null, "walk": 0.0, "inM": false}
var bots: Array = []
var floats: Array = []
var flowers: Array = []

var wd: Node2D
var font_r: Font
var font_b: Font
var _sb_cache := {}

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
			for p in S["plots"]:
				p["c"] = int(p["c"])
				p["r"] = int(p["r"])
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
	floats.append({"pos": pos, "txt": txt, "col": col, "life": 1.3})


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
			bots.append({"type": type, "pos": home, "home": home, "tgt": -1, "work": 0.0, "face": 1, "walk": 0.0})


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
	o["walk"] += dt
	return false


# ---------------------------------------------------------------- Ablauf

func _ready() -> void:
	font_r = _make_font(400)
	font_b = _make_font(600)
	for i in 40:
		flowers.append([Vector2((i * 197 % C) * T + (i * 37 % 40) + 4, (i * 113 % R) * T + (i * 53 % 40) + 4), [Color.WHITE, Color("#ffd84d"), Color("#ff8fb1")][i % 3]])
	load_game()
	sync_bots()
	wd = Node2D.new()
	wd.position = WORLD_POS
	add_child(wd)
	wd.draw.connect(_draw_world)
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
		var lp := wd.get_local_mouse_position()
		var c := floori(lp.x / T)
		var r := floori(lp.y / T)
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
	wd.queue_redraw()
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
		f["pos"].y -= 28 * dt
	floats = floats.filter(func(f): return f["life"] > 0)


# ---------------------------------------------------------------- Zeichnen

func _sb(col: Color, r: float) -> StyleBoxFlat:
	var key := col.to_html() + str(r)
	if not _sb_cache.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(r))
		sb.anti_aliasing = true
		sb.corner_detail = 6
		_sb_cache[key] = sb
	return _sb_cache[key]


func rr(x: float, y: float, w: float, h: float, r: float, col) -> void:
	wd.draw_style_box(_sb(Color(col), r), Rect2(x, y, w, h))


func circ(x: float, y: float, r: float, col) -> void:
	wd.draw_circle(Vector2(x, y), r, Color(col), true, -1.0, true)


func ell(x: float, y: float, rx: float, ry: float, col) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(x + cos(a) * rx, y + sin(a) * ry))
	wd.draw_colored_polygon(pts, Color(col))


func tri(a: Vector2, b: Vector2, c: Vector2, col) -> void:
	wd.draw_colored_polygon(PackedVector2Array([a, b, c]), Color(col))


func fill(x: float, y: float, w: float, h: float, col) -> void:
	wd.draw_rect(Rect2(x, y, w, h), Color(col))


func label(t: String, x: float, y: float, size := 13, col := Color.WHITE, alpha := 1.0) -> void:
	var p := Vector2(x - 150, y)
	wd.draw_string_outline(font_b, p, t, HORIZONTAL_ALIGNMENT_CENTER, 300, size, 5, Color(0, 0, 0, 0.45 * alpha))
	wd.draw_string(font_b, p, t, HORIZONTAL_ALIGNMENT_CENTER, 300, size, Color(col, alpha))


func free_cell(c: int, r: int) -> bool:
	var cell := Vector2i(c, r)
	return plot_at(c, r) < 0 and not HOUSE.has_point(cell) and not MARKET.has_point(cell) and not SL.has_point(cell) and not GAR.has_point(cell) and c != 3 and r != 10 and c != 14


func _draw_world() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	rr(-10, -10, W + 20, H + 92, 20, "#1f5a2c")
	ground()
	house()
	market()
	garage()
	slaughter()
	for i in S["plots"].size():
		draw_plot(i, t)
	var pc := floori(P["pos"].x / T)
	var pr := floori(P["pos"].y / T)
	wd.draw_rect(Rect2(pc * T + 1, pr * T + 1, T - 2, T - 2), Color(1, 1, 1, .6), false, 2.0)
	if P["target"] != null:
		circ(P["target"]["pos"].x, P["target"]["pos"].y, 5, Color(1, 1, 1, .53))
	var ents := []
	for b in bots:
		ents.append([b["pos"].y, b])
	ents.append([P["pos"].y, P])
	for tr in TREES:
		ents.append([(tr.y + .5) * T, tr])
	ents.sort_custom(func(a, b): return a[0] < b[0])
	for e in ents:
		var o = e[1]
		if o is Vector2i:
			tree(o.x, o.y)
		elif is_same(o, P):
			person(P, "#3d9b4f", "straw", true)
		elif o["type"] == "helfer":
			person(o, "#2e86de", "cap", false)
		else:
			machine(o)
	for f in floats:
		var a: float = minf(1.0, f["life"] * 1.5)
		label(f["txt"], f["pos"].x, f["pos"].y, 15, f["col"], a)


func ground() -> void:
	fill(0, 0, W, H, "#8fd16a")
	for r in R:
		for c in C:
			if (r + c) % 2:
				fill(c * T, r * T, T, T, "#86c962")
	var path := Color("#e6c88c")
	fill(3 * T + 8, 3 * T, T - 16, 8 * T - 8, path)
	fill(3 * T + 8, 10 * T + 8, 12 * T, T - 16, path)
	fill(14 * T + 8, 4 * T, T - 16, 7 * T, path)
	fill(3 * T, 6 * T + 8, 2 * T, T - 16, path)
	for f in flowers:
		var p: Vector2 = f[0]
		if free_cell(floori(p.x / T), floori(p.y / T)):
			circ(p.x, p.y, 2.5, f[1])


func house() -> void:
	var x := HOUSE.position.x * T + 8.0
	var y := HOUSE.position.y * T + 30.0
	var w := 3.0 * T - 16
	rr(x, y + 30, w, 70, 6, "#f4e3c3")
	tri(Vector2(x - 10, y + 36), Vector2(x + w / 2, y - 10), Vector2(x + w + 10, y + 36), "#d9534f")
	rr(x + 52, y + 58, 28, 42, 4, "#8a5a35")
	rr(x + 12, y + 50, 26, 22, 4, "#9fd8ff")
	rr(x + 96, y + 50, 24, 22, 4, "#9fd8ff")


func market() -> void:
	var x := MARKET.position.x * T + 4.0
	var y := MARKET.position.y * T + 6.0
	var w := 2.0 * T - 8
	rr(x, y + 30, w, 56, 6, "#b07a45")
	for i in 5:
		fill(x + i * w / 5, y, w / 5, 26, "#ffffff" if i % 2 else "#e8553d")
	fill(x, y + 26, 4, 60, "#8a5a35")
	fill(x + w - 4, y + 26, 4, 60, "#8a5a35")
	circ(x + 22, y + 44, 7, "#ff7a1a")
	circ(x + 36, y + 46, 7, "#ff8f3a")
	circ(x + 58, y + 44, 9, "#f39c12")
	label("Markt", x + w / 2, y + 76)


func slaughter() -> void:
	var x := SL.position.x * T + 4.0
	var y := SL.position.y * T + 4.0
	var w := 2.0 * T - 8
	var h := 2.0 * T - 8
	if not own("schlacht"):
		var dc := Color(1, 1, 1, .67)
		wd.draw_dashed_line(Vector2(x, y), Vector2(x + w, y), dc, 2, 6)
		wd.draw_dashed_line(Vector2(x + w, y), Vector2(x + w, y + h), dc, 2, 6)
		wd.draw_dashed_line(Vector2(x + w, y + h), Vector2(x, y + h), dc, 2, 6)
		wd.draw_dashed_line(Vector2(x, y + h), Vector2(x, y), dc, 2, 6)
		rr(x + w / 2 - 3, y + 30, 6, 40, 2, "#8a5a35")
		rr(x + 8, y + 14, w - 16, 26, 4, "#c99a62")
		label("Schlachtstätte", x + w / 2, y + 31, 11)
		label("60 €", x + w / 2, y + h - 6)
		return
	rr(x, y + 22, w, h - 22, 6, "#f6f6f2")
	tri(Vector2(x - 6, y + 26), Vector2(x + w / 2, y - 4), Vector2(x + w + 6, y + 26), "#b5523b")
	rr(x + 30, y + 50, 28, h - 50, 3, "#8a5a35")
	ell(x + w / 2, y + 36, 14, 6, "#d9534f")
	circ(x + w / 2 - 14, y + 36, 3, "#b33d39")
	circ(x + w / 2 + 14, y + 36, 3, "#b33d39")
	if S["slQ"] > 0:
		var dur := 4.0 if own("messer") else 8.0
		rr(x, y + h + 2, w, 6, 3, Color(0, 0, 0, .27))
		rr(x, y + h + 2, maxf(6, w * S["slT"] / dur), 6, 3, "#ff7a1a")
		label("%d im Gang" % S["slQ"], x + w / 2, y + h - 4, 11)


func garage() -> void:
	var x := GAR.position.x * T + 2.0
	var y := GAR.position.y * T + 2.0
	rr(x, y, 2 * T - 4, 2 * T - 4, 8, "#c9c3b5")
	for i in range(1, 4):
		wd.draw_line(Vector2(x + 6, y + i * 23), Vector2(x + 2 * T - 10, y + i * 23), Color("#b0a998"), 2)


func tree(c: int, r: int) -> void:
	var x := (c + .5) * T
	var y := (r + .5) * T
	ell(x, y + 16, 16, 5, Color(0, 0, 0, .13))
	rr(x - 4, y, 8, 18, 3, "#8a5a35")
	circ(x, y - 4, 17, "#3d9b4f")
	circ(x - 7, y - 9, 9, "#4fb35f")


func leaf(cx: float, cy: float, len: float, col: String) -> void:
	for a in [-.5, 0.0, .5]:
		wd.draw_line(Vector2(cx, cy), Vector2(cx + sin(a) * len, cy - cos(a) * len), Color(col), 4, true)


func draw_plot(i: int, t: float) -> void:
	var p: Dictionary = S["plots"][i]
	var x: float = p["c"] * T
	var y: float = p["r"] * T
	var n := fields()
	if i >= n:
		if i < n + 8:
			var dc := Color(1, 1, 1, .47)
			var a := Vector2(x + 5, y + 5)
			var s := T - 10.0
			wd.draw_dashed_line(a, a + Vector2(s, 0), dc, 1.5, 4)
			wd.draw_dashed_line(a + Vector2(s, 0), a + Vector2(s, s), dc, 1.5, 4)
			wd.draw_dashed_line(a + Vector2(s, s), a + Vector2(0, s), dc, 1.5, 4)
			wd.draw_dashed_line(a + Vector2(0, s), a, dc, 1.5, 4)
		return
	rr(x + 3, y + 3, T - 6, T - 6, 7, "#8a5a35")
	for k in range(1, 4):
		wd.draw_line(Vector2(x + 9, y + k * 12), Vector2(x + T - 9, y + k * 12), Color("#76492a"), 2)
	if p["crop"] == "":
		return
	var g: float = minf(1.0, p["t"] / p["dur"])
	var cx := x + T / 2.0
	var rp := g >= 1.0
	var b := sin(t * 6 + i) * 1.5 if rp else 0.0
	var cy := y + T / 2.0 + 6 + b
	match p["crop"]:
		"karotte":
			leaf(cx, cy, 5 + 11 * g, "#3d9b4f")
			if rp:
				tri(Vector2(cx - 8, cy), Vector2(cx + 8, cy), Vector2(cx, cy + 14), "#ff7a1a")
		"kuerbis":
			leaf(cx, cy, 4 + 6 * g, "#3d9b4f")
			var rad := 3 + 11 * g
			circ(cx + 3, cy + 2, rad, "#f39c12" if rp else "#9cc95a")
			if rad > 6:
				wd.draw_line(Vector2(cx + 3, cy + 2 - rad), Vector2(cx + 3, cy + 2 + rad), Color(0, 0, 0, .13), 2)
		_:
			leaf(cx, cy, 5 + 12 * g, "#2f8a43")
			if rp:
				ell(cx, cy + 6, 8, 9, "#f7e6ea")
				ell(cx, cy + 3, 8, 4, "#d97a9a")
	if not rp:
		rr(x + 8, y + T - 10, T - 16, 5, 2, Color(0, 0, 0, .27))
		rr(x + 8, y + T - 10, maxf(4, (T - 16) * g), 5, 2, "#ffd36b")
	else:
		var s := absf(sin(t * 4 + i))
		circ(x + T - 10, y + 10, 2 + 2 * s, "#fff6a8")


func person(o: Dictionary, shirt: String, hat: String, apron: bool) -> void:
	wd.draw_set_transform(o["pos"], 0, Vector2(1.35, 1.35))
	var f: int = o["face"]
	var bob := absf(sin(o["walk"] * 12)) * 2
	ell(0, 14, 13, 5, Color(0, 0, 0, .2))
	rr(-9, -2 - bob, 18, 18, 6, shirt)
	if apron:
		rr(-7, -bob, 14, 15, 4, "#ffffff")
		fill(-7, 4 - bob, 14, 2, "#e8553d")
		fill(-7, 9 - bob, 14, 2, "#e8553d")
	circ(0, -11 - bob, 10, "#f6c9a0")
	circ(3 * f, -12 - bob, 1.6, "#222222")
	circ(7 * f, -12 - bob, 1.6, "#222222")
	if hat == "straw":
		ell(0, -17 - bob, 15, 5, "#f2cd5c")
		rr(-8, -26 - bob, 16, 10, 5, "#f2cd5c")
		fill(-8, -20 - bob, 16, 3, "#d9534f")
	else:
		ell(0, -18 - bob, 11, 7, "#2e86de")
		ell(8 * f, -15 - bob, 7, 3, "#2e86de")
	wd.draw_set_transform(Vector2.ZERO)


func machine(b: Dictionary) -> void:
	var col := "#e8553d" if b["type"] == "ernter" else "#2e86de"
	var sh := sin(Time.get_ticks_msec() / 30.0) * 1.5 if b["work"] > 0 else 0.0
	var f: int = b["face"]
	wd.draw_set_transform(b["pos"], 0, Vector2(1.2, 1.2))
	ell(0, 14, 18, 5, Color(0, 0, 0, .2))
	circ(-10, 9, 7, "#333333")
	circ(10, 9, 7, "#333333")
	circ(-10, 9, 3, "#999999")
	circ(10, 9, 3, "#999999")
	rr(-15, -10 + sh, 30, 20, 6, col)
	rr(-6, -20 + sh, 14, 12, 3, "#bfe6ff")
	if b["type"] == "ernter":
		fill(15 * f - (6 if f < 0 else 0), -4 + sh, 6, 14, "#ffd36b")
	else:
		rr(-14, -18 + sh, 10, 10, 2, "#8a5a35")
	wd.draw_set_transform(Vector2.ZERO)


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

	var title := _lbl("Gärtner & Metzger", 38, Color.WHITE, font_b)
	title.position = Vector2(18, 10)
	root.add_child(title)
	var sub := _lbl("Pflanzen, ernten, verkaufen, Maschinen kaufen. Godot-Version.", 16, Color(1, 1, 1, .9))
	sub.position = Vector2(380, 26)
	root.add_child(sub)

	ui_hint = RichTextLabel.new()
	ui_hint.bbcode_enabled = true
	ui_hint.fit_content = true
	ui_hint.scroll_active = false
	ui_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_hint.position = WORLD_POS + Vector2(2, H + 8)
	ui_hint.size = Vector2(W - 4, 30)
	ui_hint.add_theme_font_override("bold_font", font_b)
	ui_hint.add_theme_font_size_override("normal_font_size", 16)
	ui_hint.add_theme_font_size_override("bold_font_size", 16)
	root.add_child(ui_hint)
	var keys := _lbl("Klicken: hinlaufen und pflanzen/ernten. Tastatur: Pfeiltasten oder WASD laufen, Leertaste benutzt das Feld unter dir, 1–3 wählt den Samen.", 13, Color("#cfe8cf"))
	keys.position = WORLD_POS + Vector2(2, H + 40)
	keys.size = Vector2(W - 4, 30)
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(keys)

	var side := Panel.new()
	side.position = Vector2(916, 64)
	side.size = Vector2(308, 666)
	side.add_theme_stylebox_override("panel", _style(Color.WHITE, 20))
	root.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 12)
	scroll.size = Vector2(284, 642)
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
	P["pos"] = Vector2(3.5 * T, 6.5 * T)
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
		h = "Kauf die [b]Schlachtstätte[/b] rechts oben: Aus 4 Pflanzen wird 1 Fleisch (20 €)."
	elif not S["seeds"].get("ruebe", false):
		h = "Mit [b]Zuckerrüben[/b] bekommst du Zucker."
	elif not own("helfer"):
		h = "Ein [b]Helfer-Gärtner[/b] pflanzt und erntet für dich."
	else:
		h = "Deine Farm läuft! Kauf mehr Beete, Maschinen und Werkzeuge."
	h = h.replace("[b]", "[b][color=#ffd36b]").replace("[/b]", "[/color][/b]")
	if ui_hint.text != h:
		ui_hint.text = h
