extends Control
## Il tavolo di Detectives vs Criminals: mappa con zoom e spostamento (mouse e tocco), schede, carte e comandi.
## Tutto è disegnato in _draw(); le parti che si toccano sono in «zone». Le regole stanno in motore.gd.

const NOTTE := Color(0.075, 0.09, 0.13)
const ACCIAIO := Color(0.15, 0.18, 0.25)
const ACCIAIO2 := Color(0.21, 0.25, 0.34)
const CARTA := Color(0.90, 0.86, 0.77)
const INCHIOSTRO := Color(0.10, 0.10, 0.13)
const ORO := Color(0.86, 0.67, 0.32)
const ROSSO := Color(0.70, 0.11, 0.10)
const BLU := Color(0.02, 0.42, 0.56)
const VERDE := Color(0.25, 0.48, 0.22)
const GRIGIO := Color(0.42, 0.43, 0.48)
const COL_SEG := [Color(0.78, 0.07, 0.12), Color(0.87, 0.69, 0.22)]
const MW := 1930.0
const MH := 1472.0
const TUTTI := ["zack", "sofia", "naira", "zoltan", "eva", "dimitriy", "sherlock", "watson", "mycroft", "lestrade", "irene", "moriarty", "helsing", "seward", "mina", "harker", "holmwood", "quincey", "dracula"]
const CACCIATORI := ["helsing", "harker", "mina", "seward", "quincey", "holmwood"]
const GRUPPI_PED := {"AG": "A", "SC": "S", "BR": "B"}
const NOMI_PED := {"AG": "Agente", "SC": "Scagnozzo", "BR": "Brigante"}
const LIVELLI := ["facile", "normale", "esperto"]

var rete: Rete
var m := Motore.new()
var rng := RandomNumberGenerator.new()
var schermata := "menu"            # menu | gioco
var sopra := ""                    # "" | regole | diario | zoom | finale | personaggio
var pagina := 0
var zoom_img := ""
var zone: Array = []
var f_tit: Font
var f_testo: Font
var f_grasso: Font
var f_corsivo: Font
var _t := {}

# tavolo
var variante := "base"
var tesori := 3
var due := false                  # variante per due: Azioni e mano di carte in comune
var rf := {"esp": false, "sei": false, "fer": false, "ind": false, "colpo": "", "solo": 0}   # moduli di Rain & Fog
var castello := false             # Darkness of Dracula: elementi facoltativi
var ospedali := false
var ruoli: Array = []              # {sq, id, tipo: ia|schermo|tel, posto, nome, liv}
var posti := {}                    # telefoni collegati: posto -> {uid, nome}
var codice := ""
var qr_mod := ""
var salvata = null
var errore := ""
var velocita := 1
var campo: LineEdit
var campo_i := -1
var scegli_pers := -1

# partita
var ctrl: Array = []               # per ogni personaggio: {tipo, posto, nome, liv}
var prossimo := 0.0
var sel := ""                      # gruppo scelto: muovi, k:<carta>, c:<città>...
var sel_b := ""                    # Agente o Scagnozzo scelto
var resta_fuga := false
var sipario := ""                  # squadra che ha alzato il sipario su questo schermo
var _opz: Array = []
var _opz_n := -1
var consiglio := {}
var aiuti := true                  # segnalini ? automatici
var note := {}                     # segnalini a mano: città -> 0..3
var film: Array = []
var replay := {}

# effetti
var pos := {}                      # pedina -> posizione sulla mappa
var strada := {}                   # pedina -> punti da percorrere
var lampi: Array = []
var mostra := {}                   # carta Evento, dado...
var messaggio := ""
var messaggio_t := -9.0

# mappa
var M := Rect2()
var z := 1.0
var centro := Vector2(MW / 2, MH / 2)
var tocchi := {}
var trascina := false
var mosso := 0.0
var premuto := Vector2.ZERO
var pizzico := 0.0
var pizzico_c := Vector2.ZERO
var multi := false

# tutorial
var tutorial := ""                 # "" | D | C | 2 (in due) | R (Rain & Fog) | S (solitario) | H (Sherlock) | M (Moriarty) | V (Cacciatori) | W (Dracula)
const TUT_C := ["C", "S", "M", "W"]      # quelli in cui si guidano i Criminali
const TUT_CHI := {"C": "zoltan", "S": "zoltan", "H": "sherlock", "M": "moriarty", "V": "helsing", "W": "dracula"}
var tut := {}
var tut_visti := {}

func _ready() -> void:
	rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	f_tit = _variante("res://assets/font/JosefinSans.ttf", 700)
	f_testo = _variante("res://assets/font/Alegreya.ttf", 500)
	f_grasso = _variante("res://assets/font/Alegreya.ttf", 800)
	f_corsivo = _variante("res://assets/font/Alegreya-Italic.ttf", 500)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	campo = LineEdit.new()
	campo.max_length = 14
	campo.add_theme_font_override("font", f_testo)
	campo.add_theme_font_size_override("font_size", 28)
	campo.visible = false
	campo.text_submitted.connect(func(_x): _nome_fatto())
	campo.focus_exited.connect(_nome_fatto)
	add_child(campo)
	_ruoli_base("D")
	var p := rete.parametri()
	if p.has("var"):
		_cambia_variante(str(p["var"]))
	for k in ["esp", "sei", "fer", "ind"]:
		if p.has(k):
			rf[k] = true
	if p.has("colpo"):
		rf.colpo = str(p.colpo)
	if p.has("solo"):
		rf.solo = int(p.solo)
	castello = p.has("castello")
	ospedali = p.has("ospedali")
	if p.has("sei") or p.has("solo"):
		_cambia_moduli()
	if p.has("due"):
		_cambia_due(true)
	if p.has("prova"):
		# partita di prova: prova=D | C | ia | misto
		var q := str(p.prova)
		if q == "misto":
			ruoli[0].tipo = "schermo"
			ruoli[-1].tipo = "schermo"
		elif q == "ia":
			for r in ruoli:
				r.tipo = "ia"
		else:
			_ruoli_base(q)
		_inizia(int(p.get("seme", 0)))
		if p.has("passi"):
			_avanza_prova(int(p.passi))
	elif p.has("tutorial"):
		_inizia_tutorial(str(p.tutorial))
	rete.avvia(rete.carica("dvc_stanza"))
	rete.cerca_partita()

func _variante(p: String, peso: int) -> Font:
	var v := FontVariation.new()
	v.base_font = load(p)
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
	return v

func _ora() -> float:
	return Time.get_ticks_msec() / 1000.0

func tex(n: String) -> Texture2D:
	if not _t.has(n):
		_t[n] = load("res://assets/img/%s.webp" % n)
	return _t[n]

func _avanza_prova(n: int) -> void:
	for i in n:
		if m.s.vince != "":
			break
		_fai(IA.scegli(m, "normale", rng), true)
	for b in strada:
		if not strada[b].is_empty():
			pos[b] = strada[b][-1]
	strada = {}
	lampi = []
	mostra = {}
	prossimo = _ora() + 1.0

# ------------------------------------------------------------------ preparazione del tavolo
func _ruoli_base(mia: String) -> void:
	var c: Array = {"base": ["naira", "zoltan"], "sherlock": ["moriarty"], "dracula": ["dracula"]}[variante]
	var d: Array = {"base": ["zack", "sofia"], "sherlock": ["sherlock", "watson"], "dracula": ["helsing", "harker", "mina", "seward"]}[variante]
	var solo: bool = variante == "base" and rf.solo > 0
	if solo:
		d = []
		mia = "C"
	var vecchi := ruoli
	ruoli = []
	for id in c:
		ruoli.append({"sq": "C", "id": id, "tipo": "ia", "posto": -1, "nome": "", "liv": "normale"})
	for id in d:
		ruoli.append({"sq": "D", "id": id, "tipo": "ia", "posto": -1, "nome": "", "liv": "normale", "mom": "N" if d.find(id) < 2 else "G"})
	if variante == "base" and rf.sei:
		ruoli.append({"sq": "D", "id": "agente", "tipo": "ia", "posto": -1, "nome": "", "liv": "normale"})
		ruoli.append({"sq": "C", "id": "scagnozzo", "tipo": "ia", "posto": -1, "nome": "", "liv": "normale"})
	var primo := true
	for r in ruoli:
		if r.sq == mia and primo:
			r.tipo = "schermo"
			r.nome = "Giocatore"
			primo = solo
	_accoppia()
	# i telefoni già entrati restano seduti
	for r in vecchi:
		if r.tipo == "tel":
			_siedi(int(r.posto))

## nella variante per due ogni squadra ha un solo giocatore: i due personaggi seguono chi guida «da»
func _accoppia(da := -1) -> void:
	if not due or variante != "base":
		return
	# la Corrispondenza di Naira serve a passarsi le carte: con una mano sola non farebbe niente
	for r in ruoli:
		if r.id == "naira":
			for id in ["dimitriy", "eva", "irene", "sofia"]:
				if r.sq in Dati.PERS[id][2] and not ruoli.any(func(x): return x.id == id):
					r.id = id
					break
	for sq in ["C", "D"]:
		var l := range(ruoli.size()).filter(func(i): return ruoli[i].sq == sq)
		var capo: int = l[0]
		for i in l:
			if ruoli[capo].tipo == "ia" and ruoli[i].tipo != "ia":
				capo = i
		if da in l:
			capo = da
		for i in l:
			for k in ["tipo", "posto", "nome", "liv"]:
				ruoli[i][k] = ruoli[capo][k]

func _cambia_due(si: bool) -> void:
	due = si
	if due:
		_accoppia()
		for q in posti:
			_siedi(int(q))   # chi ha perso il posto ne prende un altro, se c'è
	_pubblica()

## cambiano i posti a tavola: quinto e sesto giocatore, oppure solo i due Criminali del solitario
func _cambia_moduli() -> void:
	if variante == "base" and (rf.solo > 0 or rf.sei):
		due = false
	# i posti si rifanno solo se cambiano: accendere le Ferite non deve toccare i personaggi già scelti
	var voluti := [variante == "base" and rf.solo > 0, variante == "base" and rf.solo == 0 and rf.sei]
	if voluti == [not ruoli.any(func(r): return r.sq == "D"), ruoli.any(func(r): return r.id == "agente")]:
		_pubblica()
		return
	var mia := "D"
	for r in ruoli:
		if r.tipo == "schermo":
			mia = r.sq
	_ruoli_base(mia)
	_pubblica()

func _usa_rf() -> bool:
	if variante == "sherlock":
		return rf.esp or rf.fer
	return variante == "base" and (rf.esp or rf.sei or rf.fer or rf.ind or rf.colpo != "" or rf.solo > 0)

## Giorno o Notte: due Cacciatori per parte, quindi si scambia con un altro
func _cambia_momento(i: int) -> void:
	var nuovo: String = "G" if ruoli[i].mom == "N" else "N"
	for r in ruoli:
		if r.sq == "D" and r.mom == nuovo:
			r.mom = ruoli[i].mom
			break
	ruoli[i].mom = nuovo

func _cambia_variante(v: String) -> void:
	if v == variante:
		return
	variante = v
	var mia := "D"
	for r in ruoli:
		if r.tipo == "schermo":
			mia = r.sq
	_ruoli_base(mia)

func _siedi(posto: int) -> void:
	for r in ruoli:
		if int(r.posto) == posto:
			r.nome = posti[posto].nome
			return
	# primo posto libero: si alternano le squadre, così due telefoni giocano uno contro l'altro
	var n := {"C": 0, "D": 0}
	for r in ruoli:
		if r.tipo != "ia":
			n[r.sq] += 1
	var sq := "C" if n.C < n.D else "D"
	for giro in 2:
		for r in ruoli:
			if r.tipo == "ia" and (r.sq == sq or giro == 1):
				r.tipo = "tel"
				r.posto = posto
				r.nome = posti[posto].nome
				_accoppia(ruoli.find(r))
				return
	# nel cooperativo i due Criminali sono già su questo schermo: il telefono ne prende uno
	if rf.solo > 0 and variante == "base":
		for r in [ruoli[1], ruoli[0]]:
			if r.tipo == "schermo":
				r.tipo = "tel"
				r.posto = posto
				r.nome = posti[posto].nome
				return

func _cambia_controllo(i: int) -> void:
	# IA -> questo schermo -> telefoni liberi -> IA
	var r: Dictionary = ruoli[i]
	var liberi := posti.keys().filter(func(p): return not ruoli.any(func(x): return int(x.posto) == int(p)))
	match r.tipo:
		"ia":
			r.tipo = "schermo"
			r.nome = "Giocatore" if not ruoli.any(func(x): return x.nome == "Giocatore") else "Giocatore %d" % (i + 1)
		"schermo":
			if liberi.is_empty():
				r.tipo = "ia"
				r.nome = ""
			else:
				r.tipo = "tel"
				r.posto = int(liberi[0])
				r.nome = posti[r.posto].nome
		_:
			r.tipo = "ia"
			r.posto = -1
			r.nome = ""
	_accoppia(i)
	_pubblica()

func _cambia_personaggio(i: int, id: String) -> void:
	for j in ruoli.size():
		if j != i and ruoli[j].id == id:
			# scambio, se l'altro può fare il nostro ruolo
			if ruoli[j].sq in Dati.PERS[ruoli[i].id][2]:
				ruoli[j].id = ruoli[i].id
			else:
				return
	ruoli[i].id = id
	_pubblica()

func _inizia(seme := 0) -> void:
	var cfg := {"var": variante, "tesori": tesori, "due": due, "rf": rf.duplicate(), "castello": castello, "ospedali": ospedali, "notte": [], "crim": [], "det": []}
	if seme != 0:
		cfg["seme"] = seme
		rng.seed = seme
	ctrl = []
	for r in ruoli:
		if not r.id in ["agente", "scagnozzo"]:
			(cfg.crim if r.sq == "C" else cfg.det).append(r.id)
		if r.get("mom", "") == "N":
			cfg.notte.append(r.id)
		ctrl.append({"tipo": r.tipo, "posto": int(r.posto), "nome": r.nome, "liv": r.liv})
	m = Vampiro.new() if variante == "dracula" else Motore.new()
	m.nuova(cfg)
	_entra()

func _entra() -> void:
	schermata = "gioco"
	sopra = ""
	sel = ""
	sel_b = ""
	sipario = ""
	consiglio = {}
	note = {}
	film = []
	replay = {}
	pos = {}
	strada = {}
	lampi = []
	mostra = {}
	errore = ""
	z = 1.0
	centro = Vector2(MW / 2, MH / 2)
	_opz_n = -1
	_sistema_pedine()
	prossimo = _ora() + 0.8
	_dopo()

func _sistema_pedine() -> void:
	for b in m.pedine("C") + m.pedine("D"):
		pos[b] = _citta_pos(m.pezzo(b).c)

func _inizia_tutorial(sq: String) -> void:
	variante = {"V": "dracula", "W": "dracula", "H": "sherlock", "M": "sherlock"}.get(sq, "base")
	tesori = 3
	castello = false
	ospedali = false
	rf = {"esp": sq == "R", "sei": false, "fer": sq == "R", "ind": sq == "R", "colpo": "corona" if sq == "R" else "", "solo": 6 if sq == "S" else 0}
	var mia := "C" if sq in TUT_C else "D"
	due = false
	_ruoli_base(mia)
	if sq == "2":
		_cambia_due(true)
	tutorial = sq
	tut = {}
	tut_visti = {}
	for r in ruoli:
		if r.tipo == "tel":
			r.tipo = "ia"
			r.posto = -1
		if r.tipo == "schermo":
			r.nome = "Tu"
		r.liv = "facile" if r.sq != mia else "normale"
	if sq == "2":
		_accoppia()
	_inizia({"D": 1905, "C": 1911, "V": 1897, "W": 1898, "R": 1913, "S": 1914, "H": 1891, "M": 1893}.get(sq, 1907))

func _riprendi() -> void:
	if salvata == null:
		return
	m = Motore.per(salvata.motore)
	ctrl = Motore._interi(salvata.ctrl)
	for c in ctrl:
		if c.tipo == "tel" and not posti.has(int(c.posto)):
			c.tipo = "ia"
			c.posto = -1
	var f = salvata.get("film", [])
	salvata = null
	_entra()
	film = f

func _al_menu() -> void:
	if schermata == "gioco" and m.s.vince == "" and tutorial == "":
		_salva()
		salvata = _stato_salvato()
	schermata = "menu"
	tutorial = ""
	tut = {}
	sopra = ""
	for r in ruoli:
		if r.nome == "Tu":
			r.nome = "Giocatore"
	_pubblica()

func _stato_salvato() -> Dictionary:
	return {"motore": m.s.duplicate(true), "ctrl": ctrl.duplicate(true), "film": film}

func _salva() -> void:
	if tutorial != "":
		return
	if schermata == "gioco" and m.s.vince == "":
		rete.salva_partita(_stato_salvato())
	else:
		rete.salva_partita({})

# ------------------------------------------------------------------ rete e telefoni
func _evento(e: Dictionary) -> void:
	match str(e.get("e", "")):
		"stanza":
			codice = str(e.codice)
			rete.salva("dvc_stanza", codice)
			qr_mod = rete.qr(str(e.url))
		"errore":
			errore = "Online non disponibile: " + str(e.get("msg", ""))
		"salvata":
			var t := str(e.get("stato", ""))
			var j = JSON.parse_string(t) if t != "" else null
			if j is Dictionary and j.has("motore") and str(j.motore.get("vince", "x")) == "":
				salvata = j
		"posto":
			var i := int(e.i)
			var nuovo := not posti.has(i)
			posti[i] = {"uid": e.uid, "nome": str(e.nome).strip_edges().left(14)}
			if nuovo:
				rete.suono("entra")
			if schermata == "menu":
				_siedi(i)
			else:
				_posto_in_partita(i)
		"via":
			var i := int(e.i)
			posti.erase(i)
			for r in ruoli:
				if int(r.posto) == i:
					r.tipo = "ia"
					r.posto = -1
					r.nome = ""
			if schermata == "gioco":
				for p in ctrl.size():
					if int(ctrl[p].posto) == i:
						m._scrivi("%s ha lasciato il tavolo: gioca l'IA al suo posto." % ctrl[p].nome)
						ctrl[p].tipo = "ia"
						ctrl[p].posto = -1
		"azione":
			_azione_telefono(int(e.s), str(e.k), str(e.v))
	_pubblica()

func _posto_in_partita(i: int) -> void:
	for c in ctrl:
		if int(c.posto) == i:
			c.nome = posti[i].nome
			return
	for p in ([1, 0] if m.solo() else range(ctrl.size())):
		if ctrl[p].tipo == "ia" or (m.solo() and ctrl[p].tipo == "schermo"):
			ctrl[p].tipo = "tel"
			ctrl[p].posto = i
			ctrl[p].nome = posti[i].nome
			m._scrivi("%s guida ora %s." % [posti[i].nome, _nome_di(p)])
			if m.in_due():
				ctrl[m.compagno(p)] = ctrl[p].duplicate()
			return

func _azione_telefono(p: int, k: String, v: String) -> void:
	var d = JSON.parse_string(v) if v != "" else {}
	if not d is Dictionary:
		return
	if schermata == "menu":
		if k == "ruolo":
			var i := int(d.get("i", -1))
			if i >= 0 and i < ruoli.size() and ruoli[i].tipo != "schermo" and (ruoli[i].tipo == "ia" or not posti.has(int(ruoli[i].posto))):
				for r in ruoli:
					if int(r.posto) == p:
						r.tipo = "ia"
						r.posto = -1
						r.nome = ""
				ruoli[i].tipo = "tel"
				ruoli[i].posto = p
				ruoli[i].nome = posti[p].nome if posti.has(p) else "Telefono"
				_accoppia(i)
		return
	if m.s.vince != "" or tutorial != "":
		return
	var chi := _chi()
	if chi.ia or not chi.umani.any(func(q): return int(ctrl[q].posto) == p):
		return
	if int(d.get("n", -1)) != int(m.s.n):
		return
	match k:
		"mossa":
			var o := m.opzioni()
			var i := int(d.get("i", -1))
			if i >= 0 and i < o.size():
				var x: Dictionary = o[i]
				if d.get("sco", false) and x.t == "muovi":
					x["sco"] = true
				_fai(x)
		"ia":
			_fai(IA.scegli(m, "esperto", rng))

func _pubblica() -> void:
	if schermata == "menu":
		var l := ruoli.map(func(r): return {"id": r.id, "sq": r.sq, "tipo": r.tipo, "s": r.posto, "nome": r.nome})
		rete.stato({"pub": {"fase": "attesa", "ruoli": l, "var": variante, "due": due and variante == "base"}, "seg": {}})
		rete.fase("attesa")
		return
	var s := m.s
	var pub := {"fase": s.fase, "round": s.round, "var": s["var"], "n": s.n, "per": s.per, "meta": s.meta, "evento": s.evento,
		"pers": [], "ag": s.ag.map(func(a): return a.c), "sc": s.sc.map(func(a): return a.c), "avv": s.avv, "tr": s.tracce,
		"tok": {}, "pian": s.pian, "tes": s.tes.map(func(t): return {"id": t.id, "l": t.l}), "rub": s.rubati, "tens": s.tens,
		"luc": s.luc, "bomba": s.bomba != "", "neve": s.neve, "pioggia": s.pioggia, "sab": s.sab, "vince": s.vince, "perche": s.perche,
		"due": m.in_due(), "att": s.attivo, "dia": s.diario.slice(-12), "spn": {"C": s.spec.C.h.size(), "D": s.spec.D.h.size()}, "dom": ""}
	for i in s.pers.size():
		var q: Dictionary = s.pers[i]
		pub.pers.append({"id": q.id, "sq": q.sq, "nome": ctrl[i].nome, "s": ctrl[i].posto, "tipo": ctrl[i].tipo, "nas": q.nas, "c": "" if q.nas and s.vince == "" else q.c, "n": q.mano.size()})
	for i in range(s.pers.size(), ctrl.size()):
		pub.pers.append({"id": _id_di(i), "sq": _sq_di(i), "nome": ctrl[i].nome, "s": ctrl[i].posto, "tipo": ctrl[i].tipo, "nas": false, "c": "", "n": 0})
	for i in s.pers.size():
		pub.pers[i]["fer"] = m.ferite(i)
		pub.pers[i]["morsi"] = s.pers[i].get("morsi", 0)
		pub.pers[i]["mom"] = s.pers[i].get("mom", "")
	for i in m.nascosti():
		pub.tok[str(i)] = m.segnalini(i)
	pub["esp"] = {"a": s.ag.map(func(a): return a.get("esp", false)), "s": s.sc.map(func(a): return a.get("esp", false))}
	pub["solo"] = m.solo()
	pub["seg2"] = _segni_mappa(false)
	pub["righe"] = _riepilogo(false)
	if m.vampiro():
		pub["vamp"] = {"br": s.br.map(func(a): return a.c), "mom": s.mom, "osc": s.osc, "ev": s.ev.size(), "tane": s.tane.size(), "servi": m.in_gioco("S").size()}
	var chi := _chi()
	pub["chi"] = chi.umani if not chi.ia else []
	pub["tocca"] = _chi_testo()
	# le cose segrete: ogni telefono riceve (cifrate) solo quelle della sua squadra
	var seg := {}
	for i in ctrl.size():
		if ctrl[i].tipo != "tel" or not posti.has(int(ctrl[i].posto)):
			continue
		var po := str(int(ctrl[i].posto))
		if seg.has(po):
			seg[po].io.append(i)
			continue
		var sq: String = _sq_di(i)
		var d := {"io": [i], "mani": {}, "spec": s.spec[sq].h, "dom": "", "opz": []}
		for p in m.di_squadra(sq):
			d.mani[str(p)] = s.pers[p].mano if p in m.mani(sq) else []
		if sq == "C":
			d["citta"] = {}
			d["tac"] = {}
			for p in m.di_squadra("C"):
				d.citta[str(p)] = s.pers[p].c
				d.tac[str(p)] = s.pers[p].tac.slice(-12)
			d["tes"] = s.tes.map(func(t): return t.c)
			d["bomba"] = s.bomba
			d["seg2"] = _segni_mappa(true)
			d["righe"] = _riepilogo(true)
		seg[po] = d
	if not chi.ia:
		for po in seg:
			if seg[po].io.any(func(i): return i in chi.umani):
				seg[po].dom = Descr.domanda(m)
				for o in m.opzioni():
					var x := [Descr.gruppo(o), Descr.testo(m, o), str(o.get("c", "")), str(o.get("k", ""))]
					if o.has("b") and (o.b is String) and o.b[0] != "P":
						x.append(o.b)
					seg[po].opz.append(x)
				seg[po]["fuga"] = s.dec.is_empty() and s.attivo != "" and s.attivo[0] == "P" and s.fase == "C" and not m.pezzo(s.attivo).nas
	rete.stato({"pub": pub, "seg": seg})
	rete.fase("fine" if s.vince != "" else "gioco")

# ------------------------------------------------------------------ chi tocca
## in 6 giocatori «ctrl» ha due voci in più dopo i personaggi: chi guida gli Agenti e chi guida gli Scagnozzi
func _sq_di(i: int) -> String:
	var n: int = m.s.pers.size()
	return m.s.pers[i].sq if i < n else ("D" if i == n else "C")

func _id_di(i: int) -> String:
	var n: int = m.s.pers.size()
	return m.s.pers[i].id if i < n else ("agente" if i == n else "scagnozzo")

func _nome_di(i: int) -> String:
	return m.nomep(i) if i < m.s.pers.size() else ("gli Agenti" if _sq_di(i) == "D" else "gli Scagnozzi")

func _umani(sq: String) -> Array:
	return range(ctrl.size()).filter(func(p): return _sq_di(p) == sq and ctrl[p].tipo != "ia")

## {ia: bool, liv, umani: [personaggi che possono scegliere]}
func _chi() -> Dictionary:
	var t := m.chi_tocca()
	if t.sq == "":
		return {"ia": false, "umani": []}
	if t.p == -2:
		t.p = m.s.pers.size() + (0 if t.sq == "D" else 1)
	if t.p >= 0:
		if ctrl[t.p].tipo == "ia":
			return {"ia": true, "liv": ctrl[t.p].liv, "umani": []}
		return {"ia": false, "umani": [t.p]}
	if m.solo() and t.sq == "D":
		return {"ia": true, "liv": "normale", "umani": []}
	var u := _umani(t.sq)
	var liv: String = ctrl[m.di_squadra(t.sq)[0]].liv
	if u.is_empty():
		return {"ia": true, "liv": liv, "umani": []}
	if m.s.dec.is_empty() and m.s.attivo == "" and m.da_attivare().all(func(e): return e[0] == "P" and ctrl[int(e.substr(1))].tipo == "ia"):
		return {"ia": true, "liv": liv, "umani": []}
	return {"ia": false, "umani": u}

func _qui(chi: Dictionary) -> Array:
	return chi.umani.filter(func(p): return ctrl[p].tipo == "schermo")

func _chi_testo() -> String:
	if m.s.vince != "":
		return "Fine della partita"
	var t := m.chi_tocca()
	var c := _chi()
	var sq := _squadra_txt(t.sq)
	if m.solo() and t.sq == "D":
		return "Giocano gli Agenti"
	if t.p >= 0:
		var n := m.nomep(t.p)
		return "Tocca a %s%s" % [n, " (IA)" if c.ia else " (%s)" % ctrl[t.p].nome]
	if m.s.attivo in GRUPPI_PED and m.s.dec.is_empty():
		return "Toccano " + Descr.elemento(m, m.s.attivo)
	return ("Sceglie " if sq in ["Moriarty", "Dracula"] else "Scelgono ") + sq

func _squadra_txt(sq: String) -> String:
	if m.vampiro():
		return "Dracula" if sq == "C" else "i Cacciatori"
	return "Moriarty" if m.sherlock() and sq == "C" else ("i Criminali" if sq == "C" else "i Detective")

## si possono mostrare su questo schermo i segreti di una squadra?
func _vede(sq: String) -> bool:
	if m.s.vince != "":
		return true
	if not _umani(sq).any(func(p): return ctrl[p].tipo == "schermo"):
		return false
	if _umani("C" if sq == "D" else "D").is_empty():
		return true
	return sipario == sq

func _opzioni() -> Array:
	if _opz_n != int(m.s.n):
		_opz = m.opzioni()
		_opz_n = int(m.s.n)
	return _opz

# ------------------------------------------------------------------ svolgimento
func _durata() -> float:
	return [1.9, 1.05, 0.45][velocita]

func _fai(o: Dictionary, zitto := false) -> void:
	if o.is_empty():
		return
	m.eventi = []
	var sq0: String = m.chi_tocca().sq
	m.esegui(o)
	consiglio = {}
	sel = ""
	resta_fuga = false
	if m.chi_tocca().sq != sq0:
		sipario = ""
	if not m.s.attivo in GRUPPI_PED:
		sel_b = ""
	for e in m.eventi:
		film.append(e)
	var attesa := _mostra_eventi()
	prossimo = _ora() + (0.15 if o.t == "cambia" else maxf(_durata(), attesa))
	if not zitto:
		_dopo()

func _dopo() -> void:
	if m.s.vince != "" and sopra == "":
		sopra = "finale"
		rete.suono("vittoria")
	_salva()
	_pubblica()
	var chi := _chi()
	if not _qui(chi).is_empty() and m.s.dec.is_empty() and m.s.attivo == "" and m.s.vince == "":
		rete.suono("tocca")

func _citta_pos(c: String) -> Vector2:
	if "|" in c:   # a metà strada fra due Città
		return (_citta_pos(c.get_slice("|", 0)) + _citta_pos(c.get_slice("|", 1))) / 2.0
	if not Motore.CITTA.has(c):
		return Vector2(150, 900)   # in mare
	return Vector2(Motore.CITTA[c].x, Motore.CITTA[c].y)

func _lampo(c: String, t: String, col := ORO, ritardo := 0.0) -> void:
	if c != "":
		lampi.append({"c": c, "t": t, "t0": _ora() + ritardo, "col": col})

func _mostra_eventi() -> float:
	var att := 0.0
	var v: float = [1.5, 1.0, 0.5][velocita]
	for e in m.eventi:
		match e.t:
			"muovi":
				if not strada.has(e.b):
					strada[e.b] = []
				var l: Array = e.v if e.v.size() > 1 else [e.da, e.c]
				if not pos.has(e.b):
					pos[e.b] = _citta_pos(e.da)
				for c in l.slice(1):
					strada[e.b].append(_citta_pos(c))
				att = maxf(att, 0.45 * l.size() * v)
				rete.suono("passo")
			"segreta", "mossa_segreta":
				if e.t == "mossa_segreta":
					rete.suono("segreto")
					att = maxf(att, 0.9 * v)
			"nasconde":
				lampi.append({"c": e.c, "t": "Sparito!", "t0": _ora(), "col": CARTA})
			"entra":
				pos[e.b] = _citta_pos(e.c)
				strada.erase(e.b)
				lampi.append({"c": e.c, "t": "", "t0": _ora(), "col": ORO})
				rete.suono("entra")
			"eliminato":
				_lampo(e.c, "Eliminato", ROSSO)
				rete.suono("colpo")
				att = maxf(att, 1.2 * v)
			"scoperto":
				pos[e.b] = _citta_pos(e.c)
				strada.erase(e.b)
				lampi.append({"c": e.c, "t": "Scoperto!", "t0": _ora() + 0.2, "col": ROSSO})
				rete.suono("trovato")
				att = maxf(att, 2.2 * v)
			"indaga":
				lampi.append({"c": e.c, "t": {"niente": "Nessuna traccia", "passato": "È passato di qui!", "trovato": ""}[e.e], "t0": _ora(), "col": {"niente": CARTA, "passato": ORO, "trovato": ROSSO}[e.e], "lente": true})
				if e.e != "trovato":
					rete.suono("indaga" if e.e == "niente" else "traccia")
				att = maxf(att, (1.9 if e.e == "passato" else 1.1) * v)
			"avvistamento":
				for c in e.l:
					lampi.append({"c": c, "t": "Avvistamento!", "t0": _ora(), "col": Color(0.3, 0.65, 1.0)})
				rete.suono("traccia")
				att = maxf(att, 1.8 * v)
			"dado":
				if e.get("auto", false):
					_lampo(e.c, "Colpito", ROSSO)
					rete.suono("colpo")
				else:
					mostra = {"k": "dado", "f": e.f, "t0": _ora(), "d": 1.7 * v, "b": e.b, "contro": e.contro, "ok": e.get("ok", false)}
					rete.suono("dado")
				att = maxf(att, 2.0 * v)
			"ferita", "morso":
				_lampo(e.c, "Ferito" if e.t == "ferita" else "Morso!", ROSSO, 0.3)
				att = maxf(att, 1.6 * v)
			"cura":
				_lampo(e.c, "Curato", Color(0.5, 0.9, 0.5))
			"indizio":
				_lampo(e.c, {"nuovo": "Un Indizio", "mosso": "", "preso": "Indizio trovato!"}[e.e], Color(0.3, 0.65, 1.0))
				rete.suono("traccia")
				att = maxf(att, 1.6 * v)
			"piano":
				_lampo(e.c, "Piano preparato" if e.sq == "C" else "Informazioni trovate", ROSSO if e.sq == "C" else Color(0.3, 0.65, 1.0))
				rete.suono("furto")
				att = maxf(att, 2.2 * v)
			"regina", "treno":
				_lampo(e.c, "La Regina" if e.t == "regina" else "Orient Express")
				rete.suono("passo")
				att = maxf(att, 1.5 * v)
			"guardia", "blocco", "esperto":
				_lampo(e.c, {"guardia": "Guardia", "blocco": "Posto di Blocco", "esperto": "Esperto"}[e.t])
				rete.suono("entra")
				att = maxf(att, 1.1 * v)
			"aree":
				_messaggio("Carte Area: " + m._lista(e.l.map(func(a): return Dati.AREE[a].trim_prefix("Area "))))
				att = maxf(att, 1.6 * v)
			"momento":
				_messaggio("Cala la Notte" if e.m == "N" else "Sorge il Giorno")
				rete.suono("turno")
				att = maxf(att, 1.6 * v)
			"oscurita":
				_messaggio("L'Oscurità avanza: %d su 12" % e.n)
				rete.suono("manette")
				att = maxf(att, 1.6 * v)
			"scartaev":
				_messaggio("Si scarta%s: ne restano %d" % [" 1 Evento" if e.n == 1 else "no %d Eventi" % e.n, m.s.ev.size()])
				att = maxf(att, 1.8 * v)
			"terrore":
				_lampo(e.c, "Terrore", ROSSO)
				rete.suono("colpo")
				att = maxf(att, 1.4 * v)
			"reliquia", "trovata", "tana", "distrutta", "sacro":
				_lampo(e.c, {"reliquia": "Perduta" if e.get("via", false) else "Una Reliquia", "trovata": "Reliquia trovata", "tana": "Una Tana", "distrutta": "Tana distrutta", "sacro": "Luogo sacro"}[e.t], ROSSO if e.t == "tana" else ORO)
				rete.suono("entra" if e.t != "distrutta" else "colpo")
				att = maxf(att, 1.4 * v)
			"prepara":
				_messaggio("Dracula prepara un Servo in segreto")
				rete.suono("segreto")
				att = maxf(att, 1.6 * v)
			"mare":
				pos.erase("P0")
				strada.erase("P0")
				_messaggio("Dracula ha preso il mare")
				att = maxf(att, 1.8 * v)
			"evento":
				mostra = {"k": "evento", "c": e.k, "t0": _ora(), "d": 3.4 * v}
				rete.suono("evento")
				att = maxf(att, 3.5 * v)
			"speciale":
				mostra = {"k": "speciale", "c": e.k, "t0": _ora(), "d": 2.4 * v}
				rete.suono("evento")
				att = maxf(att, 2.5 * v)
			"furto":
				mostra = {"k": "furto", "id": e.id, "t0": _ora(), "d": 2.8 * v, "c": e.c}
				rete.suono("furto")
				att = maxf(att, 3.0 * v)
			"esplosione":
				lampi.append({"c": e.c, "t": "ESPLOSIONE", "t0": _ora(), "col": Color(1, 0.5, 0.1), "boom": true})
				rete.suono("esplosione")
				att = maxf(att, 2.8 * v)
			"bomba":
				_messaggio("Moriarty ha piazzato una Bomba!")
				rete.suono("traccia")
				att = maxf(att, 2.0 * v)
			"disinnesco":
				lampi.append({"c": e.c, "t": "Bomba disinnescata!", "t0": _ora() + 0.3, "col": Color(0.5, 0.9, 0.5)})
				att = maxf(att, 2.2 * v)
			"manette":
				_messaggio("Un giro completo del Pericolo: %s!" % ("i Detective guadagnano un Prigioniero" if m.sherlock() else ("le manette si stringono" if m.solo() else "i Detective guadagnano le Manette")) if not m.vampiro() else "La Croce di sangue cresce: %d su 3" % m.manette())
				rete.suono("manette")
				att = maxf(att, 2.4 * v)
			"fase":
				rete.suono("turno")
				_messaggio("Turno dei Cacciatori" if m.vampiro() else ("Fase degli Agenti" if m.solo() and e.f == "D" else "Fase dei Detective" if e.f == "D" else ("Fase di Moriarty" if m.sherlock() else "Fase dei Criminali")) + " - Round %d" % m.s.round)
			"carta":
				rete.suono("carta")
	return att

func _messaggio(t: String) -> void:
	messaggio = t
	messaggio_t = _ora()

func _process(dt: float) -> void:
	_muovi_pedine(dt)
	if schermata == "gioco" and replay.is_empty():
		if tutorial != "":
			_tutorial_passo()
		if tut.is_empty() and sopra in ["", "diario"] and m.s.vince == "" and _ora() >= prossimo:
			var chi := _chi()
			if chi.ia:
				_fai(IA.scegli(m, chi.liv, rng))
	elif not replay.is_empty():
		replay.t += dt * replay.vel
	queue_redraw()

func _muovi_pedine(dt: float) -> void:
	for b in strada.keys():
		var l: Array = strada[b]
		var passo: float = dt * [420.0, 640.0, 1400.0][velocita]
		while not l.is_empty() and passo > 0:
			var d: float = pos[b].distance_to(l[0])
			if d <= passo:
				pos[b] = l.pop_front()
				passo -= d
			else:
				pos[b] = pos[b].move_toward(l[0], passo)
				passo = 0
		if l.is_empty():
			strada.erase(b)

# ------------------------------------------------------------------ input: mouse, tocco, pizzico
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			tocchi[ev.index] = ev.position
		else:
			tocchi.erase(ev.index)
		if tocchi.size() >= 2:
			multi = true
			trascina = false
			pizzico = 0.0
		elif tocchi.is_empty():
			# si torna al dito singolo solo quando si sono staccate tutte le dita: la mappa non salta
			_fine_multi.call_deferred()
		accept_event()
		return
	if ev is InputEventScreenDrag:
		tocchi[ev.index] = ev.position
		if tocchi.size() >= 2 and _mappa_attiva():
			var k := tocchi.keys()
			var a: Vector2 = tocchi[k[0]]
			var b: Vector2 = tocchi[k[1]]
			var d := a.distance_to(b)
			var c := (a + b) / 2.0
			if pizzico > 0.0:
				_sposta_mappa(c - pizzico_c)
				_zoom(d / pizzico, c)
			pizzico = maxf(d, 1.0)
			pizzico_c = c
		accept_event()
		return
	if ev is InputEventMagnifyGesture and _mappa_attiva() and M.has_point(ev.position):
		_zoom(ev.factor, ev.position)
		return
	if ev is InputEventPanGesture and _mappa_attiva() and M.has_point(ev.position):
		_sposta_mappa(-ev.delta * 12.0)
		return
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and ev.pressed:
			if _mappa_attiva() and M.has_point(ev.position):
				_zoom(1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.12, ev.position)
			return
		if ev.button_index != MOUSE_BUTTON_LEFT and ev.button_index != MOUSE_BUTTON_RIGHT:
			return
		if ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				for i in range(zone.size() - 1, -1, -1):
					if zone[i].r.has_point(ev.position):
						rete.suono("click")
						zone[i].f.call()
						accept_event()
						return
			if _mappa_attiva() and M.has_point(ev.position) and not multi:
				trascina = true
				mosso = 0.0
				premuto = ev.position
		else:
			if trascina and mosso < 14.0 and ev.button_index == MOUSE_BUTTON_LEFT and not multi:
				_tocca_mappa(ev.position)
			trascina = false
		accept_event()
	elif ev is InputEventMouseMotion and trascina and not multi:
		mosso += ev.relative.length()
		if mosso >= 14.0:
			_sposta_mappa(ev.relative)

func _fine_multi() -> void:
	if tocchi.is_empty():
		multi = false

func _mappa_attiva() -> bool:
	return schermata == "gioco" and sopra == "" 

func _scala() -> float:
	return minf(M.size.x / MW, M.size.y / MH) * z

func _a_schermo(p: Vector2) -> Vector2:
	return M.get_center() + (p - centro) * _scala()

func _a_mappa(p: Vector2) -> Vector2:
	return centro + (p - M.get_center()) / _scala()

func _sposta_mappa(d: Vector2) -> void:
	centro -= d / _scala()
	_limita()

func _zoom(f: float, p: Vector2) -> void:
	var q := _a_mappa(p)
	z = clampf(z * f, 1.0, 4.0)
	centro = q - (p - M.get_center()) / _scala()
	_limita()

func _limita() -> void:
	var v := M.size / _scala() / 2.0
	centro.x = MW / 2 if v.x * 2 >= MW else clampf(centro.x, v.x, MW - v.x)
	centro.y = MH / 2 if v.y * 2 >= MH else clampf(centro.y, v.y, MH - v.y)

func _tocca_mappa(p: Vector2) -> void:
	if mostra.get("k", "") != "" and _ora() - mostra.t0 < mostra.d:
		mostra = {}
		prossimo = minf(prossimo, _ora() + 0.3)
		return
	var q := _a_mappa(p)
	var c := ""
	var mn := 62.0 if z < 1.6 else 50.0
	for x in Motore.NOMI:
		var d := (_citta_pos(x) + Vector2(0, -4)).distance_to(q)
		if d < mn:
			mn = d
			c = x
	if c == "":
		sel = "" if sel.begins_with("c:") else sel
		return
	var l := _opz_mappa().filter(func(o): return str(o.get("c", "")) == c)
	if l.size() == 1:
		_gioca_opz(l[0])
	elif l.size() > 1:
		sel = "c:" + c
	else:
		# una nostra pedina: si sceglie quella
		if m.s.attivo in GRUPPI_PED and _posso():
			for b in m.in_gioco(GRUPPI_PED[m.s.attivo]):
				if m.pezzo(b).c == c:
					sel_b = b
					return
		if m.in_due() and _posso():
			for y in _opzioni():
				if y.t == "cambia" and m.pezzo(y.e).c == c:
					_gioca_opz(y)
					return
		if not aiuti and _vede("D"):
			note[c] = (int(note.get(c, 0)) + 1) % (4 if m.di_squadra("C").size() > 1 else 2)

func _gioca_opz(o: Dictionary) -> void:
	var x := o.duplicate()
	if x.t == "muovi" and resta_fuga and m.s.fase == "C" and x.b[0] == "P":
		x["sco"] = true
	rete.suono("click")
	_fai(x)

## tocca a qualcuno seduto a questo schermo, e può vedere le sue cose?
func _posso() -> bool:
	if schermata != "gioco" or m.s.vince != "" or not replay.is_empty():
		return false
	var chi := _chi()
	return not chi.ia and not _qui(chi).is_empty() and _vede(m.chi_tocca().sq) and _ora() >= prossimo - _durata() * 0.6

func _unita() -> String:
	# Agente o Scagnozzo scelto (il primo che ha ancora Azioni)
	var l := m.in_gioco(GRUPPI_PED[m.s.attivo]).filter(func(b): return m.pezzo(b).un < m.max_azioni(b) and not m.pezzo(b).sdr)
	if not sel_b in l:
		sel_b = l[0] if not l.is_empty() else ""
	return sel_b

## mosse attive in questo momento, secondo quello che è selezionato
func _filtrate() -> Array:
	var o := _opzioni()
	if not m.s.dec.is_empty():
		if sel.begins_with("c:"):
			return o.filter(func(x): return str(x.get("c", "")) == sel.substr(2))
		return o
	if m.s.attivo in GRUPPI_PED:
		var u := _unita()
		o = o.filter(func(x): return x.get("b", "") == u or x.t == "chiama")
	if sel.begins_with("c:"):
		return o.filter(func(x): return str(x.get("c", "")) == sel.substr(2) and x.t in ["muovi", "gioca", "indaga"])
	if sel == "":
		return o.filter(func(x): return x.t == "muovi")
	return o.filter(func(x): return Descr.gruppo(x) == sel)

func _opz_mappa() -> Array:
	if not _posso():
		return []
	return _filtrate().filter(func(o): return str(o.get("c", "")) != "")

# ------------------------------------------------------------------ attrezzi di disegno
func _zona(r: Rect2, f: Callable) -> void:
	zone.append({"r": r, "f": f})

func _box(r: Rect2, col: Color, bordo := Color.TRANSPARENT, spess := 0, raggio := 10, ombra := false) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(raggio)
	if spess > 0:
		s.border_color = bordo
		s.set_border_width_all(spess)
	if ombra:
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_size = 10
		s.shadow_offset = Vector2(0, 4)
	draw_style_box(s, r)

## pannello d'acciaio con i rivetti, come la cornice del tabellone
func _acciaio(r: Rect2, chiaro := false) -> void:
	_box(r, ACCIAIO2 if chiaro else ACCIAIO, Color(0.05, 0.06, 0.09), 3, 8)
	_box(r.grow(-4), Color.TRANSPARENT, Color(0.45, 0.5, 0.62, 0.35), 1, 6)
	for p in [Vector2(11, 11), Vector2(r.size.x - 11, 11), Vector2(11, r.size.y - 11), r.size - Vector2(11, 11)]:
		draw_circle(r.position + p, 3.2, Color(0.5, 0.55, 0.66, 0.7))

func _carta_vecchia(r: Rect2) -> void:
	_box(r, CARTA, Color(0.36, 0.28, 0.17), 3, 8, true)
	_box(r.grow(-6), Color.TRANSPARENT, Color(0.36, 0.28, 0.17, 0.4), 1, 5)

func _scritta(r: Rect2, txt: String, font: Font, px: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT, contorno := 0, col_c := INCHIOSTRO) -> void:
	if txt == "" or r.size.x < 4:
		return
	var s := px
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	if w > r.size.x:
		s = maxi(6, int(floor(s * r.size.x / w)))
		w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var x := r.position.x
	if al == HORIZONTAL_ALIGNMENT_CENTER:
		x += (r.size.x - w) / 2.0
	elif al == HORIZONTAL_ALIGNMENT_RIGHT:
		x += r.size.x - w
	var y := r.position.y + (r.size.y - font.get_height(s)) / 2.0 + font.get_ascent(s)
	if font == f_tit:
		y += s * 0.09
	if contorno > 0:
		draw_string_outline(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s, contorno, col_c)
	draw_string(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

func _paragrafo(r: Rect2, txt: String, font: Font, px: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var s := px
	while s > 12 and font.get_multiline_string_size(txt, al, r.size.x, s).y > r.size.y:
		s -= 1
	draw_multiline_string(font, r.position + Vector2(0, font.get_ascent(s)), txt, al, r.size.x, s, -1, col)
	return font.get_multiline_string_size(txt, al, r.size.x, s).y

func _bottone(r: Rect2, txt: String, f: Callable, col := ROSSO, px := 26, acceso := true, luce := false) -> void:
	_box(r, col if acceso else Color(0.24, 0.26, 0.31), ORO if luce else Color(0.04, 0.05, 0.08), 4 if luce else 3, 9)
	if acceso:
		_box(Rect2(r.position + Vector2(5, 5), Vector2(r.size.x - 10, r.size.y * 0.36)), Color(1, 1, 1, 0.10), Color.TRANSPARENT, 0, 6)
	_scritta(r.grow_individual(-9, -2, -9, -2), txt, f_tit, px, CARTA if acceso else Color(CARTA, 0.35), HORIZONTAL_ALIGNMENT_CENTER)
	if acceso:
		_zona(r, f)

func _scelta(r: Rect2, txt: String, acceso: bool, f: Callable, px := 22) -> void:
	_box(r, ORO if acceso else ACCIAIO2, Color(0.04, 0.05, 0.08), 3, 8)
	_scritta(r.grow(-8), txt, f_tit, px, INCHIOSTRO if acceso else CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	_zona(r, f)

func _img(n: String, r: Rect2, col := Color.WHITE, gira := false) -> void:
	var t := tex(n)
	var k := minf(r.size.x / t.get_width(), r.size.y / t.get_height())
	var d := Vector2(t.get_width(), t.get_height()) * k
	if gira:
		draw_set_transform(r.get_center(), PI, Vector2.ONE)
		draw_texture_rect(t, Rect2(-d / 2, d), false, col)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(t, Rect2(r.position + (r.size - d) / 2, d), false, col)

## ritratto ritagliato in un riquadro (testa e busto)
func _ritratto(id: String, r: Rect2, alto := 0.62, sopra_y := 0.08) -> void:
	var t := tex("pers/" + id)
	var w := float(t.get_width())
	var h := w * r.size.y / r.size.x
	if h > t.get_height() * alto:
		h = t.get_height() * alto
		w = h * r.size.x / r.size.y
	draw_texture_rect_region(t, r, Rect2((t.get_width() - w) / 2, t.get_height() * sopra_y, w, h))

## carta Risorse con il nome della Città in italiano
func _risorsa(k: String, r: Rect2, spenta := false) -> void:
	var col := Color(0.5, 0.5, 0.55) if spenta else Color.WHITE
	draw_texture_rect(tex("carte/" + ({"V": "dr_verde", "G": "dr_rosso", "P": "dr_viola"} if schermata == "gioco" and m.vampiro() else {"V": "verde", "G": "giallo", "P": "viola"})[Motore.colore_carta(k)]), r, false, col)
	_scritta(Rect2(r.position + Vector2(5, r.size.y * 0.80), Vector2(r.size.x - 10, r.size.y * 0.13)), Motore.nome_citta(k).to_upper(), f_tit, int(r.size.y * 0.105), INCHIOSTRO, HORIZONTAL_ALIGNMENT_CENTER)

func _velo(a := 0.72) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, a))
	zone = []

# ------------------------------------------------------------------ disegno
func _draw() -> void:
	zone = []
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), NOTTE)
	if schermata == "menu":
		_disegna_menu()
	else:
		_disegna_gioco()
	_posiziona_campo()
	match sopra:
		"regole":
			_disegna_regole()
		"diario":
			_disegna_diario()
		"zoom":
			_disegna_zoom()
		"finale":
			_disegna_finale()
		"personaggio":
			_disegna_scelta_personaggio()
		"moduli":
			_disegna_moduli()
	if tutorial != "" and not tut.is_empty() and sopra in ["", "zoom", "finale"] and schermata == "gioco":
		_disegna_tutorial()

# ------------------------------------------------------------------ menu
func _disegna_menu() -> void:
	var o := Vector2((size.x - 1920) / 2, (size.y - 1080) / 2)
	draw_texture_rect(tex("legno"), Rect2(Vector2.ZERO, size), false, Color(0.45, 0.48, 0.6))
	# copertina
	var rc := Rect2(o + Vector2(40, 40), Vector2(560, 637))
	if salvata != null:   # posto per «Riprendi la partita»
		rc = Rect2(o + Vector2(75, 40), Vector2(490, 557))
	draw_rect(rc.grow(5), Color(0.04, 0.05, 0.08))
	draw_texture_rect(tex("copertina"), rc, false)
	if salvata != null:
		_bottone(Rect2(o.x + 40, o.y + 618, 560, 70), "Riprendi la partita", _riprendi, VERDE, 30)
	# un riquadro solo per i tutorial, con il titolo sopra e tutte le partite guidate sotto
	var y := o.y + 704
	_acciaio(Rect2(o.x + 40, y, 560, 262))
	_scritta(Rect2(o.x + 62, y + 12, 516, 44), "Tutorial", f_tit, 34, ORO)
	var verde := Color(0.08, 0.42, 0.40)
	var righe := [[["D", "Detective", BLU], ["C", "Criminali", ROSSO], ["2", "In due", ORO.darkened(0.45)]],
		[["H", "Sherlock", BLU], ["M", "Moriarty", ROSSO], ["R", "Rain & Fog", verde]],
		[["V", "Van Helsing", BLU], ["W", "Dracula", ROSSO], ["S", "Solitario", verde]]]
	for i in 3:
		var bw: float = (516.0 - (righe[i].size() - 1) * 10) / righe[i].size()
		for j in righe[i].size():
			var q: Array = righe[i][j]
			var tq: String = q[0]
			_bottone(Rect2(o.x + 62 + j * (bw + 10), y + 62 + i * 62, bw, 54), q[1], func(): _inizia_tutorial(tq), q[2], 24)
	y = o.y + 980
	_bottone(Rect2(o.x + 40, y, 275, 60), "Regolamento", func(): sopra = "regole"; _apri_capitolo({"base": "rf" if _usa_rf() else "base"}.get(variante, variante)), ACCIAIO2, 25)
	_bottone(Rect2(o.x + 325, y, 275, 60), "Schermo intero", func(): rete.schermo_intero(), ACCIAIO2, 25)
	# preparazione
	var r := Rect2(o + Vector2(630, 40), Vector2(860, 1000))
	_acciaio(r)
	_scritta(Rect2(r.position + Vector2(30, 14), Vector2(800, 50)), "Prepara la partita", f_tit, 38, ORO)
	for j in 3:
		var va: String = ["base", "sherlock", "dracula"][j]
		_scelta(Rect2(r.position + Vector2(30 + j * 270, 70), Vector2(260, 56)), ["Gioco base", "Sherlock Holmes", "Dracula"][j], variante == va, func(): _cambia_variante(va); _pubblica(), 25)
	var yy := r.position.y + 140
	var passo := _passo_ruoli()
	for i in ruoli.size():
		_disegna_ruolo(i, Rect2(r.position.x + 30, yy, 800, passo - 5))
		yy += passo
	if ruoli.size() == 2:
		_carta_vecchia(Rect2(r.position.x + 30, yy, 800, 290))
		_paragrafo(Rect2(r.position.x + 52, yy + 16, 756, 264), "SOLITARIO E COOPERATIVO, con %d Agenti\n\nDa soli o in due guidate i Criminali. Al posto dei Detective ci sono gli Agenti numerati, che seguono uno schema fisso: inseguono chi è In Fuga, controllano i segnalini ?, e quando si incontrano si attivano di nuovo.\n\nOgni Criminale ha 3 Azioni. Si vince rubando 3 Tesori prima che si completino le tre manette." % rf.solo, f_testo, 26, INCHIOSTRO)
	if ruoli.size() == 3:
		_carta_vecchia(Rect2(r.position.x + 30, yy, 800, 150))
		_paragrafo(Rect2(r.position.x + 52, yy + 16, 756, 120), "Moriarty, da solo, vuole far esplodere tre Bombe in tre Aree diverse. Due Detective con due Agenti devono disinnescarle e completare tre volte il giro del Pericolo per arrestarlo.", f_testo, 25, INCHIOSTRO)
	yy = r.position.y + 740
	if variante == "dracula":
		_scritta(Rect2(r.position.x + 30, yy, 190, 46), "Facoltativi", f_tit, 23, CARTA)
		_scelta(Rect2(r.position.x + 225, yy, 300, 46), "Castello di Dracula: %s" % ("sì" if castello else "no"), castello, func(): castello = not castello, 21)
		_scelta(Rect2(r.position.x + 533, yy, 297, 46), "Ospedali: %s" % ("sì" if ospedali else "no"), ospedali, func(): ospedali = not ospedali, 21)
	if variante == "base" and rf.solo == 0 and not rf.sei:
		_scritta(Rect2(r.position.x + 30, yy, 190, 46), "Azioni", f_tit, 23, CARTA)
		_scelta(Rect2(r.position.x + 225, yy, 265, 46), "4 per personaggio", not due, func(): _cambia_due(false), 21)
		_scelta(Rect2(r.position.x + 498, yy, 332, 46), "In due: 4 in comune", due, func(): _cambia_due(true), 21)
	yy += 52
	if variante == "base" and rf.solo == 0 and rf.colpo == "":
		_scritta(Rect2(r.position.x + 30, yy, 190, 48), "Tesori da rubare", f_tit, 23, CARTA)
		_scelta(Rect2(r.position.x + 225, yy, 70, 48), "3", tesori == 3, func(): tesori = 3)
		_scelta(Rect2(r.position.x + 303, yy, 70, 48), "5", tesori == 5, func(): tesori = 5)
	_scritta(Rect2(r.position.x + 400, yy, 110, 48), "Velocità", f_tit, 23, CARTA)
	for i in 3:
		var k := i
		_scelta(Rect2(r.position.x + 512 + i * 108, yy, 102, 48), ["Lenta", "Normale", "Veloce"][i], velocita == i, func(): velocita = k, 20)
	if variante != "dracula":
		_bottone(Rect2(r.position.x + 30, yy + 54, 800, 46), ("Rain & Fog: " if variante == "base" else "Rain & Fog, Fan Made: ") + _moduli_txt(), func(): sopra = "moduli", Color(0.08, 0.42, 0.40), 22, true, _usa_rf())
	_bottone(Rect2(r.position.x + 30, r.position.y + 906, 800, 76), "Comincia la partita", func(): _inizia(), ROSSO, 40)
	# telefoni
	var q := Rect2(o + Vector2(1520, 40), Vector2(360, 1000))
	_acciaio(q)
	_scritta(Rect2(q.position + Vector2(20, 14), Vector2(320, 44)), "Gioca dal telefono", f_tit, 30, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_qr(Rect2(q.position + Vector2(30, 66), Vector2(300, 300)))
	_scritta(Rect2(q.position + Vector2(20, 374), Vector2(320, 62)), codice if codice != "" else "....", f_tit, 58, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	_paragrafo(Rect2(q.position + Vector2(24, 444), Vector2(312, 170)), "Inquadra il codice: mosse segrete, carte e taccuino stanno sul telefono, la TV fa da tabellone. Con lo stesso codice si gioca anche da lontano.", f_testo, 23, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	var yt := q.position.y + 630
	_scritta(Rect2(q.position.x + 24, yt, 312, 34), "Telefoni collegati", f_tit, 22, ORO)
	yt += 38
	if posti.is_empty():
		_scritta(Rect2(q.position.x + 24, yt, 312, 34), "Ancora nessuno", f_corsivo, 23, Color(CARTA, 0.7))
	for p in posti:
		var pp: int = p
		_box(Rect2(q.position.x + 20, yt, 320, 44), ACCIAIO2, Color(0.04, 0.05, 0.08), 2, 8)
		_scritta(Rect2(q.position.x + 34, yt, 210, 44), posti[p].nome, f_grasso, 24, CARTA)
		_bottone(Rect2(q.position.x + 250, yt + 5, 84, 34), "Togli", func(): rete.caccia(pp); _evento({"e": "via", "i": pp}), GRIGIO, 18)
		yt += 50
	if errore != "":
		_paragrafo(Rect2(q.position + Vector2(24, 900), Vector2(312, 90)), errore, f_testo, 20, Color(1, 0.6, 0.5))

func _passo_ruoli() -> float:
	return minf(149.0, 596.0 / ruoli.size())

func _alta_riga() -> float:
	return (_passo_ruoli() - 25) / (2.0 if _passo_ruoli() < 110 else 3.0)

func _moduli_txt() -> String:
	var sh := variante == "sherlock"
	if rf.solo > 0 and not sh:
		return "solitario, %d Agenti" % rf.solo
	var l := []
	for k in [["esp", "Esperti"], ["sei", "5-6 giocatori"], ["fer", "Ferite"], ["ind", "Indizi"]]:
		if rf[k[0]] and (not sh or k[0] in ["esp", "fer"]):
			l.append(k[1])
	if rf.colpo != "" and not sh:
		l.append("Colpo")
	return ", ".join(PackedStringArray(l)) if not l.is_empty() else "nessun modulo (tocca per sceglierli)"

func _disegna_ruolo(i: int, r: Rect2) -> void:
	var u: Dictionary = ruoli[i]
	var cri: bool = u.sq == "C"
	var h := r.size.y
	_box(r, Color(0.28, 0.10, 0.11) if cri else Color(0.06, 0.20, 0.29), Color(0.04, 0.05, 0.08), 3, 10)
	var ri := Rect2(r.position + Vector2(8, 8), Vector2(minf(124, (h - 16) * 0.93), h - 16))
	_ritratto(u.id, ri)
	_box(ri, Color.TRANSPARENT, ORO, 2, 4)
	var tx := ri.end.x + 14
	var tw := r.position.x + 546 - tx
	var pe: Array = {"agente": ["Gli Agenti", "Quinto giocatore", "", "I Turni degli Agenti", "Li guida da solo, con i rinforzi presi dalla Pianificazione."], "scagnozzo": ["Gli Scagnozzi", "Sesto giocatore", "", "I Turni degli Scagnozzi", "Li guida da solo, con i rinforzi presi dalla Pianificazione."]}.get(u.id, [])
	if pe.is_empty():
		pe = Dati.DPERS[u.id] if variante == "dracula" else Dati.PERS[u.id]
	_scritta(Rect2(tx, r.position.y + 6, tw, 32), pe[0], f_tit, 28 if h > 120 else 25, CARTA)
	var sotto := 38.0
	if h > 130:
		_scritta(Rect2(tx, r.position.y + 37, tw, 26), "%s - %s" % ["Criminale" if cri else "Detective", pe[1]], f_corsivo, 21, Color(CARTA, 0.75))
		sotto = 64.0
	_paragrafo(Rect2(tx, r.position.y + sotto, tw, h - sotto - 6), "%s. %s" % [pe[3], pe[4]], f_testo, 20, CARTA)
	# a destra: personaggio (e Giorno o Notte), chi lo guida, livello o nome
	var x := r.position.x + 556
	var basse := h < 105   # con sei posti i comandi stanno su due righe
	var rh := (h - 20) / (2.0 if basse else 3.0)
	var y := r.position.y + 7
	var bh := rh - 3
	if u.id in ["agente", "scagnozzo"]:
		_scritta(Rect2(x, y, 232, bh), "" if basse else "Rain & Fog", f_corsivo, 20, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	elif basse:
		_bottone(Rect2(x, y, 84, bh), "Cambia", func(): scegli_pers = i; sopra = "personaggio", ACCIAIO2, 18)
	elif variante == "dracula" and not cri:
		_bottone(Rect2(x, y, 124, bh), "Cambia", func(): scegli_pers = i; sopra = "personaggio", ACCIAIO2, 19)
		_bottone(Rect2(x + 128, y, 104, bh), "Notte" if u.mom == "N" else "Giorno", func(): _cambia_momento(i), Color(0.12, 0.30, 0.55) if u.mom == "N" else Color(0.62, 0.48, 0.05), 19)
	elif variante == "base" or not u.id in ["moriarty"]:
		if variante != "dracula":
			_bottone(Rect2(x, y, 232, bh), "Cambia personaggio", func(): scegli_pers = i; sopra = "personaggio", ACCIAIO2, 19)
	var xc := 0.0
	if basse:
		xc = 0.0 if u.id in ["agente", "scagnozzo"] else 88.0
	else:
		y += rh + 3
	_bottone(Rect2(x + xc, y, 232 - xc, bh), {"ia": "IA", "schermo": "Questo schermo" if basse else "Su questo schermo", "tel": "Telefono"}[u.tipo], func(): _cambia_controllo(i), {"ia": GRIGIO, "schermo": VERDE, "tel": BLU}[u.tipo], 21)
	y += rh + 3
	match u.tipo:
		"ia":
			for k in 3:
				var kk := k
				_scelta(Rect2(x + k * 78, y, 76, bh), ["Facile", "Normale", "Esperta"][k], u.liv == LIVELLI[k], func(): u.liv = LIVELLI[kk]; _accoppia(i), 17)
		"schermo":
			_box(Rect2(x, y, 232, bh), CARTA, INCHIOSTRO, 2, 6)
			_scritta(Rect2(x + 10, y, 212, bh), u.nome, f_testo, 23, INCHIOSTRO)
			_zona(Rect2(x, y, 232, bh), func(): _modifica_nome(i))
		"tel":
			_scritta(Rect2(x, y, 232, bh), u.nome, f_grasso, 25, ORO, HORIZONTAL_ALIGNMENT_CENTER)

## i moduli di Rain & Fog: si possono combinare, tranne il solitario che si gioca per conto suo
func _disegna_moduli() -> void:
	_velo()
	if variante == "sherlock":
		_disegna_moduli_sherlock()
		return
	var r := Rect2(size / 2 - Vector2(820, 450), Vector2(1640, 900))
	_acciaio(r)
	_scritta(Rect2(r.position + Vector2(40, 18), Vector2(1100, 50)), "Rain & Fog: scegli i moduli", f_tit, 40, ORO)
	_bottone(Rect2(r.end.x - 220, r.position.y + 20, 190, 52), "Fatto", func(): sopra = "", VERDE)
	var solo: bool = rf.solo > 0
	var voci := [
		["esp", "Esperti", "ped_agente_e", "Agenti e Scagnozzi Esperti: un dado migliore. Gli Agenti Esperti mettono Posti di Blocco sulle strade, gli Scagnozzi Esperti impediscono di indagare nella loro Città."],
		["sei", "5 o 6 giocatori", "num_att", "Un giocatore guida gli Agenti e uno gli Scagnozzi, e chiamano rinforzi dalla Pianificazione. Comprende gli Esperti."],
		["fer", "Ferite", "", "Chi è colpito e non ha carte da scartare prende carte Ferita: occupano posto in mano finché non ci si cura."],
		["ind", "Indizi", "i0", "I Detective cercano Indizi: ognuno fa salire di più il Pericolo quando si scopre un Criminale."]]
	for j in 4:
		var q: Array = voci[j]
		var c := Rect2(r.position + Vector2(40 + j * 392, 92), Vector2(380, 290))
		var su: bool = rf[q[0]] and not solo
		_box(c, Color(0.08, 0.34, 0.33) if su else ACCIAIO2, ORO if su else Color(0.04, 0.05, 0.08), 4, 10)
		_img("tes/" + q[2] if q[2] != "" else "carte/ferita", Rect2(c.position + Vector2(12, 12), Vector2(90, 100)))
		_scritta(Rect2(c.position + Vector2(112, 18), Vector2(256, 40)), q[1], f_tit, 28, ORO)
		_scritta(Rect2(c.position + Vector2(112, 62), Vector2(256, 34)), "si usa" if su else "non si usa", f_corsivo, 24, CARTA)
		_paragrafo(Rect2(c.position + Vector2(16, 120), Vector2(348, 160)), q[3], f_testo, 23, CARTA)
		var k: String = q[0]
		_zona(c, func(): _tocca_modulo(k))
	var y := r.position.y + 400
	_scritta(Rect2(r.position.x + 40, y, 900, 36), "Un Colpo al posto dei Tesori", f_tit, 27, ORO)
	var col := [["", "Nessun Colpo", "", "Si rubano i Tesori, come nel gioco base."],
		["corona", "La corona", "regina", "La Regina viaggia per l'Europa: prendetele la corona prima che torni a Londra."],
		["lingotti", "I lingotti", "treno", "L'Orient Express corre verso Parigi carico d'oro: fermatelo lungo la strada."],
		["bracciale", "Il braccialetto", "castello", "È in uno di tre castelli: scoprite quale, mentre i Detective mettono le Guardie."]]
	for j in 4:
		var q: Array = col[j]
		var c := Rect2(r.position + Vector2(40 + j * 392, 440), Vector2(380, 190))
		var su: bool = rf.colpo == q[0] and not solo
		_box(c, Color(0.08, 0.34, 0.33) if su else ACCIAIO2, ORO if su else Color(0.04, 0.05, 0.08), 4, 10)
		if q[2] != "":
			_img("tes/" + q[2], Rect2(c.position + Vector2(12, 12), Vector2(100, 80)))
		_scritta(Rect2(c.position + Vector2(122 if q[2] != "" else 16, 26), Vector2(246, 44)), q[1], f_tit, 28, ORO)
		_paragrafo(Rect2(c.position + Vector2(16, 98), Vector2(348, 86)), q[3], f_testo, 23, CARTA)
		var k: String = q[0]
		_zona(c, func(): rf.colpo = k; rf.solo = 0; _cambia_moduli())
	y = r.position.y + 650
	_scritta(Rect2(r.position.x + 40, y, 1100, 36), "Solitario e cooperativo: i Criminali contro gli Agenti automatici", f_tit, 27, ORO)
	for j in 5:
		var n: int = [0, 5, 6, 7, 8][j]
		_scelta(Rect2(r.position.x + 40 + j * 314, y + 42, 302, 62), ["No", "Facile: 5 Agenti", "Normale: 6 Agenti", "Difficile: 7 Agenti", "Impossibile: 8 Agenti"][j], rf.solo == n, func(): rf.solo = n; _cambia_moduli(), 24)
	_paragrafo(Rect2(r.position.x + 40, y + 118, 1560, 120), "I moduli si possono combinare. Il solitario si gioca invece da solo, con le regole del gioco base e senza Detective. Le regole complete sono nel Regolamento.", f_testo, 25, CARTA)

## variante Fan Made: di Rain & Fog si portano in Sherlock Holmes solo Esperti e Ferite
func _disegna_moduli_sherlock() -> void:
	var r := Rect2(size / 2 - Vector2(620, 330), Vector2(1240, 660))
	_acciaio(r)
	_scritta(Rect2(r.position + Vector2(40, 18), Vector2(940, 50)), "Rain & Fog con Sherlock Holmes", f_tit, 40, ORO)
	_bottone(Rect2(r.end.x - 220, r.position.y + 20, 190, 52), "Fatto", func(): sopra = "", VERDE)
	var rt := Rect2(r.position + Vector2(40, 88), Vector2(1160, 106))
	_carta_vecchia(rt)
	_scritta(Rect2(rt.position + Vector2(22, 12), Vector2(190, 82)), "Fan Made", f_tit, 38, ROSSO)
	_paragrafo(Rect2(rt.position + Vector2(232, 16), Vector2(906, 80)), "Questa combinazione non è nei regolamenti ufficiali: è una variante della ludoteca. I dettagli sono nel Regolamento, capitolo Sherlock Holmes.", f_testo, 26, INCHIOSTRO)
	var voci := [
		["esp", "Esperti", "tes/ped_scagnozzo_e", "Con una carta gialla un Agente diventa Esperto, con una viola uno Scagnozzo. Il loro dado è migliore. Gli Agenti Esperti mettono Posti di Blocco; dove c'è uno Scagnozzo Esperto non si indaga, nemmeno per cercare la Bomba."],
		["fer", "Ferite", "carte/ferita", "Chi è colpito e non ha carte da scartare prende carte Ferita. Vale anche per le esplosioni: occupano posto in mano finché non ci si cura con un'Azione."]]
	for j in 2:
		var q: Array = voci[j]
		var c := Rect2(r.position + Vector2(40 + j * 590, 214), Vector2(570, 400))
		var su: bool = rf[q[0]]
		_box(c, Color(0.08, 0.34, 0.33) if su else ACCIAIO2, ORO if su else Color(0.04, 0.05, 0.08), 4, 10)
		_img(q[2], Rect2(c.position + Vector2(18, 18), Vector2(120, 140)))
		_scritta(Rect2(c.position + Vector2(160, 34), Vector2(390, 50)), q[1], f_tit, 38, ORO)
		_scritta(Rect2(c.position + Vector2(160, 92), Vector2(390, 40)), "si usa" if su else "non si usa", f_corsivo, 30, CARTA)
		_paragrafo(Rect2(c.position + Vector2(22, 180), Vector2(526, 206)), q[3], f_testo, 28, CARTA)
		var k: String = q[0]
		_zona(c, func(): _tocca_modulo(k))

func _tocca_modulo(k: String) -> void:
	if variante == "sherlock":
		rf[k] = not rf[k]
		if k == "esp" and not rf.esp:
			rf.sei = false
		_cambia_moduli()
		return
	rf[k] = not rf[k] or rf.solo > 0
	if k == "sei" and rf.sei:
		rf.esp = true
	if k == "esp" and not rf.esp:
		rf.sei = false
	rf.solo = 0
	_cambia_moduli()

func _modifica_nome(i: int) -> void:
	campo_i = i
	campo.text = ruoli[i].nome
	campo.visible = true
	campo.grab_focus()
	campo.select_all()

func _nome_fatto() -> void:
	if campo_i >= 0 and campo_i < ruoli.size():
		var t := campo.text.strip_edges().left(14)
		if t != "":
			ruoli[campo_i].nome = t
			_accoppia(campo_i)
	campo_i = -1
	campo.visible = false

func _posiziona_campo() -> void:
	if campo.visible and schermata == "menu" and campo_i >= 0:
		campo.position = Vector2((size.x - 1920) / 2 + 630 + 30 + 556, (size.y - 1080) / 2 + 40 + 140 + campo_i * _passo_ruoli() + _alta_riga() * (1 if _passo_ruoli() < 110 else 2) + (10 if _passo_ruoli() < 110 else 13))
		campo.size = Vector2(232, _alta_riga() - 3)
	elif campo.visible:
		campo.visible = false

func _disegna_scelta_personaggio() -> void:
	_velo()
	var u: Dictionary = ruoli[scegli_pers]
	var r := Rect2(size / 2 - Vector2(930, 440), Vector2(1860, 880))
	_acciaio(r)
	var dr := variante == "dracula"
	_scritta(Rect2(r.position + Vector2(40, 18), Vector2(1100, 50)), "Scegli il %s" % ("Cacciatore" if dr else ("Criminale" if u.sq == "C" else "Detective")), f_tit, 40, ORO)
	_bottone(Rect2(r.end.x - 220, r.position.y + 20, 190, 52), "Chiudi", func(): sopra = "", ROSSO)
	var l: Array = CACCIATORI if dr else TUTTI.filter(func(id): return u.sq in Dati.PERS[id][2] and not (due and variante == "base" and id == "naira"))
	var col := 3 if dr else (8 if l.size() > 12 else 6)
	var cw := (r.size.x - 40) / col
	for n in l.size():
		var id: String = l[n]
		var pe: Array = Dati.DPERS[id] if dr else Dati.PERS[id]
		var c := Rect2(r.position + Vector2(20 + (n % col) * cw, 92 + (n / col) * 385), Vector2(cw - 10, 372))
		_box(c, ACCIAIO2, ORO if id == u.id else Color(0.04, 0.05, 0.08), 4, 8)
		_ritratto(id, Rect2(c.position + Vector2(8, 8), Vector2(c.size.x - 16, 176)), 0.5)
		var w := c.size.x - 20
		_scritta(Rect2(c.position + Vector2(10, 188), Vector2(w, 32)), pe[0], f_tit, 25, ORO)
		_scritta(Rect2(c.position + Vector2(10, 218), Vector2(w, 24)), pe[3], f_grasso, 20, CARTA)
		_paragrafo(Rect2(c.position + Vector2(10, 244), Vector2(w, 122)), pe[4], f_testo, 19, CARTA)
		_zona(c, func(): _cambia_personaggio(scegli_pers, id); sopra = "")

func _qr(r: Rect2) -> void:
	_box(r, Color.WHITE, INCHIOSTRO, 3, 8)
	if qr_mod == "":
		_paragrafo(r.grow(-40), "Il codice compare quando il gioco è aperto dal sito", f_corsivo, 24, GRIGIO, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var n := int(sqrt(float(qr_mod.length())))
	var lato := (minf(r.size.x, r.size.y) - 24.0) / n
	var o := r.position + (r.size - Vector2(lato, lato) * n) / 2.0
	for yy in n:
		for xx in n:
			if qr_mod[yy * n + xx] == "1":
				draw_rect(Rect2(o + Vector2(xx, yy) * lato, Vector2(lato + 0.6, lato + 0.6)), Color.BLACK)

# ------------------------------------------------------------------ partita
func _disegna_gioco() -> void:
	M = Rect2(262, 62, size.x - 262 - 586, size.y - 62 - 192)
	_limita()
	_disegna_mappa()
	# cornice attorno alla mappa (copre quello che esce)
	draw_rect(Rect2(0, 0, size.x, M.position.y), NOTTE)
	draw_rect(Rect2(0, 0, M.position.x, size.y), NOTTE)
	draw_rect(Rect2(M.end.x, 0, size.x - M.end.x, size.y), NOTTE)
	draw_rect(Rect2(0, M.end.y, size.x, size.y - M.end.y), NOTTE)
	_box(M.grow(3), Color.TRANSPARENT, Color(0.36, 0.40, 0.52), 4, 6)
	_disegna_barra()
	_disegna_squadre()
	_disegna_destra()
	_disegna_mano()
	_disegna_mostra()
	if not replay.is_empty():
		return
	var chi := _chi()
	if sopra == "" and m.s.vince == "" and not _qui(chi).is_empty() and not _vede(m.chi_tocca().sq) and _ora() >= prossimo - 0.3:
		_disegna_sipario(_qui(chi))

func _disegna_sipario(chi: Array) -> void:
	_velo(0.82)
	var r := Rect2(size / 2 - Vector2(420, 210), Vector2(840, 420))
	_carta_vecchia(r)
	var sq := _sq_di(chi[0])
	_ritratto(_id_di(chi[0]), Rect2(r.position + Vector2(30, 40), Vector2(220, 280)))
	_scritta(Rect2(r.position + Vector2(280, 40), Vector2(530, 60)), "Tocca a %s" % Motore.new()._lista(chi.map(func(p): return ctrl[p].nome)), f_tit, 42, ROSSO if sq == "C" else BLU)
	_paragrafo(Rect2(r.position + Vector2(280, 112), Vector2(530, 190)), "Sullo schermo stanno per comparire le carte%s.\n\n%s" % ([" e la posizione segreta di Dracula" if sq == "C" else " dei Cacciatori", "Cacciatori, giratevi!" if sq == "C" else "Dracula, girati!"] if m.vampiro() else [" e le posizioni segrete dei Criminali" if sq == "C" else " dei Detective", "Detective, giratevi!" if sq == "C" else "Criminali, giratevi!"]), f_testo, 28, INCHIOSTRO)
	_bottone(Rect2(r.position + Vector2(280, 324), Vector2(530, 72)), "Sono io, mostra", func(): sipario = sq, VERDE, 32)

func _disegna_mappa() -> void:
	draw_rect(M, Color(0.12, 0.2, 0.3))
	var k := _scala()
	var a := _a_mappa(M.position)
	var b := _a_mappa(M.end)
	var src := Rect2(a, b - a).intersection(Rect2(0, 0, MW, MH))
	draw_texture_rect_region(tex("mappa"), Rect2(_a_schermo(src.position), src.size * k), src)
	if not replay.is_empty():
		_disegna_replay()
		return
	var zz := clampf(z, 1.0, 2.2)
	var q := k / z * zz   # i pezzi crescono con lo zoom, ma non troppo
	# Aree in Tensione, pioggia, sabotaggio
	for ar in m.s.tens:
		_segna_area(ar, Color(1, 0.35, 0.05, 0.30), q)
	if m.s.pioggia != "":
		_segna_area(m.s.pioggia, Color(0.35, 0.6, 1, 0.30), q)
	if m.s.sab != "":
		_segna_area(m.s.sab, Color(0.1, 0.1, 0.1, 0.40), q)
	if not m.s.dec.is_empty() and m.s.dec[0].has("a") and m.s.dec[0].k in ["posiziona", "chiparte", "indizio"] and m.s.dec[0].a != "" and _posso():
		_segna_area(m.s.dec[0].a, Color(1, 0.9, 0.4, 0.22), q)
	# segreti dei Criminali
	if _vede("C"):
		for t in m.s.tes:
			var p := _a_schermo(_citta_pos(t.c))
			draw_arc(p, 52 * q, 0, TAU, 40, Color(ORO, 0.9), 5 * q, true)
			_img("tes/" + t.id, Rect2(p + Vector2(-88, -78) * q, Vector2(76, 62) * q))
		if m.s.bomba != "":
			_img("tes/bomba", Rect2(_a_schermo(_citta_pos(m.s.bomba)) + Vector2(-70, -70) * q, Vector2(56, 56) * q))
		for i in m.nascosti():
			var tac: Array = m.s.pers[i].tac.slice(-4)
			for j in range(1, tac.size()):
				var p0 := _a_schermo(_citta_pos(tac[j - 1]))
				var p1 := _a_schermo(_citta_pos(tac[j]))
				draw_dashed_line(p0, p1, Color(COL_SEG[i % 2], 0.35 + 0.2 * j), 5 * q, 14 * q, true, true)
	# mosse possibili
	var colp := Color(1, 0.92, 0.4)
	var t := 0.5 + 0.5 * sin(_ora() * 5.0)
	var visti := {}
	for o in _opz_mappa():
		if visti.has(o.c):
			continue
		visti[o.c] = true
		var p := _a_schermo(_citta_pos(o.c))
		draw_circle(p, 40 * q, Color(colp, 0.20 + 0.12 * t))
		draw_arc(p, (40 + 3 * t) * q, 0, TAU, 36, colp, 4.5 * q, true)
		if o.t == "muovi" and o.b[0] == "P" and m.s.fase == "C" and not resta_fuga:
			var av: Dictionary = m.arrivi(o.b).get(o.c, {"a": []})
			for j in av.a.size():
				_img("tes/avviso", Rect2(p + Vector2(18 + j * 20, -56) * q, Vector2(30, 30) * q))
	if not consiglio.is_empty() and str(consiglio.get("c", "")) != "" and _posso():
		draw_arc(_a_schermo(_citta_pos(consiglio.c)), 56 * q, 0, TAU, 36, Color(0.5, 1, 0.5), 7 * q, true)
	# segnalini Indagine, Avvistamenti, tracce
	if aiuti:
		for i in m.nascosti():
			for c in m.segnalini(i):
				_img("tes/" + ["q_rosso", "q_giallo"][i % 2], Rect2(_a_schermo(_citta_pos(c)) + Vector2(-64 + 84 * (i % 2), -34) * q, Vector2(44, 44) * q))
	else:
		for c in note:
			for i in 2:
				if int(note[c]) & (1 << i):
					_img("tes/" + ["q_rosso", "q_giallo"][i], Rect2(_a_schermo(_citta_pos(c)) + Vector2(-64 + 84 * i, -34) * q, Vector2(44, 44) * q))
	for c in m.s.avv:
		_img("tes/avviso", Rect2(_a_schermo(_citta_pos(c)) + Vector2(20, -66) * q, Vector2(44, 44) * q))
	for c in m.s.tracce:
		var p := _a_schermo(_citta_pos(c)) + Vector2(0, 56) * q
		_box(Rect2(p - Vector2(44, 13) * q, Vector2(88, 26) * q), Color(0.1, 0.1, 0.12, 0.85), ORO, 2, 5)
		_scritta(Rect2(p - Vector2(42, 13) * q, Vector2(84, 26) * q), "PASSATO", f_tit, int(17 * q), ORO, HORIZONTAL_ALIGNMENT_CENTER)
	for c in m.s.esplose:
		_img("tes/esplosione", Rect2(_a_schermo(_citta_pos(c)) + Vector2(-28, -28) * q, Vector2(56, 56) * q), Color(1, 1, 1, 0.85))
	for x in _segni_mappa(_vede("C")):
		_disegna_segno(x, q)
	_disegna_pedine(q)
	_disegna_lampi(q)
	# ultime notizie
	var n: int = m.s.diario.size()
	var rr := Rect2(M.position.x + 10, M.end.y - 66, M.size.x - 20, 58)
	_box(rr, Color(0.04, 0.05, 0.08, 0.80), Color(ORO, 0.5), 1, 6)
	for j in mini(2, n):
		_scritta(Rect2(rr.position + Vector2(14, 29 - j * 27), Vector2(rr.size.x - 28, 27)), m.s.diario[n - 1 - j].t, f_testo, 22, Color(CARTA, 1.0 - 0.35 * j))
	_zona(rr, func(): sopra = "diario")
	if _ora() - messaggio_t < 2.4:
		var al := clampf((2.4 - (_ora() - messaggio_t)) * 2, 0, 1)
		var rm := Rect2(M.get_center().x - 380, M.position.y + 20, 760, 62)
		_box(rm, Color(0.04, 0.05, 0.08, 0.88 * al), Color(ORO, al), 3, 8)
		_scritta(rm.grow(-12), messaggio, f_tit, 30, Color(ORO, al), HORIZONTAL_ALIGNMENT_CENTER)
	if z > 1.01:
		_bottone(Rect2(M.end.x - 150, M.position.y + 12, 138, 42), "Tutta la mappa", func(): z = 1.0; _limita(), ACCIAIO2, 17)

## i segni delle espansioni sulla mappa, uguali per il tavolo e per i telefoni:
## [immagine, Città (o strada "a|b"), dx, dy, larghezza, scritta]. Con «segreti» ci sono anche quelli che vede solo la squadra C.
func _segni_mappa(segreti: bool) -> Array:
	var r := []
	var s := m.s
	if m.vampiro():
		if s.osp:
			for c in Dati.OSPEDALI:
				r.append(["ospedale", c, 52 if c == "mosca" else -52, 8, 44, ""])
		if s.cast:
			r.append(["castello_dracula", "castello", 0, -8, 96, ""])
		for x in s.rel:
			var n: int = s.rel.filter(func(y): return y.c == x.c).find(x)
			r.append(["r_" + x.r, x.c, 50 + n * 22, -34 + n * 8, 38, ""])
		for t in s.tane:
			r.append(["tana_" + t, s.tane[t], 0, 40, 76, ""])
		for q in [["t_ostia", s.ostia], ["t_croce", s.croce]]:
			if q[1] != "":
				r.append([q[0], q[1], -50, -44, 44, ""])
		if segreti:
			for x in s.prep:
				r.append(["ped_servo", x.k, -44, -10, 36, "pronto"])
		return r
	for x in s.blocchi:
		r.append(["blocco", x, 0, 0, 62, ""])
	for x in s.ind.map:
		r.append([x.id, x.c, 54, 14, 62, ""])
	if not s.colpo.is_empty():
		var id: String = s.colpo.id
		for j in range(s.colpo.nf, 2):
			r.append(["lente%d" % (j + 1), s.colpo.info[j], -50, 16, 44, ""])
		if segreti:
			for j in range(s.colpo.pf, 2):
				r.append(["maschera%d" % (j + 1), s.colpo.piani[j], 50, 16, 44, ""])
		if id == "bracciale":
			for c in Motore.CASTELLI:
				var g := int(s.colpo.gcast.get(c, 0))
				r.append(["castello", c, 0, 44, 70, "" if g == 0 else ("1 Guardia" if g == 1 else "%d Guardie" % g)])
				if segreti and (c in s.colpo.visti or s.colpo.pf >= 2):
					r.append(["bracciale" if c == s.colpo.vero else "vuoto", c, 46, 34, 48, ""])
		elif s.colpo.pos >= 0:
			if id == "corona":
				r.append(["regina", Motore.TOUR[mini(s.colpo.pos, 8)], 52, -30, 56, ""])
			else:
				var t := m.treno()
				r.append(["treno", t[0] if t.size() == 1 else "%s|%s" % t, 0, -34 if t.size() == 1 else 0, 88, ""])
	return r

func _disegna_segno(x: Array, q: float) -> void:
	var p := _a_schermo(_citta_pos(x[1])) + Vector2(x[2], x[3]) * q
	var l: float = x[4] * q
	if x[0].begins_with("lente") or x[0].begins_with("maschera"):
		var col := BLU if x[0].begins_with("lente") else ROSSO
		draw_circle(p, l * 0.5, Color(0.04, 0.05, 0.08))
		draw_circle(p, l * 0.43, col)
		_scritta(Rect2(p - Vector2(l, l) / 2, Vector2(l, l)), x[0].right(1), f_tit, int(l * 0.62), CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	elif x[0] == "vuoto":
		draw_line(p - Vector2(l, l) * 0.3, p + Vector2(l, l) * 0.3, ROSSO, 7 * q, true)
		draw_line(p + Vector2(-l, l) * 0.3, p + Vector2(l, -l) * 0.3, ROSSO, 7 * q, true)
	else:
		_img("tes/" + x[0], Rect2(p - Vector2(l, l) / 2, Vector2(l, l)))
	if x[5] != "":
		var rr := Rect2(p + Vector2(-46, l / q * 0.36) * q, Vector2(92, 22) * q)
		_box(rr, Color(0.04, 0.05, 0.08, 0.85), ORO, 1, 4)
		_scritta(rr.grow(-3), x[5], f_tit, int(16 * q), ORO, HORIZONTAL_ALIGNMENT_CENTER)

## riquadro informativo delle espansioni, anche per i telefoni: righe di testo
func _riepilogo(segreti: bool) -> Array:
	var s := m.s
	var r := []
	var nc := func(c): return Motore.nome_citta(c)
	if m.vampiro():
		r.append("%s. Oscurità %d su 12, Eventi rimasti %d." % ["Notte" if s.mom == "N" else "Giorno", s.osc, s.ev.size()])
		r.append("Valigia: %s." % (m._lista(s.val.map(func(x): return Dati.RELIQUIE[x])) if not s.val.is_empty() else "vuota"))
		r.append("Tane: %s. Servi in gioco: %d, in preparazione: %d." % [m._lista(s.tane.keys().map(func(t): return "%s (%s)" % [Dati.TANE[t].get_slice(":", 0), nc.call(s.tane[t])])) if not s.tane.is_empty() else "nessuna", m.in_gioco("S").size(), s.prep.size()])
		return r
	if not s.colpo.is_empty():
		var c: Dictionary = s.colpo
		r.append("Il Colpo: %s." % Motore._min(Motore.COLPI[c.id].n))
		for j in 2:
			var q: Dictionary = Motore.COLPI[c.id].q[j]
			var cosa := []
			for k in ["V", "G", "P"]:
				if q[k] > 0:
					cosa.append("%d %s" % [q[k], Motore.NOME_RIS[k]])
			r.append("%d. Costa %s, Lucchetti %d. Piano: %s. Informazioni: %s." % [j + 1, m._lista(cosa), c.luc[j], "fatto" if c.pf > j else (nc.call(c.piani[j]) if segreti else "Città segreta"), "trovate" if c.nf > j else nc.call(c.info[j])])
		if c.id != "bracciale":
			r.append("Guardie: %d." % c.gua)
	if m.rf("ind"):
		r.append("Indizi trovati: %d. Ogni scoperta vale %d Pericolo." % [s.ind.presi.size(), 1 + s.ind.presi.size()])
	if m.sherlock() and (m.rf("esp") or m.rf("fer")):
		r.append("Variante Fan Made: Rain & Fog con Sherlock Holmes.")
	if m.rf("esp"):
		r.append("Posti di Blocco sulle strade: %d." % s.blocchi.size())
	if m.solo():
		r.append("Solitario: %d Agenti automatici." % s.ag.size())
	return r

func _segna_area(a: String, col: Color, q: float) -> void:
	for c in Motore.AREA_CITTA[a]:
		draw_circle(_a_schermo(_citta_pos(c)), 62 * q, col)

func _disegna_pedine(q: float) -> void:
	var gruppi := {}
	for b in m.pedine("C") + m.pedine("D"):
		if not pos.has(b):
			pos[b] = _citta_pos(m.pezzo(b).c)
		if not strada.has(b) and pos[b].distance_to(_citta_pos(m.pezzo(b).c)) > 2.0:
			pos[b] = _citta_pos(m.pezzo(b).c)
		var k := "%d,%d" % [pos[b].x / 12, pos[b].y / 12]
		if not gruppi.has(k):
			gruppi[k] = []
		gruppi[k].append(b)
	if _vede("C"):
		for i in m.nascosti():
			var c: String = m.s.pers[i].c
			if c != "":
				var p := _a_schermo(_citta_pos(c)) + Vector2(0, -18 + 22 * (i % 2)) * q
				_pedina("P%d" % i, p + Vector2(34 + 20 * (i % 2), 0) * q, q, 0.72)
	for k in gruppi:
		var l: Array = gruppi[k]
		for j in l.size():
			var dx := (j - (l.size() - 1) / 2.0) * minf(52.0, 150.0 / l.size())
			_pedina(l[j], _a_schermo(pos[l[j]]) + Vector2(dx, 10) * q, q)

func _pedina(b: String, p: Vector2, q: float, alfa := 1.0) -> void:
	var pz := m.pezzo(b)
	if b[0] == "A" and m.solo():
		# gli Agenti numerati del solitario: gialli se devono ancora attivarsi
		var l := 62.0 * q
		var rr := Rect2(p - Vector2(l / 2, l), Vector2(l, l * 1.1))
		draw_texture_rect(tex("tes/num_att" if pz.get("att", false) else "tes/num_off"), rr, false, Color(1, 1, 1, alfa))
		_scritta(Rect2(rr.position + Vector2(0, l * 0.58), Vector2(l, l * 0.5)), str(int(b.substr(1)) + 1), f_tit, int(34 * q), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, int(8 * q))
		return
	var id: String = {"A": "agente", "S": "servo" if m.vampiro() else "scagnozzo", "B": "brigante"}.get(b[0], "")
	if id == "":
		id = pz.id
	elif pz.get("esp", false):
		id += "_e"
	var t := tex("tes/ped_" + id)
	var h := (108.0 if b[0] == "P" else 92.0) * q
	if m.vampiro() and b[0] != "P":
		h = 84.0 * q
	var w := h * t.get_width() / t.get_height()
	var attivo: bool = m.s.attivo == b or (m.s.attivo in GRUPPI_PED and sel_b == b and _posso())
	draw_set_transform(p, 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, w * 0.5, Color(0, 0, 0, 0.45 * alfa))
	if attivo:
		draw_arc(Vector2.ZERO, w * 0.62, 0, TAU, 32, Color(1, 0.9, 0.4), 6 * q, true)
	draw_set_transform(Vector2.ZERO)
	if pz.sdr:
		draw_set_transform(p + Vector2(h * 0.4, 0), PI / 2, Vector2.ONE)
		draw_texture_rect(t, Rect2(-w / 2, -h * 0.2, w, h), false, Color(0.7, 0.7, 0.7))
		draw_set_transform(Vector2.ZERO)
		return
	draw_texture_rect(t, Rect2(p - Vector2(w / 2, h), Vector2(w, h)), false, Color(1, 1, 1, alfa))
	if b[0] != "P" and not m.vampiro():
		var c := p + Vector2(w * 0.36, -h * 0.12)
		draw_circle(c, 13 * q, Color(0.05, 0.06, 0.1))
		draw_circle(c, 11 * q, BLU if b[0] == "A" else ROSSO)
		_scritta(Rect2(c - Vector2(11, 11) * q, Vector2(22, 22) * q), str(int(b.substr(1)) + 1), f_tit, int(18 * q), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

func _disegna_lampi(q: float) -> void:
	for l in lampi.duplicate():
		var e: float = _ora() - l.t0
		if e < 0:
			continue
		var dur := 2.0 if l.t != "" else 0.9
		if e > dur:
			lampi.erase(l)
			continue
		var p := _a_schermo(_citta_pos(l.c))
		var a := clampf((dur - e) * 2, 0, 1)
		draw_arc(p, (30 + 70 * minf(e, 0.7)) * q, 0, TAU, 40, Color(l.col, a * 0.9), 6 * q, true)
		if l.get("boom", false):
			for j in 14:
				var v := Vector2.from_angle(j * TAU / 14 + 0.3) * (40 + 190 * minf(e, 1.0)) * q
				draw_circle(p + v, maxf(2, (26 - 12 * e)) * q, Color(1, 0.45 + 0.3 * (j % 2), 0.1, a * 0.8))
			draw_circle(p, (60 + 60 * e) * q, Color(1, 0.75, 0.3, a * 0.35))
		if l.get("lente", false) and e < 1.2:
			var lp := p + Vector2(cos(e * 5) * 12, sin(e * 5) * 8 - 20) * q
			draw_circle(lp, 26 * q, Color(0.85, 0.95, 1, 0.25 * a))
			draw_arc(lp, 26 * q, 0, TAU, 30, Color(0.75, 0.6, 0.3, a), 6 * q, true)
			draw_line(lp + Vector2(19, 19) * q, lp + Vector2(46, 46) * q, Color(0.4, 0.26, 0.12, a), 10 * q, true)
		if l.t != "":
			var w := f_tit.get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * q)).x
			_scritta(Rect2(p + Vector2(-w / 2 - 8, (-130 - 22 * e) * q), Vector2(w + 16, 36 * q)), l.t, f_tit, int(30 * q), Color(l.col, a), HORIZONTAL_ALIGNMENT_CENTER, int(9 * q), Color(0.03, 0.03, 0.06, a))

func _disegna_mostra() -> void:
	if mostra.is_empty():
		return
	var e: float = _ora() - mostra.t0
	if e > mostra.d:
		mostra = {}
		return
	var k := clampf(e * 4, 0, 1) * clampf((mostra.d - e) * 5, 0, 1)
	var c := M.get_center()
	match mostra.k:
		"evento", "speciale":
			var h := minf(612.0, M.size.y - 90) * (0.8 + 0.2 * k)
			var w := h * 400 / 612
			_box(Rect2(c - Vector2(w, h) / 2, Vector2(w, h)).grow(6), Color(0, 0, 0, 0.5 * k), Color.TRANSPARENT, 0, 20)
			draw_texture_rect(tex("carte/" + mostra.c), Rect2(c - Vector2(w, h) / 2, Vector2(w, h)), false, Color(1, 1, 1, k))
		"dado":
			var f: String = mostra.f
			if e < mostra.d * 0.45:
				var facce := ["colpito", "minaccia", "mancato"]
				if f.begins_with("r_"):
					facce = ["r_acqua", "r_croce", "r_aglio", "r_specchio", "r_paletto", "r_ostia"]
				elif f in ["dmorso", "dartiglio", "dminaccia"]:
					facce = ["dmorso", "dartiglio", "dminaccia"]
				f = facce[int(e * 16) % facce.size()]
			var lato := 150.0
			var giro := (1.0 - clampf(e / (mostra.d * 0.45), 0, 1)) * 5.0
			_box(Rect2(c - Vector2(260, 140), Vector2(520, 280)), Color(0.04, 0.05, 0.08, 0.86 * k), Color(ORO, k), 3, 12)
			draw_set_transform(c + Vector2(0, -18), giro, Vector2.ONE)
			draw_texture_rect(tex("tes/" + ("" if f.begins_with("r_") else "dado_") + f), Rect2(-lato / 2 * (0.8 if f.begins_with("r_") else 1.0), -lato / 2, lato * (0.8 if f.begins_with("r_") else 1.0), lato), false, Color(1, 1, 1, k))
			draw_set_transform(Vector2.ZERO)
			if e > mostra.d * 0.45:
				_scritta(Rect2(c + Vector2(-240, 70), Vector2(480, 54)), _nome_dado(f, mostra.get("ok", false)), f_tit, 42, Color(ORO, k), HORIZONTAL_ALIGNMENT_CENTER)
		"furto":
			_box(Rect2(c - Vector2(380, 190), Vector2(760, 380)), Color(0.04, 0.05, 0.08, 0.88 * k), Color(ORO, k), 4, 12)
			_img("tes/" + mostra.id, Rect2(c - Vector2(200, 170), Vector2(400, 230)), Color(1, 1, 1, k))
			_scritta(Rect2(c + Vector2(-360, 66), Vector2(720, 50)), "COLPO RIUSCITO!" if not m.s.colpo.is_empty() else "TESORO RUBATO!", f_tit, 44, Color(1, 0.4, 0.3, k), HORIZONTAL_ALIGNMENT_CENTER)
			_scritta(Rect2(c + Vector2(-360, 120), Vector2(720, 44)), "%s, %s" % [Dati.TESORI[mostra.id][0], Motore.nome_citta(mostra.c)], f_testo, 30, Color(CARTA, k), HORIZONTAL_ALIGNMENT_CENTER)

func _nome_dado(f: String, ok := false) -> String:
	if f.begins_with("r_"):
		return Motore._mai(Dati.RELIQUIE[f.substr(2)]) + (": a segno!" if ok else ": a vuoto")
	return {"colpito": "Colpito!", "minaccia": "Minaccia", "mancato": "Mancato", "dmorso": "Morso!", "dartiglio": "Artiglio!", "dminaccia": "Minaccia"}.get(f, "")

# ------------------------------------------------------------------ barra in alto
func _disegna_barra() -> void:
	_acciaio(Rect2(6, 6, size.x - 12, 50))
	var t := "Preparazione" if m.s.fase == "prep" else "Round %d" % m.s.round
	_scritta(Rect2(26, 8, 170, 46), t, f_tit, 27, ORO)
	# fasi del Round
	var fasi := [["C", "Moriarty" if m.sherlock() else "Criminali", ROSSO], ["D", "Agenti" if m.solo() else "Detective", BLU]]
	var x := 200.0
	if m.vampiro():
		fasi = [["C", "Dracula", ROSSO], ["D", "Cacciatori", BLU]]
		if m.s.mom != "":
			x = 196.0
			_img("tes/notte" if m.s.mom == "N" else "tes/giorno", Rect2(x, 9, 44, 44))
			_scritta(Rect2(x + 50, 8, 84, 46), "Notte" if m.s.mom == "N" else "Giorno", f_tit, 23, CARTA)
			x += 138
	for f in fasi:
		var su: bool = m.s.fase == f[0]
		_box(Rect2(x, 12, 170, 38), f[2] if su else Color(0.1, 0.12, 0.17), ORO if su else Color(0.3, 0.33, 0.42), 2, 6)
		_scritta(Rect2(x + 6, 12, 158, 38), "Fase " + f[1], f_tit, 21, CARTA if su else Color(CARTA, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
		x += 178
	_scritta(Rect2(x + 16, 8, size.x - x - 16 - 800, 46), _chi_testo(), f_grasso, 26, CARTA)
	var b := size.x - 18
	for q in [["Menu", func(): _al_menu(), ROSSO], ["Regole", _apri_regole, BLU], ["Diario", func(): sopra = "diario", ACCIAIO2], [["Lenta", "Normale", "Veloce"][velocita], func(): velocita = (velocita + 1) % 3, ACCIAIO2], ["Segnalini: auto" if aiuti else "Segnalini: a mano", func(): aiuti = not aiuti, ACCIAIO2]]:
		var w := 112.0 if not str(q[0]).begins_with("Segn") else 190.0
		b -= w
		_bottone(Rect2(b, 12, w - 6, 38), q[0], q[1], q[2], 19)
	if codice != "":
		_scritta(Rect2(b - 148, 8, 140, 46), "Codice " + codice, f_tit, 20, Color(CARTA, 0.7), HORIZONTAL_ALIGNMENT_RIGHT)

# ------------------------------------------------------------------ colonna delle squadre
func _disegna_squadre() -> void:
	var y := 62.0
	var alto := size.y - 62 - 192
	var n: int = m.s.pers.size()
	if m.vampiro():
		_disegna_squadre_vamp(y, alto)
		return
	if m.solo():
		_disegna_squadre_solo(y, alto)
		return
	var h := (alto - 2 * 58 - 8) / 4.0
	for sq in ["D", "C"]:
		for i in m.di_squadra(sq):
			_scheda_pers(i, Rect2(8, y, 248, h - 6))
			y += h
		# riserva: Centrale di Polizia o Rifugio
		var r := Rect2(8, y, 248, 52)
		_box(r, Color(0.06, 0.20, 0.29) if sq == "D" else Color(0.28, 0.10, 0.11), Color(0.04, 0.05, 0.08), 2, 8)
		_scritta(Rect2(r.position + Vector2(8, 4), Vector2(104, 44)), "Centrale" if sq == "D" else "Rifugio", f_tit, 20, CARTA)
		var l: Array = m.s.ag if sq == "D" else m.s.sc
		var x := r.position.x + 112
		for a in l:
			if a.get("via", false):
				continue
			_img(("tes/ped_agente" if sq == "D" else "tes/ped_scagnozzo") + ("_e" if a.get("esp", false) else ""), Rect2(x, r.position.y + 4, 32, 44), Color.WHITE if a.c == "" else Color(0.25, 0.28, 0.34, 0.55))
			x += 33
		y += 58
		if sq == "D":
			y += 8
	if n == 3:
		var r := Rect2(8, y, 248, h - 6)
		_acciaio(r)
		_paragrafo(r.grow(-16), "Moriarty vince con tre Aree in Tensione.", f_corsivo, 22, CARTA, HORIZONTAL_ALIGNMENT_CENTER)

func _disegna_squadre_solo(y: float, alto: float) -> void:
	var h := 178.0
	for i in m.di_squadra("C"):
		_scheda_pers(i, Rect2(8, y, 248, h - 6))
		y += h
	var r := Rect2(8, y, 248, 52)
	_box(r, Color(0.28, 0.10, 0.11), Color(0.04, 0.05, 0.08), 2, 8)
	_scritta(Rect2(r.position + Vector2(8, 4), Vector2(104, 44)), "Rifugio", f_tit, 20, CARTA)
	for j in m.s.sc.size():
		_img("tes/ped_scagnozzo", Rect2(120 + j * 36, y + 4, 32, 44), Color.WHITE if m.s.sc[j].c == "" else Color(0.25, 0.28, 0.34, 0.55))
	y += 62
	r = Rect2(8, y, 248, 62 + alto - y)
	_acciaio(r)
	_scritta(Rect2(22, y + 8, 220, 30), "Agenti", f_tit, 24, ORO)
	for j in m.s.ag.size():
		var a: Dictionary = m.s.ag[j]
		var rr := Rect2(20 + (j % 4) * 57, y + 46 + (j / 4) * 92, 54, 60)
		draw_texture_rect(tex("tes/num_att" if a.get("att", false) else "tes/num_off"), rr, false, Color.WHITE if a.c != "" else Color(0.4, 0.4, 0.45))
		_scritta(Rect2(rr.position + Vector2(0, 30), Vector2(54, 30)), str(j + 1), f_tit, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 7)
		_scritta(Rect2(rr.position + Vector2(-1, 62), Vector2(56, 22)), Motore.nome_citta(a.c) if a.c != "" else "in Centrale", f_testo, 16, CARTA, HORIZONTAL_ALIGNMENT_CENTER)

func _disegna_squadre_vamp(y: float, alto: float) -> void:
	var h := (alto - 60) / 5.0
	_scheda_pers(0, Rect2(8, y, 248, h - 6))
	y += h
	# al Castello: Servi e Briganti non ancora in gioco
	var r := Rect2(8, y, 248, 54)
	_box(r, Color(0.28, 0.10, 0.11), Color(0.04, 0.05, 0.08), 2, 8)
	var x := 16.0
	for q in [["servo", m.s.sc], ["brigante", m.s.br]]:
		for j in q[1].size():
			var pronto: bool = q[0] == "servo" and m.s.prep.any(func(p): return int(p.i) == j)
			_img("tes/ped_" + q[0], Rect2(x, y + 5, 42, 44), Color(1, 0.75, 0.3) if pronto else (Color.WHITE if q[1][j].c == "" else Color(0.25, 0.22, 0.26, 0.6)))
			x += 45
		x += 4
	y += 60
	for i in m.di_squadra("D"):
		_scheda_pers(i, Rect2(8, y, 248, h - 6))
		y += h

func _scheda_pers(i: int, r: Rect2) -> void:
	var p: Dictionary = m.s.pers[i]
	var cri: bool = p.sq == "C"
	var att: bool = m.s.attivo == "P%d" % i or (not m.s.dec.is_empty() and int(m.s.dec[0].p) == i)
	_box(r, Color(0.28, 0.10, 0.11) if cri else Color(0.06, 0.20, 0.29), ORO if att else Color(0.04, 0.05, 0.08), 4 if att else 3, 8)
	var lr := Rect2(r.position + Vector2(8, 8), Vector2(92, r.size.y - 16))
	_ritratto(p.id, lr, 0.75)
	if m.in_due() and not att and _posso() and _opzioni().any(func(q): return q.t == "cambia" and q.e == "P%d" % i):
		_zona(r, func(): _gioca_opz({"t": "cambia", "e": "P%d" % i}))
	if cri:
		_box(Rect2(lr.position.x, lr.end.y - 8, lr.size.x, 8), COL_SEG[i % 2])
	var x := r.position.x + 108
	var w := r.size.x - 114
	_scritta(Rect2(x, r.position.y + 6, w, 28), Dati.PERS[p.id][0], f_tit, 21, CARTA)
	_scritta(Rect2(x, r.position.y + 32, w, 24), "IA " + {"facile": "facile", "normale": "normale", "esperto": "esperta"}[ctrl[i].liv] if ctrl[i].tipo == "ia" else ctrl[i].nome, f_corsivo, 19, ORO)
	var st := ""
	if p.sdr:
		st = "in trappola"
	elif p.c == "":
		st = ""
	elif cri and p.nas:
		st = "Nascost%s%s" % [m._o(i), ": " + Motore.nome_citta(p.c) if _vede("C") else ""]
	elif cri:
		st = "IN FUGA a %s" % Motore.nome_citta(p.c)
	else:
		st = Motore.nome_citta(p.c)
	_scritta(Rect2(x, r.position.y + 56, w, 26), st, f_grasso, 21, Color(1, 0.75, 0.35) if cri and not p.nas else CARTA)
	# carte in mano (dorso) e azioni fatte
	var yc := r.position.y + 86
	if m.vampiro():
		if p.sq == "D":
			_img("tes/notte" if p.mom == "N" else "tes/giorno", Rect2(lr.position.x - 3, lr.position.y - 3, 34, 34))
			for k in p.morsi + (1 if p.id == "mina" else 0):
				_img("tes/morso", Rect2(lr.end.x - 30 - k * 14, lr.end.y - 32, 28, 28))
		elif m.s.mare:
			_scritta(Rect2(x, r.position.y + 56, w, 26), "in mare", f_grasso, 21, Color(0.6, 0.8, 1))
		yc = r.position.y + 82
	for k in p.mano.size():
		draw_texture_rect(tex("carte/retro_dr" if m.vampiro() else "carte/retro_r"), Rect2(x + k * 24, yc, 30, 46), false)
	for k in m.ferite(i):
		draw_texture_rect(tex("carte/ferita"), Rect2(x + (p.mano.size() + k) * 24, yc, 30, 46), false)
	var punti: bool = m.s.fase == p.sq
	if (not punti and r.size.y > 160) or r.size.y > 190:
		_scritta(Rect2(x, yc + 48, w, 24), "%d cart%s in %s" % [p.mano.size(), "a" if p.mano.size() == 1 else "e", "comune" if m.in_due() else "mano"], f_testo, 18, Color(CARTA, 0.8))
	if punti:
		var mx := m.max_azioni("P%d" % i)
		for k in mx:
			var fatto: bool = k < m.fatte("P%d" % i) or "P%d" % i in m.s.fatti
			draw_circle(Vector2(x + 10 + k * 22, r.end.y - 15), 7, Color(0.3, 0.33, 0.4) if fatto else ORO)

# ------------------------------------------------------------------ colonna di destra
func _disegna_destra() -> void:
	var x := M.end.x + 8
	var w := size.x - x - 8
	if m.vampiro():
		_disegna_destra_vamp(x, w)
		return
	# Pericolo e manette
	var r := Rect2(x, 62, w, 180)
	_acciaio(r)
	var an := Rect2(x + 6, 68, 168, 168)
	if m.sherlock():
		an = Rect2(x + 8, 84, 180, 136)
	draw_texture_rect(tex("tes/anello_sh" if m.sherlock() else "tes/anello"), an, false)
	# posizioni in senso orario: partenza in basso, poi sinistra, alto, destra
	var punti := [Vector2(0.5, 0.86), Vector2(0.15, 0.53), Vector2(0.49, 0.19), Vector2(0.82, 0.53)]
	if m.sherlock():
		punti = [Vector2(0.50, 0.82), Vector2(0.17, 0.39), Vector2(0.48, 0.06), Vector2(0.80, 0.38)]
	var pp: Vector2 = an.position + punti[m.s.per % 4] * an.size
	var pul := 1.0 + 0.06 * sin(_ora() * 4)
	_img("tes/distintivo" if m.sherlock() else "tes/stella", Rect2(pp - Vector2(22, 22) * pul, Vector2(44, 44) * pul))
	var rm := Rect2(x + 182, 72, 250, 160)
	var man := m.manette()
	if m.sherlock():
		rm.position.x += 14
		for k in 3:
			var rr := Rect2(rm.position.x + k * 80, rm.position.y + 26, 76, 110)
			_img(["tes/p_piede2", "tes/p_palla", "tes/p_piede1"][k], rr, Color.WHITE if man > [0, 1, 2][k] else Color(0.25, 0.27, 0.33, 0.7))
	else:
		var n := "tes/mn%d" % mini(man, 3)
		if m.s.meta == 5:
			n = ["tes/mn0", "tes/mn1", "tes/mn2d", "tes/mn3d", "tes/mn4d", "tes/mn3"][mini(man, 5)]
		draw_texture_rect(tex(n), rm, false)
	var xt := rm.end.x + 8
	for j in m.s.ind.presi.size():
		_img("tes/" + m.s.ind.presi[j], Rect2(an.get_center() + Vector2(-44 + j * 22, -24 + j * 8), Vector2(48, 42)))
	_scritta(Rect2(xt, 74, r.end.x - xt - 10, 28), "Pericolo", f_tit, 22, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_scritta(Rect2(xt, 106, r.end.x - xt - 10, 54), "%d/4" % (m.s.per % 4), f_tit, 44, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	_scritta(Rect2(xt, 166, r.end.x - xt - 10, 26), "Giri", f_tit, 20, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_scritta(Rect2(xt, 190, r.end.x - xt - 10, 40), "%d su %d" % [man, m.s.meta], f_tit, 28, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	# Tesori o Bombe
	var rt := Rect2(x, 248, w, 150)
	_acciaio(rt)
	if m.sherlock():
		_disegna_bombe(rt)
	elif not m.s.colpo.is_empty():
		_disegna_colpo(rt)
	else:
		_disegna_tesori(rt)
	# Pianificazioni ed Evento
	var rp := Rect2(x, 404, w, 142)
	_acciaio(rp)
	var cw := 71.0
	for k in 2:
		var sq: String = ["D", "C"][k]
		var xx := rp.position.x + 10 + k * 236
		_scritta(Rect2(xx, rp.position.y + 4, 222, 24), "Pianificazione " + ["Detective", "Criminali"][k], f_tit, 17, Color(0.45, 0.8, 0.95) if k == 0 else Color(1, 0.5, 0.45))
		for j in 3:
			var rc := Rect2(xx + j * 75, rp.position.y + 32, cw, 100)
			_box(rc, Color(0.09, 0.11, 0.15), Color(0.3, 0.34, 0.44), 1, 5)
			if j < m.s.pian[sq].size():
				_risorsa(m.s.pian[sq][j], rc)
				_luce_carta(m.s.pian[sq][j], rc, sq)
	var re := Rect2(rp.end.x - 80, rp.position.y + 30, 70, 106)
	if m.s.evento != "":
		draw_texture_rect(tex("carte/" + m.s.evento), re, false)
		_zona(re, func(): zoom_img = "carte/" + m.s.evento; sopra = "zoom")
		_scritta(Rect2(re.position.x - 4, rp.position.y + 4, 78, 24), "Evento", f_tit, 17, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		draw_texture_rect(tex("carte/retro_es" if m.sherlock() else "carte/retro_e"), re, false)
	_disegna_comandi(Rect2(x, 552, w, size.y - 552 - 8))

## la scheda del Colpo in breve: per ogni riga Lucchetti, carte che servono, Piano dei Criminali e Informazioni dei Detective
func _disegna_colpo(r: Rect2) -> void:
	var c: Dictionary = m.s.colpo
	var x := r.position.x + 10
	_img("tes/" + c.id, Rect2(x, r.position.y + 8, 96, 84))
	_scritta(Rect2(x, r.position.y + 94, 96, 22), "%d su 2" % c.pf, f_tit, 20, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_bottone(Rect2(x, r.position.y + 116, 96, 28), "Scheda", func(): zoom_img = "colpo_" + c.id; sopra = "zoom", ACCIAIO2, 16)
	var vede := _vede("C")
	for j in 2:
		var q := Rect2(x + 104, r.position.y + 8 + j * 46, r.size.x - 124, 42)
		_box(q, Color(0.10, 0.12, 0.17), Color(0.36, 0.3, 0.2), 2, 6)
		for k in int(c.luc[j]):
			_img("tes/lucchetto", Rect2(q.position + Vector2(4 + k * 22, 6), Vector2(22, 30)))
		var kx := q.position.x + 74
		for k in ["V", "G", "P"]:
			for n in int(Motore.COLPI[c.id].q[j][k]):
				draw_texture_rect(tex("carte/" + {"V": "verde", "G": "giallo", "P": "viola"}[k]), Rect2(kx, q.position.y + 5, 23, 32), false)
				kx += 26
		var pw := (q.end.x - kx - 12) / 2
		for k in 2:
			var fatto: bool = (c.pf if k == 0 else c.nf) > j
			var rr := Rect2(kx + 4 + k * (pw + 4), q.position.y + 5, pw, 32)
			_box(rr, (Color(0.36, 0.10, 0.10) if k == 0 else Color(0.06, 0.26, 0.36)) if not fatto else Color(0.16, 0.18, 0.2), INCHIOSTRO, 2, 4)
			_scritta(rr.grow(-4), "fatto" if fatto else (Motore.nome_citta((c.piani if k == 0 else c.info)[j]) if k == 1 or vede else "segreta"), f_tit, 17, CARTA if not fatto else Color(CARTA, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	var t := ""
	if c.pf < 2:
		t = "A sinistra il Piano dei Criminali, a destra le Informazioni dei Detective."
	elif c.id == "corona":
		t = "La Regina è a %s: tappa %d di 9." % [Motore.nome_citta(Motore.TOUR[mini(c.pos, 8)]), c.pos + 1]
	elif c.id == "lingotti":
		var tr := m.treno()
		t = "L'Orient Express è %s: fermata %d di 10 verso Parigi." % ["a " + Motore.nome_citta(tr[0]) if tr.size() == 1 else "fra %s e %s" % [Motore.nome_citta(tr[0]), Motore.nome_citta(tr[1])], c.pos]
	else:
		t = "Il braccialetto è a %s." % Motore.nome_citta(c.vero) if vede else "I Criminali sanno in quale castello è il braccialetto."
	if c.id != "bracciale" and c.gua > 0:
		t += " Guardie: %d." % c.gua
	if vede and c.pf == 2:
		t += " Servono %d carte." % Motore.totale(m.costo_colpo())
	_paragrafo(Rect2(x + 106, r.position.y + 102, r.size.x - 124, 44), t, f_testo, 19, CARTA)

# ------------------------------------------------------------------ Darkness of Dracula, colonna di destra
func _disegna_destra_vamp(x: float, w: float) -> void:
	var s := m.s
	var r := Rect2(x, 62, w, 180)
	_acciaio(r)
	_box(r.grow(-6), Color(0.30, 0.05, 0.07), Color.TRANSPARENT, 0, 6)
	# Oscurità: tre giri da quattro passi, uno per ogni pezzo della Croce di sangue
	var c := Vector2(x + 92, 154)
	draw_arc(c, 60, 0, TAU, 60, Color(0.05, 0.04, 0.06), 26, true)
	draw_arc(c, 60, 0, TAU, 60, Color(0.35, 0.45, 0.42), 3, true)
	for k in 4:
		var p := c + Vector2.from_angle(-PI / 2 + k * TAU / 4) * 60
		draw_circle(p, 15, Color(0.55, 0.06, 0.08) if k <= int(s.osc) % 4 else Color(0.22, 0.10, 0.12))
		draw_arc(p, 15, 0, TAU, 24, Color(0.35, 0.45, 0.42), 3, true)
	var pp := c + Vector2.from_angle(-PI / 2 + (int(s.osc) % 4) * TAU / 4) * 60
	var pul := 1.0 + 0.06 * sin(_ora() * 4)
	_img("tes/oscurita", Rect2(pp - Vector2(22, 22) * pul, Vector2(44, 44) * pul))
	_scritta(Rect2(c + Vector2(-44, -24), Vector2(88, 48)), str(int(s.osc)), f_tit, 44, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	# Croce di sangue: si scopre un terzo alla volta
	var t := tex("tes/croce_sangue")
	var rc := Rect2(x + 190, 72, 106, 160)
	draw_texture_rect(t, rc, false, Color(0.32, 0.30, 0.36))
	for k in mini(3, m.manette()):
		# prima la base, poi la traversa, poi la cima
		var f: Array = [[0.62, 1.0], [0.28, 0.62], [0.0, 0.28]][k]
		draw_texture_rect_region(t, Rect2(rc.position + Vector2(0, rc.size.y * f[0]), Vector2(rc.size.x, rc.size.y * (f[1] - f[0]))), Rect2(0, t.get_height() * f[0], t.get_width(), t.get_height() * (f[1] - f[0])))
	var xt := x + 308
	var wt := r.end.x - xt - 14
	_scritta(Rect2(xt, 72, wt, 26), "Dracula vince con", f_corsivo, 20, Color(CARTA, 0.8))
	_scritta(Rect2(xt, 96, wt, 28), "Oscurità %d su 12" % s.osc, f_tit, 22, ORO)
	_scritta(Rect2(xt, 122, wt, 28), "oppure Servi %d/3 e Tane %d/3" % [m.in_gioco("S").size(), s.tane.size()], f_tit, 20, ORO)
	_scritta(Rect2(xt, 158, wt, 26), "I Cacciatori, finiti gli Eventi", f_corsivo, 20, Color(CARTA, 0.8))
	draw_texture_rect(tex("carte/retro_v"), Rect2(xt, 186, 32, 46), false)
	_scritta(Rect2(xt + 42, 186, wt - 42, 46), "ne restano %d" % s.ev.size(), f_tit, 25, CARTA)
	# Valigia delle Reliquie e Tane
	var rt := Rect2(x, 248, w, 150)
	_acciaio(rt)
	_scritta(Rect2(x + 14, 254, 250, 26), "Valigia delle Reliquie", f_tit, 19, ORO)
	var i := 0
	for k in Dati.RELIQUIE:
		var n: int = s.val.count(k)
		var q := Rect2(x + 14 + i * 54, 284, 50, 62)
		draw_texture_rect(tex("tes/r_" + k), q, false, Color.WHITE if n > 0 else Color(0.28, 0.30, 0.36))
		if n > 1:
			draw_circle(q.end - Vector2(8, 10), 12, INCHIOSTRO)
			_scritta(Rect2(q.end - Vector2(20, 22), Vector2(24, 24)), str(n), f_tit, 19, ORO, HORIZONTAL_ALIGNMENT_CENTER)
		i += 1
	var diverse := {}
	for k in s.val:
		diverse[k] = true
	_scritta(Rect2(x + 14, 352, 322, 34), "Colpo a segno: %d su 6" % diverse.size(), f_testo, 21, CARTA)
	_scritta(Rect2(x + 350, 254, w - 364, 26), "Tane", f_tit, 19, ORO)
	i = 0
	for k in Dati.TANE:
		var q := Rect2(x + 346 + i * 72, 282, 68, 56)
		var su: bool = s.tane.has(k)
		_img("tes/tana_" + k, q, Color.WHITE if su else Color(0.28, 0.30, 0.36))
		_paragrafo(Rect2(q.position.x - 2, 340, 72, 50), {"dracula": "+1 Azione di Notte", "servi": "+1 Azione ai Servi", "tiro": "ritira il dado"}[k], f_testo, 15, CARTA if su else Color(CARTA, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
		i += 1
	# Pianificazione dei Cacciatori ed Evento
	var rp := Rect2(x, 404, w, 142)
	_acciaio(rp)
	_scritta(Rect2(x + 12, 408, 400, 24), "Pianificazione dei Cacciatori", f_tit, 17, Color(0.45, 0.8, 0.95))
	for j in 6:
		var q := Rect2(x + 10 + j * 77, 436, 72, 101)
		_box(q, Color(0.09, 0.11, 0.15), Color(0.3, 0.34, 0.44), 1, 5)
		if j < s.pian.D.size():
			_risorsa(s.pian.D[j], q)
			_luce_carta(s.pian.D[j], q, "D")
	var re := Rect2(rp.end.x - 80, rp.position.y + 30, 70, 106)
	if s.evento != "":
		draw_texture_rect(tex("carte/" + s.evento), re, false)
		_zona(re, func(): zoom_img = "carte/" + m.s.evento; sopra = "zoom")
	else:
		draw_texture_rect(tex("carte/retro_v"), re, false)
	_scritta(Rect2(re.position.x - 4, rp.position.y + 4, 78, 24), "Evento", f_tit, 17, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_disegna_comandi(Rect2(x, 552, w, size.y - 552 - 8))

func _disegna_tesori(r: Rect2) -> void:
	for j in m.s.tes.size():
		var t: Dictionary = m.s.tes[j]
		var q := Rect2(r.position + Vector2(10 + j * 196, 8), Vector2(190, 134))
		_box(q, Color(0.10, 0.12, 0.17), Color(0.36, 0.3, 0.2), 2, 6)
		_img("tes/" + t.id, Rect2(q.position + Vector2(4, 4), Vector2(112, 88)))
		for k in int(t.l):
			_img("tes/lucchetto", Rect2(q.position + Vector2(118 + (k % 2) * 34, 8 + (k / 2) * 44), Vector2(32, 42)))
		if _vede("C"):
			_box(Rect2(q.position + Vector2(6, 98), Vector2(178, 30)), CARTA, INCHIOSTRO, 2, 3)
			var co := Motore.totale(m.costo(t))
			_scritta(Rect2(q.position + Vector2(12, 98), Vector2(166, 30)), "%s: %d carte" % [Motore.nome_citta(t.c), co], f_tit, 18, ROSSO, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_box(Rect2(q.position + Vector2(6, 98), Vector2(178, 30)), ROSSO, INCHIOSTRO, 2, 3)
			_scritta(Rect2(q.position + Vector2(12, 98), Vector2(166, 30)), "Città segreta", f_tit, 18, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	var x := r.position.x + 404
	_scritta(Rect2(x, r.position.y + 8, r.size.x - 412, 28), "Rubati %d su %d" % [m.s.rubati.size(), m.s.meta], f_tit, 21, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	for j in m.s.rubati.size():
		_img("tes/" + m.s.rubati[j], Rect2(x + (j % 2) * 80, r.position.y + 40 + (j / 2) * 52, 78, 50))

func _disegna_bombe(r: Rect2) -> void:
	_img("tes/bomba", Rect2(r.position + Vector2(14, 16), Vector2(84, 84)), Color.WHITE if m.s.bomba != "" else Color(0.35, 0.37, 0.42, 0.7))
	_scritta(Rect2(r.position + Vector2(8, 104), Vector2(98, 34)), (Motore.nome_citta(m.s.bomba) if _vede("C") else "piazzata") if m.s.bomba != "" else "nessuna", f_tit, 18, Color(1, 0.6, 0.3) if m.s.bomba != "" else Color(CARTA, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	for k in 3:
		_img("tes/lucchetto", Rect2(r.position + Vector2(118 + k * 40, 30), Vector2(36, 50)), Color.WHITE if k < int(m.s.luc) else Color(0.3, 0.3, 0.35, 0.35))
	_scritta(Rect2(r.position + Vector2(112, 90), Vector2(130, 30)), "Lucchetti", f_tit, 18, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	for k in 3:
		var q := Rect2(r.position + Vector2(252 + k * 104, 14), Vector2(98, 122))
		_box(q, Color(0.10, 0.12, 0.17), Color(0.4, 0.2, 0.1), 2, 6)
		if k < m.s.tens.size():
			_img("tes/esplosione", Rect2(q.position + Vector2(11, 6), Vector2(76, 76)))
			_paragrafo(Rect2(q.position + Vector2(4, 82), Vector2(90, 38)), str(Dati.AREE[m.s.tens[k]]).replace("Area ", ""), f_tit, 17, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_paragrafo(Rect2(q.position + Vector2(6, 40), Vector2(86, 60)), "Area in Tensione", f_corsivo, 18, Color(CARTA, 0.4), HORIZONTAL_ALIGNMENT_CENTER)

## bordo dorato sulle carte che si possono usare, e tocco
func _luce_carta(k: String, r: Rect2, pian := "", spec := false) -> void:
	if not _posso():
		return
	var o := _opzioni().filter(func(x): return str(x.get("k", "")) == k and ((pian != "" and (x.t == "prendi" and pian == m.s.fase or str(x.get("pian", "")) == pian)) or (pian == "" and not x.has("pian") and x.t != "prendi")))
	if o.is_empty():
		return
	var g := Descr.gruppo(o[0])
	var su: bool = sel == g and m.s.dec.is_empty()
	_box(r.grow(3 if not su else 5), Color.TRANSPARENT, Color(0.5, 1, 0.5) if consiglio.get("k", "") == k else (Color.WHITE if su else ORO), 3 if not su else 5, 8)
	_zona(r, func(): _tocca_carta(k, o, g, spec))

func _tocca_carta(_k: String, o: Array, g: String, _spec: bool) -> void:
	if not m.s.dec.is_empty() or o[0].t in ["prendi", "speciale"]:
		if o.size() == 1:
			_gioca_opz(o[0])
		elif m.s.dec.is_empty():
			sel = g
		else:
			sel = "dk:" + _k
		return
	sel = "" if sel == g else g

# ------------------------------------------------------------------ comandi
func _disegna_comandi(r: Rect2) -> void:
	_acciaio(r)
	if not replay.is_empty():
		return
	if not _posso():
		_scritta(Rect2(r.position + Vector2(16, 8), Vector2(r.size.x - 32, 34)), _chi_testo(), f_tit, 25, ORO)
		_lista_diario(Rect2(r.position + Vector2(16, 46), r.size - Vector2(32, 56)), 24, 22)
		return
	var x := r.position.x + 12
	var w := r.size.x - 24
	var y := r.position.y + 8
	y += 4 + _paragrafo(Rect2(x, y, w, 62), Descr.domanda(m), f_tit, 24, ORO)
	var o := _opzioni()
	if m.s.dec.is_empty() and m.s.attivo != "":
		y = _comandi_turno(x, y, w, o, r.end.y)
	else:
		var l := o
		if sel.begins_with("dk:"):
			l = o.filter(func(q): return str(q.get("k", "")) == sel.substr(3))
		elif sel.begins_with("c:"):
			l = _filtrate()
		if l.size() > 16:
			y += 8 + _paragrafo(Rect2(x, y, w, 60), "Tocca una Città evidenziata sulla mappa.", f_testo, 25, CARTA)
			l = l.filter(func(q): return q.get("no", false))
		y = _elenco(l, x, y, w, r.end.y - 76)
		if sel != "":
			_bottone(Rect2(x, y, w, 40), "Mostra tutte le scelte", func(): sel = "", ACCIAIO2, 20)
			y += 46
	# consiglio
	var yb := r.end.y - 54
	_bottone(Rect2(x, yb, 170, 44), "Consiglio", _dai_consiglio, VERDE, 21)
	if not consiglio.is_empty():
		_paragrafo(Rect2(x + 180, yb - 4, w - 180, 52), "Io farei: " + Descr.testo(m, consiglio), f_testo, 20, Color(0.7, 1, 0.7))
	elif yb - y > 76:
		pass
	if yb - y > 60:
		_lista_diario(Rect2(x, y + 6, w, yb - y - 12), 21, 9)

func _dai_consiglio() -> void:
	m.s.camb = false
	consiglio = IA.scegli(m, "esperto", rng)
	if m.s.dec.is_empty() and m.s.attivo != "":
		if str(consiglio.get("b", "")) != "" and m.s.attivo[0] != "P":
			sel_b = consiglio.b
		sel = Descr.gruppo(consiglio) if consiglio.t in ["gioca"] else ""

func _elenco(l: Array, x: float, y: float, w: float, fondo: float) -> float:
	if l.is_empty():
		return y
	var col := 1 if l.size() <= 7 and (fondo - y) / l.size() >= 36 else 2
	var righe := ceili(l.size() / float(col))
	var h := clampf((fondo - y) / righe - 6, 30, 50)
	var bw := (w - 8 * (col - 1)) / col
	for i in l.size():
		var q: Dictionary = l[i]
		var c: int = i % col
		var rr := Rect2(x + c * (bw + 8), y + (i / col) * (h + 6), bw, h)
		var sq := m.chi_tocca().sq as String
		var tx := Descr.testo(m, q)
		for pre in ["Supporto: ", "Agente: ", "Carrozza: "]:
			if tx.begins_with(pre) and sel.begins_with("k:"):
				tx = Motore._mai(tx.substr(pre.length()))
		_bottone(rr, tx, func(): _gioca_opz(q), GRIGIO if q.get("no", false) else (ROSSO if sq == "C" else BLU), 22, true, q == consiglio)
	return y + righe * (h + 6) + 2

func _comandi_turno(x: float, y: float, w: float, o: Array, fondo: float) -> float:
	var cri: bool = m.s.fase == "C"
	var colb := ROSSO if cri else BLU
	var mie := o
	if m.s.attivo in GRUPPI_PED:
		# linguette delle pedine
		var l := m.in_gioco(GRUPPI_PED[m.s.attivo])
		var u := _unita()
		var bw := (w - 6 * (l.size() - 1)) / maxf(1, l.size())
		for i in l.size():
			var b: String = l[i]
			var rest: int = 0 if m.pezzo(b).sdr else m.max_azioni(b) - m.pezzo(b).un
			_scelta(Rect2(x + i * (bw + 6), y, bw, 52), "%s %d: %d" % ["Servo" if m.vampiro() and b[0] == "S" else NOMI_PED[m.s.attivo], int(b.substr(1)) + 1, rest], b == u, func(): sel_b = b; sel = "", 19)
		y += 58
		_scritta(Rect2(x, y, w, 26), ("%s%s, Azioni rimaste %d" % [Motore.nome_citta(m.pezzo(u).c), ", Esperto" if m.esperto(u) else "", m.max_azioni(u) - m.pezzo(u).un]) if u != "" else "Nessuna pedina con Azioni da fare", f_testo, 21, CARTA)
		y += 28
		mie = o.filter(func(q): return q.get("b", "") == u or q.t in ["fine", "chiama"])
	elif m.in_due():
		# linguette dei due personaggi: le Azioni sono in comune, si passa dall'uno all'altro quando si vuole
		var l := m.di_squadra(m.s.fase)
		var bw := (w - 6) / 2
		for i in 2:
			var b := "P%d" % l[i]
			_scelta(Rect2(x + i * (bw + 6), y, bw, 44), m.nomep(l[i]), b == m.s.attivo, func(): if b != m.s.attivo: _gioca_opz({"t": "cambia", "e": b}), 20)
		y += 52
	if sel != "" and not sel.begins_with("dk:") and not sel.begins_with("p:") and sel != "muovi":
		var l := _filtrate()
		var nome := ""
		if sel.begins_with("k:"):
			var k := sel.substr(2)
			nome = m._carta(k) if Dati.RISORSE.has(k) else Dati.SPECIALI[k][0]
		elif not sel.begins_with("c:"):
			nome = Descr.NOME_GRUPPO[sel] + ": scegli"
		else:
			nome = Motore.nome_citta(sel.substr(2))
		_scritta(Rect2(x, y, w, 30), nome, f_grasso, 25, CARTA)
		y += 34
		if l.size() > 14:
			y += 6 + _paragrafo(Rect2(x, y, w, 60), "Tocca una Città evidenziata sulla mappa.", f_testo, 23, CARTA)
		else:
			y = _elenco(l, x, y, w, fondo - 116)
		_bottone(Rect2(x, y, w, 40), "Annulla", func(): sel = "", ACCIAIO2, 20)
		return y + 46
	# bottoni delle Azioni
	var gruppi := ["muovi", "indaga", "combatti", "pianifica", "pesca", "spesca", "pers", "ruba", "bomba"]
	if m.vampiro():
		gruppi = {"SC": ["muovi", "combatti", "terrore"], "BR": ["muovi", "combatti"]}.get(m.s.attivo, ["muovi", "combatti", "servo", "tana", "pesca", "pers"] if cri else ["muovi", "indaga", "combatti", "pianifica", "pesca", "trova", "spesca", "pers"])
	elif m.s.attivo == "AG":
		gruppi = ["muovi", "indaga", "combatti", "pianifica"]
	elif m.s.attivo == "SC":
		gruppi = ["muovi", "combatti", "pianifica"]
	elif not m.s.colpo.is_empty():
		gruppi = ["muovi", "combatti", "pianifica", "pesca", "spesca", "pers", "piano", "colpo"] if cri else ["muovi", "indaga", "combatti", "pianifica", "pesca", "spesca", "pers", "piano"]
	elif cri:
		gruppi.erase("indaga")
		gruppi.erase("ruba" if m.sherlock() else "bomba")
	else:
		gruppi.erase("ruba")
		gruppi.erase("bomba")
	# le Azioni delle espansioni compaiono solo quando si possono fare
	for g in Descr.GRUPPI:
		if not g in gruppi and not g in ["cambia", "fine"] and mie.any(func(q): return q.t == g):
			gruppi.append(g)
	var n := 0
	var bw := (w - 8) / 2
	for g in gruppi:
		var gg: String = g
		var l := mie.filter(func(q): return q.t == gg)
		var t: String = Descr.NOME_GRUPPO[g]
		if g == "pers":
			t = Descr.dati(m, m.pezzo(m.s.attivo).id)[3]
		elif l.size() == 1 and not g in ["muovi", "combatti", "pianifica", "pesca", "spesca"]:
			t = Descr.testo(m, l[0]).get_slice(": ", 1) if ": " in Descr.testo(m, l[0]) else Descr.testo(m, l[0])
		elif g == "spesca":
			t = "Azione Speciale (%d)" % m.costo_speciale(m.s.fase)
		elif g == "muovi":
			t = "Muovere: tocca la mappa"
		var rr := Rect2(x + (n % 2) * (bw + 8), y + (n / 2) * 52, bw, 46)
		var acc := not l.is_empty()
		_bottone(rr, t, func(): _azione(gg, l), colb, 21, acc, (acc and (sel == g or (sel == "" and g == "muovi"))) or (not consiglio.is_empty() and consiglio.t == g))
		n += 1
	y += ceili(n / 2.0) * 52
	if g_indaga_no():
		_scritta(Rect2(x, y - 4, w, 24), "Qui non si indaga: c'è uno Scagnozzo Esperto", f_corsivo, 19, Color(1, 0.75, 0.4))
		y += 22
	if cri and m.s.attivo[0] == "P" and not m.pezzo(m.s.attivo).nas and mie.any(func(q): return q.t == "muovi"):
		_scelta(Rect2(x, y, w, 38), "Muovendoti resti In Fuga" if resta_fuga else "Muovendoti ti nascondi", resta_fuga, func(): resta_fuga = not resta_fuga, 20)
		y += 44
	_bottone(Rect2(x, y, w, 46), "Fine del Turno", func(): _gioca_opz({"t": "fine"}), GRIGIO, 23, true, consiglio.get("t", "") == "fine")
	return y + 52

func g_indaga_no() -> bool:
	if m.s.fase != "D" or m.vampiro():
		return false
	var b: String = _unita() if m.s.attivo in GRUPPI_PED else m.s.attivo
	return b != "" and not m.indagabile(m.pezzo(b).c)

func _azione(g: String, l: Array) -> void:
	if g == "muovi":
		sel = ""
		_messaggio("Tocca una Città evidenziata")
	elif l.size() == 1:
		_gioca_opz(l[0])
	else:
		sel = g if sel != g else ""

func _lista_diario(r: Rect2, px: int, n: int) -> void:
	# le ultime voci del diario, dalla più recente, finché c'è posto
	var y := r.position.y
	var d: Array = m.s.diario
	for i in n:
		var k := d.size() - 1 - i
		if k < 0:
			break
		var h := f_testo.get_multiline_string_size(d[k].t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px).y
		if y + h > r.end.y:
			break
		draw_multiline_string(f_testo, Vector2(r.position.x, y + f_testo.get_ascent(px)), d[k].t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px, -1, Color(CARTA, maxf(0.45, 1.0 - 0.06 * i)))
		y += h + 5

# ------------------------------------------------------------------ mano
func _disegna_mano() -> void:
	var r := Rect2(8, M.end.y + 8, M.end.x - 8, size.y - M.end.y - 16)
	_acciaio(r)
	var mio := -1
	var chi := _chi()
	for p in _qui(chi):
		if p < m.s.pers.size():
			mio = p
			break
	if mio < 0:
		for p in m.s.pers.size():
			if ctrl[p].tipo == "schermo" and _vede(m.s.pers[p].sq):
				mio = p
				break
	if not m.s.dec.is_empty() and int(m.s.dec[0].p) >= 0 and _vede(m.s.dec[0].sq):
		mio = int(m.s.dec[0].p)
	elif m.s.attivo != "" and m.s.attivo[0] == "P" and _vede(m.pezzo(m.s.attivo).sq):
		mio = int(m.s.attivo.substr(1))
	if mio < 0 or not _vede(m.s.pers[mio].sq):
		_scritta(r.grow(-20), "Le carte sono segrete: ognuno vede le sue sul telefono" if ctrl.any(func(c): return c.tipo == "tel") else "Giocano le IA: guarda la caccia", f_corsivo, 28, Color(CARTA, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		return
	var sq: String = m.s.pers[mio].sq
	var h := r.size.y - 36
	var cw := h * 400 / 562
	var x := r.position.x + 14
	var l := m.di_squadra(sq)
	if l.size() > 2:
		l = [mio] + l.filter(func(p): return p != mio)
	elif m.in_due():
		l = [mio]
	elif not mio in l.slice(0, 1):
		l.reverse()
	for p in l:
		var mano: Array = m.s.pers[p].mano
		var di: bool = p == mio
		var pw := cw if di else cw * 0.62
		var ph := h if di else h * 0.62
		var strette := l.size() > 2 and not di   # quattro Cacciatori: le carte dei compagni si sovrappongono
		var passo_c := pw * 0.5 if strette and mano.size() > 1 else pw + 6
		var nf := m.ferite(p)
		var larg := maxf(200.0 if di else 124.0, (mano.size() + nf) * passo_c + (pw * 0.5 if strette else 0.0))
		_scritta(Rect2(x, r.position.y + 5, larg, 24), ("Mano in comune" if m.in_due() else "Mano di " + Dati.PERS[m.s.pers[p].id][0]), f_tit, 18, ORO if di else Color(CARTA, 0.7))
		for j in mano.size():
			var rc := Rect2(x + j * passo_c, r.end.y - 8 - ph, pw, ph)
			_risorsa(mano[j], rc)
			_luce_carta(mano[j], rc)
		for j in nf:
			draw_texture_rect(tex("carte/ferita"), Rect2(x + (mano.size() + j) * passo_c, r.end.y - 8 - ph, pw, ph), false)
		if mano.is_empty() and nf == 0:
			_scritta(Rect2(x, r.position.y + 60, larg, 30), "nessuna carta", f_corsivo, 21, Color(CARTA, 0.5))
		x += larg + 22
	var sp: Array = m.s.spec[sq].h
	if not sp.is_empty():
		var sw := h * 400 / 612
		var posto := r.end.x - x - 14
		var passo := minf(sw + 6, (posto - sw) / maxf(1, sp.size() - 1)) if sp.size() > 1 else sw
		_scritta(Rect2(x, r.position.y + 5, maxf(160, posto), 24), "Azioni Speciali", f_tit, 18, ORO)
		for j in sp.size():
			var rc := Rect2(x + j * passo, r.end.y - 8 - h, sw, h)
			var k: String = sp[j]
			draw_texture_rect(tex("carte/" + k), rc, false)
			_zona(rc, func(): zoom_img = "carte/" + k; sopra = "zoom")

func _disegna_zoom() -> void:
	_velo()
	var h := minf(size.y - 180, 760)
	var t := tex(zoom_img)
	var w := h * t.get_width() / t.get_height()
	var r := Rect2(Vector2((size.x - w) / 2, 30), Vector2(w, h))
	_zona(Rect2(Vector2.ZERO, size), func(): sopra = "")
	draw_texture_rect(t, r, false)
	var k := zoom_img.get_slice("/", 1)
	if Dati.SPECIALI.has(k) and _posso():
		var o := {"t": "speciale", "k": k}
		var si := _opzioni().has(o)
		_bottone(Rect2(size.x / 2 - 320, r.end.y + 20, 310, 70), "Gioca la carta", func(): sopra = ""; _gioca_opz(o), VERDE, 30, si)
		_bottone(Rect2(size.x / 2 + 10, r.end.y + 20, 310, 70), "Chiudi", func(): sopra = "", GRIGIO, 30)
		if not si:
			_scritta(Rect2(size.x / 2 - 500, r.end.y + 94, 1000, 34), "Non si può giocare adesso" + (": devi essere In Fuga" if Dati.SPECIALI[k][2] == 1 else ""), f_corsivo, 24, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_bottone(Rect2(size.x / 2 - 155, r.end.y + 20, 310, 70), "Chiudi", func(): sopra = "", GRIGIO, 30)

func _disegna_diario() -> void:
	_velo()
	var r := Rect2(size.x / 2 - 820, 30, 1640, size.y - 60)
	_carta_vecchia(r)
	_scritta(Rect2(r.position + Vector2(40, 16), Vector2(900, 56)), "Diario delle indagini", f_tit, 44, INCHIOSTRO)
	_bottone(Rect2(r.end.x - 220, r.position.y + 18, 180, 54), "Chiudi", func(): sopra = "finale" if m.s.vince != "" else "", ROSSO)
	var d: Array = m.s.diario
	var y := r.position.y + 90
	var x := r.position.x + 40
	var c := 0
	for i in d.size():
		var e: Dictionary = d[d.size() - 1 - i]
		var h := f_testo.get_multiline_string_size(e.t, HORIZONTAL_ALIGNMENT_LEFT, 690, 21).y
		if y + h > r.end.y - 20:
			c += 1
			if c > 1:
				break
			y = r.position.y + 90
			x += 790
		_scritta(Rect2(x, y, 40, 26), str(e.r), f_tit, 19, ROSSO)
		draw_multiline_string(f_testo, Vector2(x + 44, y + f_testo.get_ascent(21)), e.t, HORIZONTAL_ALIGNMENT_LEFT, 690, 21, -1, INCHIOSTRO)
		y += h + 4

# ------------------------------------------------------------------ regolamento
const CAPITOLI := [["base", "Gioco base"], ["sherlock", "Sherlock Holmes"], ["rf", "Rain & Fog"], ["dracula", "Dracula"]]

func _apri_capitolo(s: String) -> void:
	for k in Testi.REGOLE.size():
		if Testi.REGOLE[k].s == s:
			pagina = k
			return

## dal tavolo: si apre il capitolo del gioco in corso, o la pagina dove si era rimasti
func _apri_regole() -> void:
	sopra = "regole"
	var cap := "dracula" if m.vampiro() else "sherlock" if m.sherlock() else ("rf" if m.s.rf.values().any(func(x): return (x is String and x != "") or (not x is String and x)) else "base")
	if pagina == 0 and cap != "base":
		_apri_capitolo(cap)

func _disegna_regole() -> void:
	_velo()
	var r := Rect2(size.x / 2 - 860, 20, 1720, size.y - 40)
	_carta_vecchia(r)
	var pp := Testi.REGOLE
	pagina = clampi(pagina, 0, pp.size() - 1)
	var p: Dictionary = pp[pagina]
	_scritta(Rect2(r.position + Vector2(44, 14), Vector2(r.size.x - 860, 62)), p.t, f_tit, 42, ROSSO)
	for j in 4:
		var cap: String = CAPITOLI[j][0]
		_scelta(Rect2(r.end.x - 800 + j * 190, r.position.y + 18, 182, 50), CAPITOLI[j][1], p.s == cap, func(): _apri_capitolo(cap), 21)
	var a := Rect2(r.position + Vector2(44, 86), Vector2(r.size.x - 88, r.size.y - 186))
	if p.has("carte"):
		var l: Array = p.carte
		var y0 := a.position.y
		if p.has("x"):
			y0 += _paragrafo(Rect2(a.position, Vector2(a.size.x, 90)), p.x, f_testo, 24, INCHIOSTRO) + 8
		var col: int = p.col
		var righe := ceili(l.size() / float(col))
		var h := minf((a.end.y - y0) / righe - 8, (a.size.x / col - 8) * 612 / 400)
		var w := h * 400 / 612
		var x0 := a.position.x + (a.size.x - col * (w + 8)) / 2
		for i in l.size():
			var rc := Rect2(x0 + (i % col) * (w + 8), y0 + (i / col) * (h + 8), w, h)
			draw_texture_rect(tex("carte/" + l[i]), rc, false)
	else:
		var cols: Array = p.x if p.x is Array else [p.x]
		var cw := (a.size.x - 44 * (cols.size() - 1)) / cols.size()
		for i in cols.size():
			_paragrafo(Rect2(a.position + Vector2(i * (cw + 44), 0), Vector2(cw, a.size.y)), cols[i], f_testo, 29, INCHIOSTRO)
	var x := r.position.x + 40
	var n := 0
	for k in pp.size():
		if pp[k].s != p.s:
			continue
		var kk := k
		n += 1
		_scelta(Rect2(x + (n - 1) * 60, r.end.y - 78, 55, 52), str(n), k == pagina, func(): pagina = kk, 21)
	_bottone(Rect2(r.end.x - 560, r.end.y - 80, 165, 56), "Indietro", func(): pagina -= 1, BLU, 24, pagina > 0)
	_bottone(Rect2(r.end.x - 385, r.end.y - 80, 165, 56), "Avanti", func(): pagina += 1, BLU, 24, pagina < pp.size() - 1)
	_bottone(Rect2(r.end.x - 210, r.end.y - 80, 165, 56), "Chiudi", func(): sopra = "finale" if schermata == "gioco" and m.s.vince != "" else "", ROSSO, 24)

# ------------------------------------------------------------------ finale e replay
func _disegna_finale() -> void:
	_velo(0.6)
	var r := Rect2(size / 2 - Vector2(560, 360), Vector2(1120, 720))
	_carta_vecchia(r)
	var cv: bool = m.s.vince == "C"
	_scritta(Rect2(r.position + Vector2(40, 24), Vector2(1040, 76)), ("Dracula vince!" if m.vampiro() else "Moriarty vince!" if m.sherlock() else "Vincono i Criminali!") if cv else ("Vincono i Cacciatori!" if m.vampiro() else "Vincono gli Agenti!" if m.solo() else "Vincono i Detective!"), f_tit, 62, ROSSO if cv else BLU, HORIZONTAL_ALIGNMENT_CENTER)
	_paragrafo(Rect2(r.position + Vector2(60, 106), Vector2(1000, 70)), m.s.perche, f_testo, 28, INCHIOSTRO, HORIZONTAL_ALIGNMENT_CENTER)
	var l := m.di_squadra(m.s.vince)
	if l.is_empty():
		_ritratto("agente", Rect2(r.get_center().x - 102, r.position.y + 180, 204, 236))
	for j in l.size():
		var id: String = m.s.pers[l[j]].id
		var q := Rect2(r.get_center().x - l.size() * 110 + j * 220 + 8, r.position.y + 180, 204, 236)
		_ritratto(id, q)
		_box(q, Color.TRANSPARENT, ORO, 4, 4)
		_scritta(Rect2(q.position.x - 6, q.end.y + 2, 216, 34), Dati.PERS[id][0], f_tit, 23, INCHIOSTRO, HORIZONTAL_ALIGNMENT_CENTER)
	var y := r.position.y + 466
	var frasi := ["Round giocati: %d. Giri del Pericolo: %d su %d." % [m.s.round, m.manette(), m.s.meta],
		("Aree in Tensione: %d su 3." % m.s.tens.size()) if m.sherlock() else ("Tesori rubati: %d su %d." % [m.s.rubati.size(), m.s.meta])]
	if m.vampiro():
		frasi = ["Round giocati: %d. Oscurità: %d su 12." % [m.s.round, m.s.osc], "Servi in gioco %d, Tane %d, Eventi rimasti %d." % [m.in_gioco("S").size(), m.s.tane.size(), m.s.ev.size()]]
	elif not m.s.colpo.is_empty():
		frasi[1] = "Piani preparati: %d su 2. Informazioni trovate: %d su 2." % [m.s.colpo.pf, m.s.colpo.nf]
	for i in m.di_squadra("C"):
		var tac: Array = m.s.pers[i].tac.slice(-9).map(func(c): return Motore.nome_citta(c))
		frasi.append("Il taccuino di %s: %s%s" % [m.nomep(i), "... " if m.s.pers[i].tac.size() > 9 else "", ", ".join(PackedStringArray(tac))])
	for f in frasi:
		_scritta(Rect2(r.position.x + 50, y, 1020, 32), f, f_testo, 24, INCHIOSTRO, HORIZONTAL_ALIGNMENT_CENTER)
		y += 34
	var b := r.end.y - 92
	_bottone(Rect2(r.position.x + 40, b, 330, 66), "Rivedi la partita", _avvia_replay, BLU, 28)
	_bottone(Rect2(r.position.x + 395, b, 330, 66), "Diario", func(): sopra = "diario", ACCIAIO2, 28)
	_bottone(Rect2(r.position.x + 750, b, 330, 66), "Torna al menu", func(): _al_menu(), ROSSO, 28)

## tutta la partita di seguito, senza pause: si vedono anche le mosse segrete
func _avvia_replay() -> void:
	var mosse := []
	var t := 0.5
	var libero := {}
	var dove := {}
	for e in film:
		match e.t:
			"entra":
				mosse.append({"k": "entra", "b": e.b, "c": e.c, "t": t})
				dove[e.b] = e.c
				t += 0.10
			"muovi", "segreta":
				if str(e.da) == "":
					mosse.append({"k": "entra", "b": e.b, "c": e.c, "t": t})
					continue
				var l: Array = e.v if e.v.size() > 1 else [e.da, e.c]
				var t0 := maxf(t, libero.get(e.b, 0.0))
				var du := 0.42 * (l.size() - 1)
				mosse.append({"k": "muovi", "b": e.b, "v": l, "t": t0, "d": du, "seg": e.t == "segreta"})
				libero[e.b] = t0 + du
				t = maxf(t, t0) + 0.22
			"eliminato":
				mosse.append({"k": "via", "b": e.b, "c": e.c, "t": maxf(t, libero.get(e.b, 0.0))})
			"furto":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.3, "x": "Furto!", "col": ORO})
			"scoperto":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.2, "x": "Scoperto!", "col": ROSSO})
			"tana", "trovata", "terrore", "piano", "distrutta":
				if e.c != "":
					mosse.append({"k": "lampo", "c": e.c, "t": t + 0.1, "x": {"tana": "Una Tana", "trovata": "Reliquia", "terrore": "Terrore", "piano": "Piano" if e.get("sq", "") == "C" else "Informazioni", "distrutta": "Distrutta"}[e.t], "col": ORO})
			"mare":
				mosse.append({"k": "via", "b": "P0", "c": "", "t": maxf(t, libero.get("P0", 0.0))})
			"indaga":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.1, "x": "", "col": CARTA})
			"dado":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.1, "x": _nome_dado(e.f, e.get("ok", false)), "col": Color(1, 0.6, 0.3)})
			"esplosione":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.1, "x": "ESPLOSIONE", "col": Color(1, 0.5, 0.1)})
	replay = {"m": mosse, "t": 0.0, "fine": t + 2.0, "vel": 1.0}
	sopra = ""
	z = 1.0

func _disegna_replay() -> void:
	var q := _scala() / z * clampf(z, 1.0, 2.2)
	var p := {}
	var seg := {}
	var scie := {}
	var t: float = minf(replay.t, replay.fine)
	for e in replay.m:
		if e.t > t:
			continue
		match e.k:
			"entra":
				p[e.b] = _citta_pos(e.c)
			"muovi":
				var f: float = clampf((t - e.t) / maxf(0.01, e.d), 0, 1) * (e.v.size() - 1)
				var i := mini(int(f), e.v.size() - 2)
				p[e.b] = _citta_pos(e.v[i]).lerp(_citta_pos(e.v[i + 1]), f - i)
				seg[e.b] = e.seg
				if m.squadra(e.b) == "C" and e.b[0] == "P":
					if not scie.has(e.b):
						scie[e.b] = [_citta_pos(e.v[0])]
					for j in range(1, i + 1):
						scie[e.b].append(_citta_pos(e.v[j]))
					scie[e.b].append(p[e.b])
			"via":
				p.erase(e.b)
	for b in scie:
		var l: Array = scie[b].slice(-14)
		for j in range(1, l.size()):
			draw_line(_a_schermo(l[j - 1]), _a_schermo(l[j]), Color(COL_SEG[int(b.substr(1)) % 2], 0.15 + 0.7 * j / l.size()), 7 * q, true)
	for b in p:
		_pedina(b, _a_schermo(p[b]) + Vector2({"A": -18, "S": 18, "B": -18, "P": 0}[b[0]], 10) * q, q, 0.75 if seg.get(b, false) else 1.0)
	for e in replay.m:
		if e.k == "lampo" and t >= e.t and t < e.t + 1.1:
			var a: float = 1.0 - (t - e.t) / 1.1
			var c := _a_schermo(_citta_pos(e.c))
			draw_arc(c, (26 + 60 * (1 - a)) * q, 0, TAU, 32, Color(e.col, a), 5 * q, true)
			if e.x != "":
				_scritta(Rect2(c + Vector2(-150, -140) * q, Vector2(300, 40) * q), e.x, f_tit, int(30 * q), Color(e.col, a), HORIZONTAL_ALIGNMENT_CENTER, int(8 * q), Color(0, 0, 0, a))
	var r := Rect2(M.position.x + 14, M.end.y - 64, M.size.x - 28, 52)
	_box(r, Color(0.04, 0.05, 0.08, 0.9), ORO, 2, 8)
	var barra := Rect2(r.position + Vector2(16, 21), Vector2(r.size.x - 480, 10))
	_box(barra, ACCIAIO2, Color.TRANSPARENT, 0, 5)
	_box(Rect2(barra.position, Vector2(barra.size.x * t / replay.fine, 10)), ORO, Color.TRANSPARENT, 0, 5)
	_bottone(Rect2(r.end.x - 452, r.position.y + 6, 140, 40), "Da capo", func(): replay.t = 0.0, BLU, 20)
	_bottone(Rect2(r.end.x - 304, r.position.y + 6, 140, 40), ["Veloce", "Normale"][int(replay.vel > 1.5)], func(): replay.vel = 1.0 if replay.vel > 1.5 else 2.5, ACCIAIO2, 20)
	_bottone(Rect2(r.end.x - 156, r.position.y + 6, 140, 40), "Chiudi", func(): replay = {}; sopra = "finale", ROSSO, 20)

# ------------------------------------------------------------------ tutorial
func _tutorial_passo() -> void:
	if not tut.is_empty() or not sopra in ["", "finale"]:
		return
	for p in Testi.TUTORIAL[tutorial]:
		if tut_visti.has(p.id):
			continue
		if p.get("dopo", "") != "" and not tut_visti.has(p.dopo):
			continue
		if _condizione(p.q):
			tut = p
			return

func _condizione(q: String) -> bool:
	if m.s.vince != "":
		return q == "fine"
	var pronto := _posso() and mostra.is_empty() and strada.is_empty()
	var dec: String = m.s.dec[0].k if not m.s.dec.is_empty() else ""
	var mia := "C" if tutorial in TUT_C else "D"
	if q.begins_with("opz:"):
		return pronto and _opzioni().any(func(o): return o.t == q.substr(4))
	match q:
		"bomba_c", "bomba_mia":
			return mostra.is_empty() and m.s.bomba != ""
		"piazza", "esplodi":
			return pronto and _opzioni().any(func(o): return o.t == "bomba" and o.m == q)
		"esplosa":
			return mostra.is_empty() and not m.s.tens.is_empty()
		"disinnescata":
			return mostra.is_empty() and m.s.diario.any(func(d): return "disinnescata" in d.t)
		"lucchetti":
			return pronto and dec == "" and m.s.attivo == "P0" and m.s.bomba == "" and m.fatte("P0") >= 1
		"carta":
			return pronto and dec == "" and m.s.attivo != "" and m.s.attivo[0] == "P" and not m.pezzo(m.s.attivo).mano.is_empty()
		"recluta":
			return pronto and _opzioni().any(func(o): return o.get("f", "") == "recluta")
		"indizio_gioco":
			return pronto and not m.s.ind.map.is_empty()
		"ferita":
			return mostra.is_empty() and range(m.s.pers.size()).any(func(i): return m.ferite(i) > 0)
		"piano_c":
			return mostra.is_empty() and m.s.colpo.pf >= 1
		"regina":
			return mostra.is_empty() and m.s.colpo.pos >= 0
		"oscurita":
			return pronto
		"fase_d":
			return m.s.fase == "D" and m.s.round >= 1 and _ora() > prossimo - 0.2
		"round3":
			return pronto and m.s.round >= 3 and m.s.fase == mia and dec == ""
		"giorno":
			return pronto and dec == "" and m.s.mom == "G" and m.s.attivo == "P0"
		"tana":
			return mostra.is_empty() and not m.s.tane.is_empty()
		"servo":
			return mostra.is_empty() and not m.in_gioco("S").is_empty()
		"reliquia":
			return pronto and not m.s.rel.is_empty()
		"morso":
			return mostra.is_empty() and m.di_squadra("D").any(func(i): return m.s.pers[i].morsi > 0)
		"speciale_w":
			return pronto and dec == "" and m.s.attivo == "P0" and not m.s.spec.C.h.is_empty()
		"subito":
			return true
		"posiziona":
			return pronto and dec == "posiziona"
		"posiziona_pers":
			return pronto and dec == "posiziona" and m.s.dec[0].b[0] == "P"
		"chiparte", "tesoro", "nascondi", "minaccia", "lucchetto", "scarta":
			return pronto and dec == q
		"scegli_elemento":
			return pronto and dec == "" and m.s.attivo == "" and m.s.fase == mia
		"gruppo":
			return pronto and dec == "" and m.s.attivo in GRUPPI_PED
		"turno":
			return pronto and dec == "" and m.s.attivo != "" and m.s.attivo[0] == "P"
		"turno2":
			return pronto and dec == "" and m.s.attivo != "" and m.s.attivo[0] == "P" and m.fatte(m.s.attivo) >= 1
		"carte":
			return pronto and dec == "" and m.s.attivo != "" and m.s.attivo[0] == "P" and m.pezzo(m.s.attivo).mano.size() >= 2
		"fase_c":
			return m.s.fase == "C" and m.s.round >= 1 and _ora() > prossimo - 0.2
		"segreta":
			return m.s.fase == "C" and m.s.diario.any(func(d): return "di nascosto" in d.t or "nasconde" in d.t)
		"evento":
			return m.s.evento != "" and _ora() > prossimo - 0.3
		"avvistamento":
			return not m.s.avv.is_empty() and mostra.is_empty()
		"segnalini":
			return pronto and m.nascosti().any(func(i): return not m.segnalini(i).is_empty())
		"furto":
			return m.s.rubati.size() > 0 and mostra.is_empty()
		"scoperto":
			return m.s.diario.any(func(d): return "è In Fuga!" in d.t) and mostra.is_empty()
		"manette":
			return m.manette() >= 1 and mostra.is_empty()
		"speciale":
			return pronto and m.s.pian[mia].size() >= m.costo_speciale(mia) and m.s.attivo != "" and m.s.attivo[0] == "P"
		"ruba":
			return pronto and _opzioni().any(func(o): return o.t == "ruba")
		"in_fuga":
			return pronto and m.s.attivo != "" and m.s.attivo[0] == "P" and not m.pezzo(m.s.attivo).nas
		"round2":
			return pronto and m.s.round >= 2 and m.s.fase == mia and dec == ""
	return false

func _rett(n: String) -> Rect2:
	var x := M.end.x + 8
	var w := size.x - x - 8
	match n:
		"mappa":
			return M
		"pericolo":
			return Rect2(x, 62, w, 180)
		"tesori":
			return Rect2(x, 248, w, 150)
		"pian":
			return Rect2(x, 404, w, 142)
		"comandi":
			return Rect2(x, 552, w, size.y - 560)
		"mano":
			return Rect2(8, M.end.y + 8, M.end.x - 8, size.y - M.end.y - 16)
		"squadre":
			return Rect2(6, 62, 252, M.size.y)
		"barra":
			return Rect2(6, 6, size.x - 12, 50)
	return Rect2()

func _disegna_tutorial() -> void:
	var ev := _rett(tut.get("r", ""))
	var blocca: bool = tut.get("b", true)
	if blocca:
		zone = []
	if ev.size.x > 0:
		for k in 3:
			_box(ev.grow(3 + k * 3), Color.TRANSPARENT, Color(1, 0.9, 0.4, 0.9 - 0.28 * k), 4, 10)
	var w := 700.0
	var hh := f_testo.get_multiline_string_size(tut.x, HORIZONTAL_ALIGNMENT_LEFT, w - 190, 23).y
	var h := maxf(220, hh + 130)
	# il riquadro sta sulla mappa, lontano da quello che indica
	var p := Vector2(M.position.x + 24, M.position.y + 24)
	if tut.get("r", "") in ["squadre"]:
		p.x = M.end.x - w - 24
	if tut.get("r", "") == "mappa":
		p = Vector2(M.end.x + 16 - w + 560, size.y - h - 16)
		p.x = size.x - w - 12
	var r := Rect2(p, Vector2(w, h))
	_carta_vecchia(r)
	_ritratto(TUT_CHI.get(tutorial, "zack"), Rect2(r.position + Vector2(16, 18), Vector2(134, 168)))
	_scritta(Rect2(r.position + Vector2(166, 12), Vector2(w - 186, 44)), tut.t, f_tit, 31, ROSSO if tutorial in TUT_C else BLU)
	draw_multiline_string(f_testo, r.position + Vector2(166, 60 + f_testo.get_ascent(23)), tut.x, HORIZONTAL_ALIGNMENT_LEFT, w - 186, 23, -1, INCHIOSTRO)
	var id: String = tut.id
	_bottone(Rect2(r.end.x - 226, r.end.y - 62, 208, 48), "Ho capito", func(): tut_visti[id] = true; tut = {}; prossimo = maxf(prossimo, _ora() + 0.3), VERDE, 24)
	_bottone(Rect2(r.position.x + 166, r.end.y - 62, 190, 48), "Esci dal tutorial", func(): tutorial = ""; tut = {}, GRIGIO, 18)
