extends SceneTree
var fails := 0
# Headless-Test der Spiellogik: godot --headless --script tests/test_logic.gd

func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.S = m.fresh(); m.claims.fill(null); m.bots.clear()
	var ok := true
	# Karotte pflanzen, 5 s wachsen lassen, ernten
	m.act(m.FC, m.FR, true)
	_check(m.S.plots[0].crop == "karotte" and m.S.money == 9.0, "pflanzen", ok)
	m.update(4.9); _check(not m.ripe(0), "nach 4.9 s noch nicht reif", ok)
	m.update(0.2); _check(m.ripe(0), "nach 5 s reif", ok)
	m.act(m.FC, m.FR, true); _check(m.S.inv.karotte == 1, "ernten", ok)
	m.sell(true); _check(m.S.money == 12.0, "verkaufen 3 €", ok)
	# Erntemaschine kaufen und arbeiten lassen
	m.S.money = 500.0
	m._on_buy("ernter"); _check(m.own("ernter") == 1 and m.bots.size() == 1, "Erntemaschine gekauft", ok)
	m.plant(1, "karotte")
	for i in 400: m.update(0.05)
	_check(m.S.inv.karotte == 1 and m.S.plots[1].crop == "", "Maschine erntet", ok)
	# Schlachtstätte
	m._on_buy("schlacht"); m.S.inv.karotte = 4
	m.feed(); _check(m.S.slQ == 1 and m.plants_n() == 0, "füttern", ok)
	for i in 170: m.update(0.05)
	_check(m.S.inv.fleisch == 1, "Fleisch nach 8 s", ok)
	# Helfer pflanzt und erntet
	m._on_buy("helfer"); m.S.inv.karotte = 0
	for i in 600: m.update(0.05)
	_check(m.S.inv.karotte > 0, "Helfer pflanzt + erntet (%d)" % m.S.inv.karotte, ok)
	# Kürbis 15 s, Rübe 20 s
	m.S.seeds.kuerbis = true; m.bots.clear(); m.claims.fill(null)
	m.S.plots[7].crop = ""; m.plant(7, "kuerbis"); m.update(14.9); _check(not m.ripe(7), "Kürbis nach 14.9 s nicht reif", ok)
	m.update(0.2); _check(m.ripe(7), "Kürbis nach 15 s reif", ok)
	m.save_game(); m.load_game(); _check(m.S.plots[7].crop == "kuerbis" and m.own("schlacht") == 1, "Speichern/Laden", ok)
	print("ALLE TESTS OK" if fails == 0 else "%d FEHLER" % fails)
	quit(1 if fails else 0)

func _check(cond: bool, name: String, ok: bool) -> void:
	if not cond: fails += 1
	print(("OK   " if cond else "FAIL ") + name)
