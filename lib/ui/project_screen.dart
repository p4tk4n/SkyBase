import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../services/flatten.dart';
import '../services/format.dart';
import 'item_screen.dart';
import 'library_screen.dart';
import 'theme.dart';
import 'widgets/dialogs.dart';
import 'widgets/item_icon.dart';

class ProjectScreen extends StatelessWidget {
  final String projectId;
  const ProjectScreen(this.projectId, {super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final matches = state.projects.where((p) => p.id == projectId);
    if (matches.isEmpty)
      return Scaffold(appBar: AppBar(), body: const SizedBox());
    final p = matches.first;
    final db = state.db;

    final breakdown = state.breakdown(p);
    final mats = breakdown.materials;
    final entries = mats.entries.toList()
      ..sort((a, b) {
        final da = (p.collected[a.key] ?? 0) >= a.value;
        final dbb = (p.collected[b.key] ?? 0) >= b.value;
        if (da != dbb) return da ? 1 : -1;
        return db
            .nameOf(a.key)
            .toLowerCase()
            .compareTo(db.nameOf(b.key).toLowerCase());
      });
    final doneCount = entries
        .where((e) => (p.collected[e.key] ?? 0) >= e.value)
        .length;
    final visible = state.hideDone
        ? entries.where((e) => (p.collected[e.key] ?? 0) < e.value).toList()
        : entries;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          p.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'rename') {
                final n = await askText(
                  context,
                  'Rename project',
                  initial: p.name,
                );
                if (n != null) state.renameProject(p, n);
              } else if (v == 'reset') {
                if (await confirm(
                  context,
                  'Reset progress?',
                  'All collected counts will be set back to 0.',
                  action: 'Reset',
                )) {
                  state.resetProgress(p);
                }
              } else if (v == 'hide') {
                state.setHideDone(!state.hideDone);
              } else if (v == 'delete') {
                if (await confirm(
                  context,
                  'Delete "${p.name}"?',
                  'This cannot be undone.',
                )) {
                  if (context.mounted) Navigator.pop(context);
                  state.deleteProject(p);
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(
                value: 'hide',
                child: Text(
                  state.hideDone ? 'Show completed' : 'Hide completed',
                ),
              ),
              const PopupMenuItem(
                value: 'reset',
                child: Text('Reset progress'),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text('Delete project'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final id = await Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (_) => const LibraryScreen(pickMode: true),
            ),
          );
          if (id == null || !context.mounted) return;
          final qty = await askNumber(
            context,
            'How many ${db.nameOf(id)}?',
            initial: 1,
          );
          if (qty == null || qty < 1) return;
          state.addTarget(p, id, qty);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add goal'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          const SectionTitle('Goals'),
          if (p.targets.isEmpty)
            Panel(
              child: Text(
                'Nothing here yet. Tap "Add goal" to pick an item to build.',
                style: TextStyle(color: context.pal.textDim),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in p.targets)
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      final v = await askNumber(
                        context,
                        'Quantity of ${db.nameOf(t.id)}',
                        initial: t.qty,
                      );
                      if (v != null) state.setTargetQty(p, t, v);
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(6, 6, 4, 6),
                      decoration: BoxDecoration(
                        color: context.pal.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: context.pal.outline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ItemIcon(t.id, size: 36),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(
                              '${t.qty}× ${db.nameOf(t.id)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: context.pal.textDim,
                            ),
                            onPressed: () => state.removeTarget(p, t),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          _PartsSection(p, breakdown.parts),
          const SizedBox(height: 20),
          SectionTitle(
            'Materials',
            trailing: entries.isEmpty
                ? null
                : Text(
                    '$doneCount / ${entries.length} done',
                    style: TextStyle(
                      color: context.pal.textDim,
                      fontSize: 12,
                    ),
                  ),
          ),
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: doneCount / entries.length,
                  minHeight: 8,
                  backgroundColor: context.pal.surface2,
                ),
              ),
            ),
          if (entries.isNotEmpty && visible.isEmpty)
            Panel(
              child: Text(
                'All materials collected. Time to craft!',
                style: TextStyle(
                  color: context.pal.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (entries.isEmpty && p.targets.isNotEmpty)
            Panel(
              child: Text(
                'Nothing left to collect - the parts you already have cover everything. Time to craft!',
                style: TextStyle(
                  color: context.pal.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          for (final e in visible) _MaterialTile(p, e.key, e.value),
        ],
      ),
    );
  }
}

class _MaterialTile extends StatelessWidget {
  final Project project;
  final String id;
  final num need;
  const _MaterialTile(this.project, this.id, this.need);

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final db = state.db;
    final item = db.byId(id);
    final have = project.collected[id] ?? 0;
    final done = have >= need;
    final needInt = need.ceil();
    final color = item == null ? context.pal.accent : rarityColor(context, item.rarity);
    final hint = state.showStackHints ? stackHint(need) : null;

    return Opacity(
      opacity: done ? 0.55 : 1,
      child: Panel(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
        borderColor: done ? context.pal.accent.withAlpha(120) : null,
        child: Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: item == null
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ItemScreen(id)),
                    ),
              child: ItemIcon(id, size: 46),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    db.nameOf(id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: color,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: () async {
                      final v = await askNumber(
                        context,
                        'Collected ${db.nameOf(id)}',
                        initial: have,
                        hint: 'Need ${fmtNum(need)}',
                      );
                      if (v != null) state.setCollected(project, id, v);
                    },
                    child: Text(
                      '${fmtNum(have)} / ${fmtNum(need)}${hint != null ? '   ($hint)' : ''}',
                      style: TextStyle(
                        color: context.pal.textDim,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (have / need).clamp(0.0, 1.0).toDouble(),
                      minHeight: 5,
                      color: done ? context.pal.accent : color,
                      backgroundColor: context.pal.surface2,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remove ${state.qtyStep}',
              icon: const Icon(Icons.remove_circle_outline_rounded),
              onPressed: have > 0
                  ? () => state.setCollected(project, id, have - state.qtyStep)
                  : null,
            ),
            IconButton(
              tooltip: 'Add ${state.qtyStep}',
              icon: Icon(Icons.add_circle_rounded, color: context.pal.accent),
              onPressed: () =>
                  state.setCollected(project, id, have + state.qtyStep),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 20),
              onSelected: (v) async {
                if (v == 'plus64') state.setCollected(project, id, have + 64);
                if (v == 'plus1k') state.setCollected(project, id, have + 1024);
                if (v == 'done') state.setCollected(project, id, needInt);
                if (v == 'zero') state.setCollected(project, id, 0);
                if (v == 'set') {
                  final x = await askNumber(
                    context,
                    'Collected ${db.nameOf(id)}',
                    initial: have,
                    hint: 'Need ${fmtNum(need)}',
                  );
                  if (x != null) state.setCollected(project, id, x);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'plus64', child: Text('+ 64 (1 stack)')),
                PopupMenuItem(value: 'plus1k', child: Text('+ 1,024')),
                PopupMenuItem(value: 'set', child: Text('Set amount…')),
                PopupMenuItem(value: 'done', child: Text('Mark complete')),
                PopupMenuItem(value: 'zero', child: Text('Reset')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


/// Lets the player say which earlier version of a goal they already own.
///
/// "Upgrading from" lists previous equipment tiers (the DR-X355 inside a DR-X455). Ticking one removes it,
/// and everything needed to craft it, from the materials list. Other crafted parts (plates, engines…)
/// sit in a collapsed list below for anyone who wants that detail.
class _PartsSection extends StatefulWidget {
  final Project project;
  final List<PartInfo> parts;
  const _PartsSection(this.project, this.parts);
  @override
  State<_PartsSection> createState() => _PartsSectionState();
}

class _PartsSectionState extends State<_PartsSection> {
  bool _openOther = false;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final db = state.db;
    final p = widget.project;
    // Equipment tiers only (drills, armor, weapons…), not gemstones or other kinds of material.
    bool isGear(PartInfo x) => const {
      'Weapons',
      'Armor',
      'Tools',
      'Accessories',
    }.contains(db.byId(x.id)?.group);
    final gear = widget.parts.where(isGear).toList();
    final other = widget.parts.where((x) => !isGear(x)).toList();
    if (gear.isEmpty && other.isEmpty) return const SizedBox.shrink();

    Widget clearButton() => TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(0, 28),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: () => state.clearOwned(p),
      child: const Text('Clear'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (gear.isNotEmpty) ...[
          const SizedBox(height: 20),
          SectionTitle(
            'Upgrading from',
            trailing: p.owned.isNotEmpty ? clearButton() : null,
          ),
          Panel(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Already own an earlier version? Tick it. Its materials are taken off the list below, so you only collect what the upgrade needs.',
                  style: TextStyle(
                    color: context.pal.textDim,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                for (final part in gear) _PartRow(p, part, showParent: true),
              ],
            ),
          ),
        ],
        if (other.isNotEmpty) ...[
          const SizedBox(height: 8),
          SectionTitle(
            'Other parts you have',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (other.any((x) => x.covered > 0))
                  Text(
                    '${other.where((x) => x.covered > 0).length} owned',
                    style: TextStyle(color: context.pal.accent, fontSize: 12),
                  ),
                if (gear.isEmpty && p.owned.isNotEmpty) clearButton(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _openOther ? 'Collapse' : 'Expand',
                  icon: Icon(
                    _openOther
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _openOther = !_openOther),
                ),
              ],
            ),
          ),
          if (_openOther)
            Panel(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 6),
              child: Column(
                children: [for (final part in other) _PartRow(p, part)],
              ),
            ),
        ],
      ],
    );
  }
}

class _PartRow extends StatelessWidget {
  final Project project;
  final PartInfo part;

  /// Show "Upgrades into <parent>" under the name (used for the equipment tiers).
  final bool showParent;
  const _PartRow(this.project, this.part, {this.showParent = false});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final db = state.db;
    final item = db.byId(part.id);
    final need = part.need.ceil();
    final have = part.covered.ceil();
    final covered = have >= need;
    final color = item == null ? context.pal.text : rarityColor(context, item.rarity);
    final indent = part.depth.clamp(0, 4) * 16.0;

    Future<void> editCount() async {
      final v = await askNumber(
        context,
        'How many ${db.nameOf(part.id)} do you have?',
        initial: have,
        hint: 'Need $need',
      );
      if (v != null) state.setOwned(project, part.id, v > need ? need : v);
    }

    Widget control;
    if (need == 1) {
      control = Checkbox(
        value: covered,
        onChanged: (v) => state.setOwned(project, part.id, v == true ? 1 : 0),
      );
    } else {
      control = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline_rounded, size: 22),
            onPressed: have > 0
                ? () => state.setOwned(project, part.id, have - 1)
                : null,
          ),
          InkWell(
            onTap: editCount,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(
                '$have/$need',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: covered ? context.pal.accent : context.pal.text,
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.add_circle_rounded,
              size: 22,
              color: context.pal.accent,
            ),
            onPressed: have < need
                ? () => state.setOwned(project, part.id, have + 1)
                : null,
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Row(
        children: [
          ItemIcon(part.id, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  db.nameOf(part.id),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                if (showParent && part.parent != null)
                  Text(
                    'Upgrades into ${db.nameOf(part.parent!)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.pal.textDim,
                    ),
                  ),
                Text(
                  covered
                      ? 'You have it - its materials are removed'
                      : have > 0
                      ? 'Have $have, crafting ${need - have} more'
                      : 'Need ${fmtNum(need)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: covered
                        ? context.pal.accent
                        : context.pal.textDim,
                  ),
                ),
              ],
            ),
          ),
          control,
        ],
      ),
    );
  }
}
