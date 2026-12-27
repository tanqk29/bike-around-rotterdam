"""Fetches the photos for streets, walls, bark and the evening sky: Poly Haven (CC0, free for everything).
20 files, 25 MB. Every file is checked against the checksum that Poly Haven gives.
Usage: python get_photos.py <folder to write to>, and then photos.py (see README)."""
import sys, os, json, hashlib, urllib.request as web
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); size = 0; todo = []
def fetch(url): return web.urlopen(web.Request(url, headers={'User-Agent': 'hobby-script/1.0'}), timeout=60).read()
def files(name): return json.loads(fetch('https://api.polyhaven.com/files/' + name))
for sky in ('venice_sunset', 'hansaplatz'): todo.append(files(sky)['hdri']['2k']['hdr'])
for surface in ('red_brick', 'cracked_concrete_wall', 'herringbone_pavement', 'pavement_04', 'asphalt_01', 'bark_brown_02'):
    all_kinds = files(surface); todo += [all_kinds[kind]['1k']['jpg'] for kind in ('Diffuse', 'nor_gl', 'Rough')]
for file in todo:
    assert file['url'].startswith('https://dl.polyhaven.org/'), file['url']
    data = fetch(file['url']); name = file['url'].split('/')[-1]; assert hashlib.md5(data).hexdigest() == file['md5'], 'damaged: ' + name
    open(f'{OUT}/{name}', 'wb').write(data); size += len(data)
print(len(todo), 'files,', round(size / 1e6, 1), 'MB, all checksums right')
