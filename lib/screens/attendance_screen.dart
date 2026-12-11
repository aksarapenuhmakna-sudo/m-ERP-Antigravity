import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';

class AttendanceScreen extends StatefulWidget {
  final MenuModule permission;
  const AttendanceScreen({super.key, required this.permission});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  List<Map<String, dynamic>> _logs = [];
  List<Map<String, dynamic>> _employees = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final logsRes = await _supabase
          .from('attendance_logs')
          .select('id, work_date, check_in, check_out, status, overtime_hours, is_verified, employees(nik, full_name)')
          .order('work_date', ascending: false)
          .range(0, 49);

      final empRes = await _supabase
          .from('employees')
          .select('id, nik, full_name')
          .eq('is_active', true)
          .order('full_name');

      setState(() {
        _logs = List<Map<String, dynamic>>.from(logsRes);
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

  /// Impor data CSV absensi mesin (format per baris: NIK,YYYY-MM-DD,HH:MM,HH:MM,STATUS)
  Future<void> _importCsvDialog() async {
    final csvCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Impor CSV Mesin Absensi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tempel isi CSV (format: NIK,YYYY-MM-DD,Masuk,Keluar,Status):',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: csvCtrl,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'K001,2026-12-01,08:00,17:00,HADIR',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Impor')),
        ],
      ),
    );

    if (ok != true || csvCtrl.text.trim().isEmpty) return;

    try {
      final nikToId = <String, int>{
        for (final e in _employees) (e['nik'] as String).trim(): e['id'] as int,
      };
      final lines = csvCtrl.text.trim().split(RegExp(r'\r?\n'));
      final batch = <Map<String, dynamic>>[];

      for (final line in lines) {
        final cols = line.split(',').map((s) => s.trim()).toList();
        if (cols.length < 2) continue;
        final empId = nikToId[cols[0]];
        if (empId == null) continue;
        batch.add({
          'employee_id': empId,
          'work_date': cols[1],
          'check_in': cols.length > 2 ? cols[2] : '08:00',
          'check_out': cols.length > 3 ? cols[3] : '17:00',
          'status': cols.length > 4 && cols[4].isNotEmpty ? cols[4].toUpperCase() : 'HADIR',
        });
      }

      if (batch.isEmpty) {
        throw Exception('Tidak ada baris yang cocok dengan NIK karyawan.');
      }

      await _supabase
          .from('attendance_logs')
          .upsert(batch, onConflict: 'employee_id,work_date');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${batch.length} data absensi berhasil diimpor.')),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal impor: $e')));
      }
    }
  }

  Future<void> _verifyLog(int id) async {
    try {
      await _supabase.from('attendance_logs').update({
        'is_verified': true,
        'verified_by': _supabase.auth.currentUser?.id,
        'verified_at': DateTime.now().toIso8601String(),
      }).eq('id', id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal verifikasi: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _logs.isEmpty
              ? const Center(child: Text('Belum ada data Absensi.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _logs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final row = _logs[idx];
                      final emp = row['employees'] as Map?;
                      final verified = (row['is_verified'] as bool?) ?? false;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: verified ? Colors.green : Colors.orange,
                          child: Icon(
                            verified ? Icons.verified : Icons.schedule,
                            color: Colors.white,
                          ),
                        ),
                        title: Text('${emp?['nik'] ?? '-'} — ${emp?['full_name'] ?? '-'}'),
                        subtitle: Text(
                          '${row['work_date']} • ${row['status']} (${row['check_in'] ?? '-'} - ${row['check_out'] ?? '-'})',
                        ),
                        trailing: verified
                            ? const Chip(label: Text('Verified'))
                            : (widget.permission.canConfirm
                                ? FilledButton(
                                    onPressed: () => _verifyLog(row['id'] as int),
                                    child: const Text('Verify'),
                                  )
                                : const Chip(label: Text('Pending'))),
                      );
                    },
                  ),
                ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: _importCsvDialog,
              icon: const Icon(Icons.upload_file),
              label: const Text('Impor CSV'),
            )
          : null,
    );
  }
}
