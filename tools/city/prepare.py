"""Step 1 of building the city: turns open map data into shapes the game can use.

Reads  <data>/osm.json (OpenStreetMap) and <data>/bagp/*.json (3D BAG buildings).
Writes <data>/out/... which build_city.gd then turns into Godot scenes.
Usage: python prepare.py <data folder>
"""
import json, glob, math, os, random, struct, sys
import numpy as np
from PIL import Image, ImageDraw
from rd import rd

DATA = sys.argv[1]; OUT = DATA + '/out'; os.makedirs(OUT, exist_ok=True)
X0, Y0 = 92900, 436400                 # This spot in the Netherlands is (0, 0) in the game.
MINX, MAXX, MINZ, MAXZ = -815, 966, -1087, 1061
CHUNK = 160
rng = random.Random(10)
bay_count = 0

d = json.load(open(DATA + '/osm.json', encoding='utf8'))
nodes, ways, rels = {}, {}, []
for e in d['elements']:
    if e['type'] == 'node':
        x, y = rd(e['lat'], e['lon']); nodes[e['id']] = (x - X0, -(y - Y0), e.get('tags', {}))
    elif e['type'] == 'way': ways[e['id']] = e
    else: rels.append(e)
def pts(w): return [nodes[n][:2] for n in w['nodes'] if n in nodes]
def inside_map(p, m=0): return MINX + m < p[0] < MAXX - m and MINZ + m < p[1] < MAXZ - m
def area(p): return 0.5 * sum(p[i-1][0]*p[i][1] - p[i][0]*p[i-1][1] for i in range(len(p)))

# ---------------------------------------------------------------- meshes
class Mesh:
    def __init__(s): s.v=[]; s.n=[]; s.uv=[]; s.c=[]; s.i=[]
meshes = {}
def mesh(kind, x, z):
    k = (kind, math.floor(x / CHUNK), math.floor(z / CHUNK))
    return meshes.setdefault(k, Mesh())
def add_poly(m, v, n, uv, c, tri):
    b = len(m.v); m.v += v; m.n += [n]*len(v); m.uv += uv; m.c += [c]*len(v); m.i += [b+i for i in tri]

def earclip(p):
    """p: 2D points of a simple ring. Returns triangles as indices."""
    n = len(p); idx = list(range(n)); out = []
    if sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(n)) < 0: idx.reverse()
    cr = lambda a,b,c: (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    guard = 0
    while len(idx) > 3 and guard < 4000:
        guard += 1; best = None
        for k in range(len(idx)):
            i,j,l = idx[k-1], idx[k], idx[(k+1) % len(idx)]; a,b,c = p[i],p[j],p[l]
            if cr(a,b,c) <= 1e-9: continue
            ok = True
            for q in idx:
                if q in (i,j,l) or p[q] in (a,b,c): continue
                t = p[q]
                if cr(a,b,t) >= 0 and cr(b,c,t) >= 0 and cr(c,a,t) >= 0: ok = False; break
            if ok: best = k; break
        if best is None: best = min(range(len(idx)), key=lambda k: abs(cr(p[idx[k-1]], p[idx[k]], p[idx[(k+1)%len(idx)]])))
        out += [idx[best-1], idx[best], idx[(best+1) % len(idx)]]; idx.pop(best)
    if len(idx) == 3: out += idx
    return out
def bridge_holes(rings):
    """Joins holes to the outer ring with a thin cut, so it becomes one ring."""
    outer = list(rings[0])
    for h in sorted(rings[1:], key=lambda r: -max(q[0] for q in r)):
        hi = max(range(len(h)), key=lambda i: h[i][0]); hp = h[hi]
        oi = min(range(len(outer)), key=lambda i: (outer[i][0]-hp[0])**2 + (outer[i][1]-hp[1])**2 + (0 if outer[i][0] >= hp[0] else 1e6))
        outer = outer[:oi+1] + h[hi:] + h[:hi+1] + outer[oi:]
    return outer

# ---------------------------------------------------------------- big bridges go up and down
BIG = {'Erasmusbrug': ((-198,164),(377,563),9.0), 'Willemsbrug': ((900,-326),(682,-618),5.0)}
OUTLINE = {'Erasmusbrug': 315069701, 'Willemsbrug': 449254419}   # Their real shapes in OpenStreetMap.
def bridge_s(name, x, z):
    (ax,az),(bx,bz),h = BIG[name]; dx,dz = bx-ax, bz-az; L = math.hypot(dx,dz)
    return ((x-ax)*dx+(z-az)*dz)/L/L, ((x-ax)*-dz+(z-az)*dx)/L, L
def bridge_h(name, x, z):
    s = bridge_s(name,x,z)[0]
    return BIG[name][2]*math.sin(math.pi*s)**2 if 0 < s < 1 else 0.0
def big_bridge(t):
    if t.get('bridge') != 'yes': return None
    return t.get('name') if t.get('name') in BIG else None

# ---------------------------------------------------------------- roads
CAR = {'primary','primary_link','secondary','secondary_link','tertiary','residential','unclassified','busway','living_street','service'}
roads = []
def resample(p, step):
    out = [p[0]]
    for a,b in zip(p, p[1:]):
        k = max(1, math.ceil(math.dist(a,b)/step)); out += [(a[0]+(b[0]-a[0])*i/k, a[1]+(b[1]-a[1])*i/k) for i in range(1,k+1)]
    return out
for w in ways.values():
    t = w.get('tags', {}); h = t.get('highway')
    if h not in CAR | {'pedestrian','footway','path','cycleway'}: continue
    if t.get('area') == 'yes' or t.get('tunnel') in ('yes','building_passage','covered') or t.get('indoor') == 'yes' or t.get('covered') == 'yes': continue
    try:
        if float(t.get('layer','0')) < 0 or float(t.get('level','0').split(';')[0]) != 0: continue
        if float(t.get('layer','0')) >= 1 and h in ('footway','path') and t.get('bridge') != 'yes': continue
    except ValueError: pass
    p = pts(w)
    if len(p) < 2 or not any(inside_map(q) for q in p): continue
    one = t.get('oneway') in ('yes','-1'); lanes = t.get('lanes'); s = t.get('surface','')
    if h in CAR - {'residential','service','living_street'}: wd = int(lanes)*3.2 if (lanes or '').isdigit() else (6.0 if one else 6.8)
    elif h in ('residential','living_street'): wd = 4.2 if one else 5.4
    elif h == 'service': wd = 3.6
    elif h == 'pedestrian': wd = 5.0
    elif h == 'cycleway': wd = 2.3 if one else 3.4
    else: wd = 2.0
    brick = s in ('paving_stones','sett','bricks','cobblestone','unhewn_cobblestone') or (h in ('residential','pedestrian','service') and s != 'asphalt')
    kind = 'cycle' if h == 'cycleway' else 'path' if h in ('footway','path') else 'clinker' if h == 'pedestrian' else 'brick' if brick else 'asphalt'
    big = big_bridge(t)
    if big: p = resample(p, 8)
    roads.append(dict(p=p, w=wd, kind=kind, h=h, name=t.get('name',''), one=one, bridge=t.get('bridge')=='yes', big=big, t=t, nodes=w['nodes'], lanes=int(lanes) if (lanes or '').isdigit() else (1 if one else 2)))
Y = dict(path=.008, kerb=.012, gutter=.015, clinker=.018, brick=.022, asphalt=.028, cycle=.034, mark=.042, rail=.046)

KERB = [(0, 0), (.025, .045), (.135, .045), (.15, 0)]
STREETS = {}                                 # Map square of 20 m -> pieces of street in it.
for r in roads:
    if r['kind'] not in ('asphalt','brick','cycle','clinker'): continue
    for a, b in zip(r['p'], r['p'][1:]):
        for c in {(int(q[0]//20)+x, int(q[1]//20)+z) for q in resample([a, b], 10) for x in (-1,0,1) for z in (-1,0,1)}: STREETS.setdefault(c, []).append((a, b, r['w']/2+.02, r))
def on_other_street(q, road):
    for a, b, half, r in STREETS.get((int(q[0]//20), int(q[1]//20)), ()):
        if r is road or bool(r['big']) != bool(road['big']): continue
        dx, dz = b[0]-a[0], b[1]-a[1]; u = max(0, min(1, ((q[0]-a[0])*dx+(q[1]-a[1])*dz)/(dx*dx+dz*dz or 1)))
        if math.dist(q, (a[0]+dx*u, a[1]+dz*u)) < half: return True
    return False
def strip(p, half, y, kind, big=None, caps=True, road=None):
    along = 0                          # A kerb knows how far along the street it is, and how far from its edge.
    n = len(p)
    if n < 2: return
    L, R = [], []
    for i in range(n):
        a = p[max(i-1,0)]; b = p[min(i+1,n-1)]; c = p[i]
        d1 = (c[0]-a[0], c[1]-a[1]) if i else (b[0]-c[0], b[1]-c[1]); d2 = (b[0]-c[0], b[1]-c[1]) if i < n-1 else d1
        l1, l2 = math.hypot(*d1) or 1, math.hypot(*d2) or 1
        n1 = (-d1[1]/l1, d1[0]/l1); n2 = (-d2[1]/l2, d2[0]/l2); m = (n1[0]+n2[0], n1[1]+n2[1]); ml = math.hypot(*m) or 1
        m = (m[0]/ml, m[1]/ml); k = half / max(0.45, m[0]*n1[0]+m[1]*n1[1])
        L.append((c[0]+m[0]*k, c[1]+m[1]*k)); R.append((c[0]-m[0]*k, c[1]-m[1]*k))
    def hh(q): return y + (bridge_h(big, *q) if big else 0)
    for i in range(n-1):
        q = [L[i], L[i+1], R[i+1], R[i]]; mid = p[i]
        if not inside_map(mid, -30): continue
        hs = [hh(p[i]), hh(p[i+1]), hh(p[i+1]), hh(p[i])]
        if kind == 'kerb':
            long = math.dist(p[i], p[i+1]); n = max(1, math.ceil(long/.6)); mix = lambda v, m, d: (v[0]+(m[0]-v[0])*d, v[1]+(m[1]-v[1])*d)
            for one, two in ((L[i], L[i+1]), (R[i], R[i+1])):
                there = [not on_other_street(mix(mix(one, two, (k+.5)/n), mix(p[i], p[i+1], (k+.5)/n), .08/half), road) for k in range(n)]; k = 0
                while k < n:                # Lay the stones piece by piece: not across the mouth of a side street.
                    if not there[k]: k += 1; continue
                    e = k
                    while e < n and there[e]: e += 1
                    a, b = k/n, e/n; k = e; A, B, C, D = mix(one, two, a), mix(one, two, b), mix(p[i], p[i+1], b), mix(p[i], p[i+1], a); ha, hb = hs[0]+(hs[1]-hs[0])*a, hs[0]+(hs[1]-hs[0])*b
                    # Outer slope, top of the stone, side of the stone, gutter: (metres from the edge, height).
                    for (d0, h0), (d1, h1) in zip(KERB, KERB[1:] + [(half, 0)]):
                        q = [mix(A, D, d0/half), mix(B, C, d0/half), mix(B, C, d1/half), mix(A, D, d1/half)]
                        add_poly(mesh(kind, *mid), [(q[0][0],ha+h0,q[0][1]),(q[1][0],hb+h0,q[1][1]),(q[2][0],hb+h1,q[2][1]),(q[3][0],ha+h1,q[3][1])], (0,1,0), [(along+long*a,d0),(along+long*b,d0),(along+long*b,d1),(along+long*a,d1)], (255,255,255,255), up_tri(q))
            along += long; continue
        m = mesh(kind, *mid); add_poly(m, [(q[k][0], hs[k], q[k][1]) for k in range(4)], (0,1,0), [(0,0)]*4, (255,255,255,255), up_tri(q))
    if caps:
        for c, o in ((p[0], p[1]), (p[-1], p[-2])):
            if not inside_map(c, -30): continue
            a0 = math.atan2(c[1]-o[1], c[0]-o[0]); q = [c] + [(c[0]+math.cos(a0-math.pi/2+math.pi*k/6)*half, c[1]+math.sin(a0-math.pi/2+math.pi*k/6)*half) for k in range(7)]
            tri = []
            for k in range(1,7): tri += up_tri([q[0],q[k],q[k+1]], (0,k,k+1))
            add_poly(mesh(kind, *c), [(v[0], hh(c), v[1]) for v in q], (0,1,0), [(0,half)]+[(half*.5*k,0) for k in range(7)], (255,255,255,255), tri)
def up_tri(q, names=None):
    """Triangles of a flat convex shape, ordered so that Godot shows them from above (clockwise)."""
    names = names or tuple(range(len(q))); t = []
    for k in range(1, len(q)-1):
        a,b,c = q[0],q[k],q[k+1]; ccw = (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        t += [names[0],names[k],names[k+1]] if ccw > 0 else [names[0],names[k+1],names[k]]
    return t

deg = {}
for r in roads:
    if r['h'] in CAR and r['h'] != 'service':
        for k, nid in enumerate(r['nodes']): deg[nid] = deg.get(nid,0) + (1 if k in (0,len(r['nodes'])-1) else 2)
junctions = [nodes[n][:2] for n,c in deg.items() if c >= 3 and n in nodes]
jg = {}
for j in junctions: jg.setdefault((int(j[0]//20),int(j[1]//20)),[]).append(j)
def near_junction(x, z, r):
    return any(math.dist((x,z),j) < r for a in (-1,0,1) for b in (-1,0,1) for j in jg.get((int(x//20)+a,int(z//20)+b),[]))
def offset_point(p, a, b, o):
    l = math.dist(a,b) or 1; return (p[0]-(b[1]-a[1])/l*o, p[1]+(b[0]-a[0])/l*o)
def dashes(r, off, on, gap, half):
    s = 0
    for a,b in zip(r['p'], r['p'][1:]):
        l = math.dist(a,b); k = 0
        while k < l:
            if (s+k) % (on+gap) < on:
                e = min(l, k+on); P = [(a[0]+(b[0]-a[0])*u/l, a[1]+(b[1]-a[1])*u/l) for u in (k,e)]
                if not near_junction(*P[0], 11) and not near_junction(*P[1], 11):
                    strip([offset_point(q,a,b,off) for q in P], half, Y['mark'], 'mark', r['big'], caps=False)
                k = e + gap
            else: k += 0.5
        s += l
for r in roads:
    if r['kind'] in ('asphalt','brick','cycle','clinker'): strip(r['p'], r['w']/2+0.26, Y['kerb'], 'kerb', r['big'], road=r)
    strip(r['p'], r['w']/2, Y[r['kind']], r['kind'], r['big'])
    if r['kind'] == 'asphalt' and r['h'] != 'service':
        if r['one']:
            for k in range(1, r['lanes']): dashes(r, -r['w']/2 + r['w']*k/r['lanes'], 3, 6, .06)
        else: dashes(r, 0, 3, 3, .06)
    if r['kind'] == 'cycle' and not r['one']: dashes(r, 0, 1.0, 2.0, .05)
    if r['t'].get('footway') == 'crossing' and r['t'].get('crossing') not in ('unmarked','traffic_signals') :
        for a,b in zip(r['p'], r['p'][1:]):
            l = math.dist(a,b); k = .3
            while k < l-.3:
                c = (a[0]+(b[0]-a[0])*k/l, a[1]+(b[1]-a[1])*k/l); strip([offset_point(c,a,b,-1.5), offset_point(c,a,b,1.5)], .25, Y['mark'], 'mark', r['big'], caps=False); k += 1.0
# Tram rails
for w in ways.values():
    t = w.get('tags', {})
    if t.get('railway') == 'tram' and t.get('tunnel') != 'yes':
        p = pts(w); big = None
        if t.get('bridge') == 'yes':
            for nme in BIG:
                s,o,_ = bridge_s(nme, *p[len(p)//2])
                if 0 < s < 1 and abs(o) < 22: big = nme
        if big: p = resample(p, 8)
        for o in (-.72, .72):
            q = [offset_point(p[i], p[max(i-1,0)], p[min(i+1,len(p)-1)], o) for i in range(len(p))]
            strip(q, .05, Y['rail'], 'rail', big, caps=False)

# ---------------------------------------------------------------- polygons for the ground
def rings_of(rel, role):
    segs = [list(ways[m['ref']]['nodes']) for m in rel['members'] if m['type']=='way' and m['role']==role and m['ref'] in ways]; out = []
    while segs:
        r = segs.pop()
        while r[0] != r[-1]:
            for k,s in enumerate(segs):
                if s[0] == r[-1]: r += s[1:]; segs.pop(k); break
                if s[-1] == r[-1]: r += s[::-1][1:]; segs.pop(k); break
            else: break
        out.append([nodes[n][:2] for n in r[:-1] if n in nodes])
    return [r for r in out if len(r) > 2]
water, islands, grass, slabs, piers, ships = [], [], [], [], [], []
for w in ways.values():
    t = w.get('tags', {}); p = pts(w)[:-1]
    if len(p) < 3 or w['nodes'][0] != w['nodes'][-1]: continue
    if t.get('natural') == 'water' and abs(area(p)) > 60 and t.get('layer','0') == '0': water.append(p)
    elif t.get('landuse') in ('grass','forest','flowerbed') or t.get('leisure') in ('park','garden'): grass.append(p)
    elif t.get('man_made') == 'bridge' and t.get('name') not in BIG: slabs.append(p)
    elif t.get('man_made') == 'pier' and any(inside_map(q) for q in p): piers.append(p)
    elif t.get('historic') == 'ship' or t.get('building') in ('houseboat','ship','boat'): ships.append(p)
for r in rels:
    if r.get('tags', {}).get('natural') == 'water': water += rings_of(r,'outer'); islands += rings_of(r,'inner')
    elif r.get('tags', {}).get('leisure') == 'park' or r.get('tags', {}).get('landuse') == 'grass': grass += rings_of(r,'outer')
for r in roads:
    if r['bridge'] and not r['big'] and r['h'] not in ('footway','path'):
        for a,b in zip(r['p'], r['p'][1:]):
            o = r['w']/2 + 1.6; l = math.dist(a,b) or 1; e = 1.0; ux,uz = (b[0]-a[0])/l*e,(b[1]-a[1])/l*e; a2=(a[0]-ux,a[1]-uz); b2=(b[0]+ux,b[1]+uz)
            slabs.append([offset_point(a2,a2,b2,o), offset_point(b2,a2,b2,o), offset_point(b2,a2,b2,-o), offset_point(a2,a2,b2,-o)])
    elif r['bridge'] and not r['big']:
        for a,b in zip(r['p'], r['p'][1:]):
            o = 1.6; slabs.append([offset_point(a,a,b,o), offset_point(b,a,b,o), offset_point(b,a,b,-o), offset_point(a,a,b,-o)])

# ---------------------------------------------------------------- a picture of what is where (2 pixels per metre)
S = 2; W, H = (MAXX-MINX)*S, (MAXZ-MINZ)*S
img = Image.new('L', (W,H), 0); dr = ImageDraw.Draw(img)
def px(p): return [((q[0]-MINX)*S, (q[1]-MINZ)*S) for q in p]
LAND, WATER, ROAD, CYCLE, HOUSE, GRASS, BRICK, DECK = range(8)
for g in grass: dr.polygon(px(g), fill=GRASS)
for w in water: dr.polygon(px(w), fill=WATER)
for i in islands: dr.polygon(px(i), fill=LAND)
for s in slabs: dr.polygon(px(s), fill=LAND)
code = dict(asphalt=ROAD, brick=BRICK, clinker=BRICK, cycle=CYCLE)
for r in sorted(roads, key=lambda r: ('path','clinker','brick','asphalt','cycle').index(r['kind'])):
    if r['kind'] in code and not r['big']:
        dr.line(px(r['p']), fill=code[r['kind']], width=max(2,int(r['w']*S)), joint='curve')
decks = {}
def cut(poly, f):
    """Keeps the part of a polygon where f(point) >= 0."""
    out = []
    for k in range(len(poly)):
        a, b = poly[k-1], poly[k]; fa, fb = f(a), f(b)
        if (fa >= 0) != (fb >= 0): u = fa/(fa-fb); out.append((a[0]+(b[0]-a[0])*u, a[1]+(b[1]-a[1])*u))
        if fb >= 0: out.append(b)
    return out
for nme,(A,B,hmax) in BIG.items():
    ring = pts(ways[OUTLINE[nme]])[:-1]; dr.polygon(px(ring), fill=DECK); L = math.dist(A,B); n = math.ceil(L/8); rails = []
    lo = min(bridge_s(nme,*q)[0] for q in ring); hi = max(bridge_s(nme,*q)[0] for q in ring); k0, k1 = math.floor(lo*n), math.ceil(hi*n)
    for k in range(k0, k1):
        band = cut(cut(ring, lambda q: bridge_s(nme,*q)[0]-k/n), lambda q: (k+1)/n-bridge_s(nme,*q)[0])
        band = [q for i,q in enumerate(band) if math.dist(q, band[i-1]) > .01]
        if len(band) < 3: continue
        t = earclip(band); tri = []
        for i in range(0,len(t),3): tri += up_tri([band[t[i+j]] for j in range(3)], t[i:i+3])
        c = band[0]; add_poly(mesh('deck', *c), [(q[0], bridge_h(nme,*q)+.002, q[1]) for q in band], (0,1,0), [(0,0)]*len(band), (255,)*4, tri)
        add_poly(mesh('concrete', *c), [(q[0], bridge_h(nme,*q)-1.5, q[1]) for q in band], (0,-1,0), [(q[0]/4,q[1]/4) for q in band], (200,)*4, [i for j in range(0,len(tri),3) for i in (tri[j],tri[j+2],tri[j+1])])
    if area(ring) < 0: ring = ring[::-1]
    edge = resample(ring + [ring[0]], 8)
    for a,b in zip(edge, edge[1:]):
        ha, hb = bridge_h(nme,*a), bridge_h(nme,*b); l = math.dist(a,b)
        if max(ha,hb) < .05 or l < .01: continue
        n3 = ((b[1]-a[1])/l, 0, -(b[0]-a[0])/l); da, db = (0 if ha < 2.4 else ha-1.5) - .3, (0 if hb < 2.4 else hb-1.5) - .3
        add_poly(mesh('concrete', *a), [(a[0],ha,a[1]),(b[0],hb,b[1]),(b[0],db,b[1]),(a[0],da,a[1])], n3, [(0,0),(l/4,0),(l/4,.5),(0,.5)], (230,)*4, [0,1,2,0,2,3])
        rails.append([round(v,2) for v in (a[0],ha,a[1],b[0],hb,b[1])])
    decks[nme] = dict(a=A, b=B, h=hmax, rails=rails)

# ---------------------------------------------------------------- buildings
STYLES = dict(oldbrick=0, postwar=1, panel=2, glass=3, stone=4, warehouse=5, dark=6, metal=7)
BY_NAME = {'Witte Huis':'stone','De Rotterdam':'glass','The Red Apple':'metal','Maastoren':'dark','De Zalmhaven':'stone','World Port Center':'glass','Montevideo':'dark','New Orleans':'stone','Hotel New York':'warehouse','Las Palmas':'stone','Wilhelminatoren':'panel'}
TINT = {'Witte Huis':(238,236,226),'The Red Apple':(196,60,48),'De Zalmhaven':(236,234,228),'De Rotterdam':(196,206,214)}
SKIP = {'Markthal Rotterdam','Blaakse Bos'}
by_bag = {}
for w in list(ways.values()) + rels:
    t = w.get('tags', {})
    if 'building' in t and 'ref:bag' in t: by_bag[t['ref:bag'].lstrip('0')] = t
walls = []; kept = 0; info = []; skipped = []
for f in sorted(glob.glob(DATA + '/bagp/*.json')):
    j = json.load(open(f, encoding='utf8')); sc = j['metadata']['transform']['scale']; tr = j['metadata']['transform']['translate']
    for ft in j['features']:
        V = [(v[0]*sc[0]+tr[0]-X0, v[2]*sc[2]+tr[2], -(v[1]*sc[1]+tr[1]-Y0)) for v in ft['vertices']]
        main = next(o for o in ft['CityObjects'].values() if o['type']=='Building'); a = main['attributes']
        bid = a['identificatie'].split('.')[-1].lstrip('0'); t = by_bag.get(bid, {}); name = t.get('name','')
        g0 = a.get('b3_h_maaiveld') or 0; hmax = (a.get('b3_h_dak_max') or 6) - g0; year = a.get('oorspronkelijkbouwjaar') or 1960
        if name in SKIP or t.get('building') in ('roof',) or t.get('layer','0').startswith('-') or hmax < 2: skipped.append((name,round(hmax,1))); continue
        r = random.Random(bid)
        foot = [V[i] for i in range(len(V))]; cx = sum(v[0] for v in foot)/len(foot); cz = sum(v[2] for v in foot)/len(foot)
        if not inside_map((cx,cz)): continue
        ar = a.get('b3_opp_grond') or 100
        if name in BY_NAME: st = BY_NAME[name]
        elif year < 1945: st = 'warehouse' if ar > 900 else ('oldbrick' if r.random() < .85 else 'stone')
        elif year < 1972: st = 'panel' if hmax > 26 else ('postwar' if r.random() < .8 else 'stone')
        elif year < 1996: st = 'glass' if hmax > 45 and r.random() < .5 else r.choice(['panel','postwar','oldbrick','panel'])
        else: st = r.choice(['glass','stone','dark','glass']) if hmax > 32 else r.choice(['dark','oldbrick','stone','metal','postwar'])
        base = {'oldbrick':[(255,240,230),(225,195,180),(200,180,175),(245,215,190)],'postwar':[(255,250,240),(235,225,205),(220,215,210)],'panel':[(250,250,250),(225,228,225),(240,232,215)],'glass':[(235,245,250),(200,225,225),(215,215,230)],'stone':[(255,250,240),(235,230,220),(225,225,228)],'warehouse':[(245,225,210),(215,190,175)],'dark':[(250,245,240),(215,210,215)],'metal':[(235,240,245),(200,215,220),(240,215,200)]}[st]
        tint = TINT.get(name) or r.choice(base); tint = tuple(int(c*r.uniform(.93,1.0)) for c in tint); L0 = STYLES[st]*3
        fl = {'oldbrick':3.5,'warehouse':3.8,'glass':3.5}.get(st, 3.1); nfl = max(1, round(hmax/fl)); fl = min(max(hmax/nfl, 2.6), 4.4); bay = {'glass':2.4,'warehouse':3.2,'panel':3.0}.get(st, 2.7)
        for o in ft['CityObjects'].values():
            for g in o.get('geometry', []):
                if g['type'] != 'Solid' or g['lod'] != '2.2': continue
                for sh, vals in zip(g['boundaries'], g['semantics']['values']):
                    for surf, sv in zip(sh, vals):
                        ty = g['semantics']['surfaces'][sv]['type'] if sv is not None else 'WallSurface'
                        if ty == 'GroundSurface':
                            for k,ring in enumerate(surf):
                                q = [(V[i][0],V[i][2]) for i in ring]
                                if k == 0 and len(q) > 2: dr.polygon(px(q), fill=HOUSE)
                            continue
                        rings = [[(V[i][0], max(V[i][1]-g0, -.4), V[i][2]) for i in ring] for ring in surf]; P = rings[0]
                        nx=ny=nz=0
                        for k in range(len(P)):
                            p1,p2 = P[k-1],P[k]; nx += (p1[1]-p2[1])*(p1[2]+p2[2]); ny += (p1[2]-p2[2])*(p1[0]+p2[0]); nz += (p1[0]-p2[0])*(p1[1]+p2[1])
                        l = math.sqrt(nx*nx+ny*ny+nz*nz)
                        if l < 1e-4: continue
                        n = (nx/l,ny/l,nz/l)
                        if ty == 'WallSurface' or abs(n[1]) < .15:
                            hl = math.hypot(n[0],n[2]) or 1; ax = (n[2]/hl, -n[0]/hl)     # along the wall, left to right seen from outside
                            us = [q[0]*ax[0]+q[2]*ax[1] for rg in rings for q in rg]; u0 = min(us); wl = max(us)-u0
                            blank = wl < 2.0; nb = max(1, round(wl/bay)); k = nb/wl if wl > .01 else 1; r.randint(0,3); uo = bay_count % 128; bay_count += nb   # Counting on around the corner: shops do not repeat.
                            if blank: k = 1/3.0
                            proj = [[((q[0]*ax[0]+q[2]*ax[1]-u0), q[1]) for q in rg] for rg in rings]
                            lay = L0 + (2 if blank else 0); uvf = lambda q, k=k: (uo+q[0]*k, q[1]/fl); col = tint + (lay,); kind = 'wall'
                            if wl > 4 and min(q[1] for q in P) < .3 and max(q[1] for q in P) > 2.8:
                                mx = sum(q[0] for q in P)/len(P); lowx = [q for q in P if q[1] < .4]
                                mx = (max(q[0] for q in P)+min(q[0] for q in P))/2; mz = (max(q[2] for q in P)+min(q[2] for q in P))/2
                                walls.append((mx,mz,n[0]/hl,n[2]/hl,wl,max(q[1] for q in P)))
                        else:
                            slope = n[1] < .96
                            if slope:
                                hl = math.hypot(n[0],n[2]) or 1; ax = (n[2]/hl,-n[0]/hl)
                                proj = [[(q[0]*ax[0]+q[2]*ax[1], q[1]/max(.2,math.sqrt(1-n[1]*n[1]))) for q in rg] for rg in rings]
                            else: proj = [[(q[0],q[2]) for q in rg] for rg in rings]
                            uvf = lambda q: (q[0]/4, q[1]/4); shade = r.randint(200,255); col = (shade,shade,shade, 1 if slope and hmax < 30 else 0); kind = 'roof'
                        if len(rings) > 1:
                            flat = bridge_holes(proj); look = {}
                            for rg,pr in zip(rings,proj):
                                for q,s in zip(rg,pr): look[s] = q
                            P3 = [look[s] for s in flat]; P2 = flat
                        else: P3, P2 = P, proj[0]
                        tri = earclip(P2); m = mesh(kind, cx, cz); fixed = []
                        for k in range(0,len(tri),3):
                            A,B,C = (P3[tri[k+q]] for q in range(3)); e1=[B[q]-A[q] for q in range(3)]; e2=[C[q]-A[q] for q in range(3)]
                            cr = (e1[1]*e2[2]-e1[2]*e2[1], e1[2]*e2[0]-e1[0]*e2[2], e1[0]*e2[1]-e1[1]*e2[0])
                            fixed += [tri[k],tri[k+2],tri[k+1]] if cr[0]*n[0]+cr[1]*n[1]+cr[2]*n[2] > 0 else tri[k:k+3]
                        add_poly(m, P3, n, [uvf(q) for q in P2], col, fixed)
        kept += 1; info.append((round(cx),round(cz),round(hmax),name))
# Simple blocks just outside the map, so the city does not suddenly stop.
def box(cx, cz, w, dd, h, yaw, tint, lay):
    c, s_ = math.cos(yaw), math.sin(yaw); q = [(cx+a*c-b*s_, cz+a*s_+b*c) for a,b in ((-w,-dd),(w,-dd),(w,dd),(-w,dd))]; m = mesh('wall', cx, cz); fl = 3.3
    for i in range(4):
        a,b = q[i],q[(i+1)%4]; l = math.dist(a,b); nb = max(1,round(l/2.8))
        add_poly(m, [(a[0],h,a[1]),(b[0],h,b[1]),(b[0],0,b[1]),(a[0],0,a[1])], ((b[1]-a[1])/l,0,-(b[0]-a[0])/l), [(nb,h/fl),(0,h/fl),(0,0),(nb,0)], tint+(lay,), [0,1,2,0,2,3])
    add_poly(mesh('roof', cx, cz), [(p_[0],h,p_[1]) for p_ in q], (0,1,0), [(p_[0]/4,p_[1]/4) for p_ in q], (225,225,225,0), up_tri(q))
g0_ = np.array(img); fr = random.Random(4); extra = 0
for gx in range(MINX-190, MAXX+191, 38):
    for gz in range(MINZ-190, MAXZ+191, 38):
        if MINX-16 < gx < MAXX+16 and MINZ-16 < gz < MAXZ+16: continue
        ex, ez = min(max(gx,MINX+1),MAXX-2), min(max(gz,MINZ+1),MAXZ-2)
        near = g0_[max(0,int((ez-MINZ)*S)-24):int((ez-MINZ)*S)+24, max(0,int((ex-MINX)*S)-24):int((ex-MINX)*S)+24]
        if (near == WATER).mean() > .15: continue
        c_ = fr.choice([(235,215,200),(215,195,185),(230,228,220),(205,212,215)]); extra += 1
        box(gx+fr.uniform(-4,4), gz+fr.uniform(-4,4), fr.uniform(9,16), fr.uniform(9,16), fr.choice([10,12,14,17,22,34]), fr.choice([.3,.3,-.1]), c_, fr.choice([0,3,6,12,18]))
print('buildings', kept, 'filler', extra, 'skipped', len(skipped), 'walls', len(walls))
grid = np.array(img)
def at(x, z):
    i,k = int((x-MINX)*S), int((z-MINZ)*S); return int(grid[k,i]) if 0 <= i < W and 0 <= k < H else WATER
def clear(x, z, r, ok=(LAND,)):
    return all(at(x+a*r, z+b*r) in ok for a in (-1,0,1) for b in (-1,0,1))

# ---------------------------------------------------------------- things standing around
trees = []
for x,z,t in nodes.values():
    if t.get('natural') == 'tree' and inside_map((x,z)) and clear(x,z,.4,(LAND,GRASS)): trees.append((round(x,2),round(z,2),round(rng.uniform(.75,1.25),2),round(rng.uniform(0,6.28),2)))
tg = {}
for q in trees: tg.setdefault((int(q[0]//4),int(q[1]//4)),[]).append(q)
def tree_near(x,z,r): return any(math.dist((x,z),q[:2]) < r for a in (-1,0,1) for b in (-1,0,1) for q in tg.get((int(x//4)+a,int(z//4)+b),[]))
def nearest_road(x, z, names=False, kinds=None, reach=60):
    best = (1e9,None,None)
    for r in rgrid(x,z,reach):
        if (names and not r['name']) or (kinds and r['kind'] not in kinds): continue
        for a,b in zip(r['p'], r['p'][1:]):
            dx,dz = b[0]-a[0],b[1]-a[1]; l2 = dx*dx+dz*dz or 1; u = max(0,min(1,((x-a[0])*dx+(z-a[1])*dz)/l2)); q = (a[0]+dx*u,a[1]+dz*u); D = math.dist((x,z),q)
            if D < best[0]: best = (D,r,(q,(dx/math.sqrt(l2),dz/math.sqrt(l2))))
    return best
RG = {}
for r in roads:
    cells = set()
    for q in resample(r['p'], 20): cells.add((int(q[0]//40),int(q[1]//40)))
    for c in cells: RG.setdefault(c,[]).append(r)
def rgrid(x,z,reach):
    k = max(1, math.ceil(reach/40)); seen = {}
    for a in range(-k,k+1):
        for b in range(-k,k+1):
            for r in RG.get((int(x//40)+a,int(z//40)+b),[]): seen[id(r)] = r
    return seen.values()
lamps = []
def add_lamp(x, z):
    D,r,q = nearest_road(x,z,kinds=('asphalt','brick','cycle'),reach=30)
    yaw = math.atan2(q[0][0]-x, q[0][1]-z) if r else 0; y = 0
    for nme in BIG:
        s,o,_ = bridge_s(nme,x,z)
        if 0<s<1 and at(x,z) == DECK: y = bridge_h(nme,x,z)
    lamps.append((round(x,2),round(y,2),round(z,2),round(yaw,2)))
for x,z,t in nodes.values():
    if t.get('highway') == 'street_lamp' and inside_map((x,z)) and at(x,z) not in (HOUSE,WATER,ROAD): add_lamp(x,z)
lg = {}
for l in lamps: lg.setdefault((int(l[0]//25),int(l[2]//25)),[]).append(l)
cars, bikes, sidewalks, hoops, sheds = [], [], [], [], []
taken = {}
def free(x,z,r):
    k = (int(x//5),int(z//5)); return not any(math.dist((x,z),q) < r for a in (-1,0,1) for b in (-1,0,1) for q in taken.get((k[0]+a,k[1]+b),[]))
def take(x,z): taken.setdefault((int(x//5),int(z//5)),[]).append((x,z))
for r in roads:
    if r['big'] or r['bridge']: continue
    if r['h'] in ('residential','tertiary','unclassified','secondary','living_street','primary'):
        p = r['p']; pos = 0
        for a,b in zip(p,p[1:]):
            l = math.dist(a,b); yaw = math.atan2(-(b[0]-a[0]), -(b[1]-a[1])); k = 4.0
            while k < l-4:
                c = (a[0]+(b[0]-a[0])*k/l, a[1]+(b[1]-a[1])*k/l)
                for side in (-1,1):
                    q = offset_point(c,a,b,side*(r['w']/2+1.15)); f=((b[0]-a[0])/l,(b[1]-a[1])/l)
                    if r['h'] in ('residential','living_street','unclassified') and rng.random() < .62 and not near_junction(*q,9) and free(*q,5.2) and not tree_near(*q,2.0) and inside_map(q,5) \
                       and all(clear(q[0]+f[0]*o,q[1]+f[1]*o,.9) for o in (-2.1,0,2.1)): cars.append((round(q[0],2),round(q[1],2),round(yaw + (math.pi if side>0 else 0),3),rng.randrange(8))); take(*q)
                    q = offset_point(c,a,b,side*(r['w']/2+.7))
                    if int((pos+k)//31) != int((pos+k-5.6)//31) and side == (1 if int((pos+k)//31)%2 else -1) and clear(*q,.3) and free(*q,2.6) and not lg.get((int(q[0]//25),int(q[1]//25))): add_lamp(*q); take(*q)
                k += 5.6
            pos += l
        for side in (-1,1):
            run = []
            for a,b in zip(p,p[1:]):
                l = math.dist(a,b); n = max(1,int(l//3))
                for i in range(n):
                    c = (a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n); q = offset_point(c,a,b,side*(r['w']/2+3.1))
                    if clear(*q,.35) and inside_map(q,5) and not tree_near(*q,.7): run.append((round(q[0],2),round(q[1],2)))
                    else:
                        if len(run) > 7: sidewalks.append(run)
                        run = []
            if len(run) > 7: sidewalks.append(run)
    if r['h'] in ('footway','pedestrian') and not r['bridge']:
        run = [(round(q[0],2),round(q[1],2)) for q in resample(r['p'],3)]
        if len(run) > 7 and all(at(*q) not in (HOUSE,WATER) and inside_map(q,5) for q in run): sidewalks.append(run)
for x,z,t in nodes.values():
    if t.get('amenity') == 'bicycle_parking' and inside_map((x,z),5):
        D,r,q = nearest_road(x,z,reach=30); u = q[1] if r else (1,0); before = len(bikes)
        for k in range(-4,5):
            c = (x+u[0]*k*.62, z+u[1]*k*.62)
            if rng.random() < .8 and clear(*c,.5,(LAND,GRASS)) and free(*c,.5): bikes.append((round(c[0],2),round(c[1],2),round(math.atan2(-u[1],u[0])+rng.uniform(-.1,.1)+math.pi/2*0,3),rng.randrange(6))); take(*c)
        if t.get('bicycle_parking') == 'shed': del bikes[before:]; sheds.append((round(x,2),round(z,2),round(math.atan2(u[0],u[1]),3)))
        else: hoops += [b[:3] for b in bikes[before:]]
for x,z,nx,nz,wl,h in walls:
    if rng.random() < .16:
        for k in range(rng.randint(1,4)):
            c = (x+nx*.55-nz*k*.7, z+nz*.55+nx*k*.7)
            if clear(*c,.3) and free(*c,.6) and len(bikes) < 1500: bikes.append((round(c[0],2),round(c[1],2),round(math.atan2(nx,nz)+math.pi/2+rng.uniform(-.15,.15),3),rng.randrange(6))); take(*c)

# ---------------------------------------------------------------- kapsalon shops and customers, against real walls
def good_wall(w, minlen):
    x,z,nx,nz,wl,h = w
    return wl >= minlen and h > 3 and all(clear(x+nx*k, z+nz*k, .5) for k in (1,2,3)) and not tree_near(x+nx*2,z+nz*2,1.8) and free(x+nx*2,z+nz*2,2.4)
shops = []
for want,(sx,sz) in {'Witte de Withstraat':(-560,-330),'Wilhelminaplein':(480,560),'Oude Haven':(440,-760),'Vasteland':(-250,-60)}.items():
    c = sorted((w for w in walls if good_wall(w,7) and math.dist(w[:2],(sx,sz)) < 260), key=lambda w: math.dist(w[:2],(sx,sz)))
    for w in c:
        D,r,q = nearest_road(w[0]+w[2]*4,w[1]+w[3]*4,reach=30,kinds=('asphalt','brick','clinker','cycle'))
        if r and D < 9:
            nm = nearest_road(w[0]+w[2]*4,w[1]+w[3]*4,names=True)[1]
            shops.append(dict(x=round(w[0],2),z=round(w[1],2),nx=round(w[2],4),nz=round(w[3],4),wall=round(w[4],1),street=nm['name'] if nm else want)); break
customers = []; ws = list(walls); rng.shuffle(ws)
for w in ws:
    if len(customers) >= 48: break
    q = (w[0]+w[2]*1.7, w[1]+w[3]*1.7)
    if not good_wall(w,4) or not inside_map(q,60) or any(math.dist(q,(c['x'],c['z'])) < 120 for c in customers) or any(math.dist(q,(s['x'],s['z'])) < 60 for s in shops): continue
    D,r,_ = nearest_road(*q, names=True, kinds=('asphalt','brick','clinker','cycle'), reach=30)
    if r and D < 9: customers.append(dict(x=round(q[0],2),z=round(q[1],2),nx=round(w[2],4),nz=round(w[3],4),street=r['name']))

whole, sidewalks = sidewalks, []             # Cut the walks where they cross a house, water or a big bridge.
for run in whole:
    part = [run[0]]
    for a,b in zip(run,run[1:]):
        if any(at(a[0]+(b[0]-a[0])*u/4, a[1]+(b[1]-a[1])*u/4) in (HOUSE,WATER,DECK) for u in range(5)):
            if len(part) > 7: sidewalks.append(part)
            part = []
        part.append(b)
    if len(part) > 7: sidewalks.append(part)
for nme, e in decks.items():                 # People also walk over the big bridges, close to the railing.
    run = []
    for a in e['rails']:
        l = math.dist((a[0],a[2]),(a[3],a[5])); q = ((a[0]+a[3])/2-(a[5]-a[2])/l*1.3, (a[2]+a[5])/2+(a[3]-a[0])/l*1.3) if l > 1 else None
        if q and at(*q) not in (WATER,HOUSE) and (not run or math.dist(q,run[-1]) < 12): run.append((round(q[0],2),round(q[1],2)))
        else:
            if len(run) > 7: sidewalks.append(run); print('bridge walk', nme, len(run), run[0], run[-1])
            run = []
    if len(run) > 7: sidewalks.append(run); print('bridge walk', nme, len(run), run[0], run[-1])

# ---------------------------------------------------------------- street names and safe places to put the bike
names, spots = [], []
for r in roads:
    if r['kind'] == 'path': continue
    ni = -1
    if r['name']:
        if r['name'] not in names: names.append(r['name'])
        ni = names.index(r['name'])
    middle = r['p'][len(r['p'])//2]; other = None if r['name'] else nearest_road(*middle, names=True)[1]
    if other:                                # A path without a name borrows the name of the street next to it.
        if other['name'] not in names: names.append(other['name'])
        ni = names.index(other['name'])
    q = resample(r['p'], 9)
    for a,b in zip(q,q[1:]):
        if not inside_map(a,12): continue
        big = r['big']; u = at(*a)
        if u in (HOUSE,WATER) or (u == DECK and not big): continue
        off = r['w']/2-1.0 if r['kind'] == 'asphalt' else 0
        c = offset_point(a,a,b,off)
        spots.append((round(c[0],1),round(bridge_h(big,*a) if big else 0,2),round(c[1],1),round(math.atan2(-(b[0]-a[0]),-(b[1]-a[1])),2),ni,1 if r['kind'] in ('cycle','brick','clinker') or r['h'] in ('residential','tertiary','secondary') else 0))

# ---------------------------------------------------------------- tram stops, at the real platforms
stops = []; tracks = [pts(w) for w in ways.values() if w.get('tags',{}).get('railway') == 'tram' and w['tags'].get('tunnel') != 'yes']
def on_line(p, a, b):
    dx,dz = b[0]-a[0],b[1]-a[1]; u = max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dz)/(dx*dx+dz*dz or 1))); return (a[0]+dx*u,a[1]+dz*u)
for w in ways.values():
    t = w.get('tags', {})
    if t.get('railway') != 'platform' or t.get('layer') == '-2': continue
    p = np.array(pts(w)); m = p.mean(0); u = np.linalg.svd(p-m)[2][0]; far = (p-m)@u; m = m+u*(far.max()+far.min())/2; long = far.max()-far.min()
    if long < 20 or not inside_map(m,15): continue
    q = min((on_line(m,a,b) for k in tracks for a,b in zip(k,k[1:])), key=lambda q: math.dist(q,m)); n = np.array([-u[1],u[0]]); n = n if (m-q)@n > 0 else -n
    m = np.array(q)+n*((m-np.array(q))@n) if math.dist(q,m) < 4 else m; road = nearest_road(*m, names=True)[1]
    stops.append(dict(name=t.get('name') or (road['name'] if road else 'Rotterdam'),x=round(float(m[0]),2),z=round(float(m[1]),2),nx=round(float(n[0]),4),nz=round(float(n[1]),4),long=round(float(long),1)))

# ---------------------------------------------------------------- landmarks that build_city.gd models by hand
marks = {}
for w in ways.values():
    t = w.get('tags', {})
    if t.get('name') in ('Markthal Rotterdam','Markthal') and 'building' in t: marks['markthal'] = [[round(c,2) for c in q] for q in pts(w)[:-1]]
# Cube Houses: each is drawn as a hexagon of three or more pieces around one shared middle point.
corner = {}
for w in ways.values():
    if 'building:part' in w.get('tags', {}):
        q = pts(w)[:-1]; m = (sum(a for a,b in q)/len(q), sum(b for a,b in q)/len(q))
        if 350 < m[0] < 460 and -910 < m[1] < -795 and w['tags'].get('height') == '20':
            for v in q: corner.setdefault((round(v[0],1),round(v[1],1)), []).append(q)
marks['cubes'] = []
for v, parts in corner.items():
    ring = [q for part in parts for q in part if 5.4 < math.dist(q, v) < 7.0]
    turns = {round((math.atan2(q[1]-v[1], q[0]-v[0]) % (math.pi/3))/(math.pi/3), 1) % 1 for q in ring}; ways6 = {round(math.atan2(q[1]-v[1], q[0]-v[0])/(math.pi/3), 0) % 6 for q in ring}
    if len(parts) >= 3 and len(ways6) >= 5 and len(turns) <= 2 and all(math.dist(v, c[:2]) > 4 for c in marks['cubes']):
        q = max(ring, key=lambda q: math.dist(q, v)); marks['cubes'].append((v[0], v[1], round(math.atan2(q[1]-v[1], q[0]-v[0]), 3)))
marks['cubes'] = [c[:3] for c in marks['cubes']]; print('cubes', len(marks['cubes']), marks['cubes'][:5])
# ---------------------------------------------------------------- write everything
small = Image.fromarray(grid).resize((W//S,H//S), Image.NEAREST); small.save(OUT+'/surface.png')
col = np.array([(38,34,30),(24,38,44),(150,112,46),(196,120,52),(74,64,52),(44,52,36),(112,88,50),(150,112,46)],np.uint8)
Image.fromarray(col[grid]).resize((W//S,H//S), Image.LANCZOS).save(OUT+'/map.png')
head = []; blob = bytearray()
for (k,cx,cz),m in sorted(meshes.items()):
    ox,oz = (cx+.5)*CHUNK,(cz+.5)*CHUNK; v = np.array(m.v,np.float32); v[:,0] -= ox; v[:,2] -= oz
    parts = [v, np.array(m.n,np.float32), np.array(m.uv,np.float32), np.array(m.c,np.uint8).astype(np.float32)/255, np.array(m.i,np.int32)]
    head.append(dict(kind=k,x=ox,z=oz,at=len(blob),nv=len(m.v),ni=len(m.i)))
    for q in parts: blob += q.tobytes()
open(OUT+'/meshes.bin','wb').write(blob)
# No parked car or bicycle stands where people walk.
steps = np.array([q for w in sidewalks for a,b in zip(w,w[1:]) for q in ((a[0]+(b[0]-a[0])*k/6,a[1]+(b[1]-a[1])*k/6) for k in range(6))])
def in_the_way(c, long=2.4, wide=1.85): d = steps[(np.abs(steps-c[:2]) < 4).all(1)]-c[:2]; f = np.array((math.sin(c[2]),math.cos(c[2]))); return bool(((np.abs(d@f) < long) & (np.abs(d@(f[1],-f[0])) < wide)).any())
cars = [c for c in cars if not in_the_way(c)]; blocked = {b[:3] for b in bikes if in_the_way(b, 1.2, .7)}; bikes = [b for b in bikes if b[:3] not in blocked]; hoops = [h for h in hoops if tuple(h[:3]) not in blocked]
rr = lambda ps: [[round(c,2) for q in p for c in q] for p in ps]
json.dump(dict(chunk=CHUNK,bounds=[MINX,MAXX,MINZ,MAXZ],meshes=head,water=rr(water),islands=rr(islands),grass=rr(grass),slabs=rr(slabs),piers=rr(piers),ships=rr(ships),decks=decks,
    trees=trees,lamps=lamps,cars=cars,bikes=bikes,sidewalks=rr(sidewalks),shops=shops,marks=marks,customers=customers,names=names,spots=spots,stops=stops,hoops=hoops,sheds=sheds,tracks=rr(tracks)), open(OUT+'/city.json','w',encoding='utf8'), ensure_ascii=False)
print(dict(verts=sum(h['nv'] for h in head),tris=sum(h['ni'] for h in head)//3,meshes=len(head),mb=len(blob)//2**20,roads=len(roads),water=len(water),isl=len(islands),grass=len(grass),slabs=len(slabs),ships=len(ships),trees=len(trees),lamps=len(lamps),cars=len(cars),bikes=len(bikes),walks=len(sidewalks),spots=len(spots),names=len(names),cust=len(customers)))
print(shops); print([c['street'] for c in customers][:20]); print(skipped[:20]); print(sorted(info,key=lambda i:-i[2])[:16])
