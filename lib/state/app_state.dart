import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/templates.dart';
import '../models/models.dart';
import '../services/cloud.dart';
import '../services/google_auth.dart';
import '../utils/format.dart';

class OpResult {
  final bool ok;
  final String message;
  const OpResult(this.ok, this.message);
  const OpResult.fail(this.message) : ok = false;
  const OpResult.done(this.message) : ok = true;
}

class Period {
  final int index;
  final String label;
  final DateTime due;
  const Period(this.index, this.label, this.due);
}

class ComplianceData {
  final List<Membership> members;
  final List<Period> periods;
  final Map<String, Bill> cells; // '<membershipId>|<periodIndex>'
  final int dueCount;
  final int paidCount;
  final int lateMembers;
  final int arrearsTotal;

  const ComplianceData({
    required this.members,
    required this.periods,
    required this.cells,
    required this.dueCount,
    required this.paidCount,
    required this.lateMembers,
    required this.arrearsTotal,
  });

  double get rate => dueCount == 0 ? 1 : paidCount / dueCount;
}

class TargetInfo {
  final int target;
  final int collected;
  final int remaining;
  final DateTime deadline;
  final int weeklyRate;
  final DateTime? predicted;
  final int neededPerWeek;
  final int neededPerMemberPerWeek;
  final int extraPerMemberPerWeek;
  final int daysLeft;
  final bool reached;
  final bool onTrack;

  const TargetInfo({
    required this.target,
    required this.collected,
    required this.remaining,
    required this.deadline,
    required this.weeklyRate,
    required this.predicted,
    required this.neededPerWeek,
    required this.neededPerMemberPerWeek,
    required this.extraPerMemberPerWeek,
    required this.daysLeft,
    required this.reached,
    required this.onTrack,
  });

  double get progress => target == 0 ? 0 : (collected / target).clamp(0, 1).toDouble();
}

class ReportData {
  final int opening;
  final int totalIn;
  final int totalOut;
  final Map<String, int> inByCategory;
  final Map<String, int> outByCategory;
  final int billsDue;
  final int billsPaid;
  final List<Txn> txns;

  const ReportData({
    required this.opening,
    required this.totalIn,
    required this.totalOut,
    required this.inByCategory,
    required this.outByCategory,
    required this.billsDue,
    required this.billsPaid,
    required this.txns,
  });

  int get closing => opening + totalIn - totalOut;
  double get compliance => billsDue == 0 ? 1 : billsPaid / billsDue;
}

class MemberStats {
  final int streak;
  final int best;
  final int onTime;
  final int late;
  final int paidCount;
  final int prepaid;
  final int maxBatch;
  final int overdue;

  const MemberStats({
    this.streak = 0,
    this.best = 0,
    this.onTime = 0,
    this.late = 0,
    this.paidCount = 0,
    this.prepaid = 0,
    this.maxBatch = 0,
    this.overdue = 0,
  });

  static const levels = <(int, String)>[(0, 'Pemula'), (3, 'Rajin'), (6, 'Teladan'), (12, 'Bintang Kas'), (24, 'Legenda Kas')];

  int get _levelIndex {
    var idx = 0;
    for (var i = 0; i < levels.length; i++) {
      if (onTime >= levels[i].$1) idx = i;
    }
    return idx;
  }

  String get level => levels[_levelIndex].$2;
  int get levelNumber => _levelIndex + 1;
  String? get nextLevel => _levelIndex + 1 < levels.length ? levels[_levelIndex + 1].$2 : null;
  int get toNextLevel => _levelIndex + 1 < levels.length ? levels[_levelIndex + 1].$1 - onTime : 0;

  double get levelProgress {
    final i = _levelIndex;
    if (i + 1 >= levels.length) return 1;
    final lo = levels[i].$1, hi = levels[i + 1].$1;
    return ((onTime - lo) / (hi - lo)).clamp(0, 1).toDouble();
  }

  MemberStats merge(MemberStats o) => MemberStats(
        streak: max(streak, o.streak),
        best: max(best, o.best),
        onTime: onTime + o.onTime,
        late: late + o.late,
        paidCount: paidCount + o.paidCount,
        prepaid: prepaid + o.prepaid,
        maxBatch: max(maxBatch, o.maxBatch),
        overdue: overdue + o.overdue,
      );
}

class RaporData {
  final String label;
  final ReportData report;
  final List<(Membership, MemberStats)> top;
  final int lateMembers;
  final int memberCount;
  final Txn? biggestOut;
  final String headline;

  const RaporData({
    required this.label,
    required this.report,
    required this.top,
    required this.lateMembers,
    required this.memberCount,
    required this.biggestOut,
    required this.headline,
  });
}

class AppState extends ChangeNotifier {
  static const _dbKey = 'kasin_db_v2';
  static const _darkKey = 'kasin_dark';
  static const _sessionKey = 'kasin_session';
  static const _recentKey = 'kasin_recent_emails';
  static const systemUser = 'system';

  final _rng = Random();
  SharedPreferences? _prefs;
  bool ready = false;

  List<AppUser> users = [];
  List<Fund> funds = [];
  List<Membership> memberships = [];
  List<BillingPlan> plans = [];
  List<Bill> bills = [];
  List<Payment> payments = [];
  List<Txn> txns = [];
  List<ExpenseRequest> requests = [];
  List<AuditLog> logs = [];
  List<AppNotif> notifs = [];
  String? currentUserId;
  bool darkMode = false;

  // ---- database online
  bool get cloud => Cloud.enabled;
  final Map<String, String> _base = {};
  final Map<String, int> _ver = {};
  final Map<String, String> _notifBase = {};
  Future<void> _sync = Future.value();
  String? syncError;

  // ============================================================ lifecycle

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    darkMode = _prefs!.getBool(_darkKey) ?? false;
    if (cloud) {
      try {
        await Cloud.instance.init();
        if (Cloud.instance.uid != null) {
          await _pullAll();
          currentUserId = Cloud.instance.uid;
          _startRealtime();
          _refresh();
          _queueSync();
        }
      } catch (e) {
        syncError = 'Tidak bisa terhubung ke server: $e';
      }
      ready = true;
      notifyListeners();
      return;
    }
    final raw = _prefs!.getString(_dbKey);
    if (raw == null) {
      _seed();
    } else {
      try {
        _load(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _clear();
        _seed();
      }
    }
    currentUserId = _prefs!.getString(_sessionKey);
    darkMode = _prefs!.getBool(_darkKey) ?? false;
    if (currentUserId != null && userById(currentUserId!) == null) currentUserId = null;
    _refresh();
    await _save();
    ready = true;
    notifyListeners();
  }

  /// Dipanggil saat aplikasi dibuka kembali: buat tagihan baru, tandai keterlambatan, kirim pengingat.
  void refresh() {
    if (cloud) {
      if (currentUserId != null) _catchUp();
      return;
    }
    _commit();
  }

  List<T> _list<T>(Map<String, dynamic> j, String key, T Function(Map<String, dynamic>) f) =>
      (j[key] as List? ?? const []).map((e) => f(Map<String, dynamic>.from(e as Map))).toList();

  void _load(Map<String, dynamic> j) {
    users = _list(j, 'users', AppUser.fromJson);
    funds = _list(j, 'funds', Fund.fromJson);
    memberships = _list(j, 'memberships', Membership.fromJson);
    plans = _list(j, 'plans', BillingPlan.fromJson);
    bills = _list(j, 'bills', Bill.fromJson);
    payments = _list(j, 'payments', Payment.fromJson);
    txns = _list(j, 'txns', Txn.fromJson);
    requests = _list(j, 'requests', ExpenseRequest.fromJson);
    logs = _list(j, 'logs', AuditLog.fromJson);
    notifs = _list(j, 'notifs', AppNotif.fromJson);
  }

  Map<String, dynamic> _toJson() => {
        'users': users.map((e) => e.toJson()).toList(),
        'funds': funds.map((e) => e.toJson()).toList(),
        'memberships': memberships.map((e) => e.toJson()).toList(),
        'plans': plans.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'payments': payments.map((e) => e.toJson()).toList(),
        'txns': txns.map((e) => e.toJson()).toList(),
        'requests': requests.map((e) => e.toJson()).toList(),
        'logs': logs.map((e) => e.toJson()).toList(),
        'notifs': notifs.map((e) => e.toJson()).toList(),
      };

  void _clear() {
    users = [];
    funds = [];
    memberships = [];
    plans = [];
    bills = [];
    payments = [];
    txns = [];
    requests = [];
    logs = [];
    notifs = [];
  }

  Future<void> _save() async {
    if (cloud) {
      _queueSync();
      return;
    }
    await _prefs?.setString(_dbKey, jsonEncode(_toJson()));
  }

  // ============================================================ sinkron online

  void _queueSync() {
    if (currentUserId == null) return;
    _sync = _sync.then((_) => _pushAll()).catchError((Object e) {
      syncError = 'Gagal menyimpan ke server, akan dicoba lagi. ($e)';
      notifyListeners();
    });
  }

  List<Map<String, dynamic>> _sortedJson<T>(Iterable<T> items, String Function(T) id, Map<String, dynamic> Function(T) js) {
    final list = items.toList()..sort((a, b) => id(a).compareTo(id(b)));
    return [for (final e in list) js(e)];
  }

  Map<String, dynamic> _docOf(String fid) => {
        'fund': fundById(fid)!.toJson(),
        'memberships': _sortedJson(memberships.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
        'plans': _sortedJson(plans.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
        'bills': _sortedJson(bills.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
        'payments': _sortedJson(payments.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
        'txns': _sortedJson(txns.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
        'requests': _sortedJson(requests.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
        'logs': _sortedJson(logs.where((e) => e.fundId == fid), (e) => e.id, (e) => e.toJson()),
      };

  void _applyDoc(Map<String, dynamic> d) {
    final f = Fund.fromJson(Map<String, dynamic>.from(d['fund'] as Map));
    final fid = f.id;
    funds
      ..removeWhere((x) => x.id == fid)
      ..add(f);
    memberships
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'memberships', Membership.fromJson));
    plans
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'plans', BillingPlan.fromJson));
    bills
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'bills', Bill.fromJson));
    payments
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'payments', Payment.fromJson));
    txns
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'txns', Txn.fromJson));
    requests
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'requests', ExpenseRequest.fromJson));
    logs
      ..removeWhere((x) => x.fundId == fid)
      ..addAll(_list(d, 'logs', AuditLog.fromJson));
  }

  Future<void> _pullAll() async {
    final docs = await Cloud.instance.fetchDocs();
    _clear();
    _base.clear();
    _ver.clear();
    _notifBase.clear();
    for (final row in docs) {
      final data = Map<String, dynamic>.from(row['data'] as Map);
      final id = row['id'] as String;
      _applyDoc(data);
      _base[id] = canonJson(data);
      _ver[id] = row['version'] as int;
    }
    await _pullPeople();
    for (final j in await Cloud.instance.fetchNotifs()) {
      final n = AppNotif.fromJson(j);
      notifs.add(n);
      _notifBase[n.id] = canonJson(n.toJson());
    }
  }

  Future<void> _pullPeople() async {
    final me = Cloud.instance.uid;
    final ids = <String>{if (me != null) me, for (final m in memberships) if (m.userId != null) m.userId!};
    final rows = await Cloud.instance.profiles(ids);
    users = [
      for (final r in rows)
        AppUser(
          id: r['id'] as String,
          name: (r['name'] ?? '').toString(),
          email: (r['email'] ?? '').toString(),
          phone: (r['phone'] ?? '').toString(),
          password: '',
        ),
    ];
    if (me != null && userById(me) == null) {
      final meta = Cloud.instance.userMeta;
      final email = Cloud.instance.email ?? '';
      final name = (meta['name'] ?? '').toString().trim();
      final phone = (meta['phone'] ?? '').toString().trim();
      final u = AppUser(id: me, name: name.isEmpty ? email.split('@').first : name, email: email, phone: phone, password: '');
      users.add(u);
      await Cloud.instance.upsertProfile(name: u.name, email: u.email, phone: u.phone);
    }
  }

  Future<void> _pushAll() async {
    if (Cloud.instance.uid == null) return;
    for (final f in List.of(funds)) {
      await _pushFund(f.id);
    }
    final changed = <Map<String, dynamic>>[];
    for (final n in notifs) {
      final j = n.toJson();
      final c = canonJson(j);
      if (_notifBase[n.id] != c) {
        changed.add(j);
        _notifBase[n.id] = c;
      }
    }
    await Cloud.instance.upsertNotifs(changed);
    notifs.removeWhere((n) => n.userId != currentUserId);
    if (syncError != null) {
      syncError = null;
      notifyListeners();
    }
  }

  Future<void> _pushFund(String fid) async {
    for (var attempt = 0; attempt < 4; attempt++) {
      final f = fundById(fid);
      if (f == null) return;
      final doc = _docOf(fid);
      final c = canonJson(doc);
      if (_base[fid] == c) return;
      final v = _ver[fid];
      if (v == null) {
        await Cloud.instance.insertDoc(fid, f.inviteCode, doc);
        _base[fid] = c;
        _ver[fid] = 1;
        return;
      }
      if (await Cloud.instance.updateDoc(fid, v, f.inviteCode, doc)) {
        _base[fid] = c;
        _ver[fid] = v + 1;
        return;
      }
      // Bentrok: orang lain menyimpan duluan. Gabungkan lalu coba lagi.
      final remote = await Cloud.instance.fetchDoc(fid);
      if (remote == null) return;
      final rdata = Map<String, dynamic>.from(remote['data'] as Map);
      final base = Map<String, dynamic>.from(jsonDecode(_base[fid]!) as Map);
      _applyDoc(merge3(base, doc, rdata));
      _base[fid] = canonJson(rdata);
      _ver[fid] = remote['version'] as int;
      notifyListeners();
    }
  }

  Future<void> _mergeRemote(String fid) async {
    final remote = await Cloud.instance.fetchDoc(fid);
    if (remote == null) return;
    final v = remote['version'] as int;
    final known = _ver[fid];
    if (known != null && v <= known) return;
    final rdata = Map<String, dynamic>.from(remote['data'] as Map);
    final base = _base[fid];
    if (fundById(fid) != null && base != null) {
      _applyDoc(merge3(Map<String, dynamic>.from(jsonDecode(base) as Map), _docOf(fid), rdata));
    } else {
      _applyDoc(rdata);
    }
    _base[fid] = canonJson(rdata);
    _ver[fid] = v;
    await _pullPeople();
    notifyListeners();
    await _pushFund(fid);
  }

  void _onRemoteDoc(String fid) {
    _sync = _sync.then((_) => _mergeRemote(fid)).catchError((Object e) {
      syncError = 'Gagal memuat perubahan terbaru. ($e)';
      notifyListeners();
    });
  }

  void _catchUp() {
    _sync = _sync.then((_) async {
      final rows = await Cloud.instance.fetchDocs();
      for (final row in rows) {
        final id = row['id'] as String;
        final v = row['version'] as int;
        if (_ver[id] == null || v > _ver[id]!) await _mergeRemote(id);
      }
      _refresh();
      notifyListeners();
      await _pushAll();
    }).catchError((Object e) {
      syncError = 'Tidak bisa terhubung ke server. ($e)';
      notifyListeners();
    });
  }

  void _startRealtime() {
    Cloud.instance.startRealtime(
      onRemoved: (fid) {
        if (fundById(fid) == null) return;
        _dropFundLocal(fid);
        notifyListeners();
      },
      onDoc: _onRemoteDoc,
      onNotif: (j) {
        final n = AppNotif.fromJson(j);
        if (notifs.any((x) => x.id == n.id)) return;
        notifs.add(n);
        _notifBase[n.id] = canonJson(n.toJson());
        notifyListeners();
      },
    );
  }

  Future<OpResult> _afterCloudLogin() async {
    try {
      await _pullAll();
    } catch (e) {
      return OpResult.fail('Berhasil masuk, tapi data gagal dimuat: $e');
    }
    currentUserId = Cloud.instance.uid;
    final u = currentUser;
    if (u != null) _rememberAccount(u.email, u.name);
    _startRealtime();
    syncError = null;
    _commit();
    return OpResult.done('Selamat datang, ${u?.name ?? ''}!');
  }

  /// Masuk: online kalau database terhubung, lokal kalau belum.
  Future<OpResult> signIn(String email, String password) async {
    if (!cloud) return login(email, password);
    if (email.trim().isEmpty || password.isEmpty) return const OpResult.fail('Isi email dan kata sandi.');
    final err = await Cloud.instance.signIn(email, password);
    if (err != null) return OpResult.fail(err);
    return _afterCloudLogin();
  }

  Future<OpResult> signUp({required String name, required String email, String phone = '', required String password}) async {
    if (!cloud) return register(name: name, email: email, phone: phone, password: password);
    if (name.trim().length < 2) return const OpResult.fail('Nama terlalu pendek.');
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) return const OpResult.fail('Format email tidak valid.');
    if (password.length < 6) return const OpResult.fail('Kata sandi minimal 6 karakter.');
    final (err, needConfirm) = await Cloud.instance.signUp(email: email, password: password, name: name, phone: phone);
    if (err != null) return OpResult.fail(err);
    if (needConfirm) {
      _rememberAccount(email.trim(), name.trim());
      notifyListeners();
      return OpResult.done('Akun dibuat! Buka email ${email.trim()}, klik link konfirmasi, lalu masuk.');
    }
    return _afterCloudLogin();
  }

  /// Gabung kas dengan kode (online: lewat server, supaya kas dari HP lain ikut muncul).
  Future<OpResult> joinWithCode(String code) async {
    if (!cloud) return joinByCode(code);
    if (code.trim().isEmpty) return const OpResult.fail('Masukkan kode kas.');
    try {
      await _sync;
      final fid = await Cloud.instance.joinFund(code);
      if (fid == null) return const OpResult.fail('Kode kas tidak ditemukan.');
      final remote = await Cloud.instance.fetchDoc(fid);
      if (remote == null) return const OpResult.fail('Kas tidak bisa dibuka. Coba lagi.');
      final rdata = Map<String, dynamic>.from(remote['data'] as Map);
      _applyDoc(rdata);
      _base[fid] = canonJson(rdata);
      _ver[fid] = remote['version'] as int;
      await _pullPeople();
    } catch (e) {
      return OpResult.fail('Tidak bisa terhubung ke server. ($e)');
    }
    return joinByCode(code);
  }

  void _commit() {
    _refresh();
    notifyListeners();
    _save();
  }

  void _refresh() {
    _generateBills();
    final now = DateTime.now();
    // pengingat: tunai belum dikonfirmasi 2 hari
    for (final p in payments) {
      if (p.status == PayStatus.pending && p.method == PayMethod.tunai && !p.reminded && now.difference(p.createdAt).inDays >= 2) {
        p.reminded = true;
        final f = fundById(p.fundId);
        if (f != null) {
          _notify(_managerUserIds(p.fundId), p.fundId, 'Uang tunai belum dikonfirmasi',
              '${memberName(p.membershipId)} sudah menandai bayar tunai ${rp(p.amount)} di ${f.name} 2 hari lalu. Sudah terima uangnya?');
        }
      }
    }
    // pengingat: dana di muka belum dilaporkan 3 hari
    for (final r in requests) {
      if (!r.isAdvance || r.status != ReqStatus.approved || r.reportedAt != null || r.reminded) continue;
      final given = r.approvals.isEmpty ? r.createdAt : r.approvals.last.at;
      if (now.difference(given).inDays < 3) continue;
      r.reminded = true;
      final req = membershipById(r.requesterId);
      final ids = <String>{..._managerUserIds(r.fundId), if (req?.userId != null) req!.userId!};
      _notify(ids, r.fundId, 'Nota belum dilaporkan', 'Dana ${rp(r.amount)} untuk "${r.reason}" belum dilaporkan notanya.');
    }
    for (final r in requests) {
      if (r.status == ReqStatus.pending && now.isAfter(r.deadline)) {
        r.status = ReqStatus.expired;
        _log(r.fundId, systemUser, 'Pengajuan kedaluwarsa', '${rp(r.amount)} · ${r.reason}');
        final req = membershipById(r.requesterId);
        if (req?.userId != null) {
          _notify([req!.userId!], r.fundId, 'Pengajuan kedaluwarsa',
              'Pengajuan ${rp(r.amount)} tidak mendapat cukup persetujuan sampai batas waktu.');
        }
      }
    }
    _autoReminders();
  }

  void setDarkMode(bool value) {
    darkMode = value;
    _prefs?.setBool(_darkKey, value);
    notifyListeners();
  }

  Future<void> resetDemo() async {
    if (cloud) return;
    _clear();
    _seed();
    currentUserId = null;
    await _prefs?.remove(_sessionKey);
    _refresh();
    await _save();
    notifyListeners();
  }

  // ============================================================ lookups

  AppUser? get currentUser => currentUserId == null ? null : userById(currentUserId!);
  AppUser? userById(String id) => users.where((u) => u.id == id).firstOrNull;
  Fund? fundById(String id) => funds.where((f) => f.id == id).firstOrNull;
  Membership? membershipById(String id) => memberships.where((m) => m.id == id).firstOrNull;
  Bill? billById(String id) => bills.where((b) => b.id == id).firstOrNull;
  Payment? paymentById(String id) => payments.where((p) => p.id == id).firstOrNull;
  Txn? txnById(String id) => txns.where((t) => t.id == id).firstOrNull;
  BillingPlan? planById(String id) => plans.where((p) => p.id == id).firstOrNull;

  String userName(String userId) {
    if (userId == systemUser) return 'Sistem';
    return userById(userId)?.name ?? 'Pengguna';
  }

  String memberName(String membershipId) => membershipById(membershipId)?.displayName ?? 'Anggota';

  Membership? myMembership(String fundId) => memberships
      .where((m) => m.fundId == fundId && m.userId == currentUserId && m.active && !m.pending)
      .firstOrNull;

  /// Kas yang sedang kuminta untuk bergabung (menunggu persetujuan pemilik).
  List<Fund> get myPendingFunds => funds
      .where((f) => !f.archived && memberships.any((m) => m.fundId == f.id && m.userId == currentUserId && m.active && m.pending))
      .toList();

  /// Permintaan bergabung yang menunggu persetujuan di satu kas.
  List<Membership> pendingJoins(String fundId) =>
      memberships.where((m) => m.fundId == fundId && m.active && m.pending).toList()..sort((a, b) => a.joinedAt.compareTo(b.joinedAt));

  Role? myRole(String fundId) => myMembership(fundId)?.role;
  bool isOwner(String fundId) => myRole(fundId) == Role.owner;

  bool canManage(String fundId) {
    final r = myRole(fundId);
    return r == Role.owner || r == Role.treasurer;
  }

  bool canApprove(String fundId) {
    final r = myRole(fundId);
    return r == Role.owner || r == Role.approver;
  }

  bool canSeeLedger(String fundId) =>
      canManage(fundId) || canApprove(fundId) || (fundById(fundId)?.transparent ?? false);

  bool isPersonal(String fundId) => membersOf(fundId).length <= 1;

  List<Fund> get myFunds {
    final list = funds.where((f) => !f.archived && myMembership(f.id) != null).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  List<Membership> membersOf(String fundId, {bool activeOnly = true}) {
    final list = memberships.where((m) => m.fundId == fundId && !m.pending && (!activeOnly || m.active)).toList();
    list.sort((a, b) {
      final r = a.role.index.compareTo(b.role.index);
      return r != 0 ? r : a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return list;
  }

  List<BillingPlan> plansOf(String fundId, {bool activeOnly = false}) =>
      plans.where((p) => p.fundId == fundId && (!activeOnly || p.active)).toList();

  // ============================================================ money

  int balance(String fundId) => txns.where((t) => t.fundId == fundId).fold(0, (s, t) => s + t.signed);

  int pendingIn(String fundId) => payments
      .where((p) => p.fundId == fundId && p.status == PayStatus.pending)
      .fold(0, (s, p) => s + p.amount);

  int get managedTotal =>
      myFunds.where((f) => canManage(f.id)).fold(0, (s, f) => s + balance(f.id));

  List<Txn> txnsOf(String fundId) {
    final list = txns.where((t) => t.fundId == fundId).toList();
    list.sort((a, b) {
      final d = b.date.compareTo(a.date);
      return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  List<Payment> pendingPayments(String fundId) {
    final list = payments.where((p) => p.fundId == fundId && p.status == PayStatus.pending).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  List<Payment> paymentsOfMember(String membershipId) {
    final list = payments.where((p) => p.membershipId == membershipId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  // ============================================================ bills

  BillStatus statusOf(Bill b) {
    if (b.status != BillStatus.unpaid) return b.status;
    final grace = fundById(b.fundId)?.graceDays ?? 0;
    final limit = dateOnly(b.due).add(Duration(days: grace));
    return dateOnly(DateTime.now()).isAfter(limit) ? BillStatus.overdue : BillStatus.unpaid;
  }

  bool isOpen(Bill b) {
    final s = statusOf(b);
    return s == BillStatus.unpaid || s == BillStatus.overdue;
  }

  List<Bill> billsOfMember(String membershipId) {
    final list = bills.where((b) => b.membershipId == membershipId).toList();
    list.sort((a, b) => a.due.compareTo(b.due));
    return list;
  }

  List<Bill> openBillsOfMember(String membershipId) => billsOfMember(membershipId).where(isOpen).toList();

  List<Bill> myBills() {
    final mine = myFunds.map((f) => myMembership(f.id)!.id).toSet();
    final list = bills.where((b) => mine.contains(b.membershipId)).toList();
    list.sort((a, b) => a.due.compareTo(b.due));
    return list;
  }

  List<Bill> myOpenBills() => myBills().where(isOpen).toList();

  int arrearsOf(String membershipId) => billsOfMember(membershipId)
      .where((b) => statusOf(b) == BillStatus.overdue)
      .fold(0, (s, b) => s + b.amount);

  DateTime _dueFor(BillingPlan p, int i) => switch (p.freq) {
        Freq.weekly => _weekSlot(p.start, i),
        Freq.biweekly => DateTime(p.start.year, p.start.month, p.start.day + 14 * i),
        Freq.monthly => DateTime(p.start.year, p.start.month + i, p.start.day),
        Freq.once => dateOnly(p.start),
      };

  /// Iuran mingguan = 4 minggu per bulan kalender:
  /// Minggu 1 = tgl 1–7, Minggu 2 = 8–14, Minggu 3 = 15–21, Minggu 4 = 22–akhir bulan.
  /// Tagihan ke-0 jatuh di minggu yang memuat tanggal mulai iuran.
  DateTime _weekSlot(DateTime start, int i) {
    final first = min((start.day - 1) ~/ 7, 3);
    final total = first + i;
    final monthShift = (total / 4).floor(); // aman untuk indeks negatif (minggu sebelum tanggal mulai)
    return DateTime(start.year, start.month + monthShift, (total - monthShift * 4) * 7 + 1);
  }

  int _slotNo(DateTime d) => (d.year * 12 + d.month - 1) * 4 + min((d.day - 1) ~/ 7, 3);

  /// Indeks tagihan pertama. Negatif kalau iuran dihitung sejak sebelum tanggal mulai.
  int _firstIndex(BillingPlan p) {
    final cf = p.countFrom;
    if (cf == null || p.freq == Freq.once || !dateOnly(cf).isBefore(dateOnly(p.start))) return 0;
    return switch (p.freq) {
      Freq.weekly => _slotNo(cf) - _slotNo(p.start),
      Freq.biweekly => -((dateOnly(p.start).difference(dateOnly(cf)).inDays + 13) ~/ 14),
      Freq.monthly => -((p.start.year - cf.year) * 12 + p.start.month - cf.month),
      Freq.once => 0,
    };
  }

  /// Hari terakhir periode tagihan ke-i.
  DateTime _periodEnd(BillingPlan p, int i) =>
      p.freq == Freq.once ? dateOnly(p.start) : _dueFor(p, i + 1).subtract(const Duration(days: 1));

  bool _coveredBySaldoAwal(BillingPlan p, int i) =>
      p.coveredUntil != null && !_periodEnd(p, i).isAfter(dateOnly(p.coveredUntil!));

  String _weekLabel(DateTime d) {
    final w = min((d.day - 1) ~/ 7 + 1, 4);
    final a = DateTime(d.year, d.month, (w - 1) * 7 + 1);
    final b = w < 4 ? DateTime(d.year, d.month, a.day + 6) : DateTime(d.year, d.month + 1, 0);
    return 'Minggu $w ${monthName(d.month)} (${dayRange(a, b)})';
  }

  String _periodLabel(BillingPlan p, int i, DateTime due) => switch (p.freq) {
        Freq.weekly => _weekLabel(due),
        Freq.biweekly => 'Periode ${i + 1} (${dayRange(due, due.add(const Duration(days: 13)))})',
        Freq.monthly => '${monthName(due.month)} ${due.year}',
        Freq.once => p.name,
      };

  /// Tagihan dibuat untuk setiap anggota aktif sampai 7 hari ke depan.
  void _generateBills() {
    // label lama "Minggu 1" → "Minggu 1 (17–23 Des)" supaya jelas
    final planMap = {for (final p in plans) p.id: p};
    for (final b in bills) {
      final p = planMap[b.planId];
      if (p == null || (p.freq != Freq.weekly && p.freq != Freq.biweekly)) continue;
      if (!b.period.startsWith('Minggu ') && !b.period.startsWith('Periode ')) continue;
      final slot = _dueFor(p, b.periodIndex);
      final label = _periodLabel(p, b.periodIndex, slot);
      if (b.period != label) b.period = label;
      // tagihan mingguan yang belum lunas ikut jatuh tempo di awal minggunya
      if (p.freq == Freq.weekly && b.status != BillStatus.paid && b.status != BillStatus.waived && b.due != slot) b.due = slot;
    }
    final horizon = dateOnly(DateTime.now()).add(const Duration(days: 7));
    // sisa "bayar di muka" yang batal/ditolak: tagihan masa depan tanpa pembayaran dirapikan lagi
    bills.removeWhere((b) =>
        b.status == BillStatus.unpaid && b.paymentId == null && b.due.isAfter(horizon) && (planMap[b.planId]?.freq ?? Freq.once) != Freq.once);
    final existing = <String>{for (final b in bills) '${b.planId}|${b.membershipId}|${b.periodIndex}'};
    for (final p in plans) {
      if (!p.active) continue;
      final fund = fundById(p.fundId);
      if (fund == null || fund.archived) continue;
      final members = memberships.where((m) => m.fundId == p.fundId && m.active && !m.pending).toList();
      final first = _firstIndex(p);
      final count = p.freq == Freq.once ? 1 : 520;
      for (var i = first; i < first + count; i++) {
        final due = _dueFor(p, i);
        if (p.freq != Freq.once && due.isAfter(horizon)) break;
        if (p.end != null && due.isAfter(p.end!)) break;
        final covered = _coveredBySaldoAwal(p, i);
        for (final m in members) {
          // anggota baru tetap kena tagihan minggu saat dia bergabung (bukan mulai minggu depannya);
          // minggu-minggu sebelum tanggal mulai (rekap dari awal kas) berlaku untuk semua anggota
          if (p.freq != Freq.once && i >= 0 && !_periodEnd(p, i).isAfter(dateOnly(m.joinedAt).subtract(const Duration(days: 1)))) continue;
          final key = '${p.id}|${m.id}|$i';
          if (existing.contains(key)) continue;
          existing.add(key);
          bills.add(Bill(
            id: 'b_${p.id}_${m.id}_$i',
            planId: p.id,
            fundId: p.fundId,
            membershipId: m.id,
            periodIndex: i,
            period: _periodLabel(p, i, due),
            amount: p.amount,
            due: due,
            status: covered ? BillStatus.paid : BillStatus.unpaid,
            paymentId: covered ? kSaldoAwal : null,
          ));
        }
      }
    }
  }

  void _autoReminders() {
    final today = dateOnly(DateTime.now());
    for (final b in bills) {
      final m = membershipById(b.membershipId);
      if (m == null || m.userId == null || !m.active) continue;
      if (cloud && m.userId != currentUserId) continue;
      final fund = fundById(b.fundId);
      if (fund == null || fund.archived) continue;
      final s = statusOf(b);
      if (s == BillStatus.unpaid && !b.remindedDue) {
        final days = dateOnly(b.due).difference(today).inDays;
        if (days <= 1) {
          b.remindedDue = true;
          _notify([m.userId!], fund.id, 'Iuran segera jatuh tempo',
              '${fund.name} · ${b.period} ${rp(b.amount)} jatuh tempo ${relativeDay(b.due).toLowerCase()}.');
        }
      }
      if (s == BillStatus.overdue && !b.remindedLate) {
        b.remindedLate = true;
        b.remindedDue = true;
        _notify([m.userId!], fund.id, 'Iuran terlambat',
            '${fund.name} · ${b.period} ${rp(b.amount)} sudah lewat jatuh tempo.');
      }
    }
  }

  // ============================================================ audit & notif

  void _log(String? fundId, String userId, String action, String detail, {DateTime? at}) {
    logs.add(AuditLog(id: newId(), fundId: fundId, userId: userId, action: action, detail: detail, at: at ?? DateTime.now()));
  }

  void _notify(Iterable<String> userIds, String? fundId, String title, String body, {DateTime? at, bool read = false}) {
    for (final u in userIds.toSet()) {
      notifs.add(AppNotif(id: newId(), userId: u, fundId: fundId, title: title, body: body, at: at ?? DateTime.now(), read: read));
    }
  }

  Iterable<String> _managerUserIds(String fundId, {String? except}) => membersOf(fundId)
      .where((m) => (m.role == Role.owner || m.role == Role.treasurer) && m.userId != null && m.userId != except)
      .map((m) => m.userId!);

  List<AppNotif> get myNotifs {
    final list = notifs.where((n) => n.userId == currentUserId).toList();
    list.sort((a, b) => b.at.compareTo(a.at));
    return list;
  }

  int get unreadCount => notifs.where((n) => n.userId == currentUserId && !n.read).length;

  /// Hapus notifikasi milik sendiri (di HP ini dan di server).
  void deleteNotifs(Iterable<String> ids) {
    final mine = notifs.where((n) => n.userId == currentUserId && ids.contains(n.id)).map((n) => n.id).toList();
    if (mine.isEmpty) return;
    notifs.removeWhere((n) => mine.contains(n.id));
    for (final id in mine) {
      _notifBase.remove(id);
    }
    if (cloud) {
      Cloud.instance.deleteNotifs(mine).catchError((_) {});
    }
    _commit();
  }

  void markRead(String notifId) {
    final n = notifs.where((x) => x.id == notifId && x.userId == currentUserId).firstOrNull;
    if (n == null || n.read) return;
    n.read = true;
    _commit();
  }

  void markAllRead() {
    var changed = false;
    for (final n in notifs) {
      if (n.userId == currentUserId && !n.read) {
        n.read = true;
        changed = true;
      }
    }
    if (changed) _commit();
  }

  List<AuditLog> visibleLogs({String? fundId}) {
    final ids = myFunds.map((f) => f.id).toSet();
    final list = logs.where((l) => l.fundId != null && ids.contains(l.fundId) && (fundId == null || l.fundId == fundId)).toList();
    list.sort((a, b) => b.at.compareTo(a.at));
    return list;
  }

  // ============================================================ auth

  OpResult login(String email, String password) {
    final u = users.where((u) => u.email.toLowerCase() == email.trim().toLowerCase()).firstOrNull;
    if (u == null || u.password != password) return const OpResult.fail('Email atau kata sandi salah.');
    currentUserId = u.id;
    _prefs?.setString(_sessionKey, u.id);
    _rememberAccount(u.email, u.name);
    _commit();
    return OpResult.done('Selamat datang, ${u.name}!');
  }

  OpResult register({required String name, required String email, String phone = '', required String password}) {
    if (name.trim().length < 2) return const OpResult.fail('Nama terlalu pendek.');
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) return const OpResult.fail('Format email tidak valid.');
    if (password.length < 6) return const OpResult.fail('Kata sandi minimal 6 karakter.');
    if (users.any((u) => u.email.toLowerCase() == email.trim().toLowerCase())) {
      return const OpResult.fail('Email sudah terdaftar.');
    }
    final u = AppUser(id: newId(), name: name.trim(), email: email.trim(), phone: phone.trim(), password: password);
    users.add(u);
    _notify([u.id], null, 'Selamat datang di KASIN', 'Buat kas pertamamu atau gabung dengan kode undangan dari bendahara.');
    return login(u.email, password);
  }

  /// Masuk dengan akun Google. Kalau email belum terdaftar, akun KASIN baru
  /// dibuat otomatis (tanpa kata sandi yang bisa ditebak).
  OpResult loginWithGoogle({required String email, required String name}) {
    final mail = email.trim();
    if (mail.isEmpty) return const OpResult.fail('Akun Google tidak memberikan email.');
    var u = users.where((u) => u.email.toLowerCase() == mail.toLowerCase()).firstOrNull;
    if (u == null) {
      const chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
      final secret = List.generate(32, (_) => chars[_rng.nextInt(chars.length)]).join();
      u = AppUser(id: newId(), name: name.trim().isEmpty ? mail.split('@').first : name.trim(), email: mail, phone: '', password: secret);
      users.add(u);
      _notify([u.id], null, 'Selamat datang di KASIN', 'Akunmu dibuat dari Google. Buat kas pertamamu atau gabung dengan kode undangan.');
    }
    currentUserId = u.id;
    _prefs?.setString(_sessionKey, u.id);
    _rememberAccount(u.email, u.name);
    _commit();
    return OpResult.done('Selamat datang, ${u.name}!');
  }

  /// Akun yang pernah masuk di perangkat ini (paling baru di depan): (nama, email).
  List<(String, String)> get recentAccounts {
    final raw = _prefs?.getStringList(_recentKey) ?? const <String>[];
    return [
      for (final e in raw)
        if (e.contains('\t')) (e.split('\t')[1], e.split('\t')[0]) else (_nameOf(e), e),
    ];
  }

  String _nameOf(String email) => users.where((u) => u.email.toLowerCase() == email.toLowerCase()).firstOrNull?.name ?? email.split('@').first;

  void _rememberAccount(String email, String name) {
    final list = List<String>.of(_prefs?.getStringList(_recentKey) ?? const <String>[])
      ..removeWhere((e) => e.split('\t')[0].toLowerCase() == email.toLowerCase())
      ..insert(0, '$email\t$name');
    _prefs?.setStringList(_recentKey, list.take(5).toList());
  }

  void forgetRecent(String email) {
    final list = List<String>.of(_prefs?.getStringList(_recentKey) ?? const <String>[])
      ..removeWhere((e) => e.split('\t')[0].toLowerCase() == email.toLowerCase());
    _prefs?.setStringList(_recentKey, list);
    notifyListeners();
  }

  void logout() {
    GoogleAuth.instance.signOut();
    if (cloud) {
      Cloud.instance.signOut();
      // data dibersihkan setelah layar login tampil, supaya layar lama tidak membaca data kosong
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (currentUserId != null) return;
        _clear();
        _base.clear();
        _ver.clear();
        _notifBase.clear();
      });
    }
    currentUserId = null;
    _prefs?.remove(_sessionKey);
    notifyListeners();
  }

  OpResult updateProfile({required String name, required String phone}) {
    final u = currentUser;
    if (u == null) return const OpResult.fail('Belum masuk.');
    if (name.trim().length < 2) return const OpResult.fail('Nama terlalu pendek.');
    u.name = name.trim();
    u.phone = phone.trim();
    if (cloud) Cloud.instance.upsertProfile(name: u.name, email: u.email, phone: u.phone);
    for (final m in memberships.where((m) => m.userId == u.id)) {
      m.displayName = u.name;
    }
    _commit();
    return const OpResult.done('Profil disimpan.');
  }

  // ============================================================ funds & members

  String _inviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String code;
    do {
      code = List.generate(6, (_) => chars[_rng.nextInt(chars.length)]).join();
    } while (funds.any((f) => f.inviteCode == code));
    return code;
  }

  Fund _createFundRaw({
    required String ownerUserId,
    required String name,
    required String template,
    required FundMode mode,
    required int color,
    String description = '',
    int approvalThreshold = 100000,
    Quorum quorum = Quorum.single,
    bool transparent = true,
    int graceDays = 2,
    int? targetAmount,
    DateTime? targetDate,
    String paymentInfo = '',
    String typeLabel = '',
    int iconIndex = -1,
    List<PayAccount> accounts = const [],
    required List<String> categories,
    String? planName,
    int planAmount = 0,
    Freq planFreq = Freq.weekly,
    DateTime? planStart,
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    final f = Fund(
      id: newId(),
      name: name.trim(),
      template: template,
      mode: mode,
      color: color,
      description: description.trim(),
      inviteCode: _inviteCode(),
      approvalThreshold: approvalThreshold,
      quorum: quorum,
      transparent: transparent,
      graceDays: graceDays,
      targetAmount: targetAmount,
      targetDate: targetDate,
      paymentInfo: paymentInfo.trim(),
      typeLabel: typeLabel.trim(),
      iconIndex: iconIndex,
      accounts: List.of(accounts),
      categories: List.of(categories),
      createdAt: now,
    );
    funds.add(f);
    final owner = userById(ownerUserId)!;
    memberships.add(Membership(id: newId(), fundId: f.id, userId: owner.id, displayName: owner.name, role: Role.owner, joinedAt: now));
    if (mode != FundMode.bebas && planAmount > 0) {
      plans.add(BillingPlan(
        id: newId(),
        fundId: f.id,
        name: planName ?? 'Iuran',
        amount: planAmount,
        freq: mode == FundMode.patungan ? Freq.once : planFreq,
        start: dateOnly(planStart ?? now),
      ));
    }
    _log(f.id, ownerUserId, 'Membuat kas', '${f.name} · ${mode.label}', at: now);
    return f;
  }

  Fund createFund({
    required String name,
    required String template,
    required FundMode mode,
    required int color,
    String description = '',
    int approvalThreshold = 100000,
    Quorum quorum = Quorum.single,
    bool transparent = true,
    int graceDays = 2,
    int? targetAmount,
    DateTime? targetDate,
    String paymentInfo = '',
    String typeLabel = '',
    int iconIndex = -1,
    List<PayAccount> accounts = const [],
    required List<String> categories,
    String? planName,
    int planAmount = 0,
    Freq planFreq = Freq.weekly,
    DateTime? planStart,
    int openingBalance = 0,
    DateTime? openingDate,
    String openingNote = '',
  }) {
    final f = _createFundRaw(
      ownerUserId: currentUserId!,
      name: name,
      template: template,
      mode: mode,
      color: color,
      description: description,
      approvalThreshold: approvalThreshold,
      quorum: quorum,
      transparent: transparent,
      graceDays: graceDays,
      targetAmount: targetAmount,
      targetDate: targetDate,
      paymentInfo: paymentInfo,
      typeLabel: typeLabel,
      iconIndex: iconIndex,
      accounts: accounts,
      categories: categories,
      planName: planName,
      planAmount: planAmount,
      planFreq: planFreq,
      planStart: planStart,
    );
    if (openingBalance > 0) {
      final when = openingDate ?? DateTime.now();
      txns.add(Txn(
        id: newId(),
        fundId: f.id,
        dir: TxnDir.masuk,
        amount: openingBalance,
        source: 'saldo_awal',
        category: 'Saldo awal',
        date: when,
        note: openingNote.trim().isEmpty ? 'Uang kas yang sudah terkumpul sebelum memakai KASIN' : openingNote.trim(),
        createdBy: currentUserId!,
        createdAt: DateTime.now(),
      ));
      _log(f.id, currentUserId!, 'Mencatat saldo awal', '${rp(openingBalance)} · terkumpul sejak ${fmtDate(when)}');
      // otomatis: rekap dihitung sejak tanggal saldo awal, dan minggu-minggu sebelum
      // tagihan pertama dianggap sudah lunas lewat saldo awal
      final plan = plans.where((x) => x.fundId == f.id && x.freq != Freq.once).firstOrNull;
      if (plan != null && dateOnly(when).isBefore(dateOnly(plan.start))) {
        plan.countFrom = dateOnly(when);
        plan.coveredUntil = dateOnly(_dueFor(plan, 0)).subtract(const Duration(days: 1));
      }
    }
    _commit();
    return f;
  }

  void saveFundSettings(Fund f, String summary) {
    _log(f.id, currentUserId!, 'Mengubah pengaturan kas', summary);
    _commit();
  }

  OpResult archiveFund(String fundId) {
    if (!isOwner(fundId)) return const OpResult.fail('Hanya pemilik yang bisa mengarsipkan kas.');
    final f = fundById(fundId)!;
    f.archived = true;
    _log(fundId, currentUserId!, 'Mengarsipkan kas', 'Saldo akhir ${rp(balance(fundId))}');
    _commit();
    return const OpResult.done('Kas diarsipkan.');
  }

  /// Buang semua data satu kas dari memori (dipakai setelah kas dihapus).
  void _dropFundLocal(String fid) {
    funds.removeWhere((f) => f.id == fid);
    memberships.removeWhere((m) => m.fundId == fid);
    plans.removeWhere((p) => p.fundId == fid);
    bills.removeWhere((b) => b.fundId == fid);
    payments.removeWhere((p) => p.fundId == fid);
    txns.removeWhere((t) => t.fundId == fid);
    requests.removeWhere((r) => r.fundId == fid);
    logs.removeWhere((l) => l.fundId == fid);
    notifs.removeWhere((n) => n.fundId == fid);
    _base.remove(fid);
    _ver.remove(fid);
  }

  /// Hapus kas PERMANEN: semua anggota, tagihan, transaksi, dan riwayatnya hilang
  /// dari semua perangkat. Hanya pemilik. Tidak bisa dibatalkan.
  Future<OpResult> deleteFund(String fundId) async {
    final f = fundById(fundId);
    if (f == null) return const OpResult.fail('Kas tidak ditemukan.');
    if (!isOwner(fundId)) return const OpResult.fail('Hanya pemilik yang bisa menghapus kas.');
    final name = f.name;
    if (cloud) {
      try {
        await _sync;
        await Cloud.instance.deleteFund(fundId, f.inviteCode);
      } catch (e) {
        final denied = e.toString().contains('permission');
        return OpResult.fail(denied
            ? 'Server menolak penghapusan. Perbarui Rules Firestore dulu (salin isi firebase/firestore.rules ke Firebase console lalu Publish), atau hanya pembuat kas yang bisa menghapus.'
            : 'Gagal menghapus kas, periksa internet lalu coba lagi. ($e)');
      }
    }
    _dropFundLocal(fundId);
    _refresh();
    notifyListeners();
    await _save();
    return OpResult.done('Kas "$name" sudah dihapus.');
  }

  /// Membuat kode undangan baru. Kode lama langsung tidak berlaku lagi.
  OpResult regenerateInviteCode(String fundId) {
    final f = fundById(fundId);
    if (f == null) return const OpResult.fail('Kas tidak ditemukan.');
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa membuat kode baru.');
    final old = f.inviteCode;
    f.inviteCode = _inviteCode();
    _log(fundId, currentUserId!, 'Membuat kode undangan baru', '$old → ${f.inviteCode}');
    _commit();
    return OpResult.done('Kode baru: ${f.inviteCode}');
  }

  OpResult joinByCode(String code) {
    final f = funds.where((f) => f.inviteCode.toUpperCase() == code.trim().toUpperCase() && !f.archived).firstOrNull;
    if (f == null) return const OpResult.fail('Kode kas tidak ditemukan.');
    if (myMembership(f.id) != null) return OpResult.fail('Kamu sudah menjadi anggota ${f.name}.');
    final u = currentUser!;
    final old = memberships.where((m) => m.fundId == f.id && m.userId == u.id).firstOrNull;
    if (old != null && old.active && old.pending) {
      return OpResult.done('Permintaanmu ke ${f.name} masih menunggu persetujuan pemilik kas.');
    }
    if (old != null) {
      old.active = true;
      old.pending = true;
      old.joinedAt = DateTime.now();
    } else {
      memberships.add(Membership(id: newId(), fundId: f.id, userId: u.id, displayName: u.name, role: Role.member, pending: true, joinedAt: DateTime.now()));
    }
    _log(f.id, u.id, 'Meminta bergabung', u.name);
    _notify(_ownerUserIds(f.id), f.id, 'Permintaan bergabung', '${u.name} ingin bergabung ke ${f.name}. Ketuk untuk menerima atau menolak.');
    _commit();
    return OpResult.done('Permintaan terkirim ke pemilik ${f.name}. Kamu bisa membuka kasnya setelah disetujui.');
  }

  Iterable<String> _ownerUserIds(String fundId) =>
      membersOf(fundId).where((m) => m.role == Role.owner && m.userId != null).map((m) => m.userId!);

  /// Pemilik menerima / menolak anggota yang minta bergabung lewat kode.
  OpResult decideJoin(String membershipId, bool accept) {
    final m = membershipById(membershipId);
    if (m == null || !m.pending || !m.active) return const OpResult.fail('Permintaan ini sudah diproses.');
    if (!isOwner(m.fundId)) return const OpResult.fail('Hanya pemilik kas yang bisa menyetujui anggota baru.');
    final f = fundById(m.fundId)!;
    m.pending = false;
    if (accept) {
      m.joinedAt = DateTime.now();
      _log(f.id, currentUserId!, 'Menerima anggota baru', m.displayName);
      if (m.userId != null) _notify([m.userId!], f.id, 'Permintaan bergabung diterima', 'Kamu sekarang anggota ${f.name}. Selamat datang! 🎉');
      _notify(_managerUserIds(f.id, except: currentUserId), f.id, 'Anggota baru', '${m.displayName} bergabung ke ${f.name}.');
    } else {
      m.active = false;
      _log(f.id, currentUserId!, 'Menolak permintaan bergabung', m.displayName);
      if (m.userId != null) _notify([m.userId!], f.id, 'Permintaan bergabung ditolak', 'Pemilik ${f.name} belum menerima permintaanmu.');
    }
    _commit();
    if (!accept) _revokeAccess(f.id, m.userId);
    return OpResult.done(accept ? '${m.displayName} diterima sebagai anggota.' : 'Permintaan ${m.displayName} ditolak.');
  }

  OpResult addGuest(String fundId, String name) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa menambah anggota.');
    if (name.trim().length < 2) return const OpResult.fail('Nama terlalu pendek.');
    memberships.add(Membership(id: newId(), fundId: fundId, displayName: name.trim(), role: Role.member, joinedAt: DateTime.now()));
    _log(fundId, currentUserId!, 'Menambah anggota tanpa akun', name.trim());
    _commit();
    return OpResult.done('${name.trim()} ditambahkan.');
  }

  OpResult setRole(String membershipId, Role role) {
    final m = membershipById(membershipId)!;
    if (!isOwner(m.fundId)) return const OpResult.fail('Hanya pemilik yang bisa mengubah peran.');
    if (m.role == Role.owner) return const OpResult.fail('Peran pemilik tidak bisa diubah langsung. Serahkan kepemilikan ke anggota lain.');
    if (m.isGuest && role != Role.member) return const OpResult.fail('Anggota tanpa akun hanya bisa menjadi anggota biasa.');
    final before = m.role;
    if (role == Role.owner) {
      final me = myMembership(m.fundId)!;
      me.role = Role.treasurer;
      m.role = Role.owner;
      _log(m.fundId, currentUserId!, 'Menyerahkan kepemilikan', '${me.displayName} → ${m.displayName}');
      if (m.userId != null) _notify([m.userId!], m.fundId, 'Kamu sekarang pemilik kas', 'Kepemilikan ${fundById(m.fundId)!.name} diserahkan kepadamu.');
    } else {
      m.role = role;
      _log(m.fundId, currentUserId!, 'Mengubah peran', '${m.displayName}: ${before.label} → ${role.label}');
      if (m.userId != null) _notify([m.userId!], m.fundId, 'Peranmu berubah', 'Di ${fundById(m.fundId)!.name} kamu sekarang ${role.label}.');
    }
    _commit();
    return const OpResult.done('Peran diperbarui.');
  }

  OpResult removeMember(String membershipId) {
    final m = membershipById(membershipId)!;
    if (!canManage(m.fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mengeluarkan anggota.');
    if (m.role == Role.owner) return const OpResult.fail('Pemilik tidak bisa dikeluarkan.');
    m.active = false;
    // tagihan yang belum jatuh tempo tidak perlu ditagih lagi
    final today = dateOnly(DateTime.now());
    bills.removeWhere((b) => b.membershipId == m.id && b.status == BillStatus.unpaid && b.paymentId == null && b.due.isAfter(today));
    _log(m.fundId, currentUserId!, 'Mengeluarkan anggota', '${m.displayName} · tunggakan ${rp(arrearsOf(m.id))} tetap tercatat');
    if (m.userId != null) _notify([m.userId!], m.fundId, 'Kamu dikeluarkan dari kas', 'Kamu tidak lagi menjadi anggota ${fundById(m.fundId)?.name ?? 'kas'}.');
    _commit();
    _revokeAccess(m.fundId, m.userId);
    return OpResult.done('${m.displayName} dikeluarkan. Riwayat pembayarannya tetap tersimpan.');
  }

  /// Setelah data tersimpan, cabut akses akun ini ke dokumen kas di server.
  void _revokeAccess(String fundId, String? userId) {
    if (!cloud || userId == null) return;
    _sync = _sync.then((_) => Cloud.instance.removeMemberUid(fundId, userId)).catchError((Object _) {});
  }

  /// Bisa dihapus permanen kalau belum pernah ada uang masuk darinya.
  bool canDeleteMember(String membershipId) =>
      !payments.any((p) => p.membershipId == membershipId && p.status != PayStatus.rejected) &&
      !requests.any((r) => r.requesterId == membershipId);

  /// Hapus anggota PERMANEN (misal salah tambah / akun percobaan): anggota dan semua tagihannya hilang.
  OpResult deleteMember(String membershipId) {
    final m = membershipById(membershipId);
    if (m == null) return const OpResult.fail('Anggota tidak ditemukan.');
    if (!canManage(m.fundId)) return const OpResult.fail('Hanya pemilik atau bendahara yang bisa menghapus anggota.');
    if (m.role == Role.owner) return const OpResult.fail('Pemilik tidak bisa dihapus.');
    if (!canDeleteMember(membershipId)) {
      return const OpResult.fail('Anggota ini sudah punya pembayaran, jadi tidak bisa dihapus permanen. Pakai "Keluarkan dari kas" supaya riwayat uangnya tetap aman.');
    }
    final fund = fundById(m.fundId);
    bills.removeWhere((b) => b.membershipId == m.id);
    payments.removeWhere((p) => p.membershipId == m.id);
    memberships.removeWhere((x) => x.id == m.id);
    _log(m.fundId, currentUserId!, 'Menghapus anggota', m.displayName);
    if (m.userId != null) _notify([m.userId!], m.fundId, 'Kamu dihapus dari kas', 'Kamu tidak lagi menjadi anggota ${fund?.name ?? 'kas'}.');
    _commit();
    _revokeAccess(m.fundId, m.userId);
    return OpResult.done('${m.displayName} dihapus dari kas.');
  }

  OpResult leaveFund(String fundId) {
    final m = myMembership(fundId);
    if (m == null) return const OpResult.fail('Kamu bukan anggota kas ini.');
    if (m.role == Role.owner) return const OpResult.fail('Pemilik harus menyerahkan kepemilikan sebelum keluar.');
    m.active = false;
    _log(fundId, currentUserId!, 'Keluar dari kas', m.displayName);
    _commit();
    _revokeAccess(fundId, m.userId);
    return const OpResult.done('Kamu keluar dari kas.');
  }

  OpResult addPlan({required String fundId, required String name, required int amount, required Freq freq, required DateTime start}) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa menambah pos tagihan.');
    if (name.trim().isEmpty) return const OpResult.fail('Nama pos tagihan wajib diisi.');
    if (amount <= 0) return const OpResult.fail('Nominal harus lebih dari 0.');
    plans.add(BillingPlan(id: newId(), fundId: fundId, name: name.trim(), amount: amount, freq: freq, start: dateOnly(start)));
    _log(fundId, currentUserId!, 'Menambah pos tagihan', '${name.trim()} · ${rp(amount)} ${freq.label.toLowerCase()}');
    _commit();
    return const OpResult.done('Pos tagihan ditambahkan.');
  }

  void setPlanActive(String planId, bool active) {
    final p = planById(planId)!;
    p.active = active;
    _log(p.fundId, currentUserId!, active ? 'Mengaktifkan pos tagihan' : 'Menghentikan pos tagihan', p.name);
    _commit();
  }

  // ============================================================ payments

  void _approvePayment(Payment p, String by, {DateTime? at}) {
    final when = at ?? DateTime.now();
    p.status = PayStatus.approved;
    p.verifiedBy = by;
    final labels = <String>[];
    for (final id in p.billIds) {
      final b = billById(id);
      if (b == null) continue;
      b.status = BillStatus.paid;
      b.paymentId = p.id;
      b.paidAt = p.createdAt;
      labels.add(b.period);
    }
    final name = memberName(p.membershipId);
    txns.add(Txn(
      id: newId(),
      fundId: p.fundId,
      dir: TxnDir.masuk,
      amount: p.amount,
      source: 'payment',
      sourceId: p.id,
      category: 'Iuran',
      date: when,
      note: labels.isEmpty ? 'Setoran $name' : 'Iuran $name · ${labels.join(', ')}',
      proofPath: p.proofPath,
      createdBy: by,
      createdAt: when,
    ));
  }

  OpResult submitPayment({
    required String fundId,
    required List<String> billIds,
    int extraAmount = 0,
    int advance = 0,
    required PayMethod method,
    String? proofPath,
    String note = '',
  }) {
    final m = myMembership(fundId);
    if (m == null) return const OpResult.fail('Kamu bukan anggota kas ini.');
    if (method != PayMethod.tunai && (proofPath == null || proofPath.isEmpty)) {
      return const OpResult.fail('Unggah bukti transfer atau QRIS terlebih dahulu.');
    }
    final selected = billIds.map(billById).whereType<Bill>().where((b) => b.membershipId == m.id && isOpen(b)).toList();
    if (advance > 0) selected.addAll(_createAdvanceBills(m, advance));
    final amount = selected.fold(0, (s, b) => s + b.amount) + extraAmount;
    if (amount <= 0) return const OpResult.fail('Pilih tagihan atau isi nominal setoran.');
    if (method != PayMethod.tunai && (proofPath == null || proofPath.isEmpty)) {
      return const OpResult.fail('Unggah bukti transfer atau QRIS terlebih dahulu.');
    }
    final p = Payment(
      id: newId(),
      fundId: fundId,
      membershipId: m.id,
      amount: amount,
      method: method,
      proofPath: proofPath,
      billIds: selected.map((b) => b.id).toList(),
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    payments.add(p);
    final fund = fundById(fundId)!;
    if (canManage(fundId) && method == PayMethod.tunai) {
      _approvePayment(p, currentUserId!);
      _log(fundId, currentUserId!, 'Mencatat pembayaran sendiri (tunai)', '${m.displayName} · ${rp(amount)}');
      _commit();
      return OpResult.done('Pembayaran ${rp(amount)} tercatat lunas.');
    }
    for (final b in selected) {
      b.status = BillStatus.pending;
      b.paymentId = p.id;
    }
    _log(fundId, currentUserId!, 'Mengirim pembayaran', '${m.displayName} · ${rp(amount)} · ${method.label}');
    _notify(_managerUserIds(fundId, except: currentUserId), fundId, 'Pembayaran perlu diverifikasi',
        '${m.displayName} membayar ${rp(amount)} di ${fund.name}.');
    _commit();
    return OpResult.done('Pembayaran ${rp(amount)} terkirim. Menunggu verifikasi bendahara.');
  }

  OpResult recordCash({required String fundId, required String membershipId, required List<String> billIds, int extraAmount = 0, String note = ''}) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mencatat pembayaran tunai.');
    final selected = billIds.map(billById).whereType<Bill>().where((b) => b.membershipId == membershipId && isOpen(b)).toList();
    final amount = selected.fold(0, (s, b) => s + b.amount) + extraAmount;
    if (amount <= 0) return const OpResult.fail('Tidak ada tagihan yang dipilih.');
    final p = Payment(
      id: newId(),
      fundId: fundId,
      membershipId: membershipId,
      amount: amount,
      method: PayMethod.tunai,
      billIds: selected.map((b) => b.id).toList(),
      note: note,
      createdAt: DateTime.now(),
    );
    payments.add(p);
    _approvePayment(p, currentUserId!);
    final m = membershipById(membershipId)!;
    _log(fundId, currentUserId!, 'Mencatat pembayaran tunai', '${m.displayName} · ${rp(amount)} · ${selected.map((b) => b.period).join(', ')}');
    if (m.userId != null && m.userId != currentUserId) {
      _notify([m.userId!], fundId, 'Pembayaran tercatat', 'Pembayaran tunai ${rp(amount)} sudah dicatat lunas oleh bendahara.');
    }
    _commit();
    return OpResult.done('Pembayaran ${m.displayName} ${rp(amount)} tercatat lunas.');
  }

  /// Terima banyak pembayaran sekaligus (misal semua uang tunai setelah kelas).
  OpResult verifyMany(List<String> paymentIds) {
    var n = 0;
    var total = 0;
    for (final id in paymentIds) {
      final p = paymentById(id);
      if (p == null || p.status != PayStatus.pending || !canManage(p.fundId)) continue;
      final m = membershipById(p.membershipId)!;
      final fund = fundById(p.fundId)!;
      _approvePayment(p, currentUserId!);
      _log(p.fundId, currentUserId!, 'Memverifikasi pembayaran', '${m.displayName} · ${rp(p.amount)}');
      if (m.userId != null) _notify([m.userId!], p.fundId, 'Pembayaran diterima', '${rp(p.amount)} di ${fund.name} sudah diterima. Terima kasih!');
      n++;
      total += p.amount;
    }
    if (n == 0) return const OpResult.fail('Tidak ada pembayaran yang bisa diterima.');
    _commit();
    return OpResult.done('$n pembayaran diterima · ${rp(total)}');
  }

  /// Atur rekap dari awal kas: hitung iuran sejak [countFrom], dan anggap
  /// tagihan sampai [coveredUntil] sudah lunas lewat saldo awal (tanpa menambah saldo).
  OpResult setPlanHistory(String planId, DateTime? countFrom, DateTime? coveredUntil) {
    final p = planById(planId);
    if (p == null) return const OpResult.fail('Pos tagihan tidak ditemukan.');
    if (!canManage(p.fundId)) return const OpResult.fail('Hanya pemilik atau bendahara yang bisa mengatur ini.');
    p.countFrom = countFrom == null ? null : dateOnly(countFrom);
    p.coveredUntil = coveredUntil == null ? null : dateOnly(coveredUntil);
    // anggota yang sudah ada dianggap ikut sejak awal kas, supaya minggu-minggu lama ikut ditagih/terekap
    final since = p.countFrom != null && p.countFrom!.isBefore(p.start) ? p.countFrom! : dateOnly(p.start);
    for (final m in memberships.where((m) => m.fundId == p.fundId && m.active && !m.pending)) {
      if (m.joinedAt.isAfter(since)) m.joinedAt = since;
    }
    final first = _firstIndex(p);
    var removed = 0;
    bills.removeWhere((b) {
      final drop = b.planId == planId && b.periodIndex < first && b.periodIndex < 0 &&
          (b.paymentId == null || b.paymentId == kSaldoAwal) && b.status != BillStatus.pending;
      if (drop) removed++;
      return drop;
    });
    for (final b in bills.where((b) => b.planId == planId)) {
      final covered = _coveredBySaldoAwal(p, b.periodIndex);
      if (covered && b.status == BillStatus.unpaid && b.paymentId == null) {
        b.status = BillStatus.paid;
        b.paymentId = kSaldoAwal;
      } else if (!covered && b.paymentId == kSaldoAwal) {
        b.status = BillStatus.unpaid;
        b.paymentId = null;
        b.paidAt = null;
      }
    }
    _log(p.fundId, currentUserId!, 'Mengatur rekap iuran',
        '${p.name}: mulai ${countFrom == null ? fmtDate(p.start) : fmtDate(countFrom)}${coveredUntil == null ? '' : ' · lunas saldo awal s/d ${fmtDate(coveredUntil)}'}');
    _commit();
    return OpResult.done('Rekap diperbarui${removed > 0 ? ' ($removed tagihan lama dirapikan)' : ''}.');
  }

  /// Bendahara/pemilik mencentang satu tagihan sebagai lunas tunai (anggota tidak perlu input apa pun).
  OpResult markBillCash(String billId) {
    final b = billById(billId);
    if (b == null) return const OpResult.fail('Tagihan tidak ditemukan.');
    if (!canManage(b.fundId)) return const OpResult.fail('Hanya pemilik atau bendahara yang bisa mencentang.');
    if (b.status == BillStatus.paid) return const OpResult.fail('Tagihan ini sudah lunas.');
    if (b.status == BillStatus.pending && b.paymentId != null) {
      // anggota sudah kirim bukti → cukup setujui pembayarannya
      return verifyPayment(b.paymentId!, true);
    }
    final m = membershipById(b.membershipId)!;
    final fund = fundById(b.fundId)!;
    final p = Payment(
      id: newId(),
      fundId: b.fundId,
      membershipId: b.membershipId,
      amount: b.amount,
      method: PayMethod.tunai,
      billIds: [b.id],
      note: 'Dicentang bendahara',
      createdAt: DateTime.now(),
    );
    payments.add(p);
    _approvePayment(p, currentUserId!);
    _log(b.fundId, currentUserId!, 'Mencentang iuran lunas', '${m.displayName} · ${b.period} · ${rp(b.amount)}');
    if (m.userId != null && m.userId != currentUserId) {
      _notify([m.userId!], b.fundId, 'Pembayaran tercatat',
          'Iuran ${b.period} (${rp(b.amount)}) di ${fund.name} sudah dicatat lunas oleh ${currentUser?.name ?? 'bendahara'}. Terima kasih! 🎉');
    }
    _commit();
    return OpResult.done('${m.displayName} · ${b.period} lunas ✅');
  }

  /// Centang/lepas tanda "lunas lewat saldo awal" untuk satu tagihan (tidak mengubah saldo).
  OpResult toggleBillSaldoAwal(String billId) {
    final b = billById(billId);
    if (b == null) return const OpResult.fail('Tagihan tidak ditemukan.');
    if (!canManage(b.fundId)) return const OpResult.fail('Hanya pemilik atau bendahara yang bisa mengubah.');
    if (b.paymentId == kSaldoAwal) {
      b.status = BillStatus.unpaid;
      b.paymentId = null;
      b.paidAt = null;
    } else if (b.status == BillStatus.unpaid && b.paymentId == null) {
      b.status = BillStatus.paid;
      b.paymentId = kSaldoAwal;
    } else {
      return const OpResult.fail('Tagihan ini sudah punya pembayaran. Batalkan lewat Verifikasi kalau perlu.');
    }
    _log(b.fundId, currentUserId!, 'Mengubah tanda saldo awal', '${memberName(b.membershipId)} · ${b.period}');
    _commit();
    return OpResult.done(b.paymentId == kSaldoAwal ? 'Ditandai lunas (saldo awal).' : 'Tanda saldo awal dilepas.');
  }

  /// Tanggal awal rekap (untuk tampilan).
  DateTime recapStart(BillingPlan p) => _dueFor(p, _firstIndex(p));

  /// Semua periode dari awal rekap sampai [until] (termasuk minggu yang belum ada tagihannya),
  /// supaya tabel rekap ikut bertambah seiring waktu.
  List<Period> recapPeriods(BillingPlan p, DateTime until) {
    final out = <Period>[];
    if (p.freq == Freq.once) return out;
    for (var i = _firstIndex(p); out.length < 400; i++) {
      final due = _dueFor(p, i);
      if (due.isAfter(until)) break;
      if (p.end != null && due.isAfter(p.end!)) break;
      out.add(Period(i, _periodLabel(p, i, due), due));
    }
    return out;
  }

  /// Absen bayar: bendahara mencentang banyak anggota sekaligus.
  /// [periods] berisi membershipId → jumlah tagihan tertua yang dilunasi.
  OpResult recordCashBatch(String fundId, Map<String, int> periods) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mencatat pembayaran tunai.');
    var n = 0;
    var total = 0;
    for (final e in periods.entries) {
      if (e.value <= 0) continue;
      final open = openBillsOfMember(e.key).where((b) => b.status != BillStatus.pending).toList()
        ..sort((a, b) => a.due.compareTo(b.due));
      final pick = open.take(e.value).toList();
      if (pick.isEmpty) continue;
      final amount = pick.fold(0, (s, b) => s + b.amount);
      final p = Payment(
        id: newId(),
        fundId: fundId,
        membershipId: e.key,
        amount: amount,
        method: PayMethod.tunai,
        billIds: pick.map((b) => b.id).toList(),
        note: 'Absen bayar',
        createdAt: DateTime.now(),
      );
      payments.add(p);
      _approvePayment(p, currentUserId!);
      final m = membershipById(e.key)!;
      _log(fundId, currentUserId!, 'Mencatat pembayaran tunai (absen bayar)', '${m.displayName} · ${rp(amount)} · ${pick.map((b) => b.period).join(', ')}');
      if (m.userId != null && m.userId != currentUserId) {
        _notify([m.userId!], fundId, 'Pembayaran tercatat',
            'Iuran ${pick.map((b) => b.period).join(', ')} (${rp(amount)}) sudah dicatat lunas oleh ${currentUser?.name ?? 'bendahara'}. Terima kasih! 🎉');
      }
      n++;
      total += amount;
    }
    if (n == 0) return const OpResult.fail('Belum ada anggota yang dicentang.');
    _commit();
    return OpResult.done('$n anggota tercatat lunas · ${rp(total)}');
  }

  /// Teks kuitansi digital untuk pembayaran yang sudah diterima.
  String receiptText(Payment p) {
    final fund = fundById(p.fundId)!;
    final periods = p.billIds.map(billById).whereType<Bill>().map((b) => b.period).join(', ');
    final no = 'KSN-${(p.id.length > 6 ? p.id.substring(p.id.length - 6) : p.id).toUpperCase()}';
    final by = p.verifiedBy == null ? '-' : userName(p.verifiedBy!);
    return '🧾 KUITANSI KAS\n'
        'No: $no\n'
        'Kas: ${fund.name}\n'
        'Dari: ${memberName(p.membershipId)}\n'
        'Jumlah: ${rp(p.amount)}\n'
        '${periods.isEmpty ? '' : 'Untuk: $periods\n'}'
        'Metode: ${p.method.label}\n'
        'Tanggal: ${fmtDate(p.createdAt)}\n'
        'Diterima oleh: $by\n\n'
        'Tercatat di aplikasi KASIN ✅';
  }

  /// Nama file cadangan, contoh: KASIN-Kas-Kelas-2026-12-17.csv
  String backupFileName(String fundId) {
    final f = fundById(fundId)!;
    final clean = f.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'KASIN-${clean.isEmpty ? 'kas' : clean}-${d.year}-${two(d.month)}-${two(d.day)}.csv';
  }

  /// Cadangan lengkap satu kas dalam format CSV (bisa dibuka di Excel / Google Sheets).
  /// Pemisah titik koma (;) supaya Excel berbahasa Indonesia langsung rapi per kolom.
  String backupCsv(String fundId) {
    final f = fundById(fundId)!;
    final out = StringBuffer();
    String c(Object? v) {
      final t = (v ?? '').toString().replaceAll('\r', ' ').replaceAll('\n', ' ');
      return (t.contains(';') || t.contains('"')) ? '"${t.replaceAll('"', '""')}"' : t;
    }
    void row(List<Object?> cells) => out.writeln(cells.map(c).join(';'));
    String d(DateTime? x) => x == null ? '' : '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';

    row(['CADANGAN KASIN']);
    row(['Nama kas', f.name]);
    row(['Jenis', f.typeLabel.isEmpty ? f.mode.label : f.typeLabel]);
    row(['Saldo saat ini', balance(fundId)]);
    row(['Diunduh', fmtDateTime(DateTime.now())]);
    row(['Diunduh oleh', currentUser?.name ?? '-']);
    out.writeln();

    row(['ANGGOTA']);
    row(['Nama', 'Peran', 'Telepon', 'Punya akun', 'Aktif', 'Bergabung']);
    for (final m in memberships.where((m) => m.fundId == fundId)) {
      row([m.displayName, m.role.label, m.phone, m.userId != null ? 'Ya' : 'Tidak', m.active ? 'Ya' : 'Tidak', d(m.joinedAt)]);
    }
    out.writeln();

    row(['TRANSAKSI (BUKU KAS)']);
    row(['Tanggal', 'Arah', 'Jumlah', 'Kategori', 'Sumber', 'Keterangan', 'Dicatat oleh', 'Dikoreksi']);
    final ts = txns.where((t) => t.fundId == fundId).toList()..sort((a, b) => a.date.compareTo(b.date));
    for (final t in ts) {
      row([d(t.date), t.dir == TxnDir.masuk ? 'Masuk' : 'Keluar', t.amount, t.category, t.source, t.note, userName(t.createdBy), t.corrected ? 'Ya' : '']);
    }
    out.writeln();

    row(['TAGIHAN IURAN']);
    row(['Anggota', 'Periode', 'Jumlah', 'Jatuh tempo', 'Status', 'Dibayar']);
    final bs = bills.where((b) => b.fundId == fundId).toList()
      ..sort((a, b) => a.due.compareTo(b.due) != 0 ? a.due.compareTo(b.due) : memberName(a.membershipId).compareTo(memberName(b.membershipId)));
    for (final b in bs) {
      row([memberName(b.membershipId), b.period, b.amount, d(b.due), b.status.label, d(b.paidAt)]);
    }
    out.writeln();

    row(['PEMBAYARAN']);
    row(['Tanggal', 'Anggota', 'Jumlah', 'Metode', 'Status', 'Catatan / alasan', 'Diverifikasi oleh']);
    final ps = payments.where((p) => p.fundId == fundId).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final p in ps) {
      final st = switch (p.status) { PayStatus.approved => 'Diterima', PayStatus.pending => 'Menunggu', PayStatus.rejected => 'Ditolak/dibatalkan' };
      row([d(p.createdAt), memberName(p.membershipId), p.amount, p.method.label, st, p.rejectReason ?? p.note, p.verifiedBy == null ? '' : userName(p.verifiedBy!)]);
    }
    out.writeln();

    row(['PENGAJUAN DANA']);
    row(['Tanggal', 'Pengaju', 'Jumlah', 'Kategori', 'Alasan', 'Status']);
    final rs = requests.where((r) => r.fundId == fundId).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final r in rs) {
      row([d(r.createdAt), memberName(r.requesterId), r.amount, r.category, r.reason, r.status.label]);
    }
    return out.toString();
  }

  /// Batalkan pembayaran yang sudah disetujui (misal salah setujui / uang ternyata belum masuk).
  /// Saldo dikurangi lewat transaksi koreksi, tagihannya kembali "belum bayar", dan anggota diberi tahu.
  OpResult cancelPayment(String paymentId, String reason) {
    final p = paymentById(paymentId);
    if (p == null) return const OpResult.fail('Pembayaran tidak ditemukan.');
    if (!canManage(p.fundId)) return const OpResult.fail('Hanya bendahara atau pemilik yang bisa membatalkan.');
    if (p.status != PayStatus.approved) return const OpResult.fail('Hanya pembayaran yang sudah disetujui yang bisa dibatalkan.');
    if (reason.trim().isEmpty) return const OpResult.fail('Tuliskan alasan pembatalan.');
    final t = txns.where((x) => x.source == 'payment' && x.sourceId == p.id && !x.corrected).firstOrNull;
    if (t != null && balance(p.fundId) < t.amount) {
      return OpResult.fail('Saldo kas ${rp(balance(p.fundId))} tidak cukup untuk membatalkan ${rp(t.amount)}.');
    }
    final m = membershipById(p.membershipId)!;
    final fund = fundById(p.fundId)!;
    if (t != null) {
      t.corrected = true;
      txns.add(Txn(
        id: newId(),
        fundId: p.fundId,
        dir: TxnDir.keluar,
        amount: t.amount,
        source: 'koreksi',
        sourceId: t.id,
        category: t.category,
        date: DateTime.now(),
        note: 'Pembatalan iuran ${m.displayName} (${reason.trim()})',
        createdBy: currentUserId!,
        correctionOf: t.id,
        createdAt: DateTime.now(),
      ));
    }
    final labels = <String>[];
    for (final id in p.billIds) {
      final b = billById(id);
      if (b == null) continue;
      b.status = BillStatus.unpaid;
      b.paymentId = null;
      b.paidAt = null;
      labels.add(b.period);
    }
    p.status = PayStatus.rejected;
    p.rejectReason = 'Dibatalkan: ${reason.trim()}';
    p.verifiedBy = currentUserId;
    _log(p.fundId, currentUserId!, 'Membatalkan pembayaran',
        '${m.displayName} · ${rp(p.amount)}${labels.isEmpty ? '' : ' · ${labels.join(', ')}'} · alasan: ${reason.trim()}');
    if (m.userId != null && m.userId != currentUserId) {
      _notify([m.userId!], p.fundId, 'Pembayaran dibatalkan',
          'Pembayaran ${rp(p.amount)}${labels.isEmpty ? '' : ' (${labels.join(', ')})'} di ${fund.name} dibatalkan oleh ${currentUser?.name ?? 'bendahara'}: ${reason.trim()}. Tagihannya kembali belum lunas.');
    }
    _commit();
    return OpResult.done('Pembayaran ${m.displayName} ${rp(p.amount)} dibatalkan. Tagihannya kembali belum lunas.');
  }

  /// Setujui sebagian: hanya periode yang dipilih yang diterima, sisanya kembali "belum bayar".
  OpResult verifyPartial(String paymentId, List<String> keepBillIds) {
    final p = paymentById(paymentId);
    if (p == null) return const OpResult.fail('Pembayaran tidak ditemukan.');
    if (!canManage(p.fundId)) return const OpResult.fail('Hanya bendahara atau pemilik yang bisa memverifikasi.');
    if (p.status != PayStatus.pending) return const OpResult.fail('Pembayaran ini sudah diproses.');
    final keep = p.billIds.where(keepBillIds.contains).toList();
    if (keep.isEmpty) return const OpResult.fail('Pilih minimal satu periode yang diterima.');
    if (keep.length == p.billIds.length) return verifyPayment(paymentId, true);
    final dropLabels = <String>[];
    for (final id in p.billIds.where((id) => !keep.contains(id))) {
      final b = billById(id);
      if (b != null && b.status == BillStatus.pending) {
        b.status = BillStatus.unpaid;
        b.paymentId = null;
        dropLabels.add(b.period);
      }
    }
    final amount = keep.map(billById).whereType<Bill>().fold(0, (a, b) => a + b.amount);
    p.billIds = keep;
    p.amount = amount;
    _approvePayment(p, currentUserId!);
    final m = membershipById(p.membershipId)!;
    final fund = fundById(p.fundId)!;
    _log(p.fundId, currentUserId!, 'Memverifikasi sebagian pembayaran', '${m.displayName} · ${rp(amount)} diterima · belum: ${dropLabels.join(', ')}');
    if (m.userId != null && m.userId != currentUserId) {
      _notify([m.userId!], p.fundId, 'Pembayaran diterima sebagian',
          '${rp(amount)} di ${fund.name} diterima. ${dropLabels.join(', ')} belum diterima, silakan bayar lagi.');
    }
    _commit();
    return OpResult.done('${rp(amount)} diterima. ${dropLabels.join(', ')} kembali jadi belum bayar.');
  }

  OpResult verifyPayment(String paymentId, bool approve, {String reason = ''}) {
    final p = paymentById(paymentId)!;
    if (!canManage(p.fundId)) return const OpResult.fail('Hanya bendahara atau pemilik yang bisa memverifikasi.');
    if (p.status != PayStatus.pending) return const OpResult.fail('Pembayaran ini sudah diproses.');
    final m = membershipById(p.membershipId)!;
    final fund = fundById(p.fundId)!;
    if (approve) {
      _approvePayment(p, currentUserId!);
      _log(p.fundId, currentUserId!, 'Memverifikasi pembayaran', '${m.displayName} · ${rp(p.amount)}');
      if (m.userId != null) _notify([m.userId!], p.fundId, 'Pembayaran diterima', '${rp(p.amount)} di ${fund.name} sudah diverifikasi. Terima kasih!');
    } else {
      if (reason.trim().isEmpty) return const OpResult.fail('Tuliskan alasan penolakan.');
      p.status = PayStatus.rejected;
      p.rejectReason = reason.trim();
      p.verifiedBy = currentUserId;
      for (final id in p.billIds) {
        final b = billById(id);
        if (b != null && b.status == BillStatus.pending) {
          b.status = BillStatus.unpaid;
          b.paymentId = null;
        }
      }
      _log(p.fundId, currentUserId!, 'Menolak pembayaran', '${m.displayName} · ${rp(p.amount)} · ${reason.trim()}');
      if (m.userId != null) {
        _notify([m.userId!], p.fundId, 'Pembayaran ditolak', '${rp(p.amount)} di ${fund.name} ditolak: ${reason.trim()}. Silakan kirim ulang.');
      }
    }
    _commit();
    return OpResult.done(approve ? 'Pembayaran diverifikasi.' : 'Pembayaran ditolak.');
  }

  OpResult waiveBill(String billId, String reason) {
    final b = billById(billId)!;
    if (!canManage(b.fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa membebaskan tagihan.');
    if (!isOpen(b)) return const OpResult.fail('Tagihan ini tidak bisa dibebaskan.');
    if (reason.trim().isEmpty) return const OpResult.fail('Tuliskan alasan dispensasi.');
    b.status = BillStatus.waived;
    b.waiveReason = reason.trim();
    _log(b.fundId, currentUserId!, 'Membebaskan tagihan', '${memberName(b.membershipId)} · ${b.period} · ${reason.trim()}');
    _commit();
    return const OpResult.done('Tagihan dibebaskan.');
  }

  // ============================================================ ledger

  OpResult recordIncome({required String fundId, required int amount, required String category, required DateTime date, String note = '', String? proofPath}) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mencatat pemasukan.');
    if (amount <= 0) return const OpResult.fail('Nominal harus lebih dari 0.');
    txns.add(Txn(
      id: newId(),
      fundId: fundId,
      dir: TxnDir.masuk,
      amount: amount,
      source: 'other',
      category: category,
      date: date,
      note: note.trim(),
      proofPath: proofPath,
      createdBy: currentUserId!,
      createdAt: DateTime.now(),
    ));
    _log(fundId, currentUserId!, 'Mencatat pemasukan', '${rp(amount)} · $category${note.trim().isEmpty ? '' : ' · ${note.trim()}'}');
    _commit();
    return const OpResult.done('Pemasukan tercatat.');
  }

  List<Membership> approversFor(String fundId, String requesterId) => membersOf(fundId)
      .where((m) => (m.role == Role.owner || m.role == Role.approver) && m.id != requesterId && m.userId != null)
      .toList();

  int neededApprovals(ExpenseRequest r) {
    final n = approversFor(r.fundId, r.requesterId).length;
    return fundById(r.fundId)!.quorum == Quorum.single ? 1 : (n ~/ 2) + 1;
  }

  int approvalCount(ExpenseRequest r) => r.approvals.where((a) => a.approve).length;

  bool canDecide(ExpenseRequest r) {
    final m = myMembership(r.fundId);
    return r.status == ReqStatus.pending &&
        m != null &&
        approversFor(r.fundId, r.requesterId).any((a) => a.id == m.id) &&
        !r.approvals.any((a) => a.membershipId == m.id);
  }

  List<ExpenseRequest> requestsOf(String fundId) {
    final list = requests.where((r) => r.fundId == fundId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  int get myDecisionCount => requests.where((r) => fundById(r.fundId)?.archived == false && canDecide(r)).length;

  int decisionCount(String fundId) => requests.where((r) => r.fundId == fundId && canDecide(r)).length;

  ExpenseRequest _newRequest({
    required String fundId,
    required Membership requester,
    required int amount,
    required String category,
    required String reason,
    String? proofPath,
    bool reimburse = false,
    bool advance = false,
    DateTime? at,
  }) {
    final when = at ?? DateTime.now();
    final r = ExpenseRequest(
      id: newId(),
      fundId: fundId,
      requesterId: requester.id,
      amount: amount,
      category: category,
      reason: reason.trim(),
      proofPath: proofPath,
      isReimburse: reimburse,
      isAdvance: advance,
      createdAt: when,
      deadline: when.add(const Duration(days: 3)),
    );
    requests.add(r);
    return r;
  }

  OpResult recordExpense({required String fundId, required int amount, required String category, required DateTime date, String note = '', String? proofPath}) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mencatat pengeluaran.');
    if (amount <= 0) return const OpResult.fail('Nominal harus lebih dari 0.');
    if (note.trim().isEmpty) return const OpResult.fail('Tuliskan keterangan pengeluaran.');
    final bal = balance(fundId);
    if (amount > bal) return OpResult.fail('Saldo tidak cukup. Saldo ${rp(bal)}, kurang ${rp(amount - bal)}.');
    final fund = fundById(fundId)!;
    final me = myMembership(fundId)!;
    if (!isPersonal(fundId) && amount > fund.approvalThreshold) {
      final approvers = approversFor(fundId, me.id);
      if (approvers.isEmpty) {
        return OpResult.fail('Pengeluaran di atas ${rp(fund.approvalThreshold)} butuh penyetuju. Tetapkan anggota sebagai Penyetuju terlebih dahulu.');
      }
      _newRequest(fundId: fundId, requester: me, amount: amount, category: category, reason: note, proofPath: proofPath);
      _log(fundId, currentUserId!, 'Mengajukan pengeluaran', '${rp(amount)} · $category · ${note.trim()}');
      _notify(approvers.map((a) => a.userId!), fundId, 'Pengajuan perlu persetujuan',
          '${me.displayName} mengajukan ${rp(amount)} untuk "${note.trim()}" di ${fund.name}.');
      _commit();
      return OpResult.done('Nominal di atas ${rp(fund.approvalThreshold)}, jadi diajukan ke penyetuju dulu.');
    }
    txns.add(Txn(
      id: newId(),
      fundId: fundId,
      dir: TxnDir.keluar,
      amount: amount,
      source: 'expense',
      category: category,
      date: date,
      note: note.trim(),
      proofPath: proofPath,
      createdBy: currentUserId!,
      createdAt: DateTime.now(),
    ));
    _log(fundId, currentUserId!, 'Mencatat pengeluaran', '${rp(amount)} · $category · ${note.trim()}');
    _commit();
    return const OpResult.done('Pengeluaran tercatat.');
  }

  OpResult requestReimburse({required String fundId, required int amount, required String category, required String note, String? proofPath}) {
    final me = myMembership(fundId);
    if (me == null) return const OpResult.fail('Kamu bukan anggota kas ini.');
    if (amount <= 0) return const OpResult.fail('Nominal harus lebih dari 0.');
    if (note.trim().isEmpty) return const OpResult.fail('Jelaskan untuk apa uang itu dipakai.');
    if (proofPath == null) return const OpResult.fail('Lampirkan foto nota sebagai bukti.');
    final approvers = approversFor(fundId, me.id);
    if (approvers.isEmpty) return const OpResult.fail('Kas ini belum punya penyetuju.');
    _newRequest(fundId: fundId, requester: me, amount: amount, category: category, reason: note, proofPath: proofPath, reimburse: true);
    _log(fundId, currentUserId!, 'Mengajukan reimburse', '${me.displayName} · ${rp(amount)} · ${note.trim()}');
    _notify(approvers.map((a) => a.userId!), fundId, 'Pengajuan reimburse',
        '${me.displayName} meminta penggantian ${rp(amount)} di ${fundById(fundId)!.name}.');
    _commit();
    return const OpResult.done('Pengajuan reimburse terkirim ke penyetuju.');
  }

  void _finalizeRequest(ExpenseRequest r, String by, {DateTime? at}) {
    final when = at ?? DateTime.now();
    r.status = ReqStatus.approved;
    final requester = memberName(r.requesterId);
    final t = Txn(
      id: newId(),
      fundId: r.fundId,
      dir: TxnDir.keluar,
      amount: r.amount,
      source: r.isReimburse ? 'reimburse' : (r.isAdvance ? 'advance' : 'expense'),
      sourceId: r.id,
      category: r.category,
      date: when,
      note: r.isReimburse
          ? 'Reimburse ke $requester: ${r.reason}'
          : (r.isAdvance ? 'Dana di muka ke $requester: ${r.reason}' : r.reason),
      proofPath: r.proofPath,
      createdBy: by,
      createdAt: when,
    );
    txns.add(t);
    r.txnId = t.id;
  }

  /// "Minta dana dulu": anggota minta uang sebelum belanja, nota menyusul.
  OpResult requestAdvance({required String fundId, required int amount, required String category, required String note}) {
    final me = myMembership(fundId);
    if (me == null) return const OpResult.fail('Kamu bukan anggota kas ini.');
    if (amount <= 0) return const OpResult.fail('Nominal harus lebih dari 0.');
    if (note.trim().isEmpty) return const OpResult.fail('Jelaskan dana ini mau dipakai untuk apa.');
    if (amount > balance(fundId)) return OpResult.fail('Saldo kas ${rp(balance(fundId))} tidak cukup.');
    final approvers = approversFor(fundId, me.id);
    if (approvers.isEmpty) return const OpResult.fail('Kas ini belum punya penyetuju.');
    _newRequest(fundId: fundId, requester: me, amount: amount, category: category, reason: note, advance: true);
    _log(fundId, currentUserId!, 'Meminta dana di muka', '${me.displayName} · ${rp(amount)} · ${note.trim()}');
    _notify(approvers.map((a) => a.userId!), fundId, 'Permintaan dana',
        '${me.displayName} minta dana ${rp(amount)} untuk "${note.trim()}" di ${fundById(fundId)!.name}.');
    _commit();
    return const OpResult.done('Permintaan dana terkirim ke penyetuju.');
  }

  int advanceLeft(ExpenseRequest r) => r.amount - (r.spent ?? 0);

  /// Peminta dana melaporkan belanja: nominal terpakai + foto nota.
  OpResult reportAdvance(String requestId, {required int spent, String? receiptPath}) {
    final r = requests.where((x) => x.id == requestId).firstOrNull;
    if (r == null || !r.isAdvance) return const OpResult.fail('Permintaan dana tidak ditemukan.');
    if (myMembership(r.fundId)?.id != r.requesterId) return const OpResult.fail('Hanya peminta dana yang bisa melapor.');
    if (r.status != ReqStatus.approved) return const OpResult.fail('Dana ini belum disetujui.');
    if (r.reportedAt != null) return const OpResult.fail('Belanja ini sudah dilaporkan.');
    if (receiptPath == null || receiptPath.isEmpty) return const OpResult.fail('Lampirkan foto nota belanja.');
    if (spent < 0) return const OpResult.fail('Nominal tidak valid.');
    if (spent > r.amount) {
      return OpResult.fail('Belanja melebihi dana. Laporkan ${rp(r.amount)}, lalu ajukan Reimburse untuk selisih ${rp(spent - r.amount)}.');
    }
    r.spent = spent;
    r.receiptPath = receiptPath;
    r.reportedAt = DateTime.now();
    final left = advanceLeft(r);
    if (left == 0) r.settled = true;
    final name = memberName(r.requesterId);
    _log(r.fundId, currentUserId!, 'Melaporkan belanja dana di muka',
        '$name · terpakai ${rp(spent)} dari ${rp(r.amount)}${left > 0 ? ' · sisa ${rp(left)}' : ''}');
    _notify(_managerUserIds(r.fundId, except: currentUserId), r.fundId, 'Laporan belanja',
        left > 0 ? '$name memakai ${rp(spent)} dan akan mengembalikan sisa ${rp(left)}.' : '$name memakai dana ${rp(spent)} pas, nota sudah dilampirkan.');
    _commit();
    return OpResult.done(left > 0 ? 'Laporan terkirim. Kembalikan sisa ${rp(left)} ke bendahara ya.' : 'Laporan terkirim. Dananya pas, mantap!');
  }

  /// Bendahara mengonfirmasi sisa dana di muka sudah dikembalikan.
  OpResult confirmAdvanceReturn(String requestId) {
    final r = requests.where((x) => x.id == requestId).firstOrNull;
    if (r == null || !r.isAdvance) return const OpResult.fail('Permintaan dana tidak ditemukan.');
    if (!canManage(r.fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mengonfirmasi.');
    if (r.reportedAt == null || r.settled) return const OpResult.fail('Tidak ada sisa yang perlu dikonfirmasi.');
    final left = advanceLeft(r);
    final name = memberName(r.requesterId);
    txns.add(Txn(
      id: newId(),
      fundId: r.fundId,
      dir: TxnDir.masuk,
      amount: left,
      source: 'advance_return',
      sourceId: r.id,
      category: r.category,
      date: DateTime.now(),
      note: 'Sisa dana di muka dari $name: ${r.reason}',
      proofPath: r.receiptPath,
      createdBy: currentUserId!,
      createdAt: DateTime.now(),
    ));
    r.settled = true;
    _log(r.fundId, currentUserId!, 'Menerima sisa dana di muka', '$name · ${rp(left)}');
    final req = membershipById(r.requesterId);
    if (req?.userId != null && req!.userId != currentUserId) {
      _notify([req.userId!], r.fundId, 'Sisa dana diterima', 'Sisa ${rp(left)} sudah diterima bendahara. Urusan dana "${r.reason}" selesai.');
    }
    _commit();
    return OpResult.done('Sisa ${rp(left)} masuk kembali ke kas.');
  }

  /// Dana di muka yang belum selesai (menunggu laporan atau sisa).
  List<ExpenseRequest> openAdvances(String fundId) =>
      requests.where((r) => r.fundId == fundId && r.isAdvance && r.status == ReqStatus.approved && !r.settled).toList();

  OpResult decide(String requestId, bool approve, {String reason = ''}) {
    final r = requests.firstWhere((x) => x.id == requestId);
    final me = myMembership(r.fundId);
    if (me == null) return const OpResult.fail('Kamu bukan anggota kas ini.');
    if (me.id == r.requesterId) return const OpResult.fail('Kamu tidak bisa menyetujui pengajuanmu sendiri.');
    if (!canDecide(r)) return const OpResult.fail('Kamu tidak punya hak memutuskan pengajuan ini.');
    final fund = fundById(r.fundId)!;
    final requester = membershipById(r.requesterId)!;
    if (!approve) {
      if (reason.trim().isEmpty) return const OpResult.fail('Tuliskan alasan penolakan.');
      r.approvals.add(Approval(membershipId: me.id, approve: false, reason: reason.trim(), at: DateTime.now()));
      r.status = ReqStatus.rejected;
      _log(r.fundId, currentUserId!, 'Menolak pengajuan', '${rp(r.amount)} · ${r.reason} · alasan: ${reason.trim()}');
      if (requester.userId != null) {
        _notify([requester.userId!], r.fundId, 'Pengajuan ditolak', '${rp(r.amount)} "${r.reason}" ditolak ${me.displayName}: ${reason.trim()}');
      }
      _commit();
      return const OpResult.done('Pengajuan ditolak.');
    }
    final willComplete = approvalCount(r) + 1 >= neededApprovals(r);
    if (willComplete && balance(r.fundId) < r.amount) {
      return OpResult.fail('Saldo kas ${rp(balance(r.fundId))} tidak cukup untuk pengajuan ini.');
    }
    r.approvals.add(Approval(membershipId: me.id, approve: true, reason: reason.trim(), at: DateTime.now()));
    _log(r.fundId, currentUserId!, 'Menyetujui pengajuan', '${rp(r.amount)} · ${r.reason}');
    if (willComplete) {
      _finalizeRequest(r, currentUserId!);
      _log(r.fundId, systemUser, 'Pengajuan disetujui dan dicatat', '${rp(r.amount)} keluar dari ${fund.name}');
      if (requester.userId != null) {
        _notify([requester.userId!], r.fundId, 'Pengajuan disetujui', '${rp(r.amount)} "${r.reason}" disetujui dan tercatat di buku kas.');
      }
      _commit();
      return const OpResult.done('Disetujui. Pengeluaran tercatat di buku kas.');
    }
    _commit();
    return OpResult.done('Persetujuanmu tercatat (${approvalCount(r)}/${neededApprovals(r)}).');
  }

  OpResult correctTxn(String txnId, String reason) {
    final t = txnById(txnId)!;
    if (!canManage(t.fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa membuat koreksi.');
    if (t.corrected || t.correctionOf != null) return const OpResult.fail('Transaksi ini sudah dikoreksi atau merupakan koreksi.');
    if (reason.trim().isEmpty) return const OpResult.fail('Tuliskan alasan koreksi.');
    if (t.dir == TxnDir.masuk && balance(t.fundId) < t.amount) {
      return const OpResult.fail('Saldo tidak cukup untuk membalik pemasukan ini.');
    }
    t.corrected = true;
    txns.add(Txn(
      id: newId(),
      fundId: t.fundId,
      dir: t.dir == TxnDir.masuk ? TxnDir.keluar : TxnDir.masuk,
      amount: t.amount,
      source: 'koreksi',
      sourceId: t.id,
      category: t.category,
      date: DateTime.now(),
      note: 'Koreksi: ${t.note} (${reason.trim()})',
      createdBy: currentUserId!,
      correctionOf: t.id,
      createdAt: DateTime.now(),
    ));
    _log(t.fundId, currentUserId!, 'Membuat transaksi koreksi', '${rp(t.amount)} · ${t.note} · alasan: ${reason.trim()}');
    _commit();
    return const OpResult.done('Transaksi koreksi dibuat. Riwayat asli tetap tersimpan.');
  }

  // ============================================================ compliance & reminders

  ComplianceData compliance(String fundId, String planId) {
    final members = membersOf(fundId);
    final planBills = bills.where((b) => b.planId == planId).toList();
    final periodMap = <int, Period>{};
    for (final b in planBills) {
      periodMap.putIfAbsent(b.periodIndex, () => Period(b.periodIndex, b.period, b.due));
    }
    final periods = periodMap.values.toList()..sort((a, b) => a.index.compareTo(b.index));
    final cells = <String, Bill>{for (final b in planBills) '${b.membershipId}|${b.periodIndex}': b};
    final today = dateOnly(DateTime.now());
    var due = 0, paid = 0, arrears = 0;
    final lateMembers = <String>{};
    for (final b in planBills) {
      if (!members.any((m) => m.id == b.membershipId)) continue;
      final s = statusOf(b);
      if (s == BillStatus.waived) continue;
      if (!dateOnly(b.due).isAfter(today)) {
        due++;
        if (s == BillStatus.paid) paid++;
      }
      if (s == BillStatus.overdue) {
        arrears += b.amount;
        lateMembers.add(b.membershipId);
      }
    }
    return ComplianceData(
      members: members,
      periods: periods,
      cells: cells,
      dueCount: due,
      paidCount: paid,
      lateMembers: lateMembers.length,
      arrearsTotal: arrears,
    );
  }

  /// Pesan siap kirim ke grup WhatsApp, berisi anggota yang masih punya tagihan.
  String reminderText(String fundId) {
    final fund = fundById(fundId)!;
    final buf = StringBuffer('Halo semua! Pengingat iuran *${fund.name}*:\n');
    var any = false;
    for (final m in membersOf(fundId)) {
      final open = openBillsOfMember(m.id).where((b) => !dateOnly(b.due).isAfter(dateOnly(DateTime.now()).add(const Duration(days: 1)))).toList();
      if (open.isEmpty) continue;
      any = true;
      final total = open.fold(0, (s, b) => s + b.amount);
      buf.writeln('- ${m.displayName}: ${open.map((b) => b.period).join(', ')} (${rp(total)})');
    }
    if (!any) return 'Semua anggota ${fund.name} sudah lunas. Terima kasih!';
    if (fund.payText.isNotEmpty) buf.writeln('\nPembayaran: ${fund.payText}');
    buf.write('\nBayar dan unggah bukti lewat aplikasi KASIN ya (kode kas: ${fund.inviteCode}). Terima kasih!');
    return buf.toString();
  }

  OpResult sendReminders(String fundId) {
    if (!canManage(fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mengirim pengingat.');
    final fund = fundById(fundId)!;
    var count = 0;
    for (final m in membersOf(fundId)) {
      if (m.userId == null) continue;
      final open = openBillsOfMember(m.id);
      if (open.isEmpty) continue;
      count++;
      _notify([m.userId!], fundId, 'Pengingat dari bendahara',
          '${fund.name}: ${open.length} tagihan belum dibayar, total ${rp(open.fold(0, (s, b) => s + b.amount))}.');
    }
    _log(fundId, currentUserId!, 'Mengirim pengingat', '$count anggota');
    _commit();
    return OpResult.done(count == 0 ? 'Tidak ada anggota berakun yang menunggak.' : 'Pengingat dikirim ke $count anggota.');
  }

  // ============================================================ target

  TargetInfo? targetInfo(String fundId) {
    final f = fundById(fundId);
    if (f == null || f.mode != FundMode.target || f.targetAmount == null || f.targetDate == null) return null;
    final fundTxns = txns.where((t) => t.fundId == fundId);
    final corrections = <String>{for (final t in fundTxns) if (t.correctionOf != null) t.correctionOf!};
    final collected = fundTxns
        .where((t) => t.dir == TxnDir.masuk && t.correctionOf == null && !corrections.contains(t.id))
        .fold(0, (s, t) => s + t.amount);
    final now = DateTime.now();
    final target = f.targetAmount!;
    final remaining = max(0, target - collected);
    final elapsedDays = max(7, now.difference(f.createdAt).inDays);
    final weeklyRate = (collected / (elapsedDays / 7)).round();
    final daysLeft = dateOnly(f.targetDate!).difference(dateOnly(now)).inDays;
    final weeksLeft = max(1.0, daysLeft / 7);
    final reached = remaining == 0;
    DateTime? predicted;
    if (reached) {
      predicted = now;
    } else if (weeklyRate > 0) {
      predicted = now.add(Duration(days: (remaining / weeklyRate * 7).ceil()));
    }
    final neededPerWeek = (remaining / weeksLeft).ceil();
    final memberCount = max(1, membersOf(fundId).length);
    final perMember = (neededPerWeek / memberCount).ceil();
    final extra = max(0, ((neededPerWeek - weeklyRate) / memberCount).ceil());
    return TargetInfo(
      target: target,
      collected: collected,
      remaining: remaining,
      deadline: f.targetDate!,
      weeklyRate: weeklyRate,
      predicted: predicted,
      neededPerWeek: neededPerWeek,
      neededPerMemberPerWeek: perMember,
      extraPerMemberPerWeek: extra,
      daysLeft: daysLeft,
      reached: reached,
      onTrack: reached || (predicted != null && !predicted.isAfter(f.targetDate!)),
    );
  }

  // ============================================================ reports

  ReportData report(String fundId, DateTime from, DateTime to) {
    final all = txnsOf(fundId);
    final opening = all.where((t) => t.date.isBefore(from)).fold(0, (s, t) => s + t.signed);
    final inRange = all.where((t) => !t.date.isBefore(from) && t.date.isBefore(to)).toList();
    var totalIn = 0, totalOut = 0;
    final inBy = <String, int>{}, outBy = <String, int>{};
    for (final t in inRange) {
      if (t.dir == TxnDir.masuk) {
        totalIn += t.amount;
        inBy[t.category] = (inBy[t.category] ?? 0) + t.amount;
      } else {
        totalOut += t.amount;
        outBy[t.category] = (outBy[t.category] ?? 0) + t.amount;
      }
    }
    final active = membersOf(fundId).map((m) => m.id).toSet();
    final today = dateOnly(DateTime.now());
    var due = 0, paid = 0;
    for (final b in bills.where((b) => b.fundId == fundId && active.contains(b.membershipId))) {
      if (b.due.isBefore(from) || !b.due.isBefore(to) || dateOnly(b.due).isAfter(today)) continue;
      final s = statusOf(b);
      if (s == BillStatus.waived) continue;
      due++;
      if (s == BillStatus.paid) paid++;
    }
    return ReportData(
      opening: opening,
      totalIn: totalIn,
      totalOut: totalOut,
      inByCategory: inBy,
      outByCategory: outBy,
      billsDue: due,
      billsPaid: paid,
      txns: inRange,
    );
  }

  /// Saldo di akhir setiap minggu, dari yang paling lama ke hari ini.
  List<int> balanceSeries(String fundId, {int weeks = 8}) {
    final today = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final list = <int>[];
    for (var i = weeks - 1; i >= 0; i--) {
      final cut = today.subtract(Duration(days: 7 * i));
      list.add(txns.where((t) => t.fundId == fundId && t.date.isBefore(cut)).fold(0, (s, t) => s + t.signed));
    }
    return list;
  }

  String reportShareText(String fundId, String periodLabel, ReportData r) {
    final f = fundById(fundId)!;
    final buf = StringBuffer('*Laporan ${f.name}*\nPeriode: $periodLabel\n\n')
      ..writeln('Saldo awal: ${rp(r.opening)}')
      ..writeln('Pemasukan: ${rp(r.totalIn)}')
      ..writeln('Pengeluaran: ${rp(r.totalOut)}')
      ..writeln('Saldo akhir: ${rp(r.closing)}');
    if (r.outByCategory.isNotEmpty) {
      buf.writeln('\nPengeluaran per kategori:');
      for (final e in r.outByCategory.entries) {
        buf.writeln('- ${e.key}: ${rp(e.value)}');
      }
    }
    if (r.billsDue > 0) buf.writeln('\nKepatuhan iuran: ${(r.compliance * 100).round()}%');
    buf.write('\nDetail transaksi dan bukti bisa dilihat di aplikasi KASIN.');
    return buf.toString();
  }

  // ============================================================ bayar di muka

  BillingPlan? recurringPlan(String fundId) =>
      plansOf(fundId, activeOnly: true).where((p) => p.freq != Freq.once).firstOrNull;

  int _nextIndex(BillingPlan plan, Membership m) {
    final mine = bills.where((b) => b.planId == plan.id && b.membershipId == m.id);
    if (mine.isNotEmpty) return mine.map((b) => b.periodIndex).reduce(max) + 1;
    final today = dateOnly(DateTime.now());
    var i = 0;
    while (i < 520 && _dueFor(plan, i).isBefore(today)) {
      i++;
    }
    return i;
  }

  /// Periode berikutnya yang belum punya tagihan, untuk dibayar di muka.
  List<Period> advancePreview(String membershipId, int count) {
    final m = membershipById(membershipId);
    if (m == null || count <= 0) return const [];
    final plan = recurringPlan(m.fundId);
    if (plan == null) return const [];
    final next = _nextIndex(plan, m);
    final list = <Period>[];
    for (var i = 0; i < count; i++) {
      final due = _dueFor(plan, next + i);
      if (plan.end != null && due.isAfter(plan.end!)) break;
      list.add(Period(next + i, _periodLabel(plan, next + i, due), due));
    }
    return list;
  }

  List<Bill> _createAdvanceBills(Membership m, int count) {
    final plan = recurringPlan(m.fundId);
    if (plan == null) return [];
    final created = <Bill>[];
    for (final p in advancePreview(m.id, count)) {
      final b = Bill(
        id: 'b_${plan.id}_${m.id}_${p.index}',
        planId: plan.id,
        fundId: m.fundId,
        membershipId: m.id,
        periodIndex: p.index,
        period: p.label,
        amount: plan.amount,
        due: p.due,
        remindedDue: true,
      );
      bills.add(b);
      created.add(b);
    }
    return created;
  }

  // ============================================================ streak & level

  DateTime? _submittedAt(Bill b) {
    if (b.paidAt != null) return b.paidAt;
    if (b.status == BillStatus.pending && b.paymentId != null) return paymentById(b.paymentId!)?.createdAt;
    return null;
  }

  MemberStats statsOf(String membershipId) {
    final m = membershipById(membershipId);
    if (m == null) return const MemberStats();
    final grace = fundById(m.fundId)?.graceDays ?? 0;
    var best = 0, run = 0, onTime = 0, late = 0, paid = 0, prepaid = 0, overdue = 0;
    for (final b in billsOfMember(membershipId)) {
      final st = statusOf(b);
      if (st == BillStatus.waived) continue;
      final at = _submittedAt(b);
      final limit = dateOnly(b.due).add(Duration(days: grace));
      if (at != null) {
        paid++;
        if (!dateOnly(at).isAfter(limit)) {
          onTime++;
          run++;
          if (run > best) best = run;
        } else {
          late++;
          run = 0;
        }
        if (dateOnly(at).isBefore(dateOnly(b.due).subtract(const Duration(days: 3)))) prepaid++;
      } else if (st == BillStatus.overdue) {
        overdue++;
        late++;
        run = 0;
      }
    }
    final maxBatch = payments
        .where((p) => p.membershipId == membershipId && p.status != PayStatus.rejected)
        .fold(0, (a, p) => max(a, p.billIds.length));
    return MemberStats(
      streak: run,
      best: best,
      onTime: onTime,
      late: late,
      paidCount: paid,
      prepaid: prepaid,
      maxBatch: maxBatch,
      overdue: overdue,
    );
  }

  /// Gabungan statistik akun yang sedang masuk di semua kas.
  MemberStats myStats() {
    var total = const MemberStats();
    for (final f in myFunds) {
      if (f.mode == FundMode.bebas) continue;
      total = total.merge(statsOf(myMembership(f.id)!.id));
    }
    return total;
  }

  List<(Membership, MemberStats)> leaderboard(String fundId) {
    final list = [for (final m in membersOf(fundId)) (m, statsOf(m.id))];
    list.sort((a, b) {
      final s = b.$2.streak.compareTo(a.$2.streak);
      if (s != 0) return s;
      final o = b.$2.onTime.compareTo(a.$2.onTime);
      return o != 0 ? o : a.$1.displayName.compareTo(b.$1.displayName);
    });
    return list;
  }

  // ============================================================ pengingat seru

  String? phoneOf(String membershipId) {
    final m = membershipById(membershipId);
    if (m == null) return null;
    final raw = m.phone.isNotEmpty ? m.phone : (m.userId == null ? '' : (userById(m.userId!)?.phone ?? ''));
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return null;
    if (d.startsWith('0')) d = '62${d.substring(1)}';
    return d;
  }

  OpResult setMemberPhone(String membershipId, String phone) {
    final m = membershipById(membershipId)!;
    if (!canManage(m.fundId)) return const OpResult.fail('Hanya pengelola kas yang bisa mengubah nomor anggota.');
    m.phone = phone.trim();
    _log(m.fundId, currentUserId!, 'Mengubah nomor WhatsApp anggota', m.displayName);
    _commit();
    return const OpResult.done('Nomor WhatsApp disimpan.');
  }

  /// Pesan pengingat personal. `tone`: 'lucu', 'santai', atau 'formal'.
  String funReminder(String membershipId, String tone) {
    final m = membershipById(membershipId)!;
    final f = fundById(m.fundId)!;
    final soon = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final open = openBillsOfMember(m.id).where((b) => !dateOnly(b.due).isAfter(soon)).toList();
    final first = m.displayName.split(' ').first;
    if (open.isEmpty) return 'Halo $first! Kas ${f.name} kamu sudah lunas semua. Makasih udah tertib bayar! 🙌';
    final periods = open.map((b) => b.period).join(', ');
    final total = rp(open.fold(0, (a, b) => a + b.amount));
    final st = statsOf(m.id);
    final String body;
    if (tone == 'formal') {
      body = 'Yth. ${m.displayName}, kami mengingatkan iuran ${f.name} untuk $periods sebesar $total belum tercatat. '
          'Mohon melakukan pembayaran melalui aplikasi KASIN. Terima kasih.';
    } else if (tone == 'santai') {
      body = 'Hai $first! Kas ${f.name} untuk $periods ($total) belum masuk nih. Kalau sempat, bayar lewat KASIN ya. Makasih banyak!';
    } else {
      final options = [
        'Halo $first! Dompet kas ${f.name} lagi kangen kamu nih 🥺 Ada $periods ($total) yang belum dibayar. Lebih murah dari segelas boba kok 🧋',
        'Breaking news 📢 $first terdeteksi belum bayar kas ${f.name} ($total). Segera klarifikasi dengan transfer ya 😆',
        'Psst $first... ada $periods ($total) di kas ${f.name} yang nungguin kamu. Bayar sekarang biar streak kamu nyala terus 🔥',
      ];
      body = options[(m.displayName.length + open.length) % options.length];
    }
    final buf = StringBuffer(body);
    if (tone != 'formal' && st.best >= 3) buf.write('\n\nRekor kamu ${st.best}x tepat waktu berturut-turut, sayang kalau putus!');
    if (f.payText.isNotEmpty) buf.write('\n\nBayar ke: ${f.payText}');
    buf.write('\nKode kas: ${f.inviteCode}');
    return buf.toString();
  }

  void logReminder(String membershipId) {
    final m = membershipById(membershipId)!;
    _log(m.fundId, currentUserId!, 'Mengirim pengingat WhatsApp', m.displayName);
    _commit();
  }

  // ============================================================ rapor

  RaporData rapor(String fundId, DateTime from, DateTime to, String label) {
    final r = report(fundId, from, to);
    final board = leaderboard(fundId).where((e) => e.$2.paidCount > 0).take(3).toList();
    final members = membersOf(fundId);
    final lateMembers = members.where((m) => statsOf(m.id).overdue > 0).length;
    Txn? biggest;
    for (final t in r.txns) {
      if (t.dir != TxnDir.keluar || t.correctionOf != null || t.corrected) continue;
      if (biggest == null || t.amount > biggest.amount) biggest = t;
    }
    final pct = (r.compliance * 100).round();
    final String headline;
    if (r.billsDue == 0) {
      headline = 'Kas tercatat rapi bulan ini.';
    } else if (pct >= 90) {
      headline = 'Kas super sehat! Kalian keren banget.';
    } else if (pct >= 70) {
      headline = 'Kas sehat, tinggal sedikit lagi sempurna.';
    } else if (pct >= 50) {
      headline = 'Lumayan, yuk kejar yang masih ketinggalan.';
    } else {
      headline = 'Kas butuh perhatian. Yuk lunasi bareng-bareng!';
    }
    return RaporData(
      label: label,
      report: r,
      top: board,
      lateMembers: lateMembers,
      memberCount: members.length,
      biggestOut: biggest,
      headline: headline,
    );
  }

  String raporShareText(String fundId, RaporData d) {
    final f = fundById(fundId)!;
    final r = d.report;
    final buf = StringBuffer('📊 *Rapor Kas ${f.name}*\n${d.label}\n\n${d.headline}\n\n')
      ..writeln('💰 Saldo akhir: ${rp(r.closing)}')
      ..writeln('⬆️ Masuk: ${rp(r.totalIn)}')
      ..writeln('⬇️ Keluar: ${rp(r.totalOut)}');
    if (r.billsDue > 0) buf.writeln('✅ Kepatuhan iuran: ${(r.compliance * 100).round()}%');
    if (d.biggestOut != null) buf.writeln('🧾 Pengeluaran terbesar: ${d.biggestOut!.note} (${rp(d.biggestOut!.amount)})');
    if (d.top.isNotEmpty) {
      buf.writeln('\n🏆 Paling rajin:');
      for (var i = 0; i < d.top.length; i++) {
        buf.writeln('${i + 1}. ${d.top[i].$1.displayName} · streak ${d.top[i].$2.streak}');
      }
    }
    if (d.lateMembers > 0) buf.writeln('\n⏰ Masih ada ${d.lateMembers} anggota yang menunggak. Semangat lunasi ya!');
    buf.write('\nDetail transaksi dan bukti ada di aplikasi KASIN.');
    return buf.toString();
  }

  // ============================================================ demo data

  void _seed() {
    final now = DateTime.now();
    final today = dateOnly(now);
    DateTime d(int days, [int hour = 10]) => DateTime(today.year, today.month, today.day + days, hour);

    final rina = AppUser(id: newId(), name: 'Rina Lestari', email: 'rina@kasin.id', phone: '081234567801', password: '123456');
    final dimas = AppUser(id: newId(), name: 'Dimas Pratama', email: 'dimas@kasin.id', phone: '081234567802', password: '123456');
    final andi = AppUser(id: newId(), name: 'Andi Saputra', email: 'andi@kasin.id', phone: '081234567803', password: '123456');
    users.addAll([rina, dimas, andi]);

    Membership join(Fund f, AppUser? u, String name, Role role, DateTime at) {
      final m = Membership(id: newId(), fundId: f.id, userId: u?.id, displayName: u?.name ?? name, role: role, joinedAt: at);
      memberships.add(m);
      return m;
    }

    void pay(Membership m, List<int> idx, {String? planId, PayMethod method = PayMethod.transfer, required String by}) {
      final list = bills.where((b) => b.membershipId == m.id && idx.contains(b.periodIndex) && (planId == null || b.planId == planId)).toList();
      for (final b in list) {
        final at = DateTime(b.due.year, b.due.month, b.due.day - 1, 19);
        final p = Payment(id: newId(), fundId: m.fundId, membershipId: m.id, amount: b.amount, method: method, billIds: [b.id], createdAt: at);
        payments.add(p);
        _approvePayment(p, by, at: at);
      }
    }

    void spend(Fund f, int amount, String cat, String note, int daysAgo, AppUser by, {TxnDir dir = TxnDir.keluar, String source = 'expense'}) {
      final at = d(-daysAgo, 14);
      txns.add(Txn(id: newId(), fundId: f.id, dir: dir, amount: amount, source: source, category: cat, date: at, note: note, createdBy: by.id, createdAt: at));
      _log(f.id, by.id, dir == TxnDir.keluar ? 'Mencatat pengeluaran' : 'Mencatat pemasukan', '${rp(amount)} · $cat · $note', at: at);
    }

    // ---- 1. Kas Kelas SI-3 (Rina bendahara/pemilik, Dimas penyetuju)
    final kelasT = templateOf('kelas');
    final kelas = _createFundRaw(
      ownerUserId: rina.id,
      name: 'Kas Kelas SI-3',
      template: 'kelas',
      mode: FundMode.rutin,
      color: kelasT.color,
      description: 'Kas mingguan kelas Sistem Informasi 3 untuk kegiatan dan kebutuhan bersama.',
      approvalThreshold: 100000,
      quorum: Quorum.single,
      graceDays: 2,
      paymentInfo: 'BCA 1234567890 a.n. Rina Lestari (atau QRIS kelas)',
      categories: kelasT.categories,
      planName: 'Kas mingguan',
      planAmount: 10000,
      planFreq: Freq.weekly,
      planStart: d(-31),
      at: d(-35),
    );
    final kRina = memberships.firstWhere((m) => m.fundId == kelas.id);
    final kDimas = join(kelas, dimas, '', Role.approver, d(-35));
    final kAndi = join(kelas, andi, '', Role.member, d(-35));
    final guests = ['Budi Santoso', 'Citra Ayu', 'Eka Wijaya', 'Fajar Nugroho', 'Gita Maharani', 'Hana Putri', 'Ilham Akbar']
        .map((n) => join(kelas, null, n, Role.member, d(-35)))
        .toList();
    _generateBills();
    pay(kRina, [0, 1, 2, 3, 4], method: PayMethod.tunai, by: rina.id);
    pay(kDimas, [0, 1, 2, 3, 4], by: rina.id);
    pay(kAndi, [0, 1, 2, 3], by: rina.id);
    pay(guests[0], [0, 1, 2, 3, 4], method: PayMethod.tunai, by: rina.id);
    pay(guests[1], [0, 1, 2, 3, 4], by: rina.id);
    pay(guests[2], [0, 1], method: PayMethod.tunai, by: rina.id);
    pay(guests[3], [0, 1, 2], method: PayMethod.tunai, by: rina.id);
    pay(guests[4], [0, 1, 2, 3, 4], by: rina.id);
    pay(guests[5], [0, 1, 2, 3], method: PayMethod.tunai, by: rina.id);
    pay(guests[6], [0, 1, 2, 3], method: PayMethod.tunai, by: rina.id);
    // Andi sudah kirim bukti minggu ke-5, menunggu verifikasi.
    final andiBill = bills.firstWhere((b) => b.membershipId == kAndi.id && b.periodIndex == 4);
    final andiPay = Payment(
      id: newId(),
      fundId: kelas.id,
      membershipId: kAndi.id,
      amount: andiBill.amount,
      method: PayMethod.transfer,
      billIds: [andiBill.id],
      note: 'Transfer dari BRI, maaf telat',
      createdAt: d(-1, 20),
    );
    payments.add(andiPay);
    andiBill.status = BillStatus.pending;
    andiBill.paymentId = andiPay.id;
    _log(kelas.id, andi.id, 'Mengirim pembayaran', 'Andi Saputra · ${rp(10000)} · Transfer', at: d(-1, 20));

    spend(kelas, 45000, 'Perlengkapan', 'Spidol, penghapus, dan tinta', 20, rina);
    spend(kelas, 30000, 'Fotokopi', 'Fotokopi modul praktikum basis data', 12, rina);
    // Pengajuan yang sudah disetujui
    final bunga = _newRequest(fundId: kelas.id, requester: kRina, amount: 120000, category: 'Kegiatan', reason: 'Bunga dan kue untuk dosen wali yang pensiun', at: d(-9, 9));
    bunga.approvals.add(Approval(membershipId: kDimas.id, approve: true, at: d(-9, 13)));
    _finalizeRequest(bunga, dimas.id, at: d(-9, 13));
    _log(kelas.id, rina.id, 'Mengajukan pengeluaran', '${rp(120000)} · Kegiatan · ${bunga.reason}', at: d(-9, 9));
    _log(kelas.id, dimas.id, 'Menyetujui pengajuan', '${rp(120000)} · ${bunga.reason}', at: d(-9, 13));
    // Pengajuan yang menunggu Dimas
    _newRequest(fundId: kelas.id, requester: kRina, amount: 150000, category: 'Konsumsi', reason: 'Konsumsi rapat persiapan makrab kelas', at: d(-1, 15));
    _log(kelas.id, rina.id, 'Mengajukan pengeluaran', '${rp(150000)} · Konsumsi · Konsumsi rapat persiapan makrab kelas', at: d(-1, 15));
    _notify([dimas.id], kelas.id, 'Pengajuan perlu persetujuan', 'Rina Lestari mengajukan ${rp(150000)} untuk "Konsumsi rapat persiapan makrab kelas".', at: d(-1, 15));

    // ---- 2. Kas Cybernetix (Dimas pemilik, Andi penyetuju, Rina anggota)
    final orgT = templateOf('organisasi');
    final org = _createFundRaw(
      ownerUserId: dimas.id,
      name: 'Kas Cybernetix',
      template: 'organisasi',
      mode: FundMode.rutin,
      color: orgT.color,
      description: 'Kas UKM Cybernetix untuk workshop, lomba, dan kegiatan rutin.',
      approvalThreshold: 200000,
      quorum: Quorum.majority,
      graceDays: 3,
      paymentInfo: 'Mandiri 1400012345678 a.n. Dimas Pratama',
      categories: orgT.categories,
      planName: 'Iuran bulanan',
      planAmount: 20000,
      planFreq: Freq.monthly,
      planStart: DateTime(today.year, today.month - 3, 5),
      at: DateTime(today.year, today.month - 3, 1),
    );
    final oDimas = memberships.firstWhere((m) => m.fundId == org.id);
    final oAndi = join(org, andi, '', Role.approver, DateTime(today.year, today.month - 3, 1));
    final oRina = join(org, rina, '', Role.member, DateTime(today.year, today.month - 3, 1));
    final oGuests = ['Laras Sekar', 'Maya Anggraini', 'Nanda Firmansyah', 'Oki Ramadhan', 'Putra Wibowo']
        .map((n) => join(org, null, n, Role.member, DateTime(today.year, today.month - 3, 1)))
        .toList();
    _generateBills();
    final orgPlan = plans.firstWhere((p) => p.fundId == org.id);
    final pastIdx = bills.where((b) => b.planId == orgPlan.id && b.due.isBefore(today)).map((b) => b.periodIndex).toSet().toList()..sort();
    pay(oDimas, pastIdx, method: PayMethod.tunai, by: dimas.id);
    pay(oAndi, pastIdx, by: dimas.id);
    pay(oRina, pastIdx.where((i) => i < pastIdx.length - 1).toList(), by: dimas.id);
    for (var g = 0; g < oGuests.length; g++) {
      pay(oGuests[g], pastIdx.where((i) => g < 3 || i < pastIdx.length - 1).toList(), method: PayMethod.tunai, by: dimas.id);
    }
    final jersey = BillingPlan(id: newId(), fundId: org.id, name: 'Patungan jersey', amount: 85000, freq: Freq.once, start: d(5));
    plans.add(jersey);
    _log(org.id, dimas.id, 'Menambah pos tagihan', 'Patungan jersey · ${rp(85000)} sekali', at: d(-3));
    spend(org, 300000, 'Acara', 'Sponsor workshop keamanan siber', 25, dimas, dir: TxnDir.masuk, source: 'other');
    spend(org, 150000, 'Acara', 'Sewa ruang workshop', 18, dimas);
    spend(org, 60000, 'Konsumsi', 'Air mineral dan snack rapat', 6, dimas);

    // ---- 3. Liburan Bali 2027 (Andi pemilik, target)
    final libT = templateOf('liburan');
    final lib = _createFundRaw(
      ownerUserId: andi.id,
      name: 'Liburan Bali 2027',
      template: 'liburan',
      mode: FundMode.target,
      color: libT.color,
      description: 'Tabungan bersama liburan ke Bali setelah UAS.',
      approvalThreshold: 500000,
      quorum: Quorum.majority,
      graceDays: 3,
      targetAmount: 12000000,
      targetDate: d(180),
      paymentInfo: 'BNI 0987654321 a.n. Andi Saputra',
      categories: libT.categories,
      planName: 'Setoran mingguan',
      planAmount: 120000,
      planFreq: Freq.weekly,
      planStart: d(-56),
      at: d(-56),
    );
    final lAndi = memberships.firstWhere((m) => m.fundId == lib.id);
    final lRina = join(lib, rina, '', Role.approver, d(-56));
    final lDimas = join(lib, dimas, '', Role.member, d(-56));
    final lSinta = join(lib, null, 'Sinta Dewi', Role.member, d(-56));
    _generateBills();
    pay(lAndi, [0, 1, 2, 3, 4, 5, 6, 7], by: andi.id);
    pay(lRina, [0, 1, 2, 3, 4, 5], by: andi.id);
    pay(lDimas, [0, 1, 2, 3, 4], by: andi.id);
    pay(lSinta, [0, 1, 2, 3], method: PayMethod.tunai, by: andi.id);

    // ---- 4. Kas pribadi Rina
    final priT = templateOf('pribadi');
    final pri = _createFundRaw(
      ownerUserId: rina.id,
      name: 'Kas Pribadi',
      template: 'pribadi',
      mode: FundMode.bebas,
      color: priT.color,
      description: 'Catatan uang saku bulanan.',
      categories: priT.categories,
      at: d(-28),
    );
    spend(pri, 1500000, 'Gaji / uang saku', 'Uang saku bulan ini', 27, rina, dir: TxnDir.masuk, source: 'other');
    spend(pri, 350000, 'Makan', 'Makan siang dua minggu', 14, rina);
    spend(pri, 120000, 'Transportasi', 'Isi saldo e-money', 10, rina);
    spend(pri, 85000, 'Belanja', 'Buku pemrograman Flutter', 4, rina);

    _generateBills();
    // Tandai pengingat lama sebagai terkirim agar notifikasi demo tidak membanjir.
    for (final b in bills) {
      if (b.due.isBefore(d(-4))) {
        b.remindedDue = true;
        b.remindedLate = true;
      }
    }
    for (final u in users) {
      _notify([u.id], null, 'Selamat datang di KASIN', 'Ini data demo. Coba masuk dengan akun lain untuk melihat peran yang berbeda.', at: d(-30), read: true);
    }
  }
}
