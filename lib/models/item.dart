class Pair {
  final String id;
  final num qty;
  const Pair(this.id, this.qty);
  factory Pair.fromJson(dynamic j) => Pair(j[0] as String, j[1] as num);
}

class Recipe {
  final String type; // 'crafting' | 'forge'
  final List<String> grid; // 9 cells "ID:qty" or '' (crafting only)
  final List<Pair> inputs;
  final int count;
  final int? duration; // seconds (forge)
  const Recipe(this.type, this.grid, this.inputs, this.count, this.duration);

  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
    j['t'] as String,
    ((j['grid'] as List?) ?? const []).map((e) => e as String).toList(),
    (j['in'] as List).map(Pair.fromJson).toList(),
    (j['n'] as num?)?.toInt() ?? 1,
    (j['dur'] as num?)?.toInt(),
  );
}

class Obtain {
  final String kind; // npc | trade | drop | kat
  final String? src;
  final String? srcId;
  final String? chance;
  final num? level;
  final List<Pair> cost;
  final num? qty;
  final String? from;
  final num? coins;
  final num? time;
  const Obtain(
    this.kind,
    this.src,
    this.srcId,
    this.chance,
    this.level,
    this.cost,
    this.qty,
    this.from,
    this.coins,
    this.time,
  );

  factory Obtain.fromJson(Map<String, dynamic> j) => Obtain(
    j['k'] as String,
    j['src'] as String?,
    j['srcId'] as String?,
    j['chance']?.toString(),
    j['lvl'] as num?,
    ((j['cost'] as List?) ?? (j['items'] as List?) ?? const [])
        .map(Pair.fromJson)
        .toList(),
    j['qty'] as num?,
    j['from'] as String?,
    j['coins'] as num?,
    j['time'] as num?,
  );
}

class Item {
  final String id;
  final String name;
  final String rarity;
  final String cat;
  final String kind;
  final String itemid;
  final List<String> lore;
  final String? wiki;
  final String? req;
  final String? icon; // asset path relative to assets/
  final String? skin; // minecraft texture hash
  final bool vanilla;
  final bool glint;
  final List<Recipe> recipes;
  final List<Obtain> obtain;

  // derived
  final String nameLower;
  final String group;

  Item({
    required this.id,
    required this.name,
    required this.rarity,
    required this.cat,
    required this.kind,
    required this.itemid,
    required this.lore,
    required this.wiki,
    required this.req,
    required this.icon,
    required this.skin,
    required this.vanilla,
    required this.glint,
    required this.recipes,
    required this.obtain,
  }) : nameLower = name.toLowerCase(),
       group = _groupOf(id, kind, cat);

  factory Item.fromJson(Map<String, dynamic> j) => Item(
    id: j['id'] as String,
    name: j['name'] as String,
    rarity: (j['rarity'] as String?) ?? 'COMMON',
    cat: (j['cat'] as String?) ?? '',
    kind: (j['kind'] as String?) ?? '',
    itemid: (j['itemid'] as String?) ?? '',
    lore: ((j['lore'] as List?) ?? const []).map((e) => e as String).toList(),
    wiki: j['wiki'] as String?,
    req: j['req'] as String?,
    icon: j['icon'] as String?,
    skin: j['skin'] as String?,
    vanilla: j['vanilla'] == true,
    glint: j['glint'] == true,
    recipes: ((j['recipes'] as List?) ?? const [])
        .map((e) => Recipe.fromJson(e as Map<String, dynamic>))
        .toList(),
    obtain: ((j['obtain'] as List?) ?? const [])
        .map((e) => Obtain.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  /// The recipe used for flattening: forge first, then crafting.
  Recipe? get mainRecipe {
    for (final t in const ['forge', 'crafting']) {
      for (final r in recipes) {
        if (r.type == t && r.inputs.isNotEmpty) return r;
      }
    }
    return null;
  }

  static String _groupOf(String id, String kind, String cat) {
    switch (kind) {
      case 'SWORD':
      case 'LONGSWORD':
      case 'BOW':
      case 'WAND':
      case 'ARROW':
        return 'Weapons';
      case 'HELMET':
      case 'CHESTPLATE':
      case 'LEGGINGS':
      case 'BOOTS':
        return 'Armor';
      case 'DRILL':
      case 'PICKAXE':
      case 'AXE':
      case 'HOE':
      case 'SHOVEL':
      case 'FISHING ROD':
      case 'ROD':
      case 'GAUNTLET':
        return 'Tools';
      case 'ACCESSORY':
      case 'NECKLACE':
      case 'CLOAK':
      case 'BELT':
      case 'GLOVES':
      case 'BRACELET':
        return 'Accessories';
    }
    if (id.startsWith('ENCHANTED_') || id.startsWith('REFINED_') || cat.isEmpty) {
      return 'Materials';
    }
    return 'Other';
  }
}

const itemGroups = [
  'All',
  'Weapons',
  'Armor',
  'Tools',
  'Accessories',
  'Materials',
  'Other',
];
const rarityOrder = [
  'COMMON',
  'UNCOMMON',
  'RARE',
  'EPIC',
  'LEGENDARY',
  'MYTHIC',
  'DIVINE',
  'SPECIAL',
  'VERY SPECIAL',
  'ULTIMATE',
  'SUPREME',
];
