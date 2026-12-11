class MenuModule {
  final String code;
  final String? parentCode;
  final String title;
  final bool isMaster;
  final int sortOrder;
  final bool canView;
  final bool canAdd;
  final bool canEdit;
  final bool canDelete;
  final bool canConfirm;

  const MenuModule({
    required this.code,
    required this.parentCode,
    required this.title,
    required this.isMaster,
    required this.sortOrder,
    required this.canView,
    required this.canAdd,
    required this.canEdit,
    required this.canDelete,
    required this.canConfirm,
  });

  factory MenuModule.fromJson(Map<String, dynamic> json) {
    return MenuModule(
      code: json['code'] as String,
      parentCode: json['parent_code'] as String?,
      title: json['title'] as String,
      isMaster: (json['is_master'] as bool?) ?? false,
      sortOrder: (json['sort_order'] as int?) ?? 0,
      canView: (json['can_view'] as bool?) ?? false,
      canAdd: (json['can_add'] as bool?) ?? false,
      canEdit: (json['can_edit'] as bool?) ?? false,
      canDelete: (json['can_delete'] as bool?) ?? false,
      canConfirm: (json['can_confirm'] as bool?) ?? false,
    );
  }
}
