#!/usr/bin/env python3
"""Genera i dati comuni del gioco (città, strade, carte, personaggi) per Godot e per la pagina dei telefoni.
Scrive scripts/dati.gd e web/js/dati.js. Uso: python3 tools/dati.py"""
import json,os
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
C=json.load(open(R+'/tools/citta.json'))
AREE={'brit':'Area britannica','fran':'Area francese','iber':'Area iberica','nord':'Area nordica','germ':'Area germanica','ital':'Area italica','aust':'Area austro-ungarica','russ':'Area russa','otto':'Area ottomana'}
rosse='parigi milano venezia belgrado sofia istanbul'.split()
G='''dublino:
edimburgo-liverpool liverpool-londra londra-plymouth
amsterdam-bruxelles bruxelles-parigi bruxelles-francoforte calais-parigi parigi-bordeaux parigi-zurigo
lisbona-madrid madrid-barcellona lisbona-siviglia siviglia-madrid
copenaghen-amburgo amburgo-berlino berlino-francoforte francoforte-monaco zurigo-monaco zurigo-milano monaco-venezia monaco-vienna
berlino-praga praga-vienna vienna-budapest budapest-belgrado belgrado-sarajevo
milano-roma venezia-roma roma-palermo
berlino-varsavia varsavia-minsk minsk-riga minsk-kiev kiev-odessa helsinki-pietroburgo pietroburgo-mosca'''
B='''dublino-edimburgo dublino-plymouth plymouth-lisbona plymouth-bordeaux edimburgo-oslo edimburgo-amsterdam londra-calais calais-amsterdam amsterdam-amburgo
oslo-copenaghen oslo-stoccolma stoccolma-helsinki stoccolma-riga copenaghen-riga riga-pietroburgo mosca-minsk mosca-kiev
bordeaux-madrid bordeaux-barcellona bordeaux-marsiglia barcellona-marsiglia marsiglia-milano marsiglia-palermo palermo-atene
venezia-sarajevo sarajevo-sofia belgrado-bucarest budapest-bucarest bucarest-odessa bucarest-sofia sofia-atene atene-istanbul istanbul-odessa'''
S=[[a,b,'r'] for a,b in zip(rosse,rosse[1:])]
for t,k in ((G,'g'),(B,'b')):
    for p in t.split():
        if p.endswith(':'): continue
        a,b=p.split('-'); assert a in C and b in C,p; S.append([a,b,k])
citta={k:{'n':c['n'],'x':c['c'][0]-38,'y':c['c'][1]-50,'a':c['area']} for k,c in C.items()}
verdi='lisbona barcellona parigi amsterdam plymouth edimburgo stoccolma mosca varsavia amburgo monaco vienna sarajevo istanbul roma'.split()
gialle='siviglia marsiglia bruxelles londra dublino oslo pietroburgo minsk odessa berlino zurigo budapest bucarest atene milano'.split()
viola='madrid bordeaux calais liverpool copenaghen helsinki riga kiev francoforte praga belgrado sofia venezia palermo'.split()
RIS={**{c:'V' for c in verdi},**{c:'G' for c in gialle},**{c:'P' for c in viola}}
assert set(RIS)==set(C) and len(C)==44, set(C)^set(RIS)
PERS={
'zack':['Zack Clifford','Ex commissario di polizia','DC','Allarme','Gioca 1 carta Agente (gialla) per muovere 2 Agenti, ciascuno in una Città collegata.'],
'sofia':['Sofia Ioannidis','Archeologa','DC','Studiare il passato','Prendi l\'ultima carta Risorse scartata.'],
'naira':['Naira Nandez','Zoologa','DC','Corrispondenza','Dai 1 carta Risorse al compagno di squadra, o prendine 1 da lui.'],
'zoltan':['Zoltan Kovacs','Prestigiatore','DC','Gioco di prestigio','Scambia quante carte vuoi della tua mano con quelle in Pianificazione, anche degli avversari.'],
'eva':['Eva Nilsson','Giornalista','D','Informatori','Gioca 1 carta Supporto (viola) per indagare in 2 Città collegate.'],
'dimitriy':['Dimitriy Ivanov','Scacchista','C','Gambetto di donna','Elimina 1 Scagnozzo in gioco e pesca 2 carte Risorse.'],
'sherlock':['Sherlock Holmes','Detective privato','D','Deduzione','Scarta 1 carta: i Criminali tolgono 1 segnalino ? da una Città dove non si trovano.'],
'watson':['Dr. Watson','Dottore','D','Ottimo tiratore','Scarta 1 carta Carrozza (verde) per colpire 1 Criminale o 1 Scagnozzo nella tua Città.'],
'mycroft':['Mycroft Holmes','Funzionario governativo','D','Rete di spie','Scarta 1 carta per mettere in gioco 1 Agente in una Città a scelta dell\'Area indicata, se è libera da avversari.'],
'lestrade':['Lestrade','Ispettore di polizia','D','Indagare a caso','Scarta 1 carta per indagare nella Città che indica.'],
'irene':['Irene Adler','Cantante lirica','DC','Doppio gioco','Prendi 1 carta Risorse dalla Pianificazione avversaria.'],
'moriarty':['Moriarty','Professore','C','Depistaggio','Scarta 1 carta Supporto (viola) per muovere 1 Detective in 1 Città collegata.'],
}
TES={'bracciale':['Il braccialetto di Cleopatra',{'V':1,'P':1}],'lingotti':["I lingotti dell'Orient Express",{'V':1,'G':1}],'occhio':["L'Occhio del Tramonto",{'P':1,'G':1}],'spada':['La spada di Napoleone',{'X':3}],'corona':['La corona della Regina',{'V':2}]}
SPEC={ # titolo, descrizione breve, condizione In Fuga
'c50':['Mongolfiera','Scarta 1 carta Risorse e vai nella Città che indica.',1],'c51':['Divisa della polizia','Scambiati di posto con un Agente.',1],'c52':["Fuga nell'Area","Vai in un'altra Città della tua Area.",1],'c53':['Adrenalina','Fai un movimento in più, restando In Fuga.',1],'c54':['Falso allarme','Scegli una Città: Detective e Agenti si avvicinano tutti di 1 Città.',1],'c86':['Fumogeno','Fai l\'Azione Muovere e nasconditi senza Avvistamenti.',1],'c87':["Piano d'emergenza",'Vai nella Città dell\'altro Criminale.',1],
'd45':['Eliminare le false piste','I Criminali tolgono metà dei segnalini ? (quelli falsi).',0],'d46':['Tracce fresche','Un Criminale dichiara una Città collegata alla sua.',0],'d47':['Intuizione','Scegli un\'Area: i Criminali dicono se almeno uno è lì.',0],'d48':['Area presidiata','Un Criminale dice se è nell\'Area di un Detective o Agente, e quale.',0],'d49':['Tracce passate','I Criminali dicono se uno di loro è nella tua Area.',0],'d84':['Agente brillante','Indaga in tutte le Città collegate a un Agente.',0],'d85':['Fiato sul collo','Un Criminale indica il Detective o Agente più vicino a lui.',0],
's33':['Trappola','Una pedina avversaria salta il suo prossimo turno.',0],'s34':['Dirigibile','Scarta 1 carta Risorse e vai nella Città che indica.',1],'s35':['Prototipo di automobile','Fai l\'Azione Muovere e nasconditi: 3 Città, anche cambiando strada.',1],'s36':['Sabotaggio',"Gli avversari nella tua Area non possono uscirne fino al tuo prossimo Turno.",1],'s37':['Falso allarme','Sposta tutte le pedine avversarie in una Città collegata.',0],'s38':['Controspionaggio','Scambia di posto 2 Agenti con 2 Scagnozzi.',0],'s39':['Corruzione','2 Agenti fanno 2 Azioni ciascuno per te.',0],
's26':['Violino','Moriarty toglie metà dei segnalini ? (quelli falsi).',0],'s27':['I ragazzi di Baker Street','Indaga in tutte le Città della tua Area.',0],'s28':['Mrs Hudson',"Moriarty dice se è nell'Area di un Agente, e quale.",0],'s29':['Appartamento al 221B',"Moriarty dice se è nell'Area di uno Scagnozzo, e quale.",0],'s30':['Mary Morstan',"Moriarty dice se è nell'Area di un Detective, e quale.",0],'s31':['Soluzione al 7%','Moriarty mette 7 segnalini ?: uno è sulla sua Città.',0],'s32':['Pantofola','Moriarty nomina 2 Aree: in una c\'è lui.',0]}
def ev(s): 
    d={}
    for r in s.strip().splitlines():
        k,t,x=[q.strip() for q in r.split('|')]; d[k]=[t,x]
    return d
EV=ev('''e55|Il primo sottomarino|Un Criminale a scelta pesca 1 carta.
e56|Uno studio in rosso|Un Detective a scelta pesca 1 carta.
e57|Jack lo Squartatore|Un Criminale prende 1 carta dalla propria Pianificazione.
e58|La Metropolitan Railway|Un Detective prende 1 carta dalla propria Pianificazione.
e59|Bram Stoker pubblica Dracula|I Criminali possono cambiare la Città di un Tesoro.
e60|Vola il dirigibile Zeppelin|Un Criminale e un Detective a scelta pescano 1 carta.
e61|Luce elettrica a Trento|Un Criminale e un Detective a scelta pescano 1 carta.
e62|Trovato il Cullinan|Un Criminale può scambiare 1 carta con la Pianificazione.
e63|Apre l'Esposizione Universale|Un Detective può scambiare 1 carta con la Pianificazione.
e64|La prima mostra di Picasso|I Criminali possono muovere 1 Agente di 1 Città.
e65|Marconi brevetta la radio|I Detective possono muovere 1 Agente di 1 Città.
e66|Spiritismo e medium|I Criminali possono muovere 1 Scagnozzo di 1 Città.
e67|I fratelli Lumière|I Detective possono muovere 1 Scagnozzo di 1 Città.
e68|Muore Vincent van Gogh|I Criminali pescano 1 carta per la Pianificazione.
e69|Nasce la polizia internazionale|I Detective pescano 1 carta per la Pianificazione.
e70|I fratelli Wright in volo|Un Detective può muoversi di 1 Città.
e71|La relatività ristretta|Tutti i Personaggi pescano 1 carta.
e72|Le impronte digitali|Un Detective prende 1 carta dalla Pianificazione dei Criminali.
e73|La corrente alternata|Entra in gioco 1 Agente nella Città della prima carta del mazzo.
e74|Il campionato di calcio|Entra in gioco 1 Scagnozzo nella Città della prima carta del mazzo.
e88|Assassinato Umberto I|Un Criminale prende 1 carta dalla Pianificazione dei Detective.
e89|Forti piogge e inondazioni|In un'Area ci si muove di 1 sola Città.
e90|Orient Express nella neve|In treno ci si muove di 1 sola Città.
e91|Il caso Dreyfus|Ogni squadra pesca 1 carta Azione Speciale.
e92|Il Titanic affonda|Agenti e Scagnozzi entrano in gioco in qualsiasi Area.
e93|Apre il Moulin Rouge|Tutti i Personaggi pescano 1 carta.
s1|Piccole cose|Moriarty pesca 1 carta.
s2|Errore capitale|Moriarty pesca 1 carta per ogni Detective in un'Area in Tensione.
s3|Crimine comune|Moriarty pesca 1 carta per ogni Agente in un'Area in Tensione.
s4|La verità|Moriarty pesca 1 carta per ogni Scagnozzo in un'Area in Tensione.
s5|Cose ovvie|Un Detective a scelta pesca 1 carta.
s6|Luoghi comuni|I Detective fuori dalle Aree in Tensione possono muoversi di 1 Città.
s7|Grandezza|Gli Agenti fuori dalle Aree in Tensione possono muoversi di 1 Città.
s8|Il filo rosso del crimine|Gli Scagnozzi in un'Area in Tensione possono muoversi di 1 Città.
s9|Eccezioni|Un Detective a scelta pesca 1 carta.
s10|Modestia|Moriarty pesca tante carte quante sono le Aree in Tensione.
s11|Cose semplici|I Detective pescano 1 carta per ogni Scagnozzo fuori dalle Aree in Tensione.
s12|Deduzione|Un Detective pesca 1 carta per ogni Agente fuori dalle Aree in Tensione.
s13|La differenza|Nelle Aree in Tensione ci si muove di 1 sola Città.
s14|Silenzio|Gli Agenti possono raggiungere un altro Agente o Detective; Moriarty pesca 1 carta per ognuno.
s15|Distrazione|I Detective possono scambiarsi le carte.
s16|Stagnazione|Si scartano tutte le carte in Pianificazione.
s17|Stanchezza|Si scartano le Carrozze (verdi) in Pianificazione.
s18|Inezie|Tutti gli Agenti entrano in gioco; Moriarty pesca 2 carte per ognuno.
s19|Isolamento|Si scartano le carte Agente (gialle) in Pianificazione.
s20|Indizio|Si scartano le carte Supporto (viola) in Pianificazione.
s21|Ridicolmente semplice|Ogni squadra può prendere in mano le carte della propria Pianificazione.
s22|La distinzione|Ogni squadra scarta 1 carta dalla propria Pianificazione.
s23|Cose insignificanti|Moriarty, se è in un'Area in Tensione, può muoversi di 1 Città.
s24|Violino|Si riempiono entrambe le Pianificazioni.
s25|Investigazione|Tutti i giocatori pescano 1 carta.''')
MESC=['e55','e62','e67','e72','s5','s14','s18','s22','s25']
D=dict(AREE=AREE,CITTA=citta,STRADE=S,RISORSE=RIS,PERS=PERS,TESORI=TES,SPECIALI=SPEC,EVENTI=EV,RIMESCOLA=MESC)
with open(R+'/scripts/dati.gd','w') as f:
    f.write('class_name Dati\nextends RefCounted\n## Dati del gioco. File generato da tools/dati.py: non modificarlo a mano.\n\n')
    for k,v in D.items(): f.write(f'const {k} = {json.dumps(v,ensure_ascii=False)}\n')
with open(R+'/web/js/dati.js','w') as f:
    f.write('// Dati del gioco. File generato da tools/dati.py: non modificarlo a mano.\n')
    for k,v in D.items(): f.write(f'export const {k} = {json.dumps(v,ensure_ascii=False)};\n')
print(len(S),'strade',len(EV),'eventi',len(SPEC),'speciali')
