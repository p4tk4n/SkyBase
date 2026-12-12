import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/item.dart';
import '../services/app_state.dart';
import '../services/flatten.dart';
import '../services/format.dart';
import 'theme.dart';
import 'widgets/dialogs.dart';
import 'widgets/item_icon.dart';

class ItemScreen extends StatefulWidget {
  final String itemId;
  const ItemScreen(this.itemId, {super.key});
  @override
  State<ItemScreen> createState() => _ItemScreenState();
}

class _ItemScreenState extends State<ItemScreen> {
  int _qty = 1;
  bool _tree = false;

  void _open(String id) {
    if (id == widget.itemId) return;
    if (context.read<AppState>().db.byId(id) == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => ItemScreen(id)));
  }

  Future<void> _wiki(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok)
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not open the wiki link')),
        );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the wiki link')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final db = state.db;
    final item = db.byId(widget.itemId);
    if (item == null)
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Item not found')),
      );
    final color = rarityColor(context, item.rarity);
    final flat = state.flattener;
    final hasBreakdown = flat.hasBreakdown(item.id);
    final mats = hasBreakdown ? flat.flatten(item.id, _qty) : <String, num>{};

    return Scaffold(
      appBar: AppBar(
        title: const Text(''),
        actions: [
          if (item.wiki != null)
            IconButton(
              tooltip: 'Open wiki',
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: () => _wiki(item.wiki!),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addToProjectFlow(context, item),
        icon: const Icon(Icons.playlist_add_rounded),
        label: const Text('Add to project'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          // ---- header ----
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ItemIcon(item.id, size: 84),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: color,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        item.rarity,
                        if (item.cat.isNotEmpty) item.cat,
                      ].join(' · '),
                      style: TextStyle(
                        color: color.withAlpha(200),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (item.req != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.req!,
                        style: TextStyle(
                          color: context.pal.textDim,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (item.wiki != null)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _wiki(item.wiki!),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open on the SkyBlock wiki'),
              ),
            ),
          const SizedBox(height: 16),

          // ---- description ----
          if (item.lore.isNotEmpty) ...[
            const SectionTitle('Description'),
            Panel(
              child: Text(
                item.lore.join('\n'),
                style: TextStyle(
                  color: context.pal.textDim,
                  height: 1.4,
                  fontSize: 13,
                ),
              ),
            ),
          ],

          // ---- base materials (flattened) ----
          if (hasBreakdown) ...[
            SectionTitle(
              'Base materials',
              trailing: _QtyStepper(
                value: _qty,
                onChanged: (v) => setState(() => _qty = v),
              ),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Everything you need to collect, with sub-parts already broken down.',
                    style: TextStyle(color: context.pal.textDim, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  for (final e in mats.entries)
                    _MaterialRow(e.key, e.value, onTap: () => _open(e.key)),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () => setState(() => _tree = !_tree),
                          icon: Icon(
                            _tree
                                ? Icons.expand_less_rounded
                                : Icons.account_tree_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _tree ? 'Hide recipe tree' : 'Show recipe tree',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_tree)
                    _TreeView(
                      flat.tree(item.id, _qty),
                      onOpen: _open,
                      depth: 0,
                    ),
                ],
              ),
            ),
          ],

          // ---- how to obtain ----
          const SectionTitle('How to obtain'),
          ..._obtainSections(context, item),

          // ---- used in ----
          ..._usedIn(context, item),
        ],
      ),
    );
  }

  List<Widget> _obtainSections(BuildContext context, Item item) {
    final out = <Widget>[];
    final db = context.read<AppState>().db;
    for (final r in item.recipes) {
      out.add(Panel(child: _RecipeView(item, r, onOpen: _open)));
    }
    for (final o in item.obtain) {
      switch (o.kind) {
        case 'npc':
          out.add(
            _line(
              Icons.storefront_rounded,
              'Buy from ${o.src}',
              o.cost.isEmpty
                  ? null
                  : 'Cost: ${o.cost.map((p) => '${fmtNum(p.qty)}× ${db.nameOf(p.id)}').join(', ')}'
                        '${o.qty != null && o.qty! > 1 ? '  (gives ${fmtNum(o.qty!)})' : ''}',
            ),
          );
        case 'trade':
          out.add(
            _line(
              Icons.swap_horiz_rounded,
              'Trade with ${o.src}',
              o.cost.isEmpty
                  ? null
                  : 'Cost: ${o.cost.map((p) => '${fmtNum(p.qty)}× ${db.nameOf(p.id)}').join(', ')}',
            ),
          );
        case 'drop':
          out.add(
            _line(
              Icons.pest_control_rounded,
              'Dropped by ${o.src}${o.level != null ? ' (Lv ${fmtNum(o.level!)})' : ''}',
              o.chance == null ? null : 'Drop chance: ${o.chance}',
            ),
          );
        case 'kat':
          out.add(
            _line(
              Icons.pets_rounded,
              'Upgrade at Kat${o.from != null ? ' from ${db.nameOf(o.from!)}' : ''}',
              [
                if (o.coins != null) '${fmtNum(o.coins!)} coins',
                if (o.time != null) fmtDuration(o.time!),
                ...o.cost.map((p) => '${fmtNum(p.qty)}× ${db.nameOf(p.id)}'),
              ].join(' · '),
            ),
          );
      }
    }
    if (out.isEmpty) {
      out.add(
        Panel(
          child: Row(
            children: [
              Icon(Icons.travel_explore_rounded, color: context.pal.textDim),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.wiki != null
                      ? 'No recipe or shop source in the data. This is usually found, mined or dropped in the world - check the wiki for details.'
                      : 'No recipe or shop source in the data.',
                  style: TextStyle(color: context.pal.textDim, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return out;
  }

  Widget _line(IconData icon, String title, String? sub) => Panel(
    child: Row(
      children: [
        Icon(icon, color: context.pal.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (sub != null && sub.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    sub,
                    style: TextStyle(
                      color: context.pal.textDim,
                      fontSize: 12.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _usedIn(BuildContext context, Item item) {
    final used = context.read<AppState>().db.usedIn(item.id);
    if (used.isEmpty) return const [];
    final shown = used.take(18).toList();
    return [
      const SizedBox(height: 4),
      SectionTitle('Used in (${used.length})'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final u in shown)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _open(u.id),
              child: Tooltip(message: u.name, child: ItemIcon(u.id, size: 52)),
            ),
        ],
      ),
    ];
  }
}

class _QtyStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _QtyStepper({required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _round(
        Icons.remove_rounded,
        value > 1 ? () => onChanged(value - 1) : null,
      ),
      InkWell(
        onTap: () async {
          final v = await askNumber(context, 'Quantity', initial: value);
          if (v != null && v >= 1) onChanged(v);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            '×$value',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
      ),
      _round(Icons.add_rounded, () => onChanged(value + 1)),
    ],
  );

  Widget _round(IconData i, VoidCallback? f) => SizedBox(
    width: 32,
    height: 32,
    child: IconButton.filledTonal(
      padding: EdgeInsets.zero,
      iconSize: 18,
      onPressed: f,
      icon: Icon(i),
    ),
  );
}

class _MaterialRow extends StatelessWidget {
  final String id;
  final num qty;
  final VoidCallback onTap;
  const _MaterialRow(this.id, this.qty, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final db = context.read<AppState>().db;
    final item = db.byId(id);
    final hint = stackHint(qty);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            ItemIcon(id, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    db.nameOf(id),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: item == null
                          ? context.pal.text
                          : rarityColor(context, item.rarity),
                    ),
                  ),
                  if (hint != null)
                    Text(
                      hint,
                      style: TextStyle(
                        color: context.pal.textDim,
                        fontSize: 11.5,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              '×${fmtNum(qty)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeView extends StatelessWidget {
  final Item item;
  final Recipe recipe;
  final void Function(String id) onOpen;
  const _RecipeView(this.item, this.recipe, {required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final db = context.read<AppState>().db;
    final isForge = recipe.type == 'forge';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isForge
                  ? Icons.local_fire_department_rounded
                  : Icons.grid_view_rounded,
              color: context.pal.accent,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              isForge ? 'Forge' : 'Crafting table',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            if (isForge && recipe.duration != null)
              Text(
                '⏱ ${fmtDuration(recipe.duration!)}',
                style: TextStyle(color: context.pal.textDim, fontSize: 12.5),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (!isForge && recipe.grid.length == 9)
          Row(
            children: [
              _Grid(recipe.grid, onOpen),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: context.pal.textDim,
                ),
              ),
              ItemIcon(
                item.id,
                size: 56,
                qty: recipe.count > 1 ? recipe.count : null,
              ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final p in recipe.inputs)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onOpen(p.id),
                  child: SizedBox(
                    width: 64,
                    child: Column(
                      children: [
                        ItemIcon(p.id, size: 52, qty: p.qty),
                        const SizedBox(height: 3),
                        Text(
                          db.nameOf(p.id),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.1,
                            color: context.pal.textDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  final List<String> cells;
  final void Function(String id) onOpen;
  const _Grid(this.cells, this.onOpen);

  @override
  Widget build(BuildContext context) {
    // NEU stores cells as A1,A2,A3,B1... (rows), already in reading order.
    Widget cell(String raw) {
      if (raw.isEmpty) {
        return Container(
          width: 46,
          height: 46,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: context.pal.surface2,
            borderRadius: BorderRadius.circular(8),
          ),
        );
      }
      final i = raw.lastIndexOf(':');
      final id = i > 0 ? raw.substring(0, i) : raw;
      final q = i > 0 ? num.tryParse(raw.substring(i + 1)) ?? 1 : 1;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onOpen(id),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: ItemIcon(id, size: 46, qty: q > 1 ? q : null),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < 3; r++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (var c = 0; c < 3; c++) cell(cells[r * 3 + c])],
          ),
      ],
    );
  }
}

class _TreeView extends StatelessWidget {
  final RecipeNode node;
  final void Function(String id) onOpen;
  final int depth;
  const _TreeView(this.node, {required this.onOpen, required this.depth});

  @override
  Widget build(BuildContext context) {
    final db = context.read<AppState>().db;
    final item = db.byId(node.id);
    final row = InkWell(
      onTap: () => onOpen(node.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            ItemIcon(node.id, size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                db.nameOf(node.id),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: node.terminal ? FontWeight.w500 : FontWeight.w700,
                  color: item == null ? context.pal.text : rarityColor(context, item.rarity),
                ),
              ),
            ),
            Text(
              '×${fmtNum(node.qty)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: node.terminal ? context.pal.accent : context.pal.text,
              ),
            ),
          ],
        ),
      ),
    );
    if (node.children.isEmpty) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Container(
          margin: const EdgeInsets.only(left: 14),
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: context.pal.outline, width: 2)),
          ),
          child: Column(
            children: [
              for (final c in node.children)
                _TreeView(c, onOpen: onOpen, depth: depth + 1),
            ],
          ),
        ),
      ],
    );
  }
}
