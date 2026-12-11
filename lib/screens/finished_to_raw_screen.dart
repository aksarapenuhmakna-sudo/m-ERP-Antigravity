import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class FinishedToRawScreen extends StatefulWidget {
  final MenuModule permission;
  final bool isReport;
  const FinishedToRawScreen({
    super.key,
    required this.permission,
    this.isReport = false,
  });

  @override
  State<FinishedToRawScreen> createState() => _FinishedToRawScreenState();
}

class _FinishedToRawScreenState extends State<FinishedToRawScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _rawMaterials = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('finished_to_raw_transfers')
          .select(
            'id, transfer_number, qty_finished, qty_raw, transfer_date, notes, is_confirmed, '
            'finished_products(code, name, unit), raw_materials(code, name, unit)',
          )
          .order('id', ascending: false)
          .range(0, 49);

      final prodRes = await _supabase
          .from('finished_products')
          .select('id, code, name, unit, current_stock, hpp')
          .eq('is_active', true)
          .order('name');

      final rawRes = await _supabase
          .from('raw_materials')
          .select('id, code, name, unit, current_stock')
          .eq('is_active', true)
          .order('name');

      setState(() {
        _rows = List<Map<String, dynamic>>.from(res);
        _products = List<Map<String, dynamic>>.from(prodRes);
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

  Future<int?> _pickItem({
    required BuildContext parentContext,
    required String title,
    required List<Map<String, dynamic>> items,
    required int? currentId,
  }) async {
    FocusScope.of(parentContext).unfocus();
    return showModalBottomSheet<int>(
      context: parentContext,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final item = items[i];
                  final id = item['id'] as int;
                  return ListTile(
                    title: Text('${item['code']} — ${item['name']}'),
                    subtitle: Text('Stock: ${item['current_stock']} ${item['unit']}'),
                    trailing: currentId == id
                        ? const Icon(Icons.check, color: Color(0xFF0F766E))
                        : null,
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

  String _labelFor(List<Map<String, dynamic>> list, int? id) {
    if (id == null) return '- Pilih -';
    for (final item in list) {
      if (item['id'] == id) return '${item['code']} — ${item['name']}';
    }
    return '- Pilih -';
  }

  Future<void> _addTransfer() async {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pastikan Master Barang Jadi sudah tersedia.')),
      );
      return;
    }

    int prodId = _products.first['id'] as int;
    int? rawId = _rawMaterials.isNotEmpty ? _rawMaterials.first['id'] as int : null;
    final numCtrl = TextEditingController(
      text: 'P2B-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    final qtyProdCtrl = TextEditingController(text: '1');
    final qtyRawCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();

    Future<void> ensureRawFromProduct(StateSetter setDlg) async {
      final prod = _products.firstWhere((p) => p['id'] == prodId);
      final rawCode = 'BB-${prod['code']}';
      try {
        final existing = await _supabase
            .from('raw_materials')
            .select('id')
            .eq('code', rawCode)
            .maybeSingle();

        int targetId;
        if (existing != null) {
          targetId = existing['id'] as int;
        } else {
          final inserted = await _supabase
              .from('raw_materials')
              .insert({
                'code': rawCode,
                'name': '${prod['name']} (Semi-Jadi)',
                'unit': prod['unit'] ?? 'Unit',
                'unit_price': prod['hpp'] ?? 0,
              })
              .select('id')
              .single();
          targetId = inserted['id'] as int;
        }

        final rawRes = await _supabase
            .from('raw_materials')
            .select('id, code, name, unit, current_stock')
            .eq('is_active', true)
            .order('name');
        setState(() => _rawMaterials = List<Map<String, dynamic>>.from(rawRes));
        setDlg(() => rawId = targetId);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
        }
      }
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Produk Jadi ke Bahan Baku'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: numCtrl,
                  decoration: const InputDecoration(labelText: 'No. Transfer *'),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await _pickItem(
                      parentContext: ctx,
                      title: 'Pilih Barang Jadi (Sumber)',
                      items: _products,
                      currentId: prodId,
                    );
                    if (picked != null) setDlg(() => prodId = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Barang Jadi (Sumber) *',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(_labelFor(_products, prodId)),
                  ),
                ),
                TextField(
                  controller: qtyProdCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qty Barang Jadi (Keluar) *'),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _rawMaterials.isEmpty
                      ? null
                      : () async {
                          final picked = await _pickItem(
                            parentContext: ctx,
                            title: 'Pilih Bahan Baku (Tujuan)',
                            items: _rawMaterials,
                            currentId: rawId,
                          );
                          if (picked != null) setDlg(() => rawId = picked);
                        },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Bahan Baku (Tujuan) *',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(_labelFor(_rawMaterials, rawId)),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => ensureRawFromProduct(setDlg),
                    icon: const Icon(Icons.auto_fix_high, size: 18),
                    label: const Text('Daftarkan otomatis sbg Bahan Baku (pakai HPP)'),
                  ),
                ),
                TextField(
                  controller: qtyRawCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qty Bahan Baku (Masuk) *'),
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
            FilledButton(
              onPressed: rawId == null ? null : () => Navigator.pop(ctx, true),
              child: const Text('Simpan Draft'),
            ),
          ],
        ),
      ),
    );

    final qtyProd = double.tryParse(qtyProdCtrl.text.trim()) ?? 0;
    final qtyRaw = double.tryParse(qtyRawCtrl.text.trim()) ?? 0;

    if (ok == true && rawId != null && numCtrl.text.trim().isNotEmpty && qtyProd > 0 && qtyRaw > 0) {
      try {
        await _supabase.from('finished_to_raw_transfers').insert({
          'transfer_number': numCtrl.text.trim(),
          'finished_product_id': prodId,
          'raw_material_id': rawId,
          'qty_finished': qtyProd,
          'qty_raw': qtyRaw,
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

  Future<void> _confirmTransfer(int id) async {
    try {
      await _supabase.rpc('confirm_finished_to_raw', params: {'p_transfer_id': id});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transfer dikonfirmasi & stok diperbarui!')),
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
              ? const Center(child: Text('Belum ada data transfer Produk Jadi ke Bahan Baku.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final r = _rows[idx];
                      final prod = r['finished_products'] as Map?;
                      final raw = r['raw_materials'] as Map?;
                      final confirmed = (r['is_confirmed'] as bool?) ?? false;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: confirmed ? Colors.green : Colors.amber[700],
                          child: Icon(
                            confirmed ? Icons.check : Icons.sync_alt,
                            color: Colors.white,
                          ),
                        ),
                        title: Text('${r['transfer_number']} (${r['transfer_date']})'),
                        subtitle: Text(
                          '${prod?['name'] ?? '-'} (-${r['qty_finished']} ${prod?['unit'] ?? ''}) '
                          '→ ${raw?['name'] ?? '-'} (+${r['qty_raw']} ${raw?['unit'] ?? ''})',
                        ),
                        trailing: confirmed
                            ? const Chip(label: Text('Confirmed'))
                            : (!widget.isReport && widget.permission.canConfirm
                                ? FilledButton(
                                    onPressed: () => _confirmTransfer(r['id'] as int),
                                    child: const Text('Confirm'),
                                  )
                                : const Chip(label: Text('Draft'))),
                      );
                    },
                  ),
                ),
      floatingActionButton: (!widget.isReport && widget.permission.canAdd)
          ? FloatingActionButton.extended(
              onPressed: _addTransfer,
              icon: const Icon(Icons.add),
              label: const Text('Buat Transfer'),
            )
          : null,
    );
  }
}
