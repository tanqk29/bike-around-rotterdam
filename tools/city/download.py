"""Step 0: fetches open data about Rotterdam. Usage: python download.py <data folder>
Streets, trees, lamps: OpenStreetMap (ODbL). Buildings: 3D BAG by TU Delft and 3DGI (CC BY 4.0)."""
import concurrent.futures as cf, gzip, json, os, sys, time, urllib.parse, urllib.request
from rd import rd
D = sys.argv[1]; os.makedirs(D + '/bagp', exist_ok=True); UA = {'User-Agent': 'map-fetch/1.0', 'Accept-Encoding': 'gzip'}
S, W, N, E = 51.9030, 4.4730, 51.9225, 4.4985
def fetch(url, data=None):
    for k in range(3):
        try:
            r = urllib.request.urlopen(urllib.request.Request(url, data, UA), timeout=55); b = r.read()
            return gzip.decompress(b) if r.headers.get('Content-Encoding') == 'gzip' else b
        except Exception as e: err = e; time.sleep(2)
    raise err
Q = f"""[out:json][timeout:55][bbox:{S},{W},{N},{E}];(way[building];relation[building];way["building:part"];way[highway];way[natural=water];relation[natural=water];way[waterway];way[leisure];way[landuse];way[railway];node[natural=tree];node[highway=street_lamp];node[amenity=bicycle_parking];node[tourism];way[tourism];node[historic];way[historic];way[man_made];);out body;>;out skel qt;"""
def osm(): open(D + '/osm.json', 'wb').write(fetch('https://overpass-api.de/api/interpreter', urllib.parse.urlencode({'data': Q}).encode())); return 'osm'
a, b = rd(S, W), rd(N, E); BB = f"{a[0]:.0f},{a[1]:.0f},{b[0]:.0f},{b[1]:.0f}"
def bag(o): open(f'{D}/bagp/{o}.json', 'wb').write(fetch(f'https://archive.3dbag.nl/v20250903/api/features/collections/pand/items?bbox={BB}&limit=100&offset={o}')); return o
with cf.ThreadPoolExecutor(4) as ex:
    f = ex.submit(osm); bag(1); n = json.load(open(f'{D}/bagp/1.json', encoding='utf8'))['numberMatched']
    print(n, 'buildings', len(list(ex.map(bag, range(101, n+1, 100)))) + 1, 'pages', f.result(), os.path.getsize(D + '/osm.json'))
