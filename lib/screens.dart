import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'export.dart';
import 'store.dart';

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
void open(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

Future<String?> ask(BuildContext c, String title, [String initial = '']) {
  var value = initial;
  return showDialog<String>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextFormField(initialValue: initial, autofocus: true, onChanged: (v) => value = v),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, value.trim()), child: const Text('OK')),
      ],
    ),
  );
}

Widget exportMenu(String title, List<List<String>> Function() rows) => PopupMenuButton<String>(
      icon: const Icon(Icons.ios_share),
      onSelected: (t) => export(title, rows(), t),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'pdf', child: Text('Share as PDF')),
        PopupMenuItem(value: 'xlsx', child: Text('Share as Excel')),
        PopupMenuItem(value: 'docx', child: Text('Share as Word')),
      ],
    );

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final name = TextEditingController(), pin = TextEditingController();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
            Image.asset('assets/logo.png', height: 180),
            Text('Ibrahim Poultry', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 24),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'User name')),
            const SizedBox(height: 12),
            TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PIN')),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                if (!store.login(name.text, pin.text)) toast(context, 'Wrong name or PIN');
              },
              child: const Text('Log in'),
            ),
          ]),
        ),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});
  Widget tile(BuildContext c, IconData i, String t, Widget page, [String? sub]) => Card(
        child: ListTile(
          leading: Icon(i),
          title: Text(t),
          subtitle: sub == null ? null : Text(sub),
          onTap: () => open(c, page),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('IPMS: ${store.user!['name']}'), actions: [
          IconButton(
              icon: const Icon(Icons.password),
              tooltip: 'Change my PIN',
              onPressed: () async {
                final p = await ask(context, 'New PIN');
                if (p != null && p.length >= 4) {
                  store.user!['pin'] = p;
                  await store.save();
                  if (context.mounted) toast(context, 'PIN changed');
                } else if (p != null && context.mounted) {
                  toast(context, 'Use at least 4 digits');
                }
              }),
          IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Log out',
              onPressed: () {
                store.user = null;
                store.save();
              }),
        ]),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          for (final m in store.modules)
            tile(context, Icons.assignment, m, Records(m), '${store.records(m).length} records'),
          tile(context, Icons.insights, 'Weekly Analysis', const Weekly()),
          if (store.isAdmin) ...[
            tile(context, Icons.approval, 'Approvals', const Approvals(), '${store.pending.length} waiting'),
            tile(context, Icons.group, 'Users', const Users()),
          ],
        ]),
      );
}

class Records extends StatelessWidget {
  final String module;
  const Records(this.module, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: Text(module), actions: [
            if (store.canCustomize)
              IconButton(icon: const Icon(Icons.tune), tooltip: 'Customize form', onPressed: () => open(context, Customize(module))),
            exportMenu(module, () => tableFor(module)),
          ]),
          floatingActionButton: FloatingActionButton.extended(
              onPressed: () => open(context, Entry(module)), icon: const Icon(Icons.add), label: const Text('Add record')),
          body: store.records(module).isEmpty
              ? const Center(child: Text('No records yet. Tap Add record.'))
              : ListView(children: [
                  for (final r in store.records(module))
                    ListTile(
                      title: Text('${r['date']}'),
                      subtitle: Text((r['values'] as Map).entries.where((e) => !'${e.value}'.startsWith('/')).map((e) => '${e.key}: ${e.value}').join(', ')),
                      trailing: const Icon(Icons.edit),
                      onTap: () => open(context, Entry(module, old: r)),
                    ),
                ]),
        ),
      );
}

class Entry extends StatefulWidget {
  final String module;
  final Map<String, dynamic>? old;
  const Entry(this.module, {this.old, super.key});
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  final form = GlobalKey<FormState>();
  late final values = Map<String, dynamic>.from(widget.old?['values'] ?? {});
  late String date = widget.old?['date'] ?? DateTime.now().toIso8601String().substring(0, 10);

  Future<void> photo(String key, ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 70, maxWidth: 1600);
    if (x == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final saved = await File(x.path).copy('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg');
    if (mounted) setState(() => values[key] = saved.path);
  }

  Widget field(String spec) {
    final parts = spec.split(':');
    final label = parts[0], type = parts[1];
    if (type == 'p') {
      return Column(children: [
        Text(label),
        if (values[label] != null) Image.file(File(values[label]), height: 220),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton.icon(onPressed: () => photo(label, ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text('Camera')),
          TextButton.icon(onPressed: () => photo(label, ImageSource.gallery), icon: const Icon(Icons.image), label: const Text('Gallery')),
        ]),
      ]);
    }
    return TextFormField(
      initialValue: '${values[label] ?? ''}',
      decoration: InputDecoration(labelText: label),
      keyboardType: type == 'n' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      validator: (v) => type == 'n' && v!.isNotEmpty && (double.tryParse(v) ?? -1) < 0 ? 'Enter a number, 0 or more' : null,
      onChanged: (v) => values[label] = v,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.module)),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(date),
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: DateTime.parse(date), firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) setState(() => date = d.toIso8601String().substring(0, 10));
                },
              ),
              for (final f in store.fields(widget.module)) Padding(padding: const EdgeInsets.only(top: 12), child: field(f)),
              const SizedBox(height: 16),
              FilledButton(
                child: const Text('Save record'),
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  final msg = await store.submit({
                    'kind': 'record',
                    'module': widget.module,
                    'isNew': widget.old == null,
                    'data': {
                      'id': widget.old?['id'] ?? '${DateTime.now().microsecondsSinceEpoch}',
                      'module': widget.module,
                      'date': date,
                      'values': values,
                      'by': widget.old?['by'] ?? store.user!['name'],
                    },
                  });
                  if (!context.mounted) return;
                  toast(context, msg);
                  Navigator.pop(context);
                },
              ),
            ]),
          ),
        ),
      );
}

class Customize extends StatefulWidget {
  final String module;
  const Customize(this.module, {super.key});
  @override
  State<Customize> createState() => _CustomizeState();
}

class _CustomizeState extends State<Customize> {
  late final fields = store.fields(widget.module);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Customize form'), actions: [
          TextButton(
            onPressed: () async {
              final msg = await store.submit({'kind': 'fields', 'module': widget.module, 'fields': fields});
              if (!context.mounted) return;
              toast(context, msg);
              Navigator.pop(context);
            },
            child: const Text('Save form'),
          ),
        ]),
        body: ListView(children: [
          for (final f in fields)
            ListTile(
              title: Text(f.split(':').first),
              subtitle: Text({'n': 'Number', 't': 'Text', 'p': 'Photo'}[f.split(':').last]!),
              trailing: IconButton(icon: const Icon(Icons.delete), onPressed: () => setState(() => fields.remove(f))),
            ),
          for (final t in {'t': 'Add text field', 'n': 'Add number field', 'p': 'Add photo field'}.entries)
            TextButton(
              child: Text(t.value),
              onPressed: () async {
                final n = (await ask(context, 'Field name'))?.replaceAll(':', ' ');
                if (n == null || n.isEmpty || fields.any((f) => f.split(':').first == n)) return;
                setState(() => fields.add('$n:${t.key}'));
              },
            ),
        ]),
      );
}

class Weekly extends StatelessWidget {
  const Weekly({super.key});
  @override
  Widget build(BuildContext context) {
    final data = store.weekly();
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Analysis'), actions: [
        exportMenu('Weekly Analysis', () => [['Measure', 'Value'], for (final e in data.entries) [e.key, e.value]]),
      ]),
      body: ListView(children: [
        for (final e in data.entries) ListTile(title: Text(e.key), trailing: Text(e.value)),
      ]),
    );
  }
}

class Approvals extends StatelessWidget {
  const Approvals({super.key});
  String describe(Map c) {
    if (c['kind'] == 'fields') return 'Current: ${store.fields(c['module']).join(', ')}\nNew: ${(c['fields'] as List).join(', ')}';
    final old = store.records(c['module']).where((r) => r['id'] == c['data']['id']);
    return 'Current: ${old.isEmpty ? '' : '${old.first['date']} ${old.first['values']}'}\nNew: ${c['data']['date']} ${c['data']['values']}';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('Approvals')),
          body: ListView(children: [
            for (var i = 0; i < store.pending.length; i++)
              Card(
                child: Column(children: [
                  ListTile(title: Text('${store.pending[i]['module']} by ${store.pending[i]['by']}'), subtitle: Text(describe(store.pending[i]))),
                  OverflowBar(children: [
                    TextButton(onPressed: () => store.decide(i, false), child: const Text('Reject')),
                    FilledButton(onPressed: () => store.decide(i, true), child: const Text('Approve')),
                  ]),
                ]),
              ),
          ]),
        ),
      );
}

class Users extends StatelessWidget {
  const Users({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Users')),
          body: ListView(children: [
            for (final u in store.users) ListTile(title: Text(u['name']), subtitle: Text(u['role'])),
            for (final role in ['operator', 'manager', 'admin'])
              TextButton(
                child: Text('Add $role'),
                onPressed: () async {
                  final n = await ask(context, 'User name');
                  if (n == null || n.isEmpty || !context.mounted) return;
                  if (store.users.any((u) => u['name'] == n)) {
                    toast(context, 'That name is taken');
                    return;
                  }
                  final p = await ask(context, 'PIN (at least 4 digits)');
                  if (p == null || p.length < 4) return;
                  store.users.add({'name': n, 'pin': p, 'role': role});
                  await store.save();
                },
              ),
          ]),
        ),
      );
}
