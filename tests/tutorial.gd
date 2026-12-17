extends SceneTree
## I tutorial giocati da soli: ogni riquadro viene letto e le mosse le fa l'IA. Elenca i passi comparsi.
func _init() -> void:
	var err := 0
	var chi := Array(OS.get_cmdline_user_args())
	for sq in (chi if not chi.is_empty() else ["D", "C", "2", "R", "S", "H", "M", "V", "W"]):
		var sc = load("res://scenes/main.tscn").instantiate()
		root.add_child(sc)
		await create_timer(0.2).timeout
		sc.velocita = 2
		sc._inizia_tutorial(sq)
		var visti := []
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 240000:
			await process_frame
			if not sc.tut.is_empty():
				visti.append("%s (R%d)" % [sc.tut.id, sc.m.s.round])
				sc.tut_visti[sc.tut.id] = true
				sc.tut = {}
				sc.prossimo = 0.0
				continue
			if sc.m.s.vince != "":
				await create_timer(0.6).timeout
				if not sc.tut.is_empty():
					visti.append(sc.tut.id)
				break
			sc.prossimo = minf(sc.prossimo, sc._ora() + 0.02)
			sc.mostra = {}; sc.strada = {}
			if sc._posso():
				# un giocatore vero ci mette un po': intanto compare il passo giusto
				for i in 3:
					await process_frame
				if not sc.tut.is_empty():
					continue
				sc._fai(IA.scegli(sc.m, "normale"))
		print(sq, ": vince ", sc.m.s.vince, " round ", sc.m.s.round, " passi ", visti.size(), "/", Testi.TUTORIAL[sq].size(), " ", visti)
		if sc.m.s.vince == "": err += 1
		sc.queue_free()
		await process_frame
	quit(err)
