import 'package:mobile_shared/features/map/models/map_focus_target.dart';
import 'package:smartspace_staff/routes/route_name.dart';

class RouterPath {
  static String get splash => RouteName.splash.path;
  static String get login => RouteName.login.path;
  static String get home => RouteName.home.path;
  static String get notifications => RouteName.notifications.path;
  static String get settings => RouteName.settings.path;
  static String get changePassword => RouteName.changePassword.path;
  static String get editProfile => RouteName.editProfile.path;
  static String get manageDevices => RouteName.manageDevices.path;
  static String get baseLocation => RouteName.baseLocation.path;
  static String get reportDetail => RouteName.reportDetail.path;
  static String reportDetailWithId(String id) =>
      RouteName.reportDetail.path.replaceAll(':id', id);
  static String get search => RouteName.search.path;
  static String get allReports => RouteName.allReports.path;
  static String get map => RouteName.map.path;
  static String mapWithFocus(MapFocusTarget focus) => focus.toLocation(map);
  static String get handleReport => RouteName.handleReport.path;
  static String get news => RouteName.news.path;
  static String get delegations => RouteName.delegations.path;
  static String get conversations => RouteName.conversations.path;
  static String get chatDetail => RouteName.chatDetail.path;
  static String chatDetailWithId(String id) =>
      RouteName.chatDetail.path.replaceAll(':id', id);
  static String get conversationInfo => RouteName.conversationInfo.path;
  static String conversationInfoWithId(String id) =>
      RouteName.conversationInfo.path.replaceAll(':id', id);
  static String get voiceCall => RouteName.voiceCall.path;
  static String voiceCallWithId(String callId) =>
      RouteName.voiceCall.path.replaceAll(':callId', callId);

  /// Màn "Việc nhờ làm giùm" mở sẵn tab [box] (`received` | `sent`).
  static String delegationsWithBox(String box) =>
      Uri(path: delegations, queryParameters: {'box': box}).toString();
  static String newsDetailWithId(String id) =>
      RouteName.newsDetail.path.replaceAll(':id', id);
}
