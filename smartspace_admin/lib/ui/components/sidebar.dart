// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:smartspace_admin/features/notifications/providers/notification_provider.dart';
import 'package:smartspace_admin/features/chat/providers/admin_conversations_provider.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_admin/features/app_services/root_scope.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/app_router.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/shared/image/app_network_image.dart';

String _getCurrentPath(BuildContext context) {
  try {
    return GoRouterState.of(context).uri.path;
  } catch (_) {
    return appRouter.routeInformationProvider.value.uri.path;
  }
}

class Sidebar extends ConsumerWidget {
  const Sidebar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final notificationState = ref.watch(notificationProvider);
    final unreadCount = notificationState.countModel?.notifNumber ?? 0;
    final chatUnreadCount = ref.watch(adminChatTotalUnreadProvider);
    final sosCounts = ref.watch(sosCountsProvider).valueOrNull;
    final sosOpenCount = sosCounts?.openCount ?? 0;
    final sosRepeatOffenderCount = sosCounts?.repeatOffenderCount ?? 0;
    final currentPath = _getCurrentPath(context);

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            FutureBuilder<UserModel?>(
              future: userStorageService.getUser(),
              builder: (context, snapshot) {
                final user = snapshot.data;
                return Container(
                  padding: const EdgeInsets.all(20),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      AppNetworkImage(
                        url: user?.avatarUrl,
                        width: 48,
                        height: 48,
                        isCircle: true,
                        errorWidget: CircleAvatar(
                          radius: 24,
                          backgroundColor: theme.colorScheme.primary,
                          child: Icon(
                            Icons.person,
                            color: theme.colorScheme.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.fullname ?? l10n.user,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              user?.email ?? 'unknow@gmail.com',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(
                                  0.6,
                                ),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const Divider(height: 1),

            // Primary Navigation
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _SidebarItem(
                    icon: Icons.dashboard_outlined,
                    label: l10n.adminOverview,
                    isSelected: currentPath == RouterPath.home || currentPath == '/',
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.home && currentPath != '/') {
                        context.go(RouterPath.home);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.notifications_outlined,
                    label: l10n.notifications,
                    trailing: unreadCount > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.error,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              unreadCount > 99 ? '99+' : unreadCount.toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onError,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : null,
                    isSelected: currentPath == RouterPath.notifications,
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.notifications) {
                        context.push(RouterPath.notifications);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: l10n.conversations,
                    trailing: chatUnreadCount > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.error,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              chatUnreadCount > 99 ? '99+' : chatUnreadCount.toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onError,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : null,
                    isSelected: currentPath == RouterPath.conversations,
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.conversations) {
                        context.push(RouterPath.conversations);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.sos,
                    label: l10n.routeSosCenter,
                    trailing: _SosSidebarBadges(
                      openCount: sosOpenCount,
                      repeatOffenderCount: sosRepeatOffenderCount,
                    ),
                    isSelected: currentPath.startsWith(RouterPath.sosCenter),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.sosCenter) {
                        context.push(RouterPath.sosCenter);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.admin_panel_settings_outlined,
                    label: l10n.adminBoard,
                    isSelected: currentPath == RouterPath.adminBoard,
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.adminBoard) {
                        context.push(RouterPath.adminBoard);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.report_outlined,
                    label: l10n.manageReports,
                    isSelected: currentPath == RouterPath.reportDashboard ||
                        currentPath == RouterPath.reportList ||
                        currentPath == RouterPath.unsatisfactoryReports ||
                        currentPath.startsWith('/reports'),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.reportDashboard) {
                        context.push(RouterPath.reportDashboard);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.auto_awesome_outlined,
                    label: l10n.routeAutoAssignCenter,
                    isSelected: currentPath == RouterPath.autoAssignCenter ||
                        currentPath.startsWith(RouterPath.autoAssignCenter),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.autoAssignCenter) {
                        context.push(RouterPath.autoAssignCenter);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.map_outlined,
                    label: l10n.spaceMap,
                    isSelected: currentPath == RouterPath.spaceMap ||
                        currentPath.startsWith(RouterPath.spaceMap),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.spaceMap) {
                        context.push(RouterPath.spaceMap);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.people_outline,
                    label: l10n.manageUsers,
                    isSelected: currentPath == RouterPath.userManagement ||
                        currentPath.startsWith(RouterPath.userManagement),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.userManagement) {
                        context.go(RouterPath.userManagement);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.badge_outlined,
                    label: l10n.manageStaffs,
                    isSelected: currentPath == RouterPath.staffManagement ||
                        currentPath.startsWith(RouterPath.staffManagement),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.staffManagement) {
                        context.push(RouterPath.staffManagement);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.workspace_premium_outlined,
                    label: l10n.managePositions,
                    isSelected: currentPath == RouterPath.positionManagement ||
                        currentPath.startsWith(RouterPath.positionManagement),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.positionManagement) {
                        context.push(RouterPath.positionManagement);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.category_outlined,
                    label: l10n.manageCategories,
                    isSelected: currentPath == RouterPath.categoryManagement ||
                        currentPath.startsWith(RouterPath.categoryManagement),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.categoryManagement) {
                        context.push(RouterPath.categoryManagement);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.newspaper_outlined,
                    label: l10n.manageNews,
                    isSelected: currentPath == RouterPath.newsManagement ||
                        currentPath.startsWith('/news'),
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.newsManagement) {
                        context.push(RouterPath.newsManagement);
                      }
                    },
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: Divider(height: 1),
                  ),

                  // Secondary Navigation
                  _SidebarItem(
                    icon: Icons.settings_outlined,
                    label: l10n.settings,
                    isSelected: currentPath == RouterPath.settings ||
                        currentPath == RouterPath.editProfile ||
                        currentPath == RouterPath.changePassword ||
                        currentPath == RouterPath.manageDevices,
                    onTap: () {
                      Navigator.pop(context);
                      if (currentPath != RouterPath.settings) {
                        context.push(RouterPath.settings);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.help_outline,
                    label: l10n.instructions,
                    isSelected: false,
                    onTap: () {
                      Navigator.pop(context);
                      // TODO: Navigate to instructions
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.info_outline,
                    label: l10n.aboutApp,
                    isSelected: false,
                    onTap: () {
                      Navigator.pop(context);
                      // TODO: Navigate to About application
                    },
                  ),
                ],
              ),
            ),

            const Divider(height: 1),
            // Logout
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: _SidebarItem(
                icon: Icons.logout,
                label: l10n.logout,
                textColor: theme.colorScheme.error,
                iconColor: theme.colorScheme.error,
                onTap: () async {
                  Navigator.pop(context);
                  await authService.logout();
                  resetRootProviderScope();
                  appRouter.go(RouterPath.login);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isSelected;
  final Color? textColor;
  final Color? iconColor;
  final Widget? trailing;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isSelected = false,
    this.textColor,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return ListTile(
      leading: Icon(
        icon,
        color:
            iconColor ??
            (isSelected ? primaryColor : theme.colorScheme.onSurfaceVariant),
      ),
      title: Text(
        label,
        style: theme.textTheme.bodyLarge?.copyWith(
          color:
              textColor ??
              (isSelected ? primaryColor : theme.colorScheme.onSurface),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: trailing,
      selected: isSelected,
      selectedTileColor: theme.colorScheme.primaryContainer,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    );
  }
}

/// Web sidebar — fixed, inline, supports expanded/collapsed.
class WebSidebar extends ConsumerWidget {
  final bool isExpanded;
  const WebSidebar({super.key, required this.isExpanded});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final notificationState = ref.watch(notificationProvider);
    final unreadCount = notificationState.countModel?.notifNumber ?? 0;
    final chatUnreadCount = ref.watch(adminChatTotalUnreadProvider);
    final sosCounts = ref.watch(sosCountsProvider).valueOrNull;
    final sosOpenCount = sosCounts?.openCount ?? 0;
    final sosRepeatOffenderCount = sosCounts?.repeatOffenderCount ?? 0;
    final currentPath = _getCurrentPath(context);

    return Column(
      children: [
        // User info
        if (isExpanded)
          FutureBuilder<UserModel?>(
            future: userStorageService.getUser(),
            builder: (context, snapshot) {
              final user = snapshot.data;
              return Container(
                padding: const EdgeInsets.all(16),
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    AppNetworkImage(
                      url: user?.avatarUrl,
                      width: 40,
                      height: 40,
                      isCircle: true,
                      errorWidget: CircleAvatar(
                        radius: 20,
                        backgroundColor: theme.colorScheme.primary,
                        child: Icon(
                          Icons.person,
                          color: theme.colorScheme.onPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullname ?? l10n.user,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            user?.email ?? '',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(
                                0.6,
                              ),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        if (isExpanded) const Divider(height: 1),

        // Navigation items
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              _WebSidebarItem(
                icon: Icons.dashboard_outlined,
                label: l10n.adminOverview,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.home || currentPath == '/',
                onTap: () {
                  if (currentPath != RouterPath.home && currentPath != '/') {
                    context.go(RouterPath.home);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.notifications_outlined,
                label: l10n.notifications,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.notifications,
                badge: unreadCount > 0 ? unreadCount : null,
                onTap: () {
                  if (currentPath != RouterPath.notifications) {
                    context.push(RouterPath.notifications);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.chat_bubble_outline_rounded,
                label: l10n.conversations,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.conversations,
                badge: chatUnreadCount > 0 ? chatUnreadCount : null,
                onTap: () {
                  if (currentPath != RouterPath.conversations) {
                    context.push(RouterPath.conversations);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.sos,
                label: l10n.routeSosCenter,
                isExpanded: isExpanded,
                isSelected: currentPath.startsWith(RouterPath.sosCenter),
                badge: sosOpenCount > 0 ? sosOpenCount : null,
                secondaryWarningBadge:
                    sosRepeatOffenderCount > 0 ? sosRepeatOffenderCount : null,
                onTap: () {
                  if (currentPath != RouterPath.sosCenter) {
                    context.push(RouterPath.sosCenter);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.admin_panel_settings_outlined,
                label: l10n.adminBoard,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.adminBoard,
                onTap: () {
                  if (currentPath != RouterPath.adminBoard) {
                    context.push(RouterPath.adminBoard);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.report_outlined,
                label: l10n.manageReports,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.reportDashboard ||
                    currentPath == RouterPath.reportList ||
                    currentPath == RouterPath.unsatisfactoryReports ||
                    currentPath.startsWith('/reports'),
                onTap: () {
                  if (currentPath != RouterPath.reportDashboard) {
                    context.push(RouterPath.reportDashboard);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.auto_awesome_outlined,
                label: l10n.routeAutoAssignCenter,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.autoAssignCenter ||
                    currentPath.startsWith(RouterPath.autoAssignCenter),
                onTap: () {
                  if (currentPath != RouterPath.autoAssignCenter) {
                    context.push(RouterPath.autoAssignCenter);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.map_outlined,
                label: l10n.spaceMap,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.spaceMap ||
                    currentPath.startsWith(RouterPath.spaceMap),
                onTap: () {
                  if (currentPath != RouterPath.spaceMap) {
                    context.push(RouterPath.spaceMap);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.people_outline,
                label: l10n.manageUsers,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.userManagement ||
                    currentPath.startsWith(RouterPath.userManagement),
                onTap: () {
                  if (currentPath != RouterPath.userManagement) {
                    context.go(RouterPath.userManagement);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.badge_outlined,
                label: l10n.manageStaffs,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.staffManagement ||
                    currentPath.startsWith(RouterPath.staffManagement),
                onTap: () {
                  if (currentPath != RouterPath.staffManagement) {
                    context.push(RouterPath.staffManagement);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.workspace_premium_outlined,
                label: l10n.managePositions,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.positionManagement ||
                    currentPath.startsWith(RouterPath.positionManagement),
                onTap: () {
                  if (currentPath != RouterPath.positionManagement) {
                    context.push(RouterPath.positionManagement);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.category_outlined,
                label: l10n.manageCategories,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.categoryManagement ||
                    currentPath.startsWith(RouterPath.categoryManagement),
                onTap: () {
                  if (currentPath != RouterPath.categoryManagement) {
                    context.push(RouterPath.categoryManagement);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.newspaper_outlined,
                label: l10n.manageNews,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.newsManagement ||
                    currentPath.startsWith('/news'),
                onTap: () {
                  if (currentPath != RouterPath.newsManagement) {
                    context.push(RouterPath.newsManagement);
                  }
                },
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Divider(height: 1),
              ),

              _WebSidebarItem(
                icon: Icons.settings_outlined,
                label: l10n.settings,
                isExpanded: isExpanded,
                isSelected: currentPath == RouterPath.settings ||
                    currentPath == RouterPath.editProfile ||
                    currentPath == RouterPath.changePassword ||
                    currentPath == RouterPath.manageDevices,
                onTap: () {
                  if (currentPath != RouterPath.settings) {
                    context.push(RouterPath.settings);
                  }
                },
              ),
              _WebSidebarItem(
                icon: Icons.help_outline,
                label: l10n.instructions,
                isExpanded: isExpanded,
                isSelected: false,
                onTap: () {
                  // TODO: Navigate to instructions
                },
              ),
              _WebSidebarItem(
                icon: Icons.info_outline,
                label: l10n.aboutApp,
                isExpanded: isExpanded,
                isSelected: false,
                onTap: () {
                  // TODO: Navigate to About
                },
              ),
            ],
          ),
        ),

        const Divider(height: 1),
        // Logout
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: _WebSidebarItem(
            icon: Icons.logout,
            label: l10n.logout,
            isExpanded: isExpanded,
            isSelected: false,
            iconColor: theme.colorScheme.error,
            textColor: theme.colorScheme.error,
            onTap: () async {
              await authService.logout();
              resetRootProviderScope();
              appRouter.go(RouterPath.login);
            },
          ),
        ),
      ],
    );
  }
}

/// Item cho web sidebar — hỗ trợ expanded (icon + text) và collapsed (icon only + tooltip)
class _WebSidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isExpanded;
  final bool isSelected;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? textColor;
  final int? badge;
  final int? secondaryWarningBadge;

  const _WebSidebarItem({
    required this.icon,
    required this.label,
    required this.isExpanded,
    required this.isSelected,
    required this.onTap,
    this.iconColor,
    this.textColor,
    this.badge,
    this.secondaryWarningBadge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final effectiveIconColor =
        iconColor ??
        (isSelected ? primaryColor : theme.colorScheme.onSurfaceVariant);
    final effectiveTextColor =
        textColor ?? (isSelected ? primaryColor : theme.colorScheme.onSurface);

    if (!isExpanded) {
      // Collapsed mode — chỉ hiện icon + tooltip
      return Tooltip(
        message: label,
        preferBelow: false,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              border: isSelected
                  ? Border(left: BorderSide(color: primaryColor, width: 3))
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, color: effectiveIconColor, size: 24),
                if (badge != null)
                  Positioned(
                    right: 14,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        badge! > 99 ? '99+' : '$badge',
                        style: TextStyle(
                          color: theme.colorScheme.onError,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                if (secondaryWarningBadge != null)
                  Positioned(
                    right: 14,
                    bottom: 0,
                    child: _WarningBadgePill(
                      count: secondaryWarningBadge!,
                      compact: true,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    // Expanded mode — icon + text + optional badge
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer
              : Colors.transparent,
          border: isSelected
              ? Border(left: BorderSide(color: primaryColor, width: 3))
              : null,
        ),
        child: Row(
          children: [
            Icon(icon, color: effectiveIconColor, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: effectiveTextColor,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (secondaryWarningBadge != null) ...[
              _WarningBadgePill(count: secondaryWarningBadge!),
              if (badge != null) const SizedBox(width: 4),
            ],
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badge! > 99 ? '99+' : '$badge',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onError,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SosSidebarBadges extends StatelessWidget {
  final int openCount;
  final int repeatOffenderCount;

  const _SosSidebarBadges({
    required this.openCount,
    required this.repeatOffenderCount,
  });

  @override
  Widget build(BuildContext context) {
    if (openCount <= 0 && repeatOffenderCount <= 0) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (repeatOffenderCount > 0) ...[
          _WarningBadgePill(count: repeatOffenderCount),
          if (openCount > 0) const SizedBox(width: 4),
        ],
        if (openCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.error,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              openCount > 99 ? '99+' : '$openCount',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onError,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }
}

class _WarningBadgePill extends StatelessWidget {
  final int count;
  final bool compact;

  const _WarningBadgePill({required this.count, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final warning = semantic.warning;
    final onWarning = semantic.onWarning;
    final l10n = AppLocalizations.of(context);

    return Tooltip(
      message: l10n?.sosSidebarRepeatOffenderTooltip(count) ?? '$count',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 4 : 7,
          vertical: compact ? 1 : 2,
        ),
        decoration: BoxDecoration(
          color: warning,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          count > 99 ? '99+' : '$count',
          style: (compact
                  ? theme.textTheme.labelSmall?.copyWith(fontSize: 9)
                  : theme.textTheme.labelSmall)
              ?.copyWith(
            color: onWarning,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
