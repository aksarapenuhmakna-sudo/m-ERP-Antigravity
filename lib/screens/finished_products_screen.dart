import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class FinishedProductsScreen extends StatefulWidget {
  final MenuModule permission;
  const FinishedProductsScreen({super.key, required this.permission});

  @override
  State<FinishedProductsScreen> createState() => _FinishedProductsScreenState();
}

class _FinishedProductsScreenState extends State<FinishedProductsScreen> {
  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _warehouses = [];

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
          .from('finished_products')
          .select(
            'id, code, name, description, unit, current_stock, hpp, production_cost, '
            'selling_price, warehouse_id, warehouses(name)',
          )
          .order('name')
          .range(0, 99);
      final whRes = await _supabase
          .from('warehouses')
          .select('id, name')
          .eq('is_active', true)
          .order('name');
      setState(() {
        _items = List<Map<String, dynamic>>.from(res);
        _warehouses = List<Map<String, dynamic>>.from(whRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  String _warehouseName(int? id) {
    if (id == null) return '- Pilih Gudang -';
    for (final w in _warehouses) {
      if (w['id'] == id) return (w['name'] as String?) ?? '-';
    }
    return '- Pilih Gudang -';
  }

  Future<int?> _pickWarehouse(BuildContext parentContext, int? currentId) async {
    FocusScope.of(parentContext).unfocus();
    return showModalBottomSheet<int?>(
      context: parentContext,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Pilih Gudang', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const Divider(height: 1),
            ListTile(
              title: const Text('- Tanpa Gudang -'),
              trailing: currentId == null ? const Icon(Icons.check, color: Color(0xFF0F766E)) : null,
              onTap: () => Navigator.pop(ctx, -1),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _warehouses.length,
                itemBuilder: (ctx, i) {
                  final w = _warehouses[i];
                  final id = w['id'] as int;
                  return ListTile(
                    title: Text((w['name'] as String?) ?? '-'),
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
    final descCtrl = TextEditingController(text: existing?['description'] as String? ?? '');
    final unitCtrl = TextEditingController(text: existing?['unit'] as String? ?? 'Unit');
    final stockCtrl = TextEditingController(text: (existing?['current_stock'] ?? 0).toString());
    int? warehouseId = existing?['warehouse_id'] as int?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isEdit ? 'Edit Barang Jadi' : 'Tambah Master Barang Jadi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  enabled: !isEdit,
                  decoration: const InputDecoration(labelText: 'Kode Barang Jadi *'),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Barang Jadi *'),
                ),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Keterangan'),
                ),
                TextField(
                  controller: unitCtrl,
                  decoration: const InputDecoration(labelText: 'Satuan * (Unit, pcs, box)'),
                ),
                TextField(
                  controller: stockCtrl,
                  enabled: !isEdit,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: isEdit
                        ? 'Stock Saat Ini (tambah lewat tombol Produksi)'
                        : 'Stock Awal (migrasi awal)',
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await _pickWarehouse(ctx, warehouseId);
                    if (picked == -1) {
                      setDlg(() => warehouseId = null);
                    } else if (picked != null) {
                      setDlg(() => warehouseId = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Gudang',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(_warehouseName(warehouseId)),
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
      final initialStock = double.tryParse(stockCtrl.text.trim()) ?? 0;
      try {
        if (isEdit) {
          await _supabase.from('finished_products').update({
            'name': nameCtrl.text.trim(),
            'description': descCtrl.text.trim(),
            'unit': unitCtrl.text.trim(),
            'warehouse_id': warehouseId,
          }).eq('id', existing['id']);
        } else {
          await _supabase.from('finished_products').insert({
            'code': codeCtrl.text.trim(),
            'name': nameCtrl.text.trim(),
            'description': descCtrl.text.trim(),
            'unit': unitCtrl.text.trim(),
            'current_stock': initialStock,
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

  /// Tambah stok hasil produksi: otomatis potong stok Bahan Baku sesuai Komposisi Produk
  Future<void> _produceDialog(Map<String, dynamic> product) async {
    final qtyCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    List<Map<String, dynamic>> comps = [];

    try {
      final compRes = await _supabase
          .from('product_compositions')
          .select('qty_required, raw_materials(code, name, unit, current_stock)')
          .eq('finished_product_id', product['id']);
      comps = List<Map<String, dynamic>>.from(compRes);
    } catch (_) {}

    if (!mounted) return;
    if (comps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Barang Jadi ini belum punya formula Komposisi Produk. Isi Komposisi Produk dulu.'),
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
          return AlertDialog(
            title: Text('Produksi ${product['name']}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Jumlah Barang Jadi (${product['unit']}) *',
                    ),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Catatan Produksi'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Bahan Baku yang otomatis terpotong:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  ...comps.map((c) {
                    final raw = c['raw_materials'] as Map?;
                    final req = ((c['qty_required'] as num?)?.toDouble() ?? 0) * qty;
                    final cur = (raw?['current_stock'] as num?)?.toDouble() ?? 0;
                    return Text(
                      '• ${raw?['name'] ?? '-'}: -${req.toStringAsFixed(2)} ${raw?['unit'] ?? ''} (Stok: $cur)',
                      style: TextStyle(
                        fontSize: 12,
                        color: cur < req ? Colors.red : Colors.grey[800],
                      ),
                    );
                  }),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Proses & Potong Bahan'),
              ),
            ],
          );
        },
      ),
    );

    final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
    if (ok == true && qty > 0) {
      try {
        await _supabase.rpc('produce_finished_product', params: {
          'p_product_id': product['id'],
          'p_qty': qty,
          'p_notes': notesCtrl.text.trim(),
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Berhasil menambah $qty ${product['unit']} & memotong bahan baku sesuai komposisi!',
              ),
            ),
          );
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal produksi: $e')));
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
                hintText: 'Cari kode atau nama barang jadi...',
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
                    ? const Center(child: Text('Belum ada data Barang Jadi.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final item = filtered[idx];
                            final whName = (item['warehouses'] as Map?)?['name'] as String? ?? '-';
                            return ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.inventory_outlined)),
                              title: Text('${item['code']} — ${item['name']}'),
                              subtitle: Text(
                                'Stok: ${item['current_stock']} ${item['unit']} • Gudang: $whName\n'
                                'HPP: Rp ${item['hpp']} • Harga Jual: Rp ${item['selling_price']}',
                              ),
                              isThreeLine: true,
                              trailing: widget.permission.canAdd || widget.permission.canEdit
                                  ? FilledButton.tonal(
                                      onPressed: () => _produceDialog(item),
                                      child: const Text('+ Produksi'),
                                    )
                                  : null,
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
              label: const Text('Tambah Barang Jadi'),
            )
          : null,
    );
  }
}
