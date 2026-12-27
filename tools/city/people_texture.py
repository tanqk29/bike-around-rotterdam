"""Paints the picture that all people wear. Usage: python people_texture.py <out.png>
Top: eight faces (four men, four women). Below: jacket, trousers, hair, knitwear, skin and shoes.
Mostly light grey, because the game multiplies it with everybody's own colours. Where the
picture is a bit see-through (eyes, lips), it keeps its own colours."""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
R = np.random.default_rng(6); F = 256; S = 4; OWN = 77                      # OWN: "keep this colour".
def grain(h, w, blur): a = gaussian_filter(R.normal(0, 1, (h, w)), blur, mode='wrap'); return a/a.std()
def spot(a, x, y, rx, ry, col, k):                                             # A soft stain on the skin.
    yy, xx = np.mgrid[0:F, 0:F]; m = np.exp(-(((xx-x)/rx)**2+((yy-y)/ry)**2)); a[:] = a*(1-m[..., None]*k)+np.array(col)*m[..., None]*k
def face(woman, k):
    a = np.ones((F, F, 3))*np.array((232, 226, 222.)); a *= (1+grain(F, F, 5)*.012+grain(F, F, .8)*.02)[..., None]; c = 128
    for s in (-1, 1):
        spot(a, c+s*54, 158, 26, 22, (226, 150, 136), .34); spot(a, c+s*40, 126, 26, 15, (150, 104, 98), .34); spot(a, c+s*40, 142, 19, 5, (150, 96, 100), .22); spot(a, c+s*17, 128, 9, 16, (150, 110, 100), .25)
        spot(a, c+s*9, 175, 5, 3.4, (70, 34, 32), .85); spot(a, c+s*13, 169, 8, 8, (170, 110, 98), .3); spot(a, c+s*28, 184, 6, 14, (176, 128, 116), .22); spot(a, c+s*92, 150, 24, 80, (150, 112, 102), .4)
    spot(a, c, 163, 13, 9, (232, 168, 152), .4); spot(a, c, 178, 14, 4, (130, 84, 76), .4); spot(a, c, 214, 26, 6, (160, 112, 102), .34); spot(a, c, 250, 90, 16, (140, 104, 96), .5)
    if not woman:
        yy, xx = np.mgrid[0:F, 0:F]; jaw = np.clip((yy-176)/26, 0, 1)*np.clip(1-((xx-c)/88)**4, 0, 1)+np.exp(-(((xx-c)/30)**2+((yy-186)/6)**2))*.6
        a = a*(1-np.clip(jaw, 0, 1)[..., None]*[.12, .26, .2, .08][k])*1+np.array((120, 120, 128))*np.clip(jaw, 0, 1)[..., None]*[.05, .1, .08, .03][k]; a *= (1-np.clip(jaw, 0, 1)*np.clip(grain(F, F, .6), 0, 2)*[.05, .12, .09, .02][k])[..., None]
    if k == 3:                                                                 # An older face.
        for y in (70, 80, 90): spot(a, c, y, 56, 1.6, (150, 112, 102), .3)
        for s in (-1, 1): spot(a, c+s*31, 186, 3, 20, (140, 98, 90), .4); spot(a, c+s*66, 128, 9, 2, (140, 100, 92), .4)
    if k == 2 and woman:                                                       # Freckles.
        for _ in range(70): spot(a, c+R.normal(0, 40), 156+R.normal(0, 10), 1.3, 1.3, (170, 104, 80), .5)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert('RGBA').resize((F*S, F*S), Image.BICUBIC); d = ImageDraw.Draw(im); P = lambda pts: [((c+x)*S, y*S) for x, y in pts]
    iris = [(74, 48, 30), (92, 116, 128), (62, 40, 26), (84, 92, 62)][k]; hair = [(38, 28, 24), (62, 44, 32), (30, 24, 22), (92, 84, 78)][k]; open_ = 1.12 if woman else .92
    for s in (-1, 1):
        ex = s*40; lid = [(ex-s*18, 130), (ex-s*10, 129-6*open_), (ex, 129-8.4*open_), (ex+s*10, 129-6.5*open_), (ex+s*19, 128)]; low = [(ex+s*10, 134), (ex, 136), (ex-s*10, 134.4)]
        d.polygon(P(lid+low), fill=(176, 166, 160, OWN)); m = Image.new('L', im.size); ImageDraw.Draw(m).polygon(P(lid+low), fill=255)
        eye = Image.new('RGBA', im.size); q = ImageDraw.Draw(eye); r = 7.6; X, Y = c+ex, 129.5
        q.ellipse([(X-r)*S, (Y-r)*S, (X+r)*S, (Y+r)*S], fill=(*[int(v*.5) for v in iris], OWN)); q.ellipse([(X-r+1.4)*S, (Y-r+1.4)*S, (X+r-1.4)*S, (Y+r-1.4)*S], fill=(*iris, OWN)); q.ellipse([(X-3.2)*S, (Y-3.2)*S, (X+3.2)*S, (Y+3.2)*S], fill=(12, 10, 10, OWN)); q.ellipse([(X+1.2)*S, (Y-4.4)*S, (X+3.6)*S, (Y-2)*S], fill=(236, 236, 236, OWN))
        im.paste(eye, (0, 0), Image.composite(eye.split()[3].point(lambda v: 255 if v else 0), Image.new('L', im.size), m)); d = ImageDraw.Draw(im)
        d.line(P(lid), fill=(34, 22, 20, OWN), width=int((2.6 if woman else 1.8)*S), joint='curve'); d.line(P([(ex-s*17, 121), (ex, 115.5), (ex+s*19, 122)]), fill=(168, 124, 112, 255), width=int(1.2*S), joint='curve'); d.line(P([lid[0]]+low[::-1]+[lid[-1]]), fill=(150, 100, 92, 255), width=S)
        top = 104 if woman else 107; fat = 2.4 if woman else 4.0
        for h in range(60): t = R.random(); bx = ex-s*21+s*42*t; by = top+4*(1-np.sin(np.pi*min(1, t*1.05+.12)))-1+R.normal(0, fat*.4)*(1-t*.6); d.line(P([(bx, by+2), (bx+s*R.uniform(3, 6), by-R.uniform(.5, 2.5))]), fill=(*hair, 150), width=int(1.1*S))
    lip = [(176, 104, 98), (168, 96, 92), (182, 110, 102), (164, 106, 100)][k] if not woman else [(168, 66, 70), (182, 90, 88), (190, 104, 98), (150, 60, 66)][k]; w = 25; y = 197
    d.polygon(P([(-w, y), (-12, y-5), (-4, y-7.4), (0, y-6), (4, y-7.4), (12, y-5), (w, y), (10, y+1), (0, y+1.6), (-10, y+1)]), fill=(*[int(v*.86) for v in lip], 190)); d.polygon(P([(-w, y), (-10, y+1), (0, y+1.6), (10, y+1), (w, y), (13, y+8), (0, y+10.5), (-13, y+8)]), fill=(*lip, 190))
    d.line(P([(-w-1, y-.5), (-10, y+.8), (0, y+1.4), (10, y+.8), (w+1, y-.5)]), fill=(84, 40, 38, 160), width=int(1.6*S), joint='curve')
    return im.filter(ImageFilter.GaussianBlur(S*.55)).resize((F, F), Image.LANCZOS)
out = Image.new('RGBA', (1024, 1024), (220, 214, 210, 255))
for i in range(8): out.paste(face(i > 3, i % 4), (i % 4*F, i//4*F))
def cloth(w, h, base, weave, fold):
    y, x = np.mgrid[0:h, 0:w]; a = np.ones((h, w))*base+grain(h, w, .7)*weave; g = gaussian_filter(R.normal(0, 1, (h, w)), (22, 7), mode='wrap'); g2 = gaussian_filter(R.normal(0, 1, (h, w)), (6, 26), mode='wrap'); return a+(g/g.std()+g2/g2.std()*.7)*fold, x, y
def put(a, x, y): a = np.asarray(a, float); a = np.dstack([a]*3) if a.ndim == 2 else a; out.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert('RGBA'), (x, y))
j, x, y = cloth(512, 256, 204, 5, 11); mid = abs(x-256); j[mid < 3] = 96; j[(mid < 6) & (mid >= 3)] *= 1.12; j[y > 240] *= .82; j[y < 10] *= .86; j[(abs(x-128) < 2) | (abs(x-384) < 2)] *= .72
for s in (-1, 1): j[(abs((y-150)-(mid-44)*1.4) < 3) & (mid > 40) & (mid < 72) & (np.sign(x-256) == s)] *= .5
put(j, 0, 512); t, x, y = cloth(512, 256, 196, 8, 9); t *= 1+.16*np.exp(-((x-256)/70)**2-((y-70)/60)**2); t[(abs(x-128) < 2) | (abs(x-384) < 2)] *= .66; t[y > 246] *= .7; t += ((x+y) % 4 < 2)*5; put(t, 0, 768)
h = np.repeat(gaussian_filter(R.normal(0, 1, (1, 256)), (0, .8), mode='wrap'), 512, 0)+gaussian_filter(R.normal(0, 1, (512, 256)), (40, .9), mode='wrap')*8; h = 176+h/h.std()*20; put(h, 512, 512)
k, x, y = cloth(256, 256, 196, 5, 7); k *= 1-.2*((x % 8 < 2) | ((y+(x//8 % 2)*3) % 6 < 1)); put(k, 768, 512)
sk = np.ones((256, 128, 3))*np.array((226, 214, 208.))*(1+grain(256, 128, 3)*.02)[..., None]; put(sk, 768, 768)
sh = np.ones((256, 128))*190+grain(256, 128, .8)*6; sh[196:] = 236; sh[190:196] = 90; put(sh, 896, 768); out.save(sys.argv[1])
