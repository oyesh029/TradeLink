import 'dart:convert';
import 'dart:io';

import 'package:tradelink/core/api/idempotency.dart';

import 'security.dart';

/// Persistent, tenant-isolated pure-Dart backend data store.
///
/// * Every user created via `/v1/auth/register` starts with an empty **zero-state**
///   workspace (0 clients, 0 orders, 0 invoices, $0 earnings).
/// * The demo/dev tenant (`dev-user` / `usr-001`) holds 5 sample clients so
///   existing dev/demo workflows work immediately.
/// * When [filePath] is supplied, mutations persist atomically (write temp file
///   → rename) so restarts never corrupt state, and timestamped backups can be
///   written to `backups/` on demand.
class ServerStore {
  ServerStore({this.filePath, this.backupDir, bool seedDevClients = true}) {
    if (filePath != null && filePath!.isNotEmpty) {
      _loadFromDisk();
    }
    if (seedDevClients && !_clients.containsKey('dev-user')) {
      _clients['dev-user'] = [
        for (final c in defaultSeedClients) Map<String, dynamic>.from(c),
      ];
    }
    _ensureDemoUsersIfEmpty();
  }

  final String? filePath;
  final String? backupDir;

  static const List<Map<String, dynamic>> defaultSeedClients = [
    {'id': 'cli-001', 'companyName': 'Al Noor Traders LLC', 'country': 'UAE', 'role': 'Importer', 'email': 'ops@alnoor.ae'},
    {'id': 'cli-002', 'companyName': 'Shenzhen Tech Ltd', 'country': 'China', 'role': 'Exporter', 'email': 'export@sztech.cn'},
    {'id': 'cli-003', 'companyName': 'Hamburg Goods GmbH', 'country': 'Germany', 'role': 'Importer', 'email': 'desk@hamburg-goods.de'},
    {'id': 'cli-004', 'companyName': 'Gulf Builders Corp', 'country': 'Saudi Arabia', 'role': 'Importer', 'email': 'buy@gulfbuilders.sa'},
    {'id': 'cli-005', 'companyName': 'London Textiles Co.', 'country': 'UK', 'role': 'Importer', 'email': 'trade@londontextiles.co.uk'},
  ];

  static const List<Map<String, dynamic>> defaultHsCodes = [
    {'hsCode': '5208.11', 'description': 'Plain woven cotton fabric, unbleached', 'customsDutyPct': 11.0, 'salesTaxPct': 18.0, 'totalDutyPct': 29.0},
    {'hsCode': '1006.30', 'description': 'Semi-milled or wholly milled basmati rice', 'customsDutyPct': 0.0, 'salesTaxPct': 0.0, 'totalDutyPct': 0.0},
    {'hsCode': '6302.60', 'description': 'Cotton terry towels and kitchen linen', 'customsDutyPct': 3.0, 'salesTaxPct': 18.0, 'totalDutyPct': 21.0},
    {'hsCode': '9018.90', 'description': 'Surgical and medical instruments', 'customsDutyPct': 3.0, 'salesTaxPct': 0.0, 'totalDutyPct': 3.0},
    {'hsCode': '8517.13', 'description': 'Smartphones and cellular handsets', 'customsDutyPct': 20.0, 'salesTaxPct': 18.0, 'totalDutyPct': 38.0},
    {'hsCode': '4203.10', 'description': 'Leather jackets and articles of apparel', 'customsDutyPct': 20.0, 'salesTaxPct': 18.0, 'totalDutyPct': 38.0},
    {'hsCode': '8471.30', 'description': 'Portable laptops and computing machines', 'customsDutyPct': 0.0, 'salesTaxPct': 18.0, 'totalDutyPct': 18.0},
    {'hsCode': '0902.40', 'description': 'Black tea, fermented and partly fermented', 'customsDutyPct': 11.0, 'salesTaxPct': 18.0, 'totalDutyPct': 29.0},
    {'hsCode': '7214.20', 'description': 'Deformed steel bars and rods for construction', 'customsDutyPct': 11.0, 'salesTaxPct': 18.0, 'totalDutyPct': 29.0},
    {'hsCode': '9506.62', 'description': 'Inflatable footballs and sports balls', 'customsDutyPct': 11.0, 'salesTaxPct': 18.0, 'totalDutyPct': 29.0},
  ];

  // Keyed by normalized email
  final Map<String, Map<String, dynamic>> _usersByEmail = {};
  // Keyed by uid
  final Map<String, List<Map<String, dynamic>>> _clients = {};
  final Map<String, List<Map<String, dynamic>>> _orders = {};
  final Map<String, List<Map<String, dynamic>>> _invoices = {};
  final Map<String, List<Map<String, dynamic>>> _ledger = {};
  final Map<String, List<Map<String, dynamic>>> _documents = {};
  final Map<String, List<Map<String, dynamic>>> _tasks = {};
  final List<Map<String, dynamic>> _auditLogs = [];

  void _ensureDemoUsersIfEmpty() {
    // Only seed non-sensitive demo metadata if explicitly absent? No — keep fresh
    // user table clean so registering any email succeeds predictably!
  }

  String _nowIso() => DateTime.now().toUtc().toIso8601String();

  Map<String, dynamic> _publicUser(Map<String, dynamic> u) => {
        'id': u['id'],
        'fullName': u['fullName'],
        'email': u['email'],
        'companyName': u['companyName'],
        'role': u['role'],
        'createdAt': u['createdAt'],
      };

  // --- Users & Argon2id Auth ---

  Map<String, dynamic>? findUserById(String uid) {
    for (final u in _usersByEmail.values) {
      if (u['id'] == uid) return _publicUser(u);
    }
    return null;
  }

  Map<String, dynamic>? registerUser({
    required String fullName,
    required String email,
    required String password,
    required String companyName,
    required String role,
  }) {
    final normalized = email.trim().toLowerCase();
    if (_usersByEmail.containsKey(normalized)) return null;

    final uid = 'usr-${IdempotencyKeyStore.generateUuidV4()}';
    final record = <String, dynamic>{
      'id': uid,
      'fullName': fullName.trim(),
      'email': normalized,
      'companyName': companyName.trim(),
      'role': role,
      'passwordHash': ServerSecurity.hashPassword(password),
      'createdAt': _nowIso(),
    };
    _usersByEmail[normalized] = record;
    // Newly registered accounts start strictly empty (real zero state).
    _clients[uid] = [];
    _orders[uid] = [];
    _invoices[uid] = [];
    _ledger[uid] = [];
    _documents[uid] = [];
    _tasks[uid] = [];
    recordAudit(uid: uid, action: 'auth.register', resource: 'user', resourceId: uid);
    _persist();
    return _publicUser(record);
  }

  Map<String, dynamic>? authenticateUser(String email, String password) {
    final record = _usersByEmail[email.trim().toLowerCase()];
    if (record == null) return null;
    final stored = '${record['passwordHash'] ?? ''}';
    if (!ServerSecurity.verifyPassword(password, stored)) return null;
    final uid = '${record['id']}';
    recordAudit(uid: uid, action: 'auth.login', resource: 'user', resourceId: uid);
    _persist();
    return _publicUser(record);
  }

  // --- Clients ---

  List<Map<String, dynamic>> listClients(String uid, {String search = ''}) {
    final all = _clients[uid] ?? const [];
    if (search.isEmpty) return List<Map<String, dynamic>>.from(all);
    final q = search.toLowerCase();
    return all.where((c) => '${c['companyName']} ${c['country']} ${c['role']}'.toLowerCase().contains(q)).toList();
  }

  Map<String, dynamic> createClient(String uid, Map<String, dynamic> input) {
    final list = _clients.putIfAbsent(uid, () => []);
    final item = <String, dynamic>{
      'id': 'cli-${IdempotencyKeyStore.generateUuidV4().substring(0, 8)}',
      'companyName': '${input['companyName'] ?? ''}'.trim(),
      'country': '${input['country'] ?? 'Global'}'.trim(),
      'role': '${input['role'] ?? 'Importer'}'.trim(),
      'email': '${input['email'] ?? ''}'.trim(),
      'createdAt': _nowIso(),
    };
    list.insert(0, item);
    recordAudit(uid: uid, action: 'clients.create', resource: 'client', resourceId: '${item['id']}');
    _persist();
    return item;
  }

  Map<String, dynamic>? updateClient(String uid, String id, Map<String, dynamic> patch) {
    final list = _clients[uid];
    if (list == null) return null;
    final idx = list.indexWhere((c) => c['id'] == id);
    if (idx == -1) return null;
    final updated = Map<String, dynamic>.from(list[idx]);
    for (final k in const ['companyName', 'country', 'role', 'email']) {
      if (patch.containsKey(k) && '${patch[k]}'.trim().isNotEmpty) {
        updated[k] = '${patch[k]}'.trim();
      }
    }
    updated['updatedAt'] = _nowIso();
    list[idx] = updated;
    recordAudit(uid: uid, action: 'clients.update', resource: 'client', resourceId: id);
    _persist();
    return updated;
  }

  bool deleteClient(String uid, String id) {
    final list = _clients[uid];
    if (list == null) return false;
    final before = list.length;
    list.removeWhere((c) => c['id'] == id);
    if (list.length == before) return false;
    recordAudit(uid: uid, action: 'clients.delete', resource: 'client', resourceId: id);
    _persist();
    return true;
  }

  // --- Orders ---

  List<Map<String, dynamic>> listOrders(String uid) =>
      List<Map<String, dynamic>>.from(_orders[uid] ?? const []);

  Map<String, dynamic> createOrder(String uid, Map<String, dynamic> input) {
    final list = _orders.putIfAbsent(uid, () => []);
    final value = (input['orderValue'] is num)
        ? (input['orderValue'] as num).toDouble()
        : (double.tryParse('${input['orderValue'] ?? 0}') ?? 0.0);
    final commPct = (input['commissionPct'] is num)
        ? (input['commissionPct'] as num).toDouble()
        : (double.tryParse('${input['commissionPct'] ?? 3.0}') ?? 3.0);
    final id = 'ord-${IdempotencyKeyStore.generateUuidV4()}';
    final item = <String, dynamic>{
      'id': id,
      'orderNumber': 'ORD-${(list.length + 1).toString().padLeft(4, '0')}',
      'buyerName': ServerSecurity.sanitizeSearchTerm('${input['buyerName'] ?? 'Partner'}'),
      'productSummary': '${input['productSummary'] ?? 'Trade consignment'}'.trim(),
      'orderValue': value,
      'commissionPct': commPct,
      'agentCommission': double.parse((value * commPct / 100.0).toStringAsFixed(2)),
      'status': 'Created',
      'progressPct': 20,
      'createdAt': _nowIso(),
    };
    list.insert(0, item);
    recordAudit(uid: uid, action: 'orders.create', resource: 'order', resourceId: id);
    _persist();
    return item;
  }

  Map<String, dynamic>? advanceOrderMilestone(String uid, String id) {
    final list = _orders[uid];
    if (list == null) return null;
    final idx = list.indexWhere((o) => o['id'] == id);
    if (idx == -1) return null;
    final order = Map<String, dynamic>.from(list[idx]);
    final current = (order['progressPct'] as num?)?.toInt() ?? 0;
    final next = (current + 20).clamp(0, 100);
    order['progressPct'] = next;
    order['status'] = next >= 100
        ? 'Completed'
        : next >= 60
            ? 'In Transit'
            : 'Processing';
    order['updatedAt'] = _nowIso();
    list[idx] = order;
    recordAudit(uid: uid, action: 'orders.milestone', resource: 'order', resourceId: id, detail: '$next%');
    _persist();
    return order;
  }

  bool deleteOrder(String uid, String id) {
    final list = _orders[uid];
    if (list == null) return false;
    final before = list.length;
    list.removeWhere((o) => o['id'] == id);
    if (list.length == before) return false;
    recordAudit(uid: uid, action: 'orders.delete', resource: 'order', resourceId: id);
    _persist();
    return true;
  }

  // --- Invoices & Ledger ---

  List<Map<String, dynamic>> listInvoices(String uid) =>
      List<Map<String, dynamic>>.from(_invoices[uid] ?? const []);

  Map<String, dynamic> createInvoice(String uid, Map<String, dynamic> input) {
    final list = _invoices.putIfAbsent(uid, () => []);
    final amount = (input['amount'] is num)
        ? (input['amount'] as num).toDouble()
        : (double.tryParse('${input['amount'] ?? 0}') ?? 0.0);
    final id = 'inv-${IdempotencyKeyStore.generateUuidV4().substring(0, 8)}';
    final item = <String, dynamic>{
      'id': id,
      'invoiceNumber': 'INV-${(list.length + 1).toString().padLeft(4, '0')}',
      'clientName': '${input['clientName'] ?? 'Client'}'.trim(),
      'orderNumber': '${input['orderNumber'] ?? '-'}'.trim(),
      'amount': amount,
      'status': '${input['status'] ?? 'Pending'}'.trim(),
      'createdAt': _nowIso(),
    };
    list.insert(0, item);
    recordAudit(uid: uid, action: 'invoices.create', resource: 'invoice', resourceId: id);
    _persist();
    return item;
  }

  Map<String, dynamic>? markInvoicePaid(String uid, String id) {
    final list = _invoices[uid];
    if (list == null) return null;
    final idx = list.indexWhere((i) => i['id'] == id);
    if (idx == -1) return null;
    final inv = Map<String, dynamic>.from(list[idx]);
    if (inv['status'] == 'Paid') return inv;
    inv['status'] = 'Paid';
    inv['paidAt'] = _nowIso();
    list[idx] = inv;

    final ledgers = _ledger.putIfAbsent(uid, () => []);
    ledgers.insert(0, {
      'id': 'led-${IdempotencyKeyStore.generateUuidV4().substring(0, 8)}',
      'invoiceId': id,
      'orderNumber': inv['orderNumber'],
      'clientName': inv['clientName'],
      'commissionAmount': inv['amount'],
      'status': 'Paid',
      'createdAt': _nowIso(),
    });
    recordAudit(uid: uid, action: 'invoices.paid', resource: 'invoice', resourceId: id);
    _persist();
    return inv;
  }

  // --- Documents ---

  List<Map<String, dynamic>> listDocuments(String uid) =>
      List<Map<String, dynamic>>.from(_documents[uid] ?? const []);

  Map<String, dynamic> createDocument(String uid, Map<String, dynamic> input) {
    final list = _documents.putIfAbsent(uid, () => []);
    final id = 'doc-${IdempotencyKeyStore.generateUuidV4().substring(0, 8)}';
    final item = <String, dynamic>{
      'id': id,
      'title': '${input['title'] ?? 'Untitled'}'.trim(),
      'category': '${input['category'] ?? 'Invoices'}'.trim(),
      'orderNumber': '${input['orderNumber'] ?? '-'}'.trim(),
      'status': '${input['status'] ?? 'Pending'}'.trim(),
      'createdAt': _nowIso(),
    };
    list.insert(0, item);
    recordAudit(uid: uid, action: 'documents.create', resource: 'document', resourceId: id);
    _persist();
    return item;
  }

  // --- Tasks ---

  List<Map<String, dynamic>> listTasks(String uid) =>
      List<Map<String, dynamic>>.from(_tasks[uid] ?? const []);

  Map<String, dynamic> createTask(String uid, Map<String, dynamic> input) {
    final list = _tasks.putIfAbsent(uid, () => []);
    final id = 'tsk-${IdempotencyKeyStore.generateUuidV4().substring(0, 8)}';
    final item = <String, dynamic>{
      'id': id,
      'title': '${input['title'] ?? ''}'.trim(),
      'priority': '${input['priority'] ?? 'Normal'}'.trim(),
      'isDone': input['isDone'] == true,
      'createdAt': _nowIso(),
    };
    list.insert(0, item);
    recordAudit(uid: uid, action: 'tasks.create', resource: 'task', resourceId: id);
    _persist();
    return item;
  }

  Map<String, dynamic>? toggleTask(String uid, String id) {
    final list = _tasks[uid];
    if (list == null) return null;
    final idx = list.indexWhere((t) => t['id'] == id);
    if (idx == -1) return null;
    final task = Map<String, dynamic>.from(list[idx]);
    task['isDone'] = !(task['isDone'] == true);
    task['updatedAt'] = _nowIso();
    list[idx] = task;
    recordAudit(uid: uid, action: 'tasks.toggle', resource: 'task', resourceId: id);
    _persist();
    return task;
  }

  bool deleteTask(String uid, String id) {
    final list = _tasks[uid];
    if (list == null) return false;
    final before = list.length;
    list.removeWhere((t) => t['id'] == id);
    if (list.length == before) return false;
    recordAudit(uid: uid, action: 'tasks.delete', resource: 'task', resourceId: id);
    _persist();
    return true;
  }

  // --- Dashboard (always computed from real tenant data -> 0 on fresh account) ---

  Map<String, dynamic> dashboardFor(String uid) {
    final clients = _clients[uid] ?? const [];
    final orders = _orders[uid] ?? const [];
    final invoices = _invoices[uid] ?? const [];
    final ledger = _ledger[uid] ?? const [];
    final tasks = _tasks[uid] ?? const [];

    final paidTotal = ledger
        .where((e) => e['status'] == 'Paid')
        .fold<double>(0.0, (a, e) => a + ((e['commissionAmount'] as num?)?.toDouble() ?? 0.0));
    final pendingInv = invoices
        .where((i) => i['status'] != 'Paid')
        .fold<double>(0.0, (a, i) => a + ((i['amount'] as num?)?.toDouble() ?? 0.0));
    final orderVolume = orders.fold<double>(
        0.0, (a, o) => a + ((o['orderValue'] as num?)?.toDouble() ?? 0.0));

    return {
      'uid': uid,
      'clientsCount': clients.length,
      'ordersCount': orders.length,
      'activeOrdersCount': orders.where((o) => o['status'] != 'Completed').length,
      'invoicesCount': invoices.length,
      'openTasksCount': tasks.where((t) => t['isDone'] != true).length,
      'totalOrderVolume': double.parse(orderVolume.toStringAsFixed(2)),
      'totalReceived': double.parse(paidTotal.toStringAsFixed(2)),
      'totalPending': double.parse(pendingInv.toStringAsFixed(2)),
      'totalMonthlyEarnings': double.parse((paidTotal + pendingInv).toStringAsFixed(2)),
      'isFreshAccount': clients.isEmpty && orders.isEmpty && invoices.isEmpty && ledger.isEmpty,
    };
  }

  // --- HS Codes ---

  List<Map<String, dynamic>> searchHsCodes(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return List<Map<String, dynamic>>.from(defaultHsCodes);
    return defaultHsCodes
        .where((h) => '${h['hsCode']} ${h['description']}'.toLowerCase().contains(q))
        .toList();
  }

  // --- Audit & Backups ---

  void recordAudit({
    required String uid,
    required String action,
    required String resource,
    required String resourceId,
    String detail = '',
  }) {
    _auditLogs.insert(0, {
      'ts': _nowIso(),
      'uid': uid,
      'action': action,
      'resource': resource,
      'resourceId': resourceId,
      if (detail.isNotEmpty) 'detail': detail,
    });
    if (_auditLogs.length > 500) _auditLogs.removeLast();
  }

  List<Map<String, dynamic>> listAuditLogs({String? scopeUid}) {
    if (scopeUid == null) return List<Map<String, dynamic>>.from(_auditLogs);
    return _auditLogs.where((a) => a['uid'] == scopeUid).toList();
  }

  Map<String, dynamic> snapshotJson() => {
        'schemaVersion': 1,
        'exportedAt': _nowIso(),
        'users': _usersByEmail,
        'clients': _clients,
        'orders': _orders,
        'invoices': _invoices,
        'ledger': _ledger,
        'documents': _documents,
        'tasks': _tasks,
        'auditLogs': _auditLogs,
      };

  Map<String, dynamic> createBackup() {
    final ts = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final fileName = 'tradelink_backup_$ts.json';
    final json = jsonEncode(snapshotJson());
    String savedPath = 'memory://$fileName';
    final dirPath = backupDir ?? (filePath != null && filePath!.isNotEmpty ? '${File(filePath!).parent.path}/backups' : null);
    if (dirPath != null) {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final target = File('${dir.path}/$fileName');
      target.writeAsStringSync(json, flush: true);
      savedPath = target.path;
    }
    return {
      'fileName': fileName,
      'path': savedPath,
      'bytes': utf8.encode(json).length,
      'createdAt': _nowIso(),
      'usersCount': _usersByEmail.length,
    };
  }

  List<String> listBackups() {
    final dirPath = backupDir ?? (filePath != null && filePath!.isNotEmpty ? '${File(filePath!).parent.path}/backups' : null);
    if (dirPath == null) return const [];
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return const [];
    return dir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort((a, b) => b.compareTo(a));
  }

  Map<String, dynamic> verifyBackup(String fileName) {
    final safeName = fileName.trim();
    if (safeName.isEmpty || safeName.contains('/') || safeName.contains('\\') || safeName.contains('..')) {
      return {'valid': false, 'error': 'Invalid backup file name'};
    }
    final dirPath = backupDir ?? (filePath != null && filePath!.isNotEmpty ? '${File(filePath!).parent.path}/backups' : null);
    if (dirPath == null) return {'valid': false, 'error': 'Disk backups not configured'};
    final file = File('$dirPath/$safeName');
    if (!file.existsSync()) return {'valid': false, 'error': 'Backup not found'};
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, dynamic>) {
        return {'valid': false, 'error': 'Corrupt snapshot format'};
      }
      final users = decoded['users'] is Map ? (decoded['users'] as Map).length : 0;
      return {
        'valid': true,
        'fileName': safeName,
        'schemaVersion': decoded['schemaVersion'] ?? 1,
        'exportedAt': decoded['exportedAt'] ?? '',
        'usersCount': users,
        'bytes': file.lengthSync(),
      };
    } catch (_) {
      return {'valid': false, 'error': 'Snapshot JSON parse error'};
    }
  }

  void _persist() {
    if (filePath == null || filePath!.isEmpty) return;
    final target = File(filePath!);
    if (!target.parent.existsSync()) target.parent.createSync(recursive: true);
    final tmp = File('${target.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(snapshotJson()), flush: true);
    tmp.renameSync(target.path);
  }

  void _loadFromDisk() {
    final f = File(filePath!);
    if (!f.existsSync()) return;
    try {
      final raw = jsonDecode(f.readAsStringSync());
      if (raw is! Map<String, dynamic>) return;
      void loadMapOfLists(String key, Map<String, List<Map<String, dynamic>>> dest) {
        final section = raw[key];
        if (section is! Map) return;
        section.forEach((k, v) {
          if (v is List) {
            dest['$k'] = [
              for (final item in v)
                if (item is Map) Map<String, dynamic>.from(item),
            ];
          }
        });
      }

      final users = raw['users'];
      if (users is Map) {
        users.forEach((k, v) {
          if (v is Map) _usersByEmail['$k'] = Map<String, dynamic>.from(v);
        });
      }
      loadMapOfLists('clients', _clients);
      loadMapOfLists('orders', _orders);
      loadMapOfLists('invoices', _invoices);
      loadMapOfLists('ledger', _ledger);
      loadMapOfLists('documents', _documents);
      loadMapOfLists('tasks', _tasks);
      final logs = raw['auditLogs'];
      if (logs is List) {
        _auditLogs.addAll([
          for (final item in logs)
            if (item is Map) Map<String, dynamic>.from(item),
        ]);
      }
    } catch (_) {
      // Corrupt snapshot is ignored rather than crashing startup.
    }
  }
}
