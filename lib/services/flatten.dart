import '../models/item.dart';
import '../models/item_db.dart';

class FlattenRules {
  final List<String> stopPrefixes;
  final bool expandEnchantedBlocks;
  final Set<String> alwaysStop;
  final Set<String> alwaysExpand;
  const FlattenRules({
    required this.stopPrefixes,
    required this.expandEnchantedBlocks,
    required this.alwaysStop,
    required this.alwaysExpand,
  });

  factory FlattenRules.fromJson(Map<String, dynamic> j) => FlattenRules(
    stopPrefixes: ((j['stopPrefixes'] as List?) ?? const ['ENCHANTED_'])
        .cast<String>(),
    expandEnchantedBlocks: j['expandEnchantedBlocks'] as bool? ?? true,
    alwaysStop: ((j['alwaysStop'] as List?) ?? const []).cast<String>().toSet(),
    alwaysExpand: ((j['alwaysExpand'] as List?) ?? const [])
        .cast<String>()
        .toSet(),
  );

  FlattenRules copyWith({bool? expandEnchantedBlocks}) => FlattenRules(
    stopPrefixes: stopPrefixes,
    expandEnchantedBlocks: expandEnchantedBlocks ?? this.expandEnchantedBlocks,
    alwaysStop: alwaysStop,
    alwaysExpand: alwaysExpand,
  );
}

class RecipeNode {
  final String id;
  final num qty;
  final bool terminal;
  final List<RecipeNode> children;
  const RecipeNode(this.id, this.qty, this.terminal, this.children);
}

/// A craftable intermediate (e.g. the DR-X355 inside a DR-X455) that turned up while breaking goals down.
/// [need] is how many are required in total, [covered] how many the player says they already own.
class PartInfo {
  final String id;
  final int depth;

  /// The item whose recipe first asked for this part (e.g. the DR-X455 for a DR-X355).
  final String? parent;
  num need = 0;
  num covered = 0;
  PartInfo(this.id, this.depth, this.parent);
}

/// Result of breaking a set of goals down while taking owned parts into account.
class Breakdown {
  final Map<String, num> materials;
  final List<PartInfo> parts;
  const Breakdown(this.materials, this.parts);
}

/// Breaks an item down into the base materials needed to make it.
class Flattener {
  final ItemDb db;
  final FlattenRules rules;
  const Flattener(this.db, this.rules);

  bool isTerminal(String id) {
    if (rules.alwaysExpand.contains(id)) return false;
    if (rules.alwaysStop.contains(id)) return true;
    final it = db.byId(id);
    if (it == null || it.vanilla) return true;
    final r = it.mainRecipe;
    if (r == null) return true;
    if (rules.stopPrefixes.any(id.startsWith)) {
      if (rules.expandEnchantedBlocks &&
          id.endsWith('_BLOCK') &&
          r.inputs.every((p) => p.id.startsWith('ENCHANTED_'))) {
        return false;
      }
      return true;
    }
    return false;
  }

  /// Total base materials for [qty] of [id]. Result keeps insertion order of discovery.
  Map<String, num> flatten(String id, num qty) {
    final out = <String, num>{};
    _walk(id, qty, const [], out);
    return out;
  }

  void _walk(String id, num qty, List<String> stack, Map<String, num> out) {
    if (stack.contains(id) || isTerminal(id)) {
      out[id] = (out[id] ?? 0) + qty;
      return;
    }
    final r = db.byId(id)!.mainRecipe!;
    final crafts = (qty / r.count).ceil();
    final next = [...stack, id];
    for (final p in r.inputs) {
      _walk(p.id, p.qty * crafts, next, out);
    }
  }

  /// Breaks several goals down at once (`(itemId, qty)` pairs).
  ///
  /// [owned] maps item id -> how many the player already has. Owned copies of a craftable part are
  /// subtracted *before* it is expanded, so only the remaining upgrade materials are listed. The owned
  /// pool is shared across all goals. Goals themselves are never reduced by [owned], only their parts.
  Breakdown breakdown(
    List<(String, num)> goals, {
    Map<String, num> owned = const {},
  }) {
    final materials = <String, num>{};
    final parts = <String, PartInfo>{};
    final pool = Map<String, num>.of(owned);
    for (final g in goals) {
      _walkOwned(g.$1, g.$2, const [], materials, parts, pool, true);
    }
    return Breakdown(materials, parts.values.toList());
  }

  void _walkOwned(
    String id,
    num qty,
    List<String> stack,
    Map<String, num> materials,
    Map<String, PartInfo> parts,
    Map<String, num> pool,
    bool isGoal,
  ) {
    if (stack.contains(id) || isTerminal(id)) {
      materials[id] = (materials[id] ?? 0) + qty;
      return;
    }
    var remaining = qty;
    if (!isGoal) {
      final part = parts.putIfAbsent(id, () => PartInfo(id, stack.length - 1, stack.isEmpty ? null : stack.last));
      part.need += qty;
      final have = pool[id] ?? 0;
      if (have > 0) {
        final used = have < remaining ? have : remaining;
        pool[id] = have - used;
        remaining -= used;
        part.covered += used;
      }
      if (remaining <= 0) return;
    }
    final r = db.byId(id)!.mainRecipe!;
    final crafts = (remaining / r.count).ceil();
    final next = [...stack, id];
    // Equipment pieces (the drill you are upgrading from, etc.) first, plain materials after.
    bool isGear(Pair p) => (db.byId(p.id)?.kind ?? '').isNotEmpty;
    final inputs = [
      ...r.inputs.where(isGear),
      ...r.inputs.where((p) => !isGear(p)),
    ];
    for (final p in inputs) {
      _walkOwned(p.id, p.qty * crafts, next, materials, parts, pool, false);
    }
  }

  RecipeNode tree(String id, num qty, [List<String> stack = const []]) {
    if (stack.contains(id) || isTerminal(id))
      return RecipeNode(id, qty, true, const []);
    final r = db.byId(id)!.mainRecipe!;
    final crafts = (qty / r.count).ceil();
    final next = [...stack, id];
    return RecipeNode(id, qty, false, [
      for (final p in r.inputs) tree(p.id, p.qty * crafts, next),
    ]);
  }

  /// True if flattening [id] gives something other than just itself.
  bool hasBreakdown(String id) => !isTerminal(id);
}
