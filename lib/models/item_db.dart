import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'item.dart';

class _Parsed {
  final List<Item> items;
  final Map<String, String> extraNames;
  _Parsed(this.items, this.extraNames);
}

_Parsed _parse(String raw) {
  final j = json.decode(raw) as Map<String, dynamic>;
  final items = (j['items'] as List)
      .map((e) => Item.fromJson(e as Map<String, dynamic>))
      .toList();
  final extra = (j['extraNames'] as Map<String, dynamic>? ?? {}).map(
    (k, v) => MapEntry(k, v as String),
  );
  return _Parsed(items, extra);
}

class ItemDb {
  final List<Item> items;
  final Map<String, Item> _byId;
  final Map<String, String> _extraNames;
  final Map<String, List<String>> _usedIn = {};

  ItemDb._(this.items, this._byId, this._extraNames) {
    for (final it in items) {
      final r = it.mainRecipe;
      if (r == null) continue;
      for (final p in r.inputs) {
        (_usedIn[p.id] ??= []).add(it.id);
      }
    }
  }

  static Future<ItemDb> load() async {
    final raw = await rootBundle.loadString('assets/data/items.json');
    final parsed = await compute(_parse, raw);
    return ItemDb._(parsed.items, {
      for (final i in parsed.items) i.id: i,
    }, parsed.extraNames);
  }

  Item? byId(String id) => _byId[id];

  String nameOf(String id) {
    final it = _byId[id];
    if (it != null) return it.name;
    if (id == 'SKYBLOCK_COIN') return 'Coins';
    final e = _extraNames[id];
    if (e != null) return e;
    return id
        .split('_')
        .map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase())
        .join(' ');
  }

  /// Items whose main recipe uses [id] as an ingredient.
  List<Item> usedIn(String id) =>
      (_usedIn[id] ?? const []).map((i) => _byId[i]).whereType<Item>().toList();

  List<Item> search(
    String query, {
    String group = 'All',
    Set<String> rarities = const {},
    bool onlyRecipe = false,
  }) {
    final q = query.trim().toLowerCase();
    bool ok(Item i) =>
        (group == 'All' || i.group == group) &&
        (rarities.isEmpty || rarities.contains(i.rarity)) &&
        (!onlyRecipe || i.mainRecipe != null);
    if (q.isEmpty) return items.where(ok).toList();
    final tokens = q.split(RegExp(r'\s+'));
    final scored = <MapEntry<Item, int>>[];
    for (final i in items) {
      if (!ok(i)) continue;
      final hay = i.nameLower;
      var score = 0;
      var all = true;
      for (final t in tokens) {
        if (hay.startsWith(t)) {
          score += 3;
        } else if (hay.contains(' $t')) {
          score += 2;
        } else if (hay.contains(t)) {
          score += 1;
        } else if (i.id.toLowerCase().contains(t.replaceAll(' ', '_'))) {
          score += 0;
        } else {
          all = false;
          break;
        }
      }
      if (all) scored.add(MapEntry(i, score));
    }
    scored.sort((a, b) {
      final c = b.value.compareTo(a.value);
      return c != 0 ? c : a.key.nameLower.compareTo(b.key.nameLower);
    });
    return scored.map((e) => e.key).toList();
  }
}
