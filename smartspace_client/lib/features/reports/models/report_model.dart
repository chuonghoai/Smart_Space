import 'package:mobile_shared/core/utils/report_deadline_helper.dart';

enum ReportStatus { processed, processing, pending, rejected, unknown }

enum EReportSeverity { low, medium, high, critical }

class ReportModel {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final double latitude;
  final double longitude;
  final ReportStatus status;
  final DateTime createdAt;
  final double? distanceInMeters;
  final bool? isReviewResolved;
  final EReportSeverity? severity;
  final String? userId;
  final DateTime? deadline;
  final DateTime? resolvedAt;
  final bool? serverIsOverdue;
  final int? serverRemainingDays;

  bool get isDangerous =>
      severity == EReportSeverity.high || severity == EReportSeverity.critical;

  bool isOwnedBy(String? currentUserId) =>
      currentUserId != null && userId != null && currentUserId == userId;

  bool canBeEditedBy(String? currentUserId) =>
      isOwnedBy(currentUserId) && status == ReportStatus.pending;

  bool canBeCancelledBy(String? currentUserId) =>
      isOwnedBy(currentUserId) && status == ReportStatus.pending;

  bool get isOverdue => ReportDeadlineHelper.isOverdue(
        status: status.name,
        deadline: deadline,
        resolvedAt: resolvedAt,
        serverIsOverdue: serverIsOverdue,
      );

  int? get remainingDays => ReportDeadlineHelper.remainingDays(
        status: status.name,
        deadline: deadline,
        resolvedAt: resolvedAt,
        serverIsOverdue: serverIsOverdue,
        serverRemainingDays: serverRemainingDays,
      );

  ReportModel({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.createdAt,
    this.distanceInMeters,
    this.isReviewResolved,
    this.severity,
    this.userId,
    this.deadline,
    this.resolvedAt,
    this.serverIsOverdue,
    this.serverRemainingDays,
  });

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    String parsedImageUrl = (json['image_url'] as String? ?? '').trim();
    if (parsedImageUrl.isEmpty && json['image_urls'] != null) {
      final rawUrls = json['image_urls'];
      if (rawUrls is List) {
        for (final item in rawUrls) {
          final url = item?.toString().trim() ?? '';
          if (url.isNotEmpty) {
            parsedImageUrl = url;
            break;
          }
        }
      } else if (rawUrls is String) {
        for (final part in rawUrls.split(',')) {
          final url = part.trim();
          if (url.isNotEmpty) {
            parsedImageUrl = url;
            break;
          }
        }
      }
    }

    return ReportModel(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      imageUrl: parsedImageUrl,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      status: mapStatus(json['status'] as String?),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      distanceInMeters: (json['distance_in_meters'] as num?)?.toDouble(),
      isReviewResolved: json['is_review_resolved'] as bool? ?? json['isReviewResolved'] as bool?,
      severity: mapSeverity(json['severity'] as String?),
      userId: json['user_id'] as String?,
      deadline: (json['deadline'] ?? json['report_deadline']) != null
          ? DateTime.tryParse((json['deadline'] ?? json['report_deadline']).toString())
          : null,
      resolvedAt: (json['resolved_at'] ?? json['resolvedAt']) != null
          ? DateTime.tryParse((json['resolved_at'] ?? json['resolvedAt']).toString())
          : null,
      serverIsOverdue: (json['is_overdue'] ?? json['isOverdue']) as bool?,
      serverRemainingDays: ((json['remaining_days'] ?? json['remainingDays']) as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'latitude': latitude,
      'longitude': longitude,
      'status': _statusToString(status),
      'created_at': createdAt.toIso8601String(),
      'is_review_resolved': isReviewResolved,
      'severity': severity?.name,
      'user_id': userId,
      'deadline': deadline?.toIso8601String(),
      'resolved_at': resolvedAt?.toIso8601String(),
      'is_overdue': serverIsOverdue,
      'remaining_days': serverRemainingDays,
    };
  }

  ReportModel copyWith({
    String? id,
    String? title,
    String? description,
    String? imageUrl,
    double? latitude,
    double? longitude,
    ReportStatus? status,
    DateTime? createdAt,
    double? distanceInMeters,
    bool? isReviewResolved,
    EReportSeverity? severity,
    String? userId,
    DateTime? deadline,
    DateTime? resolvedAt,
    bool? serverIsOverdue,
    int? serverRemainingDays,
  }) {
    return ReportModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      distanceInMeters: distanceInMeters ?? this.distanceInMeters,
      isReviewResolved: isReviewResolved ?? this.isReviewResolved,
      severity: severity ?? this.severity,
      userId: userId ?? this.userId,
      deadline: deadline ?? this.deadline,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      serverIsOverdue: serverIsOverdue ?? this.serverIsOverdue,
      serverRemainingDays: serverRemainingDays ?? this.serverRemainingDays,
    );
  }

  /// Severity từ backend (`low|medium|high|critical`); null nếu chưa được đánh giá.
  static EReportSeverity? mapSeverity(String? severity) {
    switch (severity?.toLowerCase()) {
      case 'critical':
        return EReportSeverity.critical;
      case 'high':
        return EReportSeverity.high;
      case 'medium':
        return EReportSeverity.medium;
      case 'low':
        return EReportSeverity.low;
      default:
        return null;
    }
  }

  static ReportStatus mapStatus(String? status) {
    switch (status) {
      case 'processed':
      case 'Đã xử lý':
        return ReportStatus.processed;
      case 'processing':
      case 'Đang xử lý':
        return ReportStatus.processing;
      case 'pending':
      case 'Đang chờ':
        return ReportStatus.pending;
      case 'rejected':
      case 'Từ chối':
        return ReportStatus.rejected;
      case 'unknown':
      case 'Khác':
        return ReportStatus.unknown;
      default:
        return ReportStatus.unknown;
    }
  }

  static String _statusToString(ReportStatus status) {
    return status.name;
  }
}
