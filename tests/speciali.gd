extends SceneTree
## Ogni carta Azione Speciale e ogni azione di personaggio giocate in situazioni costruite apposta.
func _init() -> void:
	var err := 0
	for k in Dati.SPECIALI:
		var sh: bool = k.begins_with("s")
		var ok := 0
		for g in 30:
			var m := Motore.new()
			m.nuova({"var": "sherlock" if sh else "base", "crim": ["moriarty"] if sh else ["naira", "zoltan"], "det": ["zack", "sofia"], "seme": g})
			var n := 0
			while m.s.round < 2 + g % 3 and m.s.vince == "" and n < 500:
				m.esegui(IA.scegli(m)); n += 1
			var sq := "C" if k.begins_with("c") or (sh and int(k.substr(1)) >= 33) else "D"
			while m.s.vince == "" and not (m.s.dec.is_empty() and m.s.fase == sq and m.s.attivo == "" ) and n < 900:
				m.esegui(IA.scegli(m)); n += 1
			if m.s.vince != "": continue
			m.s.spec[sq].m.erase(k); m.s.spec[sq].s.erase(k); m.s.spec[sq].h.erase(k); m.s.spec[sq].h.append(k)
			var l := m.da_attivare().filter(func(e): return e[0] == "P")
			if l.is_empty(): continue
			m.esegui({"t": "attiva", "e": l[0]})
			if m.s.attivo == "": continue
			var o := {"t": "speciale", "k": k}
			if not m.valida(o): continue
			m.esegui(o); ok += 1
			var lim := 0
			while not m.s.dec.is_empty() and lim < 60:
				m.esegui(IA.scegli(m)); lim += 1
			if lim >= 60: print("decisione infinita ", k); err += 1
			for i in m.di_squadra("C"):
				var z: Dictionary = m.s.pers[i]
				if not m.s.cred[str(i)].has("%s|%s" % [z.tac[-2] if z.tac.size() > 1 else "", z.c]): print("cred ", k); err += 1
			if ok == 1: print(k, ": ", m.s.diario.slice(-2).map(func(r): return r.t))
		if ok == 0: print("MAI GIOCABILE ", k); err += 1
	print("errori: ", err)
	quit(err)
