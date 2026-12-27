"""Step 2c: replaces the painted surfaces by real photos from Poly Haven (CC0).
Bricks are found one by one, so every brick gets its own shade and no wall is a copy.
Usage: python photos.py <folder with the photos> <folder to write to>"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
IN, OUT = sys.argv[1:3]; R = np.random.default_rng(5); P = 1024
def photo(name):
    """Colour, slopes (x to the right, y down) and how rough it is."""
    get = lambda end: np.asarray(Image.open(f'{IN}/{name}_{end}_1k.jpg').convert('RGB'), float)/255
    n = get('nor_gl')*2-1; n[..., 1] *= -1; return get('diff'), n[..., :2]/np.maximum(n[..., 2:], .2), get('rough')[..., 0]
def light(a): return a @ np.array((.3, .59, .11))
def soft(a, s): return nd.gaussian_filter(a, s, mode='wrap')
def even(a, s=140):
    """Takes out large light and dark spots, so the repeat does not show."""
    l = light(a) if a.ndim == 3 else a; f = (l.mean()/np.maximum(soft(l, s), .01)); return a*(f[..., None] if a.ndim == 3 else f)
def noise(n, cells):
    g = np.pad(R.random((cells, cells)), 3, mode='wrap'); s = round(n*(cells+6)/cells); im = np.asarray(Image.fromarray(g.astype(np.float32)).resize((s, s), Image.BICUBIC)); o = round(3*n/cells); return im[o:o+n, o:o+n].astype(float)
def clouds(n, start=3, octaves=6): a = sum(noise(n, start*2**k)*.55**k for k in range(octaves)); a -= a.min(); return a/a.max()
def smooth(a, lo, hi): t = np.clip((a-lo)/(hi-lo), 0, 1); return t*t*(3-2*t)
def save(name, color, slope, height, strength=1.0):
    x, y = slope[..., 0]*strength, slope[..., 1]*strength; l = np.sqrt(x*x+y*y+1)
    for a, end in ((color, ''), (np.dstack([x/l*.5+.5, y/l*.5+.5, height]), '_n')): Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8)).save(f'{OUT}/{name}{end}.png')
def twice(a): return np.tile(a, (2, 2) + (1,)*(a.ndim-2))
def stones(on):
    """Gives every stone in the picture a number. Stones may continue over the edge."""
    big = nd.label(on)[0]; n = on.shape[0]
    for _ in range(3):
        for a, b in ((big[0], big[-1]), (big[:, 0], big[:, -1])):
            for i in range(n):
                if a[i] and b[i] and a[i] != b[i]: big[big == max(a[i], b[i])] = min(a[i], b[i])
    return big
def shades(on, amount, color_amount):
    """A slightly different shade for every stone, spread softly over its own edges."""
    ids = stones(on); near = nd.distance_transform_edt(ids == 0, return_indices=True)[1]; ids = ids[near[0], near[1]]; r = R.normal(0, 1, (ids.max()+1, 3)); r[:, 0] = np.where(R.random(len(r)) < .07, -2.4, r[:, 0])
    return 1+r[ids][..., :1]*amount+(r[ids][..., 1:2]*np.array((1, .25, -.45)))*color_amount, len(np.unique(ids))

# ---- walls: 2 x 2 photos = 2.4 metres. The same photo makes three kinds of brick.
c, s, _ = photo('red_brick'); c = even(c); red = (c[..., 0]-c[..., 2])/(c[..., 0]+.01); on = smooth(soft(red, 1.2), .32, .5)
def wall(name, base, mortar, vary, tint, move):
    C, S, O = twice(np.roll(c, move, (0, 1))), twice(np.roll(s, move, (0, 1))), twice(np.roll(on, move, (0, 1)))
    shade, count = shades(nd.binary_erosion(O > .5, iterations=3), vary, tint); l = light(C); l /= l[O > .5].mean(); own = C/np.maximum(light(C)[..., None], .03); own /= own[O > .5].mean(0)
    f = clouds(2048); brick = np.array(base)*(.25+.75*l[..., None])*(own*.5+.5)*shade; joint = np.array(mortar)*(light(C)/light(C)[O < .5].mean())[..., None]
    color = (joint*(1-O[..., None])+brick*O[..., None])*(.8+.4*f)[..., None]; lime = smooth(clouds(2048, 4), .66, .95)[..., None]*.2; color = color*(1-lime)+np.array((.6, .58, .54))*lime
    save(name, color, S, .15+O*.6, 1.5); print(name, count, 'bricks')
wall('w_red', (.36, .19, .145), (.42, .39, .35), .13, .1, (0, 0)); wall('w_yellow', (.56, .46, .33), (.45, .42, .37), .1, .07, (301, 517)); wall('w_dark', (.215, .165, .15), (.2, .19, .18), .15, .1, (603, 210))

# ---- brick streets: 2 x 2 photos of real herringbone
c, s, _ = photo('herringbone_pavement'); c = even(c); l = light(c); joint = smooth(soft(l, 1)/soft(l, 22), .52, .8); C, S, O = twice(c), twice(s), twice(joint)
for name, base, sand, vary, tint in (('brick', (.33, .215, .175), (.13, .115, .1), .14, .06), ('clinker', (.33, .265, .225), (.14, .125, .11), .13, .055)):
    shade, count = shades(nd.binary_erosion(O > .55, iterations=3), vary, tint); L = light(C); L = L/L[O > .5].mean(); f = clouds(2048, 4); wear = smooth(clouds(2048, 3), .45, .8)
    color = np.array(base)*L[..., None]*(1+(shade-1)*O[..., None])*(.74+.5*f)[..., None]; color = color*(1-(1-O[..., None])*.55)+np.array(sand)*((1-O)*.5)[..., None]; color *= (1+.12*wear*O)[..., None]
    save(name, color, S, .14+O*(.52+.1*(shade[..., 0]-1)/vary), 1.7); print(name, count, 'bricks')

# ---- pavement of 30 x 30 cm: every tile gets its own piece of a photo
grain, slopes, _ = photo('asphalt_01'); grain = light(even(grain, 60)); grain /= grain.mean(); old, old_s, _ = photo('cracked_concrete_wall'); old = light(even(old, 60)); old /= old.mean()
def tiles(name, count, base, joint, vary, dirt, gap=5.0, n=2048):
    Y, X = np.mgrid[0:n, 0:n].astype(float); w = n/count; row = np.floor(Y/w).astype(int); x = X+(row % 2)*w/2; col = np.floor(x/w).astype(int) % count; ids = row*count+col; lx, ly = x % w, Y % w
    r = R.random((count*count, 8))[ids]; at = lambda pic, k: pic[(ly*.9+r[..., k]*P).astype(int) % P, (lx*.9+r[..., k+1]*P).astype(int) % P]
    edge = np.minimum(np.minimum(lx, w-lx), np.minimum(ly, w-ly))+(noise(n, 256)-.5)*3.0-smooth(noise(n, 60), .8, .98)*2.5; O = smooth(edge, gap*.4, gap*.4+5)
    blot = at(old, 2); f = clouds(n, 4); tilt = np.dstack([(r[..., 4]-.5)*.05, (r[..., 5]-.5)*.05]); gum = smooth(noise(n, 190), .93, .96)
    color = np.array(base)*(1+(r[..., 6:7]-.5)*vary)*(at(grain, 0)**1.2*(1+(blot-1)*.3))[..., None]; color = np.array(joint)*(1-O[..., None])+color*O[..., None]; color *= (1-dirt/2+dirt*f-.2*gum)[..., None]
    rim = np.dstack([nd.sobel(O, 1, mode='wrap'), nd.sobel(O, 0, mode='wrap')])*-.16; save(name, color, at(slopes, 0)*1.3+rim+tilt, .14+O*.5+(r[..., 7]-.5)*.1, 1.0); print(name, 'done')
tiles('tiles', 8, (.44, .425, .4), (.17, .155, .13), .2, .5); tiles('kerb', 3, (.47, .46, .44), (.2, .19, .17), .14, .4, 7.0)

# ---- asphalt: the photo, with old repairs and cracks from the wall photo
c, s, _ = photo('asphalt_01'); g = light(even(c, 90)); g /= g.mean(); C, S = twice(g), twice(s); crack = twice(np.clip(1-old/np.maximum(soft(old, 5), .1), 0, 1))
for name, base in (('asphalt', (.235, .23, .232)), ('cycle', (.37, .195, .155)), ('deck', (.33, .325, .32))):
    f, h = clouds(2048, 3), clouds(2048, 5); hole = smooth(h, .66, .7)*crack*1.6; color = np.array(base)*(C**1.5*(.72+.5*f)*(1-np.clip(hole, 0, .8)))[..., None]; save(name, color, S, np.clip(.5+(f-.5)*.2-hole*.4, 0, 1), 1.6)
# ---- walls of concrete and old stone: the painted blocks get real stains and bumps
big = lambda n: np.asarray(Image.open(f'{OUT}/{n}.png').convert('RGB').resize((2048, 2048), Image.BICUBIC), float)/255
for name, amount in (('w_concrete', .5), ('w_stone', .3), ('quay', .5), ('w_metal', .12)):
    a, b = big(name), big(name+'_n'); grey = a*(1-.35)+light(a)[..., None]*.35; x = np.dstack([b[..., 0]*2-1, b[..., 1]*2-1])
    save(name, grey*(1+(twice(old)-1)*amount)[..., None]*(twice(grain)**.8)[..., None], x+twice(old_s)*amount*1.4+twice(slopes)*amount, b[..., 2])
# ---- bark
c, s, _ = photo('bark_brown_02'); c = even(c, 90); c = c*.6+light(c)[..., None]*.4; save('bark', c*.8, s, np.clip(light(c)*1.4, 0, 1), 1.2)

# ---- the evening sky: only its colours. Houses, trees and the sun itself are taken out.
def read_hdr(path):
    f = open(path, 'rb').read(); i = f.index(b'\n\n')+2; j = f.index(b'\n', i); size = f[i:j].split(); h, w = int(size[1]), int(size[3]); d = np.frombuffer(f[j+1:], np.uint8); out = np.zeros((h, w, 4), np.uint8); k = 0
    for y in range(h):
        k += 4
        for c in range(4):
            x = 0
            while x < w:
                n = int(d[k]); k += 1
                if n > 128: out[y, x:x+n-128, c] = d[k]; k += 1; x += n-128
                else: out[y, x:x+n, c] = d[k:k+n]; k += n; x += n
    return out[..., :3]*np.exp2(out[..., 3:].astype(float)-136)
def write_hdr(path, a):
    top = np.maximum(a.max(2), 1e-9); e = np.ceil(np.log2(top)); out = np.dstack([np.clip(a/np.exp2(e)[..., None]*255.9, 0, 255), np.clip(e+128, 0, 255)]).astype(np.uint8)
    open(path, 'wb').write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n' % a.shape[:2]+out.tobytes())
a = read_hdr(f'{IN}/venice_sunset_2k.hdr')[:512].reshape(256, 2, 1024, 2, 3).mean((1, 3)); sun = int(215.86/360*1024); a = np.roll(a, 512-sun, 1)     # The sun is now in the middle.
el = 90-(np.arange(256)+.5)/256*90; low = np.searchsorted(-el, -39.0); first, last = 512-sun+320, 512-sun+752                            # Between these columns there is only sea.
left, right = (a[:, first-4:first+4].mean(1), a[:, last-4:last+4].mean(1))
for x in list(range(0, first))+list(range(last, 1024)):
    far = (x-last) % 1024/((first-last) % 1024); shape = left/left[low]*far+right/right[low]*(1-far); a[low:, x] = a[low, x]*shape[low:]
a[el < 2.2] = a[el >= 2.2][-1]                                                                                                       # Far away islands.
a = np.minimum(a, 5.0*a/np.maximum(a.max(2, keepdims=True), 1e-6)); a = nd.gaussian_filter(a, (2.5, 14, 0), mode=('nearest', 'wrap', 'nearest'))
rows = 90*(1-(np.arange(128)+.5)/128)**2; at = np.interp(rows, el[::-1], np.arange(256)[::-1]); out = np.stack([nd.map_coordinates(a[..., c], np.meshgrid(at, np.arange(512)*2+.5, indexing='ij'), order=1, mode='nearest') for c in range(3)], 2)
write_hdr(f'{OUT}/evening.hdr', out); print('photos done')
