"""Step 2a: paints realistic ground and wall surfaces, each with a height map.
From the heights comes a second picture ("_n") that tells the light which way every
little bump faces. Usage: python surfaces.py <folder to write to>"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
R = np.random.default_rng(11); N = 1024
Y, X = np.mgrid[0:N, 0:N].astype(float)
def noise(cells):
    g = np.pad(R.random((cells, cells)), 3, mode='wrap'); size = N*(cells+6)/cells
    im = np.asarray(Image.fromarray((g*65535).astype(np.uint16).astype(np.int32), 'I').convert('F').resize((round(size),)*2, Image.BICUBIC))/65535
    o = round(3*N/cells); return im[o:o+N, o:o+N]
def fractal(start=4, octaves=6, fade=.55):
    a = sum(noise(min(N//2, start*2**k))*fade**k for k in range(octaves)); a -= a.min(); return a/a.max()
def grain(blur=0.0):
    a = R.random((N, N))
    if blur: a = np.fft.ifft2(np.fft.fft2(a)*np.exp(-2*(np.pi*blur)**2*(np.fft.fftfreq(N)[:, None]**2+np.fft.fftfreq(N)[None]**2))).real
    a -= a.mean(); return a/a.std()
def smooth(a, lo, hi): t = np.clip((a-lo)/(hi-lo), 0, 1); return t*t*(3-2*t)
def paint(c): return np.ones((N, N, 1))*np.array(c, float)
def cracks(count, width=3):
    im = Image.new('L', (N, N)); d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y = R.uniform(100, N-100, 2); a = R.uniform(0, 6.28); p = [(x, y)]
        for _ in range(30): a += R.normal(0, .28); x = np.clip(x+np.cos(a)*13, 3, N-4); y = np.clip(y+np.sin(a)*13, 3, N-4); p.append((x, y))
        d.line(p, fill=255, width=width)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(1)), float)/255
def save(name, color, height, bump, size=N):
    """height: 0 low to 1 high. bump: how strongly it catches the light."""
    dark = np.asarray(Image.fromarray((np.clip(height, 0, 1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9)), float)/255
    color = color*np.clip(1-(dark-height)*.9, .45, 1.1)[..., None]      # Low spots catch dirt and shade.
    dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*bump; dy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))*bump
    l = np.sqrt(dx*dx+dy*dy+1); n = np.dstack([-dx/l*.5+.5, -dy/l*.5+.5, np.clip(height, 0, 1)])
    for a, end in ((color/255, ''), (n, '_n')): Image.fromarray((np.clip(a, 0, 1)*255).astype(np.uint8)).resize((size, size), Image.LANCZOS).save(f'{OUT}/{name}{end}.png')
def blocks(local_x, local_y, w, h, ids, gap, wobble=2.0, corner=3.0):
    """How far inside its block every pixel is: 1 = on the block, 0 = in the joint."""
    e = np.minimum(np.minimum(local_x, w-local_x), np.minimum(local_y, h-local_y))+(noise(128)-.5)*wobble*2
    r = R.random((997, 5))[ids.astype(int) % 997]; return smooth(e, gap*.5, gap*.5+corner), r
def rows(w, h, shift=.5):
    r = np.floor(Y/h); x = X+(r % 2)*w*shift; c = np.floor(x/w) % round(N/w); return x % w, Y % h, r*131+c*17
def masonry(name, base, vary, mortar, w, h, gap, bump=5, shift=.5, stain=.35, rough=.12):
    lx, ly, ids = rows(w, h, shift); on, r = blocks(lx, ly, w, h, ids, gap); f = fractal(6); g = grain(1.2)*.5+grain(.5)*.5
    col = paint(base)*(1+(r[..., :1]-.5)*vary*1.1)+(r[..., 1:2]-.5)*vary*np.array((34, 12, -14)); col *= (1+g[..., None]*.07)
    col = np.where((r[..., 4:] > .93), col*.62, col); pits = smooth(grain(1.6), 1.7, 2.6); col *= 1-.4*pits[..., None]
    m = paint(mortar)*(1+g[..., None]*.12); col = m*(1-on[..., None])+col*on[..., None]
    col *= (1-stain/2+stain*f)[..., None]; salt = smooth(fractal(5), .68, .95)[..., None]*.22; col = col*(1-salt)+paint((190, 184, 172))*salt
    height = on*(.62+(r[..., 1]-.5)*.28)+.1+g*.03*rough/.12-pits*.12+(f-.5)*.08; save(name, col, height, bump)
# ---- walls: 1024 pixels = 2.4 metres
masonry('w_red', (132, 66, 48), .5, (150, 140, 126), N/10, N/32, 6)
masonry('w_yellow', (172, 142, 98), .35, (146, 138, 124), N/10, N/32, 6)
masonry('w_dark', (78, 62, 58), .5, (70, 66, 62), N/10, N/32, 6)
f, g = fractal(3), grain(1)*.5+grain(3)*.5; run = np.asarray(Image.fromarray((noise(200)[:1]*255).astype(np.uint8)).resize((N, N)), float)/255*fractal(4)
holes = smooth(grain(2.2), 2.2, 3); seam = np.minimum(np.minimum(X % (N/2), N/2-X % (N/2)), np.minimum(Y, N-Y)); line = 1-smooth(seam, 2, 6)
save('w_concrete', paint((150, 146, 138))*(.72+.4*f+g*.03-run*.22-holes*.35-line*.4)[..., None], .6+(f-.5)*.2+g*.035-holes*.35-line*.5, 5)
masonry('w_stone', (186, 172, 146), .2, (120, 112, 98), N/2, N/4, 5, 5, .5, .4)
rib = (X % (N/16))/(N/16); shape = smooth(rib, .05, .16)*(1-smooth(rib, .55, .66)); f = fractal(4)
rust = smooth(fractal(6), .72, .95)[..., None]; save('w_metal', (paint((120, 126, 128))*(.8+.25*f+grain(1)*.02)[..., None]*(1-rust*.6)+paint((112, 62, 34))*rust*.6), shape*.7+.15, 9)
# ---- ground
def tarmac(name, base, stones):
    f = fractal(3); a = grain(.75); b = grain(2); s = smooth(a, .5, 1.8); c = cracks(3)*.5; patch = smooth(fractal(3, 3), .60, .63)
    col = paint(base)*(.68+.3*f+.1*grain(.6))[..., None]; col = col*(1-s[..., None]*.26)+paint(stones)*(.8+.3*(R.random((N, N))[..., None]))*s[..., None]*.26
    col *= (1-.7*c-.07*patch)[..., None]; save(name, col, .5+a*.045+b*.03+(f-.5)*.2-c*.3+patch*.03, 1.5)
tarmac('asphalt', (74, 73, 74), (132, 129, 124)); tarmac('cycle', (122, 50, 40), (162, 92, 74)); tarmac('deck', (104, 103, 101), (140, 138, 132))
def paving(name, base, vary, joint, count, bump=5):
    w = N/count; lx, ly, ids = rows(w, w); on, r = blocks(lx, ly, w, w, ids, 3.5, 1.4, 4); f = fractal(4); g = grain(1)*.6+grain(2.4)*.4
    tilt = (r[..., 0]-.5)*(lx/w-.5)+(r[..., 1]-.5)*(ly/w-.5); gum = smooth(grain(5), 3.0, 3.3)
    col = paint(base)*(1+(r[..., 2:3]-.5)*vary+g[..., None]*.075); col = paint(joint)*(1-on[..., None])+col*on[..., None]; moss = (smooth(fractal(7), .5, .9)*(1-on))[..., None]
    col = col*(1-moss*.6)+paint((60, 74, 36))*moss*.6; col *= (.66+.5*f-.35*gum)[..., None]; save(name, col, on*(.6+(r[..., 3]-.5)*.12+tilt*.3)+.12+g*.028, bump)
paving('tiles', (138, 134, 127), .2, (88, 83, 74), 8); paving('kerb', (150, 148, 142), .12, (92, 90, 84), 3)
def herringbone(name, base, vary, joint, units=24):
    u = N/units; i, j = np.floor(X/u), np.floor(Y/u); m = (i-j) % 4; flat = m < 2
    left = np.where(m == 1, i-1, i); top = np.where(m == 2, j-1, j); lx, ly = X-left*u, Y-top*u
    w, h = np.where(flat, 2*u, u), np.where(flat, u, 2*u); ids = (left % units)*37+(top % units)*131+flat*7
    on, r = blocks(lx, ly, w, h, ids, 2.5, 2.0, 6); f = fractal(4); g = grain(1)*.6+grain(2.2)*.4
    tilt = (r[..., 0]-.5)*(lx/w-.5)+(r[..., 1]-.5)*(ly/h-.5)
    col = paint(base)*(1+(r[..., 2:3]-.5)*vary+g[..., None]*.08)+(r[..., 1:2]-.5)*np.array((24, 8, -8)); col = paint(joint)*(1-on[..., None])+col*on[..., None]
    save(name, col*(.66+.5*f)[..., None], on*(.58+(r[..., 3]-.5)*.22+tilt*.36)+.12+g*.03, 6)
herringbone('clinker', (120, 86, 70), .5, (74, 66, 56)); herringbone('brick', (112, 72, 60), .42, (70, 62, 54))
b = grain(1.3)*.5+grain(2.6)*.5; f = fractal(8); save('grass', paint((58, 72, 34))*(.55+.7*f+b*.16)[..., None]+paint((34, 22, 4))*(noise(9)*.7)[..., None], .5+b*.14+(f-.5)*.2, 6)
s = grain(1.3); f = fractal(5); save('path', paint((128, 116, 96))*(.6+.5*f+s*.1)[..., None], .5+s*.1+(f-.5)*.2, 2.6)
masonry('quay', (104, 96, 88), .4, (56, 54, 48), N/4, N/8, 9, 7, .5, .6)
f = fractal(4); s = grain(1.4); save('roof_flat', paint((96, 94, 90))*(.6+.55*f+s*.07)[..., None], .5+s*.09, 4, 512)
# Roof tiles: round pans in rows. Every row throws a small shadow on the row below it.
ry = (Y % 64)/64; rx = (X/N*20) % 1; pan = np.sin(rx*np.pi)**.6; r = R.random((16, 20, 1))[(Y//64).astype(int), (X/N*20).astype(int)]; f = fractal(5); s = grain(1.2)
lip = smooth(ry, .8, .93)*(1-smooth(ry, .97, 1.)); gap = 1-smooth(ry, 0, .13)
save('roof_tiles', paint((122, 62, 42))*(.86+.24*r)*((.62+.42*f+s*.05)*(.62+.42*pan)*(1+.22*lip)*(1-.62*gap))[..., None], np.clip(pan*.45+ry*.45, 0, 1), 6, 1024)
b = fractal(6, 5); save('bumps', np.dstack([b, b, b])*255, b*0+.5, 0, 512)
# A manhole cover: an iron disc with a ring and a pattern of little blocks.
far = np.hypot(X-N/2+.5, Y-N/2+.5)/(N/2); inside = 1-smooth(far, .97, .985); u, v = X/N*22, Y/N*22; odd = (np.floor(u)+np.floor(v)) % 2
bar = np.where(odd > 0, np.abs(u % 1-.5) < .2, np.abs(v % 1-.5) < .2)*(np.where(odd > 0, np.abs(v % 1-.5), np.abs(u % 1-.5)) < .42)*(far < .74)
iron = np.asarray(Image.fromarray((np.maximum.reduce([bar*1., (far > .8)*(far < .87)*1., (far > .915)*1.])*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), float)/255
f = fractal(4); rust = smooth(fractal(5), .55, .9)[..., None]; save('cover', (paint((64, 62, 60))*(1-rust*.5)+paint((92, 58, 38))*rust*.5)*(.6+.5*f+.25*iron)[..., None], iron*.7+.15+f*.05, 9, 512)
im = Image.open(f'{OUT}/cover.png'); im.putalpha(Image.fromarray((inside*255).astype(np.uint8)).resize(im.size, Image.LANCZOS)); im.save(f'{OUT}/cover.png')
print('surfaces done')
