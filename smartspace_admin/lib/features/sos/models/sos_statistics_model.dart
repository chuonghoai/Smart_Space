import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';

/// Khung thời gian thống kê SOS, khớp query `timeframe` của backend.
enum SosStatisticsTimeframe {
  week1('1W'),
  month1('1M'),
  month6('6M'),
  year1('1Y'),
  custom('CUSTOM');

  final String apiValue;
  const SosStatisticsTimeframe(this.apiValue);
}

/// Bộ đếm tổng hợp từ `/admin/sos/open-count` hoặc `/admin/sos/counts`.
class SosCountsModel {
  final int openCount;
  final int unverifiedCount;
  final int repeatOffenderCount;

  const SosCountsModel({
    this.openCount = 0,
    this.unverifiedCount = 0,
    this.repeatOffenderCount = 0,
  });

  factory SosCountsModel.fromJson(Map<String, dynamic> json) {
    final open = (json['open_count'] as num?)?.toInt() ??
        (json['count'] as num?)?.toInt() ??
        0;
    return SosCountsModel(
      openCount: open,
      unverifiedCount: (json['unverified_count'] as num?)?.toInt() ?? 0,
      repeatOffenderCount: (json['repeat_offender_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Tham số truy vấn thống kê SOS.
class SosStatisticsQuery {
  final SosStatisticsTimeframe timeframe;
  final DateTime? startDate;
  final DateTime? endDate;

  const SosStatisticsQuery({
    this.timeframe = SosStatisticsTimeframe.month1,
    this.startDate,
    this.endDate,
  });

  Map<String, dynamic> toQueryParameters() {
    String fmtDate(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    return {
      'timeframe': timeframe.apiValue,
      if (timeframe == SosStatisticsTimeframe.custom && startDate != null)
        'startDate': fmtDate(startDate!),
      if (timeframe == SosStatisticsTimeframe.custom && endDate != null)
        'endDate': fmtDate(endDate!),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SosStatisticsQuery &&
        other.timeframe == timeframe &&
        other.startDate == startDate &&
        other.endDate == endDate;
  }

  @override
  int get hashCode => Object.hash(timeframe, startDate, endDate);
}

class SosStatPoint {
  final String id;
  final double latitude;
  final double longitude;
  final ESosVerificationStatus verificationStatus;
  final ESosStatus status;
  final DateTime? createdAt;

  const SosStatPoint({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.verificationStatus,
    required this.status,
    this.createdAt,
  });

  factory SosStatPoint.fromJson(Map<String, dynamic> json) {
    return SosStatPoint(
      id: json['id']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      verificationStatus:
          ESosVerificationStatus.fromApi(json['verification_status'] as String?),
      status: ESosStatus.fromApi(json['status'] as String?),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class SosAdminWorkloadItem {
  final SosUserModel admin;
  final int handledCount;
  final int realSosCount;
  final int falseAlarmCount;

  const SosAdminWorkloadItem({
    required this.admin,
    required this.handledCount,
    this.realSosCount = 0,
    this.falseAlarmCount = 0,
  });

  factory SosAdminWorkloadItem.fromJson(Map<String, dynamic> json) {
    final adminRaw = json['admin'];
    return SosAdminWorkloadItem(
      admin: adminRaw is Map<String, dynamic>
          ? SosUserModel.fromJson(adminRaw)
          : const SosUserModel(id: '', fullName: ''),
      handledCount: (json['handled_count'] as num?)?.toInt() ?? 0,
      realSosCount: (json['real_sos_count'] as num?)?.toInt() ?? 0,
      falseAlarmCount: (json['false_alarm_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class SosOffenderSummary {
  final SosUserModel user;
  final String? email;
  final String userStatus;
  final int falseAlarmCount;
  final int warningCount;
  final DateTime? lastWarnedAt;
  final int falseAlarmsAfterWarning;
  final bool isRepeatOffender;
  final bool canDirectLock;

  const SosOffenderSummary({
    required this.user,
    this.email,
    this.userStatus = 'active',
    required this.falseAlarmCount,
    this.warningCount = 0,
    this.lastWarnedAt,
    this.falseAlarmsAfterWarning = 0,
    this.isRepeatOffender = false,
    this.canDirectLock = false,
  });

  bool get isLocked => userStatus.toLowerCase() == 'blocked';

  factory SosOffenderSummary.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    return SosOffenderSummary(
      user: userRaw is Map<String, dynamic>
          ? SosUserModel.fromJson(userRaw)
          : const SosUserModel(id: '', fullName: ''),
      email: json['email'] as String?,
      userStatus: json['user_status']?.toString() ?? 'active',
      falseAlarmCount: (json['total_false_alarms'] as num?)?.toInt() ??
          (json['false_alarm_count'] as num?)?.toInt() ??
          0,
      warningCount: (json['warning_count'] as num?)?.toInt() ?? 0,
      lastWarnedAt: DateTime.tryParse(json['last_warned_at']?.toString() ?? ''),
      falseAlarmsAfterWarning:
          (json['false_alarms_after_warning'] as num?)?.toInt() ?? 0,
      isRepeatOffender: json['is_repeat_offender'] as bool? ?? false,
      canDirectLock: json['can_direct_lock'] as bool? ?? false,
    );
  }
}

class SosRealUserSummary {
  final SosUserModel user;
  final String? email;
  final int realSosCount;
  final int totalSosCount;
  final DateTime? lastSosAt;

  const SosRealUserSummary({
    required this.user,
    this.email,
    required this.realSosCount,
    this.totalSosCount = 0,
    this.lastSosAt,
  });

  factory SosRealUserSummary.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    return SosRealUserSummary(
      user: userRaw is Map<String, dynamic>
          ? SosUserModel.fromJson(userRaw)
          : const SosUserModel(id: '', fullName: ''),
      email: json['email'] as String?,
      realSosCount: (json['real_sos_count'] as num?)?.toInt() ?? 0,
      totalSosCount: (json['total_sos_count'] as num?)?.toInt() ?? 0,
      lastSosAt: DateTime.tryParse(json['last_sos_at']?.toString() ?? ''),
    );
  }
}

class SosStatisticsModel {
  final String timeframe;
  final DateTime? startDate;
  final DateTime? endDate;
  final int totalCount;
  final int realSosCount;
  final int falseAlarmCount;
  final int unverifiedCount;
  final List<SosStatPoint> points;
  final List<SosAdminWorkloadItem> adminWorkloads;
  final List<SosOffenderSummary> falseAlarmOffenders;
  final List<SosOffenderSummary> repeatOffendersAfterWarning;
  final List<SosRealUserSummary> frequentRealSosUsers;

  const SosStatisticsModel({
    required this.timeframe,
    this.startDate,
    this.endDate,
    this.totalCount = 0,
    this.realSosCount = 0,
    this.falseAlarmCount = 0,
    this.unverifiedCount = 0,
    this.points = const [],
    this.adminWorkloads = const [],
    this.falseAlarmOffenders = const [],
    this.repeatOffendersAfterWarning = const [],
    this.frequentRealSosUsers = const [],
  });

  factory SosStatisticsModel.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(String key, T Function(Map<String, dynamic>) fn) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(fn)
          .toList(growable: false);
    }

    return SosStatisticsModel(
      timeframe: json['timeframe']?.toString() ?? '1M',
      startDate: DateTime.tryParse(json['start_date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['end_date']?.toString() ?? ''),
      totalCount: (json['total_count'] as num?)?.toInt() ?? 0,
      realSosCount: (json['real_sos_count'] as num?)?.toInt() ?? 0,
      falseAlarmCount: (json['false_alarm_count'] as num?)?.toInt() ?? 0,
      unverifiedCount: (json['unverified_count'] as num?)?.toInt() ?? 0,
      points: parseList('points', SosStatPoint.fromJson),
      adminWorkloads: parseList('admin_workloads', SosAdminWorkloadItem.fromJson),
      falseAlarmOffenders:
          parseList('false_alarm_offenders', SosOffenderSummary.fromJson),
      repeatOffendersAfterWarning: parseList(
        'repeat_offenders_after_warning',
        SosOffenderSummary.fromJson,
      ),
      frequentRealSosUsers:
          parseList('frequent_real_sos_users', SosRealUserSummary.fromJson),
    );
  }
}

class SosWarningItem {
  final String id;
  final SosUserModel sentBy;
  final String? note;
  final int falseAlarmCountAtWarning;
  final DateTime? sentAt;

  const SosWarningItem({
    required this.id,
    required this.sentBy,
    this.note,
    this.falseAlarmCountAtWarning = 0,
    this.sentAt,
  });

  factory SosWarningItem.fromJson(Map<String, dynamic> json) {
    final sentByRaw = json['sent_by'];
    return SosWarningItem(
      id: json['id']?.toString() ?? '',
      sentBy: sentByRaw is Map<String, dynamic>
          ? SosUserModel.fromJson(sentByRaw)
          : const SosUserModel(id: '', fullName: ''),
      note: json['note'] as String?,
      falseAlarmCountAtWarning:
          (json['false_alarm_count_at_warning'] as num?)?.toInt() ?? 0,
      sentAt: DateTime.tryParse(json['sent_at']?.toString() ?? ''),
    );
  }
}

class SosOffenderDetailModel {
  final SosUserModel user;
  final String? email;
  final String userStatus;
  final int falseAlarmCount;
  final int warningCount;
  final DateTime? lastWarnedAt;
  final int falseAlarmsAfterWarning;
  final bool isRepeatOffender;
  final bool canDirectLock;
  final List<SosWarningItem> warnings;
  final List<SosAlertModel> falseAlarmAlerts;

  const SosOffenderDetailModel({
    required this.user,
    this.email,
    this.userStatus = 'active',
    this.falseAlarmCount = 0,
    this.warningCount = 0,
    this.lastWarnedAt,
    this.falseAlarmsAfterWarning = 0,
    this.isRepeatOffender = false,
    this.canDirectLock = false,
    this.warnings = const [],
    this.falseAlarmAlerts = const [],
  });

  bool get isLocked => userStatus.toLowerCase() == 'blocked';

  factory SosOffenderDetailModel.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    final warningsRaw = json['warnings'];
    final alertsRaw = json['false_alarm_alerts'];
    return SosOffenderDetailModel(
      user: userRaw is Map<String, dynamic>
          ? SosUserModel.fromJson(userRaw)
          : const SosUserModel(id: '', fullName: ''),
      email: json['email'] as String?,
      userStatus: json['user_status']?.toString() ?? 'active',
      falseAlarmCount: (json['total_false_alarms'] as num?)?.toInt() ??
          (json['false_alarm_count'] as num?)?.toInt() ??
          0,
      warningCount: (json['warning_count'] as num?)?.toInt() ?? 0,
      lastWarnedAt: DateTime.tryParse(json['last_warned_at']?.toString() ?? ''),
      falseAlarmsAfterWarning:
          (json['false_alarms_after_warning'] as num?)?.toInt() ?? 0,
      isRepeatOffender: json['is_repeat_offender'] as bool? ?? false,
      canDirectLock: json['can_direct_lock'] as bool? ?? false,
      warnings: warningsRaw is List
          ? warningsRaw
              .whereType<Map<String, dynamic>>()
              .map(SosWarningItem.fromJson)
              .toList(growable: false)
          : const [],
      falseAlarmAlerts: alertsRaw is List
          ? alertsRaw
              .whereType<Map<String, dynamic>>()
              .map(SosAlertModel.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}
