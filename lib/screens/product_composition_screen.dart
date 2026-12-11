import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class ProductCompositionScreen extends StatefulWidget {
  final MenuModule permission;
  const ProductCompositionScreen({super.key, required this.permission});

  @override
  State<ProductCompositionScreen> createState() => _ProductCompositionScreenState();
}

class _ProductCompositionScreenState extends State<ProductCompositionScreen> {
  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _divisions = [];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    try {
      final prodRes = await _supabase
          .from('finished_products')
          .select('id, code, name, description, unit, division_id, hpp, production_cost, selling_price, product_notes, divisions(name)')
          .order('name')
          .range(0, 99);
      final divRes = await _supabase
          .from('divisions')
          .select('id, name')
          .eq('is_active', true)
          .order('name');

      setState(() {
        _products = List<Map<String, dynamic>>.from(prodRes);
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

  Future<void> _openDetail({Map<String, dynamic>? product}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _CompositionDetailPage(
          permission: widget.permission,
          product: product,
          divisions: _divisions,
        ),
      ),
    );
    await _loadProducts();
  }

  Future<void> _deleteProduct(int id) async {
    try {
      await _supabase.from('finished_products').delete().eq('id', id);
      await _loadProducts();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal hapus: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _products
        : _products
            .where((p) =>
                (p['code'] as String).toLowerCase().contains(q) ||
                (p['name'] as String).toLowerCase().contains(q))
            .toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Cari kode atau nama produk...',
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
                    ? const Center(
                        child: Text(
                          'Belum ada Komposisi Produk.\nTekan "+ Tambah Produk" untuk membuat Produk Jadi & rincian bahan bakunya.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadProducts,
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final p = filtered[idx];
                            final divName = (p['divisions'] as Map?)?['name'] as String? ?? '-';
                            final desc = (p['description'] as String? ?? '');
                            return ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.layers_outlined)),
                              title: Text('${p['code']} — ${p['name']}'),
                              subtitle: Text(
                                '${desc.isNotEmpty ? '$desc • ' : ''}$divName\n'
                                'HPP: Rp ${p['hpp']} • Ongkos: Rp ${p['production_cost']} • Jual: Rp ${p['selling_price']}',
                              ),
                              isThreeLine: true,
                              trailing: widget.permission.canDelete
                                  ? IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                                      onPressed: () => _deleteProduct(p['id'] as int),
                                    )
                                  : const Icon(Icons.chevron_right),
                              onTap: () => _openDetail(product: p),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openDetail(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Produk'),
            )
          : null,
    );
  }
}

class _CompositionDetailPage extends StatefulWidget {
  final MenuModule permission;
  final Map<String, dynamic>? product;
  final List<Map<String, dynamic>> divisions;

  const _CompositionDetailPage({
    required this.permission,
    required this.product,
    required this.divisions,
  });

  @override
  State<_CompositionDetailPage> createState() => _CompositionDetailPageState();
}

class _CompositionDetailPageState extends State<_CompositionDetailPage> {
  final _supabase = Supabase.instance.client;
  late TextEditingController _codeCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _unitCtrl;
  late TextEditingController _ongkosCtrl;
  late TextEditingController _jualCtrl;
  late TextEditingController _notesCtrl;

  int? _productId;
  int? _divisionId;
  double _hpp = 0;
  bool _saving = false;
  bool _loadingDetails = false;
  List<Map<String, dynamic>> _details = [];
  List<Map<String, dynamic>> _rawMaterials = [];

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _productId = p?['id'] as int?;
    _divisionId = p?['division_id'] as int?;
    _hpp = (p?['hpp'] as num?)?.toDouble() ?? 0;

    _codeCtrl = TextEditingController(text: p?['code'] as String? ?? '');
    _nameCtrl = TextEditingController(text: p?['name'] as String? ?? '');
    _descCtrl = TextEditingController(text: p?['description'] as String? ?? '');
    _unitCtrl = TextEditingController(text: p?['unit'] as String? ?? 'Unit');
    _ongkosCtrl = TextEditingController(text: (p?['production_cost'] ?? 0).toString());
    _jualCtrl = TextEditingController(text: (p?['selling_price'] ?? 0).toString());
    _notesCtrl = TextEditingController(text: p?['product_notes'] as String? ?? '');

    _loadDetails();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _unitCtrl.dispose();
    _ongkosCtrl.dispose();
    _jualCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    setState(() => _loadingDetails = true);
    try {
      final rawRes = await _supabase
          .from('raw_materials')
          .select('id, code, name, unit, unit_price')
          .eq('is_active', true)
          .order('name');
      _rawMaterials = List<Map<String, dynamic>>.from(rawRes);

      if (_productId != null) {
        final detRes = await _supabase
            .from('product_compositions')
            .select('id, raw_material_id, qty_required, unit_price, total_cost, raw_materials(code, name, unit)')
            .eq('finished_product_id', _productId!)
            .order('id');
        _details = List<Map<String, dynamic>>.from(detRes);

        double total = 0;
        for (final d in _details) {
          total += (d['total_cost'] as num?)?.toDouble() ?? 0;
        }
        _hpp = total;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  String _divisionName(int? id) {
    if (id == null) return '- Pilih Divisi -';
    for (final d in widget.divisions) {
      if (d['id'] == id) return (d['name'] as String?) ?? '-';
    }
    return '- Pilih Divisi -';
  }

  Future<void> _pickDivision() async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<int?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Pilih Divisi', style: TextStyle(fontWeight: FontWeight.bold))),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.divisions.length,
                itemBuilder: (ctx, i) {
                  final d = widget.divisions[i];
                  return ListTile(
                    title: Text(d['name'] as String),
                    trailing: _divisionId == d['id'] ? const Icon(Icons.check, color: Color(0xFF0F766E)) : null,
                    onTap: () => Navigator.pop(ctx, d['id'] as int),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _divisionId = picked);
  }

  Future<bool> _saveHeader({bool showSuccess = true}) async {
    if (_codeCtrl.text.trim().isEmpty || _nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kode Produk dan Nama Produk wajib diisi.')),
      );
      return false;
    }

    setState(() => _saving = true);
    try {
      final ongkos = double.tryParse(_ongkosCtrl.text.trim()) ?? 0;
      final jualInput = double.tryParse(_jualCtrl.text.trim()) ?? 0;
      final jual = jualInput > 0 ? jualInput : (_hpp + ongkos);

      final payload = {
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'unit': _unitCtrl.text.trim().isEmpty ? 'Unit' : _unitCtrl.text.trim(),
        'division_id': _divisionId,
        'hpp': _hpp,
        'production_cost': ongkos,
        'selling_price': jual,
        'product_notes': _notesCtrl.text.trim(),
      };

      if (_productId == null) {
        final inserted = await _supabase
            .from('finished_products')
            .insert({'code': _codeCtrl.text.trim(), ...payload})
            .select('id')
            .single();
        _productId = inserted['id'] as int;
      } else {
        await _supabase.from('finished_products').update(payload).eq('id', _productId!);
      }

      if (showSuccess && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data Komposisi Produk berhasil disimpan!')),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal simpan: $e')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addIngredient() async {
    // Jika produk baru belum disimpan, simpan header dulu otomatis
    if (_productId == null) {
      final ok = await _saveHeader(showSuccess: false);
      if (!ok) return;
    }
    if (_rawMaterials.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Isi Master Bahan Baku terlebih dahulu.')),
        );
      }
      return;
    }

    int selectedRawId = _rawMaterials.first['id'] as int;
    final initialPrice = (_rawMaterials.first['unit_price'] as num?)?.toDouble() ?? 0;
    final qtyCtrl = TextEditingController(text: '1');
    final priceCtrl = TextEditingController(text: initialPrice.toStringAsFixed(0));

    String rawLabel(int id) {
      for (final r in _rawMaterials) {
        if (r['id'] == id) return '${r['code']} — ${r['name']} (${r['unit']})';
      }
      return '- Pilih Bahan Baku -';
    }

    double rawPriceFor(int id) {
      for (final r in _rawMaterials) {
        if (r['id'] == id) return (r['unit_price'] as num?)?.toDouble() ?? 0;
      }
      return 0;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Tambah Rincian Bahan Baku'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () async {
                    FocusScope.of(ctx).unfocus();
                    final picked = await showModalBottomSheet<int>(
                      context: ctx,
                      builder: (bCtx) => SafeArea(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _rawMaterials.length,
                          itemBuilder: (bCtx, i) {
                            final r = _rawMaterials[i];
                            final p = (r['unit_price'] as num?)?.toDouble() ?? 0;
                            return ListTile(
                              title: Text('${r['code']} — ${r['name']}'),
                              subtitle: Text('Satuan: ${r['unit']} • Harga: Rp ${p.toStringAsFixed(0)}'),
                              onTap: () => Navigator.pop(bCtx, r['id'] as int),
                            );
                          },
                        ),
                      ),
                    );
                    if (picked != null) {
                      setDlg(() {
                        selectedRawId = picked;
                        priceCtrl.text = rawPriceFor(picked).toStringAsFixed(0);
                      });
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Bahan Baku *',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(rawLabel(selectedRawId)),
                  ),
                ),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Jumlah *'),
                ),
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Harga / Satuan (Rp)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan Detail')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
      final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
      if (qty <= 0) return;

      try {
        await _supabase.from('product_compositions').upsert({
          'finished_product_id': _productId,
          'raw_material_id': selectedRawId,
          'qty_required': qty,
          'unit_price': price,
        }, onConflict: 'finished_product_id,raw_material_id');

        await _loadDetails();
        final ongkos = double.tryParse(_ongkosCtrl.text.trim()) ?? 0;
        _jualCtrl.text = (_hpp + ongkos).toStringAsFixed(0);
        setState(() {});
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
        }
      }
    }
  }

  Future<void> _deleteDetail(int id) async {
    try {
      await _supabase.from('product_compositions').delete().eq('id', id);
      await _loadDetails();
      final ongkos = double.tryParse(_ongkosCtrl.text.trim()) ?? 0;
      _jualCtrl.text = (_hpp + ongkos).toStringAsFixed(0);
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal hapus: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = _productId == null ? widget.permission.canAdd : widget.permission.canEdit;

    return Scaffold(
      appBar: AppBar(
        title: Text(_productId == null ? 'Tambah Komposisi Produk' : 'Ubah Komposisi Produk'),
        actions: [
          if (canWrite)
            TextButton.icon(
              onPressed: _saving ? null : () => _saveHeader(),
              icon: const Icon(Icons.save),
              label: const Text('Submit'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _codeCtrl,
            enabled: _productId == null,
            decoration: const InputDecoration(labelText: 'Kode Produk *', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Nama Produk *', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(labelText: 'Keterangan (mis. 90 LED)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickDivision,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Divisi',
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.arrow_drop_down),
              ),
              child: Text(_divisionName(_divisionId)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _unitCtrl,
                  decoration: const InputDecoration(labelText: 'Satuan', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'HPP (Otomatis)', border: OutlineInputBorder()),
                  child: Text('Rp ${_hpp.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ongkosCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Ongkos Produksi', border: OutlineInputBorder()),
                  onChanged: (v) {
                    final ongkos = double.tryParse(v) ?? 0;
                    _jualCtrl.text = (_hpp + ongkos).toStringAsFixed(0);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _jualCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Harga Jual Produk', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Deskripsi Produk', border: OutlineInputBorder()),
          ),
          const Divider(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Rincian Bahan Baku (Total: Rp ${_hpp.toStringAsFixed(0)})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              if (canWrite)
                FilledButton.icon(
                  onPressed: _addIngredient,
                  icon: const Icon(Icons.add),
                  label: const Text('Bahan'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loadingDetails)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (_details.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Belum ada rincian bahan baku.', style: TextStyle(color: Colors.grey)),
            )
          else
            ..._details.map((d) {
              final raw = d['raw_materials'] as Map?;
              return Card(
                child: ListTile(
                  title: Text('${raw?['code'] ?? '-'} — ${raw?['name'] ?? '-'}'),
                  subtitle: Text(
                    '${d['qty_required']} ${raw?['unit'] ?? ''} × Rp ${d['unit_price']} = Rp ${d['total_cost']}',
                  ),
                  trailing: canWrite
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _deleteDetail(d['id'] as int),
                        )
                      : null,
                ),
              );
            }),
        ],
      ),
    );
  }
}
