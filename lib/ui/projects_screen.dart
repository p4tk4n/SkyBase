import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import 'project_screen.dart';
import 'theme.dart';
import 'widgets/dialogs.dart';
import 'widgets/item_icon.dart';

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Projects',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final name = await askText(context, 'Project name');
          if (name == null || !context.mounted) return;
          final p = state.createProject(name);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ProjectScreen(p.id)),
          );
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('New project'),
      ),
      body: state.projects.isEmpty
          ? const _Empty()
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: state.projects.length,
              itemBuilder: (_, i) {
                final p = state.projects[i];
                final mats = state.materials(p);
                final done = mats.entries
                    .where((e) => (p.collected[e.key] ?? 0) >= e.value)
                    .length;
                final frac = mats.isEmpty ? 0.0 : done / mats.length;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ProjectScreen(p.id)),
                  ),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              mats.isEmpty ? '' : '$done / ${mats.length}',
                              style: TextStyle(
                                color: context.pal.textDim,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (p.targets.isEmpty)
                          Text(
                            'No goals yet - open an item and tap "Add to project".',
                            style: TextStyle(
                              color: context.pal.textDim,
                              fontSize: 12.5,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final t in p.targets.take(8))
                                ItemIcon(
                                  t.id,
                                  size: 40,
                                  qty: t.qty > 1 ? t.qty : null,
                                ),
                            ],
                          ),
                        if (mats.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: frac,
                              minHeight: 6,
                              backgroundColor: context.pal.surface2,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.checklist_rounded, size: 56, color: context.pal.textDim),
          SizedBox(height: 12),
          Text(
            'No projects yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 6),
          Text(
            'A project is a shopping list for something you want to build. Add a drill, armor piece or weapon and SkyBase lists every base material to collect.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.pal.textDim, height: 1.4),
          ),
        ],
      ),
    ),
  );
}
