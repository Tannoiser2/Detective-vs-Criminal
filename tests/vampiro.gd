extends SceneTree
## Darkness of Dracula: partite a caso con controlli. godot --headless --path . -s tests/vampiro.gd
func _init() -> void:
	var err := 0
	var usati := {}
	var vinte := {}
	for g in 400:
		var m: Motore = Vampiro.new()
		var d := ["helsing", "harker", "mina", "seward", "quincey", "holmwood"]
		d.shuffle()
		d = d.slice(0, 4)
		m.nuova({"crim": ["dracula"], "det": d, "notte": d.slice(1, 3), "castello": g % 2 == 0, "ospedali": g % 3 == 0, "seme": g})
		var n := 0
		while m.s.vince == "" and n < 8000:
			var o := m.opzioni()
			if o.is_empty():
				print("BLOCCO ", g, " ", m.s.dec, m.s.attivo); err += 1
				break
			var x: Dictionary = o[randi() % o.size()]
			if randf() < .55:
				var l := o.filter(func(y): return y.t in ["servo", "tana", "trova", "trasfusione", "combatti", "pers", "speciale", "spesca"] or not y.get("no", true))
				if not l.is_empty(): x = l[randi() % l.size()]
			var kk: String = ("dec:" + m.s.dec[0].k) if not m.s.dec.is_empty() else x.t + ":" + str(x.get("f", x.get("m", x.get("k", "") if x.t == "speciale" else "")))
			if kk == "pers:": kk += m.s.pers[int(m.s.attivo.substr(1))].id
			usati[kk] = usati.get(kk, 0) + 1
			m.esegui(x); n += 1
			for e in m.eventi:
				usati["ev:" + e.t] = usati.get("ev:" + e.t, 0) + 1
			m.eventi = []
			if n % 25 == 0:
				m = Motore.per(JSON.parse_string(JSON.stringify(m.s)))
			var z: Dictionary = m.s.pers[0]
			if z.c != "" and z.nas:
				var k: String = "%s|%s" % [z.tac[-2] if z.tac.size() > 1 else "", z.c]
				if not m.s.cred["0"].has(k):
					print("CRED persa ", g, " ", x, " ", k, " ", m.s.diario[-1]); err += 1; m.s.vince = "x"
			for q in m.s.prep:
				if not q.dov.has(q.k): print("SERVO perso ", g, x); err += 1
			var tot: int = m.s.mazzo.size() + m.s.scarti.size() + m.s.pian.D.size() + m.s.prep.size()
			for p in m.s.pers:
				tot += p.mano.size()
				if p.mano.size() > 5: print("MANO ", g, x); err += 1
			if tot != 44: print("CARTE ", tot, " ", g, x, m.s.diario[-1]); err += 1; break
			if m.s.borsa.size() + m.s.rel.size() + m.s.val.size() != 12: print("RELIQUIE ", g, x); err += 1; break
			if m.s.pian.D.size() > 6 and m.s.dec.is_empty(): print("PIAN ", g, x); err += 1
		vinte[m.s.vince] = vinte.get(m.s.vince, 0) + 1
	print("400 partite a caso: ", vinte)
	var ks := usati.keys(); ks.sort()
	for k in ks: printraw(k, "=", usati[k], "  ")
	print("\nerrori: ", err)
	# la mappa del gioco base deve tornare senza il Castello
	var b := Motore.new()
	b.nuova({"crim": ["naira", "zoltan"], "det": ["zack", "sofia"]})
	if Motore.NOMI.size() != 44: print("Castello rimasto"); err += 1
	quit(1 if err else 0)
