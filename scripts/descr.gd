class_name Descr
extends RefCounted
## Testi delle mosse e delle decisioni, uguali per il tavolo e per i telefoni.

const GRUPPI := ["muovi", "indaga", "combatti", "terrore", "ruba", "colpo", "piano", "bomba", "servo", "tana", "trova", "trasfusione", "indizio", "spostaind", "blocco", "cura", "pers", "pianifica", "pesca", "spesca", "promuovi", "chiama", "cambia", "fine"]
const NOME_GRUPPO := {"muovi": "Muovere", "indaga": "Indagare", "combatti": "Combattere", "ruba": "Rubare il Tesoro", "bomba": "Bomba", "pers": "Azione Personaggio", "pianifica": "Pianificare", "pesca": "Pescare 1 carta", "spesca": "Azione Speciale", "cambia": "Cambia personaggio", "terrore": "Terrorizzare", "colpo": "Il Colpo", "piano": "Piano", "servo": "Creare un Servo", "tana": "Creare una Tana", "trova": "Trovare", "trasfusione": "Trasfusione", "indizio": "Mettere un Indizio", "spostaind": "Spostare l'Indizio", "blocco": "Posto di Blocco", "cura": "Curare 1 Ferita", "promuovi": "Esperto", "chiama": "Chiamare rinforzi", "fine": "Fine del Turno"}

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
		return "i Servi" if m.vampiro() else "gli Scagnozzi"
	if e == "BR":
		return "i Briganti"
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
					av = " (Avvistamento %s)" % ", ".join(PackedStringArray(q.a.map(func(x): return a(x) if not "|" in x else "al Posto di Blocco")))
			return "%sVai %s%s%s" % ["" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": ", a(o.c), " restando In Fuga" if o.get("sco", false) else "", av]
		"combatti":
			return "%sAttacca %s" % ["" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": ", m.nome(o.x)]
		"indaga":
			return "%s%s %s" % ["" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": ", _ind(m), a(o.c)]
		"pianifica":
			return "Pianifica" if o.b[0] == "P" else _mai(m.nome(o.b)) + ": pianifica"
		"pesca":
			return "Pesca 2 carte, ma ti scopri" if m.vampiro() and m.s.attivo == "P0" and m.s.pers[0].c == "castello" and m.s.pers[0].nas else "Pesca 1 carta Risorse"
		"terrore":
			return "%s: terrorizza %s" % [_mai(m.nome(o.b)), citta(m.pezzo(o.b).c)]
		"cura":
			return "Cura 1 Ferita"
		"indizio":
			return "Metti in gioco un Indizio"
		"spostaind":
			return "%s: porta l'Indizio %s" % [_mai(m.nome(o.b)), a(o.c)]
		"blocco":
			return "%s: blocca la strada per %s" % [_mai(m.nome(o.b)), citta(o.c)]
		"promuovi":
			return "%s diventa Esperto (%s)" % [_mai(m.nome(o.b)), m._carta(o.k)]
		"chiama":
			return "%s %s" % ["Agente" if m.s.fase == "D" else "Scagnozzo", a(o.c)]
		"piano":
			return "Prepara il piano %d" % (m.s.colpo.pf + 1) if m.s.fase == "C" else "Trova le informazioni %d" % (m.s.colpo.nf + 1)
		"colpo":
			return "Ruba %s" % Motore._min(Motore.COLPI[m.s.colpo.id].n)
		"servo":
			return "Prepara un Servo qui, in segreto" if o.m == "prepara" else "Metti in gioco il Servo %s" % a(o.c)
		"tana":
			return "%s %s" % [Dati.TANE[o.q].get_slice(":", 0), a(o.c)]
		"trova":
			return "Prendi %s" % Dati.RELIQUIE[o.r] if o.has("r") else "Trova l'Indizio"
		"trasfusione":
			return "Trasfusione: cura %s" % m.nomep(int(o.q))
		"prendi":
			return "Prendi %s dalla Pianificazione" % m._carta(o.k)
		"gioca":
			match o.f:
				"carrozza":
					return "Carrozza: vai %s" % a(o.c)
				"supporto":
					return "Supporto: %s %s" % [_ind(m).to_lower(), a(o.c)] if not o.has("x") else "Supporto: %s va %s" % [m.nome(o.x), a(o.c)]
				"agenti":
					return "Agente: %s va %s" % [m.nome(o.x), a(o.c)]
				"recluta":
					return "%s diventa Esperto" % _mai(m.nome(o.x))
				"citta":
					if m.vampiro():
						return "Metti in gioco %s %s" % ["un Brigante" if m.s.fase == "C" else "una Reliquia", a(o.c)]
					return "Metti in gioco %s %s" % ["un Agente" if m.s.fase == "D" else "uno Scagnozzo", a(o.c)]
		"spesca":
			return "Scarta %d carte dalla Pianificazione e pesca 1 Azione Speciale" % m.costo_speciale(m.s.fase)
		"speciale":
			return "Gioca «%s»" % Dati.SPECIALI[o.k][0]
		"pers":
			return dati(m, m.s.pers[int(m.s.attivo.substr(1))].id)[3]
		"ruba":
			return "Ruba %s" % Motore._min(Dati.TESORI[o.id][0])
		"bomba":
			return "Fai esplodere la Bomba %s" % a(o.c) if o.m == "esplodi" else "Piazza una Bomba %s" % a(o.c)
		"dec":
			return _testo_dec(m, o)
	return "?"

## nome, ruolo, ..., Abilità e testo di un personaggio: in Darkness of Dracula si usa l'altro lato della scheda
static func dati(m: Motore, id: String) -> Array:
	return Dati.DPERS[id] if m != null and m.vampiro() else Dati.PERS[id]

static func _ind(m: Motore) -> String:
	return "Cerca" if m.vampiro() else "Indaga"

static func _mai(t: String) -> String:
	return Motore._mai(t)

static func _testo_dec(m: Motore, o: Dictionary) -> String:
	var d: Dictionary = m.s.dec[0]
	if o.get("no", false):
		return {"scambio": "Basta così", "passa": "Basta così", "distribuisci": "Basta così", "corrotti": "Basta così", "risorse": "Basta così", "riprova": "Tieni il risultato", "ritira": "Tieni il risultato", "scegli": "Tieni il risultato", "allerta": "Lascia stare"}.get(d.k, "No, grazie")
	match d.k:
		"agente", "ronda":
			return "Avanti"
		"indizio", "castello", "guardia", "sbarca", "trasporto", "lupo":
			return citta(o.c)
		"sblocca":
			return "Togli quello fra %s e %s" % [citta(o.x.get_slice("|", 0)), citta(o.x.get_slice("|", 1))]
		"via":
			return "%s (%s)" % [_mai(m.nome(o.b)), citta(o.c) if o.c != "" else "in Centrale"]
		"treno":
			var prima: int = m.s.colpo.pos
			m.s.colpo.pos = int(o.pos)
			var t := m.treno()
			m.s.colpo.pos = prima
			return "%d: %s" % [o.n, citta(t[0]) if t.size() == 1 else "fra %s e %s" % [citta(t[0]), citta(t[1])]]
		"medico":
			return "%s pesca 2 carte" % m.nomep(int(o.q)) if o.has("q") else "L'Agente pianifica 2 carte"
		"risorse":
			return "Metti 1 carta nuova in Pianificazione" if o.m == "pianifica" else "Prendi %s" % m._carta(o.k)
		"ritira", "allerta":
			return "Scarta %s" % m._carta(o.k)
		"scegli":
			return "%s (scarta %s)" % [_mai(o.f), m._carta(o.k)]
		"riprova":
			return "Ritira il dado"
		"fede":
			return "Reliquia %s" % a(o.c)
		"mosche":
			return "Elimina %s (%s)" % [Dati.RELIQUIE[o.r], citta(o.c)]
		"sigilli":
			return "%s: da %s a %s" % [_mai(Dati.RELIQUIE[o.r]), citta(o.da), citta(o.c)]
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
			return "Scarta %s" % m._carta(o.k)
		"minaccia", "spingi", "vai", "corri", "allarme", "dichiara":
			return _mai(a(o.c))
		"muovi1", "sgattaiola":
			return "%s va %s" % [_mai(m.nome(o.b)), a(o.c)]
		"prendipian", "distribuisci":
			return ("Prendi %s" % m._carta(o.k)) if m.in_due() else "%s prende %s" % [m.nomep(int(o.q)), m._carta(o.k)]
		"scambio":
			if m.in_due():
				return "Dai %s" % m._carta(o.k)
			return "%s dà %s" % [m.nomep(int(o.q)), m._carta(o.k)]
		"scambio2":
			return "Prendi %s%s" % [m._carta(o.k), "" if d.pian.size() == 1 else (" (dei Criminali)" if o.pian == "C" else " (dei Detective)")]
		"chipesca":
			return "Pesca %s" % m.nomep(int(o.q))
		"passa":
			return "%s dà %s" % [m.nomep(int(o.q)), m._carta(o.k)]
		"posta":
			return "Dai %s" % m._carta(o.k) if int(o.q) == int(d.p) else "Prendi %s" % m._carta(o.k)
		"indaga2":
			return "Indaga %s" % a(o.c)
		"sacrifica", "divisa", "brillante", "spara", "trappola":
			return "%s (%s)" % [_mai(m.nome(o.b)), citta(o.c)]
		"deduzione", "quale":
			return m.nomep(int(o.q))
		"spie":
			return "Scarta %s: Agente %s" % [m._carta(o.k), a(o.c)]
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
		if m.vampiro():
			return "Turno dei Briganti: 2 Azioni ciascuno" if e == "BR" else "Turno dei Servi: %s ciascuno" % ("2 Azioni" if m.max_azioni("S0") == 2 else "1 Azione")
		return "Turno degli %s: 2 Azioni ciascuno" % ("Agenti" if e == "AG" else "Scagnozzi")
	var d: Dictionary = m.s.dec[0]
	match d.k:
		"posiziona":
			return "Scegli la Città di partenza per %s%s" % [m.nome(d.b), " nell'" + Dati.AREE[d.a] if d.a != "" else ""]
		"agente":
			return "Si attiva %s" % m.nome("A%d" % int(d.i))
		"ronda":
			return "Ultima ronda degli Agenti"
		"indizio":
			return "Dove nascondete l'Indizio, nell'%s?" % Dati.AREE[d.a]
		"sblocca":
			return "Ci sono già 5 Posti di Blocco: quale sposti?"
		"via":
			return "Quale Agente eliminate per il resto della partita?"
		"castello":
			return "In quale castello guardate se c'è il braccialetto?"
		"guardia":
			return "A quale castello mettete la Guardia?"
		"treno":
			return "L'Orient Express avanza verso Parigi: di quante posizioni?"
		"medico":
			return "Chi aiuti?"
		"risorse":
			return "Pianifica ancora %d volt%s" % [d.n, "a" if d.n == 1 else "e"]
		"ritira":
			return "%s: vuoi scartare una carta e ritirare il dado?" % m.nomep(d.p)
		"scegli":
			return "%s: scarti una carta per scegliere il risultato?" % m.nomep(d.p)
		"allerta":
			return "%s: l'avversario ha ottenuto «%s». Lo annulli?" % [m.nomep(d.p), d.f]
		"riprova":
			return "Il dado dice «%s». Vuoi ritirarlo?" % d.f
		"fede":
			return "In quale Città mettete la Reliquia?"
		"mosche":
			return "Vuoi eliminare una Reliquia?"
		"sigilli":
			return "Volete spostare una Reliquia?"
		"sbarca":
			return "In quale Porto sbarchi?"
		"trasporto":
			return "In quale Tana ti portano i Briganti?"
		"lupo":
			return "Dove corri, entro 2 Città?"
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
			return "%s deve scartare %d cart%s" % [m.nomep(d.p), d.n, "a" if d.n == 1 else "e"]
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
			return "In quale Area pensi che ci sia %s?" % ("Dracula" if m.vampiro() else "un Criminale")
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
