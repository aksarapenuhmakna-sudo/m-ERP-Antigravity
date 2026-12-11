import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/menu_module.dart';
import '../services/gdrive_service.dart';

class AssetsScreen extends StatefulWidget {
  final MenuModule permission;
  const AssetsScreen({super.key, required this.permission});

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();
  bool _loading = true;
  List<Map<String, dynamic>> _assets = [];

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    setState(() => _loading = true);
    try {
      // Pagination ketat (50 baris) untuk menghemat egress Supabase paket Free
      final res = await _supabase
          .from('assets')
          .select('id, asset_code, name, location_name, photo_drive_id, status')
          .order('id', ascending: false)
          .range(0, 49);

      setState(() {
        _assets = List<Map<String, dynamic>>.from(res);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat aset: $e')),
        );
      }
    }
  }

  Future<void> _addAssetDialog() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final locCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Aset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: 'Kode Aset'),
            ),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Aset'),
            ),
            TextField(
              controller: locCtrl,
              decoration: const InputDecoration(labelText: 'Lokasi'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && codeCtrl.text.trim().isNotEmpty && nameCtrl.text.trim().isNotEmpty) {
      try {
        await _supabase.from('assets').insert({
          'asset_code': codeCtrl.text.trim(),
          'name': nameCtrl.text.trim(),
          'location_name': locCtrl.text.trim(),
          'created_by': _supabase.auth.currentUser?.id,
        });
        await _loadAssets();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menambah aset: $e')),
          );
        }
      }
    }
  }

  Future<void> _uploadAssetPhoto(Map<String, dynamic> asset) async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1280,
      imageQuality: 80,
    );
    if (picked == null) return;

    try {
      final bytes = await picked.readAsBytes();
      final driveFileId = await GDriveService.uploadFile(
        bytes: bytes,
        filename: 'aset_${asset['asset_code']}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        moduleCode: widget.permission.code,
        action: 'edit',
      );

      await _supabase
          .from('assets')
          .update({'photo_drive_id': driveFileId})
          .eq('id', asset['id']);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto berhasil diunggah ke Google Drive')),
        );
      }
      await _loadAssets();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal upload foto: $e')),
        );
      }
    }
  }

  Future<void> _previewPhoto(String fileId) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Foto Aset (Google Drive)'),
        content: FutureBuilder<Uint8List>(
          future: GDriveService.downloadFileBytes(
            fileId: fileId,
            moduleCode: widget.permission.code,
          ),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError || !snap.hasData) {
              return Text('Gagal memuat foto: ${snap.error}');
            }
            return Image.memory(snap.data!, fit: BoxFit.contain);
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _assets.isEmpty
              ? const Center(child: Text('Belum ada data aset.'))
              : RefreshIndicator(
                  onRefresh: _loadAssets,
                  child: ListView.separated(
                    itemCount: _assets.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = _assets[index];
                      final driveId = item['photo_drive_id'] as String?;
                      return ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.inventory_2_outlined)),
                        title: Text('${item['asset_code']} — ${item['name']}'),
                        subtitle: Text('Lokasi: ${item['location_name'] ?? '-'} • ${item['status']}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (driveId != null && driveId.isNotEmpty)
                              IconButton(
                                tooltip: 'Lihat Foto',
                                icon: const Icon(Icons.image_outlined),
                                onPressed: () => _previewPhoto(driveId),
                              ),
                            if (widget.permission.canEdit)
                              IconButton(
                                tooltip: 'Ambil / Upload Foto',
                                icon: const Icon(Icons.camera_alt_outlined),
                                onPressed: () => _uploadAssetPhoto(item),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: widget.permission.canAdd
          ? FloatingActionButton.extended(
              onPressed: _addAssetDialog,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Aset'),
            )
          : null,
    );
  }
}
