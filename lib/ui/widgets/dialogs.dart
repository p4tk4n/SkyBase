import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/item.dart';
import '../../services/app_state.dart';
import '../theme.dart';

class _NumberDialog extends StatefulWidget {
  final String title;
  final int initial;
  final String? hint;
  const _NumberDialog(this.title, this.initial, this.hint);
  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final TextEditingController c = TextEditingController(
    text: widget.initial.toString(),
  );
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, int.tryParse(c.text.trim()));

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: c,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(hintText: widget.hint),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('OK')),
    ],
  );
}

Future<int?> askNumber(
  BuildContext context,
  String title, {
  int initial = 1,
  String? hint,
}) => showDialog<int>(
  context: context,
  builder: (_) => _NumberDialog(title, initial, hint),
);

class _TextDialog extends StatefulWidget {
  final String title;
  final String initial;
  const _TextDialog(this.title, this.initial);
  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController c = TextEditingController(
    text: widget.initial,
  );
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: c,
      autofocus: true,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, c.text),
        child: const Text('OK'),
      ),
    ],
  );
}

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextDialog(title, initial),
);

Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  String action = 'Delete',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Lets the user pick (or create) a project, then asks how many to make, and adds [item] as a goal.
Future<void> addToProjectFlow(BuildContext context, Item item) async {
  final state = context.read<AppState>();
  final messenger = ScaffoldMessenger.of(context);
  final picked = await showModalBottomSheet<Object>(
    context: context,
    backgroundColor: context.pal.surface,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Add "${item.name}" to…',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          for (final p in state.projects)
            ListTile(
              leading: const Icon(Icons.checklist_rounded),
              title: Text(p.name),
              subtitle: Text(
                '${p.targets.length} goal${p.targets.length == 1 ? '' : 's'}',
              ),
              onTap: () => Navigator.pop(ctx, p),
            ),
          ListTile(
            leading: Icon(
              Icons.add_circle_outline,
              color: context.pal.accent,
            ),
            title: const Text('New project'),
            onTap: () => Navigator.pop(ctx, 'new'),
          ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;

  Project project;
  if (picked == 'new') {
    final name = await askText(context, 'Project name', initial: item.name);
    if (name == null || !context.mounted) return;
    project = state.createProject(name);
  } else {
    project = picked as Project;
  }
  final qty = await askNumber(context, 'How many?', initial: 1);
  if (qty == null || qty < 1) return;
  state.addTarget(project, item.id, qty);
  messenger.showSnackBar(
    SnackBar(content: Text('Added ${qty}× ${item.name} to "${project.name}"')),
  );
}
