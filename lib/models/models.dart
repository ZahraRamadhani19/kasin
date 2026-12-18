import 'dart:math';

final _rand = Random();
int _seq = 0;

String newId() {
  _seq++;
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_seq.toRadixString(36)}${_rand.nextInt(1 << 20).toRadixString(36)}';
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String);
String? _iso(DateTime? d) => d?.toIso8601String();

// ---------------------------------------------------------------- enums

enum FundMode { rutin, target, patungan, bebas }

extension FundModeX on FundMode {
  String get label => switch (this) {
        FundMode.rutin => 'Iuran Rutin',
        FundMode.target => 'Target Bersama',
        FundMode.patungan => 'Patungan Sekali',
        FundMode.bebas => 'Kas Bebas',
      };
  String get hint => switch (this) {
        FundMode.rutin => 'Nominal tetap tiap periode, tagihan dibuat otomatis.',
        FundMode.target => 'Kumpulkan sampai target dan tenggat tertentu.',
        FundMode.patungan => 'Satu kali tagihan untuk setiap anggota.',
        FundMode.bebas => 'Tanpa jadwal tagihan, cukup catat masuk dan keluar.',
      };
}

enum Role { owner, treasurer, approver, member }

extension RoleX on Role {
  String get label => switch (this) {
        Role.owner => 'Pemilik',
        Role.treasurer => 'Bendahara',
        Role.approver => 'Penyetuju',
        Role.member => 'Anggota',
      };
}

enum Freq { weekly, biweekly, monthly, once }

extension FreqX on Freq {
  String get label => switch (this) {
        Freq.weekly => 'Mingguan',
        Freq.biweekly => 'Dua mingguan',
        Freq.monthly => 'Bulanan',
        Freq.once => 'Sekali',
      };
  String get per => switch (this) {
        Freq.weekly => '/minggu',
        Freq.biweekly => '/2 minggu',
        Freq.monthly => '/bulan',
        Freq.once => '',
      };
}

/// `overdue` tidak pernah disimpan, hanya dihitung dari jatuh tempo.
enum BillStatus { unpaid, pending, paid, waived, overdue }

extension BillStatusX on BillStatus {
  String get label => switch (this) {
        BillStatus.unpaid => 'Belum bayar',
        BillStatus.pending => 'Menunggu verifikasi',
        BillStatus.paid => 'Lunas',
        BillStatus.waived => 'Dibebaskan',
        BillStatus.overdue => 'Terlambat',
      };
}

enum PayStatus { pending, approved, rejected }

enum PayMethod { transfer, qris, tunai }

extension PayMethodX on PayMethod {
  String get label => switch (this) {
        PayMethod.transfer => 'Transfer',
        PayMethod.qris => 'QRIS',
        PayMethod.tunai => 'Tunai',
      };
}

enum TxnDir { masuk, keluar }

enum ReqStatus { pending, approved, rejected, expired }

extension ReqStatusX on ReqStatus {
  String get label => switch (this) {
        ReqStatus.pending => 'Menunggu',
        ReqStatus.approved => 'Disetujui',
        ReqStatus.rejected => 'Ditolak',
        ReqStatus.expired => 'Kedaluwarsa',
      };
}

enum Quorum { single, majority }

extension QuorumX on Quorum {
  String get label => switch (this) {
        Quorum.single => 'Satu penyetuju cukup',
        Quorum.majority => 'Mayoritas penyetuju',
      };
}

// ---------------------------------------------------------------- models

class AppUser {
  final String id;
  String name;
  String email;
  String phone;
  String password;

  AppUser({required this.id, required this.name, required this.email, this.phone = '', required this.password});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'email': email, 'phone': phone, 'password': password};

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'],
        name: j['name'],
        email: j['email'],
        phone: j['phone'] ?? '',
        password: j['password'],
      );
}

/// Satu tujuan transfer: rekening bank atau e-wallet.
class PayAccount {
  final String provider; // BCA, BRI, DANA, ...
  final String number;
  final String holder;
  const PayAccount({required this.provider, required this.number, required this.holder});

  String get text => '$provider $number${holder.isEmpty ? '' : ' a.n. $holder'}';

  Map<String, dynamic> toJson() => {'provider': provider, 'number': number, 'holder': holder};

  factory PayAccount.fromJson(Map<String, dynamic> j) =>
      PayAccount(provider: j['provider'] ?? '', number: j['number'] ?? '', holder: j['holder'] ?? '');
}

class Fund {
  final String id;
  String name;
  String template;
  FundMode mode;
  int color;
  String description;
  String inviteCode;
  int approvalThreshold;
  Quorum quorum;
  bool transparent;
  int graceDays;
  int? targetAmount;
  DateTime? targetDate;
  String paymentInfo;
  String? qrisPath;
  List<PayAccount> accounts;
  /// Nama jenis kas buatan sendiri (untuk jenis "Lainnya").
  String typeLabel;
  /// Indeks ikon pilihan dari customFundIcons (untuk jenis "Lainnya"), -1 = bawaan.
  int iconIndex;
  List<String> categories;
  DateTime createdAt;
  bool archived;

  Fund({
    required this.id,
    required this.name,
    required this.template,
    required this.mode,
    required this.color,
    this.description = '',
    required this.inviteCode,
    this.approvalThreshold = 100000,
    this.quorum = Quorum.single,
    this.transparent = true,
    this.graceDays = 2,
    this.targetAmount,
    this.targetDate,
    this.paymentInfo = '',
    this.qrisPath,
    List<PayAccount>? accounts,
    this.typeLabel = '',
    this.iconIndex = -1,
    required this.categories,
    required this.createdAt,
    this.archived = false,
  }) : accounts = accounts ?? [];

  /// Semua info pembayaran dalam satu baris teks (untuk pesan WhatsApp, dll).
  String get payText => [for (final a in accounts) a.text, if (paymentInfo.trim().isNotEmpty) paymentInfo.trim()].join(' / ');

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'template': template,
        'mode': mode.name,
        'color': color,
        'description': description,
        'inviteCode': inviteCode,
        'approvalThreshold': approvalThreshold,
        'quorum': quorum.name,
        'transparent': transparent,
        'graceDays': graceDays,
        'targetAmount': targetAmount,
        'targetDate': _iso(targetDate),
        'paymentInfo': paymentInfo,
        'qrisPath': qrisPath,
        'accounts': accounts.map((a) => a.toJson()).toList(),
        'typeLabel': typeLabel,
        'iconIndex': iconIndex,
        'categories': categories,
        'createdAt': _iso(createdAt),
        'archived': archived,
      };

  factory Fund.fromJson(Map<String, dynamic> j) => Fund(
        id: j['id'],
        name: j['name'],
        template: j['template'],
        mode: FundMode.values.byName(j['mode']),
        color: j['color'],
        description: j['description'] ?? '',
        inviteCode: j['inviteCode'],
        approvalThreshold: j['approvalThreshold'] ?? 100000,
        quorum: Quorum.values.byName(j['quorum'] ?? 'single'),
        transparent: j['transparent'] ?? true,
        graceDays: j['graceDays'] ?? 2,
        targetAmount: j['targetAmount'],
        targetDate: _date(j['targetDate']),
        paymentInfo: j['paymentInfo'] ?? '',
        qrisPath: j['qrisPath'],
        accounts: (j['accounts'] as List? ?? const []).map((a) => PayAccount.fromJson(Map<String, dynamic>.from(a as Map))).toList(),
        typeLabel: j['typeLabel'] ?? '',
        iconIndex: j['iconIndex'] ?? -1,
        categories: List<String>.from(j['categories'] ?? const []),
        createdAt: _date(j['createdAt'])!,
        archived: j['archived'] ?? false,
      );
}

class Membership {
  final String id;
  final String fundId;
  String? userId; // null = anggota tanpa akun
  String displayName;
  String phone;
  Role role;
  bool active;
  /// true = baru minta bergabung lewat kode, menunggu persetujuan pemilik.
  bool pending;
  DateTime joinedAt;

  Membership({
    required this.id,
    required this.fundId,
    this.userId,
    required this.displayName,
    this.phone = '',
    required this.role,
    this.active = true,
    this.pending = false,
    required this.joinedAt,
  });

  bool get isGuest => userId == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fundId': fundId,
        'userId': userId,
        'displayName': displayName,
        'phone': phone,
        'role': role.name,
        'active': active,
        if (pending) 'pending': true,
        'joinedAt': _iso(joinedAt),
      };

  factory Membership.fromJson(Map<String, dynamic> j) => Membership(
        id: j['id'],
        fundId: j['fundId'],
        userId: j['userId'],
        displayName: j['displayName'],
        phone: j['phone'] ?? '',
        role: Role.values.byName(j['role']),
        active: j['active'] ?? true,
        pending: j['pending'] ?? false,
        joinedAt: _date(j['joinedAt'])!,
      );
}

class BillingPlan {
  final String id;
  final String fundId;
  String name;
  int amount;
  Freq freq;
  DateTime start;
  DateTime? end;
  bool active;
  /// Rekap & tagihan dihitung sejak tanggal ini (boleh sebelum [start], misal 1 Oktober).
  DateTime? countFrom;
  /// Tagihan sampai tanggal ini dianggap sudah lunas lewat saldo awal (tanpa menambah saldo).
  DateTime? coveredUntil;

  BillingPlan({
    required this.id,
    required this.fundId,
    required this.name,
    required this.amount,
    required this.freq,
    required this.start,
    this.end,
    this.active = true,
    this.countFrom,
    this.coveredUntil,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fundId': fundId,
        'name': name,
        'amount': amount,
        'freq': freq.name,
        'start': _iso(start),
        'end': _iso(end),
        'active': active,
        if (countFrom != null) 'countFrom': _iso(countFrom),
        if (coveredUntil != null) 'coveredUntil': _iso(coveredUntil),
      };

  factory BillingPlan.fromJson(Map<String, dynamic> j) => BillingPlan(
        id: j['id'],
        fundId: j['fundId'],
        name: j['name'],
        amount: j['amount'],
        freq: Freq.values.byName(j['freq']),
        start: _date(j['start'])!,
        end: _date(j['end']),
        active: j['active'] ?? true,
        countFrom: _date(j['countFrom']),
        coveredUntil: _date(j['coveredUntil']),
      );
}

/// Penanda tagihan yang lunas lewat saldo awal (uang sudah terhitung di saldo awal kas).
const kSaldoAwal = 'saldo_awal';

class Bill {
  final String id;
  final String planId;
  final String fundId;
  final String membershipId;
  final int periodIndex;
  String period;
  int amount;
  DateTime due;
  BillStatus status; // unpaid | pending | paid | waived
  String? paymentId;
  String? waiveReason;
  DateTime? paidAt;
  bool remindedDue;
  bool remindedLate;

  Bill({
    required this.id,
    required this.planId,
    required this.fundId,
    required this.membershipId,
    required this.periodIndex,
    required this.period,
    required this.amount,
    required this.due,
    this.status = BillStatus.unpaid,
    this.paymentId,
    this.waiveReason,
    this.paidAt,
    this.remindedDue = false,
    this.remindedLate = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'planId': planId,
        'fundId': fundId,
        'membershipId': membershipId,
        'periodIndex': periodIndex,
        'period': period,
        'amount': amount,
        'due': _iso(due),
        'status': status.name,
        'paymentId': paymentId,
        'waiveReason': waiveReason,
        'paidAt': _iso(paidAt),
        'remindedDue': remindedDue,
        'remindedLate': remindedLate,
      };

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: j['id'],
        planId: j['planId'],
        fundId: j['fundId'],
        membershipId: j['membershipId'],
        periodIndex: j['periodIndex'],
        period: j['period'],
        amount: j['amount'],
        due: _date(j['due'])!,
        status: BillStatus.values.byName(j['status']),
        paymentId: j['paymentId'],
        waiveReason: j['waiveReason'],
        paidAt: _date(j['paidAt']),
        remindedDue: j['remindedDue'] ?? false,
        remindedLate: j['remindedLate'] ?? false,
      );
}

class Payment {
  final String id;
  final String fundId;
  final String membershipId;
  int amount;
  PayMethod method;
  String? proofPath;
  PayStatus status;
  List<String> billIds;
  String note;
  String? rejectReason;
  String? verifiedBy;
  DateTime createdAt;
  bool reminded;

  Payment({
    required this.id,
    required this.fundId,
    required this.membershipId,
    required this.amount,
    required this.method,
    this.proofPath,
    this.status = PayStatus.pending,
    required this.billIds,
    this.note = '',
    this.rejectReason,
    this.verifiedBy,
    required this.createdAt,
    this.reminded = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fundId': fundId,
        'membershipId': membershipId,
        'amount': amount,
        'method': method.name,
        'proofPath': proofPath,
        'status': status.name,
        'billIds': billIds,
        'note': note,
        'rejectReason': rejectReason,
        'verifiedBy': verifiedBy,
        'createdAt': _iso(createdAt),
        'reminded': reminded,
      };

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
        id: j['id'],
        fundId: j['fundId'],
        membershipId: j['membershipId'],
        amount: j['amount'],
        method: PayMethod.values.byName(j['method']),
        proofPath: j['proofPath'],
        status: PayStatus.values.byName(j['status']),
        billIds: List<String>.from(j['billIds'] ?? const []),
        note: j['note'] ?? '',
        rejectReason: j['rejectReason'],
        verifiedBy: j['verifiedBy'],
        createdAt: _date(j['createdAt'])!,
        reminded: j['reminded'] ?? false,
      );
}

/// Satu baris buku kas. Tidak pernah dihapus; kesalahan dibalik dengan transaksi koreksi.
class Txn {
  final String id;
  final String fundId;
  final TxnDir dir;
  final int amount; // selalu positif
  final String source; // payment | expense | other | reimburse | koreksi
  final String? sourceId;
  final String category;
  final DateTime date;
  final String note;
  final String? proofPath;
  final String createdBy; // userId
  final String? correctionOf;
  bool corrected;
  final DateTime createdAt;

  Txn({
    required this.id,
    required this.fundId,
    required this.dir,
    required this.amount,
    required this.source,
    this.sourceId,
    required this.category,
    required this.date,
    this.note = '',
    this.proofPath,
    required this.createdBy,
    this.correctionOf,
    this.corrected = false,
    required this.createdAt,
  });

  int get signed => dir == TxnDir.masuk ? amount : -amount;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fundId': fundId,
        'dir': dir.name,
        'amount': amount,
        'source': source,
        'sourceId': sourceId,
        'category': category,
        'date': _iso(date),
        'note': note,
        'proofPath': proofPath,
        'createdBy': createdBy,
        'correctionOf': correctionOf,
        'corrected': corrected,
        'createdAt': _iso(createdAt),
      };

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'],
        fundId: j['fundId'],
        dir: TxnDir.values.byName(j['dir']),
        amount: j['amount'],
        source: j['source'],
        sourceId: j['sourceId'],
        category: j['category'],
        date: _date(j['date'])!,
        note: j['note'] ?? '',
        proofPath: j['proofPath'],
        createdBy: j['createdBy'],
        correctionOf: j['correctionOf'],
        corrected: j['corrected'] ?? false,
        createdAt: _date(j['createdAt'])!,
      );
}

class Approval {
  final String membershipId;
  final bool approve;
  final String reason;
  final DateTime at;

  Approval({required this.membershipId, required this.approve, this.reason = '', required this.at});

  Map<String, dynamic> toJson() => {'membershipId': membershipId, 'approve': approve, 'reason': reason, 'at': _iso(at)};

  factory Approval.fromJson(Map<String, dynamic> j) => Approval(
        membershipId: j['membershipId'],
        approve: j['approve'],
        reason: j['reason'] ?? '',
        at: _date(j['at'])!,
      );
}

class ExpenseRequest {
  final String id;
  final String fundId;
  final String requesterId; // membershipId
  final int amount;
  final String category;
  final String reason;
  final String? proofPath;
  final bool isReimburse;
  /// "Minta dana dulu": uang diberikan di depan, nota dilaporkan setelah belanja.
  final bool isAdvance;
  int? spent;
  String? receiptPath;
  DateTime? reportedAt;
  bool settled;
  bool reminded;
  ReqStatus status;
  final DateTime createdAt;
  final DateTime deadline;
  final List<Approval> approvals;
  String? txnId;

  ExpenseRequest({
    required this.id,
    required this.fundId,
    required this.requesterId,
    required this.amount,
    required this.category,
    required this.reason,
    this.proofPath,
    this.isReimburse = false,
    this.isAdvance = false,
    this.spent,
    this.receiptPath,
    this.reportedAt,
    this.settled = false,
    this.reminded = false,
    this.status = ReqStatus.pending,
    required this.createdAt,
    required this.deadline,
    List<Approval>? approvals,
    this.txnId,
  }) : approvals = approvals ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'fundId': fundId,
        'requesterId': requesterId,
        'amount': amount,
        'category': category,
        'reason': reason,
        'proofPath': proofPath,
        'isReimburse': isReimburse,
        'isAdvance': isAdvance,
        'spent': spent,
        'receiptPath': receiptPath,
        'reportedAt': _iso(reportedAt),
        'settled': settled,
        'reminded': reminded,
        'status': status.name,
        'createdAt': _iso(createdAt),
        'deadline': _iso(deadline),
        'approvals': approvals.map((a) => a.toJson()).toList(),
        'txnId': txnId,
      };

  factory ExpenseRequest.fromJson(Map<String, dynamic> j) => ExpenseRequest(
        id: j['id'],
        fundId: j['fundId'],
        requesterId: j['requesterId'],
        amount: j['amount'],
        category: j['category'],
        reason: j['reason'],
        proofPath: j['proofPath'],
        isReimburse: j['isReimburse'] ?? false,
        isAdvance: j['isAdvance'] ?? false,
        spent: j['spent'],
        receiptPath: j['receiptPath'],
        reportedAt: _date(j['reportedAt']),
        settled: j['settled'] ?? false,
        reminded: j['reminded'] ?? false,
        status: ReqStatus.values.byName(j['status']),
        createdAt: _date(j['createdAt'])!,
        deadline: _date(j['deadline'])!,
        approvals: (j['approvals'] as List? ?? const [])
            .map((a) => Approval.fromJson(Map<String, dynamic>.from(a)))
            .toList(),
        txnId: j['txnId'],
      );
}

class AuditLog {
  final String id;
  final String? fundId;
  final String userId;
  final String action;
  final String detail;
  final DateTime at;

  AuditLog({required this.id, this.fundId, required this.userId, required this.action, required this.detail, required this.at});

  Map<String, dynamic> toJson() => {'id': id, 'fundId': fundId, 'userId': userId, 'action': action, 'detail': detail, 'at': _iso(at)};

  factory AuditLog.fromJson(Map<String, dynamic> j) => AuditLog(
        id: j['id'],
        fundId: j['fundId'],
        userId: j['userId'],
        action: j['action'],
        detail: j['detail'],
        at: _date(j['at'])!,
      );
}

class AppNotif {
  final String id;
  final String userId;
  final String? fundId;
  final String title;
  final String body;
  final DateTime at;
  bool read;

  AppNotif({required this.id, required this.userId, this.fundId, required this.title, required this.body, required this.at, this.read = false});

  Map<String, dynamic> toJson() => {'id': id, 'userId': userId, 'fundId': fundId, 'title': title, 'body': body, 'at': _iso(at), 'read': read};

  factory AppNotif.fromJson(Map<String, dynamic> j) => AppNotif(
        id: j['id'],
        userId: j['userId'],
        fundId: j['fundId'],
        title: j['title'],
        body: j['body'],
        at: _date(j['at'])!,
        read: j['read'] ?? false,
      );
}
