#!/usr/bin/env python3
"""Ritaglia dalle scansioni italiane e dal modulo TTS le immagini del gioco (assets/img).
Uso: python3 tools/ritagli.py <cartella scansioni estratte> <cartella Images del modulo TTS>"""
import sys,os,glob,numpy as np,cv2
from PIL import Image,ImageDraw,ImageFilter
HI,TT=sys.argv[1],sys.argv[2]
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); O=os.path.join(R,'assets/img')
for d in ['carte','pers','tes']: os.makedirs(os.path.join(O,d),exist_ok=True)
def hi(n): return Image.open(f'{HI}/{n}.jpg').convert('RGB')
def tt(k): return Image.open([p for p in glob.glob(TT+'/*') if k in p][0])
def arrot(im,r):
    m=Image.new('L',(im.width*4,im.height*4),0); ImageDraw.Draw(m).rounded_rectangle((0,0,m.width-1,m.height-1),r*4,fill=255)
    im=im.convert('RGBA'); im.putalpha(m.resize(im.size,Image.LANCZOS)); return im
def salva(im,n,q=88): im.save(os.path.join(O,n),quality=q)
# ---------------------------------------------------------------- carte (griglie di 4 colonne)
def griglia(pag,nomi,y0=0,passo=None):
    im=hi(pag); g=np.array(im.convert('L')).astype(int)
    for i,n in enumerate(nomi):
        if not n: continue
        c,r=i%4,i//4
        x0=c*529; yy=y0+r*passo
        # bordi: fra una carta e l'altra si vede una riga di carta bianca pura (255)
        zx=g[max(0,int(yy)+150):int(yy)+650]; zy=g[:,x0+80:x0+440]
        def bianco(a,b,asse):
            s=[(((zx[:,k] if asse=='x' else zy[k])>246).mean(),-abs(k-(a+b)/2),k) for k in range(max(0,a),max(1,b))]
            m=max(s)
            return m[2] if m[0]>.35 else (a+b)//2
        l=bianco(x0-26,x0+26,'x') if c else 0
        rr=bianco(x0+529-40,x0+529+30,'x')
        t=bianco(int(yy)-44,int(yy)+14,'y') if r else 0
        b=bianco(int(yy+passo)-40,int(yy+passo)+34,'y')
        # via le strisce bianche rimaste
        for _ in range(40):
            if (g[t+60:b-60,rr]>240).mean()>.25: rr-=1
            if (g[b,l+60:rr-60]>240).mean()>.25: b-=1
            if (g[t+60:b-60,l]>240).mean()>.25: l+=1
            if (g[t,l+60:rr-60]>240).mean()>.25: t+=1
        z=im.crop((l+3,t+3,rr-3,b-3)).resize((400,612),Image.LANCZOS)
        salva(arrot(z,20),f'carte/{n}.webp')
griglia('base-000',[None]*9+['c54','c53','c52','c51','c50','c87','c86'],0,802)
griglia('base-001',['d85','d84','d49','d48','d47','d46','d45','e93','e92','e91','e90','e89','e88','e74','e73','e72'],0,802)
griglia('base-002',['e71','e70','e69','e68','e67','e66','e65','e64','e63','e62','e61','e60','e59','e58','e57','e56'],0,802)
griglia('base-003',['e55'],0,785)
griglia('sher-000',['s39','s38','s37','s36','s35','s34','s33',None,'s32','s31','s30','s26','s29','s28','s27'],0,795)
griglia('sher-001',['s25','s24','s23','s22','s21','s20','s19','s18','s17','s16','s15','s14','s13','s12','s11','s10'],0,793)
griglia('sher-002',['s9','s8','s7','s6','s5','s4','s3','s2','s1','retro_es','retro_ds','retro_cs'],0,793)
for k,n in [('002364527828151C61','retro_r'),('002364533898264F5D','retro_e'),('002364534812800469','retro_d'),('00236458035234C551','retro_c')]:
    salva(arrot(tt(k).convert('RGB').resize((400,612),Image.LANCZOS),20),f'carte/{n}.webp')
# carte Risorse: disegno del modulo senza il nome inglese (il nome lo scrive il gioco in italiano)
sh=tt('00236452783372DE13').convert('RGB')
for i,n in [(0,'verde'),(15,'giallo'),(30,'viola')]:
    c,r=i%10,i//10; w,h=744.1,1040
    z=sh.crop((int(c*w)+4,int(r*h)+4,int((c+1)*w)-4,int((r+1)*h)-4))
    d=ImageDraw.Draw(z); pezzo=z.crop((120,985,z.width-30,1005)).resize((z.width-40,205),Image.BILINEAR); z.paste(pezzo,(20,822))
    salva(arrot(z.resize((400,562),Image.LANCZOS),18),f'carte/{n}.webp')
# ---------------------------------------------------------------- personaggi (figura intera)
for k,n in [('0015119108686608E3','sofia'),('0015119110895216278D','zack'),('001511911116930F0C','zoltan'),('00236452677064A239','naira'),('0023645267234891A0','agente'),('00236452682368FF47','scagnozzo')]:
    im=tt(k).convert('RGB'); salva(im.resize((400,int(400*im.height/im.width)),Image.LANCZOS),f'pers/{n}.webp')
def ruota(pag): return hi(pag).rotate(-90,expand=True)
sc={'sher-003':[('moriarty',(1203,38,1456,384)),('sherlock',(1203,392,1456,738)),('lestrade',(1203,746,1456,1092))],
    'sher-007':[('mycroft',(1180,40,1465,384)),('irene',(1210,402,1462,746)),('watson',(1219,766,1472,1096))],
    'sher-009':[('dimitriy',(1195,112,1462,458)),('eva',(1198,488,1462,834))]}
for pag,l in sc.items():
    H=2600; W={'sher-009':1700}.get(pag,2000)
    im=hi(pag).crop((0,0,W,H)).rotate(-90,expand=True); k=im.width/1500
    for n,b in l:
        z=im.crop([int(v*k) for v in b]).filter(ImageFilter.GaussianBlur(0.9)); salva(z.resize((400,int(400*z.height/z.width)),Image.LANCZOS),f'pers/{n}.webp')
    if pag=='sher-003':
        for n,b,ed in [('bomba',(466,952,634,1112),0),('distintivo',(204,936,362,1112),0)]:
            z=im.crop([int(v*k) for v in b]).resize((220,int(220*(b[3]-b[1])/(b[2]-b[0]))),Image.LANCZOS); salva(z,f'tes/{n}.webp')
def sagoma(z,soglia=46,largo=300,base=False):
    """toglie il fondo nero della fustella partendo dai bordi"""
    a=np.array(z.convert('RGB')); g=a.max(axis=2); m=np.zeros((g.shape[0]+2,g.shape[1]+2),np.uint8)
    s=cv2.GaussianBlur((g>soglia).astype(np.uint8)*255,(0,0),2); s=(s>127).astype(np.uint8)
    s=cv2.morphologyEx(s,cv2.MORPH_OPEN,np.ones((9,9),np.uint8))
    n,lab,st,_=cv2.connectedComponentsWithStats(s); k=1+np.argmax(st[1:,4]); c=(lab==k).astype(np.uint8)
    if base:  # le pedine sono aperte in basso: si chiude la sagoma fino alla base
        ys,xs=np.where(c); yb=ys.max(); f=xs[ys>yb-30]; c[yb-6:yb+1,f.min():f.max()+1]=1
    cs,_=cv2.findContours(c,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE); al=np.zeros_like(c); cv2.drawContours(al,cs,-1,255,-1)
    al=cv2.erode(al,np.ones((5,5),np.uint8)); al=cv2.GaussianBlur(al,(0,0),1.5)
    o=Image.fromarray(a).convert('RGBA'); o.putalpha(Image.fromarray(al)); o=o.crop(o.getbbox())
    return o.resize((largo,int(largo*o.height/o.width)),Image.LANCZOS)
# tesori e lucchetto (pagina misc-009 girata)
pg=hi('misc-009').rotate(90,expand=True)
pg.resize((1240,877)).save('/tmp/pg9.jpg'); pg.save('/tmp/pg9_full.png')
hi('sher-005').crop((0,0,2000,2600)).rotate(-90,expand=True).save('/tmp/s5.png')
hi('sher-012').save('/tmp/s12.png'); hi('sher-004').save('/tmp/s4.png')
import json
if os.path.exists(R+'/tools/tesori.json'):
    for n,(src,b,rot,lar,so) in json.load(open(R+'/tools/tesori.json')).items():
        salva(sagoma(Image.open('/tmp/'+src).crop(b).rotate(rot,expand=True),so,lar,n.startswith('ped_')),f'tes/{n}.webp',92)
# segnalini del modulo
def tondo(im,l):
    im=im.convert('RGB').resize((l,l),Image.LANCZOS); m=Image.new('L',(l*4,l*4),0); ImageDraw.Draw(m).ellipse((4,4,l*4-5,l*4-5),fill=255); im.putalpha(m.resize((l,l),Image.LANCZOS)); return im
salva(tondo(tt('00151190537160C4039'),160),'tes/q_rosso.webp'); salva(tondo(tt('0015119053768609DAF'),160),'tes/q_giallo.webp'); salva(tondo(tt('002364534728500FAC'),160),'tes/stella.webp')
dd=tt('00151190528787015F').convert('RGB')
for n,(c,r) in {'colpito':(0,1),'minaccia':(1,1),'mancato':(2,1)}.items(): salva(arrot(dd.crop((c*100+4,r*100+5,c*100+96,r*100+97)).resize((160,160),Image.LANCZOS),22),f'tes/dado_{n}.webp')
# pannello pericolo e manette dal tabellone
tb=tt('0015119047175852906D').convert('RGB')
salva(tb.crop((2012,352,2324,674)),'tes/anello.webp',92)
X0,Y0,X1,Y1=1990,160,2348,392
man=tb.crop((X0,Y0,X1,Y1)).resize(((X1-X0)*2,(Y1-Y0)*2),Image.LANCZOS)
salva(man,'tes/mani.webp',92)
for n,k in [('m1','00236452811873CAAD'),('m2','0023645281243160AB'),('m3','00236452813391117E'),('m4','00236452814065CD9C'),('m5','002364528152005B80')]:
    z=tt(k).convert('RGBA'); z=z.crop(z.getbbox()); print(n,z.size); z=z.resize((z.width//2,z.height//2),Image.LANCZOS); salva(z,f'tes/{n}.webp',92)
cp=hi('misc-012'); cp.resize((620,877)).save('/tmp/cop.jpg')
bg=tt('00236452867368644F').convert('RGB'); salva(bg.resize((1280,800)),'legno.webp',80)

for n in ['moriarty','sherlock','lestrade','mycroft','irene','watson','dimitriy','eva']:
    z=Image.open(os.path.join(O,f'pers/{n}.webp')).convert('RGB'); w,h=z.size; m=Image.new('L',(w*2,h*2),0); d=ImageDraw.Draw(m)
    d.ellipse((6,6,w*2-6,w*2-6),fill=255); d.rectangle((6,w,w*2-6,h*2-6),fill=255); z.putalpha(m.resize((w,h),Image.LANCZOS)); salva(z.resize((240,int(240*h/w)),Image.LANCZOS),f'tes/ped_{n}.webp')
cv=cp.crop((0,240,2480,3062)); salva(cv.resize((700,int(700*cv.height/cv.width)),Image.LANCZOS),'copertina.webp')
tit=cp.crop((690,1410,1905,1890)); salva(tit.resize((760,300),Image.LANCZOS),'titolo.webp',92)
ic=cp.crop((1150,320,2050,1220)).resize((256,256),Image.LANCZOS); ic.save(os.path.join(O,'icona.png'))
s5=Image.open('/tmp/s5.png'); k=s5.width/1500
for n,b in {'p_piede1':(1168,30,1450,430),'p_piede2':(1204,430,1450,838),'p_palla':(1196,856,1450,1104)}.items(): salva(s5.crop([int(v*k) for v in b]).resize((200,int(200*(b[3]-b[1])/(b[2]-b[0]))),Image.LANCZOS),f'tes/{n}.webp')
s12=Image.open('/tmp/s12.png'); salva(s12.crop((170,0,1480,990)).resize((440,332),Image.LANCZOS),'tes/anello_sh.webp')
salva(Image.open('/tmp/s4.png').crop((1606,783,1970,1146)).resize((200,200),Image.LANCZOS),'tes/esplosione.webp')

for n in ['avviso','distintivo','p_palla','esplosione','bomba']:
    z=Image.open(os.path.join(O,f'tes/{n}.webp')).convert('RGB'); l=min(z.size); z=z.crop(((z.width-l)//2,(z.height-l)//2,(z.width+l)//2,(z.height+l)//2))
    if n=='avviso': z=z.crop((8,12,l-4,l))
    salva(tondo(z,160),f'tes/{n}.webp')
# manette già composte: m0 vuota, m1 catena, m2 + polso sinistro, m3 + polso destro; con 5 tesori anche i polsi oscurati
man=Image.open(os.path.join(O,'tes/mani.webp')).convert('RGBA')
pz=[Image.open(os.path.join(O,f'tes/m{i}.webp')).convert('RGBA') for i in range(1,6)]
def scuro(im): a=im.split()[3]; g=im.convert('L').point(lambda v:int(v*.62)).convert('RGBA'); g.putalpha(a); return g
def componi(n,sx,dx,cat=True):
    b=man.copy()
    for i,p in enumerate(pz):
        st=cat if i==2 else (sx if i<2 else dx)
        if not st: continue
        q=scuro(p) if st=='d' else p
        w=143; q=q.resize((w,int(q.height*w/q.width)),Image.LANCZOS)
        b.alpha_composite(q,(max(0,-10+143*i),380-q.height))
    salva(b.convert('RGB').resize((540,350),Image.LANCZOS),f'tes/{n}.webp')
for n,a in {'mn0':(0,0,0),'mn1':(0,0,1),'mn2':(1,0,1),'mn3':(1,1,1),'mn2d':('d',0,1),'mn3d':('d','d',1),'mn4d':(1,'d',1)}.items(): componi(n,*a)
for i in range(1,6): os.remove(os.path.join(O,f'tes/m{i}.webp'))
os.remove(os.path.join(O,'tes/mani.webp'))
