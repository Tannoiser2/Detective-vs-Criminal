#!/usr/bin/env python3
"""Ritaglia le immagini di Rain & Fog e Darkness of Dracula dalle scansioni e dai regolamenti italiani.
Uso: python3 tools/ritagli2.py <cartella con le immagini estratte: dra-*.jpg, ref-*.jpg, rb-*.png, rr-*.png, dd-5.png>"""
import sys,os,glob,numpy as np,cv2
from PIL import Image,ImageDraw,ImageFilter
X=sys.argv[1]; R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); O=os.path.join(R,'assets/img')
def pg(n): return Image.open(f'{X}/{n}.jpg').convert('RGB')
def png(n): return Image.open(f'{X}/{n}.png')
def arrot(im,r):
    m=Image.new('L',(im.width*4,im.height*4),0); ImageDraw.Draw(m).rounded_rectangle((0,0,m.width-1,m.height-1),r*4,fill=255)
    im=im.convert('RGBA'); im.putalpha(m.resize(im.size,Image.LANCZOS)); return im
def salva(im,n,q=88): im.save(os.path.join(O,n),quality=q)
def griglia(pag,nomi,passo,colonne=525,pulisci=False):
    im=pg(pag); g=np.array(im.convert('L')).astype(int)
    for i,n in enumerate(nomi):
        if not n: continue
        c,r=i%4,i//4; x0=int(c*colonne); yy=int(r*passo)
        zx=g[yy+150:yy+650]; zy=g[:,x0+80:x0+440]
        def bianco(a,b,asse):
            s=[(((zx[:,k] if asse=='x' else zy[k])>246).mean(),-abs(k-(a+b)/2),k) for k in range(max(0,a),max(1,b))]
            m=max(s); return m[2] if m[0]>.35 else (a+b)//2
        l=bianco(x0-26,x0+30,'x') if c else 0; rr=bianco(x0+colonne-34,x0+colonne+34,'x')
        t=bianco(yy-44,yy+20,'y') if r else 0; b=bianco(int(yy+passo)-44,int(yy+passo)+34,'y')
        for _ in range(40):
            if (g[t+60:b-60,rr]>240).mean()>.25: rr-=1
            if (g[b,l+60:rr-60]>240).mean()>.25: b-=1
            if (g[t+60:b-60,l]>240).mean()>.25: l+=1
            if (g[t,l+60:rr-60]>240).mean()>.25: t+=1
        z=im.crop((l+3,t+3,rr-3,b-3)).resize((400,612),Image.LANCZOS)
        if pulisci:   # carta Risorse: via il nome inglese, lo scrive il gioco in italiano
            z=z.filter(ImageFilter.GaussianBlur(.8)); a=np.array(z); fascia=a[577:590,60:340].mean(axis=(0,1)); rum=np.random.default_rng(1).normal(0,2.2,(94,384,1))
            a[486:580,8:392]=np.clip(fascia+rum,0,255); z=Image.fromarray(a).crop((0,0,400,600)).resize((400,562),Image.LANCZOS)
        salva(arrot(z,20),f'carte/{n}.webp')
griglia('dra-000',[f'x{i}' for i in range(45,61)],793)
griglia('dra-001',[f'v{i}' for i in range(76,60,-1)],793)
griglia('dra-002',['v77','v78','v79','v80','v81','v82','v83','v84','v85','retro_giorno','retro_xd','retro_xc','retro_v','retro_dr'],793)
griglia('dra-003',['dr_verde'],793,pulisci=True); griglia('dra-004',['dr_rosso'],793,pulisci=True); griglia('dra-005',['dr_viola'],793,pulisci=True)
n=pg('dra-005').crop((0,2382,512,3165)).resize((400,612),Image.LANCZOS); salva(arrot(n,20),'carte/retro_notte.webp')
f=pg('ref-007').crop((0,2594,780,3112)).rotate(-90,expand=True).resize((400,612),Image.LANCZOS); salva(arrot(f,20),'carte/ferita.webp')
# ---------------------------------------------------------------- ritratti dalle schede
def gira(n): return pg(n).rotate(-90,expand=True)
for p,l in {'dra-008':[('quincey',(1130,330,1710,1130)),('holmwood',(2080,310,2660,1110))],'dra-010':[('harker',(1130,270,1710,1070)),('mina',(2110,240,2690,1040))],
            'dra-012':[('seward',(1150,260,1730,1060)),('helsing',(2170,300,2750,1100))],'dra-014':[('dracula',(1150,240,1730,1040))]}.items():
    im=gira(p)
    for n,b in l:
        z=im.crop(b).filter(ImageFilter.GaussianBlur(1.0)).resize((400,552),Image.LANCZOS)
        a=np.array(z).astype(float); a=255*(a/255)**.86   # la scansione è un po' scura
        salva(Image.fromarray(a.clip(0,255).astype(np.uint8)),f'pers/{n}.webp')
# ---------------------------------------------------------------- pedine: figura del regolamento su sagoma colorata
def figura(a): im=png(a).convert('RGB'); im.putalpha(png(a[:3]+'%03d'%(int(a[3:])+1)).convert('L').resize(im.size)); return im.crop(im.getbbox())
def pedina(a,colore,nome,largo=240,alto=None,bordo=17):
    f=figura(a); k=largo/f.width if not alto else alto/f.height; f=f.resize((int(f.width*k),int(f.height*k)),Image.LANCZOS)
    if alto and f.height>alto: f=f.crop((0,0,f.width,alto))
    W=Image.new('RGBA',(f.width+2*bordo+4,f.height+bordo+4),(0,0,0,0)); al=Image.new('L',W.size,0); al.paste(f.split()[3],(bordo+2,bordo+2))
    m=cv2.dilate((np.array(al)>90).astype(np.uint8)*255,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(bordo*2+1,)*2)); m=cv2.GaussianBlur(m,(0,0),1.2)
    b=Image.new('RGBA',W.size,colore+(255,)); b.putalpha(Image.fromarray(m)); W.alpha_composite(b); W.alpha_composite(f,(bordo+2,bordo+2)); salva(W,f'tes/{nome}.webp',92)
for a,c,n in [('rb-041',(176,140,66),'ped_seward'),('rb-044',(140,140,146),'ped_holmwood'),('rb-047',(160,84,56),'ped_quincey'),('rb-050',(96,110,176),'ped_helsing'),('rb-053',(72,140,90),'ped_harker'),
              ('rb-056',(206,30,40),'ped_dracula'),('rb-085',(132,92,170),'ped_mina'),('rb-059',(238,184,54),'ped_brigante'),('rb-065',(236,54,96),'ped_servo'),('rr-026',(246,196,56),'ped_agente_e'),('rr-020',(186,86,206),'ped_scagnozzo_e')]:
    pedina(a,c,n,alto=310)
pedina('rr-017',(206,150,166),'regina',alto=300)
for a,n in [('rb-059','brigante'),('rb-065','servo')]:
    f=figura(a); f=f.resize((400,int(400*f.height/f.width)),Image.LANCZOS); b=Image.new('RGBA',(400,552),(40,14,20,255)); b.alpha_composite(f.crop((0,0,400,min(552,f.height))),(0,max(0,552-f.height))); salva(b.convert('RGB'),f'pers/{n}.webp')
# ---------------------------------------------------------------- segnalini
def tondo(im,l=160):
    im=im.convert('RGB'); k=min(im.size); im=im.crop(((im.width-k)//2,(im.height-k)//2,(im.width+k)//2,(im.height+k)//2)).resize((l,l),Image.LANCZOS)
    m=Image.new('L',(l*4,l*4),0); ImageDraw.Draw(m).ellipse((4,4,l*4-5,l*4-5),fill=255); im.putalpha(m.resize((l,l),Image.LANCZOS)); return im
for a,n in [('rb-008','r_acqua'),('rb-010','r_croce'),('rb-012','r_specchio'),('rb-014','r_aglio'),('rb-016','r_paletto'),('rb-018','r_ostia')]:
    salva(arrot(png(a).convert('RGB').resize((160,200),Image.LANCZOS),18),f'tes/{n}.webp',92)
for a,n in [('rb-037','t_croce'),('rb-038','t_ostia'),('rb-039','oscurita'),('rb-089','notte'),('rb-090','giorno'),('rr-056','guardia'),('rr-064','infuga'),('rr-065','nascosto')]: salva(tondo(png(a)),f'tes/{n}.webp',92)
salva(arrot(png('rb-073').convert('RGB').resize((160,160),Image.LANCZOS),26),'tes/morso.webp',92)
c=png('rb-078').convert('RGB'); c=c.crop((int(c.width*.08),0,int(c.width*.92),c.height)); salva(arrot(c.resize((220,int(220*c.height/c.width)),Image.LANCZOS),12),'tes/croce_sangue.webp',92)
f=figura('rb-087'); salva(f.resize((300,int(300*f.height/f.width)),Image.LANCZOS),'tes/castello_dracula.webp',92)
def scontorno(im,largo,chiaro):   # la sagoma fustellata è più chiara del cartone nero
    a=np.array(im.convert('RGB')); s=cv2.GaussianBlur((a.max(axis=2)>chiaro).astype(np.uint8)*255,(0,0),3); s=(s>127).astype(np.uint8)
    n,lab,st,_=cv2.connectedComponentsWithStats(s); k=1+np.argmax(st[1:,4]); cs,_=cv2.findContours((lab==k).astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE)
    al=np.zeros(s.shape,np.uint8); cv2.drawContours(al,cs,-1,255,-1); al=cv2.GaussianBlur(cv2.erode(al,np.ones((5,5),np.uint8)),(0,0),1.5)
    o=im.convert('RGBA'); o.putalpha(Image.fromarray(al)); o=o.crop(o.getbbox()); return o.resize((largo,int(largo*o.height/o.width)),Image.LANCZOS)
p=gira('dra-010'); salva(scontorno(p.crop((980,1570,1400,1925)),220,90),'tes/ospedale.webp',92)
for n,a,plus in [('tana_tiro','rb-093',1),('tana_dracula','rb-095',1),('tana_servi','rb-100',1)]:
    f=figura(a).resize((260,int(260*figura(a).height/figura(a).width)),Image.LANCZOS); salva(f,f'tes/{n}.webp',92)
p=gira('ref-007')
for n,b in [('i0',(1010,1035,1400,1365)),('i1',(1630,1035,2020,1365)),('i2',(2230,1035,2620,1365))]: salva(arrot(p.crop(b).filter(ImageFilter.GaussianBlur(.8)).resize((240,203),Image.LANCZOS),30),f'tes/{n}.webp',92)
for a,n,l in [('rr-037','blocco',(240,138)),('rr-054','treno',(260,157)),('rr-058','castello',(240,180))]: salva(arrot(png(a).convert('RGB').resize(l,Image.LANCZOS),26),f'tes/{n}.webp',92)
for a,n in [('rr-001','num_att'),('rr-003','num_off')]: salva(arrot(png(a).convert('RGB').resize((180,200),Image.LANCZOS),34),f'tes/{n}.webp',92)
for i,n in enumerate(['corona','lingotti','bracciale']):
    z=pg(f'ref-00{i}'); z=z.crop((6,0,1638,2100)); salva(z.resize((560,int(560*z.height/z.width)),Image.LANCZOS),f'colpo_{n}.webp',86)
# dado Dracula: i tre simboli stampati a pagina 9
d=png('de-5').convert('RGB')   # pdftoppm -r 400 -f 5 -l 5 -x 2866 -y 972 -W 206 -H 760 del regolamento
for n,y in (('minaccia',7),('artiglio',281),('morso',555)): salva(arrot(d.crop((4,y,199,y+195)).resize((160,160),Image.LANCZOS),22),f'tes/dado_d{n}.webp',92)
