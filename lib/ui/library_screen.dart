import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../services/app_state.dart';
import 'item_screen.dart';
import 'theme.dart';
import 'widgets/item_icon.dart';

class LibraryScreen extends StatefulWidget {
  /// When true the screen returns the tapped item id via Navigator.pop (used to add goals to a project).
  final bool pickMode;
  const LibraryScreen({super.key, this.pickMode = false});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  String _group = 'All';
  final Set<String> _rarities = {};
  bool _onlyRecipe = false;
  List<Item> _results = const [];
  bool _dirty = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _refresh(AppState s) {
    _results = s.db.search(
      _search.text,
      group: _group,
      rarities: _rarities,
      onlyRecipe: _onlyRecipe,
    );
    _dirty = false;
  }

  void _change(VoidCallback fn) => setState(() {
    fn();
    _dirty = true;
  });

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    if (_dirty) _refresh(state);
    final filtersActive = _rarities.isNotEmpty || _onlyRecipe;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pickMode ? 'Choose an item' : 'SkyBase',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Filters',
            icon: Badge(
              isLabelVisible: filtersActive,
              smallSize: 8,
              child: const Icon(Icons.tune_rounded),
            ),
            onPressed: _openFilters,
          ),
          if (!widget.pickMode)
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => showSettingsSheet(context),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => _change(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search ${state.db.items.length} items…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _change(() {});
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: itemGroups.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final g = itemGroups[i];
                return ChoiceChip(
                  label: Text(g),
                  selected: _group == g,
                  onSelected: (_) => _change(() => _group = g),
                  showCheckmark: false,
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${_results.length} item${_results.length == 1 ? '' : 's'}',
                style: TextStyle(color: context.pal.textDim, fontSize: 12),
              ),
            ),
          ),
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: Text(
                      'Nothing found',
                      style: TextStyle(color: context.pal.textDim),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 98,
                          mainAxisExtent: 108,
                          crossAxisSpacing: 6,
                          mainAxisSpacing: 6,
                        ),
                    itemCount: _results.length,
                    itemBuilder: (_, i) =>
                        _ItemCell(_results[i], onTap: () => _open(_results[i])),
                  ),
          ),
        ],
      ),
    );
  }

  void _open(Item it) {
    FocusScope.of(context).unfocus();
    if (widget.pickMode) {
      Navigator.pop(context, it.id);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ItemScreen(it.id)),
      );
    }
  }

  void _openFilters() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.pal.surface,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Rarity'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in rarityOrder)
                      FilterChip(
                        label: Text(
                          r[0] + r.substring(1).toLowerCase(),
                          style: TextStyle(
                            color: rarityColor(context, r),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        selected: _rarities.contains(r),
                        showCheckmark: false,
                        onSelected: (v) {
                          setSheet(() {});
                          _change(
                            () => v ? _rarities.add(r) : _rarities.remove(r),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Only items with a recipe'),
                  value: _onlyRecipe,
                  onChanged: (v) {
                    setSheet(() {});
                    _change(() => _onlyRecipe = v);
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setSheet(() {});
                      _change(() {
                        _rarities.clear();
                        _onlyRecipe = false;
                      });
                    },
                    child: const Text('Clear filters'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemCell extends StatelessWidget {
  final Item item;
  final VoidCallback onTap;
  const _ItemCell(this.item, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            ItemIcon(item.id, size: 58),
            const SizedBox(height: 5),
            Text(
              item.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.15,
                color: rarityColor(context, item.rarity).withAlpha(235),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showSettingsSheet(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  void say(String m) => messenger.showSnackBar(SnackBar(content: Text(m)));

  showModalBottomSheet(
    context: context,
    backgroundColor: context.pal.surface,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Consumer<AppState>(
      builder: (ctx, s, _) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Settings',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              const SectionTitle('Appearance'),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: Text('System'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: Text('Dark'),
                    ),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) => s.setThemeMode(v.first),
                ),
              ),
              const SizedBox(height: 18),
              const SectionTitle('Material lists'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Split enchanted blocks'),
                subtitle: const Text(
                  'Break e.g. Enchanted Iron Block down into Enchanted Iron in material lists.',
                ),
                value: s.splitBlocks,
                onChanged: s.setSplitBlocks,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide completed materials'),
                subtitle: const Text('In project checklists.'),
                value: s.hideDone,
                onChanged: s.setHideDone,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show stack hints'),
                subtitle: const Text('Shows "= 3 stacks + 12" next to big amounts.'),
                value: s.showStackHints,
                onChanged: s.setShowStackHints,
              ),
              const SizedBox(height: 6),
              const Text('+ / - button step'),
              const SizedBox(height: 2),
              Text(
                'How much one tap changes a collected count.',
                style: TextStyle(color: context.pal.textDim, fontSize: 12),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 1, label: Text('1')),
                    ButtonSegment(value: 8, label: Text('8')),
                    ButtonSegment(value: 64, label: Text('64 (stack)')),
                  ],
                  selected: {s.qtyStep},
                  onSelectionChanged: (v) => s.setQtyStep(v.first),
                ),
              ),
              const SizedBox(height: 18),
              const SectionTitle('Backup'),
              Text(
                'Projects only live on this phone. Copy them to the clipboard and paste them into a note to keep a backup, or to move to another phone.',
                style: TextStyle(
                  color: context.pal.textDim,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy projects'),
                      onPressed: () async {
                        if (s.projects.isEmpty) {
                          say('No projects to back up yet');
                          return;
                        }
                        await Clipboard.setData(
                          ClipboardData(text: s.exportProjects()),
                        );
                        say('Copied ${s.projects.length} project${s.projects.length == 1 ? '' : 's'} to the clipboard');
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.paste_rounded, size: 18),
                      label: const Text('Restore'),
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        try {
                          final n = s.importProjects(data?.text ?? '');
                          say('Restored $n project${n == 1 ? '' : 's'}');
                        } on FormatException {
                          say('The clipboard does not hold a SkyBase backup');
                        } catch (_) {
                          say('Could not restore that backup');
                        }
                      },
                    ),
                  ),
                ],
              ),
              const Divider(height: 28),
              Text(
                'SkyBase is an unofficial fan tool and is not affiliated with Hypixel Inc. or Mojang.\n\n'
                'Item data & recipes: NotEnoughUpdates-REPO (MIT). Item textures: FurfSky Reborn resource pack. '
                'Wiki links: hypixelskyblock.minecraft.wiki.',
                style: TextStyle(
                  color: context.pal.textDim,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
