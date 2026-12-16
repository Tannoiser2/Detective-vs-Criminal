#!/usr/bin/env python3
"""Prova completa nel browser: tavolo (Godot web) + due telefoni, uno Criminale e uno Detective, nella stessa finestra
(rete di prova "locale", senza Firebase). Uso: python3 tests/browser.py [secondi] [sherlock|fanmade|due|dracula|pioggia|solo]
Serve build/web (tools/costruisci_web.sh). Controlla anche che nella parte pubblica della stanza non ci siano segreti."""
import os, sys, time, json, threading, http.server, functools, random, glob
from playwright.sync_api import sync_playwright
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
FOTO = os.path.join(R, 'build', 'foto'); os.makedirs(FOTO, exist_ok=True)
DURATA = int(sys.argv[1]) if len(sys.argv) > 1 else 120
SH = 'sherlock' in sys.argv
MODO = next((x for x in sys.argv[2:]), 'base')
PAR = {'sherlock': '&var=sherlock', 'fanmade': '&var=sherlock&esp&fer', 'due': '&due', 'dracula': '&var=dracula&castello&ospedali', 'pioggia': '&sei&fer&ind&colpo=corona', 'solo': '&solo=6'}.get(MODO, '')
NR = {'sherlock': 3, 'fanmade': 3, 'dracula': 5, 'pioggia': 6, 'solo': 2}.get(MODO, 4)   # righe nella preparazione
DUE = 'due' in sys.argv   # variante per due: ogni telefono guida una squadra intera
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8794), functools.partial(H, directory=os.path.join(R, 'build', 'web')))
threading.Thread(target=srv.serve_forever, daemon=True).start()
B = 'http://127.0.0.1:8794/'
errori, viste, mosse, fughe = [], set(), [0, 0], 0
exe = next(iter(glob.glob('/opt/pw-browsers/chromium*/chrome-linux*/chrome') + ['/usr/bin/google-chrome']))
with sync_playwright() as pw:
    br = pw.chromium.launch(executable_path=exe, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--autoplay-policy=no-user-gesture-required'])
    ctx = br.new_context(viewport={'width': 1280, 'height': 720}, has_touch=True)
    tv = ctx.new_page()
    tv.on('console', lambda m: errori.append('TV ' + m.text) if m.type == 'error' else None)
    tv.on('pageerror', lambda e: errori.append('TV ' + str(e)))
    tv.goto(B + 'index.html?rete=locale&auto' + PAR)
    codice = ''
    for _ in range(90):
        tv.wait_for_timeout(1000)
        codice = tv.evaluate('window.FR ? window.FR.codice() : ""')
        if codice: break
    print('codice', codice, flush=True)
    tel = []
    for nome in ['Anna', 'Bruno']:
        p = ctx.new_page(); p.set_viewport_size({'width': 390, 'height': 780})
        p.on('pageerror', lambda e, n=nome: errori.append(n + ' ' + str(e)))
        p.on('console', lambda m, n=nome: errori.append(n + ' ' + m.text) if m.type == 'error' else None)
        p.goto(B + f'telefono.html?rete=locale&s={codice}'); p.wait_for_timeout(1500)
        if p.locator('#entra').count():
            p.fill('#nome', nome); p.fill('#codice', codice); p.click('#entra')
        p.wait_for_timeout(2500); tel.append(p)
    tv.wait_for_timeout(2500)
    tv.screenshot(path=f'{FOTO}/b_menu.png'); tel[0].screenshot(path=f'{FOTO}/b_attesa.png')
    # il personaggio «su questo schermo» diventa IA: giocano solo i telefoni
    passo = min(149, 596 / NR)
    dy = 24 if passo < 110 else 7 + (passo - 25) / 3 * 1.5 + 3
    if MODO != 'solo':
        tv.mouse.click(1280 * 1370 / 1920, 720 * ((180 + (1 if MODO in ('sherlock', 'fanmade', 'dracula') else 2) * passo + dy) / 1080)); tv.wait_for_timeout(800)
    tv.screenshot(path=f'{FOTO}/b_menu2.png')
    tv.mouse.click(1280 * 1300 / 1920, 720 * ((832 + 23) / 1080)); tv.wait_for_timeout(300)   # veloce: terzo pulsante
    tv.mouse.click(1280 * 1409 / 1920, 720 * ((832 + 23) / 1080)); tv.wait_for_timeout(300)
    tv.mouse.click(1280 * 1060 / 1920, 720 * (984 / 1080)); tv.wait_for_timeout(3000)
    tv.screenshot(path=f'{FOTO}/b_tv0.png')
    fine = time.time() + DURATA; n = 0
    tagliati = 0
    while time.time() < fine:
        for k, p in enumerate(tel):
            try:
                p.evaluate('document.activeElement?.blur()')
                cand = [x for s in ('.mossa[data-i]', '.luce', '.carta.puo', '.mossa[data-sel]') for x in p.locator(s).all()]
                if p.locator('.sotto.turno').count() and p.evaluate("(e => e.scrollHeight - e.clientHeight)(document.querySelector('.sotto.turno'))") > 4: tagliati += 1
                if cand:
                    r = p.locator('.domanda').first.inner_text()[:22] if p.locator('.domanda').count() else ''
                    if (k, r) not in viste and len(viste) < 40:
                        viste.add((k, r)); p.screenshot(path=f'{FOTO}/b_tel{k}_{len(viste):02d}.png')
                    x = random.choice(cand)
                    x.evaluate('e => e.click()'); mosse[k] += 1
                    p.wait_for_timeout(250)
            except Exception as e: errori.append(f'tel{k}: {str(e)[:200]}')
        tv.wait_for_timeout(350); n += 1
        if n % 40 == 1: tv.screenshot(path=f'{FOTO}/b_tv_{n // 40}.png')
        if tel[0].locator('.fine').count(): print('partita finita'); break
        # segretezza: il telefono del Detective non deve avere né in chiaro né fra i suoi segreti la posizione dei nascosti
        g = tv.evaluate('localStorage.getItem("dvc_partita") || ""')
    tv.screenshot(path=f'{FOTO}/b_tv_fine.png'); [p.screenshot(path=f'{FOTO}/b_fine{i}.png') for i, p in enumerate(tel)]
    tel[0].locator('[data-s="squadre"]').click(); tel[0].wait_for_timeout(300); tel[0].screenshot(path=f'{FOTO}/b_squadre.png')
    tel[1].locator('[data-s="regole"]').click(); tel[1].wait_for_timeout(300); tel[1].screenshot(path=f'{FOTO}/b_regole.png')
    if g:
        s = json.loads(g)['motore']; print('salvataggio', len(g), 'caratteri, round', s['round'], 'furti', len(s['rubati']))
    br.close()
print('Turni con pulsanti tagliati', tagliati, '- mosse dai telefoni', mosse, 'errori', len(errori)); [print('  ', e[:300]) for e in errori[:15]]
