import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class AssetLocationsScreen extends StatefulWidget {
  final MenuModule permission;
  const AssetLocationsScreen({super.key, required this.permission});

  @override
  State<AssetLocationsScreen> createState() => _AssetLocationsScreenState();
}

class _AssetLocationsScreenState extends State<AssetLocationsScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('asset_locations')
          .select('id, code, name, description, is_active')
          .order('name');
      setState(() {
        _rows = List<Map<String, dynamic>>.from(res);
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
    final codeCtrl = TextEditingController(text: existing?['code'] as String? ?? '');
    final nameCtrl = TextEditingController(text: existing?['name'] as String? ?? '');
    final descCtrl = TextEditingController(text: existing?['description'] as String? ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Lokasi Aset' : 'Tambah Lokasi Aset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeCtrl,
              enabled: !isEdit,
              decoration: const InputDecoration(labelText: 'Kode Lokasi *'),
            ),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Lokasi *'),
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

    if (ok == true && codeCtrl.text.trim().isNotEmpty && nameCtrl.text.trim().isNotEmpty) {
      try {
        if (isEdit) {
          await _supabase.from('asset_locations').update({
            'name': nameCtrl.text.trim(),
            'description': descCtrl.text.trim(),
          }).eq('id', existing['id']);
        } else {
          await _supabase.from('asset_locations').insert({
            'code': codeCtrl.text.trim(),
            'name': nameCtrl.text.trim(),
            'description': descCtrl.text.trim(),
          });
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
        }
      }
    }
  }

  Future<void> _delete(int id) async {
    try {
      await _supabase.from('asset_locations').delete().eq('id', id);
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
          : _rows.isEmpty
              ? const Center(child: Text('Belum ada data Master Lokasi.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final r = _rows[i];
                      return ListTile(
                        leading: const Icon(Icons.place_outlined),
                        title: Text('${r['code']} — ${r['name']}'),
                        subtitle: Text(r['description'] as String? ?? '-'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.permission.canEdit)
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _openForm(existing: r),
                              ),
                            if (widget.permission.canDelete)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _delete(r['id'] as int),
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
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Tambah Lokasi'),
            )
          : null,
    );
  }
}

class AssetAlertsMasterScreen extends StatefulWidget {
  final MenuModule permission;
  const AssetAlertsMasterScreen({super.key, required this.permission});

  @override
  State<AssetAlertsMasterScreen> createState() => _AssetAlertsMasterScreenState();
}

class _AssetAlertsMasterScreenState extends State<AssetAlertsMasterScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('asset_alerts')
          .select('id, name, interval_days, description')
          .order('name');
      setState(() {
        _rows = List<Map<String, dynamic>>.from(res);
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
    final nameCtrl = TextEditingController(text: existing?['name'] as String? ?? '');
    final daysCtrl = TextEditingController(
      text: (existing?['interval_days'] ?? 30).toString(),
    );
    final descCtrl = TextEditingController(text: existing?['description'] as String? ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Master Alert' : 'Tambah Master Alert'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Alert * (mis. Servis Berkala)'),
            ),
            TextField(
              controller: daysCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Interval (hari) *'),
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

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final days = int.tryParse(daysCtrl.text.trim()) ?? 30;
      try {
        if (isEdit) {
          await _supabase.from('asset_alerts').update({
            'name': nameCtrl.text.trim(),
            'interval_days': days,
            'description': descCtrl.text.trim(),
          }).eq('id', existing['id']);
        } else {
          await _supabase.from('asset_alerts').insert({
            'name': nameCtrl.text.trim(),
            'interval_days': days,
            'description': descCtrl.text.trim(),
          });
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
        }
      }
    }
  }

  Future<void> _delete(int id) async {
    try {
      await _supabase.from('asset_alerts').delete().eq('id', id);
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
          : _rows.isEmpty
              ? const Center(child: Text('Belum ada data Master Alert.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final r = _rows[i];
                      return ListTile(
                        leading: const Icon(Icons.notifications_active_outlined),
                        title: Text(r['name'] as String),
                        subtitle: Text('Setiap ${r['interval_days']} hari • ${r['description'] ?? '-'}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.permission.canEdit)
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _openForm(existing: r),
                              ),
                            if (widget.permission.canDelete)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _delete(r['id'] as int),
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
              icon: const Icon(Icons.add_alert_outlined),
              label: const Text('Tambah Alert'),
            )
          : null,
    );
  }
}
