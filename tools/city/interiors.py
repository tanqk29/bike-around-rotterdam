"""Paints the signs of shops, graffiti, and the kapsalon counter.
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
def text(word, w, h, font=FONT, size=19):
    while ImageFont.truetype(font, size).getlength(word) > w-14: size -= 1
    im = Image.new('L', (w*S, h*S)); ImageDraw.Draw(im).text((w*S/2, h*S/2), word, font=ImageFont.truetype(font, size*S), fill=255, anchor='mm'); return np.asarray(im.resize((w, h), Image.LANCZOS), float)[..., None]/255
TAGS = [f for f in (os.path.join(os.environ.get('WINDIR', 'C:/Windows'), 'Fonts', n) for n in ('MISTRAL.TTF', 'BRUSHSCI.TTF', 'Inkfree.ttf', 'segoescb.ttf')) if os.path.exists(f)] or [ROUND]
def graffiti(a, x, y, w, h, n):                                        # Quick tags over each other, and sometimes big round letters.
    words = ['roffa','010','ZUID','duif','krul','maas','tof','west','oost','noord','skate','plons','bliep','yolo','smoel','hooy']; im = Image.new('RGBA', (w*S, h*S)); d = ImageDraw.Draw(im)
    def spray(word, font, size, xy, color, turn, edge=None, drips=2):
        f = ImageFont.truetype(font, size*S); box = f.getbbox(word); ww, hh = box[2]-box[0]+60, box[3]-box[1]+60; one = Image.new('RGBA', (ww, hh+120)); e = ImageDraw.Draw(one)
        e.text((30-box[0], 30-box[1]), word, font=f, fill=color, stroke_width=int(size*S*.035) if not edge else int(size*S*.06), stroke_fill=edge or color)
        for _ in range(drips): xx = int(R.uniform(.15, .85)*ww); e.line([(xx, hh*.6), (xx, hh*.6+R.uniform(20, 110))], fill=edge or color, width=int(size*S*.03)+1)
        one = one.rotate(turn, Image.BICUBIC, expand=True); im.alpha_composite(one, (int(np.clip(xy[0]*w*S, 0, w*S-1)), int(np.clip(xy[1]*h*S, 0, h*S-1))))
    inks = [(18,18,20,235),(228,230,228,225),(150,154,160,230),(120,24,30,235),(28,52,110,235),(30,86,60,230)]
    if n % 3 == 0: fill, edge = [((186,196,206,240),(20,22,40,245)),((196,92,120,240),(40,14,36,245)),((214,170,60,240),(30,20,16,245)),((88,150,170,240),(14,26,44,245))][n % 4]; spray(words[(n*5) % 16].upper(), ROUND, int(R.integers(34, 48)), (R.uniform(-.0, .2), R.uniform(.15, .4)), fill, R.uniform(-5, 9), edge, 3)
    for _ in range(int(R.integers(2, 5))): spray(words[int(R.integers(0, 16))], TAGS[int(R.integers(0, len(TAGS)))], int(R.integers(17, 40)), (R.uniform(0, .7), R.uniform(0, .75)), inks[int(R.integers(0, 6))], R.uniform(-14, 18))
    im = np.asarray(im.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.6)), float); m = im[..., 3:]/255*.88; a[y:y+h, x:x+w] = a[y:y+h, x:x+w]*(1-m)+im[..., :3]*m*(.55+.45*a[y:y+h, x:x+w]/max(1, a[y:y+h, x:x+w].max()))
def window_paper(a, paper, b, style):                                  # Opening hours, a poster, a sticker: paper hides the room behind it.
    def put(im, x, y): im = np.asarray(im, float); h, w = im.shape[:2]; a[y:y+h, x:x+w] = im; paper[y:y+h, x:x+w] = 1
    left, low = b*256+20, 222; hours = Image.new('RGB', (22*4, 30*4), (214, 210, 198)); d = ImageDraw.Draw(hours); d.rectangle([0, 0, 88, 26], fill=(40, 44, 52))
    for k in range(7): d.line([(8, 38+k*11), (34, 38+k*11)], fill=(50, 50, 54), width=4); d.line([(48, 38+k*11), (78, 38+k*11)], fill=(50, 50, 54), width=4)
    put(hours.resize((11, 15), Image.LANCZOS), left+134, 130)
    for k in range(int(R.integers(0, 4))):
        w, h = [(26, 36), (20, 28), (30, 22)][int(R.integers(0, 3))]; base = [(150, 40, 36), (36, 70, 104), (196, 160, 62), (212, 206, 190), (40, 92, 74), (24, 24, 30)][int(R.integers(0, 6))]
        im = Image.new('RGB', (w*6, h*6), base); d = ImageDraw.Draw(im); ink = (236, 230, 214) if sum(base) < 420 else (30, 28, 34)
        d.ellipse([w*R.uniform(.5, 2), h*R.uniform(1, 2), w*R.uniform(3, 5), h*R.uniform(3, 4.4)], fill=tuple(int(v*R.uniform(.5, 1.4)) % 256 for v in base[::-1]))
        d.text((w*3, h*.8), ['SALE', 'LIVE', '-50%', 'NIEUW', 'EXPO', 'OPEN', 'JAZZ', 'ACTIE'][int(R.integers(0, 8))], font=ImageFont.truetype(FONT, int(w*1.5)), fill=ink, anchor='mm')
        for q in range(3): d.line([(w*.8, h*(4.6+q*.4)), (w*R.uniform(3, 5.2), h*(4.6+q*.4))], fill=ink, width=5)
        put(im.resize((w, h), Image.LANCZOS), left+6+int(R.integers(0, 3))*34+k*3, int(R.integers(86, low-h-4)))
def street(a, style):                                                  # a: the finished 1024 px picture of one street level.
    paper = np.zeros(a.shape[:2])
    for b in range(4):
        word, kind = SHOPS[style*4+b]; m = text(word, 232, 32); y = 14; a[y:y+32, b*256+12:b*256+244] = a[y:y+32, b*256+12:b*256+244]*(1-m)+np.array((240, 232, 210))*m
        a[64:224, b*256+20:b*256+168] = 60                                 # The room behind this window comes from rooms.gd.
        window_paper(a, paper, b, style)
        if (style+b) % 2: graffiti(a, b*256+24, 512+92, 208, 130, style*2+b//2)
    return paper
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
