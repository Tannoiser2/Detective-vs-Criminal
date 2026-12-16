extends SceneTree
## Rain & Fog: esempi del regolamento e partite a caso con ogni combinazione di moduli.
## godot --headless --path . -s tests/pioggia.gd
var err := 0

func _ord(l: Array) -> Array:
	var r := l.duplicate(); r.sort(); return r

func _uguali(che: String, a: Array, b: Array) -> void:
	if _ord(a) != _ord(b):
		print("ERRORE ", che, ": ", _ord(a), " invece di ", _ord(b)); err += 1

func _init() -> void:
	var m := Motore.new()
	# Esempio 1: Posto di Blocco fra Venezia e Belgrado, Naira va da Sofia a Milano
	m.nuova({"crim": ["naira", "zoltan"], "det": ["zack", "eva"], "rf": {"esp": true}})
	m.s.dec = []
	for z in m.s.ag + m.s.sc + m.s.pers: z.c = ""
	m.s.pers[0].c = "sofia"; m.s.pers[0].tac = ["sofia"]; m.s.cred["0"] = {"|sofia": 1.0}
	m.s.blocchi = ["belgrado|venezia"]
	m._muovi("P0", "milano")
	# il libretto conta anche Sofia e Belgrado, da cui il Criminale era partito o passato: qui sono escluse perché
	# la mossa attraversa per forza il blocco
	print("esempio 1, Città possibili: ", m.segnalini(0), " blocchi rimasti ", m.s.blocchi)
	# Esempi 4 e 5 (solitario)
	m = Motore.new()
	m.nuova({"crim": ["zack", "naira"], "det": [], "rf": {"solo": 6}})
	m.s.dec = []
	for z in m.s.ag + m.s.pers: z.c = ""
	m.s.ag[0].c = "londra"
	m.s.pers[0].c = "edimburgo"; m.s.pers[0].tac = ["edimburgo"]; m.s.cred["0"] = {"|edimburgo": 1.0}
	m._muovi("P0", "amsterdam")
	_uguali("esempio 4a", m.segnalini(0), ["dublino", "liverpool", "amsterdam", "oslo"])
	m.s.pers[0].mano = ["parigi"]
	m._gioca(0, {"k": "parigi", "f": "carrozza", "c": "amburgo"})
	print("esempio 4b: ", _ord(m.segnalini(0)))
	m.s.ag[0].c = "berlino"; m.s.seg = {}
	m._muovi("P0", "varsavia")
	print("esempio 5: ", _ord(m.segnalini(0)))
	var tutti := Dati.PERS.keys()
	var usati := {}
	var vinte := {}
	for g in 900:
		m = Motore.new()
		var c: Array = tutti.filter(func(x): return "C" in Dati.PERS[x][2]); c.shuffle(); c = c.slice(0, 2)
		var d: Array = tutti.filter(func(x): return "D" in Dati.PERS[x][2] and not x in c); d.shuffle()
		var rf := {"esp": randf() < .5, "sei": randf() < .3, "fer": randf() < .5, "ind": randf() < .5, "colpo": ["", "corona", "lingotti", "bracciale"][g % 4], "solo": 0}
		if g % 5 == 4:
			rf.solo = 5 + randi() % 4
		var sh := g >= 600   # Fan Made: Esperti e Ferite con Sherlock Holmes (gli altri moduli vanno ignorati)
		if sh:
			c = ["moriarty"]
			d = tutti.filter(func(x): return "D" in Dati.PERS[x][2]); d.shuffle()
			rf.esp = g % 3 != 0
			rf.fer = g % 3 != 1
		m.nuova({"var": "sherlock" if sh else "base", "rf": rf, "due": g % 7 == 0, "crim": c, "det": d.slice(0, 2), "seme": g, "tesori": 3})
		if sh and (m.rf("ind") or m.rf("sei") or m.rf("colpo") != "" or m.solo() or m.rf("esp") != rf.esp or m.rf("fer") != rf.fer):
			print("MODULI ", m.s.rf); err += 1
		var n := 0
		while m.s.vince == "" and n < 8000:
			var o := m.opzioni()
			if o.is_empty():
				print("BLOCCO ", g, " ", m.s.dec, m.s.attivo); err += 1
				break
			var x: Dictionary = o[randi() % o.size()]
			if randf() < .6:
				var l := o.filter(func(y): return y.t in ["piano", "colpo", "trova", "indizio", "cura", "blocco", "spostaind", "promuovi", "chiama", "info", "pers"] or y.get("f", "") == "recluta")
				if not l.is_empty(): x = l[randi() % l.size()]
			var kk: String = ("dec:" + m.s.dec[0].k) if not m.s.dec.is_empty() else x.t + ":" + x.get("f", "")
			if kk == "pers:": kk += m.s.pers[int(m.s.attivo.substr(1))].id
			usati[kk] = usati.get(kk, 0) + 1
			m.esegui(x); n += 1
			if n % 25 == 0:
				var m3 := Motore.new(); m3.carica(JSON.parse_string(JSON.stringify(m.s))); m = m3
			for i in m.di_squadra("C"):
				var z: Dictionary = m.s.pers[i]
				if z.c != "" and m.s.cred.has(str(i)):
					if not m.dove(i).has(z.c):
						print("CRED persa ", g, " ", rf, " ", x, " ", z.c, " ", m.s.diario[-1]); err += 1; m.s.vince = "x"
				if m.solo() and z.nas and not m.segnalini(i).is_empty() and not z.c in m.segnalini(i):
					# può succedere solo se un Agente sta nella sua stessa Area (carte Area) o dopo un'Azione Speciale
					usati["segnalini senza il vero"] = usati.get("segnalini senza il vero", 0) + 1
			var tot: int = m.s.mazzo.size() + m.s.scarti.size() + m.s.pian.C.size() + m.s.pian.D.size()
			for p in m.mani("C") + m.mani("D"):
				tot += m.s.pers[p].mano.size()
				if m.s.pers[p].mano.size() + m.ferite(p) > 5 or m.ferite(p) < 0:
					print("MANO ", g, x, m.s.pers[p]); err += 1
			if tot + (1 if m.s.bomba != "" else 0) != 44:
				print("CARTE ", tot, " ", g, x); err += 1; break
			if m.in_gioco("A").size() > (8 if m.solo() else 4) or m.in_gioco("S").size() > 2 or m.s.blocchi.size() > 5:
				print("PEZZI ", g, x); err += 1
		vinte[m.s.vince] = vinte.get(m.s.vince, 0) + 1
	print("900 partite a caso: ", vinte)
	var ks := usati.keys(); ks.sort()
	for k in ks: printraw(k, "=", usati[k], "  ")
	print("\nerrori: ", err)
	quit(1 if err else 0)
