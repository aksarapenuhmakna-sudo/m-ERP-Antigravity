import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class ProductHandoverScreen extends StatefulWidget {
  final MenuModule permission;
  const ProductHandoverScreen({super.key, required this.permission});

  @override
  State<ProductHandoverScreen> createState() => _ProductHandoverScreenState();
}

class _ProductHandoverScreenState extends State<ProductHandoverScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _products = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('product_handovers')
          .select('id, handover_number, qty_produced, handover_date, notes, is_confirmed, finished_products(code, name, unit)')
          .order('id', ascending: false)
          .range(0, 49);
      final prodRes = await _supabase
          .from('finished_products')
          .select('id, code, name, unit')
          .eq('is_active', true)
          .order('name');
      setState(() {
        _rows = List<Map<String, dynamic>>.from(res);
        _products = List<Map<String, dynamic>>.from(prodRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _addHandover() async {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan Produk Jadi terlebih dahulu.')),
      );
      return;
    }

    int prodId = _products.first['id'] as int;
    final numCtrl = TextEditingController(
      text: 'ST-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    final qtyCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Catat Serah Terima Produk'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: numCtrl,
                decoration: const InputDecoration(labelText: 'No. Serah Terima *'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: prodId,
                decoration: const InputDecoration(labelText: 'Produk Jadi *'),
                items: _products
                    .map((p) => DropdownMenuItem<int>(
                          value: p['id'] as int,
                          child: Text('${p['code']} - ${p['name']}'),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDlg(() => prodId = v);
                },
              ),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Jumlah Hasil Produksi *'),
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Catatan'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan Draft')),
          ],
        ),
      ),
    );

    final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
    if (ok == true && numCtrl.text.trim().isNotEmpty && qty > 0) {
      try {
        await _supabase.from('product_handovers').insert({
          'handover_number': numCtrl.text.trim(),
          'finished_product_id': prodId,
          'qty_produced': qty,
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

  Future<void> _confirmHandover(int id) async {
    try {
      await _supabase.rpc('confirm_product_handover', params: {'p_handover_id': id});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Serah terima dikonfirmasi & stok bahan baku/produk jadi diperbarui!')),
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
          : _rows.isEmpty
              ? const Center(child: Text('Belum ada data Serah Terima Produk.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final r = _rows[idx];
                      final prod = r['finished_products'] as Map?;
                      final confirmed = (r['is_confirmed'] as bool?) ?? false;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: confirmed ? Colors.green : Colors.amber[700],
                          child: Icon(
                            confirmed ? Icons.check : Icons.swap_horiz,
                            color: Colors.white,
                          ),
                        ),
                        title: Text('${r['handover_number']} — ${prod?['name'] ?? '-'}'),
                        subtitle: Text(
                          '${r['handover_date']} • Qty: ${r['qty_produced']} ${prod?['unit'] ?? ''}',
                        ),
                        trailing: confirmed
                            ? const Chip(label: Text('Confirmed'))
                            : (widget.permission.canConfirm
                                ? FilledButton(
                                    onPressed: () => _confirmHandover(r['id'] as int),
                                    child: const Text('Confirm'),
                                  )
                                : const Chip(label: Text('Draft'))),
                      );
                    },
                  ),
                ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: _addHandover,
              icon: const Icon(Icons.add),
              label: const Text('Serah Terima'),
            )
          : null,
    );
  }
}
