import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';

/// Một trang lịch sử SOS của client (PageResponse 1-based từ GET /sos/history).
class SosHistoryPage {
  final List<SosAlertModel> items;
  final int currentPage;
  final int totalPages;
  final int totalElements;

  const SosHistoryPage({
    required this.items,
    required this.currentPage,
    required this.totalPages,
    required this.totalElements,
  });

  bool get hasMore => currentPage < totalPages;

  factory SosHistoryPage.fromJson(Map<String, dynamic> json) {
    final content = json['content'];
    return SosHistoryPage(
      items: content is List
          ? content.map((e) => SosAlertModel.fromJson(e as Map<String, dynamic>)).toList()
          : const [],
      currentPage: (json['currentPage'] as num?)?.toInt() ?? 1,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
    );
  }
}
