"""Rimpicciolisce per i telefoni le immagini delle espansioni Rain & Fog e Darkness of Dracula."""
import glob,os
from PIL import Image
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','')
def c(src,dst,maxh):
    im=Image.open(src)
    if im.height>maxh: im=im.resize((round(im.width*maxh/im.height),maxh),Image.LANCZOS)
    im.save(dst,'WEBP',quality=82)
P=R+'web/img/p/';C=R+'web/img/c/'
for n in 'dracula helsing harker mina seward holmwood quincey'.split(): Image.open(R+f'assets/img/pers/{n}.webp').crop((0,10,400,410)).resize((160,160),Image.LANCZOS).save(P+n+'.webp','WEBP',quality=85)
t=[os.path.basename(x)[:-5] for x in glob.glob(R+'assets/img/tes/*.webp')]
for n in t:
    if n.startswith(('ped_','r_','tana_','t_','i0','i1','i2')) or n in 'blocco regina treno castello castello_dracula ospedale num_att num_off bracciale morso notte giorno'.split():
        c(R+f'assets/img/tes/{n}.webp',P+n+'.webp',150)
for x in glob.glob(R+'assets/img/carte/*.webp'):
    n=os.path.basename(x)[:-5]
    if n[0] in 'xv' and n[1:].isdigit() or n.startswith('dr_') or n=='ferita': c(x,C+n+'.webp',428)
