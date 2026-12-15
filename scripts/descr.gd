class_name Descr
extends RefCounted
## Testi delle mosse e delle decisioni, uguali per il tavolo e per i telefoni.

const GRUPPI := ["muovi", "indaga", "combatti", "ruba", "bomba", "pers", "pianifica", "pesca", "spesca", "cambia", "fine"]
const NOME_GRUPPO := {"muovi": "Muovere", "indaga": "Indagare", "combatti": "Combattere", "ruba": "Rubare il Tesoro", "bomba": "Bomba", "pers": "Azione Personaggio", "pianifica": "Pianificare", "pesca": "Pescare 1 carta", "spesca": "Azione Speciale", "cambia": "Cambia personaggio", "fine": "Fine del Turno"}

static func citta(c: String) -> String:
	return Motore.nome_citta(c)

static func a(c: String) -> String:
	var n := citta(c)
	return ("ad " if n.begins_with("A") else "a ") + n

static func carta(k: String) -> String:
	return "%s di %s" % [Motore.NOME_RIS[Motore.colore_carta(k)], citta(k)]

static func elemento(m: Motore, e: String) -> String:
	if e == "AG":
		return "gli Agenti"
	if e == "SC":
		return "gli Scagnozzi"
	if m.in_due():
		var l := m.di_squadra(m.squadra(e))
		return "%s e %s" % [m.nomep(l[0]), m.nomep(l[1])]
	return m.nomep(int(e.substr(1)))

## gruppo di una mossa: azione (muovi, indaga...) oppure "k:<carta>" per le mosse che partono da una carta
static func gruppo(o: Dictionary) -> String:
	match o.t:
		"gioca", "speciale":
			return "k:" + o.k
		"prendi":
			return "p:" + o.k
	return o.t

static func testo(m: Motore, o: Dictionary) -> String:
	match o.t:
		"attiva":
			return _mai(elemento(m, o.e))
		"fine":
			return "Fine del Turno"
		"cambia":
			return "Passa a " + m.nome(o.e)
		"muovi":
			var av := ""
			if o.b[0] == "P" and m.squadra(o.b) == "C":
				var q: Dictionary = m.arrivi(o.b)[o.c]
				if not q.a.is_empty():
					av = " (Avvistamento %s)" % ", ".join(PackedStringArray(q.a.map(func(x): return a(x))))
			return "%sVai %s%s%s" % ["" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": ", a(o.c), " restando In Fuga" if o.get("sco", false) else "", av]
		"combatti":
			return "%sAttacca %s" % ["" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": ", m.nome(o.x)]
		"indaga":
			return "%sIndaga %s" % ["" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": ", a(o.c)]
		"pianifica":
			return "Pianifica" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": pianifica"
		"pesca":
			return "Pesca 1 carta Risorse"
		"prendi":
			return "Prendi %s dalla Pianificazione" % carta(o.k)
		"gioca":
			match o.f:
				"carrozza":
					return "Carrozza: vai %s" % a(o.c)
				"supporto":
					return "Supporto: indaga %s" % a(o.c) if not o.has("x") else "Supporto: %s va %s" % [m.nome(o.x), a(o.c)]
				"agenti":
					return "Agente: %s va %s" % [m.nome(o.x), a(o.c)]
				"citta":
					return "Metti in gioco %s %s" % ["un Agente" if m.s.fase == "D" else "uno Scagnozzo", a(o.c)]
		"spesca":
			return "Scarta %d carte dalla Pianificazione e pesca 1 Azione Speciale" % m.costo_speciale(m.s.fase)
		"speciale":
			return "Gioca «%s»" % Dati.SPECIALI[o.k][0]
		"pers":
			return Dati.PERS[m.s.pers[int(m.s.attivo.substr(1))].id][3]
		"ruba":
			return "Ruba %s" % Motore._min(Dati.TESORI[o.id][0])
		"bomba":
			return "Fai esplodere la Bomba %s" % a(o.c) if o.m == "esplodi" else "Piazza una Bomba %s" % a(o.c)
		"dec":
			return _testo_dec(m, o)
	return "?"

static func _mai(t: String) -> String:
	return Motore._mai(t)

static func _testo_dec(m: Motore, o: Dictionary) -> String:
	var d: Dictionary = m.s.dec[0]
	if o.get("no", false):
		return {"scambio": "Basta così", "passa": "Basta così", "distribuisci": "Basta così", "corrotti": "Basta così"}.get(d.k, "No, grazie")
	match d.k:
		"posiziona", "nascondi":
			return "Parti da %s" % citta(o.c) if d.k == "nascondi" or d.b[0] == "P" else citta(o.c)
		"chiparte":
			return "%s parte da %s" % [m.nomep(int(o.q)), citta(o.c)]
		"tesoro", "lucchetto", "cambiatesoro":
			var t: String = Dati.TESORI[o.id][0]
			for x in m.s.tes:
				if x.id == o.id and d.k != "tesoro":
					t += " (%s)" % citta(x.c)
			return t
		"scarta", "paga", "scartapian":
			return "Scarta %s" % carta(o.k)
		"minaccia", "spingi", "vai", "corri", "allarme", "dichiara":
			return _mai(a(o.c))
		"muovi1", "sgattaiola":
			return "%s va %s" % [_mai(m.nome(o.b)), a(o.c)]
		"prendipian", "distribuisci":
			return ("Prendi %s" % carta(o.k)) if m.in_due() else "%s prende %s" % [m.nomep(int(o.q)), carta(o.k)]
		"scambio":
			if m.in_due():
				return "Dai %s" % carta(o.k)
			return "%s dà %s" % [m.nomep(int(o.q)), carta(o.k)]
		"scambio2":
			return "Prendi %s%s" % [carta(o.k), "" if d.pian.size() == 1 else (" (dei Criminali)" if o.pian == "C" else " (dei Detective)")]
		"chipesca":
			return "Pesca %s" % m.nomep(int(o.q))
		"passa":
			return "%s dà %s" % [m.nomep(int(o.q)), carta(o.k)]
		"posta":
			return "Dai %s" % carta(o.k) if int(o.q) == int(d.p) else "Prendi %s" % carta(o.k)
		"indaga2":
			return "Indaga %s" % a(o.c)
		"sacrifica", "divisa", "brillante", "spara", "trappola":
			return "%s (%s)" % [_mai(m.nome(o.b)), citta(o.c)]
		"deduzione", "quale":
			return m.nomep(int(o.q))
		"spie":
			return "Scarta %s: Agente %s" % [carta(o.k), a(o.c)]
		"acaso":
			return "Indaga %s" % a(o.c)
		"mongolfiera":
			return "Vola %s" % a(o.c)
		"quarea", "pantofola":
			return Dati.AREE[o.a]
		"controspia":
			return ", ".join(PackedStringArray(o.l.map(func(q): return "%s con %s" % [m.nome(q[0]), m.nome(q[1])])))
		"corrotti":
			match o.m:
				"muovi":
					return "%s va %s" % [_mai(m.nome(o.b)), a(o.c)]
				"combatti":
					return "%s attacca %s" % [_mai(m.nome(o.b)), m.nome(o.x)]
			return "%s: pianifica per i Criminali" % _mai(m.nome(o.b))
	return "?"

## la domanda a cui si sta rispondendo
static func domanda(m: Motore) -> String:
	if m.s.vince != "":
		return ""
	if m.s.dec.is_empty():
		if m.s.attivo == "":
			return "Chi gioca adesso il suo Turno?"
		var e: String = m.s.attivo
		if e[0] == "P":
			var resta := m.max_azioni(e) - m.fatte(e)
			if m.in_due():
				return "%s: %d Azion%s in comune" % [m.nome(e), resta, "e" if resta == 1 else "i"]
			return "%s: Azioni rimaste %d" % [m.nome(e), resta]
		return "Turno degli %s: 2 Azioni ciascuno" % ("Agenti" if e == "AG" else "Scagnozzi")
	var d: Dictionary = m.s.dec[0]
	match d.k:
		"posiziona":
			return "Scegli la Città di partenza per %s nell'%s" % [m.nome(d.b), Dati.AREE[d.a]]
		"chiparte":
			return "Quale Criminale parte In Fuga, e da quale Città dell'%s?" % Dati.AREE[d.a]
		"tesoro":
			return "Quale Tesoro mettete in gioco? La Città sarà a caso"
		"nascondi":
			return "%s parte nascost%s: scegli la Città segreta" % [m.nomep(d.p), m._o(d.p)]
		"lucchetto":
			return "Togliete un Lucchetto: a quale Tesoro?"
		"cambiatesoro":
			return "Volete cambiare la Città di un Tesoro?"
		"scarta":
			return "%s è stat%s colpit%s: scarta %d cart%s" % [m.nomep(d.p), m._o(d.p), m._o(d.p), d.n, "a" if d.n == 1 else "e"]
		"paga":
			return "Con quali carte paghi? Ne mancano %d" % Motore.totale(d.q)
		"minaccia", "spingi":
			return "Dove mandi %s?" % m.nome(d.b)
		"scartapian":
			return "Quale carta scartate dalla Pianificazione?"
		"muovi1":
			return "Puoi muovere una pedina: quale e dove?" if d.n == 1 else "Puoi muovere ancora %d pedine" % d.n
		"prendipian":
			return "Chi prende una carta dalla Pianificazione, e quale?"
		"scambio":
			return "Quale carta della mano vuoi scambiare con la Pianificazione?"
		"scambio2":
			return "Quale carta prendi in cambio?"
		"chipesca":
			return "Chi pesca %s?" % ("una carta" if d.n == 1 else "%d carte" % d.n)
		"passa":
			return "I Detective possono scambiarsi le carte"
		"distribuisci":
			return "Prendete in mano le carte della Pianificazione"
		"sgattaiola":
			return "Sei in un'Area in Tensione: vuoi spostarti di una Città?"
		"posta":
			return "Quale carta dai al compagno, o prendi da lui?"
		"indaga2":
			return "In quale Città collegata indaghi?"
		"sacrifica":
			return "Quale Scagnozzo elimini?"
		"deduzione", "quale":
			return "Di quale Criminale?"
		"spara":
			return "A chi spari?"
		"spie":
			return "Quale carta scarti, e dove entra l'Agente?"
		"acaso":
			return "Quale carta scarti per indagare nella sua Città?"
		"mongolfiera":
			return "Quale carta scarti per volare nella sua Città?"
		"divisa":
			return "Con quale Agente ti scambi di posto?"
		"vai", "corri":
			return "Dove vai?"
		"allarme":
			return "In quale Città dai il falso allarme?"
		"dichiara":
			return "%s: quale Città collegata alla tua dichiari?" % m.nomep(d.p)
		"quarea":
			return "In quale Area pensi che ci sia un Criminale?"
		"pantofola":
			return "Quale altra Area nomini, per confondere i Detective?"
		"brillante":
			return "Quale Agente indaga in tutte le Città collegate?"
		"trappola":
			return "Chi cade in trappola?"
		"controspia":
			return "Chi si scambia di posto?"
		"corrotti":
			return "Agenti corrotti: cosa fanno per te?"
	return "Scegli"
