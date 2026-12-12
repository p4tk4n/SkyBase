#!/usr/bin/env python3
"""Builds SkyBase's data + icons.
Inputs : NEU-REPO items (MIT), FurfSky Reborn pack (decoded from .cats), vanilla MC textures.
Outputs: assets/data/items.json, assets/icons/<ID>.png, assets/vanilla/<name>.png
"""
import json, glob, os, re, io, base64, sys, shutil, urllib.request, concurrent.futures as cf
sys.path.insert(0, os.path.dirname(__file__))
import resolve_pack_icons as R
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
NEU = glob.glob('/home/claude/neu/*/items')[0]
VANILLA_TREE = '/tmp/tree.json'
VANILLA_RAW = 'https://raw.githubusercontent.com/InventivetalentDev/minecraft-assets/1.21.4/assets/minecraft/textures/'
OUT_DATA = f'{ROOT}/assets/data'; OUT_ICONS = f'{ROOT}/assets/icons'; OUT_VAN = f'{ROOT}/assets/vanilla'
for d in (OUT_DATA, OUT_ICONS, OUT_VAN):
    shutil.rmtree(d, ignore_errors=True); os.makedirs(d)

CODE = re.compile('§.')
def plain(s): return CODE.sub('', s or '')
RARITIES = ['VERY SPECIAL','SPECIAL','UNCOMMON','COMMON','RARE','EPIC','LEGENDARY','MYTHIC','DIVINE','ULTIMATE','SUPREME']
RX = re.compile(r'\b(' + '|'.join(RARITIES) + r')\b\s*(.*)$')
COLOR_RARITY = {'f':'COMMON','a':'UNCOMMON','9':'RARE','5':'EPIC','6':'LEGENDARY','d':'MYTHIC','b':'DIVINE','c':'SPECIAL','4':'VERY SPECIAL'}

# ---------- load NEU ----------
raw = {}
for f in glob.glob(NEU + '/*.json'):
    try: d = json.load(open(f, encoding='utf-8'))
    except Exception: continue
    raw[d['internalname']] = d

def is_entity(k, d):
    if 'x' in d or any(r.get('type') == 'drops' for r in d.get('recipes', []) or []): return True
    return bool(re.search(r'_(NPC|MONSTER|BOSS|ANIMAL|MOB|SLAYER)$', k))

# ---------- parsing ----------
def parse_pair(s):
    if isinstance(s, (int, float)): return None
    i, _, q = str(s).rpartition(':')
    if not i: return [str(s), 1]
    try: qty = float(q)
    except ValueError: return [str(s), 1]
    return [i, int(qty) if qty == int(qty) else qty]

def agg(pairs):
    out = {}
    for p in pairs:
        if not p: continue
        out[p[0]] = out.get(p[0], 0) + p[1]
    return [[k, v] for k, v in out.items()]

GRID = ['A1','A2','A3','B1','B2','B3','C1','C2','C3']
def parse_grid(r):
    cells = [str(r.get(k, '') or '') for k in GRID]
    return cells, agg([parse_pair(c) for c in cells if c])

def norm_recipes(d):
    out = []
    for r in d.get('recipes', []) or []:
        t = r.get('type')
        if t == 'crafting':
            cells, inp = parse_grid(r)
            out.append({'t': 'crafting', 'grid': cells, 'in': inp, 'n': r.get('count', 1)})
        elif t == 'forge':
            out.append({'t': 'forge', 'in': agg([parse_pair(x) for x in r.get('inputs', [])]),
                        'n': r.get('count', 1), 'dur': r.get('duration')})
    if not out and 'recipe' in d and isinstance(d['recipe'], dict):
        cells, inp = parse_grid(d['recipe'])
        if inp: out.append({'t': 'crafting', 'grid': cells, 'in': inp, 'n': d['recipe'].get('count', 1)})
    return out

# ---------- reverse "how to obtain" index ----------
obtain = {}
def add_obt(iid, e): obtain.setdefault(iid, []).append(e)
for k, d in raw.items():
    srcname = plain(d['displayname'])
    for r in d.get('recipes', []) or []:
        t = r.get('type')
        if t == 'npc_shop':
            res = parse_pair(r.get('result', ''))
            if res: add_obt(res[0], {'k': 'npc', 'src': srcname, 'srcId': k, 'cost': agg([parse_pair(c) for c in r.get('cost', [])]), 'qty': res[1]})
        elif t == 'trade':
            cost = r.get('cost'); res = r.get('result')
            if res: add_obt(res.split(':')[0], {'k': 'trade', 'src': srcname, 'srcId': k, 'cost': agg([parse_pair(cost)]) if cost else []})
        elif t == 'drops':
            for dr in r.get('drops', []):
                iid = dr.get('id')
                if iid: add_obt(iid, {'k': 'drop', 'src': plain(r.get('name') or srcname), 'srcId': k, 'chance': dr.get('chance'), 'lvl': r.get('level')})
        elif t == 'katgrade':
            out = r.get('output')
            if out: add_obt(out, {'k': 'kat', 'from': r.get('input'), 'coins': r.get('coins'), 'time': r.get('time'), 'items': agg([parse_pair(x) for x in r.get('items', [])])})

# ---------- vanilla texture mapping ----------
tree = json.load(open(VANILLA_TREE))['tree']
VT = {t['path'][len('assets/minecraft/textures/'):-4] for t in tree if t['path'].startswith('assets/minecraft/textures/') and t['path'].endswith('.png')}
COLORS = ['white','orange','magenta','light_blue','yellow','lime','pink','gray','light_gray','cyan','purple','blue','brown','green','red','black']
DYE = ['ink_sac','red_dye','green_dye','cocoa_beans','lapis_lazuli','purple_dye','cyan_dye','light_gray_dye','gray_dye','pink_dye','lime_dye','yellow_dye','light_blue_dye','magenta_dye','orange_dye','bone_meal']
WOODS = ['oak','spruce','birch','jungle','acacia','dark_oak']
LEGACY = {
 'fish': ['cod','salmon','tropical_fish','pufferfish'], 'cooked_fish': ['cooked_cod','cooked_salmon'],
 'dye': DYE, 'coal': ['coal','charcoal'], 'log': [w+'_log' for w in WOODS[:4]], 'log2': ['acacia_log','dark_oak_log'],
 'planks': [w+'_planks' for w in WOODS], 'sapling': [w+'_sapling' for w in WOODS], 'leaves': [w+'_leaves' for w in WOODS[:4]], 'leaves2': ['acacia_leaves','dark_oak_leaves'],
 'wool': [c+'_wool' for c in COLORS], 'stained_glass': [c+'_stained_glass' for c in COLORS],
 'stained_hardened_clay': [c+'_terracotta' for c in COLORS], 'carpet': [c+'_wool' for c in COLORS],
 'sand': ['sand','red_sand'], 'dirt': ['dirt','coarse_dirt','podzol'], 'sponge': ['sponge','wet_sponge'],
 'stone': ['stone','granite','polished_granite','diorite','polished_diorite','andesite','polished_andesite'],
 'golden_apple': ['golden_apple','enchanted_golden_apple'],
 'red_flower': ['poppy','blue_orchid','allium','azure_bluet','red_tulip','orange_tulip','white_tulip','pink_tulip','oxeye_daisy'],
 'yellow_flower': ['dandelion'], 'double_plant': ['sunflower_front','lilac_top','tall_grass_top','large_fern_top','rose_bush_top','peony_top'],
 'tallgrass': ['dead_bush','short_grass','fern'], 'quartz_block': ['quartz_block_side','chiseled_quartz_block','quartz_pillar'],
 'stonebrick': ['stone_bricks','mossy_stone_bricks','cracked_stone_bricks','chiseled_stone_bricks'],
 'prismarine': ['prismarine','prismarine_bricks','dark_prismarine'],
}
RENAME = {'hard_clay':'terracotta','deadbush':'dead_bush','water_lily':'lily_pad','netherbrick':'nether_brick','brick_block':'bricks','mycel':'mycelium',
 'melon_block':'melon_side','melon':'melon_slice','speckled_melon':'glistering_melon_slice','snow':'snow','snow_layer':'snow','reeds':'sugar_cane','lit_pumpkin':'jack_o_lantern',
 'web':'cobweb','slime':'slime_ball','sulphur':'gunpowder','quartz_ore':'nether_quartz_ore','nether_stalk':'nether_wart','netherstar':'nether_star','ender_pearl':'ender_pearl',
 'redstone_block':'redstone_block','lapis_block':'lapis_block','fence_gate':'oak_planks','fence':'oak_planks','wooden_door':'oak_door','golden_rail':'powered_rail',
 'record_13':'music_disc_13','hay_block':'hay_block_side','pumpkin':'pumpkin_side','packed_ice':'packed_ice','end_stone':'end_stone','glowstone':'glowstone',
 'wooden_sword':'wooden_sword','wooden_axe':'wooden_axe','wooden_pickaxe':'wooden_pickaxe','wooden_hoe':'wooden_hoe','wooden_shovel':'wooden_shovel',
 'golden_sword':'golden_sword','golden_axe':'golden_axe','golden_pickaxe':'golden_pickaxe','gold_ingot':'gold_ingot','iron_ingot':'iron_ingot',
 'carrot_on_a_stick':'carrot_on_a_stick','piston':'piston_side','sticky_piston':'piston_side','furnace':'furnace_front','daylight_detector':'daylight_detector_top',
 'ender_chest':'ender_chest_front','chest':'chest','command_block':'command_block_front','tnt':'tnt_side','bookshelf':'bookshelf','cake':'cake','cauldron':'cauldron_side'}
def vanilla_name(itemid, dmg):
    n = itemid.split(':', 1)[-1]
    if n in LEGACY:
        arr = LEGACY[n]; n = arr[dmg] if dmg < len(arr) else arr[0]
    elif n in RENAME: n = RENAME[n]
    cands = [n]
    if n.endswith('_spawn_egg') or n == 'spawn_egg': cands.append('spawn_egg')
    cands += [n + s for s in ('_top', '_side', '_front')]
    for c in cands:
        for pre in ('item/', 'block/'):
            if pre + c in VT: return pre + c
    return None

# ---------- skull skins ----------
def skin_hash(nbt):
    m = re.search(r'Value:"([A-Za-z0-9+/=]+)"', nbt or '')
    if not m: return None
    try:
        j = json.loads(base64.b64decode(m.group(1) + '===').decode('utf-8', 'ignore'))
        return j['textures']['SKIN']['url'].rsplit('/', 1)[-1]
    except Exception: return None

# ---------- build ----------
pack_icons = R.resolve_all()
need_vanilla = set(); items = []; ent = 0
def keep(k, d): return ';' not in k and '[Lvl' not in d['displayname']
for k, d in raw.items():
    if not keep(k, d): continue
    if is_entity(k, d): ent += 1; continue
    lore = [plain(x) for x in d.get('lore', [])]
    rarity, cat = None, ''
    for line in reversed(lore):
        m = RX.search(line.strip())
        if m: rarity, cat = m.group(1), m.group(2).strip(); break
    if not rarity:
        m = re.match(r'§([0-9a-f])', d['displayname'])
        rarity = COLOR_RARITY.get(m.group(1), 'COMMON') if m else 'COMMON'
    wiki = d['info'][0] if d.get('infoType') == 'WIKI_URL' and d.get('info') else None
    it = {'id': k, 'name': plain(d['displayname']).strip(), 'rarity': rarity, 'cat': cat,
          'itemid': d['itemid'], 'lore': [l for l in lore if l.strip()][:14]}
    if wiki: it['wiki'] = wiki
    if d.get('crafttext'): it['req'] = d['crafttext']
    if d.get('vanilla'): it['vanilla'] = True
    if '"ench"' in d['nbttag'] or 'ench:[' in d['nbttag']: it['glint'] = True
    recs = norm_recipes(d)
    if recs: it['recipes'] = recs
    # icon
    if k in pack_icons:
        im = R.first_frame(pack_icons[k]); im.save(f'{OUT_ICONS}/{k}.png', optimize=True)
        it['icon'] = f'icons/{k}.png'
    else:
        if d['itemid'] == 'minecraft:skull':
            h = skin_hash(d['nbttag'])
            if h: it['skin'] = h
        if 'skin' not in it:
            vn = vanilla_name(d['itemid'], d.get('damage', 0))
            if vn: it['icon'] = f'vanilla/{vn.split("/")[1]}.png'; need_vanilla.add(vn)
    items.append(it)

for it in items:
    ob = obtain.get(it['id'])
    if ob: it['obtain'] = ob[:12]

# tabs / main categories
def kind(it):
    c = it['cat'].upper()
    for key in ['DRILL','PICKAXE','AXE','HOE','SWORD','BOW','LONGSWORD','WAND','FISHING ROD','ROD','GAUNTLET','SHOVEL','HELMET','CHESTPLATE','LEGGINGS','BOOTS','NECKLACE','CLOAK','BELT','GLOVES','BRACELET','ACCESSORY','DUNGEON','PET ITEM','REFORGE STONE','TRAVEL SCROLL','SACK','GEMSTONE','ARROW']:
        if key in c: return key
    return None
for it in items: it['kind'] = kind(it) or ''

items.sort(key=lambda x: x['name'].lower())

# download vanilla textures
def dl(vn):
    dst = f'{OUT_VAN}/{vn.split("/")[1]}.png'
    if os.path.exists(dst): return
    try:
        data = urllib.request.urlopen(VANILLA_RAW + vn + '.png', timeout=30).read()
        Image.open(io.BytesIO(data)).convert('RGBA')  # validate
        # animated strips -> first frame
        im = Image.open(io.BytesIO(data)).convert('RGBA'); w, h = im.size
        if h > w and h % w == 0: im = im.crop((0, 0, w, w))
        im.save(dst, optimize=True)
    except Exception as e: print('vanilla fail', vn, e)
with cf.ThreadPoolExecutor(16) as ex: list(ex.map(dl, sorted(need_vanilla)))
have = set(os.listdir(OUT_VAN))
for it in items:
    if it.get('icon', '').startswith('vanilla/') and it['icon'].split('/')[1] not in have: del it['icon']

# names for ids that are referenced but not in library (ingredients, coins, etc.)
byid = {i['id'] for i in items}
extra = {}
def note(i):
    if i not in byid and i not in extra and i in raw: extra[i] = plain(raw[i]['displayname'])
for it in items:
    for r in it.get('recipes', []):
        for i, _ in r['in']: note(i)
    for o in it.get('obtain', []):
        for i, _ in o.get('cost', []): note(i)

json.dump({'version': 1, 'items': items, 'extraNames': extra}, open(f'{OUT_DATA}/items.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
n_pack = sum(1 for i in items if i.get('icon', '').startswith('icons/'))
n_van = sum(1 for i in items if i.get('icon', '').startswith('vanilla/'))
n_skin = sum(1 for i in items if 'skin' in i)
print(f'items={len(items)} entities_skipped={ent} pack_icons={n_pack} vanilla_icons={n_van} skins={n_skin} none={len(items)-n_pack-n_van-n_skin}')
print('items.json KB', os.path.getsize(f'{OUT_DATA}/items.json')//1024, 'icons', len(os.listdir(OUT_ICONS)), 'vanilla', len(os.listdir(OUT_VAN)))
