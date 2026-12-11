import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class SalesDocumentsScreen extends StatefulWidget {
  final MenuModule permission;
  final String docType; // PENAWARAN, PEMESANAN, SPK, AMBIL_BARANG
  final bool isReport;

  const SalesDocumentsScreen({
    super.key,
    required this.permission,
    required this.docType,
    this.isReport = false,
  });

  @override
  State<SalesDocumentsScreen> createState() => _SalesDocumentsScreenState();
}

class _SalesDocumentsScreenState extends State<SalesDocumentsScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  bool _showArchived = false;
  List<Map<String, dynamic>> _docs = [];
  List<Map<String, dynamic>> _customers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SalesDocumentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.docType != widget.docType) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final docsRes = await _supabase
          .from('sales_documents')
          .select('id, doc_number, doc_date, total_amount, notes, is_archived, is_confirmed, customers(name)')
          .eq('doc_type', widget.docType)
          .eq('is_archived', _showArchived)
          .order('id', ascending: false)
          .range(0, 49);

      final custRes = await _supabase
          .from('customers')
          .select('id, code, name')
          .eq('is_active', true)
          .order('name');

      setState(() {
        _docs = List<Map<String, dynamic>>.from(docsRes);
        _customers = List<Map<String, dynamic>>.from(custRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _addDocument() async {
    if (_customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan Master Pelanggan terlebih dahulu.')),
      );
      return;
    }

    int selectedCustomerId = _customers.first['id'] as int;
    final numCtrl = TextEditingController(
      text: '${widget.docType.substring(0, 3)}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    final amountCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Buat ${widget.permission.title}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: numCtrl,
                  decoration: const InputDecoration(labelText: 'Nomor Dokumen *'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: selectedCustomerId,
                  decoration: const InputDecoration(labelText: 'Pelanggan *'),
                  items: _customers
                      .map((c) => DropdownMenuItem<int>(
                            value: c['id'] as int,
                            child: Text('${c['code']} - ${c['name']}'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedCustomerId = v);
                  },
                ),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Total Nilai (Rp)'),
                ),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Keterangan / Item'),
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

    if (ok == true && numCtrl.text.trim().isNotEmpty) {
      final total = double.tryParse(amountCtrl.text.trim()) ?? 0;
      try {
        await _supabase.from('sales_documents').insert({
          'doc_type': widget.docType,
          'doc_number': numCtrl.text.trim(),
          'customer_id': selectedCustomerId,
          'total_amount': total,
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

  Future<void> _confirmDoc(int id) async {
    try {
      await _supabase.from('sales_documents').update({
        'is_confirmed': true,
        'confirmed_by': _supabase.auth.currentUser?.id,
        'confirmed_at': DateTime.now().toIso8601String(),
      }).eq('id', id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal confirm: $e')));
      }
    }
  }

  Future<void> _toggleArchive(int id, bool archive) async {
    try {
      await _supabase.from('sales_documents').update({'is_archived': archive}).eq('id', id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal arsip: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Aktif')),
                ButtonSegment(value: true, label: Text('Arsip')),
              ],
              selected: {_showArchived},
              onSelectionChanged: (val) {
                setState(() => _showArchived = val.first);
                _load();
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _docs.isEmpty
                    ? Center(
                        child: Text(_showArchived
                            ? 'Belum ada dokumen di Arsip.'
                            : 'Belum ada dokumen aktif.'),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          itemCount: _docs.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final d = _docs[idx];
                            final confirmed = (d['is_confirmed'] as bool?) ?? false;
                            final custName = (d['customers'] as Map?)?['name'] as String? ?? '-';

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: confirmed ? Colors.green : const Color(0xFF0F766E),
                                child: Icon(
                                  confirmed ? Icons.verified : Icons.description_outlined,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text('${d['doc_number']} — $custName'),
                              subtitle: Text(
                                '${d['doc_date']} • Rp ${d['total_amount']}\n${(d['notes'] as String? ?? '').isEmpty ? '-' : d['notes']}',
                              ),
                              isThreeLine: true,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!confirmed && widget.permission.canConfirm && !widget.isReport)
                                    FilledButton(
                                      onPressed: () => _confirmDoc(d['id'] as int),
                                      child: const Text('Confirm'),
                                    ),
                                  if (widget.permission.canEdit && !widget.isReport)
                                    IconButton(
                                      tooltip: _showArchived ? 'Pulihkan' : 'Arsipkan',
                                      icon: Icon(_showArchived ? Icons.unarchive : Icons.archive_outlined),
                                      onPressed: () => _toggleArchive(d['id'] as int, !_showArchived),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: (!widget.isReport && widget.permission.canAdd && !_showArchived)
          ? FloatingActionButton.extended(
              onPressed: _addDocument,
              icon: const Icon(Icons.add),
              label: Text('Buat ${widget.permission.title}'),
            )
          : null,
    );
  }
}
