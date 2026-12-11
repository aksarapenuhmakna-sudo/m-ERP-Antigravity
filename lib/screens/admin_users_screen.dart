import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../models/menu_module.dart';

class AdminUsersScreen extends StatefulWidget {
  final MenuModule permission;
  const AdminUsersScreen({super.key, required this.permission});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _divisions = [];

  static const _roles = ['Administrator', 'Manager', 'Supervisor', 'Staff', 'User'];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final usersRes = await _supabase
          .from('profiles')
          .select('id, username, full_name, email, phone, division_id, role_status, is_active, divisions(name)')
          .order('full_name');
      final divRes = await _supabase
          .from('divisions')
          .select('id, name')
          .eq('is_active', true)
          .order('name');

      setState(() {
        _users = List<Map<String, dynamic>>.from(usersRes);
        _divisions = List<Map<String, dynamic>>.from(divRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat daftar pengguna: $e')),
        );
      }
    }
  }

  Future<void> _callAdminUsersFunction({
    required String method,
    required Map<String, dynamic> payload,
  }) async {
    final token = _supabase.auth.currentSession?.accessToken;
    if (token == null) throw Exception('Sesi login tidak ditemukan');

    final uri = Uri.parse('${SupabaseConfig.supabaseUrl}/functions/v1/admin-users');
    final headers = {
      'Authorization': 'Bearer $token',
      'apikey': SupabaseConfig.supabaseAnonKey,
      'Content-Type': 'application/json',
    };

    final res = method == 'POST'
        ? await http.post(uri, headers: headers, body: jsonEncode(payload))
        : await http.patch(uri, headers: headers, body: jsonEncode(payload));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(body['error'] ?? 'Operasi gagal (${res.statusCode})');
    }
  }

  Future<void> _openUserDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final emailCtrl = TextEditingController(text: existing?['email'] as String? ?? '');
    final usernameCtrl = TextEditingController(text: existing?['username'] as String? ?? '');
    final nameCtrl = TextEditingController(text: existing?['full_name'] as String? ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone'] as String? ?? '');
    final passwordCtrl = TextEditingController();

    int? selectedDivisionId = existing?['division_id'] as int?;
    String selectedRole = (existing?['role_status'] as String?) ?? 'Staff';
    bool isActive = (existing?['is_active'] as bool?) ?? true;
    bool saving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Pengguna' : 'Tambah Pengguna'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: emailCtrl,
                  enabled: !isEdit,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email *'),
                ),
                TextField(
                  controller: usernameCtrl,
                  enabled: !isEdit,
                  decoration: const InputDecoration(labelText: 'Username *'),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap *'),
                ),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'No. HP / Telp'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  value: selectedDivisionId,
                  decoration: const InputDecoration(labelText: 'Divisi'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('- Tanpa Divisi -')),
                    ..._divisions.map((d) => DropdownMenuItem<int?>(
                          value: d['id'] as int,
                          child: Text(d['name'] as String),
                        )),
                  ],
                  onChanged: (v) => setDialogState(() => selectedDivisionId = v),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(labelText: 'Status / Role *'),
                  items: _roles
                      .map((r) => DropdownMenuItem<String>(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedRole = v);
                  },
                ),
                TextField(
                  controller: passwordCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: isEdit ? 'Password Baru (kosongkan jika tidak ubah)' : 'Password * (min 6 karakter)',
                  ),
                ),
                if (isEdit)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Akun Aktif'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        if (isEdit) {
                          await _callAdminUsersFunction(
                            method: 'PATCH',
                            payload: {
                              'user_id': existing['id'],
                              'full_name': nameCtrl.text,
                              'phone': phoneCtrl.text,
                              'division_id': selectedDivisionId,
                              'role_status': selectedRole,
                              'is_active': isActive,
                              if (passwordCtrl.text.isNotEmpty) 'password': passwordCtrl.text,
                            },
                          );
                        } else {
                          await _callAdminUsersFunction(
                            method: 'POST',
                            payload: {
                              'email': emailCtrl.text,
                              'username': usernameCtrl.text,
                              'full_name': nameCtrl.text,
                              'phone': phoneCtrl.text,
                              'division_id': selectedDivisionId,
                              'role_status': selectedRole,
                              'password': passwordCtrl.text,
                            },
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _loadData();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEdit ? 'Pengguna diperbarui' : 'Pengguna berhasil dibuat'),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _users
        : _users.where((u) {
            final name = (u['full_name'] as String? ?? '').toLowerCase();
            final username = (u['username'] as String? ?? '').toLowerCase();
            final email = (u['email'] as String? ?? '').toLowerCase();
            return name.contains(query) || username.contains(query) || email.contains(query);
          }).toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Cari nama, username, atau email...',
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
                    ? const Center(child: Text('Tidak ada pengguna ditemukan.'))
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final u = filtered[index];
                            final active = (u['is_active'] as bool?) ?? true;
                            final divName = (u['divisions'] as Map?)?['name'] as String? ?? '-';

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: active ? const Color(0xFF0F766E) : Colors.grey,
                                child: Text(
                                  (u['full_name'] as String? ?? 'U').substring(0, 1).toUpperCase(),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              title: Text('${u['full_name']} (${u['username']})'),
                              subtitle: Text('${u['role_status']} • Divisi: $divName\n${u['email'] ?? '-'}'),
                              isThreeLine: true,
                              trailing: widget.permission.canEdit
                                  ? const Icon(Icons.edit_outlined)
                                  : null,
                              onTap: widget.permission.canEdit
                                  ? () => _openUserDialog(existing: u)
                                  : null,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openUserDialog(),
              icon: const Icon(Icons.person_add),
              label: const Text('Tambah User'),
            )
          : null,
    );
  }
}
