extends SceneTree
## Controllo della mappa e partite a caso: godot --headless --path . -s tests/regole.gd
func _init() -> void:
	var m := Motore.new()
	var err := 0
	var att := func(da, voluti):
		m.nuova({"crim": ["naira", "zoltan"], "det": ["zack", "sofia"]})
		var r := {}
		for q in m.percorsi(da):
			r[q.d] = true
		var l := r.keys()
		l.sort()
		voluti.sort()
		if l != voluti:
			print("ERRORE ", da, " -> ", l, " invece di ", voluti)
			err += 1
	# esempi del regolamento: Belgrado (es. 1), Bruxelles (es. 3), Edimburgo
	att.call("belgrado", ["sofia", "istanbul", "venezia", "milano", "parigi", "budapest", "vienna", "sarajevo", "bucarest"])
	att.call("bruxelles", ["amsterdam", "parigi", "calais", "bordeaux", "francoforte", "monaco", "zurigo", "berlino"])
	att.call("edimburgo", ["liverpool", "londra", "dublino", "amsterdam", "oslo"])
	# carte Area: aree collegate stampate sulle carte
	var sa := func(a, l):
		var x: Array = Motore.AREE_COLL[a].duplicate()
		x.sort(); l.sort()
		if x != l:
			print("AREA ", a, " ", x, " / ", l); err += 1
	sa.call("iber", ["fran", "brit"])
	sa.call("nord", ["russ", "germ", "brit"])
	sa.call("russ", ["nord", "germ", "otto"])
	sa.call("ital", ["fran", "germ", "aust", "otto"])
	sa.call("otto", ["russ", "aust", "ital"])
	sa.call("brit", ["fran", "nord", "iber"])
	sa.call("aust", ["germ", "ital", "otto"])
	sa.call("fran", ["brit", "iber", "ital", "germ"])
	sa.call("germ", ["nord", "russ", "fran", "aust", "ital"])
	print("mappa: ", "ok" if err == 0 else "%d errori" % err)
	var vinte := {}
	var usati := {}
	var t0 := Time.get_ticks_msec()
	for g in 450:
		# le ultime 150 sono nella variante per due (Azioni e mano in comune)
		var due := g >= 300
		m = Motore.new()
		var sh := g % 2 == 1 and not due
		var tutti_d := ["zack", "sofia", "naira", "zoltan", "eva", "irene", "sherlock", "watson", "mycroft", "lestrade"]
		var tutti_c := ["zack", "sofia", "naira", "zoltan", "dimitriy", "irene", "moriarty"]
		tutti_c.shuffle()
		var c := ["moriarty"] if sh else tutti_c.slice(0, 2)
		var d := tutti_d.filter(func(x): return not x in c)
		d.shuffle()
		m.nuova({"var": "sherlock" if sh else "base", "due": due, "crim": c, "det": d.slice(0, 2), "seme": g, "tesori": 5 if g % 10 == 0 else 3})
		var n := 0
		while m.s.vince == "" and n < 6000:
			var o := m.opzioni()
			if o.is_empty():
				print("BLOCCO partita ", g, " ", m.s.dec, " ", m.s.attivo); err += 1
				break
			# la verità deve sempre restare possibile per i Detective, e le carte non devono sparire
			var x: Dictionary = o[randi() % o.size()]
			if x.t == "fine" and randf() < .7:
				x = o[randi() % o.size()]
			if not m.s.dec.is_empty():
				usati["dec:" + m.s.dec[0].k] = usati.get("dec:" + m.s.dec[0].k, 0) + 1
			else:
				var kk: String = x.t + ":" + str(x.get("k", "") if x.t == "speciale" else x.get("f", ""))
				usati[kk] = usati.get(kk, 0) + 1
			if x.t == "pers":
				var q: String = m.s.pers[int(m.s.attivo.substr(1))].id
				usati["pers:" + q] = usati.get("pers:" + q, 0) + 1
			m.esegui(x)
			n += 1
			for i in m.di_squadra("C"):
				if m.s.pers[i].c != "" and m.s.cred.has(str(i)):
					var z: Dictionary = m.s.pers[i]
					var k: String = "%s|%s" % [z.tac[-2] if z.tac.size() > 1 else "", z.c]
					if not m.s.cred[str(i)].has(k):
						print("CRED persa ", g, " n", n, " ", x, " ", k, " ", m.s.diario[-1]); err += 1
						m.s.vince = "x"
			var tot: int = m.s.mazzo.size() + m.s.scarti.size() + m.s.pian.C.size() + m.s.pian.D.size() + (1 if m.s.bomba != "" else 0)
			if n % 25 == 0:
				# salvataggio e ripresa: le mani in comune devono restare collegate
				var m3 := Motore.new()
				m3.carica(JSON.parse_string(JSON.stringify(m.s)))
				m = m3
			if due:
				for sq in ["C", "D"]:
					var pp := m.di_squadra(sq)
					if not is_same(m.s.pers[pp[0]].mano, m.s.pers[pp[1]].mano):
						print("MANI divise ", g, x); err += 1
				if m.s.attivo.begins_with("P") and m.fatte(m.s.attivo) > 4:
					print("TROPPE AZIONI ", g, x); err += 1
			for p in (m.mani("C") + m.mani("D")).map(func(i): return m.s.pers[i]):
				tot += p.mano.size()
				if p.mano.size() > 5:
					print("MANO >5 ", g, x); err += 1
			if tot != 44:
				print("CARTE ", tot, " ", g, " ", x, " ", m.s.dec); err += 1
				break
			JSON.stringify(m.s)
		vinte[m.s.vince] = vinte.get(m.s.vince, 0) + 1
	print("450 partite a caso (150 in due): ", vinte, " in ", Time.get_ticks_msec() - t0, " ms")
	for k in Dati.SPECIALI:
		if not usati.has("speciale:" + k):
			print("speciale mai usata: ", k)
	for k in Dati.PERS:
		if not usati.has("pers:" + k):
			print("azione personaggio mai usata: ", k)
	var ks := usati.keys(); ks.sort()
	print(ks.filter(func(k): return k.begins_with("dec") or not k.begins_with("sp")))
	print("errori: ", err)
	quit(1 if err else 0)
