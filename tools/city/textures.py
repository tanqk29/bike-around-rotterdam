"""Step 2: paints the textures, small and a bit grimy like an early-2000s console game.
Usage: python textures.py <folder to write to>"""
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
R = np.random.default_rng(7)
def noise(n, cells):
    """Smooth random blotches that repeat without a seam. 0..1"""
    g = R.random((cells, cells)); g = np.pad(g, 2, mode='wrap'); im = Image.fromarray((g*255).astype(np.uint8)).resize((int(n*(cells+4)/cells),)*2, Image.BICUBIC)
    o = int(2*n/cells); return np.asarray(im, float)[o:o+n, o:o+n]/255
def fractal(n, start=4, octaves=5):
    return sum(noise(n, min(n, start*2**k))/2**k for k in range(octaves))/sum(1/2**k for k in range(octaves))
def finish(a, dirt=.25, grain=6, blur=.5):
    n = a.shape[0]; a = a*(1-dirt/2+dirt*fractal(n))[..., None] + R.normal(0, grain, (n, n, 1)); im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    big = Image.new('RGB', (n*2, n*2)); [big.paste(im, (x*n-n//2, y*n-n//2)) for x in range(3) for y in range(3)]
    return big.filter(ImageFilter.GaussianBlur(blur)).crop((n//2, n//2, n//2+n, n//2+n))
def bricks(n, base, bw=11, bh=4, vary=26, mortar=(150,142,132)):
    a = np.zeros((n, n, 3)); a[:] = mortar; rows = n//bh
    for r in range(rows):
        off = (r % 2)*bw//2; cols = round(n/bw)
        for c in range(cols+1):
            x0 = int(c*n/cols)+off; col = np.array(base)+R.normal(0, vary*.5)+R.normal(0, vary*.07, 3)
            for x in range(x0, x0+int(n/cols)-1): a[r*bh:r*bh+bh-1, x % n] = col
    return a

# ------------------------------------------------------------ front walls: 4 windows wide, 4 floors high
C = 128; N = 512
def glass(dr, a, box, k, curtain=True, sky=(120,138,146), deep=(34,40,46)):
    x0, y0, x1, y1 = box; h = y1-y0
    for y in range(y0, y1):
        t = (y-y0)/max(1, h); col = np.array(sky)*(1-t)*.75+np.array(deep)*(.35+t*.65); a[y, x0:x1] = col
    for s in range(3):                                    # Slanted reflection.
        o = R.integers(-10, x1-x0)
        for y in range(y0, y1):
            x = x0+o+(y1-y)//3
            if x0 <= x < x1-3: a[y, x:x+3+s] += 16
    if curtain:
        m = R.random()
        if m < .45: w = int((x1-x0)*R.uniform(.12, .3)); c = R.choice([(168,160,146),(150,120,96),(120,126,130)]); a[y0:y1, x0:x0+w] = np.array(c)*.8; a[y0:y1, x1-w:x1] = np.array(c)*.8
        elif m < .65: hh = int(h*R.uniform(.25, .75)); a[y0:y0+hh, x0:x1] = np.array((172,166,150))*.85; a[y0:y0+hh:4, x0:x1] *= .9
        elif m < .75: a[y0:y1, x0:x1] = a[y0:y1, x0:x1]*.5+np.array((214,170,96))*.5
def rect(a, x0, y0, x1, y1, c): a[max(0,y0):y1, max(0,x0):x1] = c
def shade(a, x0, y0, x1, y1, f): a[max(0,y0):y1, max(0,x0):x1] *= f
def streaks(a, x0, x1, y0, length, f=.8):
    for x in range(x0, x1):
        l = int(length*R.random()**1.5); k = np.linspace(f, 1, max(l, 1))[:, None]; e = min(N, y0+l); a[y0:e, x] *= k[:e-y0]
def window(a, bx, by, w, h, frame, bars=(1,1), sill=(150,146,138), arch=False, y=None, t=4):
    x0 = bx*C+(C-w)//2; y0 = by*C+(y if y is not None else 22); x1, y1 = x0+w, y0+h
    shade(a, x0-3, y0-4, x1+3, y0, .7); rect(a, x0-1, y0-1, x1+1, y1+1, np.array(frame)*.55); rect(a, x0, y0, x1, y1, frame); glass(None, a, (x0+t, y0+t, x1-t, y1-t), 0)
    for i in range(1, bars[0]+1): xx = x0+w*i//(bars[0]+1); rect(a, xx-1, y0, xx+2, y1, frame)
    if bars[1]: rect(a, x0, y0+h*3//10, x1, y0+h*3//10+3, frame)
    shade(a, x0+t, y0+t, x1-t, y0+t+5, .6)
    if sill: rect(a, x0-4, y1, x1+4, y1+5, sill); shade(a, x0-4, y1+5, x1+4, y1+8, .6); streaks(a, x0-3, x1+3, min(N-1,y1+8), 24)
def facade(style):
    white = (206,202,190)
    if style == 0:
        w = bricks(N, (124,70,54)); up = w.copy()
        for b in range(4):
            for f in range(4):
                rect(up, b*C+30, f*C+10, b*C+98, f*C+22, (166,150,130)); shade(up, b*C+30, f*C+20, b*C+98, f*C+22, .7); window(up, b, f, 62, 84, white, (0,1) if f % 2 else (1,1))
    elif style == 1:
        w = bricks(N, (158,136,100), vary=18); up = w.copy()
        for f in range(4):
            rect(up, 0, f*C+C-12, N, f*C+C-4, (160,156,146)); shade(up, 0, f*C+C-4, N, f*C+C, .72)
            for b in range(4): window(up, b, f, 100, 62, white if b % 2 else (120,130,126), (2,0), y=26)
    elif style == 2:
        w = np.zeros((N,N,3)); w[:] = (158,158,150)
        for i in range(0, N, C): w[:, i:i+2] = 104; w[i:i+2] = 110
        up = w.copy()
        for f in range(4):
            for b in range(4):
                if b % 2 == 0: window(up, b, f, 104, 60, (92,98,102), (2,0), y=20)
                else:
                    rect(up, b*C+6, f*C+14, b*C+122, f*C+112, (52,54,54)); window(up, b, f, 96, 80, (190,188,178), (1,0), None, y=20)
                    rect(up, b*C+4, f*C+72, b*C+124, f*C+112, [(150,160,158),(142,92,70),(108,124,132),(162,158,146)][f]); shade(up, b*C+4, f*C+70, b*C+124, f*C+73, 1.25)
                    for x in range(b*C+4, b*C+124, 12): up[f*C+74:f*C+112, x] *= .8
    elif style == 3:
        w = np.zeros((N,N,3)); w[:] = (70,82,88); up = w.copy()
        for f in range(4):
            for b in range(8):
                glass(None, up, (b*64, f*C, b*64+64, f*C+104), 0, False, (128,152,160), (52,70,80)); up[f*C:f*C+104, b*64:b*64+64] *= R.uniform(.72, 1.12)
                rect(up, b*64, f*C, b*64+3, f*C+C, (58,64,68)); 
            rect(up, 0, f*C+104, N, f*C+C, (60,74,80)); rect(up, 0, f*C+102, N, f*C+105, (112,120,122))
    elif style == 4:
        w = np.zeros((N,N,3)); w[:] = (178,172,158)
        for y in range(0, N, 32):
            w[y:y+1] *= .74
            for x in range((y//32 % 2)*32, N, 64): w[y:y+32, x:x+1] *= .8; w[y:y+32, x:x+64] *= R.uniform(.94, 1.04)
        up = w.copy()
        for f in range(4):
            for b in range(4): window(up, b, f, 72, 96, (72,74,76), (1,0), (140,136,126), y=16)
    elif style == 5:
        w = bricks(N, (108,66,50), vary=30); up = w.copy()
        for f in range(4):
            rect(up, 0, f*C+C-8, N, f*C+C-3, (138,120,100))
            for b in range(4):
                rect(up, b*C+22, f*C+12, b*C+106, f*C+24, (140,96,74)); window(up, b, f, 76, 82, (60,74,66) if b != 2 else (150,144,130), (2,1), y=24)
    elif style == 6:
        w = bricks(N, (74,64,60), vary=14, mortar=(56,52,50)); up = w.copy()
        for f in range(4):
            for b in range(4): window(up, b, f, 84 if (b+f) % 2 else 58, 98, (40,42,44), (1 if (b+f) % 2 else 0, 0), None, y=14)
    else:
        w = np.zeros((N,N,3)); w[:] = (140,146,146)
        for x in range(0, N, 8): w[:, x:x+3] *= .78; w[:, x+5:x+6] *= 1.12
        up = w.copy()
        for f in range(4):
            rect(up, 0, f*C+C-6, N, f*C+C, (96,102,104))
            for b in range(4): window(up, b, f, 108, 66, (70,76,80), (3,0), None, y=30)
    # Street level: four rows to choose from. 0 shops, 1 front doors, 2 garages, 3 offices.
    gr = w.copy(); awn = [(134,46,40),(44,82,70),(170,130,50),(60,70,96)]
    for b in range(4):
        rect(gr, b*C+4, 6, b*C+124, 24, awn[b]); shade(gr, b*C+4, 22, b*C+124, 27, .5)
        for x in range(b*C+14, b*C+114, 7):
            if R.random() < .75: rect(gr, x, 11, x+5, 19, (214,204,170))
        rect(gr, b*C+6, 28, b*C+122, 122, (64,58,52)); glass(None, gr, (b*C+10, 32, b*C+84, 112), 0, False, (110,124,126), (40,36,34))
        for k in range(9): xx = b*C+12+int(R.integers(0, 62)); hh = int(R.integers(8, 34)); rect(gr, xx, 112-hh, xx+int(R.integers(5, 12)), 112, R.integers(50, 190, 3))
        rect(gr, b*C+88, 32, b*C+118, 124, (82,66,52)); glass(None, gr, (b*C+92, 38, b*C+114, 104), 0, False); rect(gr, b*C+110, 76, b*C+113, 84, (200,180,110))
        o = C
        if b % 2 == 0:
            rect(gr, b*C+40, o+14, b*C+90, o+126, white); rect(gr, b*C+45, o+34, b*C+85, o+126, [(46,74,60),(0,0,0),(96,40,36)][b]); glass(None, gr, (b*C+45, o+18, b*C+85, o+32), 0, False)
            for q in ((49,40),(67,40),(49,82),(67,82)): shade(gr, b*C+q[0], o+q[1], b*C+q[0]+14, o+q[1]+34, .78)
            rect(gr, b*C+78, o+78, b*C+82, o+82, (212,184,96)); rect(gr, b*C+34, o+122, b*C+96, o+128, (150,146,138)); rect(gr, b*C+98, o+58, b*C+106, o+66, (220,220,214))
        else: window(gr, b, 1, 78, 78, white, (1,1), y=26)
        o = C*2; rect(gr, b*C+8, o+18, b*C+120, o+126, (96,98,94))
        for y in range(o+20, o+124, 7): rect(gr, b*C+10, y, b*C+118, y+5, [(126,130,126),(110,120,130),(136,124,104),(120,122,118)][b])
        if b in (1,3):                                    # Graffiti tag.
            im = Image.new('L', (100, 60)); dd = ImageDraw.Draw(im); p = [(10+i*10, 30+int(R.integers(-20, 20))) for i in range(9)]; dd.line(p, fill=255, width=5, joint='curve'); m = np.asarray(im.filter(ImageFilter.GaussianBlur(.8)), float)[..., None]/255
            z = gr[o+50:o+110, b*C+14:b*C+114]; z[:] = z*(1-m*.8)+np.array([(60,90,150),(0,0,0),(160,60,70),(196,170,60)][b])*m*.8
        o = C*3; rect(gr, b*C, o+6, b*C+C, o+18, (92,92,90)); glass(None, gr, (b*C+5, o+20, b*C+C-3, o+118), 0, False, (120,140,146), (44,52,56)); rect(gr, b*C, o+18, b*C+5, o+C, (74,76,78)); rect(gr, b*C+62, o+18, b*C+65, o+120, (74,76,78)); rect(gr, b*C, o+118, b*C+C, o+C, (110,108,102))
    for r in range(4):                                    # Dirt splashed up from the pavement.
        k = np.linspace(1, .68, 34)[:, None, None]; gr[r*C+C-34:r*C+C] *= k
    return up, gr, w
for s in range(8):
    for k, a in enumerate(facade(s)): finish(a, .34, 5, .55).save(f'{OUT}/facade_{s*3+k:02d}.png')

# ------------------------------------------------------------ ground, 512 pixels = 4 metres
def save(name, a, dirt=.3, grain=6, blur=.5): finish(a, dirt, grain, blur).save(f'{OUT}/{name}.png')
def flat(c): a = np.zeros((N,N,3)); a[:] = c; return a
def cracks(a, count, f=.72):
    im = Image.new('L', (N, N)); dd = ImageDraw.Draw(im)
    for _ in range(count):
        x, y = R.integers(40, N-40, 2); p = [(x, y)]; ang = R.uniform(0, 6.28)
        for _ in range(12): ang += R.normal(0, .5); x = np.clip(x+math.cos(ang)*14, 2, N-3); y = np.clip(y+math.sin(ang)*14, 2, N-3); p.append((x, y))
        dd.line(p, fill=255, width=2)
    m = np.asarray(im.filter(ImageFilter.GaussianBlur(.6)), float)[..., None]/255; return a*(1-m*(1-f))
def speck(a, amount): return a+R.normal(0, amount, (N, N, 1))
save('asphalt', cracks(speck(flat((92,93,92)), 13), 5), .34)
save('cycle', cracks(speck(flat((140,66,54)), 13), 4), .3)
t = flat((146,147,138))
for y in range(0, N, 64):
    for x in range(0, N, 64):
        xx = (x+(y//64 % 2)*32); f = R.uniform(.88, 1.07)
        for q in (xx, xx-N): t[y:y+64, max(0,q):max(0,q+64)] *= f
        t[y:y+64, xx % N:xx % N+2] *= .62
    t[y:y+2] *= .62
save('tiles', cracks(t, 2), .32); save('deck', cracks(speck(flat((128,130,126)), 9), 2), .28)
save('brick', bricks(N, (122,84,68), 26, 13, 17, (84,78,68)), .36)
c = np.zeros((N,N,3)); c[:] = (92,84,74)                  # Herringbone clinkers.
for i in range(-40, 40):
    for k in range(-2, 40):
        for hv in (0, 1):
            col = np.array((134,102,84))+R.normal(0, 13)+R.normal(0, 5, 3); u = 16; x, y = (i*u*4//2+k*u, k*u-i*u*2//1) if False else ((k+i*4)*u, k*u)
            if hv == 0: x0, y0, x1, y1 = x, y, x+u*2, y+u
            else: x0, y0, x1, y1 = x+u*2, y, x+u*3, y+u*2
            for ox in (0, N, -N):
                for oy in (0, N, -N):
                    X0, X1, Y0, Y1 = x0+ox+1, x1+ox-1, y0+oy+1, y1+oy-1
                    if X1 > 0 and Y1 > 0 and X0 < N and Y0 < N: c[max(0,Y0):Y1, max(0,X0):X1] = col
save('clinker', c, .36)
g = flat((84,96,58)); g *= (.72+.56*fractal(N, 16, 5))[..., None]; g[..., 0] *= (.85+.35*noise(N, 6)); save('grass', speck(g, 12), .4)
save('path', speck(flat((150,140,118)), 12), .35); save('kerb', speck(flat((166,165,156)), 7), .3); save('concrete', cracks(speck(flat((150,150,142)), 6), 3), .4)
q = bricks(N, (104,96,86), 60, 26, 24, (62,60,54)); q *= np.linspace(1.05, .55, N)[:, None, None]; save('quay', q, .45)
rf = speck(flat((112,111,106)), 14); rf[:, ::128] *= .8; save('roof_flat', rf, .45)
rt = flat((132,72,52))
for y in range(0, N, 22):
    rt[y:y+4] *= .62
    for x in range(0, N, 18): rt[y:y+22, x:x+3] *= .8; rt[y:y+22, x:x+18] *= R.uniform(.84, 1.1)
save('roof_tiles', rt, .4)
save('water', flat((62,82,80))*(.8+.4*fractal(N, 5, 5))[..., None], .3, 3, 1.2)

# ------------------------------------------------------------ leaves, sky and letters
L = 256; rgba = Image.new('RGBA', (L, L)); dd = ImageDraw.Draw(rgba)
for k in range(1500):
    r = R.random()**.6*112; an = R.uniform(0, 6.283); x, y = 128+r*math.cos(an), 128+r*math.sin(an)*.92; s = R.uniform(4, 9); lum = .62+.5*(1-(y/L))+R.normal(0, .12)
    col = np.clip(np.array((104,112,56))*lum, 0, 255).astype(int); an2 = R.uniform(0, 6.283); dx, dy = math.cos(an2)*s, math.sin(an2)*s
    dd.polygon([(x-dx, y-dy), (x+dy*.45, y-dx*.45), (x+dx, y+dy), (x-dy*.45, y+dx*.45)], fill=(*col, 255))
arr = np.asarray(rgba).copy(); m = arr[..., 3] < 128; arr[m, :3] = (84,92,48); Image.fromarray(arr).save(f'{OUT}/leaves.png')
W, H = 2048, 512; f = np.zeros((H, W))
for o in range(6):
    cx, cy = 6*2**o, 3*2**o; gg = R.random((cy+1, cx)); gg = np.concatenate([gg, gg[:, :2]], 1); im = Image.fromarray((gg*255).astype(np.uint8)).resize((int(W*(cx+2)/cx), H), Image.BICUBIC); f += np.asarray(im, float)[:, :W]/255/2**o
f /= f.max(); v = np.linspace(0, 1, H)[:, None]; cl = np.clip((f-.52)*3.4, 0, 1)*np.clip(1.25-v*.9, 0, 1)
top, low = np.array((112,132,142)), np.array((206,196,170)); base = top*(1-v[..., None]**1.3)+low*v[..., None]**1.3; lit = np.array((222,214,196)); dark = np.array((146,146,144)); cc = lit*(1-f[..., None]**2)+dark*f[..., None]**2
Image.fromarray(np.clip(base*(1-cl[..., None]*.8)+cc*cl[..., None]*.8+R.normal(0, 2, (H, W, 1)), 0, 255).astype(np.uint8)).save(f'{OUT}/sky.png')
import matplotlib; ttf = os.path.join(matplotlib.get_data_path(), 'fonts/ttf/DejaVuSansMono-Bold.ttf')
fnt = ImageFont.truetype(ttf, 14); chars = [chr(c) for c in range(32, 127)]+list('€éèëêïöüáàóíçñÉËÖÜ·×–—‘’“”…°→←↑↓✓')
cw, ch = 10, 21; cols = 16; rows = math.ceil(len(chars)/cols); sheet = Image.new('L', (cols*cw, rows*ch)); dd = ImageDraw.Draw(sheet); dd.fontmode = '1'
lines = [f'info face="Pixel" size=16 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0', f'common lineHeight={ch} base=17 scaleW={cols*cw} scaleH={rows*ch} pages=1 packed=0', 'page id=0 file="pixel_font.png"', f'chars count={len(chars)}']
for i, c in enumerate(chars):
    x, y = i % cols*cw, i//cols*ch; dd.text((x, y+3), c, font=fnt, fill=255); lines.append(f'char id={ord(c)} x={x} y={y} width={cw} height={ch} xoffset=0 yoffset=0 xadvance=9 page=0 chnl=15')
al = np.asarray(sheet); Image.fromarray(np.dstack([np.full_like(al, 255)]*3+[al])).save(f'{OUT}/pixel_font.png'); open(f'{OUT}/pixel_font.fnt', 'w').write('\n'.join(lines))
print('ok', len(os.listdir(OUT)))
