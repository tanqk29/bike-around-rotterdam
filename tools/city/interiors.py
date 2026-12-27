"""Paints what you see through shop windows, the signs, graffiti, and the kapsalon counter.
Used by textures.py. Everything is drawn four times too big and then made smaller, so it looks soft."""
import os, numpy as np, matplotlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = np.random.default_rng(21); S = 4
FONT = os.path.join(matplotlib.get_data_path(), 'fonts/ttf/DejaVuSans-Bold.ttf'); ROUND = os.path.join(matplotlib.get_data_path(), 'fonts/ttf/DejaVuSans-BoldOblique.ttf')
# Every shop: its sign and its kind of interior.
SHOPS = [('BOEKEN','shelf'),('KAPPER','barber'),('BAKKERIJ','food'),('WASSALON','laundry'),('SNACKBAR','food'),('FIETSEN','bikes'),('BLOEMEN','plants'),('PLATEN','shelf'),
         ('KOFFIE','cafe'),('SLAGER','food'),('SUSHI','cafe'),('OPTIEK','cases'),('AVONDWINKEL','shelf'),('KLEDING','clothes'),('TEXTIEL','clothes'),('LUNCHROOM','cafe'),
         ('PIZZERIA','cafe'),('JUWELIER','cases'),('KAAS & WIJN','shelf'),('SCHOENEN','shoes'),('BARBIER','barber'),('SPEELGOED','shelf'),('ROTI','food'),('ANTIEK','shelf'),
         ('PLANTEN','plants'),('VINTAGE','clothes'),('EETCAFÉ','cafe'),('SNEAKERS','shoes'),('BROOD','food'),('TWEEWIELERS','bikes'),('WASSERETTE','laundry'),('BOEKHANDEL','shelf')]
HUES = [(150,60,45),(62,94,116),(186,152,86),(92,112,64),(176,164,142),(86,56,76),(190,110,60),(60,60,66)]
def hue(lo=.7, hi=1.1): return tuple(int(v) for v in np.clip(np.array(HUES[int(R.integers(0, len(HUES)))])*R.uniform(lo, hi), 0, 255))
def person(d, x, y, h, coat):                                      # Somebody inside, seen from far.
    d.ellipse([x-h*.07, y-h, x+h*.07, y-h*.83], fill=(150, 108, 84)); d.pieslice([x-h*.08, y-h*1.02, x+h*.08, y-h*.84], 180, 360, fill=(44, 32, 26)); d.rounded_rectangle([x-h*.13, y-h*.82, x+h*.13, y-h*.42], int(h*.06), fill=coat); d.rectangle([x-h*.1, y-h*.45, x+h*.1, y], fill=(48, 48, 58))
def interior(kind, w, h):
    W, H = w*S, h*S; wall = np.array([(150,132,108),(128,134,126),(146,120,100),(140,140,136),(120,112,104)][int(R.integers(0, 5))]); im = Image.new('RGB', (W, H)); d = ImageDraw.Draw(im)
    for y in range(H): t = y/H; d.line([(0, y), (W, y)], fill=tuple(int(v) for v in wall*(1.12-.45*abs(t-.3))))
    d.rectangle([0, 0, W, H*.1], fill=(176, 166, 148)); d.polygon([(0, H), (W, H), (W*.86, H*.78), (W*.14, H*.78)], fill=(84, 64, 48)); d.polygon([(0, H*.1), (W*.14, H*.16), (W*.14, H*.78), (0, H)], fill=tuple(int(v) for v in wall*.72)); d.polygon([(W, H*.1), (W*.86, H*.16), (W*.86, H*.78), (W, H)], fill=tuple(int(v) for v in wall*.66))
    def lamps(n, y=.2):
        for i in range(n): x = W*(i+.7)/(n+.4); d.line([(x, 0), (x, H*y)], fill=(40, 36, 32), width=S); d.ellipse([x-S*4, H*y, x+S*4, H*y+S*6], fill=(255, 240, 205))
    def row(y, x0, x1, make):                                        # A shelf with things on it.
        d.rectangle([W*x0, H*y, W*x1, H*y+S*1.5], fill=(96, 74, 54)); x = W*x0+S*2
        while x < W*x1-S*5: x += make(x, H*y)
    if kind == 'shelf':
        def book(x, y): ww = S*R.uniform(1.8, 4.5); hh = S*R.uniform(9, 17); d.rectangle([x, y-hh, x+ww, y-1], fill=hue()); return ww+(S*3 if R.random() < .1 else 1)
        for y in (.32, .47, .62, .77): row(y, .14, .86, book)
        d.rectangle([W*.05, H*.84, W*.5, H], fill=(104, 78, 56)); [d.rectangle([W*.07+i*S*8, H*.8, W*.07+i*S*8+S*7, H*.86], fill=hue(1, 1.3)) for i in range(7)]; person(d, W*.68, H*.95, H*.5, hue(.6, .9))
    elif kind == 'food':
        d.rectangle([W*.16, H*.17, W*.84, H*.33], fill=(40, 38, 36)); [d.rectangle([W*(.19+.22*(i % 3)), H*(.19+.035*(i//3)), W*(.19+.22*(i % 3)+R.uniform(.09, .16)), H*(.2+.035*(i//3))], fill=(230, 216, 170)) for i in range(9)]
        for y in (.44, .55): row(y, .16, .84, lambda x, yy: (d.ellipse([x, yy-S*5, x+S*8, yy], fill=tuple(int(v*R.uniform(.8, 1.15)) for v in (196, 134, 70))), S*9)[1])
        person(d, W*.36, H*.86, H*.46, (220, 216, 206)); d.rectangle([0, H*.68, W, H], fill=(128, 104, 80)); d.rectangle([W*.04, H*.7, W*.96, H*.84], fill=(206, 214, 208))
        for i in range(12): x = W*(.07+.075*i); d.ellipse([x, H*.76, x+S*7, H*.82], fill=[(204,140,70),(170,70,50),(120,150,70),(222,190,110)][i % 4])
    elif kind == 'cafe':
        d.rectangle([W*.14, H*.3, W*.5, H*.6], fill=(74, 56, 46)); [d.rectangle([W*(.17+.045*i), H*(.38 if i % 2 else .4), W*(.195+.045*i), H*.46], fill=hue(.8, 1.3)) for i in range(7)]; d.rectangle([W*.58, H*.26, W*.8, H*.48], fill=(60, 88, 84)); d.rectangle([W*.6, H*.28, W*.78, H*.46], fill=(180, 150, 96))
        person(d, W*.3, H*.82, H*.44, hue(.7, 1)); d.rectangle([W*.12, H*.6, W*.52, H*.8], fill=(110, 76, 54))
        for x, y in ((.24, .9), (.72, .84)): d.ellipse([W*x-S*15, H*y-S*3, W*x+S*15, H*y+S*3], fill=(166, 118, 76)); d.line([(W*x, H*y), (W*x, H)], fill=(50, 42, 36), width=S*2); [d.rounded_rectangle([W*x+q*S*19-S*5, H*y-S*10, W*x+q*S*19+S*5, H], S*2, fill=(72, 50, 40)) for q in (-1, 1)]; d.rectangle([W*x-S*2, H*y-S*7, W*x+S*2, H*y-S], fill=(236, 230, 216))
        person(d, W*.9, H*.97, H*.5, hue(.6, .9))
    elif kind == 'clothes' or kind == 'shoes':
        if kind == 'clothes':
            for x0, x1, y in ((.14, .52, .32), (.56, .86, .32)):
                d.line([(W*x0, H*y), (W*x1, H*y)], fill=(60, 56, 52), width=S); x = W*x0+S*3
                while x < W*x1-S*6: ww = S*R.uniform(4, 7); d.polygon([(x+ww/2, H*y), (x, H*y+S*4), (x, H*y+S*R.uniform(26, 38)), (x+ww, H*y+S*32), (x+ww, H*y+S*4)], fill=hue()); x += ww*.8
        else:
            for y in (.3, .43, .56, .69): row(y, .14, .86, lambda x, yy: (d.pieslice([x, yy-S*6, x+S*11, yy+S*5], 180, 360, fill=(c := hue(.8, 1.4))), d.rectangle([x, yy-S*5, x+S*4, yy], fill=c), S*14)[2])
        for x in (.22, .66):                                           # Dolls in the window.
            y = H*.97; hh = H*.62; c = hue(.8, 1.2); d.ellipse([W*x-S*4, y-hh, W*x+S*4, y-hh+S*11], fill=(206, 196, 180)); d.polygon([(W*x-S*10, y-hh*.8), (W*x+S*10, y-hh*.8), (W*x+S*8, y-hh*.42), (W*x-S*8, y-hh*.42)], fill=c); d.rectangle([W*x-S*7, y-hh*.42, W*x+S*7, y], fill=hue(.5, .9))
    elif kind == 'barber':
        for x in (.18, .42, .66): d.rectangle([W*x, H*.26, W*(x+.18), H*.56], fill=(196, 206, 206)); d.rectangle([W*x, H*.24, W*(x+.18), H*.27], fill=(255, 246, 220)); d.rounded_rectangle([W*x+S*4, H*.62, W*x+S*20, H*.78], S*3, fill=(110, 40, 36)); d.rounded_rectangle([W*x+S*3, H*.76, W*x+S*22, H*.83], S*2, fill=(92, 34, 32)); d.rectangle([W*x+S*11, H*.83, W*x+S*14, H*.94], fill=(170, 170, 170))
        person(d, W*.6, H*.95, H*.52, (40, 40, 46))
    elif kind == 'laundry':
        d.rectangle([W*.1, H*.4, W*.9, H*.88], fill=(212, 214, 210))
        for i in range(8): x = W*(.12+.195*(i % 4)); y = H*(.42+.23*(i//4)); d.rectangle([x, y, x+W*.18, y+H*.21], outline=(150, 154, 154), width=S); d.ellipse([x+S*4, y+S*8, x+W*.18-S*4, y+H*.21-S*2], fill=(96, 104, 110)); d.ellipse([x+S*7, y+S*11, x+W*.18-S*7, y+H*.21-S*5], fill=hue(.7, 1.2)); d.rectangle([x+S*3, y+S*2, x+S*12, y+S*5], fill=(90, 140, 160))
        d.rectangle([W*.2, H*.93, W*.8, H*.96], fill=(160, 110, 66))
    elif kind == 'bikes':
        for x, y, k in ((.28, .52, .75), (.72, .5, .7), (.36, .93, 1.15), (.8, .9, 1.0)):
            r = S*15*k; c = hue(.9, 1.4)
            for q in (-1, 1): d.ellipse([W*x+q*r*1.15-r*.72, H*y-r*1.44, W*x+q*r*1.15+r*.72, H*y], outline=(34, 34, 36), width=int(S*1.6))
            p = lambda a, b: (W*x+a*r, H*y-b*r); d.line([p(-1.15, .72), p(-.1, .7), p(.75, 1.5), p(-.45, 1.5), p(-1.15, .72)], fill=c, width=S*2, joint='curve'); d.line([p(-.1, .7), p(-.55, 1.8)], fill=c, width=S*2); d.line([p(1.15, .72), p(.7, 1.95), p(.45, 1.95)], fill=(60, 60, 62), width=int(S*1.5)); d.line([p(-.8, 1.8), p(-.3, 1.8)], fill=(40, 34, 30), width=S*3)
    elif kind == 'plants':
        for i in range(60):
            x = W*R.uniform(.05, .95); y = H*(.45+.5*(i/60)); r = S*R.uniform(4, 9); c = [(70,110,52),(92,132,64),(54,88,50)][i % 3]
            for _ in range(7): a = R.uniform(3.3, 6.1); d.line([(x, y), (x+np.cos(a)*r*1.8, y+np.sin(a)*r*2)], fill=c, width=S*2)
            if i % 2: [d.ellipse([x+np.cos(a)*r-S*2, y-r+np.sin(a)*r*.6-S*2, x+np.cos(a)*r+S*2, y-r+np.sin(a)*r*.6+S*2], fill=[(214,80,96),(236,190,80),(232,226,220),(170,90,170)][i//2 % 4]) for a in (0, 2, 4)]
            d.polygon([(x-S*4, y), (x+S*4, y), (x+S*3, y+S*7), (x-S*3, y+S*7)], fill=(156, 92, 62))
    else:                                                              # cases: jewels and glasses
        for y in (.36, .52): row(y, .16, .84, lambda x, yy: (d.ellipse([x, yy-S*4, x+S*3.4, yy-S], fill=(60, 50, 44)), d.ellipse([x+S*4.4, yy-S*4, x+S*7.8, yy-S], fill=(60, 50, 44)), S*11)[2])
        d.rectangle([W*.06, H*.7, W*.94, H*.95], fill=(196, 200, 196)); d.rectangle([W*.08, H*.72, W*.92, H*.82], fill=(120, 60, 66)); [d.ellipse([W*(.12+.08*i), H*.75, W*(.12+.08*i)+S*3, H*.75+S*3], fill=(255, 232, 160)) for i in range(10)]; person(d, W*.7, H*.72, H*.42, (54, 54, 66))
    lamps(int(R.integers(2, 5)), R.uniform(.14, .24)); im = im.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.5)); a = np.asarray(im, float).copy()
    y, x = np.mgrid[0:h, 0:w]; o = R.uniform(0, w); a += ((np.abs(x+y*.35-o) < 7) | (np.abs(x+y*.35-o-16) < 2))[..., None]*14.; return np.clip(a, 26, 255)     # A shine on the glass.
def text(word, w, h, font=FONT, size=19):
    while ImageFont.truetype(font, size).getlength(word) > w-14: size -= 1
    im = Image.new('L', (w*S, h*S)); ImageDraw.Draw(im).text((w*S/2, h*S/2), word, font=ImageFont.truetype(font, size*S), fill=255, anchor='mm'); return np.asarray(im.resize((w, h), Image.LANCZOS), float)[..., None]/255
def graffiti(a, x, y, w, h, n):                                        # Paint on a roller door.
    word = ['010','ROFFA','NOORD','YOLO','ZUID','SKATE','DUIF','HOOY','BLIEP','MAAS','KRUL','TOF','PLONS','WEST','SMOEL','OOST'][n % 16]; im = Image.new('RGBA', (w*2, h*2)); d = ImageDraw.Draw(im); size = 90
    while ImageFont.truetype(ROUND, size).getlength(word) > w*1.7: size -= 2
    fill, edge = [((214,96,130),(40,20,50)),((90,170,190),(20,34,60)),((226,186,80),(80,30,20)),((190,196,196),(24,24,26)),((120,180,100),(20,50,40))][n % 5]; xx = w-ImageFont.truetype(ROUND, size).getlength(word)/2
    for ch in word: d.text((xx, h+R.uniform(-9, 9)), ch, font=ImageFont.truetype(ROUND, size), fill=(*fill, 235), stroke_width=7, stroke_fill=(*edge, 235), anchor='lm'); xx += ImageFont.truetype(ROUND, size).getlength(ch)*.96
    im = np.asarray(im.rotate(R.uniform(-7, 9), Image.BICUBIC).resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.7)), float); m = im[..., 3:]/255*.86; a[y:y+h, x:x+w] = a[y:y+h, x:x+w]*(1-m)+im[..., :3]*m*(.55+.45*a[y:y+h, x:x+w]/max(1, a[y:y+h, x:x+w].max()))
def street(a, style):                                                  # a: the finished 1024 px picture of one street level.
    for b in range(4):
        word, kind = SHOPS[style*4+b]; m = text(word, 232, 32); y = 14; a[y:y+32, b*256+12:b*256+244] = a[y:y+32, b*256+12:b*256+244]*(1-m)+np.array((240, 232, 210))*m
        a[64:224, b*256+20:b*256+168] = interior(kind, 148, 160)
        if (style+b) % 2: graffiti(a, b*256+24, 512+92, 208, 130, style*2+b//2)
def kapsalon(path):                                                    # The back wall of our own shop, 4.2 x 1.35 metres.
    W, H = 1024*2, 330*2; im = Image.new('RGB', (W, H), (150, 142, 126)); d = ImageDraw.Draw(im)
    for y in range(0, H, 34): [d.rectangle([x, y, x+64, y+31], fill=tuple(int(v+R.normal(0, 4)) for v in (188, 180, 160))) for x in range(-(y//34 % 2)*33, W, 67)]
    f = lambda s: ImageFont.truetype(FONT, s)
    for i, (title, items) in enumerate([('KAPSALON', ['klein  5,-', 'groot  7,50', 'XXL  9,-']), ('BROODJES', ['döner  5,50', 'falafel  5,-', 'shoarma  6,-']), ('EXTRA', ['patat  3,-', 'sambal  0,50', 'ayran  1,50'])]):
        x = 380+i*420; d.rectangle([x, 26, x+400, 300], fill=(34, 30, 28), outline=(120, 40, 34), width=8); d.text((x+200, 66), title, font=f(44), fill=(255, 196, 70), anchor='mm'); [d.text((x+30, 128+k*56), t, font=f(36), fill=(240, 232, 214), anchor='lm') for k, t in enumerate(items)]
    d.rectangle([60, 40, 320, H], fill=(70, 72, 74)); d.rectangle([76, 60, 304, H-60], fill=(34, 26, 22)); d.rectangle([84, 70, 110, H-80], fill=(255, 120, 40)); d.rectangle([270, 70, 296, H-80], fill=(255, 120, 40)); d.line([(190, 60), (190, H-40)], fill=(190, 190, 190), width=8)   # The spit.
    d.polygon([(122, 110), (258, 110), (228, H-120), (152, H-120)], fill=(150, 84, 44)); [d.line([(124+k*.12, 118+k), (256-k*.12, 118+k+R.integers(-5, 5))], fill=[(178,104,54),(120,62,32),(198,126,70)][k//13 % 3], width=7) for k in range(0, H-250, 13)]
    d.rectangle([1660, 60, 1990, H], fill=(206, 210, 212)); d.rectangle([1680, 84, 1970, H-20], fill=(230, 240, 244)); [[d.rounded_rectangle([1692+k*34, 100+r*112, 1692+k*34+26, 186+r*112], 6, fill=[(190,40,40),(40,110,60),(230,150,40),(50,80,160),(236,236,230)][(k//2+r) % 5]) for k in range(8)] for r in range(5)]
    d.rectangle([340, 470, 1640, H], fill=(168, 172, 172)); [d.rectangle([380+k*250, 500, 590+k*250, H-20], fill=c) for k, c in enumerate([(214, 160, 70), (120, 150, 70), (186, 60, 44), (226, 220, 200), (150, 96, 56)])]; [(lambda x, y: d.ellipse([x, y, x+36, y+30], fill=tuple(int(v*R.uniform(.8, 1.2)) for v in c)))(385+k*250+R.uniform(0, 165), 500+R.uniform(0, 90)) for k, c in enumerate([(214, 160, 70), (120, 150, 70), (186, 60, 44), (216, 210, 190), (150, 96, 56)]) for _ in range(30)]
    im = im.resize((1024, 330), Image.LANCZOS); a = np.asarray(im, float); y, x = np.mgrid[0:330, 0:1024]; a = a*(.62+.5*np.exp(-((y-40)/190)**2))[..., None]; Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((1024, 512), Image.BICUBIC).save(path)
