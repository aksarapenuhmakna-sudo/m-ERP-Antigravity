import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class HrRequestsScreen extends StatefulWidget {
  final MenuModule permission;
  final String reqType; // LEMBUR, CUTI, SPJ, KASBON
  final bool isReport;

  const HrRequestsScreen({
    super.key,
    required this.permission,
    required this.reqType,
    this.isReport = false,
  });

  @override
  State<HrRequestsScreen> createState() => _HrRequestsScreenState();
}

class _HrRequestsScreenState extends State<HrRequestsScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _employees = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HrRequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reqType != widget.reqType) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('hr_requests')
          .select('id, req_date, hours, amount, reason, is_confirmed, employees(nik, full_name)')
          .eq('req_type', widget.reqType)
          .order('id', ascending: false)
          .range(0, 49);
      final empRes = await _supabase
          .from('employees')
          .select('id, nik, full_name')
          .eq('is_active', true)
          .order('full_name');

      setState(() {
        _rows = List<Map<String, dynamic>>.from(res);
        _employees = List<Map<String, dynamic>>.from(empRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _addRequest() async {
    if (_employees.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan Master Karyawan terlebih dahulu.')),
      );
      return;
    }

    int empId = _employees.first['id'] as int;
    final valCtrl = TextEditingController(text: '0');
    final reasonCtrl = TextEditingController();
    final isLembur = widget.reqType == 'LEMBUR';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Ajukan ${widget.permission.title}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: empId,
                decoration: const InputDecoration(labelText: 'Karyawan *'),
                items: _employees
                    .map((e) => DropdownMenuItem<int>(
                          value: e['id'] as int,
                          child: Text('${e['nik']} - ${e['full_name']}'),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDlg(() => empId = v);
                },
              ),
              TextField(
                controller: valCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isLembur ? 'Jumlah Jam Lembur' : 'Nominal (Rp)',
                ),
              ),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Keterangan / Alasan'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ajukan')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final numVal = double.tryParse(valCtrl.text.trim()) ?? 0;
      try {
        await _supabase.from('hr_requests').insert({
          'req_type': widget.reqType,
          'employee_id': empId,
          'hours': isLembur ? numVal : 0,
          'amount': isLembur ? 0 : numVal,
          'reason': reasonCtrl.text.trim(),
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

  Future<void> _confirm(int id) async {
    try {
      await _supabase.from('hr_requests').update({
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? Center(child: Text('Belum ada data ${widget.permission.title}.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final r = _rows[idx];
                      final emp = r['employees'] as Map?;
                      final confirmed = (r['is_confirmed'] as bool?) ?? false;
                      final valText = widget.reqType == 'LEMBUR'
                          ? '${r['hours']} jam'
                          : 'Rp ${r['amount']}';

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: confirmed ? Colors.green : const Color(0xFF0F766E),
                          child: Icon(
                            confirmed ? Icons.check : Icons.assignment_outlined,
                            color: Colors.white,
                          ),
                        ),
                        title: Text('${emp?['nik'] ?? '-'} — ${emp?['full_name'] ?? '-'}'),
                        subtitle: Text('${r['req_date']} • $valText\n${r['reason'] ?? '-'}'),
                        isThreeLine: true,
                        trailing: confirmed
                            ? const Chip(label: Text('Confirmed'))
                            : (!widget.isReport && widget.permission.canConfirm
                                ? FilledButton(
                                    onPressed: () => _confirm(r['id'] as int),
                                    child: const Text('Confirm'),
                                  )
                                : const Chip(label: Text('Pending'))),
                      );
                    },
                  ),
                ),
      floatingActionButton: (!widget.isReport && widget.permission.canAdd)
          ? FloatingActionButton.extended(
              onPressed: _addRequest,
              icon: const Icon(Icons.add),
              label: Text('Ajukan ${widget.permission.title}'),
            )
          : null,
    );
  }
}
