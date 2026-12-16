extends SceneTree
## Schermate: xvfb-run godot --path . --resolution 1920x1080 -s tests/foto.gd -- prova=D passi=40 foto=build/foto/a.png
## altri parametri: pagina=N (regolamento), sopra=diario|finale|personaggio, dopo=secondi, sipario, sel=k, tut=N, replay=secondi, fine
func _init() -> void:
	var par := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		par[kv[0]] = kv[1] if kv.size() > 1 else ""
	var sc = load("res://scenes/main.tscn").instantiate()
	root.add_child(sc)
	await create_timer(0.3).timeout
	if par.has("fine"):
		while sc.m.s.vince == "":
			sc._avanza_prova(50)
		sc.sopra = "finale"
	if par.has("umano"):
		# avanza finché tocca a chi siede qui, con un Turno aperto
		var n := 0
		while n < 400 and sc.m.s.vince == "" and not (sc.m.s.attivo.begins_with(par.umano) and sc.m.s.dec.is_empty() and not sc._chi().ia):
			sc._avanza_prova(1); n += 1
		sc.prossimo = 0.0
	if par.has("ripresa"):   # il menu con una partita da riprendere
		sc._al_menu()
	if par.has("pagina"):
		sc.sopra = "regole"; sc.pagina = int(par.pagina)
	if par.has("sopra"):
		sc.sopra = par.sopra; sc.scegli_pers = 0
	if par.has("zoom"):
		sc.zoom_img = "carte/" + par.zoom; sc.sopra = "zoom"
	if par.has("sel"):
		sc.sel = "k:" + sc.m.pezzo(sc.m.s.attivo).mano[0]
	if par.has("z"):
		sc.z = float(par.z)
	if par.has("tut"):
		var l: Array = Testi.TUTORIAL[sc.tutorial]
		sc.tut = l[int(par.tut)]
	if par.has("replay"):
		sc._avvia_replay(); sc.replay.t = float(par.replay)
	await create_timer(float(par.get("dopo", 0.8))).timeout
	await RenderingServer.frame_post_draw
	var f: String = par.get("foto", "build/foto/foto.png")
	DirAccess.make_dir_recursive_absolute(f.get_base_dir())
	root.get_texture().get_image().save_png(f)
	quit()
