extends SceneTree
## Partite automatiche fra IA: godot --headless --path . -s tests/sim.gd -- n=100 var=base c=normale d=normale
func _init() -> void:
	var par := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		par[kv[0]] = kv[1] if kv.size() > 1 else ""
	var n := int(par.get("n", 12 if par.has("corto") else 60))
	var err := 0
	for va in ([par["var"]] if par.has("var") else ["base", "sherlock"]):
		var v := {"C": 0, "D": 0}
		var round := 0
		var rub := 0
		var t0 := Time.get_ticks_msec()
		var scop := 0
		for g in n:
			var m := Motore.new()
			var c: Array = ["zack", "sofia", "naira", "zoltan", "dimitriy", "irene"]
			c.shuffle()
			c = ["moriarty"] if va == "sherlock" else c.slice(0, 2)
			var d: Array = ["zack", "sofia", "naira", "zoltan", "eva", "irene", "sherlock", "watson", "mycroft", "lestrade"].filter(func(x): return not x in c)
			d.shuffle()
			m.nuova({"var": va, "due": par.has("due"), "crim": c, "det": d.slice(0, 2), "seme": g + int(par.get("seme", 0))})
			var k := 0
			while m.s.vince == "" and k < 5000:
				var t := m.chi_tocca()
				var o := IA.scegli(m, par.get("c" if t.sq == "C" else "d", "normale"))
				if o.is_empty():
					print("BLOCCO ", m.s.dec); err += 1
					break
				if par.has("log"):
					print("   ", m.s.attivo, " ", o)
				m.eventi = []
				m.esegui(o)
				for e in m.eventi:
					if e.t == "scoperto": scop += 1
				k += 1
			if par.has("diario"):
				for r in m.s.diario: print(r.r, " ", r.t)
			if m.s.vince == "":
				err += 1
				print("partita infinita ", g)
				continue
			v[m.s.vince] += 1
			round += m.s.round
			rub += m.s.rubati.size() if va == "base" else m.s.tens.size()
		print("%s: Criminali %d, Detective %d | round medi %.1f | furti/Aree medi %.2f | scoperti %.1f | %d ms a partita" % [va, v.C, v.D, float(round) / n, float(rub) / n, float(scop) / n, (Time.get_ticks_msec() - t0) / n])
	quit(1 if err else 0)
