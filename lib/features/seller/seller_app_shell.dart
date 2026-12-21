import '../../components/account_role_switch.dart';
import '../../domain/phase2/profiles.dart';
import 'package:hocalist/theme/adaptive_palette.dart';
import 'package:flutter/material.dart';
import '../../components/brand_home_link.dart';
import '../../components/marketplace_search_button.dart';
import '../../components/notification_indicator.dart';

import '../../theme/seller_ui_foundation.dart';
import 'seller_bottom_navigation.dart';

class SellerAppShell extends StatelessWidget {
  const SellerAppShell({
    required this.selected,
    required this.navigation,
    required this.onNotifications,
    required this.child,
    this.showHeader = true,
    super.key,
  });

  final SellerNavDestination selected;
  final SellerNavigationCallbacks navigation;
  final VoidCallback onNotifications;
  final Widget child;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HocalistPalette.surface(context, SellerUiColors.white),
      child: SafeArea(
        child: Column(
          children: [
            if (showHeader && !FixedBrandHeaderScope.replacesPageHeader(context)) ...[
              SellerAppHeader(onNotifications: onNotifications),
              const Divider(height: 1, color: SellerUiColors.line),
            ],
            Expanded(child: child),
            SellerBottomNavigation(
              navigationKey: const Key('sellerAppBottomNavigation'),
              selected: selected,
              callbacks: navigation,
            ),
          ],
        ),
      ),
    );
  }
}

class SellerAppHeader extends StatelessWidget {
  const SellerAppHeader({required this.onNotifications, super.key});

  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    if (FixedBrandHeaderScope.replacesPageHeader(context)) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = ApprovedReplicaMetrics.resolve(
          brightness: Theme.of(context).brightness,
          availableWidth: constraints.maxWidth.clamp(
            0,
            ApprovedReplicaMetrics.supportedViewportMaxWidth,
          ),
          textScaler: MediaQuery.textScalerOf(context),
        );
        final logo = BrandHomeLink(
          child: Image.asset(
            SellerAssets.brandWordmark,
            cacheWidth: 528,
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xfff3f3ff)
                : null,
            width: metrics.artSize(104),
            height: metrics.artSize(44),
            fit: BoxFit.contain,
            semanticLabel: 'Hocalist Reverse Marketplace',
          ),
        );
        final notification = _SellerNotificationButton(
          metrics: metrics,
          onNotifications: onNotifications,
        );
        return ApprovedReplicaScope(
          metrics: metrics,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ApprovedReplicaMetrics.tabletContentMaxWidth,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: metrics.pageHorizontalPadding(14),
                  vertical: metrics.spacing(8),
                ),
                child: Row(
                        children: [
                          const BrandMoreButton(),
                          logo,
                          const Spacer(),
                          SizedBox(width: metrics.geometry(5)),
                          MarketplaceSearchButton(
                            size: metrics.artSize(26),
                            color: HocalistPalette.text(context, SellerUiColors.ink),
                          ),
                          notification,
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SellerNotificationButton extends StatelessWidget {
  const _SellerNotificationButton({
    required this.metrics,
    required this.onNotifications,
  });

  final ApprovedReplicaMetrics metrics;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          key: const Key('sellerNotifications'),
          tooltip: 'Notifications',
          onPressed: onNotifications,
          constraints: BoxConstraints(
            minWidth: metrics.geometry(44),
            minHeight: metrics.geometry(44),
          ),
          icon: Icon(
            Icons.notifications_none_rounded,
            size: metrics.geometry(27),
            color: HocalistPalette.text(context, SellerUiColors.ink),
          ),
        ),
        if (NotificationIndicatorScope.showDot(context)) Positioned(
          key: const Key('sellerNotificationUnreadDot'),
          right: metrics.geometry(7),
          top: metrics.geometry(5),
          child: Container(
            width: metrics.geometry(7),
            height: metrics.geometry(7),
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, SellerUiColors.red),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class _SellerModePill extends StatelessWidget {
  const _SellerModePill({required this.metrics});
  final ApprovedReplicaMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('sellerModePill'),
      padding: EdgeInsets.symmetric(
        horizontal: metrics.geometry(11),
        vertical: metrics.geometry(7),
      ),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, SellerUiColors.lavender),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified_user,
            size: metrics.geometry(17),
            color: HocalistPalette.text(context, SellerUiColors.primaryBright),
          ),
          SizedBox(width: metrics.geometry(6)),
          Text(
            'Seller mode',
            style: sellerText(
              metrics,
              12,
              weight: FontWeight.w700,
              color: SellerUiColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class SellerModeSwitch extends StatelessWidget {
  const SellerModeSwitch({required this.metrics, super.key});
  final ApprovedReplicaMetrics metrics;

  @override
  Widget build(BuildContext context) => AccountRoleSwitch(
    role: HocalistRole.seller,
    child: _SellerModePill(metrics: metrics),
  );
}
