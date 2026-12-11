import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminPermissionsScreen extends StatefulWidget {
  const AdminPermissionsScreen({super.key});

  @override
  State<AdminPermissionsScreen> createState() => _AdminPermissionsScreenState();
}

class _AdminPermissionsScreenState extends State<AdminPermissionsScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _modules = [];
  String? _selectedUserId;

  // Map<moduleCode, Map<action, bool>>
  final Map<String, Map<String, bool>> _matrix = {};

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    setState(() => _loading = true);
    try {
      final usersRes = await _supabase
          .from('profiles')
          .select('id, username, full_name, role_status')
          .order('full_name');
      final modulesRes = await _supabase
          .from('modules')
          .select('code, title, parent_code, sort_order')
          .eq('is_active', true)
          .order('sort_order');

      setState(() {
        _users = List<Map<String, dynamic>>.from(usersRes);
        _modules = List<Map<String, dynamic>>.from(modulesRes);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data: $e')),
        );
      }
    }
  }

  Future<void> _loadUserPermissions(String userId) async {
    setState(() {
      _selectedUserId = userId;
      _loading = true;
      _matrix.clear();
    });

    try {
      final permsRes = await _supabase
          .from('user_permissions')
          .select('module_code, can_view, can_add, can_edit, can_delete, can_confirm')
          .eq('user_id', userId);

      for (final mod in _modules) {
        final code = mod['code'] as String;
        _matrix[code] = {
          'can_view': false,
          'can_add': false,
          'can_edit': false,
          'can_delete': false,
          'can_confirm': false,
        };
      }

      for (final row in permsRes) {
        final code = row['module_code'] as String;
        if (_matrix.containsKey(code)) {
          _matrix[code] = {
            'can_view': (row['can_view'] as bool?) ?? false,
            'can_add': (row['can_add'] as bool?) ?? false,
            'can_edit': (row['can_edit'] as bool?) ?? false,
            'can_delete': (row['can_delete'] as bool?) ?? false,
            'can_confirm': (row['can_confirm'] as bool?) ?? false,
          };
        }
      }

      setState(() => _loading = false);
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat izin user: $e')),
        );
      }
    }
  }

  Future<void> _savePermissions() async {
    if (_selectedUserId == null) return;
    setState(() => _saving = true);

    try {
      final rows = _matrix.entries.map((entry) {
        return {
          'user_id': _selectedUserId,
          'module_code': entry.key,
          ...entry.value,
        };
      }).toList();

      await _supabase
          .from('user_permissions')
          .upsert(rows, onConflict: 'user_id,module_code');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hak akses berhasil disimpan')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan hak akses: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedUserId,
                  decoration: const InputDecoration(
                    labelText: 'Pilih Pengguna',
                    border: OutlineInputBorder(),
                  ),
                  items: _users.map((u) {
                    return DropdownMenuItem<String>(
                      value: u['id'] as String,
                      child: Text('${u['username']} - ${u['full_name']} (${u['role_status']})'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) _loadUserPermissions(val);
                  },
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: (_selectedUserId == null || _saving) ? null : _savePermissions,
                icon: const Icon(Icons.save),
                label: Text(_saving ? 'Menyimpan...' : 'Simpan'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _selectedUserId == null
                  ? const Center(child: Text('Pilih pengguna untuk mengatur matriks hak akses modul.'))
                  : ListView.separated(
                      itemCount: _modules.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final mod = _modules[index];
                        final code = mod['code'] as String;
                        final perms = _matrix[code]!;
                        final isSub = mod['parent_code'] != null;

                        return Padding(
                          padding: EdgeInsets.only(
                            left: isSub ? 24 : 12,
                            right: 12,
                            top: 8,
                            bottom: 8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${mod['title']} ($code)',
                                style: TextStyle(
                                  fontWeight: isSub ? FontWeight.normal : FontWeight.bold,
                                ),
                              ),
                              Wrap(
                                spacing: 4,
                                children: [
                                  _permCheckbox(code, 'can_view', 'View', perms['can_view']!),
                                  _permCheckbox(code, 'can_add', 'Add', perms['can_add']!),
                                  _permCheckbox(code, 'can_edit', 'Edit', perms['can_edit']!),
                                  _permCheckbox(code, 'can_delete', 'Delete', perms['can_delete']!),
                                  _permCheckbox(code, 'can_confirm', 'Confirm', perms['can_confirm']!),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _permCheckbox(String code, String key, String label, bool value) {
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: value,
      onSelected: (next) {
        setState(() => _matrix[code]![key] = next);
      },
    );
  }
}
