"""Fetches the realistic people for this game: Microsoft Rocketbox (MIT licence), from GitHub.
Every file is checked against the hash in GitHub's own list. The pictures are made smaller at once,
because the originals are 1.4 GB. What is already there is skipped.
Usage: python get_people.py <folder to write to>, and then build_people.gd (see README)."""
import sys, os, io, json, hashlib, time, urllib.request as web, urllib.parse as text
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
OUT = sys.argv[1]; REPO = 'microsoft/Microsoft-Rocketbox'
LOOKS = """
    Male_Adult_04 Male_Adult_20 Female_Adult_04 Male_Adult_07 Female_Adult_14 Male_Adult_18
    Female_Adult_07 Male_Adult_12 Female_Adult_06 Male_Adult_03 Female_Adult_09 Male_Adult_17
    Business_Female_01 Male_Adult_05 Female_Adult_11 Male_Adult_10 Female_Adult_05 Male_Adult_02
    Delivery_Male_01 Male_Adult_13 Chef_Female_01""".split()
MOVES = """
    all_animations_max_motextr_xy/m_walk_neutral all_animations_max_motextr_xy/m_walk_slow_01
    all_animations_max_motextr_xy/m_walk_stroll_01 all_animations_max_motextr_xy/f_walk_neutral
    all_animations_max_motextr_xy/f_walk_slow_01 all_animations_max_motextr_xy/f_walk_stroll_01
    all_animations_max_motextr_static/m_idle_neutral_01
    all_animations_max_motextr_static/m_cell_phone_textmessage
    all_animations_max_motextr_static/m_umbrella_idle_01
    all_animations_max_motextr_static/m_gestic_talk_neutral_01
    all_animations_max_motextr_static/f_idle_neutral_02
    all_animations_max_motextr_static/f_cell_phone_textmessage
    all_animations_max_motextr_static/f_umbrella_idle_01
    all_animations_max_motextr_static/f_gestic_talk_neutral_01""".split()
def fetch(url, wait=120):
    for attempt in range(3):
        try: return web.urlopen(web.Request(url, headers={'User-Agent': 'hobby-script/1.0'}), timeout=wait).read()
        except OSError as problem: last = problem; time.sleep(2)
    raise last
os.makedirs(OUT, exist_ok=True); listing = f'{OUT}/tree.json'
if not os.path.exists(listing): open(listing, 'wb').write(fetch(f'https://api.github.com/repos/{REPO}/git/trees/master?recursive=1'))
FILES = {f['path']: f['sha'] for f in json.load(open(listing))['tree'] if f['type'] == 'blob'}
def original(path):
    data = fetch(f'https://raw.githubusercontent.com/{REPO}/master/' + text.quote(path))
    assert hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest() == FILES[path], 'damaged: ' + path
    return data
def keep(path):
    to = f'{OUT}/{path}'
    if os.path.exists(to): return 0
    data = original(path); os.makedirs(os.path.dirname(to), exist_ok=True); open(to, 'wb').write(data); return 1
def picture(job):
    path, to = job
    if os.path.exists(to): return 0
    im = Image.open(io.BytesIO(original(path))).convert('RGBA' if 'opacity' in path else 'RGB')
    size = 2048 if path.endswith(('body_color.tga', 'body_normal.tga', 'head_color.tga')) else 1024
    if im.width > size: im = im.resize((size, size), Image.LANCZOS)
    os.makedirs(os.path.dirname(to), exist_ok=True); im.save(to, quality=90, method=4); return 1
wanted = ['LICENSE.md'] + ['Assets/Animations/%s.max.fbx' % m for m in MOVES]; pictures = []
for look in LOOKS:
    for path in FILES:
        if path.startswith('Assets/Avatars/') and path.split('/')[3] == look:
            if path.endswith(look + '.fbx'): wanted.append(path)
            if path.endswith('.tga') and 'specular' not in path: pictures.append((path, f"{OUT}/small/{look}/{'_'.join(path.split('/')[-1][:-4].split('_')[1:])}.webp"))
with ThreadPoolExecutor(3) as several: print('new files:', sum(several.map(keep, wanted)), 'of', len(wanted), ', new pictures:', sum(several.map(picture, pictures)), 'of', len(pictures))
