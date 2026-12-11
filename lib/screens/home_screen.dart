import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';
import 'admin_permissions_screen.dart';
import 'admin_users_screen.dart';
import 'asset_master_screens.dart';
import 'assets_screen.dart';
import 'attendance_screen.dart';
import 'customers_screen.dart';
import 'employees_screen.dart';
import 'finished_products_screen.dart';
import 'finished_to_raw_screen.dart';
import 'hr_requests_screen.dart';
import 'master_option_screen.dart';
import 'payroll_screen.dart';
import 'product_composition_screen.dart';
import 'product_handover_screen.dart';
import 'raw_materials_screen.dart';
import 'sales_documents_screen.dart';
import 'stock_movements_screen.dart';
import 'warehouse_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _profile;
  List<MenuModule> _modules = [];
  MenuModule? _selectedModule;

  @override
  void initState() {
    super.initState();
    _loadSessionData();
  }

  Future<void> _loadSessionData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final userId = _supabase.auth.currentUser!.id;
      final profileRes = await _supabase
          .from('profiles')
          .select('username, full_name, role_status')
          .eq('id', userId)
          .maybeSingle();

      final menuRes = await _supabase.rpc('get_my_menu') as List<dynamic>;
      final modules = menuRes
          .map((row) => MenuModule.fromJson(row as Map<String, dynamic>))
          .toList();

      setState(() {
        _profile = profileRes;
        _modules = modules;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Gagal memuat menu: $e';
        _loading = false;
      });
    }
  }

  Future<void> _signOut() async {
    await _supabase.auth.signOut();
  }

  List<MenuModule> _childrenOf(String? parentCode) {
    return _modules.where((m) => m.parentCode == parentCode).toList();
  }

  Widget _buildMenuTile(MenuModule item, {int depth = 0}) {
    final children = _childrenOf(item.code);
    if (children.isEmpty) {
      return ListTile(
        contentPadding: EdgeInsets.only(left: 16.0 + (depth * 16.0), right: 16),
        title: Text(
          item.title,
          style: TextStyle(
            color: item.isMaster ? Colors.teal[700] : null,
            fontWeight: item.isMaster ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        selected: _selectedModule?.code == item.code,
        onTap: () {
          setState(() => _selectedModule = item);
          Navigator.pop(context);
        },
      );
    }

    return ExpansionTile(
      tilePadding: EdgeInsets.only(left: 16.0 + (depth * 16.0), right: 16),
      title: Text(
        item.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      children: children.map((child) => _buildMenuTile(child, depth: depth + 1)).toList(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
              FilledButton(onPressed: _loadSessionData, child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }

    final mod = _selectedModule;
    if (mod == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Selamat datang, ${_profile?['full_name'] ?? 'User'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Chip(label: Text('Status: ${_profile?['role_status'] ?? '-'}')),
            const SizedBox(height: 16),
            const Text(
              'Buka menu di pojok kiri atas untuk mengakses modul yang telah diizinkan oleh Administrator.',
            ),
          ],
        ),
      );
    }

    if (mod.code == 'admin.user') {
      return AdminUsersScreen(permission: mod);
    }

    if (mod.code == 'admin.module') {
      return const AdminPermissionsScreen();
    }

    if (mod.code == 'admin.option') {
      return MasterOptionScreen(permission: mod);
    }

    if (mod.code == 'aset.lokasi') {
      return AssetLocationsScreen(permission: mod);
    }

    if (mod.code == 'aset.malert') {
      return AssetAlertsMasterScreen(permission: mod);
    }

    if (mod.code == 'aset.aset' ||
        mod.code == 'aset.scanpict' ||
        mod.code == 'aset.scanview' ||
        mod.code == 'aset.asalert' ||
        mod.code == 'aset.rpt_aset') {
      return AssetsScreen(permission: mod);
    }

    if (mod.code == 'produk.warehouse') {
      return WarehouseScreen(permission: mod);
    }

    if (mod.code == 'produk.bahanbaku' || mod.code == 'produk.rpt.realstock') {
      return RawMaterialsScreen(permission: mod);
    }

    if (mod.code == 'produk.stock.jadi') {
      return FinishedProductsScreen(permission: mod);
    }

    if (mod.code == 'produk.stock.jadikebb' || mod.code == 'produk.rpt.jadikestock') {
      return FinishedToRawScreen(
        permission: mod,
        isReport: mod.code == 'produk.rpt.jadikestock',
      );
    }

    if (mod.code == 'produk.komposisi') {
      return ProductCompositionScreen(permission: mod);
    }

    if (mod.code == 'produk.serahterima') {
      return ProductHandoverScreen(permission: mod);
    }

    if (mod.code == 'produk.stock.perubahan' ||
        mod.code == 'produk.stock.transfer' ||
        mod.code == 'produk.rpt.stock') {
      return StockMovementsScreen(permission: mod);
    }

    if (mod.code == 'sales.pelanggan') {
      return CustomersScreen(permission: mod);
    }

    if (mod.code == 'sales.penawaran' || mod.code == 'sales.rpt.penawaran') {
      return SalesDocumentsScreen(
        permission: mod,
        docType: 'PENAWARAN',
        isReport: mod.code.startsWith('sales.rpt.'),
      );
    }

    if (mod.code == 'sales.pemesanan' || mod.code == 'sales.rpt.pemesanan') {
      return SalesDocumentsScreen(
        permission: mod,
        docType: 'PEMESANAN',
        isReport: mod.code.startsWith('sales.rpt.'),
      );
    }

    if (mod.code == 'sales.spk' || mod.code == 'sales.rpt.spk') {
      return SalesDocumentsScreen(
        permission: mod,
        docType: 'SPK',
        isReport: mod.code.startsWith('sales.rpt.'),
      );
    }

    if (mod.code == 'sales.ambilbarang' || mod.code == 'sales.rpt.ambilbarang') {
      return SalesDocumentsScreen(
        permission: mod,
        docType: 'AMBIL_BARANG',
        isReport: mod.code.startsWith('sales.rpt.'),
      );
    }

    if (mod.code == 'person.staff') {
      return EmployeesScreen(permission: mod);
    }

    if (mod.code == 'person.absensi' ||
        mod.code == 'person.ver_absen' ||
        mod.code == 'person.rpt.absensi') {
      return AttendanceScreen(permission: mod);
    }

    if (mod.code == 'person.lembur' || mod.code == 'person.rpt.lembur') {
      return HrRequestsScreen(
        permission: mod,
        reqType: 'LEMBUR',
        isReport: mod.code.startsWith('person.rpt.'),
      );
    }

    if (mod.code == 'person.leave' ||
        mod.code == 'person.rpt.leave' ||
        mod.code == 'person.rpt.summleave') {
      return HrRequestsScreen(
        permission: mod,
        reqType: 'CUTI',
        isReport: mod.code.startsWith('person.rpt.'),
      );
    }

    if (mod.code == 'person.spj' || mod.code == 'person.rpt.spj') {
      return HrRequestsScreen(
        permission: mod,
        reqType: 'SPJ',
        isReport: mod.code.startsWith('person.rpt.'),
      );
    }

    if (mod.code == 'person.kasbon' || mod.code == 'person.rpt.kasbon') {
      return HrRequestsScreen(
        permission: mod,
        reqType: 'KASBON',
        isReport: mod.code.startsWith('person.rpt.'),
      );
    }

    if (mod.code == 'payroll.salary' ||
        mod.code == 'payroll.proses.list' ||
        mod.code == 'payroll.proses.det' ||
        mod.code == 'payroll.proses.con') {
      return PayrollScreen(permission: mod);
    }

    // Template untuk modul lain yang siap dikembangkan per fase
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(mod.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Kode Modul: ${mod.code}', style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 8),
              const Text(
                'Halaman modul ini belum dibuat (status izin di bawah hanya informasi hak akses Anda).',
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
              const Divider(height: 24),
              const Text('Hak akses Anda pada modul ini:', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _permChip('View', mod.canView),
                  _permChip('Add', mod.canAdd),
                  _permChip('Edit', mod.canEdit),
                  _permChip('Delete', mod.canDelete),
                  _permChip('Confirm', mod.canConfirm),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permChip(String label, bool active) {
    return Chip(
      avatar: Icon(
        active ? Icons.check_circle : Icons.cancel,
        size: 18,
        color: active ? Colors.green : Colors.grey,
      ),
      label: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topMenus = _childrenOf(null);

    return Scaffold(
      appBar: AppBar(
        title: Text(_selectedModule?.title ?? 'Dashboard ERP'),
        actions: [
          IconButton(
            tooltip: 'Refresh Menu',
            icon: const Icon(Icons.refresh),
            onPressed: _loadSessionData,
          ),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: _signOut,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              UserAccountsDrawerHeader(
                decoration: const BoxDecoration(color: Color(0xFF0F766E)),
                accountName: Text(_profile?['full_name'] ?? 'Pengguna ERP'),
                accountEmail: Text(
                  '${_profile?['username'] ?? '-'} • ${_profile?['role_status'] ?? '-'}',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.dashboard_outlined),
                title: const Text('Dashboard'),
                selected: _selectedModule == null,
                onTap: () {
                  setState(() => _selectedModule = null);
                  Navigator.pop(context);
                },
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  children: topMenus.map((m) => _buildMenuTile(m)).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _buildBody(),
    );
  }
}
