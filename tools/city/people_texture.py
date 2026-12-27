"""Paints the picture that all people wear. Usage: python people_texture.py <out.png>
Each quarter is a cylinder rolled open, with the front in the middle: face, jacket, trousers, and hands/hair/shoes.
It is mostly light grey, because the game multiplies it with each person's own colours."""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
R = np.random.default_rng(4); W, H = 512, 256; S = 4
def canvas(c): return Image.new('RGB', (W*S, H*S), c)
def finish(im, blur=1.0, noise=5):
    a = np.asarray(im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur)), float)
    return np.clip(a+R.normal(0, noise, (H, W, 1)), 0, 255).astype(np.uint8)
def soft(im, shapes, blur):
    layer = Image.new('RGBA', im.size, (0,0,0,0)); d = ImageDraw.Draw(layer)
    for kind, box, col in shapes: getattr(d, kind)([v*S for v in box], fill=col)
    layer = layer.filter(ImageFilter.GaussianBlur(blur*S)); im.paste(layer, (0,0), layer)
# Face: chin at the bottom (v = 1), crown at the top. The middle 130 pixels are the visible front.
f = canvas((226,220,216)); cx = 256
soft(f, [('ellipse', (cx-150,20,cx-80,260), (120,96,88,120)), ('ellipse', (cx+80,20,cx+150,260), (120,96,88,120)), ('rectangle', (0,222,512,256), (130,104,96,95)),
         ('ellipse', (cx-46,112,cx-10,140), (120,84,76,150)), ('ellipse', (cx+10,112,cx+46,140), (120,84,76,150)), ('ellipse', (cx-52,142,cx-16,180), (214,160,146,55)), ('ellipse', (cx+16,142,cx+52,180), (214,160,146,55)),
         ('ellipse', (cx-12,160,cx+12,172), (110,72,62,190)), ('ellipse', (cx-20,204,cx+20,216), (140,104,94,130))], 5)
d = ImageDraw.Draw(f)
for s in (-1, 1):
    x = cx+s*27; d.ellipse([(x-11)*S, 119*S, (x+11)*S, 132*S], fill=(236,234,230)); d.ellipse([(x-5.5)*S, 119*S, (x+5.5)*S, 131*S], fill=(70,52,40)); d.ellipse([(x-2.5)*S, 122*S, (x+2.5)*S, 128*S], fill=(16,14,14))
    d.arc([(x-13)*S, 116*S, (x+13)*S, 137*S], 195, 345, fill=(52,36,32), width=2*S+2); d.line([(x-14*s)*S, 110*S, (x+2*s)*S, 105*S, (x+15*s)*S, 109*S], fill=(74,56,48), width=5*S)
    d.line([(cx+s*7)*S, 128*S, (cx+s*10)*S, 160*S], fill=(200,184,176), width=2*S)
d.polygon([((cx+a)*S, b*S) for a,b in ((-20,190),(-7,186),(0,188),(7,186),(20,190),(9,199),(0,201),(-9,199))], fill=(190,122,112)); d.line([(cx-20)*S, 190*S, cx*S, 192*S, (cx+20)*S, 190*S], fill=(104,58,54), width=int(1.6*S))
face = finish(f, .8, 4)
# Jacket: zip, pockets, folds.
j = canvas((214,214,212)); d = ImageDraw.Draw(j)
for k in range(60):
    x = R.uniform(0,512); y = R.uniform(0,256); l = R.uniform(20,80); d.line([x*S, y*S, (x+l*.6)*S, (y+l*R.uniform(-.5,.5))*S], fill=tuple([int(R.uniform(168,236))]*3), width=int(R.uniform(3,10)*S))
j = j.filter(ImageFilter.GaussianBlur(5*S)); d = ImageDraw.Draw(j)
d.rectangle([(cx-3)*S, 0, (cx+3)*S, 256*S], fill=(120,120,118)); d.line([cx*S, 0, cx*S, 256*S], fill=(236,236,230), width=S); d.rectangle([0, 238*S, 512*S, 256*S], fill=(158,158,156)); d.rectangle([0, 0, 512*S, 12*S], fill=(176,176,174))
for s in (-1, 1):
    d.line([(cx+s*30)*S, 170*S, (cx+s*62)*S, 214*S], fill=(110,110,108), width=3*S); d.line([(cx+s*128)*S, 0, (cx+s*128)*S, 256*S], fill=(150,150,148), width=2*S); d.polygon([((cx+s*a)*S, b*S) for a,b in ((3,0),(34,0),(10,34))], fill=(186,186,184))
jacket = finish(j, 1, 7)
# Trousers: denim with lighter thighs and seams.
t = canvas((190,192,196)); d = ImageDraw.Draw(t)
for k in range(50): y = R.uniform(0,256); d.line([R.uniform(0,512)*S, y*S, R.uniform(0,512)*S, (y+R.uniform(-14,14))*S], fill=tuple([int(R.uniform(150,214))]*3), width=int(R.uniform(2,7)*S))
t = t.filter(ImageFilter.GaussianBlur(5*S)); soft(t, [('ellipse', (cx-60,10,cx+60,150), (236,236,236,130))], 18); d = ImageDraw.Draw(t)
for x in (128, 384): d.line([x*S, 0, x*S, 256*S], fill=(132,132,136), width=3*S)
trousers = finish(t, .8, 9)
# Hands | hair | shoes, side by side.
m = canvas((222,216,212)); d = ImageDraw.Draw(m); d.rectangle([170*S, 0, 341*S, 256*S], fill=(170,170,170)); d.rectangle([341*S, 0, 512*S, 256*S], fill=(200,200,200))
for k in range(420): x = R.uniform(172,338); d.line([x*S, 0, (x+R.uniform(-9,9))*S, 256*S], fill=tuple([int(R.uniform(96,244))]*3), width=int(R.uniform(1,2.6)*S))
d.rectangle([341*S, 205*S, 512*S, 256*S], fill=(236,236,232)); d.rectangle([341*S, 198*S, 512*S, 205*S], fill=(110,110,110))
misc = finish(m, .7, 5)
Image.fromarray(np.vstack([np.hstack([face, jacket]), np.hstack([trousers, misc])])).save(sys.argv[1])
