import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class StockMovementsScreen extends StatefulWidget {
  final MenuModule permission;
  const StockMovementsScreen({super.key, required this.permission});

  @override
  State<StockMovementsScreen> createState() => _StockMovementsScreenState();
}

class _StockMovementsScreenState extends State<StockMovementsScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _movements = [];
  List<Map<String, dynamic>> _rawMaterials = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final movRes = await _supabase
          .from('stock_movements')
          .select('id, movement_type, item_type, qty, notes, is_confirmed, created_at, raw_materials(code, name, unit)')
          .order('id', ascending: false)
          .range(0, 49);

      final rawRes = await _supabase
          .from('raw_materials')
          .select('id, code, name, unit')
          .eq('is_active', true)
          .order('name');

      setState(() {
        _movements = List<Map<String, dynamic>>.from(movRes);
        _rawMaterials = List<Map<String, dynamic>>.from(rawRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _addMovement() async {
    if (_rawMaterials.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan Master Bahan Baku terlebih dahulu.')),
      );
      return;
    }

    int selectedRawId = _rawMaterials.first['id'] as int;
    String movType = 'IN';
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Catat Mutasi Stock'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: selectedRawId,
                  decoration: const InputDecoration(labelText: 'Bahan Baku *'),
                  items: _rawMaterials
                      .map((r) => DropdownMenuItem<int>(
                            value: r['id'] as int,
                            child: Text('${r['code']} - ${r['name']}'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedRawId = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: movType,
                  decoration: const InputDecoration(labelText: 'Jenis Mutasi *'),
                  items: const [
                    DropdownMenuItem(value: 'IN', child: Text('Masuk (IN)')),
                    DropdownMenuItem(value: 'OUT', child: Text('Keluar (OUT)')),
                    DropdownMenuItem(value: 'ADJUST', child: Text('Penyesuaian (Set Stock)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => movType = v);
                  },
                ),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Jumlah (Qty) *'),
                ),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan Draft')),
          ],
        ),
      ),
    );

    final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
    if (ok == true && qty > 0) {
      try {
        await _supabase.from('stock_movements').insert({
          'movement_type': movType,
          'item_type': 'RAW',
          'raw_material_id': selectedRawId,
          'qty': qty,
          'notes': notesCtrl.text.trim(),
          'created_by': _supabase.auth.currentUser?.id,
        });
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
        }
      }
    }
  }

  Future<void> _confirmMovement(int id) async {
    try {
      await _supabase.rpc('confirm_stock_movement', params: {'p_movement_id': id});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stock berhasil dikonfirmasi & diperbarui!')),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal confirm: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _movements.isEmpty
              ? const Center(child: Text('Belum ada catatan mutasi stock.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _movements.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final m = _movements[idx];
                      final confirmed = (m['is_confirmed'] as bool?) ?? false;
                      final raw = m['raw_materials'] as Map?;
                      final itemName = raw != null ? '${raw['code']} - ${raw['name']}' : 'Item';
                      final unit = raw?['unit'] ?? '';

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: confirmed ? Colors.green : Colors.amber[700],
                          child: Icon(
                            confirmed ? Icons.check : Icons.pending_actions,
                            color: Colors.white,
                          ),
                        ),
                        title: Text('[${m['movement_type']}] $itemName'),
                        subtitle: Text(
                          'Qty: ${m['qty']} $unit • ${(m['notes'] as String? ?? '').isEmpty ? '-' : m['notes']}',
                        ),
                        trailing: confirmed
                            ? const Chip(label: Text('Confirmed'))
                            : (widget.permission.canConfirm
                                ? FilledButton(
                                    onPressed: () => _confirmMovement(m['id'] as int),
                                    child: const Text('Confirm'),
                                  )
                                : const Chip(label: Text('Draft'))),
                      );
                    },
                  ),
                ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: _addMovement,
              icon: const Icon(Icons.add),
              label: const Text('Catat Mutasi'),
            )
          : null,
    );
  }
}
