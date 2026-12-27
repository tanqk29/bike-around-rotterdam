"""Step 2b: paints the windows, doors and shops of the fronts, clouds and leaves.
The walls themselves come from surfaces.py.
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
# What every spot is: 0 glass, 0.5 frame, door or sill, 1 bare wall. HIGH says how far it sticks out.
KIND = np.ones((N, N)); HIGH = np.zeros((N, N))
def glass(dr, a, box, k, curtain=True, sky=(120,138,146), deep=(34,40,46)):
    x0, y0, x1, y1 = box; h = y1-y0; KIND[y0:y1, x0:x1] = 0; HIGH[y0:y1, x0:x1] = -.7
    for y in range(y0, y1):
        t = (y-y0)/max(1, h); col = np.array(sky)*(1-t)*.75+np.array(deep)*(.35+t*.65); a[y, x0:x1] = col
    if curtain:
        m = R.random()
        if m < .45: w = int((x1-x0)*R.uniform(.12, .3)); c = R.choice([(168,160,146),(150,120,96),(120,126,130)]); a[y0:y1, x0:x0+w] = np.array(c)*.8; a[y0:y1, x1-w:x1] = np.array(c)*.8
        elif m < .65: hh = int(h*R.uniform(.25, .75)); a[y0:y0+hh, x0:x1] = np.array((172,166,150))*.85; a[y0:y0+hh:4, x0:x1] *= .9
        elif m < .75: a[y0:y1, x0:x1] = a[y0:y1, x0:x1]*.5+np.array((214,170,96))*.5
def rect(a, x0, y0, x1, y1, c, high=.15): b = slice(max(0,y0), y1), slice(max(0,x0), x1); a[b] = c; KIND[b] = .5; HIGH[b] = high
def shade(a, x0, y0, x1, y1, f): a[max(0,y0):y1, max(0,x0):x1] *= f
def streaks(a, x0, x1, y0, length, f=.93):
    for x in range(x0, x1):
        l = int(length*R.random()**1.5); k = np.linspace(f, 1, max(l, 1))[:, None]; e = min(N, y0+l); a[y0:e, x] *= k[:e-y0]
def window(a, bx, by, w, h, frame, bars=(1,1), sill=(150,146,138), arch=False, y=None, t=4):
    x0 = bx*C+(C-w)//2; y0 = by*C+(y if y is not None else 22); x1, y1 = x0+w, y0+h
    shade(a, x0-3, y0-4, x1+3, y0, .7); rect(a, x0-1, y0-1, x1+1, y1+1, np.array(frame)*.55, -.6); rect(a, x0, y0, x1, y1, frame, -.25); glass(None, a, (x0+t, y0+t, x1-t, y1-t), 0)
    for i in range(1, bars[0]+1): xx = x0+w*i//(bars[0]+1); rect(a, xx-1, y0, xx+2, y1, frame, -.25)
    if bars[1]: rect(a, x0, y0+h*3//10, x1, y0+h*3//10+3, frame, -.25)
    shade(a, x0+t, y0+t, x1-t, y0+t+5, .6)
    if sill: rect(a, x0-4, y1, x1+4, y1+5, sill, .8); shade(a, x0-4, y1+5, x1+4, y1+8, .6); streaks(a, x0-3, x1+3, min(N-1,y1+8), 24)
def facade(style):
    KIND[:] = 1; HIGH[:] = 0
    white = (206,200,184)
    if style == 0:
        w = bricks(N, (172,82,58)); up = w.copy()
        for b in range(4):
            for f in range(4):
                rect(up, b*C+30, f*C+10, b*C+98, f*C+22, (166,150,130)); shade(up, b*C+30, f*C+20, b*C+98, f*C+22, .7); window(up, b, f, 62, 84, white, (0,1) if f % 2 else (1,1))
    elif style == 1:
        w = bricks(N, (196,160,108), vary=18); up = w.copy()
        for f in range(4):
            rect(up, 0, f*C+C-12, N, f*C+C-4, (160,156,146)); shade(up, 0, f*C+C-4, N, f*C+C, .72)
            for b in range(4): window(up, b, f, 100, 62, white if b % 2 else (120,130,126), (2,0), y=26)
    elif style == 2:
        w = np.zeros((N,N,3)); w[:] = (150,146,138)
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
        w = np.zeros((N,N,3)); w[:] = (186,172,146)
        for y in range(0, N, 32):
            w[y:y+1] *= .74
            for x in range((y//32 % 2)*32, N, 64): w[y:y+32, x:x+1] *= .8; w[y:y+32, x:x+64] *= R.uniform(.94, 1.04)
        up = w.copy()
        for f in range(4):
            for b in range(4): window(up, b, f, 72, 96, (72,74,76), (1,0), (140,136,126), y=16)
    elif style == 5:
        w = bricks(N, (150,70,50), vary=26); up = w.copy()
        for f in range(4):
            rect(up, 0, f*C+C-8, N, f*C+C-3, (138,120,100))
            for b in range(4):
                rect(up, b*C+22, f*C+12, b*C+106, f*C+24, (140,96,74)); window(up, b, f, 76, 82, (60,74,66) if b != 2 else (150,144,130), (2,1), y=24)
    elif style == 6:
        w = bricks(N, (104,80,78), vary=14, mortar=(56,52,50)); up = w.copy()
        for f in range(4):
            for b in range(4): window(up, b, f, 84 if (b+f) % 2 else 58, 98, (40,42,44), (1 if (b+f) % 2 else 0, 0), None, y=14)
    else:
        w = np.zeros((N,N,3)); w[:] = (120,126,128)
        for x in range(0, N, 8): w[:, x:x+3] *= .78; w[:, x+5:x+6] *= 1.12
        up = w.copy()
        for f in range(4):
            rect(up, 0, f*C+C-6, N, f*C+C, (96,102,104))
            for b in range(4): window(up, b, f, 108, 66, (70,76,80), (3,0), None, y=30)
    # Street level: four rows to choose from. 0 shops, 1 front doors, 2 garages, 3 offices.
    upstairs = KIND.copy(), HIGH.copy(); KIND[:] = 1; HIGH[:] = 0; gr = w.copy(); awn = [(44,26,26),(24,34,32),(40,32,22),(26,28,38)]
    for b in range(4):
        rect(gr, b*C+4, 6, b*C+124, 24, awn[b]); shade(gr, b*C+4, 22, b*C+124, 27, .5)
        rect(gr, b*C+6, 28, b*C+122, 122, (64,58,52)); glass(None, gr, (b*C+10, 32, b*C+84, 112), 0, False, (110,124,126), (40,36,34))
        rect(gr, b*C+88, 32, b*C+118, 124, (82,66,52)); glass(None, gr, (b*C+92, 38, b*C+114, 104), 0, False); rect(gr, b*C+110, 76, b*C+113, 84, (200,180,110))
        o = C
        if b % 2 == 0:
            rect(gr, b*C+40, o+14, b*C+90, o+126, white); rect(gr, b*C+45, o+34, b*C+85, o+126, [(46,74,60),(0,0,0),(96,40,36)][b]); glass(None, gr, (b*C+45, o+18, b*C+85, o+32), 0, False)
            for q in ((49,40),(67,40),(49,82),(67,82)): shade(gr, b*C+q[0], o+q[1], b*C+q[0]+14, o+q[1]+34, .78)
            rect(gr, b*C+78, o+78, b*C+82, o+82, (212,184,96)); rect(gr, b*C+34, o+122, b*C+96, o+128, (150,146,138)); rect(gr, b*C+98, o+58, b*C+106, o+66, (220,220,214))
        else: window(gr, b, 1, 78, 78, white, (1,1), y=26)
        o = C*2; rect(gr, b*C+8, o+18, b*C+120, o+126, (96,98,94))
        for y in range(o+20, o+124, 7): rect(gr, b*C+10, y, b*C+118, y+5, [(126,130,126),(110,120,130),(136,124,104),(120,122,118)][b])
        o = C*3; rect(gr, b*C, o+6, b*C+C, o+18, (92,92,90)); glass(None, gr, (b*C+5, o+20, b*C+C-3, o+118), 0, False, (120,140,146), (44,52,56)); rect(gr, b*C, o+18, b*C+5, o+C, (74,76,78)); rect(gr, b*C+62, o+18, b*C+65, o+120, (74,76,78)); rect(gr, b*C, o+118, b*C+C, o+C, (110,108,102))
    for r in range(4):                                    # Dirt splashed up from the pavement.
        k = np.linspace(1, .88, 34)[:, None, None]; gr[r*C+C-34:r*C+C] *= k
    return (up, *upstairs), (gr, KIND.copy(), HIGH.copy()), (w, KIND*0+1, HIGH*0)
from scipy.ndimage import gaussian_filter
import interiors
def big(a, blur): return gaussian_filter(a.repeat(2, 0).repeat(2, 1).astype(float), blur, mode='wrap')
dirt = [fractal(N*2, 3+k, 6) for k in range(3)]; fine = [R.normal(0, 1, (N*2, N*2, 1)) for _ in range(2)]
for s in range(8):
    for k, (a, kind, high) in enumerate(facade(s)):
        im = np.dstack([big(a[..., c], .9) for c in range(3)]); h = big(high, 1.3); near = gaussian_filter(h, 14, mode='wrap')
        solid = (big(kind, .5) > .25).astype(float)[..., None]
        im *= np.clip(1-(near-h)*.55, .5, 1.08)[..., None]                        # Shade in the corners.
        im *= 1+solid*((dirt[s % 3][..., None]-.5)*.5-.06)+solid*fine[k % 2]*.022  # Weather and age.
        glass_ = big(kind, .4)
        if k == 1: glass_ = np.maximum(glass_, interiors.street(im, s)*.5)                                       # Shop windows, signs and graffiti.
        out = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)); out.putalpha(Image.fromarray((glass_*255).astype(np.uint8))); out.save(f'{OUT}/facade_{s*3+k:02d}.png')
        dx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*2.2; dy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*2.2; l = np.sqrt(dx*dx+dy*dy+1)
        Image.fromarray((np.dstack([-dx/l*.5+.5, -dy/l*.5+.5, np.clip(h*.5+.5, 0, 1)])*255).astype(np.uint8)).resize((N, N), Image.LANCZOS).save(f'{OUT}/facade_{s*3+k:02d}_n.png')

# ------------------------------------------------------------ leaves: a twig of a plane tree. It grows from the bottom to the top.
L = 1024; tuft = Image.new('RGBA', (L*2, L*2)); dd = ImageDraw.Draw(tuft); spots = []
def twig(x, y, an, long, thick, level):
    steps = 8
    for k in range(steps):
        an += R.normal(0, .09); nx, ny = x+math.sin(an)*long/steps, y-math.cos(an)*long/steps; dd.line([(x, y), (nx, ny)], fill=(66, 54, 38, 255), width=max(2, int(thick*(1-k/steps*.6)))); x, y = nx, ny
        if level < 2 and k > 0: twig(x, y, an+(1 if k % 2 else -1)*R.uniform(.55, 1.0), long*R.uniform(.34, .5), thick*.55, level+1)
        if level > 0 and k % 2: spots.append((x, y, an+(1 if k % 4 == 1 else -1)*R.uniform(.5, 1.2)))
    spots.append((x, y, an))
twig(L, L*2-6, 0, L*1.35, 15, 0); R.shuffle(spots); lobes = [(0, .16), (.42, .3), (.5, .72), (.78, .62), (.62, .86), (.98, 1.06), (.6, 1.18), (.56, 1.42), (.32, 1.42), (0, 2.0)]
for k, (x, y, an) in enumerate(spots):
    z = R.uniform(52, 88); wide = R.uniform(.45, 1.0); lum = .62+.5*k/len(spots)+R.normal(0, .08); pick = R.random(); col = np.array((92, 104, 40) if pick < .6 else (138, 124, 44) if pick < .92 else (120, 92, 42))*lum; an += R.normal(0, .5)
    at = lambda u, v: (x+(math.cos(an)*u*wide+math.sin(an)*v)*z, y+(math.sin(an)*u*wide-math.cos(an)*v)*z); right = [at(u, v) for u, v in lobes]; left_ = [at(-u, v) for u, v in lobes[::-1]]
    fill = lambda f: (*np.clip(col*f, 0, 255).astype(int), 255); dd.polygon(right+left_, fill=fill(1)); dd.polygon(right+[at(0, .16)], fill=fill(.86)); dd.line([(x, y), at(0, 1.9)], fill=fill(1.25), width=4)
    for u, v in ((.8, 1.0), (-.8, 1.0), (.4, 1.35), (-.4, 1.35)): dd.line([at(0, .35), at(u, v)], fill=fill(1.18), width=3)
tuft = tuft.resize((L, L), Image.LANCZOS); arr = np.asarray(tuft).copy(); arr[arr[..., 3] < 60, :3] = (96, 92, 38); Image.fromarray(arr).save(f'{OUT}/leaves.png')
# ------------------------------------------------------------ plates: sixteen Dutch number plates, one below the other
from PIL import ImageFont
import matplotlib
face = ImageFont.truetype(os.path.join(matplotlib.get_data_path(), 'fonts/ttf/DejaVuSans-Bold.ttf'), 74); sheet = Image.new('RGB', (512, 16*108), (236, 176, 26)); dd = ImageDraw.Draw(sheet)
for k in range(16):
    let = lambda n: ''.join(R.choice(list('BDFGHJKLNPRSTVXZ'), n)); num = lambda n: ''.join(str(R.integers(0, 10)) for _ in range(n)); word = f'{let(1)}-{num(3)}-{let(2)}' if k % 2 else f'{let(2)}-{num(3)}-{let(1)}'
    y = k*108; dd.rectangle([0, y, 511, y+107], fill=(236, 176, 26), outline=(30, 26, 18), width=5); dd.rectangle([5, y+5, 48, y+102], fill=(24, 58, 150)); dd.text((26, y+84), 'NL', font=face.font_variant(size=22), fill=(240, 240, 240), anchor='mm'); dd.text((280, y+54), word, font=face, fill=(22, 20, 18), anchor='mm')
sheet.resize((512, 1024), Image.LANCZOS).save(f'{OUT}/plates.png')
# ------------------------------------------------------------ clouds
W, H = 2048, 512; f = np.zeros((H, W))
for o in range(6):
    cx, cy = 6*2**o, 3*2**o; gg = R.random((cy+1, cx)); gg = np.concatenate([gg[:, -2:], gg, gg[:, :2]], 1); im = Image.fromarray((gg*255).astype(np.uint8)).resize((round(W*(cx+4)/cx), H), Image.BICUBIC); left = round(2*W/cx); f += np.asarray(im, float)[:, left:left+W]/255/2**o
f /= f.max(); v = np.linspace(0, 1, H)[:, None]; cl = np.clip((f-.52)*3.4, 0, 1)*np.clip(1.25-v*.9, 0, 1)
Image.fromarray(np.clip(np.dstack([cl, 1-f**2, cl*0])*255, 0, 255).astype(np.uint8)).save(f'{OUT}/clouds.png')
interiors.kapsalon(f'{OUT}/kapsalon.png')
print('ok', len(os.listdir(OUT)))
