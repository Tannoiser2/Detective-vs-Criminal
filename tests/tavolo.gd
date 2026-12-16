extends SceneTree
## Il tavolo in ogni modalità: partite fra IA fino alla fine con i posti in più guidati dallo schermo o dal telefono,
## ripresa da un salvataggio a metà, schermata finale e replay.
func _init() -> void:
	var err := 0
	for modo in [["sei"], ["corona", "sei"], ["lingotti"], ["bracciale"], ["solo"], ["dracula"]]:
		var sc = load("res://scenes/main.tscn").instantiate()
		root.add_child(sc)
		await create_timer(0.2).timeout
		for k in modo:
			if k == "dracula":
				sc.castello = true
				sc.ospedali = true
				sc._cambia_variante("dracula")
			elif k == "solo":
				sc.rf.solo = 6
			elif k == "sei":
				sc.rf.sei = true
				sc.rf.esp = true
			else:
				sc.rf.colpo = k
				sc.rf.fer = true
				sc.rf.ind = true
		if not "dracula" in modo:
			sc._cambia_moduli()
		sc.posti[0] = {"uid": "a", "nome": "Anna"}
		for r in sc.ruoli:
			if r.id == "agente":
				r.tipo = "schermo"; r.nome = "Quinto"
			if r.id == "scagnozzo":
				r.tipo = "tel"; r.posto = 0; r.nome = "Anna"
		sc.velocita = 2
		sc._inizia(77)
		var umani := {}
		var n := 0
		var ripresa := false
		while sc.m.s.vince == "" and n < 6000:
			var ch = sc._chi()
			for u in ch.umani:
				umani[u] = true
			sc._fai(IA.scegli(sc.m, "normale"))
			n += 1
			if n % 40 == 0:
				sc.mostra = {}; sc.strada = {}
				await process_frame
			if n == 120 and not ripresa:
				ripresa = true
				sc.salvata = JSON.parse_string(JSON.stringify(sc._stato_salvato()))
				sc._riprendi()
		sc.sopra = "finale"
		await create_timer(0.2).timeout
		sc._avvia_replay()
		for t in 12:
			sc.replay.t = float(t) * 4.0
			await process_frame
		print(modo, " mosse ", n, " vince ", sc.m.s.vince, " guidano ", umani.keys(), " di ", sc.ctrl.size())
		if sc.m.s.vince == "" or ("sei" in modo and not (umani.has(4) and umani.has(5))): err += 1
		sc.queue_free()
		await process_frame
	print("errori: ", err)
	quit(err)
