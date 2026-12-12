import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/item_db.dart';
import 'flatten.dart';

class Target {
  final String id;
  int qty;
  Target(this.id, this.qty);
  Map<String, dynamic> toJson() => {'id': id, 'qty': qty};
  factory Target.fromJson(Map<String, dynamic> j) =>
      Target(j['id'] as String, (j['qty'] as num).toInt());
}

class Project {
  final String id;
  String name;
  final List<Target> targets;
  final Map<String, int> collected;

  /// Craftable parts the player already owns (item id -> count), e.g. a DR-X355 when building a DR-X455.
  final Map<String, int> owned;
  Project(this.id, this.name, this.targets, this.collected, [Map<String, int>? owned])
    : owned = owned ?? {};

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'targets': targets.map((t) => t.toJson()).toList(),
    'collected': collected,
    'owned': owned,
  };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
    j['id'] as String,
    j['name'] as String,
    ((j['targets'] as List?) ?? const [])
        .map((e) => Target.fromJson(e as Map<String, dynamic>))
        .toList(),
    ((j['collected'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(k as String, (v as num).toInt()),
    ),
    ((j['owned'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(k as String, (v as num).toInt()),
    ),
  );
}

class AppState extends ChangeNotifier {
  final ItemDb db;
  final FlattenRules baseRules;
  final SharedPreferences prefs;
  bool splitBlocks;
  bool hideDone;
  ThemeMode themeMode;
  bool showStackHints;

  /// How much the +/- buttons on a material row change the collected count (1, 8 or 64).
  int qtyStep;
  final List<Project> projects;

  AppState._(
    this.db,
    this.baseRules,
    this.prefs,
    this.splitBlocks,
    this.hideDone,
    this.themeMode,
    this.showStackHints,
    this.qtyStep,
    this.projects,
  );

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final db = await ItemDb.load();
    final rules = FlattenRules.fromJson(
      json.decode(await rootBundle.loadString('assets/data/flatten_rules.json'))
          as Map<String, dynamic>,
    );
    var projects = <Project>[];
    try {
      final s = prefs.getString('projects_v1');
      if (s != null) {
        projects = (json.decode(s) as List)
            .map((e) => Project.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Could not read saved projects: $e');
    }
    return AppState._(
      db,
      rules,
      prefs,
      prefs.getBool('splitBlocks') ?? rules.expandEnchantedBlocks,
      prefs.getBool('hideDone') ?? false,
      _themeFromName(prefs.getString('themeMode')),
      prefs.getBool('showStackHints') ?? true,
      const [1, 8, 64].contains(prefs.getInt('qtyStep'))
          ? prefs.getInt('qtyStep')!
          : 1,
      projects,
    );
  }

  // The app has always been dark, so that stays the default.
  static ThemeMode _themeFromName(String? n) => ThemeMode.values.firstWhere(
    (m) => m.name == n,
    orElse: () => ThemeMode.dark,
  );

  Flattener get flattener =>
      Flattener(db, baseRules.copyWith(expandEnchantedBlocks: splitBlocks));

  void _save() {
    prefs.setString(
      'projects_v1',
      json.encode(projects.map((p) => p.toJson()).toList()),
    );
    notifyListeners();
  }

  void setSplitBlocks(bool v) {
    splitBlocks = v;
    prefs.setBool('splitBlocks', v);
    notifyListeners();
  }

  void setHideDone(bool v) {
    hideDone = v;
    prefs.setBool('hideDone', v);
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    prefs.setString('themeMode', m.name);
    notifyListeners();
  }

  void setShowStackHints(bool v) {
    showStackHints = v;
    prefs.setBool('showStackHints', v);
    notifyListeners();
  }

  void setQtyStep(int v) {
    qtyStep = v;
    prefs.setInt('qtyStep', v);
    notifyListeners();
  }

  /// All projects as JSON text, for backing up to the clipboard.
  String exportProjects() => json.encode({
    'app': 'skybase',
    'version': 1,
    'projects': projects.map((p) => p.toJson()).toList(),
  });

  /// Adds projects from [text] (made by [exportProjects]). Returns how many were added;
  /// throws FormatException if the text is not a SkyBase backup. Existing projects are kept.
  int importProjects(String text) {
    Object? j;
    try {
      j = json.decode(text.trim());
    } catch (_) {
      throw const FormatException('Not a SkyBase backup');
    }
    if (j is! Map || j['app'] != 'skybase' || j['projects'] is! List) {
      throw const FormatException('Not a SkyBase backup');
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final fresh = <Project>[];
    for (final e in j['projects'] as List) {
      final p = Project.fromJson(e as Map<String, dynamic>);
      // Skip things that are not in this version of the item database.
      p.targets.removeWhere((t) => db.byId(t.id) == null);
      final clash = projects.any((x) => x.name == p.name);
      fresh.add(
        Project(
          '$stamp-${fresh.length}',
          clash ? '${p.name} (restored)' : p.name,
          p.targets,
          p.collected,
          p.owned,
        ),
      );
    }
    projects.addAll(fresh); // only after everything parsed, so a bad backup changes nothing
    _save();
    return fresh.length;
  }

  Project createProject(String name) {
    final p = Project(
      DateTime.now().microsecondsSinceEpoch.toString(),
      name.trim().isEmpty ? 'New project' : name.trim(),
      [],
      {},
    );
    projects.insert(0, p);
    _save();
    return p;
  }

  void renameProject(Project p, String name) {
    if (name.trim().isEmpty) return;
    p.name = name.trim();
    _save();
  }

  void deleteProject(Project p) {
    projects.remove(p);
    _save();
  }

  void addTarget(Project p, String itemId, int qty) {
    final existing = p.targets.where((t) => t.id == itemId);
    if (existing.isNotEmpty) {
      existing.first.qty += qty;
    } else {
      p.targets.add(Target(itemId, qty));
    }
    _save();
  }

  void removeTarget(Project p, Target t) {
    p.targets.remove(t);
    _save();
  }

  void setTargetQty(Project p, Target t, int qty) {
    if (qty < 1) return;
    t.qty = qty;
    _save();
  }

  void setCollected(Project p, String itemId, int value) {
    if (value <= 0) {
      p.collected.remove(itemId);
    } else {
      p.collected[itemId] = value;
    }
    _save();
  }

  void setOwned(Project p, String itemId, int value) {
    if (value <= 0) {
      p.owned.remove(itemId);
    } else {
      p.owned[itemId] = value;
    }
    _save();
  }

  void clearOwned(Project p) {
    p.owned.clear();
    _save();
  }

  void resetProgress(Project p) {
    p.collected.clear();
    _save();
  }

  /// Materials and craftable parts for a project, taking parts the player already owns into account.
  Breakdown breakdown(Project p) => flattener.breakdown([
    for (final t in p.targets) (t.id, t.qty),
  ], owned: p.owned);

  /// Total base materials for a project (merged across all targets, minus owned parts).
  Map<String, num> materials(Project p) => breakdown(p).materials;
}
