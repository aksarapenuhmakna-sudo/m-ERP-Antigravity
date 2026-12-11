import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class RawMaterialsScreen extends StatefulWidget {
  final MenuModule permission;
  const RawMaterialsScreen({super.key, required this.permission});

  @override
  State<RawMaterialsScreen> createState() => _RawMaterialsScreenState();
}

class _RawMaterialsScreenState extends State<RawMaterialsScreen> {
  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _warehouses = [];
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
          .from('raw_materials')
          .select(
            'id, code, name, unit, unit_price, min_stock, current_stock, '
            'warehouse_id, division_id, warehouses(name), divisions(name)',
          )
          .order('name')
          .range(0, 199);
      final whRes = await _supabase
          .from('warehouses')
          .select('id, name')
          .eq('is_active', true)
          .order('name');
      final divRes = await _supabase
          .from('divisions')
          .select('id, name')
          .eq('is_active', true)
          .order('name');

      setState(() {
        _items = List<Map<String, dynamic>>.from(res);
        _warehouses = List<Map<String, dynamic>>.from(whRes);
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

  String _nameFor(List<Map<String, dynamic>> list, int? id, String fallback) {
    if (id == null) return fallback;
    for (final row in list) {
      if (row['id'] == id) return (row['name'] as String?) ?? fallback;
    }
    return fallback;
  }

  Future<int?> _pickFromList(
    BuildContext parentContext,
    String title,
    List<Map<String, dynamic>> list,
    int? currentId,
  ) async {
    FocusScope.of(parentContext).unfocus();
    return showModalBottomSheet<int?>(
      context: parentContext,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
            const Divider(height: 1),
            ListTile(
              title: const Text('- Kosongkan -'),
              trailing: currentId == null ? const Icon(Icons.check, color: Color(0xFF0F766E)) : null,
              onTap: () => Navigator.pop(ctx, -1),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: list.length,
                itemBuilder: (ctx, i) {
                  final row = list[i];
                  final id = row['id'] as int;
                  return ListTile(
                    title: Text((row['name'] as String?) ?? '-'),
                    trailing: currentId == id ? const Icon(Icons.check, color: Color(0xFF0F766E)) : null,
                    onTap: () => Navigator.pop(ctx, id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(text: existing?['code'] as String? ?? '');
    final nameCtrl = TextEditingController(text: existing?['name'] as String? ?? '');
    final unitCtrl = TextEditingController(text: existing?['unit'] as String? ?? 'pcs');
    final priceCtrl = TextEditingController(text: (existing?['unit_price'] ?? 0).toString());
    final stockCtrl = TextEditingController(text: (existing?['current_stock'] ?? 0).toString());
    final minCtrl = TextEditingController(text: (existing?['min_stock'] ?? 0).toString());
    int? warehouseId = existing?['warehouse_id'] as int?;
    int? divisionId = existing?['division_id'] as int?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isEdit ? 'Edit Bahan Baku' : 'Tambah Bahan Baku'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  enabled: !isEdit,
                  decoration: const InputDecoration(labelText: 'Kode Bahan Baku *'),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Bahan Baku *'),
                ),
                TextField(
                  controller: unitCtrl,
                  decoration: const InputDecoration(labelText: 'Satuan * (Butir, Buah, Meter, Kg)'),
                ),
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Harga Satuan (Rp) *'),
                ),
                TextField(
                  controller: stockCtrl,
                  enabled: !isEdit,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: isEdit ? 'Stock Saat Ini (ubah lewat Mutasi)' : 'Stock Awal',
                  ),
                ),
                TextField(
                  controller: minCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Minimum Stock'),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await _pickFromList(ctx, 'Pilih Divisi', _divisions, divisionId);
                    if (picked == -1) {
                      setDlg(() => divisionId = null);
                    } else if (picked != null) {
                      setDlg(() => divisionId = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Divisi',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(_nameFor(_divisions, divisionId, '- Pilih Divisi -')),
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await _pickFromList(ctx, 'Pilih Gudang', _warehouses, warehouseId);
                    if (picked == -1) {
                      setDlg(() => warehouseId = null);
                    } else if (picked != null) {
                      setDlg(() => warehouseId = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Gudang Utama',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(_nameFor(_warehouses, warehouseId, '- Pilih Gudang -')),
                  ),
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

    if (ok == true && codeCtrl.text.trim().isNotEmpty && nameCtrl.text.trim().isNotEmpty) {
      final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
      final minStock = double.tryParse(minCtrl.text.trim()) ?? 0;
      final initialStock = double.tryParse(stockCtrl.text.trim()) ?? 0;
      try {
        if (isEdit) {
          await _supabase.from('raw_materials').update({
            'name': nameCtrl.text.trim(),
            'unit': unitCtrl.text.trim(),
            'unit_price': price,
            'min_stock': minStock,
            'division_id': divisionId,
            'warehouse_id': warehouseId,
          }).eq('id', existing['id']);
        } else {
          await _supabase.from('raw_materials').insert({
            'code': codeCtrl.text.trim(),
            'name': nameCtrl.text.trim(),
            'unit': unitCtrl.text.trim(),
            'unit_price': price,
            'current_stock': initialStock,
            'min_stock': minStock,
            'division_id': divisionId,
            'warehouse_id': warehouseId,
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
        ? _items
        : _items
            .where((i) =>
                (i['name'] as String).toLowerCase().contains(q) ||
                (i['code'] as String).toLowerCase().contains(q))
            .toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Cari kode atau nama bahan baku...',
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
                    ? const Center(child: Text('Belum ada data Bahan Baku.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final item = filtered[idx];
                            final stock = (item['current_stock'] as num).toDouble();
                            final min = (item['min_stock'] as num).toDouble();
                            final price = (item['unit_price'] as num?)?.toDouble() ?? 0;
                            final low = stock <= min;
                            final divName = (item['divisions'] as Map?)?['name'] as String? ?? '-';
                            final whName = (item['warehouses'] as Map?)?['name'] as String? ?? '-';

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: low ? Colors.orange : const Color(0xFF0F766E),
                                child: Icon(
                                  low ? Icons.warning_amber_rounded : Icons.category_outlined,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text('${item['code']} — ${item['name']}'),
                              subtitle: Text(
                                'Harga: Rp ${price.toStringAsFixed(0)}/${item['unit']} • Min: $min\n'
                                'Divisi: $divName • Gudang: $whName',
                              ),
                              isThreeLine: true,
                              trailing: Text(
                                '$stock ${item['unit']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: low ? Colors.red : Colors.teal[800],
                                ),
                              ),
                              onTap: widget.permission.canEdit ? () => _openForm(existing: item) : null,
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
              icon: const Icon(Icons.add),
              label: const Text('Tambah Bahan Baku'),
            )
          : null,
    );
  }
}
