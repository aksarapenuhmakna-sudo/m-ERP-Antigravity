import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class PayrollScreen extends StatefulWidget {
  final MenuModule permission;
  const PayrollScreen({super.key, required this.permission});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final _supabase = Supabase.instance.client;
  late String _period;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _period = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _supabase
          .from('payrolls')
          .select('id, period_month, work_days, overtime_hours, base_salary, allowance_pay, overtime_pay, kasbon_deduction, net_salary, is_confirmed, employees(nik, full_name)')
          .eq('period_month', _period)
          .order('id', ascending: false);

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

  Future<void> _generatePayroll() async {
    try {
      final count = await _supabase.rpc(
        'generate_monthly_payroll',
        params: {'p_period_month': _period},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Berhasil menghitung gaji $count karyawan periode $_period.')),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal hitung gaji: $e')));
      }
    }
  }

  Future<void> _confirmSlip(int id) async {
    try {
      await _supabase.from('payrolls').update({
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Periode Gaji: $_period',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (widget.permission.canAdd || widget.permission.canEdit)
                  FilledButton.icon(
                    onPressed: _generatePayroll,
                    icon: const Icon(Icons.calculate_outlined),
                    label: const Text('Hitung Gaji'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                    ? const Center(child: Text('Belum ada data gaji pada periode ini.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final r = _rows[idx];
                            final emp = r['employees'] as Map?;
                            final confirmed = (r['is_confirmed'] as bool?) ?? false;

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: confirmed ? Colors.green : const Color(0xFF0F766E),
                                child: const Icon(Icons.payments_outlined, color: Colors.white),
                              ),
                              title: Text('${emp?['nik'] ?? '-'} — ${emp?['full_name'] ?? '-'}'),
                              subtitle: Text(
                                'Hadir: ${r['work_days']} hari • Lembur: ${r['overtime_hours']} jam\n'
                                'Pokok: ${r['base_salary']} + Tunj: ${r['allowance_pay']} + OT: ${r['overtime_pay']} - Kasbon: ${r['kasbon_deduction']}\n'
                                'Netto: Rp ${r['net_salary']}',
                              ),
                              isThreeLine: true,
                              trailing: confirmed
                                  ? const Chip(label: Text('Final'))
                                  : (widget.permission.canConfirm
                                      ? FilledButton(
                                          onPressed: () => _confirmSlip(r['id'] as int),
                                          child: const Text('Confirm'),
                                        )
                                      : const Chip(label: Text('Draft'))),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
