import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class MasterOptionScreen extends StatefulWidget {
  final MenuModule permission;
  const MasterOptionScreen({super.key, required this.permission});

  @override
  State<MasterOptionScreen> createState() => _MasterOptionScreenState();
}

class _MasterOptionScreenState extends State<MasterOptionScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('master_options')
          .select('id, option_key, option_value, description')
          .order('option_key');
      setState(() {
        _items = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final keyCtrl = TextEditingController(text: existing?['option_key'] as String? ?? '');
    final valCtrl = TextEditingController(text: existing?['option_value'] as String? ?? '');
    final descCtrl = TextEditingController(text: existing?['description'] as String? ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Option' : 'Tambah Option'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: keyCtrl,
              enabled: !isEdit,
              decoration: const InputDecoration(labelText: 'Key *'),
            ),
            TextField(
              controller: valCtrl,
              decoration: const InputDecoration(labelText: 'Value *'),
            ),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Keterangan'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && keyCtrl.text.trim().isNotEmpty) {
      try {
        if (isEdit) {
          await _supabase.from('master_options').update({
            'option_value': valCtrl.text.trim(),
            'description': descCtrl.text.trim(),
          }).eq('id', existing['id']);
        } else {
          await _supabase.from('master_options').insert({
            'option_key': keyCtrl.text.trim(),
            'option_value': valCtrl.text.trim(),
            'description': descCtrl.text.trim(),
          });
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
        }
      }
    }
  }

  Future<void> _deleteItem(int id) async {
    try {
      await _supabase.from('master_options').delete().eq('id', id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal hapus: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('Belum ada data Master Option.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final item = _items[i];
                      return ListTile(
                        title: Text(item['option_key'] as String),
                        subtitle: Text(
                          '${item['option_value']}${(item['description'] as String? ?? '').isNotEmpty ? ' • ${item['description']}' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.permission.canEdit)
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _openForm(existing: item),
                              ),
                            if (widget.permission.canDelete)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _deleteItem(item['id'] as int),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Option'),
            )
          : null,
    );
  }
}
