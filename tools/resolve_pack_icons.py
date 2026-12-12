"""Resolve Skyblock item IDs -> icon PNGs from the extracted FurfSky .cats pack.
Output: dict id(UPPER) -> PNG bytes (16x16 / first frame of animations)."""
import json, glob, os, io
from PIL import Image

PACK = '/home/claude/cats_out'
# lower index = higher priority
PRIORITY = ['item_item','item_melee','item_tool','item_ranged','item_utility','item_magic','item_rod',
            'item_accessory','equipment_icon','armor_icon','helmet_icon','armor_icon_tint','armor_icon_strip',
            'helmet_icon_2d','legacy_drill','legacy_farmingtool','legacy_witherblade','legacy_witherarmor',
            'legacy_florid','legacy_livid','legacy_longsword','legacy_divan','legacy_healingwand',
            'legacy_powerorb','legacy_voidgloom1','legacy_voidgloom2','legacy_axerevert','legacy_axerevert_vanilla']

def jload(p):
    try:
        with open(p, encoding='utf-8') as f: return json.load(f)
    except Exception: return None

def build_indexes():
    models, textures, defs = {}, {}, {}
    for pack in sorted(os.listdir(PACK)):
        base = os.path.join(PACK, pack, 'assets')
        if not os.path.isdir(base): continue
        for ns in os.listdir(base):
            nsd = os.path.join(base, ns)
            if not os.path.isdir(nsd): continue
            for p in glob.glob(nsd + '/models/**/*.json', recursive=True):
                rel = os.path.relpath(p, nsd + '/models')[:-5]
                models.setdefault((ns, rel), []).append((pack, p))
            for p in glob.glob(nsd + '/textures/**/*.png', recursive=True):
                rel = os.path.relpath(p, nsd + '/textures')[:-4]
                textures.setdefault((ns, rel), []).append((pack, p))
            if ns == 'skyblock':
                for p in glob.glob(nsd + '/items/*.json'):
                    defs.setdefault(os.path.basename(p)[:-5], []).append((pack, p))
    return models, textures, defs

models, textures, defs = build_indexes()

def prank(pack):
    return PRIORITY.index(pack) if pack in PRIORITY else 999

def split(ref, default_ns='minecraft'):
    if ':' in ref: ns, p = ref.split(':', 1)
    else: ns, p = default_ns, ref
    return ns, p

def candidates(node):
    """Yield model refs from an item definition in 'default state' preference order."""
    if not isinstance(node, dict): return
    t = (node.get('type') or '').replace('minecraft:', '')
    if t == 'model' and 'model' in node:
        yield node['model']
    elif t == 'condition':
        yield from candidates(node.get('on_false'))
        yield from candidates(node.get('on_true'))
    elif t == 'range_dispatch':
        for c in reversed(node.get('entries', []) or []):
            yield from candidates(c.get('model'))
        yield from candidates(node.get('fallback'))
    elif t == 'select':
        yield from candidates(node.get('fallback'))
        for c in node.get('cases', []) or []:
            yield from candidates(c.get('model'))
    elif t == 'composite':
        for m in node.get('models', []) or []:
            yield from candidates(m)

def first_frame(png_path):
    im = Image.open(png_path).convert('RGBA')
    w, h = im.size
    if h > w and w > 0 and h % w == 0:   # animated strip
        im = im.crop((0, 0, w, w))
    return im

def model_texture(ns, rel, pack_hint, depth=0):
    """Return a texture PNG path for a model, flat (generated) models only."""
    if depth > 6: return None
    cands = models.get((ns, rel))
    if not cands: return None
    cands = sorted(cands, key=lambda c: (c[0] != pack_hint, prank(c[0])))
    m = jload(cands[0][1])
    if not m: return None
    texs = m.get('textures', {}) or {}
    parent = (m.get('parent') or '')
    flat = parent.endswith('item/generated') or parent.endswith('item/handheld') or 'layer0' in texs
    if 'elements' in m and not flat:
        return None  # custom 3D model: no sensible flat icon
    key = 'layer0' if 'layer0' in texs else None
    if key is None:
        if not flat: 
            # inherit from parent models
            if parent and not parent.startswith('builtin') and not parent.startswith('minecraft:item/') and not parent.startswith('item/'):
                pns, prel = split(parent, ns)
                return model_texture(pns, prel, cands[0][0], depth+1)
            return None
        return None
    ref = texs[key]
    if ref.startswith('#'): return None
    tns, trel = split(ref, ns)
    tc = textures.get((tns, trel))
    if not tc: return None
    tc = sorted(tc, key=lambda c: (c[0] != cands[0][0], prank(c[0])))
    return tc[0][1]

def resolve_all():
    out = {}
    for name, entries in defs.items():
        entries = sorted(entries, key=lambda e: prank(e[0]))
        done = False
        for pack, p in entries:
            d = jload(p)
            if not d: continue
            for ref in candidates(d.get('model')):
                ns, rel = split(ref)
                if ns == 'minecraft': continue
                tp = model_texture(ns, rel, pack)
                if tp:
                    out[name.upper()] = tp; done = True; break
            if done: break
    return out

if __name__ == '__main__':
    r = resolve_all()
    print('defs', len(defs), 'resolved', len(r))
    for k in ['TITANIUM_DRILL_ENGINE','ENCHANTED_MITHRIL','MITHRIL_PLATE','MITHRIL_FUEL_TANK','DRILL_ENGINE','ASPECT_OF_THE_END','HYPERION','TITANIUM_DRILL_1','MITHRIL_DRILL_1','WITHER_BLADE']:
        print(k, r.get(k))
