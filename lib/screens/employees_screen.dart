import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class EmployeesScreen extends StatefulWidget {
  final MenuModule permission;
  const EmployeesScreen({super.key, required this.permission});

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _divisions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('employees')
          .select('id, nik, full_name, division_id, position_name, golongan, base_salary, daily_allowance, overtime_rate, divisions(name)')
          .order('full_name')
          .range(0, 99);
      final divRes = await _supabase
          .from('divisions')
          .select('id, name')
          .eq('is_active', true)
          .order('name');
      setState(() {
        _rows = List<Map<String, dynamic>>.from(res);
        _divisions = List<Map<String, dynamic>>.from(divRes);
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
    final nikCtrl = TextEditingController(text: existing?['nik'] as String? ?? '');
    final nameCtrl = TextEditingController(text: existing?['full_name'] as String? ?? '');
    final posCtrl = TextEditingController(text: existing?['position_name'] as String? ?? '');
    final golCtrl = TextEditingController(text: existing?['golongan'] as String? ?? '');
    final baseCtrl = TextEditingController(text: (existing?['base_salary'] ?? 0).toString());
    final allowCtrl = TextEditingController(text: (existing?['daily_allowance'] ?? 0).toString());
    final otCtrl = TextEditingController(text: (existing?['overtime_rate'] ?? 0).toString());
    int? divId = existing?['division_id'] as int?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isEdit ? 'Edit Karyawan' : 'Tambah Karyawan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nikCtrl,
                  enabled: !isEdit,
                  decoration: const InputDecoration(labelText: 'NIK *'),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap *'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  value: divId,
                  decoration: const InputDecoration(labelText: 'Divisi'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('- Pilih Divisi -')),
                    ..._divisions.map((d) => DropdownMenuItem<int?>(
                          value: d['id'] as int,
                          child: Text(d['name'] as String),
                        )),
                  ],
                  onChanged: (v) => setDlg(() => divId = v),
                ),
                TextField(
                  controller: posCtrl,
                  decoration: const InputDecoration(labelText: 'Jabatan'),
                ),
                TextField(
                  controller: golCtrl,
                  decoration: const InputDecoration(labelText: 'Golongan'),
                ),
                TextField(
                  controller: baseCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Gaji Pokok (Rp)'),
                ),
                TextField(
                  controller: allowCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Uang Harian / Makan (Rp/hari)'),
                ),
                TextField(
                  controller: otCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Tarif Lembur (Rp/jam)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true && nikCtrl.text.trim().isNotEmpty && nameCtrl.text.trim().isNotEmpty) {
      try {
        final payload = {
          'full_name': nameCtrl.text.trim(),
          'division_id': divId,
          'position_name': posCtrl.text.trim(),
          'golongan': golCtrl.text.trim(),
          'base_salary': double.tryParse(baseCtrl.text.trim()) ?? 0,
          'daily_allowance': double.tryParse(allowCtrl.text.trim()) ?? 0,
          'overtime_rate': double.tryParse(otCtrl.text.trim()) ?? 0,
        };
        if (isEdit) {
          await _supabase.from('employees').update(payload).eq('id', existing['id']);
        } else {
          await _supabase.from('employees').insert({
            'nik': nikCtrl.text.trim(),
            ...payload,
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

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _rows
        : _rows
            .where((r) =>
                (r['full_name'] as String).toLowerCase().contains(q) ||
                (r['nik'] as String).toLowerCase().contains(q))
            .toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Cari NIK atau nama karyawan...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const Center(child: Text('Belum ada data Karyawan.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final r = filtered[i];
                            final divName = (r['divisions'] as Map?)?['name'] as String? ?? '-';
                            return ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
                              title: Text('${r['nik']} — ${r['full_name']}'),
                              subtitle: Text(
                                '$divName • ${r['position_name'] ?? '-'}\nGaji Pokok: Rp ${r['base_salary']}',
                              ),
                              isThreeLine: true,
                              onTap: widget.permission.canEdit ? () => _openForm(existing: r) : null,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.person_add),
              label: const Text('Tambah Karyawan'),
            )
          : null,
    );
  }
}
