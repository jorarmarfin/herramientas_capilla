import sys
from PIL import Image, ImageDraw, ImageFilter
# Uso: cd assets/images && python3 ../../scripts/make_icons.py  (luego: dart run flutter_launcher_icons)
A=''
mark=Image.open(A+'logo_mark.png').convert('RGBA')
mark=mark.crop(mark.getbbox())
import numpy as np
arr=np.array(mark).astype(float); r,g,b,a=[arr[...,i] for i in range(4)]
H,W=a.shape
gold=(r>b+40)&(a>20)
def taper(x,f):
    ys=np.where(gold[:,x])[0]
    if not len(ys): return
    y0,y1=ys.min(),ys.max()
    lim=y0+(y1-y0)*f  # borde inferior sube -> punta afilada
    for y in range(y0,H):
        cut=gold[y,x] or arr[y,x,:3].max()<170 or a[y,x]<200  # oro o franja oscura
        if cut: arr[y,x,3]=a[y,x]*np.clip(lim-y+0.5,0,1)
L1,L2=170,190
for x in range(W):
    if x<L1: taper(x,np.sqrt(x/L1))
    elif x>W-1-L2: taper(x,np.sqrt((W-1-x)/L2))
mark=Image.fromarray(arr.astype('uint8'),'RGBA')
TOP=(24,88,138); BOT=(8,40,74)
def grad(n):
    g=Image.new('RGBA',(n,n))
    d=ImageDraw.Draw(g)
    for y in range(n):
        t=y/(n-1); d.line([(0,y),(n,y)],fill=tuple(int(TOP[i]+(BOT[i]-TOP[i])*t) for i in range(3))+(255,))
    return g
def place(canvas, frac, dy=0):
    n=canvas.width; s=frac*n/max(mark.size)
    m=mark.resize((round(mark.width*s),round(mark.height*s)),Image.LANCZOS)
    canvas.alpha_composite(m,((n-m.width)//2,(n-m.height)//2+dy))
    return canvas
N=1024
# icon_full: fondo completo, marca al 72% (iOS/legacy Android recortan esquinas)
place(grad(N),0.72).convert('RGB').save('icon_full.png')
# foreground adaptativo: transparente, marca dentro de zona segura (66/108 ~ 61%)
place(Image.new('RGBA',(N,N),(0,0,0,0)),0.58).save('icon_foreground.png')
# logo: cuadro redondeado con margen transparente, sin borde blanco
S=4; big=N*S; m=round(N*0.04)*S; r=round(N*0.2)*S
mask=Image.new('L',(big,big),0); ImageDraw.Draw(mask).rounded_rectangle([m,m,big-m-1,big-m-1],r,fill=255)
mask=mask.resize((N,N),Image.LANCZOS)
logo=place(grad(N),0.66); logo.putalpha(mask); logo.save('logo.png')
