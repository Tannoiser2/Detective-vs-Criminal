#!/usr/bin/env python3
"""Prepara la mappa del tabellone: ritaglio e nomi delle città in italiano (i nomi originali sono in inglese).
Uso: python3 tools/mappa_it.py tabellone.png  -> assets/img/mappa.webp + anteprima"""
import sys, json, cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont
import os
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
# id: (nome, x, y della città, x, y, larghezza, altezza del nome da sostituire)
im=Image.open(sys.argv[1]).convert('RGB')
C=json.load(open(os.path.join(R,'tools','citta.json')))
a=np.array(im)
masc=np.zeros(a.shape[:2],np.uint8)
for k,c in C.items():
    x,y,w,h=c['l']
    z=a[y:y+h,x:x+w].astype(int)
    chiaro=(z.min(axis=2)>165)&((z.max(axis=2)-z.min(axis=2))<60)
    m=(chiaro*255).astype(np.uint8)
    m=cv2.dilate(m,np.ones((9,9),np.uint8))
    masc[y:y+h,x:x+w]|=m
b=cv2.inpaint(cv2.cvtColor(a,cv2.COLOR_RGB2BGR),masc,5,cv2.INPAINT_TELEA)
out=Image.fromarray(cv2.cvtColor(b,cv2.COLOR_BGR2RGB))
f=ImageFont.truetype(os.path.join(R,'assets/font/JosefinSans.ttf'),24); f.set_variation_by_axes([700])
d=ImageDraw.Draw(out)
for k,c in C.items():
    x,y,w,h=c['l']; t=c['n'].upper(); tw=d.textlength(t,font=f)
    al=c.get('a','c'); px={'c':x+w/2-tw/2,'s':x+6,'d':x+w-6-tw}[al]
    d.text((px,y+h/2-11),t,font=f,fill='white',stroke_width=4,stroke_fill=(28,26,30))
out=out.crop((38,50,1968,1522))
out.save(os.path.join(R,'assets/img/mappa.webp'),quality=90)
out.save('/tmp/mappa.png'); print(out.size)
