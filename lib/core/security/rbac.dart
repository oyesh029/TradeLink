import '../../models/trade_models.dart';

/// Fine-grained capabilities governed by Role-Based Access Control (RBAC).
enum Permission {
  clientsRead,
  clientsWrite,
  clientsDelete,
  ordersCreate,
  ordersApprove,
  invoicesRead,
  invoicesWrite,
  invoicesApprove,
  documentsUpload,
  documentsDelete,
  exportsRun,
  auditRead,
  fxRatesWrite,
  hsCodesWrite,
  adminManageUsers,
}

/// Thrown when the current role lacks a required [Permission].
class ForbiddenException implements Exception {
  const ForbiddenException(this.role, this.permission);

  final UserRole role;
  final Permission permission;

  @override
  String toString() =>
      'Role "${role.name}" lacks permission "${permission.name}".';
}

/// Central RBAC policy matrix matching Supabase RLS and backend middleware.
/// Client-side checks improve UX only; authoritative enforcement always runs on
/// Firestore Security Rules, Supabase RLS, and the backend API gateway.
class RbacPolicy {
  RbacPolicy._();

  static const Map<UserRole, Set<Permission>> _matrix = {
    UserRole.agent: {
      Permission.clientsRead,
      Permission.clientsWrite,
      Permission.clientsDelete,
      Permission.ordersCreate,
      Permission.ordersApprove,
      Permission.invoicesRead,
      Permission.invoicesWrite,
      Permission.invoicesApprove,
      Permission.documentsUpload,
      Permission.documentsDelete,
      Permission.exportsRun,
      Permission.auditRead,
    },
    UserRole.importer: {
      Permission.clientsRead,
      Permission.ordersCreate,
      Permission.invoicesRead,
      Permission.documentsUpload,
      Permission.exportsRun,
    },
    UserRole.exporter: {
      Permission.clientsRead,
      Permission.ordersCreate,
      Permission.invoicesRead,
      Permission.invoicesWrite,
      Permission.documentsUpload,
      Permission.exportsRun,
    },
    UserRole.admin: {
      Permission.clientsRead,
      Permission.clientsWrite,
      Permission.clientsDelete,
      Permission.ordersCreate,
      Permission.ordersApprove,
      Permission.invoicesRead,
      Permission.invoicesWrite,
      Permission.invoicesApprove,
      Permission.documentsUpload,
      Permission.documentsDelete,
      Permission.exportsRun,
      Permission.auditRead,
      Permission.fxRatesWrite,
      Permission.hsCodesWrite,
      Permission.adminManageUsers,
    },
  };

  static bool can(UserRole role, Permission permission) =>
      _matrix[role]?.contains(permission) ?? false;

  static Set<Permission> permissionsOf(UserRole role) =>
      Set.unmodifiable(_matrix[role] ?? const {});

  static void require(UserRole role, Permission permission) {
    if (!can(role, permission)) {
      throw ForbiddenException(role, permission);
    }
  }
}
