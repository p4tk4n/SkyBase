import json, math, sys
D = json.load(open('../assets/data/items.json')); by = {i['id']: i for i in D['items']}
RULES = {'stopPrefixes': ['ENCHANTED_'], 'expandEnchantedBlocks': True, 'alwaysStop': [], 'alwaysExpand': []}
def pick_recipe(it):
    rs = it.get('recipes') or []
    for t in ('forge', 'crafting'):
        for r in rs:
            if r['t'] == t and r['in']: return r
    return None
def is_terminal(id_, it, rule):
    if id_ in rule['alwaysExpand']: return False
    if id_ in rule['alwaysStop']: return True
    if it is None or it.get('vanilla'): return True
    r = pick_recipe(it)
    if r is None: return True
    if any(id_.startswith(p) for p in rule['stopPrefixes']):
        if rule['expandEnchantedBlocks'] and id_.endswith('_BLOCK') and all(i.startswith('ENCHANTED_') for i, _ in r['in']): return False
        return True
    return False
def flatten(id_, qty, rule=RULES, stack=()):
    it = by.get(id_)
    if id_ in stack or is_terminal(id_, it, rule): return {id_: qty}
    r = pick_recipe(it); crafts = math.ceil(qty / r.get('n', 1)); out = {}
    for i, q in r['in']:
        for k, v in flatten(i, q * crafts, rule, stack + (id_,)).items(): out[k] = out.get(k, 0) + v
    return out
if __name__ == '__main__':
    for t in sys.argv[1:] or ['TITANIUM_DRILL_4']:
        res = flatten(t, 1)
        print(t, by[t]['name'])
        for k, v in sorted(res.items(), key=lambda x: -x[1]): print(f'  {v:>8}  {by.get(k,{}).get("name",k)}  [{k}]')
