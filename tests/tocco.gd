extends SceneTree
## Prova del tocco sulla mappa: trascinare con un dito, pizzicare con due, staccare le dita senza salti, toccare una Città.
var sc
func tocca(i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = giu
	root.push_input(e, true)
	if i == 0:
		var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT; m.pressed = giu; m.position = p
		root.push_input(m, true)
func muovi(i: int, a: Vector2, b: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = b; e.relative = b - a
	root.push_input(e, true)
	if i == 0:
		var m := InputEventMouseMotion.new(); m.position = b; m.relative = b - a; m.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m, true)
func _init() -> void:
	sc = load("res://scenes/main.tscn").instantiate(); root.add_child(sc)
	await create_timer(0.3).timeout
	sc._ruoli_base("D"); sc._inizia(5)
	await create_timer(0.3).timeout
	var err := 0
	var c: Vector2 = sc.M.get_center()
	# pizzico: due dita che si allontanano
	tocca(0, c - Vector2(60, 0), true); tocca(1, c + Vector2(60, 0), true)
	for k in 12:
		muovi(0, c - Vector2(60 + k * 10, 0), c - Vector2(70 + k * 10, 0)); muovi(1, c + Vector2(60 + k * 10, 0), c + Vector2(70 + k * 10, 0))
	var z1: float = sc.z; var c1: Vector2 = sc.centro
	tocca(1, c + Vector2(180, 0), false)
	for k in 5: muovi(0, c - Vector2(180 + k * 5, 0), c - Vector2(185 + k * 5, 0))
	tocca(0, c - Vector2(205, 0), false)
	await process_frame; await process_frame
	print("zoom ", z1, " salto dopo le dita ", c1.distance_to(sc.centro), " stato n ", sc.m.s.n)
	if z1 < 2.0 or c1.distance_to(sc.centro) > 1.0 or sc.m.s.n != 0: err += 1
	# un dito trascina
	tocca(0, c, true)
	for k in 10: muovi(0, c + Vector2(k * 10, 0), c + Vector2(k * 10 + 10, 0))
	tocca(0, c + Vector2(100, 0), false)
	print("trascinata di ", (sc.centro - c1) * sc._scala())
	if absf(((sc.centro - c1) * sc._scala()).x + 100) > 25: err += 1
	# tocco su una Città illuminata
	sc.z = 1.0; sc._limita()
	await create_timer(1.2).timeout
	var o: Array = sc._opz_mappa()
	print("mosse sulla mappa: ", o.size())
	if o.is_empty(): err += 1
	else:
		var p: Vector2 = sc._a_schermo(sc._citta_pos(o[0].c))
		tocca(0, p, true); tocca(0, p, false)
		await process_frame
		print("dopo il tocco n = ", sc.m.s.n)
		if sc.m.s.n != 1: err += 1
	print("errori: ", err); quit(err)
