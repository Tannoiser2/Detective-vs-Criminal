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
const TUTTI := ["zack", "sofia", "naira", "zoltan", "eva", "dimitriy", "sherlock", "watson", "mycroft", "lestrade", "irene", "moriarty"]
const PASSO_RUOLI := 159.0          # altezza di ogni riga nella preparazione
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
var tutorial := ""                 # "" | D | C | 2 (la variante per due)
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
	var c := ["naira", "zoltan"] if variante == "base" else ["moriarty"]
	var d := ["zack", "sofia"] if variante == "base" else ["sherlock", "watson"]
	var vecchi := ruoli
	ruoli = []
	for id in c:
		ruoli.append({"sq": "C", "id": id, "tipo": "ia", "posto": -1, "nome": "", "liv": "normale"})
	for id in d:
		ruoli.append({"sq": "D", "id": id, "tipo": "ia", "posto": -1, "nome": "", "liv": "normale"})
	var primo := true
	for r in ruoli:
		if r.sq == mia and primo:
			r.tipo = "schermo"
			r.nome = "Giocatore"
			primo = false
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
	var cfg := {"var": variante, "tesori": tesori, "due": due, "crim": [], "det": []}
	if seme != 0:
		cfg["seme"] = seme
		rng.seed = seme
	ctrl = []
	for r in ruoli:
		(cfg.crim if r.sq == "C" else cfg.det).append(r.id)
		ctrl.append({"tipo": r.tipo, "posto": int(r.posto), "nome": r.nome, "liv": r.liv})
	m = Motore.new()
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
	# sq: D, C oppure "2" (la variante per due, da Detective)
	variante = "base"
	tesori = 3
	var mia := "C" if sq == "C" else "D"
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
	_inizia({"D": 1905, "C": 1911}.get(sq, 1907))

func _riprendi() -> void:
	if salvata == null:
		return
	m = Motore.new()
	m.carica(salvata.motore)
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
	for p in ctrl.size():
		if ctrl[p].tipo == "ia":
			ctrl[p].tipo = "tel"
			ctrl[p].posto = i
			ctrl[p].nome = posti[i].nome
			m._scrivi("%s guida ora %s." % [posti[i].nome, m.nomep(p)])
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
	for i in m.nascosti():
		pub.tok[str(i)] = m.segnalini(i)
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
		var sq: String = s.pers[i].sq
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
func _umani(sq: String) -> Array:
	return m.di_squadra(sq).filter(func(p): return ctrl[p].tipo != "ia")

## {ia: bool, liv, umani: [personaggi che possono scegliere]}
func _chi() -> Dictionary:
	var t := m.chi_tocca()
	if t.sq == "":
		return {"ia": false, "umani": []}
	if t.p >= 0:
		if ctrl[t.p].tipo == "ia":
			return {"ia": true, "liv": ctrl[t.p].liv, "umani": []}
		return {"ia": false, "umani": [t.p]}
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
	var sq := "Moriarty" if m.sherlock() and t.sq == "C" else ("i Criminali" if t.sq == "C" else "i Detective")
	if t.p >= 0:
		var n := m.nomep(t.p)
		return "Tocca a %s%s" % [n, " (IA)" if c.ia else " (%s)" % ctrl[t.p].nome]
	if m.s.attivo in ["AG", "SC"] and m.s.dec.is_empty():
		return "Toccano gli Agenti" if m.s.attivo == "AG" else "Toccano gli Scagnozzi"
	return ("Scelgono " if sq != "Moriarty" else "Sceglie ") + sq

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
	if m.s.attivo != "AG" and m.s.attivo != "SC":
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
	return Vector2(Dati.CITTA[c].x, Dati.CITTA[c].y)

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
				lampi.append({"c": e.c, "t": "Eliminato", "t0": _ora(), "col": ROSSO})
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
				mostra = {"k": "dado", "f": e.f, "t0": _ora(), "d": 1.7 * v, "b": e.b, "contro": e.contro}
				rete.suono("dado")
				att = maxf(att, 2.0 * v)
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
				_messaggio("Un giro completo del Pericolo: i Detective guadagnano %s!" % ("un Prigioniero" if m.sherlock() else "le Manette"))
				rete.suono("manette")
				att = maxf(att, 2.4 * v)
			"fase":
				rete.suono("turno")
				_messaggio(("Fase dei Detective" if e.f == "D" else ("Fase di Moriarty" if m.sherlock() else "Fase dei Criminali")) + " - Round %d" % m.s.round)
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
		if m.s.attivo in ["AG", "SC"] and _posso():
			for b in m.in_gioco("A" if m.s.attivo == "AG" else "S"):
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
	var l := m.in_gioco("A" if m.s.attivo == "AG" else "S").filter(func(b): return m.pezzo(b).un < 2 and not m.pezzo(b).sdr)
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
	if m.s.attivo in ["AG", "SC"]:
		var u := _unita()
		o = o.filter(func(x): return x.get("b", "") == u)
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
	draw_texture_rect(tex("carte/" + {"V": "verde", "G": "giallo", "P": "viola"}[Motore.colore_carta(k)]), r, false, col)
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
	if tutorial != "" and not tut.is_empty() and sopra in ["", "zoom", "finale"] and schermata == "gioco":
		_disegna_tutorial()

# ------------------------------------------------------------------ menu
func _disegna_menu() -> void:
	var o := Vector2((size.x - 1920) / 2, (size.y - 1080) / 2)
	draw_texture_rect(tex("legno"), Rect2(Vector2.ZERO, size), false, Color(0.45, 0.48, 0.6))
	# copertina
	var rc := Rect2(o + Vector2(40, 40), Vector2(560, 637))
	draw_rect(rc.grow(5), Color(0.04, 0.05, 0.08))
	draw_texture_rect(tex("copertina"), rc, false)
	var y := o.y + 712
	if salvata != null:
		_bottone(Rect2(o.x + 40, y, 560, 66), "Riprendi la partita", _riprendi, VERDE, 30)
		y += 76
	_bottone(Rect2(o.x + 40, y, 275, 66), "Tutorial Detective", func(): _inizia_tutorial("D"), BLU, 25)
	_bottone(Rect2(o.x + 325, y, 275, 66), "Tutorial Criminali", func(): _inizia_tutorial("C"), ROSSO, 25)
	y += 76
	_bottone(Rect2(o.x + 40, y, 275, 60), "Regolamento", func(): sopra = "regole"; pagina = 0, ACCIAIO2, 25)
	_bottone(Rect2(o.x + 325, y, 275, 60), "Schermo intero", func(): rete.schermo_intero(), ACCIAIO2, 25)
	y += 70
	_bottone(Rect2(o.x + 40, y, 560, 56), "Tutorial: la partita in due", func(): _inizia_tutorial("2"), ORO.darkened(0.45), 25)
	# preparazione
	var r := Rect2(o + Vector2(630, 40), Vector2(860, 1000))
	_acciaio(r)
	_scritta(Rect2(r.position + Vector2(30, 14), Vector2(800, 50)), "Prepara la partita", f_tit, 38, ORO)
	_scelta(Rect2(r.position + Vector2(30, 70), Vector2(395, 56)), "Gioco base: i Tesori", variante == "base", func(): _cambia_variante("base"); _pubblica(), 25)
	_scelta(Rect2(r.position + Vector2(435, 70), Vector2(395, 56)), "Sherlock Holmes: Alta Tensione", variante == "sherlock", func(): _cambia_variante("sherlock"); _pubblica(), 25)
	var yy := r.position.y + 140
	for i in ruoli.size():
		_disegna_ruolo(i, Rect2(r.position.x + 30, yy, 800, 154))
		yy += PASSO_RUOLI
	if ruoli.size() == 3:
		_carta_vecchia(Rect2(r.position.x + 30, yy, 800, 150))
		_paragrafo(Rect2(r.position.x + 52, yy + 16, 756, 120), "Moriarty, da solo, vuole far esplodere tre Bombe in tre Aree diverse. Due Detective con due Agenti devono disinnescarle e completare tre volte il giro del Pericolo per arrestarlo.", f_testo, 25, INCHIOSTRO)
	yy = r.position.y + 782
	if variante == "base":
		_scritta(Rect2(r.position.x + 30, yy, 190, 46), "Azioni", f_tit, 23, CARTA)
		_scelta(Rect2(r.position.x + 225, yy, 265, 46), "4 per personaggio", not due, func(): _cambia_due(false), 21)
		_scelta(Rect2(r.position.x + 498, yy, 332, 46), "In due: 4 in comune", due, func(): _cambia_due(true), 21)
	yy += 54
	if variante == "base":
		_scritta(Rect2(r.position.x + 30, yy, 190, 48), "Tesori da rubare", f_tit, 23, CARTA)
		_scelta(Rect2(r.position.x + 225, yy, 70, 48), "3", tesori == 3, func(): tesori = 3)
		_scelta(Rect2(r.position.x + 303, yy, 70, 48), "5", tesori == 5, func(): tesori = 5)
	_scritta(Rect2(r.position.x + 400, yy, 110, 48), "Velocità", f_tit, 23, CARTA)
	for i in 3:
		var k := i
		_scelta(Rect2(r.position.x + 512 + i * 108, yy, 102, 48), ["Lenta", "Normale", "Veloce"][i], velocita == i, func(): velocita = k, 20)
	_bottone(Rect2(r.position.x + 30, r.position.y + 892, 800, 84), "Comincia la partita", func(): _inizia(), ROSSO, 40)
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

func _disegna_ruolo(i: int, r: Rect2) -> void:
	var u: Dictionary = ruoli[i]
	var cri: bool = u.sq == "C"
	_box(r, Color(0.28, 0.10, 0.11) if cri else Color(0.06, 0.20, 0.29), Color(0.04, 0.05, 0.08), 3, 10)
	var ri := Rect2(r.position + Vector2(8, 8), Vector2(124, r.size.y - 16))
	_ritratto(u.id, ri)
	_box(ri, Color.TRANSPARENT, ORO, 2, 4)
	_scritta(Rect2(r.position + Vector2(146, 8), Vector2(390, 34)), Dati.PERS[u.id][0], f_tit, 29, CARTA)
	_scritta(Rect2(r.position + Vector2(146, 40), Vector2(390, 26)), "%s - %s" % ["Criminale" if cri else "Detective", Dati.PERS[u.id][1]], f_corsivo, 21, Color(CARTA, 0.75))
	_paragrafo(Rect2(r.position + Vector2(146, 68), Vector2(396, 84)), "%s. %s" % [Dati.PERS[u.id][3], Dati.PERS[u.id][4]], f_testo, 20, CARTA)
	var x := r.position.x + 556
	if u.id != "moriarty" or variante == "base":
		_bottone(Rect2(x, r.position.y + 10, 232, 40), "Cambia personaggio", func(): scegli_pers = i; sopra = "personaggio", ACCIAIO2, 19)
	_bottone(Rect2(x, r.position.y + 56, 232, 46), {"ia": "IA", "schermo": "Su questo schermo", "tel": "Telefono"}[u.tipo], func(): _cambia_controllo(i), {"ia": GRIGIO, "schermo": VERDE, "tel": BLU}[u.tipo], 22)
	match u.tipo:
		"ia":
			for k in 3:
				var kk := k
				_scelta(Rect2(x + k * 78, r.position.y + 108, 76, 40), ["Facile", "Normale", "Esperta"][k], u.liv == LIVELLI[k], func(): u.liv = LIVELLI[kk]; _accoppia(i), 17)
		"schermo":
			_box(Rect2(x, r.position.y + 108, 232, 40), CARTA, INCHIOSTRO, 2, 6)
			_scritta(Rect2(x + 10, r.position.y + 108, 212, 40), u.nome, f_testo, 24, INCHIOSTRO)
			_zona(Rect2(x, r.position.y + 108, 232, 40), func(): _modifica_nome(i))
		"tel":
			_scritta(Rect2(x, r.position.y + 108, 232, 40), u.nome, f_grasso, 26, ORO, HORIZONTAL_ALIGNMENT_CENTER)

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
		campo.position = Vector2((size.x - 1920) / 2 + 630 + 30 + 556, (size.y - 1080) / 2 + 40 + 140 + campo_i * PASSO_RUOLI + 104)
		campo.size = Vector2(232, 46)
	elif campo.visible:
		campo.visible = false

func _disegna_scelta_personaggio() -> void:
	_velo()
	var u: Dictionary = ruoli[scegli_pers]
	var r := Rect2(size / 2 - Vector2(800, 440), Vector2(1600, 880))
	_acciaio(r)
	_scritta(Rect2(r.position + Vector2(40, 18), Vector2(1100, 50)), "Scegli il %s" % ("Criminale" if u.sq == "C" else "Detective"), f_tit, 40, ORO)
	_bottone(Rect2(r.end.x - 220, r.position.y + 20, 190, 52), "Chiudi", func(): sopra = "", ROSSO)
	var n := 0
	for id in TUTTI:
		if not u.sq in Dati.PERS[id][2] or (due and variante == "base" and id == "naira"):
			continue
		var c := Rect2(r.position + Vector2(40 + (n % 5) * 306, 92 + (n / 5) * 385), Vector2(296, 372))
		n += 1
		_box(c, ACCIAIO2, ORO if id == u.id else Color(0.04, 0.05, 0.08), 4, 8)
		_ritratto(id, Rect2(c.position + Vector2(8, 8), Vector2(280, 186)), 0.5)
		_scritta(Rect2(c.position + Vector2(12, 198), Vector2(272, 32)), Dati.PERS[id][0], f_tit, 25, ORO)
		_scritta(Rect2(c.position + Vector2(12, 228), Vector2(272, 24)), Dati.PERS[id][3], f_grasso, 20, CARTA)
		_paragrafo(Rect2(c.position + Vector2(12, 254), Vector2(272, 112)), Dati.PERS[id][4], f_testo, 19, CARTA)
		var d: String = id
		_zona(c, func(): _cambia_personaggio(scegli_pers, d); sopra = "")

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
	var sq: String = m.s.pers[chi[0]].sq
	_ritratto(m.s.pers[chi[0]].id, Rect2(r.position + Vector2(30, 40), Vector2(220, 280)))
	_scritta(Rect2(r.position + Vector2(280, 40), Vector2(530, 60)), "Tocca a %s" % Motore.new()._lista(chi.map(func(p): return ctrl[p].nome)), f_tit, 42, ROSSO if sq == "C" else BLU)
	_paragrafo(Rect2(r.position + Vector2(280, 112), Vector2(530, 190)), "Sullo schermo stanno per comparire le carte%s.\n\n%s" % [" e le posizioni segrete dei Criminali" if sq == "C" else " dei Detective", "Detective, giratevi!" if sq == "C" else "Criminali, giratevi!"], f_testo, 28, INCHIOSTRO)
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
	if not m.s.dec.is_empty() and m.s.dec[0].has("a") and m.s.dec[0].k in ["posiziona", "chiparte"] and _posso():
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
	var id: String = "agente" if b[0] == "A" else ("scagnozzo" if b[0] == "S" else pz.id)
	var t := tex("tes/ped_" + id)
	var h := (108.0 if b[0] == "P" else 92.0) * q
	var w := h * t.get_width() / t.get_height()
	var attivo: bool = m.s.attivo == b or (m.s.attivo in ["AG", "SC"] and sel_b == b and _posso())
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
	if b[0] != "P":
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
				f = ["colpito", "minaccia", "mancato"][int(e * 16) % 3]
			var lato := 150.0
			var giro := (1.0 - clampf(e / (mostra.d * 0.45), 0, 1)) * 5.0
			_box(Rect2(c - Vector2(260, 140), Vector2(520, 280)), Color(0.04, 0.05, 0.08, 0.86 * k), Color(ORO, k), 3, 12)
			draw_set_transform(c + Vector2(0, -18), giro, Vector2.ONE)
			draw_texture_rect(tex("tes/dado_" + f), Rect2(-lato / 2, -lato / 2, lato, lato), false, Color(1, 1, 1, k))
			draw_set_transform(Vector2.ZERO)
			if e > mostra.d * 0.45:
				_scritta(Rect2(c + Vector2(-240, 70), Vector2(480, 54)), {"colpito": "Colpito!", "minaccia": "Minaccia", "mancato": "Mancato"}[f], f_tit, 42, Color(ORO, k), HORIZONTAL_ALIGNMENT_CENTER)
		"furto":
			_box(Rect2(c - Vector2(380, 190), Vector2(760, 380)), Color(0.04, 0.05, 0.08, 0.88 * k), Color(ORO, k), 4, 12)
			_img("tes/" + mostra.id, Rect2(c - Vector2(200, 170), Vector2(400, 230)), Color(1, 1, 1, k))
			_scritta(Rect2(c + Vector2(-360, 66), Vector2(720, 50)), "%s RUBATO!" % "TESORO", f_tit, 44, Color(1, 0.4, 0.3, k), HORIZONTAL_ALIGNMENT_CENTER)
			_scritta(Rect2(c + Vector2(-360, 120), Vector2(720, 44)), "%s, %s" % [Dati.TESORI[mostra.id][0], Motore.nome_citta(mostra.c)], f_testo, 30, Color(CARTA, k), HORIZONTAL_ALIGNMENT_CENTER)

# ------------------------------------------------------------------ barra in alto
func _disegna_barra() -> void:
	_acciaio(Rect2(6, 6, size.x - 12, 50))
	var t := "Preparazione" if m.s.fase == "prep" else "Round %d" % m.s.round
	_scritta(Rect2(26, 8, 170, 46), t, f_tit, 27, ORO)
	# fasi del Round
	var fasi := [["C", "Moriarty" if m.sherlock() else "Criminali", ROSSO], ["D", "Detective", BLU]]
	var x := 200.0
	for f in fasi:
		var su: bool = m.s.fase == f[0]
		_box(Rect2(x, 12, 170, 38), f[2] if su else Color(0.1, 0.12, 0.17), ORO if su else Color(0.3, 0.33, 0.42), 2, 6)
		_scritta(Rect2(x + 6, 12, 158, 38), "Fase " + f[1], f_tit, 21, CARTA if su else Color(CARTA, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
		x += 178
	_scritta(Rect2(x + 16, 8, size.x - x - 16 - 800, 46), _chi_testo(), f_grasso, 26, CARTA)
	var b := size.x - 18
	for q in [["Menu", func(): _al_menu(), ROSSO], ["Regole", func(): sopra = "regole", BLU], ["Diario", func(): sopra = "diario", ACCIAIO2], [["Lenta", "Normale", "Veloce"][velocita], func(): velocita = (velocita + 1) % 3, ACCIAIO2], ["Segnalini: auto" if aiuti else "Segnalini: a mano", func(): aiuti = not aiuti, ACCIAIO2]]:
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
			_img("tes/ped_agente" if sq == "D" else "tes/ped_scagnozzo", Rect2(x, r.position.y + 4, 32, 44), Color.WHITE if a.c == "" else Color(0.25, 0.28, 0.34, 0.55))
			x += 33
		y += 58
		if sq == "D":
			y += 8
	if n == 3:
		var r := Rect2(8, y, 248, h - 6)
		_acciaio(r)
		_paragrafo(r.grow(-16), "Moriarty vince con tre Aree in Tensione.", f_corsivo, 22, CARTA, HORIZONTAL_ALIGNMENT_CENTER)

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
	for k in p.mano.size():
		draw_texture_rect(tex("carte/retro_r"), Rect2(x + k * 24, yc, 30, 46), false)
	var punti: bool = m.s.fase == p.sq
	if not punti or r.size.y > 190:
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
	_scritta(Rect2(xt, 74, r.end.x - xt - 10, 28), "Pericolo", f_tit, 22, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_scritta(Rect2(xt, 106, r.end.x - xt - 10, 54), "%d/4" % (m.s.per % 4), f_tit, 44, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	_scritta(Rect2(xt, 166, r.end.x - xt - 10, 26), "Giri", f_tit, 20, ORO, HORIZONTAL_ALIGNMENT_CENTER)
	_scritta(Rect2(xt, 190, r.end.x - xt - 10, 40), "%d su %d" % [man, m.s.meta], f_tit, 28, CARTA, HORIZONTAL_ALIGNMENT_CENTER)
	# Tesori o Bombe
	var rt := Rect2(x, 248, w, 150)
	_acciaio(rt)
	if m.sherlock():
		_disegna_bombe(rt)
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
	if m.s.attivo in ["AG", "SC"]:
		# linguette delle pedine
		var l := m.in_gioco("A" if m.s.attivo == "AG" else "S")
		var u := _unita()
		var bw := (w - 6 * (l.size() - 1)) / maxf(1, l.size())
		for i in l.size():
			var b: String = l[i]
			var rest: int = 0 if m.pezzo(b).sdr else 2 - m.pezzo(b).un
			_scelta(Rect2(x + i * (bw + 6), y, bw, 52), "%s %d: %d" % ["Agente" if cri == false else "Scagnozzo", int(b.substr(1)) + 1, rest], b == u, func(): sel_b = b; sel = "", 19)
		y += 58
		_scritta(Rect2(x, y, w, 26), "%s, Azioni rimaste %d" % [Motore.nome_citta(m.pezzo(u).c) if u != "" else "", 2 - m.pezzo(u).un if u != "" else 0], f_testo, 21, CARTA)
		y += 28
		mie = o.filter(func(q): return q.get("b", "") == u or q.t == "fine")
	elif m.in_due():
		# linguette dei due personaggi: le Azioni sono in comune, si passa dall'uno all'altro quando si vuole
		var l := m.di_squadra(m.s.fase)
		var bw := (w - 6) / 2
		for i in 2:
			var b := "P%d" % l[i]
			_scelta(Rect2(x + i * (bw + 6), y, bw, 44), m.nomep(l[i]), b == m.s.attivo, func(): if b != m.s.attivo: _gioca_opz({"t": "cambia", "e": b}), 20)
		y += 52
	if sel.begins_with("k:") or sel.begins_with("c:") or sel in ["combatti", "ruba", "bomba", "indaga"]:
		var l := _filtrate()
		var nome := ""
		if sel.begins_with("k:"):
			var k := sel.substr(2)
			nome = Descr.carta(k) if Dati.RISORSE.has(k) else Dati.SPECIALI[k][0]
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
	if m.s.attivo == "AG":
		gruppi = ["muovi", "indaga", "combatti", "pianifica"]
	elif m.s.attivo == "SC":
		gruppi = ["muovi", "combatti", "pianifica"]
	elif cri:
		gruppi.erase("indaga")
		gruppi.erase("ruba" if m.sherlock() else "bomba")
	else:
		gruppi.erase("ruba")
		gruppi.erase("bomba")
	var n := 0
	var bw := (w - 8) / 2
	for g in gruppi:
		var gg: String = g
		var l := mie.filter(func(q): return q.t == gg)
		var t: String = Descr.NOME_GRUPPO[g]
		if g == "pers":
			t = Dati.PERS[m.pezzo(m.s.attivo).id][3]
		elif l.size() == 1 and g in ["indaga", "ruba", "bomba"]:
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
	if cri and m.s.attivo[0] == "P" and not m.pezzo(m.s.attivo).nas and mie.any(func(q): return q.t == "muovi"):
		_scelta(Rect2(x, y, w, 38), "Muovendoti resti In Fuga" if resta_fuga else "Muovendoti ti nascondi", resta_fuga, func(): resta_fuga = not resta_fuga, 20)
		y += 44
	_bottone(Rect2(x, y, w, 46), "Fine del Turno", func(): _gioca_opz({"t": "fine"}), GRIGIO, 23, true, consiglio.get("t", "") == "fine")
	return y + 52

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
		mio = p
		break
	if mio < 0:
		for p in ctrl.size():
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
	if m.in_due():
		l = [mio]
	elif not mio in l.slice(0, 1):
		l.reverse()
	for p in l:
		var mano: Array = m.s.pers[p].mano
		var di: bool = p == mio
		var pw := cw if di else cw * 0.62
		var ph := h if di else h * 0.62
		var larg := maxf(200.0 if di else 130.0, mano.size() * (pw + 6))
		_scritta(Rect2(x, r.position.y + 5, larg, 24), ("Mano in comune" if m.in_due() else "Mano di " + Dati.PERS[m.s.pers[p].id][0]), f_tit, 18, ORO if di else Color(CARTA, 0.7))
		for j in mano.size():
			var rc := Rect2(x + j * (pw + 6), r.end.y - 8 - ph, pw, ph)
			_risorsa(mano[j], rc)
			_luce_carta(mano[j], rc)
		if mano.is_empty():
			_scritta(Rect2(x, r.position.y + 60, larg, 30), "nessuna carta", f_corsivo, 21, Color(CARTA, 0.5))
		x += larg + 22
	var sp: Array = m.s.spec[sq].h
	if not sp.is_empty():
		var sw := h * 400 / 612
		var posto := r.end.x - x - 14
		var passo := minf(sw + 6, (posto - sw) / maxf(1, sp.size() - 1)) if sp.size() > 1 else sw
		_scritta(Rect2(x, r.position.y + 5, maxf(160, posto), 24), "Azioni Speciali della squadra", f_tit, 18, ORO)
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
func _disegna_regole() -> void:
	_velo()
	var r := Rect2(size.x / 2 - 860, 20, 1720, size.y - 40)
	_carta_vecchia(r)
	var pp := Testi.REGOLE
	pagina = clampi(pagina, 0, pp.size() - 1)
	var p: Dictionary = pp[pagina]
	_scritta(Rect2(r.position + Vector2(44, 14), Vector2(r.size.x - 360, 62)), p.t, f_tit, 42, ROSSO)
	_scritta(Rect2(r.end.x - 300, r.position.y + 22, 256, 46), "pagina %d di %d" % [pagina + 1, pp.size()], f_corsivo, 24, GRIGIO, HORIZONTAL_ALIGNMENT_RIGHT)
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
	for k in pp.size():
		var kk := k
		_scelta(Rect2(x + k * 49, r.end.y - 76, 45, 50), str(k + 1), k == pagina, func(): pagina = kk, 19)
	_bottone(Rect2(r.end.x - 560, r.end.y - 80, 165, 56), "Indietro", func(): pagina -= 1, BLU, 24, pagina > 0)
	_bottone(Rect2(r.end.x - 385, r.end.y - 80, 165, 56), "Avanti", func(): pagina += 1, BLU, 24, pagina < pp.size() - 1)
	_bottone(Rect2(r.end.x - 210, r.end.y - 80, 165, 56), "Chiudi", func(): sopra = "finale" if schermata == "gioco" and m.s.vince != "" else "", ROSSO, 24)

# ------------------------------------------------------------------ finale e replay
func _disegna_finale() -> void:
	_velo(0.6)
	var r := Rect2(size / 2 - Vector2(560, 360), Vector2(1120, 720))
	_carta_vecchia(r)
	var cv: bool = m.s.vince == "C"
	_scritta(Rect2(r.position + Vector2(40, 24), Vector2(1040, 76)), ("Moriarty vince!" if m.sherlock() else "Vincono i Criminali!") if cv else "Vincono i Detective!", f_tit, 62, ROSSO if cv else BLU, HORIZONTAL_ALIGNMENT_CENTER)
	_paragrafo(Rect2(r.position + Vector2(60, 106), Vector2(1000, 70)), m.s.perche, f_testo, 28, INCHIOSTRO, HORIZONTAL_ALIGNMENT_CENTER)
	var l := m.di_squadra(m.s.vince)
	for j in l.size():
		var id: String = m.s.pers[l[j]].id
		var q := Rect2(r.get_center().x - l.size() * 110 + j * 220 + 8, r.position.y + 180, 204, 236)
		_ritratto(id, q)
		_box(q, Color.TRANSPARENT, ORO, 4, 4)
		_scritta(Rect2(q.position.x - 6, q.end.y + 2, 216, 34), Dati.PERS[id][0], f_tit, 23, INCHIOSTRO, HORIZONTAL_ALIGNMENT_CENTER)
	var y := r.position.y + 466
	var frasi := ["Round giocati: %d. Giri del Pericolo: %d su %d." % [m.s.round, m.manette(), m.s.meta],
		("Aree in Tensione: %d su 3." % m.s.tens.size()) if m.sherlock() else ("Tesori rubati: %d su %d." % [m.s.rubati.size(), m.s.meta])]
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
			"indaga":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.1, "x": "", "col": CARTA})
			"dado":
				mosse.append({"k": "lampo", "c": e.c, "t": t + 0.1, "x": {"colpito": "Colpito", "minaccia": "Minaccia", "mancato": "Mancato"}[e.f], "col": Color(1, 0.6, 0.3)})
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
		_pedina(b, _a_schermo(p[b]) + Vector2({"A": -18, "S": 18, "P": 0}[b[0]], 10) * q, q, 0.75 if seg.get(b, false) else 1.0)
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
	var mia := "C" if tutorial == "C" else "D"
	match q:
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
			return pronto and dec == "" and m.s.attivo in ["AG", "SC"]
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
	_ritratto("zoltan" if tutorial == "C" else "zack", Rect2(r.position + Vector2(16, 18), Vector2(134, 168)))
	_scritta(Rect2(r.position + Vector2(166, 12), Vector2(w - 186, 44)), tut.t, f_tit, 31, ROSSO if tutorial == "C" else BLU)
	draw_multiline_string(f_testo, r.position + Vector2(166, 60 + f_testo.get_ascent(23)), tut.x, HORIZONTAL_ALIGNMENT_LEFT, w - 186, 23, -1, INCHIOSTRO)
	var id: String = tut.id
	_bottone(Rect2(r.end.x - 226, r.end.y - 62, 208, 48), "Ho capito", func(): tut_visti[id] = true; tut = {}; prossimo = maxf(prossimo, _ora() + 0.3), VERDE, 24)
	_bottone(Rect2(r.position.x + 166, r.end.y - 62, 190, 48), "Esci dal tutorial", func(): tutorial = ""; tut = {}, GRIGIO, 18)
