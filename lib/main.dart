import 'features/approved/confirm_offered_meeting_sheet.dart';
import 'features/approved/buyer_deal_card.dart';
import 'features/approved/home_upcoming_meeting_card.dart';
import 'data/home_read_cache.dart';
import 'domain/phase2/failures.dart';
import 'features/commercial/buyer_payout_setup.dart';
import 'data/phase2/providers/launch_usage.dart';
import 'components/account_role_switch.dart';
import 'data/phase2/reviews/buyer_reviews_backend.dart';
import 'components/account_role_components.dart';
import 'components/hocalist_account_field.dart' show HocalistAccountField, HocalistAccountFormCard;
import 'features/profiles/profile_pages.dart';
import 'features/profiles/buyer_reviews_section.dart';
import 'features/profiles/profile_ui.dart';
import 'features/profiles/profile_ui.dart' as profile_ui;
import 'features/profiles/seller_visibility_editor.dart';
import 'data/phase2/accounts/profile_presentation_backend.dart';
import 'features/discovery/seller_search_location.dart';
import 'data/phase2/accounts/saved_places_backend.dart';
import 'features/approved/saved_places_sheet.dart';
import 'platform/android_plugin_configuration.dart';
import 'features/commercial/competing_offers_panel.dart';
import 'features/seller/offer_pitch.dart';
import 'features/updates/android_update_notice.dart';
import 'package:hocalist/components/hocalist_loading_indicator.dart';
import 'domain/phase2/account_contacts.dart';
import 'dart:async';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/phase2/chat/chat_live_updates.dart';
import 'data/phase2/chat/chat_session.dart';
import 'components/hocalist_page_transition.dart';
import 'components/hocalist_motion.dart';
import 'components/hocalist_section_tabs.dart';
import 'components/hocalist_reload_link.dart';
import 'components/brand_home_link.dart';
import 'components/marketplace_search_button.dart';
import 'components/pull_refresh.dart';
import 'components/notification_indicator.dart';
import 'components/notification_preference_edits.dart';
import 'theme/adaptive_palette.dart';
import 'dart:math' as math;
import 'data/phase2/marketplace/marketplace_saved_backend.dart';
import 'data/phase2/marketplace/saved_item_reference.dart';
import 'features/saved/saved_item_button.dart';
import 'features/saved/public_seller_listings.dart';
import 'features/chat/conversation_send_feedback.dart';
import 'features/account/profile_details_editor.dart';

import 'package:flutter/material.dart';
import 'features/community/community_feed_page.dart';
import 'features/account/analytics_consent_setting.dart';
import 'features/account/legal_privacy.dart';
import 'components/page_swipe_navigation.dart';
import 'features/meetings/meeting_cancel_confirmation.dart';
import 'features/chat/chat_meetup_proposal_notice.dart';
import 'features/chat/chat_price_editor.dart';
import 'features/meetings/buyer_meetup_manage.dart';
import 'package:flutter/semantics.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/phase2/maps/meeting_directions.dart';
import 'data/phase2/avatars/profile_avatar_backend.dart';
import 'features/media/private_remote_image.dart';
import 'data/phase2/support/support_adapter.dart';
import 'data/phase2/support/support_composition.dart';
import 'features/support/support_cases_page.dart';
import 'features/support/support_email.dart';
import 'data/phase2/accounts/verified_account_deletion.dart';
import 'features/support/chat_report_reasons.dart';
import 'data/phase2/outcomes/sale_composition.dart';
import 'features/meetings/sale_confirmation_panel.dart';

import 'features/meetings/meeting_proposal_location.dart';
import 'data/phase2/media/image_gateway.dart';
import 'features/calls/hocalist_call_page.dart';
import 'data/phase2/calls/call_gateway.dart';
import 'features/calls/call_invitation_listener.dart';
import 'features/commercial/credit_wallet_panel.dart';
import 'domain/phase2/commercial/commercial.dart';
import 'data/phase2/commercial/entitlement_backend.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;
import 'features/commercial/buyer_rewards_panel.dart';
import 'features/commercial/withdrawal_panel.dart';
import 'data/phase2/commercial/commercial_wallet_backend.dart';
import 'data/phase2/commercial/withdrawal_backend.dart';
import 'data/phase2/trust/trust_backend.dart';
import 'data/phase2/accounts/account_lifecycle_backend.dart';
import 'data/phase2/accounts/profile_categories_backend.dart';
import 'features/account/account_lifecycle_page.dart';
import 'features/account/deletion_review_sheet.dart';
import 'features/account/account_security_page.dart';
import 'features/account/seller_category_editor.dart';
import 'features/account/verification_review_panel.dart';
import 'features/account/contact_verification_panel.dart';
import 'data/phase2/providers/contact_verification_service.dart';
import 'features/media/photo_bytes.dart';
import 'features/media/photo_camera_page.dart';
import 'features/approved/meeting_directions_page.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import 'data/local_marketplace_repository.dart';
import 'data/phase2/discovery/discovery_adapter.dart';
import 'data/phase2/discovery/discovery_backends.dart';
import 'data/phase2/discovery/discovery_composition.dart';
import 'features/discovery/buyer_public_profile_page.dart';
import 'features/discovery/buyer_profile_visibility_editor.dart';
import 'features/discovery/marketplace_search_sheet.dart';
import 'data/phase2/maps/device_location.dart';
import 'data/phase2/maps/places_composition.dart';
import 'data/phase2/maps/places_repository.dart';
import 'data/phase2/maps/places_contract.dart' show PlaceDetails, PlaceSuggestion, PlacesSession;
import 'data/phase2/marketplace/marketplace_composition.dart';
import 'data/phase2/marketplace/marketplace_leads_backend.dart';
import 'data/phase2/reviews/review_backend.dart';
import 'data/phase2/reviews/review_composition.dart';
import 'data/phase2/meetings/meeting_composition.dart';
import 'data/phase2/meetings/meeting_adapter.dart';
import 'data/phase2/meetings/meeting_codecs.dart';
import 'domain/phase2/schedule.dart';
import 'domain/phase2/account_completion.dart';
import 'features/seller/approved_seller_reschedule_dialog.dart';
import 'data/phase2/notifications/notification_composition.dart';
import 'data/phase2/chat/chat_safety_coordinator.dart';
import 'data/phase2/chat/chat_inbox_search.dart';
import 'data/phase2/providers/hocalist_push_service.dart';
import 'domain/phase2/communication_completion.dart';
import 'domain/phase2/conversations.dart';
import 'data/phase2/providers/hocalist_client_config.dart';
import 'data/phase2/providers/provider_runtime.dart'
    show hocalistLocalWebTest, providerRequestId, providerStorage;
import 'domain/phase2/common.dart';
import 'domain/phase2/discovery.dart';
import 'domain/phase2/money.dart';
import 'domain/phase2/offers.dart';
import 'diagnostics/framework_assertion_capture.dart';
import 'domain/phase2/notifications.dart';
import 'domain/phase2/notification_destination.dart';
import 'domain/phase2/profiles.dart' show HocalistRole, NotificationPreferences;
import 'domain/phase2/requests.dart';
import 'features/meetings/request_meeting_preference.dart';
import 'domain/phase2/reviews.dart';
import 'features/account/hocalist_account_controller.dart';
import 'features/account/private_contact_editor.dart';
import 'features/account/business_address_editor.dart';
import 'data/phase2/accounts/business_address_backend.dart';
import 'features/account/push_service_scope.dart';
import 'features/account/device_push_settings.dart';
import 'data/phase2/notifications/push_inbox_router.dart';
import 'data/phase2/notifications/notification_codecs.dart';
import 'features/account/real_account_gate.dart';
import 'features/approved/offers_chat_pages.dart';
import 'features/discovery/reopen_flow_coordinator.dart';
import 'features/approved/onboarding_home_pages.dart';
import 'features/meetings/meetup_safety.dart';
import 'features/meetings/trusted_meetup.dart';
import 'features/approved/approved_replica_metrics.dart';
import 'features/approved/hocalist_map_surface.dart';
import 'features/approved/place_capture_sheet.dart';
import 'features/approved/request_flow_pages.dart';
import 'features/approved/trends_notifications_pages.dart';
import 'features/chat/conversation_deal_groups.dart';
import 'features/chat/conversation_profile_identity.dart';
import 'features/seller/approved_seller_home_page.dart';
import 'features/seller/approved_seller_leads_page.dart';
import 'features/seller/approved_seller_meets_page.dart';
import 'features/seller/approved_seller_chats_page.dart';
import 'features/seller/approved_seller_account_pages.dart';
import 'features/seller/hocatrends_offer_panel.dart';
import 'features/seller/seller_customers_page.dart';
import 'features/seller/approved_seller_more_page.dart';
import 'features/seller/approved_seller_store_page.dart';
import 'features/seller/seller_offer_revision_editor.dart';
import 'features/seller/approved_seller_tutorial_page.dart';
import 'features/seller/seller_app_shell.dart';
import 'features/seller/seller_bottom_navigation.dart';
import 'theme/accessibility_visuals.dart';
import 'theme/buyer_ui_foundation.dart';
import 'theme/seller_ui_foundation.dart' show SellerUiColors, SellerModalSheet, SellerResponsivePage, SellerStateNotice, SellerNestedHeader, SellerPrimaryButton, SellerSecondaryButton;
import 'theme/input_foundation.dart';
import 'theme/control_foundation.dart';
import 'theme/role_asset_bundle.dart';

export 'theme/accessibility_visuals.dart';

part 'components/ui_components.dart';
part 'features/accessibility/accessibility_page.dart';
part 'features/accessibility/accessibility_preferences.dart';
part 'features/screens.dart';
part 'theme/hocalist_theme.dart';

Future<void> main() async {
  if (homeCacheEnabled) homeLaunchClock.start();
  WidgetsFlutterBinding.ensureInitialized();
  configureAndroidPlugins();
  installFrameworkAssertionCapture();
  await initializeMapsSdk();
  registerHocalistPushBackgroundHandler();
  runApp(const HocalistApp());
}

class HocalistApp extends StatelessWidget {
  const HocalistApp({this.config, this.connectionsInitializer, super.key});

  /// Explicit configuration override. Production resolves the public client
  /// configuration from the build environment.
  final HocalistClientConfig? config;

  /// Test seam for the real-mode initialization path.
  final HocalistConnectionsInitializer? connectionsInitializer;

  @override
  Widget build(BuildContext context) {
    final resolved = config ?? HocalistClientConfig.fromEnvironment;
    if (!resolved.isConfigured) {
      // Explicit prototype mode: no public key was supplied at build time.
      return const HocalistPrototype();
    }
    return HocalistRealProviderBootstrap(
      publishableKey: resolved.publishableKey,
      initialize: connectionsInitializer,
      shellBuilder: _hocalistRealModeShell,
      loadingShellBuilder: (child) => _GuestShell(
        showUpdatePrompt: false,
        child: child,
      ),
      trustBackendFactory: createConfiguredTrustBackend,
      // Keyed by identity so a replacement identity can never reuse the
      // previous account's navigation, forms or marketplace state.
      activeBuilder: (context, controller) => HocalistPrototype(
        key: ValueKey('real-account-${controller.userId ?? 'signed-in'}'),
        accountSession: controller,
      ),
    );
  }
}

/// Application shell for every real-mode state that is not the active app
/// (loading, initialization failure, signed-out, confirmation, onboarding,
/// pending, restricted, failure). The active subtree brings the same theme
/// and accessibility scaling from the prototype shell, so MaterialApps are
/// never nested.
Widget _hocalistRealModeShell(Widget child) => _GuestShell(child: child);

class _GuestShell extends StatefulWidget {
  const _GuestShell({required this.child, this.showUpdatePrompt = true});
  final Widget child;
  final bool showUpdatePrompt;
  @override
  State<_GuestShell> createState() => _GuestShellState();
}

class _GuestShellState extends State<_GuestShell> {
  final store = const _LocalSessionStore();
  final _navigator = GlobalKey<NavigatorState>();
  AccessibilityPreferences preferences = AccessibilityPreferences.defaults;

  @override
  void initState() {
    super.initState();
    store.loadAccessibility().then((value) {
      if (mounted) setState(() => preferences = value);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hocalist',
    debugShowCheckedModeBanner: false,
    theme: HocalistTheme.lightFor(preferences),
    darkTheme: HocalistTheme.darkFor(preferences),
    themeMode: ThemeMode.light,
    navigatorKey: _navigator,
    builder: (context, child) => AndroidUpdateNotice(
      navigatorKey: _navigator,
      showStartupPrompt: widget.showUpdatePrompt,
      child: _hocalistTextScale(context, child, preferences),
    ),
    home: widget.child,
    routes: {
      '/accessibility': (screen) => Scaffold(body: SafeArea(child: AccessibilityPage(
        appliedPreferences: preferences,
        onBack: () => Navigator.pop(screen),
        onApply: (value) async {
          await store.saveAccessibility(value);
          if (!mounted || !screen.mounted) return;
          setState(() => preferences = value);
          Navigator.pop(screen);
        },
      ))),
    },
  );
}

/// Shared accessibility text scaling used by both app shells.
Widget _hocalistTextScale(
  BuildContext context,
  Widget? child,
  AccessibilityPreferences preferences,
) {
  final media = MediaQuery.of(context);
  final phoneScale = media.textScaler.scale(1);
  final selectedScale = preferences.textSize.scale;
  final effectiveScale = phoneScale > 1
      ? math.max(phoneScale, selectedScale)
      : selectedScale;
  final clampedScale = effectiveScale.clamp(0.9, 1.6).toDouble();
  return MediaQuery(
    data: media.copyWith(textScaler: TextScaler.linear(clampedScale)),
    child: child ?? const SizedBox.shrink(),
  );
}

enum UserRole { buyer, seller }

enum AppTextSize {
  small('Small', 0.9),
  medium('Medium', 1.0),
  large('Large', 1.15),
  extraLarge('Extra Large', 1.3);

  const AppTextSize(this.label, this.scale);

  final String label;
  final double scale;
}

enum AppPage {
  welcome,
  chooseRole,
  buyerSignup,
  buyerBenefits,
  buyerProfile,
  buyerDashboard,
  communityFeed,
  hocatrends,
  hocatrendsSellers,
  recentActivity,
  createRequest,
  requestSuccess,
  buyerRequestDetail,
  offersReceived,
  buyerOfferDetail,
  sellerPublicProfile,
  buyerPublicProfile,
  buyerChats,
  buyerChat,
  finalizeDeal,
  meetingDetails,
  buyerConfirmation,
  dealRecovery,
  buyerReview,
  buyerWallet,
  buyerRewardsDetail,
  withdrawal,
  supportReviewStatus,
  buyerSupport,
  notifications,
  buyerNotificationPreferences,
  savedItems,
  safetyGuide,
  reportIssue,
  helpSupport,
  buyerSettings,
  accessibility,
  editProfile,
  accountSecurity,
  accountLifecycle,
  sellerSignup,
  sellerTutorial,
  sellerProfileSetup,
  sellerVerification,
  sellerDashboard,
  sellerStore,
  marketplace,
  sellerMeets,
  sellerRequestDetail,
  sendOffer,
  offerSuccess,
  sellerOfferHistory,
  sellerCustomers,
  sellerOfferDetail,
  sellerOriginalRequest,
  sellerChat,
  sellerConversation,
  sellerBilling,
  sellerPaymentMethod,
  sellerNotifications,
  sellerNotificationPreferences,
  sellerProfile,
  sellerMore,
  sellerSettings,
}

@visibleForTesting
AppPage upgradedDestinationFor(AppPage requested, UserRole role) {
  return switch (requested) {
    AppPage.buyerProfile => AppPage.buyerSettings,
    AppPage.requestSuccess => AppPage.buyerDashboard,
    AppPage.finalizeDeal =>
      role == UserRole.seller ? AppPage.sellerConversation : AppPage.buyerChat,
    AppPage.sellerRequestDetail || AppPage.sendOffer => AppPage.marketplace,
    AppPage.offerSuccess || AppPage.sellerOfferDetail => AppPage.sellerOfferHistory,
    _ => requested,
  };
}

MeetingView? findDealMeeting(Iterable<MeetingView> meetings, String conversationId, String? offerId) =>
    meetings.where((m) => m.conversationId == conversationId && (offerId == null || m.offerId == offerId)).firstOrNull;

/// Participant-meeting page size used by [LocalMarketplaceRepository] for the
/// chat's conversation-deal scan (it calls `loadMeetings(limit: 50)`).
@visibleForTesting
const int conversationDealsMeetingPageSize = 50;

/// Safety cap for the conversation-deal scan. The chat refresh walks every
/// returned page so no matching deal is dropped, and stops after this many
/// pages (1,000 meetings at the 50-per-page limit); a doubly long history
/// reports truncation instead of silently missing deals.
@visibleForTesting
const int conversationDealsMaxPages = 20;

/// Refreshes the participant meetings and paginates every page (up to
/// [maxPages]) so all meetings for [conversationId] are collected, not only
/// the first page that contains a match.
@visibleForTesting
Future<({List<MeetingView> matches, int pagesScanned, bool truncated})>
collectConversationMeetings(
  LocalMarketplaceRepository marketplace, {
  required String conversationId,
  int maxPages = conversationDealsMaxPages,
}) async {
  await marketplace.refreshMeetings();
  var pagesScanned = 1;
  while (marketplace.meetingsError == null &&
      marketplace.meetingsHasMore &&
      pagesScanned < maxPages) {
    await marketplace.loadMoreMeetings();
    pagesScanned += 1;
  }
  final truncated =
      marketplace.meetingsError == null &&
      marketplace.meetingsHasMore &&
      pagesScanned >= maxPages;
  return (
    matches: marketplace.meetings
        .where((meeting) => meeting.conversationId == conversationId)
        .toList(growable: false),
    pagesScanned: pagesScanned,
    truncated: truncated,
  );
}

class _CurrentChatSession implements ChatSession {
  _CurrentChatSession(this.readIdentity);
  final String? Function() readIdentity;
  @override
  String? get currentUserId => readIdentity();
}

class HocalistPrototype extends StatefulWidget {
  const HocalistPrototype({this.accountSession, super.key});

  /// Real account session in real-provider mode; null keeps the explicit
  /// local prototype used by the demo tests.
  final HocalistAccountController? accountSession;

  @override
  State<HocalistPrototype> createState() => _HocalistPrototypeState();
}

class _HocalistPrototypeState extends State<HocalistPrototype>
    with WidgetsBindingObserver {
  Timer? _chatRefreshTimer;
  Timer? _buyerOffersRefreshTimer;
  Timer? _meetingExpiryTimer;
  ChatLiveUpdates? _chatLiveUpdates;
  String? _chatLiveConversation;
  StreamSubscription<String>? _chatInboxSignals;
  Timer? _chatInboxSignalTimer;

  void _stopChatLiveUpdates() {
    final previous = _chatLiveUpdates;
    _chatLiveUpdates = null;
    _chatLiveConversation = null;
    unawaited(_chatInboxSignals?.cancel());
    _chatInboxSignals = null;
    _chatInboxSignalTimer?.cancel();
    if (previous != null) unawaited(previous.dispose());
  }

  void _syncChatLiveConversation() {
    final live = _chatLiveUpdates;
    final conversation = _marketplace.activeConversationId;
    if (live == null || conversation == _chatLiveConversation) return;
    _chatLiveConversation = conversation;
    if (conversation == null) {
      live.stop();
      return;
    }
    final repository = _marketplace;
    live.watch(
      conversationId: conversation,
      refetch: (fence) async {
        if (!mounted || !fence.isActive || repository != _marketplace) return;
        unawaited(repository.pollChatMessages());
        if (mounted && fence.isActive && repository == _marketplace) {
          await _loadConversationDeals(force: true, background: true);
        }
      },
    );
  }

  void _configureChatRefresh() {
    _chatRefreshTimer?.cancel();
    _buyerOffersRefreshTimer?.cancel();
    _stopChatLiveUpdates();
    if (widget.accountSession != null &&
        _marketplace.isBuyerOffersBacked &&
        (WidgetsBinding.instance.lifecycleState == null ||
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed)) {
      final repository = _marketplace;
      final identity = widget.accountSession?.userId;
      _buyerOffersRefreshTimer = Timer.periodic(const Duration(seconds: 5), (
        _,
      ) {
        if (!mounted ||
            repository != _marketplace ||
            identity != widget.accountSession?.userId ||
            widget.accountSession?.phase != AccountAccessPhase.active ||
            role != UserRole.buyer ||
            (page != AppPage.offersReceived &&
                page != AppPage.buyerOfferDetail)) {
          return;
        }
        final request = _currentBuyerRequest;
        if (request != null) {
          unawaited(
            repository.refreshBuyerOffers(request.id, background: true),
          );
          unawaited(repository.refreshMeetings(background: true));
        }
      });
    }
    if (widget.accountSession == null ||
        (!_marketplace.isChatBacked && !_marketplace.isNotificationsBacked &&
            !_marketplace.isOffersBacked) ||
        (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed)) {
      return;
    }
    if (_marketplace.isChatBacked && const bool.fromEnvironment('HOCALIST_CHAT_REALTIME')) {
      final repository = _marketplace;
      final identity = widget.accountSession?.userId;
      final source = SupabaseChatChangeSource(
        Supabase.instance.client,
        enabled: true,
      );
      final live = ChatLiveUpdates(
        source: source,
        session: _CurrentChatSession(() => widget.accountSession?.userId),
      );
      _chatLiveUpdates = live;
      _chatInboxSignals = source.conversationChanges.listen((_) {
        _chatInboxSignalTimer?.cancel();
        _chatInboxSignalTimer = Timer(const Duration(milliseconds: 250), () {
          if (!mounted ||
              _chatLiveUpdates != live ||
              repository != _marketplace ||
              identity != widget.accountSession?.userId ||
              widget.accountSession?.phase != AccountAccessPhase.active) {
            return;
          }
          unawaited(repository.refreshChatInbox(background: true));
        });
      });
      _syncChatLiveConversation();
      unawaited(source.start());
    }
    _chatRefreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(_refreshVisibleConversation());
    });
  }

  bool _liveConversationRefreshRunning = false;
  Future<void> _refreshVisibleConversation() async {
    if (!mounted || _liveConversationRefreshRunning ||
        widget.accountSession?.phase != AccountAccessPhase.active) return;
    final repository = _marketplace;
    final identity = widget.accountSession?.userId;
    final visiblePage = page;
    bool current() => mounted && repository == _marketplace &&
        identity == widget.accountSession?.userId && page == visiblePage;
    _liveConversationRefreshRunning = true;
    try {
      if (repository.isNotificationsBacked) {
        await repository.refreshNotifications(background: true);
        if (!current()) return;
      }
      if (page == AppPage.buyerChat || page == AppPage.sellerConversation) {
        await repository.pollChatMessages();
        if (current() && !_conversationDealsRefreshing) {
          await _loadConversationDeals(force: true, background: true);
        }
      } else if (page == AppPage.buyerChats || page == AppPage.sellerChat) {
        await repository.refreshChatInbox(background: true);
      } else if (page == AppPage.buyerDashboard) {
        await repository.refreshMeetings(background: true);
        if (current()) await _refreshBuyerHomeOffers(background: true);
      } else if (page == AppPage.meetingDetails && !_meetingBusy) {
        final id = repository.meetingDetail?.meetingId;
        if (id != null) await repository.loadMeeting(id);
        if (current()) {
          if (role == UserRole.buyer) { await _refreshConfirmedBuyerMeetings(background: true); }
          else { await _refreshConfirmedMeetings(); }
        }
      } else if (page == AppPage.sellerStore && repository.isStoreBacked) {
        await repository.refreshStore(background: true);
      } else if (page == AppPage.sellerMeets) {
        await repository.refreshMeetings();
        if (current()) await _refreshConfirmedMeetings();
      } else if (role == UserRole.seller && {
        AppPage.sellerDashboard, AppPage.sellerOfferHistory,
      }.contains(page)) {
        await repository.refreshSellerOffers(background: true);
        if (current() && page == AppPage.sellerDashboard && repository.isMeetingsBacked) {
          await repository.refreshMeetings(background: true);
          if (current()) await _refreshConfirmedMeetings();
        }
      }
    } finally { _liveConversationRefreshRunning = false; }
  }

  bool _checkingSellerReminder = false;
  Future<void> _showSellerMeetingReminder() async {
    final user = widget.accountSession?.userId;
    if (!mounted || role != UserRole.seller || _restoringInitialPage || _callOpen ||
        user == null || !_marketplace.isMeetingsBacked || _checkingSellerReminder) return;
    _checkingSellerReminder = true;
    try {
      await _marketplace.refreshMeetings();
      final prefs = await SharedPreferences.getInstance();
      final key = 'seller.meetingReminders.$user';
      final seen = prefs.getStringList(key) ?? [];
      if (!mounted || role != UserRole.seller || _callOpen || user != widget.accountSession?.userId ||
          _marketplace.meetingsError != null) return;
      final pending = _marketplace.meetings.where((m) => m.sellerUserId == user &&
          // Reschedules already open the shared review from their notification.
          !m.hasAcceptedSchedule &&
          m.pendingSchedule?.proposedByUserId == m.buyerUserId &&
          !seen.contains('${m.meetingId}-${m.revision}')).toList();
      final host = appNavigatorKey.currentContext;
      if (pending.isEmpty || host == null) return;
      final open = await showModalBottomSheet<String>(context: host, backgroundColor: Colors.transparent,
        useSafeArea: true, isScrollControlled: true,
        builder: (sheet) => SellerModalSheet(title: pending.length == 1 ? 'A meeting needs your response' : '${pending.length} meetings need your response',
          icon: Icons.event_available, onClose: () => Navigator.pop(sheet),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final meeting in pending)
              ListTile(title: Text(meeting.offerSummary?.title ?? 'Meeting proposal'),
                subtitle: Text('${meeting.pendingSchedule!.date} · ${meeting.pendingSchedule!.startTime} · ${meeting.pendingSchedule!.timezoneId}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(sheet, meeting.meetingId)),
          ])));
      await prefs.setStringList(key, [...pending.map((m) => '${m.meetingId}-${m.revision}'), ...seen].take(100).toList());
      if (mounted && open != null && user == widget.accountSession?.userId && role == UserRole.seller) await _openMeetingById(open);
    } finally { _checkingSellerReminder = false; }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _configureChatRefresh();
    _configureAccountHealthRefresh();
    _meetingExpiryTimer?.cancel();
    if (state == AppLifecycleState.resumed) {
      setState(_scheduleMeetingExpiry);
      unawaited(_showSellerMeetingReminder());
      unawaited(_refreshVisibleConversation());
      unawaited(_refreshAccountHealth(silent: true));
    }
  }

  SupportAdapter? _supportAdapter;
  String? _supportConversationId;
  String? _supportCaseFocus;
  String? _communityPostFocus;
  Route<bool>? _communityRepliesRoute;
  String? _supportSellerOfferId;
  bool _supportFromChat = false;
  bool _supportReportAndBlock = false;
  VoidCallback? get _reportAndBlockAction =>
      const bool.fromEnvironment('HOCALIST_REPORT_BLOCK') &&
          _realAccountMode &&
          _marketplace.isChatBacked &&
          _marketplace.activeConversationId != null
      ? () => go(AppPage.reportIssue, reportAndBlock: true)
      : null;
  Widget _realSupportPage() => SupportCasesPage(
    key: ValueKey(
      'support-${page.name}-${_supportCaseFocus ?? _supportConversationId ?? _supportSellerOfferId ?? 'general'}',
    ),
    focusCaseId: page == AppPage.supportReviewStatus ? _supportCaseFocus : null,
    initialReasonCode: page == AppPage.reportIssue ? 'safety' : 'general',
    generalHelp: page != AppPage.reportIssue,
    seller: role == UserRole.seller,
    fromChat: page == AppPage.reportIssue && _supportFromChat,
    reportAndBlock: page == AppPage.reportIssue && _supportReportAndBlock,
    onBlocked: () {
      final conversation = _supportConversationId;
      if (conversation != null) unawaited(_loadConversationBlockState(conversation));
    },
    adapter: _supportAdapter ??= createSupportAdapter(),
    onBack: back,
    conversationId: page == AppPage.reportIssue ? _supportConversationId : null,
    sellerOfferId: page == AppPage.reportIssue ? _supportSellerOfferId : null,
  );
  static const _storage = _LocalSessionStore();
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  final appNavigatorKey = GlobalKey<NavigatorState>();
  bool _callOpen = false;
  late LocalMarketplaceRepository _marketplace;
  Phase2DiscoveryBackend? _discoveryBackend;
  Phase2ReviewBackend? _reviewBackend;
  String? _reviewRequestId;
  SaleDetailView? _reviewPurchase;
  final Map<String, SaleDetailView> _confirmedPurchaseDetails = {};
  final Map<String, bool> _meetingReviewDue = {};
  RecommendedLeadsView? _recommendedLeads;
  bool _recommendationsLocked = false;
  bool _recommendedLeadsLoading = false;
  String? _recommendedLeadsError;
  SellerAccountHealthView? _accountHealth;
  bool _accountHealthLoading = false;
  String? _accountHealthError;
  Set<String>? _confirmedMeetingIds;

  Set<String>? get _sellerCompletedMeetingIds {
    final completedOffers = {
      for (final offer in _marketplace.sellerOffers)
        if (offer.status == OfferStatus.completed) offer.id,
    };
    final matched = _marketplace.meetings
        .where((meeting) => completedOffers.contains(meeting.offerId))
        .map((meeting) => meeting.meetingId).toSet();
    if (_confirmedMeetingIds == null && matched.isEmpty) return null;
    return {...?_confirmedMeetingIds, ...matched};
  }
  HocatrendsProjection? _hocatrends;
  bool _hocatrendsLoading = false;
  bool _hocatrendsRefreshing = false;
  String? _hocatrendsError;
  HocatrendsSellerResults? _topicSellerResults;
  bool _topicSellersLoading = false;
  String? _topicSellersError;
  String? _selectedTopicId;
  int _topicSellersGeneration = 0;
  PublicSellerReputation? _sellerReputation;
  bool _sellerReputationLoading = false;
  String? _sellerReputationError;
  String? _sellerReputationFor;
  int _sellerReputationGeneration = 0;
  bool _sellerProfileFromConversation = false;
  int _navigationEpoch = 0;
  int _accountDeletionReceiptRevision = 0;
  ({String? user, UserRole role, String query, int revision})? _marketplaceSearch;
  late final ReopenFlowCoordinator _reopenFlow;
  final _sellerLocationSettingsKey = GlobalKey();
  SellerDiscoveryOrigin? _discoveryOrigin;
  bool _discoveryOriginLoading = false;

  UserRole role = UserRole.buyer;
  bool authenticated = false;
  AppPage page = AppPage.welcome;
  final history = <AppPage>[];

  String buyerName = '';
  final ApprovedAccountDraft _signupDraft = ApprovedAccountDraft();
  String sellerName = 'Northside Tech';
  String requestTitle = 'iPad Air, 5th gen or newer';
  String requestBudget = '\$350 - \$480';
  String _newRequestTitle = '';
  String _newRequestBudget = '';
  String offerPrice = '\$420';
  bool requestPosted = false;
  bool sellerOfferSent = false;
  bool offerSelected = false;
  bool meetingConfirmed = false;
  bool offerRevisionPending = false;
  bool requestChangePending = false;
  bool dealFailed = false;
  bool requestReopened = false;
  bool dealCompleted = false;
  bool withdrawalRequested = false;
  bool dealSupportReviewRequested = false;
  bool reportSubmitted = false;
  bool darkMode = false;
  bool _billingUpgradeRequested = false;
  AccessibilityPreferences accessibilityPreferences =
      AccessibilityPreferences.defaults;
  bool restoredSession = false;
  bool _restoringInitialPage = true;

  /// Authoritative request created or opened in real mode. Null keeps the
  /// prototype request flow.
  MarketplaceRequest? _activeRequest;

  /// Real-mode buyer offer state.
  BuyerOfferView? _selectedBuyerOffer;
  bool _offerSelectionBusy = false;
  String? _offerSelectionError;
  bool _offerSelectionUncertain = false;
  String? _offerSelectionKey;
  String? _offerSelectionOfferId;

  /// Real-mode final purchase designation state.
  bool _purchaseSelectionBusy = false;
  String? _purchaseSelectionError;
  String? _purchaseSelectionKey;
  String? _purchaseSelectionOfferId;

  /// Real-mode chat state for the active conversation.
  bool _chatSending = false;
  final _chatSendFeedback = ConversationSendFeedback();
  ConversationSendScope get _chatSendScope => (
    conversationId: _marketplace.activeConversationId,
    offerId: _marketplace.activeChatEnquiryId == null ? _marketplace.activeChatOfferId : 'enquiry:${_marketplace.activeChatEnquiryId}',
  );
  String? get _chatSendError => _chatSendFeedback.errorFor(_chatSendScope);
  set _chatSendError(String? error) =>
      _chatSendFeedback.setError(_chatSendScope, error);

  /// Authoritative active deals for the open conversation. Null means the
  /// projection has not loaded; an empty list is a real "no deals" answer.
  List<ApprovedDealView>? _conversationDeals;
  List<ApprovedDealView>? _withDealUnreadCounts(List<ApprovedDealView>? deals) =>
      deals?.map((deal) => deal.withUnreadCount(
        _marketplace.dealUnreadCount(deal.offerId ?? deal.id),
      )).toList(growable: false);
  String? _selectedConversationDealId;
  ApprovedDealView? get _selectedConversationDeal => _marketplace.activeChatEnquiryId!=null ? null :
      <ApprovedDealView>[...?_conversationDeals, ...?_previousConversationDeals]
          .where(
            (deal) =>
                deal.id == (_marketplace.dealThreadsActive ? _marketplace.activeChatOfferId ?? _selectedConversationDealId : _selectedConversationDealId) ||
                deal.offerId == (_marketplace.dealThreadsActive ? _marketplace.activeChatOfferId ?? _selectedConversationDealId : _selectedConversationDealId),
          )
          .firstOrNull ??
      _conversationDeals?.firstOrNull;
  Future<void> _selectConversationEnquiry(String id) async {
    try {
      await _marketplace.selectChatEnquiry(id);
      if(mounted) setState(()=>_selectedConversationDealId=null);
    } on StoreBackendException catch(error) {
      if(mounted) showMessage(error.message);
    }
  }
  void _selectConversationDeal(String id) {
    final deal = [...?_conversationDeals,...?_previousConversationDeals].where((deal) => deal.id == id || deal.offerId==id).firstOrNull;
    if (deal != null) {
      setState(() => _selectedConversationDealId = deal.offerId ?? deal.id);
      if(deal.offerId!=null) unawaited(_marketplace.selectChatDeal(deal.offerId));
    }
  }

  List<MeetingView> _conversationMeetingRecords = [];
  List<Offer> _conversationOfferRecords = [];
  SellerLeadView? _focusedSellerLead;
  List<String> _recentLeadIds = [];
  final _visitedLeads = <String, SellerLeadView>{};
  Future<void> _loadLeadHistory() async {
    final user = widget.accountSession?.userId;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (mounted && user == widget.accountSession?.userId && _recentLeadIds.isEmpty) {
      setState(() => _recentLeadIds = prefs.getStringList('seller.recentLeads.$user') ?? []);
    }
  }

  void _rememberLead(SellerLeadView lead) {
    final id = lead.requestId;
    final user = widget.accountSession?.userId;
    if (id == null || user == null) return;
    setState(() {
      _visitedLeads[id] = lead;
      _recentLeadIds = [id, ..._recentLeadIds.where((value) => value != id)].take(30).toList();
    });
    final ids = List<String>.of(_recentLeadIds);
    unawaited(SharedPreferences.getInstance().then((prefs) => prefs.setStringList('seller.recentLeads.$user', ids)));
  }

  List<SellerLeadView> get _recentSellerLeads {
    final available = {
      for (final offer in _marketplace.sellerOffers)
        offer.requestId: SellerLeadView.fromOffer(offer),
      ..._visitedLeads,
      for (final lead in _marketplace.sellerLeads) lead.requestId: SellerLeadView.fromProjection(lead),
    };
    return [for (final id in {..._recentLeadIds, ..._marketplace.sellerOffers.map((offer) => offer.requestId)})
      if (available[id] case final lead?) lead];
  }
  List<SellerLeadView> get _homeSellerLeads {
    final now = DateTime.now();
    final selectedOffers = {
      for (final offer in _marketplace.sellerOffers)
        if (offer.status == OfferStatus.selected) offer.id,
    };
    final expiredRequests = {
      for (final meeting in _marketplace.meetings)
        if (selectedOffers.contains(meeting.offerId) &&
            meeting.isPastAcceptedAt(now)) meeting.requestId,
    };
    return _recentSellerLeads
        .where((lead) => !expiredRequests.contains(lead.requestId)).toList(growable: false);
  }

  List<ApprovedDealView>? _previousConversationDeals;
  int _conversationDealsGeneration = 0;
  bool _conversationDealsLoading = false;
  bool _conversationDealsRefreshing = false;
  bool _conversationDealsTruncated = false;
  String? _conversationDealsError;
  String? _conversationDealsFor;

  /// Authoritative counterpart of the open conversation, when the server
  /// projected a public profile id for the other participant.
  ({String name, String? profileId})? _chatCounterpart;

  ({String name, String? profileId})? get _currentChatCounterpart {
    final id = _marketplace.activeConversationId;
    final summary = _marketplace.chatInbox
        .where((row) => row.conversation.id == id)
        .firstOrNull;
    return summary == null
        ? null
        : (
            name: summary.counterpartDisplayName,
            profileId: summary.counterpartProfileId,
          );
  }

  String? get _activeConversationName {
    if (!_marketplace.isChatBacked) return null;
    final id = _marketplace.activeConversationId;
    for (final item in _marketplace.chatInbox) {
      if (item.conversation.id == id) return item.counterpartDisplayName;
    }
    return null;
  }

  /// Real-mode profile avatar state. The backend is null until the reviewed
  /// avatar migration is deployed and its feature flag is enabled.
  ProfileAvatarBackend? _profileAvatarBackend;
  String? _profileAvatarMediaId;
  bool _profileAvatarBusy = false;
  final Map<
    String,
    ({Uint8List bytes, String key, String userId, int revision})
  >
  _profileAvatarUploads = {};
  final Map<String, ({String key, String? mediaId, int revision})>
  _profileAvatarIntents =
      <String, ({String key, String? mediaId, int revision})>{};

  /// Seller category summary for the read-only profile page. Loaded lazily
  /// only when the reviewed category backend is configured.
  SellerCategorySelection? _sellerCategorySelection;
  bool _sellerCategoriesRequested = false;

  Future<void> _reloadSellerCategories() async {
    final backend = createConfiguredProfileCategoriesBackend();
    _sellerCategoriesRequested = true;
    if (backend == null) return;
    try {
      final selection = await backend.loadSellerCategories();
      if (mounted) setState(() => _sellerCategorySelection = selection);
    } catch (_) {
      // Keep the previous summary; the editor renders its own error state.
    }
  }

  void _reloadSellerCategoriesAfterEdit() {
    _sellerCategoriesRequested = true;
    unawaited(_reloadSellerCategories());
  }

  /// Real-mode seller offer state.
  SellerOfferView? _selectedSellerOffer;
  String? _withdrawKey;
  String? _withdrawOfferId;

  /// Places boundary for place capture. Null keeps manual entry only.
  PlacesRepository? _placesRepository;

  AppTextSize get textSize => accessibilityPreferences.textSize;

  Color get roleAccent => role == UserRole.buyer
      ? darkMode
            ? HocalistTheme.darkBuyer
            : HocalistTheme.buyer
      : darkMode
      ? HocalistTheme.darkSeller
      : HocalistTheme.seller;
  Color get accent =>
      darkMode ? HocalistTheme.darkPrimary : HocalistTheme.primary;
  bool get publicHocatrends => page == AppPage.hocatrends && !authenticated;
  bool get signedIn => authenticated;
  bool get _communityFeedEnabled =>
      const bool.fromEnvironment('HOCALIST_COMMUNITY_FEED') &&
      signedIn && widget.accountSession?.userId != null;
  bool get _usesFixedTabHeader =>
      _communityFeedEnabled && !_restoringInitialPage &&
      (_isBottomNavPage(page) || page == AppPage.buyerSupport || page == AppPage.sellerMore);
  bool get showGlobalBack => signedIn && !_isBottomNavPage(page);
  bool get _usesIntegratedPageChrome =>
      (page == AppPage.hocatrends && !authenticated) ||
      {
        AppPage.welcome,
        AppPage.buyerSignup,
        AppPage.sellerSignup,
        AppPage.sellerTutorial,
        AppPage.buyerBenefits,
        AppPage.buyerDashboard,
        AppPage.createRequest,
        AppPage.requestSuccess,
        AppPage.buyerRequestDetail,
        AppPage.offersReceived,
        AppPage.buyerOfferDetail,
        AppPage.buyerChat,
        AppPage.buyerConfirmation,
        AppPage.dealRecovery,
        AppPage.buyerReview,
        AppPage.buyerWallet,
        AppPage.sellerDashboard,
        AppPage.sellerStore,
        AppPage.marketplace,
        AppPage.sellerMeets,
        AppPage.sellerChat,
        AppPage.sellerMore,
        AppPage.sellerCustomers,
        AppPage.sellerConversation,
        AppPage.accountSecurity,
        AppPage.accountLifecycle,
      }.contains(page);
  bool get _suppressesGlobalHeader => false;

  ApprovedBuyerNavigation get _approvedBuyerNavigation =>
      ApprovedBuyerNavigation(
        onHome: () => resetTo(AppPage.buyerDashboard),
        onHocatrends: () => resetTo(AppPage.hocatrends),
        onOffers: () => resetTo(AppPage.offersReceived),
        onChats: () => resetTo(AppPage.buyerChats),
        onMore: () => resetTo(AppPage.buyerSupport),
      );

  SellerNavigationCallbacks get _sellerNavigation => SellerNavigationCallbacks(
    onHome: () => resetTo(AppPage.sellerDashboard),
    onStore: () => resetTo(AppPage.sellerStore),
    onMeets: () => resetTo(AppPage.sellerMeets),
    onChats: () => resetTo(AppPage.sellerChat),
    onMore: () => resetTo(AppPage.sellerMore),
  );

  List<_NavItem> get _buyerBottomNavItems => [
    _NavItem(
      'Home',
      Icons.home_outlined,
      AppPage.buyerDashboard,
      selectedIcon: Icons.home,
      asset: 'assets/buyer_nav/buyer-nav-home.png',
    ),
    _NavItem(
      'Hocatrends',
      Icons.local_fire_department,
      AppPage.hocatrends,
      asset: 'assets/buyer_nav/buyer-nav-hocatrends.png',
    ),
    _NavItem(
      'Offers',
      Icons.sell_outlined,
      AppPage.offersReceived,
      asset: 'assets/buyer_nav/buyer-nav-offers.png',
    ),
    _NavItem(
      'Chats',
      Icons.chat_bubble_outline,
      AppPage.buyerChats,
      asset: 'assets/approved_seller/nav/seller-nav-chats.png',
    ),
    if (_communityFeedEnabled)
      const _NavItem('Feed', Icons.feed_outlined, AppPage.communityFeed)
    else _NavItem(
      'More',
      Icons.menu,
      AppPage.buyerSupport,
      asset: 'assets/buyer_nav/buyer-nav-more.png',
    ),
  ];

  List<_NavItem> get _sellerBottomNavItems => [
    _NavItem('Home', Icons.home_outlined, AppPage.sellerDashboard),
    _NavItem('Store', Icons.storefront_outlined, AppPage.sellerStore),
    _NavItem('Meets', Icons.handshake_outlined, AppPage.sellerMeets),
    _NavItem('Chats', Icons.chat_bubble_outline, AppPage.sellerChat),
    if (_communityFeedEnabled)
      const _NavItem('Feed', Icons.feed_outlined, AppPage.communityFeed)
    else _NavItem('More', Icons.menu, AppPage.sellerMore),
  ];

  bool _isBottomNavPage(AppPage target) {
    final items = role == UserRole.buyer
        ? _buyerBottomNavItems
        : _sellerBottomNavItems;
    return items.any((item) => item.page == target);
  }

  void _swipePage({required bool forward}) {
    if (!signedIn || _restoringInitialPage || _callOpen) return;
    final items = role == UserRole.buyer ? _buyerBottomNavItems : _sellerBottomNavItems;
    final index = items.indexWhere((item) => item.page == page);
    if (index < 0) {
      if (!forward) back();
      return;
    }
    final next = index + (forward ? 1 : -1);
    if (next >= 0 && next < items.length) resetTo(items[next].page);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final session = widget.accountSession;
    _placesRepository = createConfiguredPlacesRepository();
    _profileAvatarBackend = createConfiguredProfileAvatarBackend();
    _marketplace = LocalMarketplaceRepository(
      storeBackend: _createStoreBackend(session),
      leadsBackend: _createLeadsBackend(session),
      offersBackend: _createOffersBackend(session),
      requestsBackend: _createRequestsBackend(session),
      buyerOffersBackend: _createBuyerOffersBackend(session),
      chatBackend: _createChatBackend(session),
      sellerOffersBackend: _createSellerOffersBackend(session),
      notificationsBackend: _createNotificationsBackend(session),
      meetingsBackend: _createMeetingsBackend(session),
    );
    _configureChatRefresh();
    _restoreHomeSnapshot();
    unawaited(_loadLeadHistory());
    unawaited(_loadBuyerGestureTip());
    final sellerOffersRead = _marketplace.isSellerOffersBacked
        ? _marketplace.refreshSellerOffers() : null;
    if (sellerOffersRead != null) unawaited(sellerOffersRead);
    _reopenFlow = ReopenFlowCoordinator(
      reopen: ({required requestId, required expectedRevision}) =>
          _marketplace.reopenBuyerRequest(
            requestId: requestId,
            expectedRevision: expectedRevision,
          ),
      sessionUserId: () => widget.accountSession?.userId,
      destinationEpoch: () => _navigationEpoch,
      selectedRequestId: () => _activeRequest?.id,
      discardServerIntent: () => _marketplace.discardReopenIntent(),
    );
    _discoveryBackend = createConfiguredDiscoveryBackend();
    _reviewBackend = createConfiguredReviewBackend();
    if (_discoveryBackend != null) {
      unawaited(_refreshRecommendedLeads());
    }
    _refreshAccountHealth();
    _configureAccountHealthRefresh();
    _chatSafety = createConfiguredChatSafetyCoordinator();
    _marketplace.addListener(_onMarketplaceChanged);
    final repository = _marketplace;
    final requestsRead = repository.isRequestsBacked ? repository.refreshBuyerRequests() : null;
    final meetingsRead = repository.isMeetingsBacked ? repository.refreshMeetings() : null;
    if (repository.isLeadsBacked) unawaited(repository.refreshSellerLeads());
    if (repository.isNotificationsBacked) unawaited(repository.refreshNotifications());

    void loadSecondary() {
      if (!mounted || !identical(_marketplace, repository)) return;
      traceHomeStartup('secondary reads started');
      if (repository.isStoreBacked && !repository.storeLoading && !repository.storeCatalogueLoaded) {
        unawaited(repository.refreshStore());
      }
      if (_discoveryBackend != null) {
        unawaited(_refreshHocatrends());
        unawaited(_refreshDiscoveryOrigin());
      }
      if (repository.isOffersBacked) unawaited(repository.refreshOfferTimezones());
      if (repository.isRequestsBacked && !repository.requestCategoriesLoading) {
        unawaited(repository.refreshRequestCategories());
      }
      if (repository.isNotificationsBacked) unawaited(repository.refreshNotificationPreferences());
    }

    if (homeStartupOptimized && session != null) {
      final firstReads = Future.wait<void>([
        if (sellerOffersRead != null) sellerOffersRead,
        if (requestsRead != null) requestsRead,
        if (meetingsRead != null) meetingsRead,
      ]);
      unawaited(Future.any<void>([
        firstReads.then<void>((_) => traceHomeStartup('primary Home reads finished')),
        Future<void>.delayed(const Duration(milliseconds: 900)),
      ]).then((_) => loadSecondary()));
    } else {
      loadSecondary();
    }
    if (session != null) {
      session.addListener(_onAccountSessionChanged);
      _adoptAccountSession(session, initial: true);
      _restoreInitialPage();
      if (role == UserRole.buyer && kCommercialReadsEnabled) {
        unawaited(_refreshConfirmedBuyerMeetings());
      }
    } else {
      _restoreInitialPage();
    }
  }

  PushInboxRouter? _pushRouter;
  StreamSubscription<PushInboxSignal>? _pushSubscription;

  Future<void> _refreshRecommendedLeads() async {
    final backend = _discoveryBackend;
    if (backend == null) return;
    setState(() {
      _recommendedLeadsLoading = true;
      _recommendedLeadsError = null;
    });
    try {
      final entitlement = await createConfiguredEntitlementBackend()?.loadEntitlement();
      if (!mounted) return;
      if (entitlement?.effectivePlan == PlanCode.free) {
        setState(() { _recommendationsLocked = true; _recommendedLeads = null; });
        return;
      }
      setState(() => _recommendationsLocked = false);
      final view = await backend.loadRecommendedLeads();
      if (mounted) setState(() => _recommendedLeads = view);
    } on StoreBackendException catch (error) {
      if (mounted) setState(() => _recommendedLeadsError = error.message);
    } catch (_) {
      if (mounted) setState(() => _recommendedLeadsError = 'Could not load recommendations.');
    } finally {
      if (mounted) setState(() => _recommendedLeadsLoading = false);
    }
  }

  Timer? _accountHealthTimer;
  bool _accountHealthRefreshing = false;

  void _configureAccountHealthRefresh() {
    _accountHealthTimer?.cancel();
    if (widget.accountSession == null || role != UserRole.seller ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.inactive ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.detached) return;
    _accountHealthTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) unawaited(_refreshAccountHealth(silent: true));
    });
  }

  Future<void> _refreshAccountHealth({bool silent = false}) async {
    if (_accountHealthRefreshing) return;
    final trust = createConfiguredTrustBackend(
      enabled: kTrustReviewEnabled || hocalistLocalWebTest,
    );
    if (trust == null) return;
    final userId = widget.accountSession?.userId;
    _accountHealthRefreshing = true;
    setState(() {
      if (!silent || _accountHealth == null) _accountHealthLoading = true;
      _accountHealthError = null;
    });
    try {
      final status = await trust.loadStatus();
      if (!mounted || widget.accountSession?.userId != userId) return;
      setState(() {
        _accountHealth = SellerAccountHealthView(
          emailVerified: status.emailVerified,
          phoneVerified: status.phoneVerified,
          reviewStatus: status.reviewStatus,
          conductScore: status.conductScore,
          confirmedIncidents: status.confirmedIncidents,
          restrictions: status.restrictions
              .map(
                (row) => SellerHealthRestriction(
                  id: row.id,
                  scope: row.scope,
                  reason: row.reason,
                  appealId: row.appealId,
                  appealStatus: row.appealStatus,
                ),
              )
              .toList(growable: false),
        );
      });
    } on TrustUnavailableException catch (error) {
      if (mounted && widget.accountSession?.userId == userId) {
        setState(() => _accountHealthError = error.message);
      }
    } finally {
      _accountHealthRefreshing = false;
      if (mounted && widget.accountSession?.userId == userId) {
        setState(() => _accountHealthLoading = false);
      }
    }
  }

  Future<void> _refreshHocatrends({bool background = false}) async {
    final backend = _discoveryBackend;
    if (backend == null || _hocatrendsRefreshing) return;
    final userId = widget.accountSession?.userId;
    bool current() => mounted && userId == widget.accountSession?.userId;
    _hocatrendsRefreshing = true;
    if (!background || _hocatrends == null && _hocatrendsError == null) {
      setState(() {
        _hocatrendsLoading = true;
        _hocatrendsError = null;
      });
    }
    try {
      final projection = await backend.loadTrends();
      if (current()) setState(() {
        _hocatrends = projection;
        _hocatrendsError = null;
      });
    } on StoreBackendException catch (error) {
      if (current() && (!background || _hocatrends == null)) {
        setState(() => _hocatrendsError = error.message);
      }
    } finally {
      _hocatrendsRefreshing = false;
      if (current() && _hocatrendsLoading) setState(() => _hocatrendsLoading = false);
    }
  }

  Future<void> _refreshConfirmedMeetings() async {
    if (role != UserRole.seller) return;
    final repository = _marketplace;
    final user = widget.accountSession?.userId;
    final backend =
        _discoveryBackend ??
        createConfiguredDiscoveryBackend(enabled: kCommercialReadsEnabled);
    if (backend == null) return;
    try {
      final ids = await backend.loadConfirmedMeetingIds();
      if (mounted && role == UserRole.seller && identical(repository, _marketplace) &&
          user == widget.accountSession?.userId) {
        setState(() => _confirmedMeetingIds = ids);
      }
    } on StoreBackendException {
      // A missing outcome projection keeps the completed tab honestly empty.
    }
  }

  Future<SellerHomeSummaryView> _loadSellerHomeSummary() async {
    final backend=createConfiguredCommercialWalletBackend();
    if (backend is! CommercialSellerHomeBackend) throw const CommercialUnavailableException('Seller totals are unavailable.');
    return (backend as CommercialSellerHomeBackend).loadSellerHomeSummary();
  }

  Future<PlanCode?> _loadSellerHomePlan() async {
    final view = await createConfiguredEntitlementBackend()?.loadEntitlement();
    return view?.effectivePlan;
  }

  Future<void> _refreshConfirmedBuyerMeetings({bool background = false}) async {
    final session = widget.accountSession;
    if (role != UserRole.buyer || session == null || !kCommercialReadsEnabled) {
      return;
    }
    final backend = createConfiguredCommercialWalletBackend();
    if (backend == null) return;
    final userId = session.userId;
    if (!background) setState(() {
      _buyerCompletionLoading = true;
      _buyerCompletionError = null;
    });
    try {
      final confirmed = <String>{};
      DateTime? beforeTime;
      String? beforeId;
      // Exhaust the authorized 25-row pages before labelling a meeting
      // upcoming. A partial read could show a completed purchase here again.
      for (var page = 0; page < 20; page++) {
        final rows = await backend.loadSaleHistory(
          beforeTime: beforeTime,
          beforeId: beforeId,
        );
        if (!mounted || widget.accountSession?.userId != userId) return;
        for (final row in rows) {
          final detail =
              _confirmedPurchaseDetails[row.id] ??
              await backend.loadSaleDetail(row.id);
          if (!mounted || widget.accountSession?.userId != userId) return;
          _confirmedPurchaseDetails[row.id] = detail;
          confirmed.add(detail.meetingId);
        }
        if (rows.length < 25) {
          final currentMeeting = _marketplace.meetingDetail;
          final newlyCompletedOpenMeeting = currentMeeting != null &&
              confirmed.contains(currentMeeting.meetingId) &&
              !_confirmedPurchaseMeetings.contains(currentMeeting.meetingId);
          setState(() {
            _confirmedPurchaseMeetings.addAll(confirmed);
            _buyerCompletionLoading = false;
          });
          if (newlyCompletedOpenMeeting) {
            unawaited(_refreshMeetingReviewEligibility(
              currentMeeting.meetingId, currentMeeting.requestId,
            ));
          }
          return;
        }
        beforeTime = rows.last.confirmedAt;
        beforeId = rows.last.id;
      }
      throw StateError('Purchase history exceeded the bounded read.');
    } catch (_) {
      if (mounted && widget.accountSession?.userId == userId) {
        setState(() {
          _buyerCompletionLoading = false;
          _buyerCompletionError = 'Could not verify completed meetings. Retry.';
        });
      }
    }
  }

  Future<PlaceDetails> _resolveSearchPlace(String query) async {
    final places = _placesRepository;
    if (places == null) throw StateError('Location search unavailable');
    final identity = widget.accountSession?.userId;
    final session = PlacesSession.start();
    final options = await places.search(input: query, session: session);
    if (!mounted || identity != widget.accountSession?.userId || options.isEmpty) throw StateError('No matching place');
    String normalized(String value) => value.toLowerCase().replaceAll(', usa', '').replaceAll(RegExp(r'[^a-z0-9]'), '');
    final exact = options.where((option) => normalized(option.label) == normalized(query)).toList();
    final selected = exact.length == 1 ? exact.single : options.length == 1 ? options.single : null;
    if (selected == null) throw StateError('Choose a place from the suggestions');
    return places.resolve(placeId: selected.placeId, session: session);
  }

  PlacesSession? _discoveryPlacesSession;
  SellerSearchLocation? _searchLocation;
  String? _searchLocationIdentity;
  SellerSearchLocation get _sellerSearchLocation {
    final identity = widget.accountSession?.userId;
    if (_searchLocation == null || _searchLocationIdentity != identity) {
      _searchLocationIdentity = identity;
      _discoveryPlacesSession = null;
      _searchLocation = SellerSearchLocation(
        loadOrigin: () => _discoveryBackend!.loadOrigin(),
        readDefault: () => _sharedBusinessBackend.searchDefault(widget.accountSession?.profile?.serviceRadiusMiles ?? 25),
        persist: (input, key) {
          if (widget.accountSession?.userId != identity) throw StateError('Account changed');
          return _discoveryBackend!.setOrigin(input: input, operationKey: key);
        },
        resolve: (query) async {
          final place = await _resolveSearchPlace(query);
          return SellerDiscoveryOriginInput(areaLabel: place.address,
            latitude: place.latitude, longitude: place.longitude);
        },
      );
    }
    return _searchLocation!;
  }

  Future<void> _refreshDiscoveryOrigin() async {
    final backend = _discoveryBackend;
    final identity=widget.accountSession?.userId;
    if (backend == null) return;
    setState(() => _discoveryOriginLoading = true);
    try {
      final origin = await _sellerSearchLocation.load();
      if (mounted && widget.accountSession?.userId==identity) setState(() => _discoveryOrigin = origin);
    } catch (_) {
      // The editor stays available and will surface its own save errors.
    } finally {
      if (mounted) setState(() => _discoveryOriginLoading = false);
    }
  }

  Future<void> _openTopicSellers(String topicId, {bool navigate = true}) async {
    final backend = _discoveryBackend;
    final generation = ++_topicSellersGeneration;
    final userId = widget.accountSession?.userId;
    bool current() => mounted && generation == _topicSellersGeneration &&
        widget.accountSession?.userId == userId;
    setState(() {
      _selectedTopicId = topicId;
      _topicSellerResults = null;
      _topicSellersError = null;
    });
    if (navigate) go(AppPage.hocatrendsSellers);
    if (backend == null) return;
    setState(() => _topicSellersLoading = true);
    try {
      final results = await backend.loadTopicSellers(topicId);
      if (current()) setState(() => _topicSellerResults = results);
    } on StoreBackendException catch (error) {
      if (current()) setState(() => _topicSellersError = error.message);
    } catch (_) {
      if (current()) {
        setState(() => _topicSellersError = 'Could not load sellers. Please try again.');
      }
    } finally {
      if (current()) setState(() => _topicSellersLoading = false);
    }
  }

  Future<void> _loadSellerReputation(String sellerProfileId) async {
    final backend = _reviewBackend;
    if (backend == null) return;
    final generation = ++_sellerReputationGeneration;
    final userId = widget.accountSession?.userId;
    bool current() =>
        mounted &&
        generation == _sellerReputationGeneration &&
        userId == widget.accountSession?.userId;
    setState(() {
      _sellerReputationFor = sellerProfileId;
      _sellerReputation = null;
      _sellerReputationError = null;
      _sellerReputationLoading = true;
    });
    try {
      final reputation = await backend.loadReputation(sellerProfileId);
      if (current()) setState(() => _sellerReputation = reputation);
    } on StoreBackendException catch (error) {
      if (current()) setState(() => _sellerReputationError = error.message);
    } finally {
      if (current()) setState(() => _sellerReputationLoading = false);
    }
  }

  Future<void> _reopenCurrentRequest() async {
    final request = _currentBuyerRequest;
    if (request == null) return;
    final outcome = await _reopenFlow.reopenRequest(
      requestId: request.id,
      expectedRevision: request.stamp.revision,
    );
    if (!mounted) return;
    // Only a confirmed, still-current result may adopt the record and navigate.
    // The page-feedback mapping keeps stale failures, replaced accounts and
    // current failures silent; failures render the coordinator's error state.
    if (reopenPageMayAdopt(outcome)) {
      final adopted = outcome as ReopenFlowAdopted;
      setState(() {
        _activeRequest = adopted.request;
        requestTitle = adopted.request.draft.title;
        requestBudget = _formatRequestBudget(adopted.request.draft);
        offerSelected = false;
        meetingConfirmed = false;
        dealFailed = true;
        requestReopened = true;
      });
      _saveSession();
      resetTo(AppPage.buyerRequestDetail);
    }
    final feedback = reopenPageFeedback(outcome);
    if (feedback != null) showMessage(feedback);
  }

  void _discardReopenIntent() {
    _reopenFlow.discard();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enableDefaultPush();
    final push = PushServiceScope.read(context);
    if (_pushRouter != null || push == null) {
      return;
    }
    _pushRouter = PushInboxRouter(
      identity: () => widget.accountSession?.phase == AccountAccessPhase.active
          ? widget.accountSession?.userId
          : null,
      canOpen: _canOpenNotification,
      onForegroundSafety: (item) {
        if (!mounted ||
            NotificationDestination.fromInbox(item)?.kind != NotificationDestinationKind.safetyAlert) return;
        final host = appNavigatorKey.currentContext;
        if (host == null) return;
        final messenger = ScaffoldMessenger.maybeOf(host);
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(SnackBar(
          content: const Text('Hocalist safety alert'),
          duration: const Duration(seconds: 20),
          action: SnackBarAction(
            label: 'View alert',
            onPressed: () => unawaited(_pushRouter!.receive(PushInboxSignal(item.id, opened: true))),
          ),
        ));
      },
      lookup: (id) async {
        final row = await push.fetchNotification(id);
        return row == null ? null : decodeNotificationItemJson(row, 'push');
      },
      refresh: () => _marketplace.refreshNotifications(),
      open: (item) async {
        await _openNotification(item);
        if (mounted) await _marketplace.markNotificationRead(item.id);
      },
      unavailable: () {
        if (mounted) {
          showMessage(
            'This notification is unavailable. Open your inbox to check its details.',
          );
        }
      },
    );
    _pushSubscription = push.signals.listen((signal) {
      unawaited(_pushRouter!.receive(signal));
    });
    // A cold-start tap that arrived before authentication is replayed now and
    // whenever the account session becomes active.
    unawaited(_pushRouter!.onAuthenticated());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(push.start().catchError((Object _) {}));
    });
  }

  /// Real Store backend when a configured Supabase seller session exists.
  /// Returns null in prototype mode or for a buyer identity.
  MarketplaceStoreBackend? _createStoreBackend(
    HocalistAccountController? session,
  ) {
    final userId = session?.userId;
    if (session == null ||
        userId == null ||
        session.selectedRole != HocalistRole.seller) {
      return null;
    }
    return createConfiguredMarketplaceStoreBackend(sellerUserId: userId);
  }

  /// Real leads backend for the same seller-session conditions.
  MarketplaceLeadsBackend? _createLeadsBackend(
    HocalistAccountController? session,
  ) {
    final userId = session?.userId;
    if (session == null ||
        userId == null ||
        session.selectedRole != HocalistRole.seller) {
      return null;
    }
    return createConfiguredMarketplaceLeadsBackend(sellerUserId: userId);
  }

  /// Real offers backend for the same seller-session conditions.
  MarketplaceOffersBackend? _createOffersBackend(
    HocalistAccountController? session,
  ) {
    if (session == null || session.selectedRole != HocalistRole.seller) {
      return null;
    }
    return createConfiguredMarketplaceOffersBackend();
  }

  /// Real requests backend when a configured buyer session exists.
  MarketplaceRequestsBackend? _createRequestsBackend(
    HocalistAccountController? session,
  ) {
    final userId = session?.userId;
    if (session == null ||
        userId == null ||
        session.selectedRole != HocalistRole.buyer) {
      return null;
    }
    return createConfiguredMarketplaceRequestsBackend(buyerUserId: userId);
  }

  /// Real buyer offers backend when a configured buyer session exists.
  MarketplaceBuyerOffersBackend? _createBuyerOffersBackend(
    HocalistAccountController? session,
  ) {
    if (session == null || session.selectedRole != HocalistRole.buyer) {
      return null;
    }
    return createConfiguredMarketplaceBuyerOffersBackend();
  }

  /// Real chat backend for any configured session with an identity.
  MarketplaceChatBackend? _createChatBackend(
    HocalistAccountController? session,
  ) {
    final userId = session?.userId;
    if (session == null || userId == null) return null;
    return createConfiguredMarketplaceChatBackend(userId: userId);
  }

  /// Chat block/unblock and server-side search for the active conversation.
  /// Null in prototype mode; the widgets keep their local behavior then.
  ChatSafetyCoordinator? _chatSafety;
  ConversationBlockState? _conversationBlockState;
  String? _conversationBlockConversationId;
  String? _conversationBlockLoadingFor;
  bool _blockWritePending = false;
  bool _conversationHadReadError = false;

  void _scheduleMeetingExpiry() {
    _meetingExpiryTimer?.cancel();
    final now = DateTime.now();
    DateTime? next;
    for (final meeting in _marketplace.meetings) {
      final expires = meeting.meetingExpiresAt;
      if (!meeting.hasAcceptedSchedule || !meeting.isUpcomingAt(now) ||
          expires == null || !expires.isAfter(now)) continue;
      if (next == null || expires.isBefore(next)) next = expires;
    }
    if (next == null) return;
    _meetingExpiryTimer = Timer(next.difference(now), () {
      if (!mounted) return;
      setState(_scheduleMeetingExpiry);
      if (page == AppPage.buyerChat || page == AppPage.sellerConversation) {
        unawaited(_refreshVisibleConversation());
      }
    });
  }

  void _onMarketplaceChanged() {
    _scheduleMeetingExpiry();
    _recordHomeSnapshot();
    _syncChatLiveConversation();
    final active = _marketplace.activeConversationId;
    final readFailed = _marketplace.chatMessagesError != null;
    final readRecovered = _conversationHadReadError && !readFailed;
    _conversationHadReadError = readFailed;
    if (active != null &&
        (readFailed || readRecovered) &&
        active != _conversationBlockLoadingFor) {
      unawaited(_loadConversationBlockState(active));
    }
    if (active == _conversationBlockConversationId ||
        active == _conversationBlockLoadingFor) {
      return;
    }
    _conversationBlockState = null;
    _conversationBlockConversationId = active;
    if (active != null) unawaited(_loadConversationBlockState(active));
  }

  Future<void> _loadConversationBlockState(String conversationId) async {
    final safety = _chatSafety;
    if (safety == null) return;
    _conversationBlockLoadingFor = conversationId;
    try {
      final state = await safety.loadBlockState(conversationId);
      if (!mounted ||
          _chatSafety != safety ||
          _marketplace.activeConversationId != conversationId) {
        return;
      }
      setState(() {
        _conversationBlockState = state;
        _conversationBlockConversationId = conversationId;
      });
    } finally {
      if (_conversationBlockLoadingFor == conversationId) {
        _conversationBlockLoadingFor = null;
      }
    }
  }

  /// Loads the participant meetings for the open conversation and projects
  /// them onto the approved Active Deals cards. No deal is invented: a missing
  /// offer summary keeps an honest unavailable label, and an empty result is
  /// rendered as "no active deals".
  void _scheduleConversationDealsLoad({bool force = false}) {
    if (widget.accountSession == null || !_marketplace.isMeetingsBacked) return;
    final conversationId = _marketplace.activeConversationId;
    if (conversationId == null) return;
    if (!force && _conversationDealsFor == conversationId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadConversationDeals(force: force));
    });
  }

  Future<void> _loadConversationDeals({bool force = false, bool background = false}) async {
    if (!_marketplace.isMeetingsBacked) return;
    final conversationId = _marketplace.activeConversationId;
    if (conversationId == null) return;
    if (background && _conversationDealsRefreshing) return;
    final quiet = background && _conversationDealsFor == conversationId && _conversationDeals != null;
    if (!force &&
        _conversationDealsFor == conversationId &&
        (_conversationDealsLoading || (_conversationDeals != null &&
          (_marketplace.activeChatOfferId==null || [...?_conversationDeals,...?_previousConversationDeals].any((d)=>d.offerId==_marketplace.activeChatOfferId))))) {
      return;
    }
    final generation = ++_conversationDealsGeneration;
    _conversationDealsRefreshing = true;
    setState(() {
      if (_conversationDealsFor != conversationId) {
        _selectedConversationDealId =
            _marketplace.activeChatOfferId ?? (_selectedMeetingOffer?.conversationId == conversationId
            ? _selectedMeetingOffer!.offer.id
            : role == UserRole.buyer &&
                  _selectedBuyerOffer?.conversationId == conversationId
            ? _selectedBuyerOffer!.offerId
            : role == UserRole.seller &&
                  _selectedSellerOffer?.conversationId == conversationId
            ? _selectedSellerOffer!.offerId
            : null);
        _conversationDeals = null;
        _previousConversationDeals = null;
        _conversationMeetingRecords = [];
        _conversationOfferRecords = [];
      }
      _conversationDealsFor = conversationId;
      if (!quiet) {
        _conversationDealsLoading = true;
        _conversationDealsTruncated = false;
        _conversationDealsError = null;
      }
      // Keep the last verified cards visible during a background refresh.
    });
    try {
      // Direct entry from an accepted offer or meeting may bypass the inbox.
      // Load the participant projection before exposing names/profile actions.
      await _marketplace.refreshChatInbox(background: quiet);
      if (!mounted ||
          generation != _conversationDealsGeneration ||
          _marketplace.activeConversationId != conversationId) {
        return;
      }
      final summary = _marketplace.chatInbox
          .where((row) => row.conversation.id == conversationId)
          .firstOrNull;
      if (summary != null) {
        setState(
          () => _chatCounterpart = (
            name: summary.counterpartDisplayName,
            profileId: summary.counterpartProfileId,
          ),
        );
      }
      final result = await collectConversationMeetings(
        _marketplace,
        conversationId: conversationId,
      );
      final offerRead = await createMarketplaceDataAdapter(
        client: Supabase.instance.client,
      ).fetchConversationDeals(conversationId);
      if (offerRead.isFailure) {
        throw StateError('conversation_deals_unavailable');
      }
      final selectedOffers = offerRead.valueOrNull!.items;
      if (!mounted ||
          _conversationDealsFor != conversationId ||
          generation != _conversationDealsGeneration) {
        return;
      }
      Set<String>? completed;
      String? completionError;
      if (kCommercialReadsEnabled) {
        try {
          if (role == UserRole.buyer) {
            await _refreshConfirmedBuyerMeetings();
            if (_buyerCompletionError != null) {
              throw StateError('Completion read failed');
            }
            completed = Set.of(_confirmedPurchaseMeetings);
          } else {
            final backend =
                _discoveryBackend ??
                createConfiguredDiscoveryBackend(enabled: true);
            if (backend == null) {
              throw StateError('Completion read unavailable');
            }
            completed = await backend.loadConfirmedMeetingIds();
          }
        } catch (_) {
          completionError =
              'Purchase history could not be verified. These meeting records may include completed deals. Please try again.';
        }
      }
      if (!mounted ||
          _conversationDealsFor != conversationId ||
          generation != _conversationDealsGeneration) {
        return;
      }
      final closedRequests = {for (final offer in selectedOffers) if (offer.requestClosed) offer.requestId};
      final meetings = newestConversationMeetings(result.matches, [
        ..._conversationMeetingRecords,
        ..._marketplace.meetings,
      ]);
      final groups = ConversationDealGroups(meetings, completed, closedRequests: closedRequests);
      setState(() {
        _conversationMeetingRecords = meetings;
        _conversationOfferRecords = selectedOffers;
        _conversationDealsError = _marketplace.meetingsError ?? completionError;
        _conversationDealsTruncated = result.truncated;
        _conversationDeals = groups.active
            .map((meeting) => _dealViewFor(meeting))
            .toList(growable: false);
        _conversationDeals = [
          ...?_conversationDeals,
          for (final offer in selectedOffers)
            if (!offer.requestClosed && offer.status == OfferStatus.selected &&
                !meetings.any((meeting) => meeting.offerId == offer.id))
              ApprovedDealView.fromSelectedOffer(
                offer,
                buyer: role == UserRole.buyer,
              ),
        ];
        _previousConversationDeals = groups.previous
            ?.map(
              (meeting) => _dealViewFor(
                meeting,
                completed: completed?.contains(meeting.meetingId) ?? false,
                closed: closedRequests.contains(meeting.requestId),
              ),
            )
            .toList(growable: false);
        _previousConversationDeals = [
          ...?_previousConversationDeals,
          for (final offer in selectedOffers)
            if ((offer.requestClosed || offer.status != OfferStatus.selected) &&
                !meetings.any((meeting) => meeting.offerId == offer.id))
              ApprovedDealView.fromSelectedOffer(offer, buyer: role == UserRole.buyer),
        ];
        // Make the initial displayed deal explicit. Otherwise a restored chat
        // keeps a null selection and silently switches to the next active deal
        // as soon as its first deal completes.
        if (_marketplace.activeChatEnquiryId == null && _selectedConversationDealId == null) {
          final initialDeal = _conversationDeals?.firstOrNull ?? _previousConversationDeals?.firstOrNull;
          if (initialDeal != null) _selectedConversationDealId = initialDeal.offerId ?? initialDeal.id;
        }
      });
      if(_selectedConversationDeal?.offerId!=null) await _marketplace.selectChatDeal(_selectedConversationDeal!.offerId);
    } catch (_) {
      if (mounted &&
          _conversationDealsFor == conversationId &&
          generation == _conversationDealsGeneration) {
        if (!quiet) setState(
          () => _conversationDealsError =
              'Could not verify conversation deals. Retry.',
        );
      }
    } finally {
      if (mounted &&
          _conversationDealsFor == conversationId &&
          generation == _conversationDealsGeneration) {
        _conversationDealsRefreshing = false;
        if (_conversationDealsLoading) setState(() => _conversationDealsLoading = false);
      }
    }
  }

  Future<void> _openConversationDeal(String id) async {
    final deal = <ApprovedDealView>[
      ...?_conversationDeals,
      ...?_previousConversationDeals,
    ].where((row) => row.id == id).firstOrNull;
    if (role == UserRole.seller && deal != null) _selectConversationDeal(id);
    if (deal?.completed == true &&
        role == UserRole.buyer &&
        _reviewBackend != null) {
      final purchase = _confirmedPurchaseDetails.values
          .where((row) => row.meetingId == id)
          .firstOrNull;
      if (purchase != null) {
        _reviewRequestId = purchase.requestId;
        _reviewPurchase = purchase;
        go(AppPage.buyerReview);
        return;
      }
    }
    if (deal != null && deal.meetingId == null) {
      final offer = _conversationOfferRecords
          .where((o) => o.id == id)
          .firstOrNull;
      if (offer == null) return;
      if (role == UserRole.buyer) {
        _activeRequest = _marketplace.buyerRequests
            .where((request) => request.id == offer.requestId)
            .firstOrNull;
        requestTitle = offer.requestTitle ?? 'Your request';
        _selectedBuyerOffer = BuyerOfferView.fromOffer(offer);
        await _showBuyerDealTerms(offer);
      } else {
        await _showSellerDealTerms(offer);
      }
      return;
    }
    await _openMeetingById(id);
    if (mounted && role == UserRole.seller && deal?.completed == true &&
        page == AppPage.meetingDetails && _marketplace.meetingDetail?.meetingId == id) {
      await _reviewMeetingBuyer();
    }
  }

  ApprovedDealView? get _nextConversationDeal =>
      _selectedConversationDeal ?? _previousConversationDeals?.firstOrNull;

  Future<void> _openNextConversationAction() async {
    final deal = _nextConversationDeal;
    if (deal != null) {
      await _openConversationDeal(deal.id);
    } else {
      await _openConversationMeeting();
    }
  }

  bool get _conversationMeetingConfirmed => _marketplace.isMeetingsBacked
      ? (_conversationDeals?.any((deal) => deal.meetingAccepted) ?? false)
      : meetingConfirmed;

  List<ChatMeetupProposal> get _chatMeetupProposals {
    final viewer = widget.accountSession?.userId;
    if (viewer == null || _conversationDealsError != null ||
        _marketplace.activeChatEnquiryId != null ||
        _conversationDealsFor != _marketplace.activeConversationId) {
      return const [];
    }
    final active = {for (final deal in _conversationDeals ?? <ApprovedDealView>[]) deal.id: deal};
    return [
      for (final meeting in _conversationMeetingRecords)
        if (active.containsKey(meeting.meetingId) &&
            (viewer == meeting.buyerUserId || viewer == meeting.sellerUserId) &&
            meeting.purchaseSelected && !meeting.isCancelled &&
            meeting.pendingSchedule?.proposedByUserId ==
                (viewer == meeting.buyerUserId ? meeting.sellerUserId : meeting.buyerUserId))
          (meeting: meeting, title: active[meeting.meetingId]!.title),
    ];
  }

  Offer? _activeChatPriceOffer(String offerId) {
    if (_marketplace.activeChatEnquiryId != null ||
        _conversationDealsFor != _marketplace.activeConversationId ||
        _conversationDeals?.any((row) => row.offerId == offerId) != true) {
      return null;
    }
    return _conversationOfferRecords.where((offer) =>
        offer.id == offerId && !offer.requestClosed &&
        offer.status == OfferStatus.selected && offer.acceptedRevision != null &&
        offer.conversationId == _marketplace.activeConversationId).firstOrNull;
  }

  List<ChatPriceProposal> get _chatPriceProposals {
    final viewer = widget.accountSession?.userId;
    if (viewer == null || _activeBlockState?.canMessage == false) return const [];
    return [
      for (final offer in _conversationOfferRecords)
        if (_activeChatPriceOffer(offer.id) != null &&
            offer.latestRevision.status == OfferRevisionStatus.proposed)
          (
            offerId: offer.id,
            revisionId: offer.latestRevision.id,
            title: offer.requestTitle ?? 'this deal',
            currentPrice: BuyerOfferView.formatOfferPrice(offer.acceptedRevision!.terms.price),
            proposedPrice: BuyerOfferView.formatOfferPrice(offer.latestRevision.terms.price),
            incoming: offer.latestRevision.proposedByUserId != viewer,
          ),
    ];
  }

  Future<String?> _saveChatPrice({
    required Offer offer,
    required String key,
    int? priceMinor,
    String? proposalId,
    bool? accept,
  }) async {
    final viewer = widget.accountSession?.userId;
    final repository = _marketplace;
    final epoch = _navigationEpoch;
    bool current() => mounted && identical(repository, _marketplace) &&
        widget.accountSession?.userId == viewer && epoch == _navigationEpoch &&
        repository.activeConversationId == offer.conversationId &&
        (page == AppPage.buyerChat || page == AppPage.sellerConversation);
    if (!current()) return 'Reopen this conversation to continue.';
    final result = await createMarketplaceDataAdapter(client: Supabase.instance.client)
        .changeDealPrice(offerId: offer.id, expectedRevision: offer.stamp.revision,
          key: key, priceMinor: priceMinor, proposalId: proposalId, accept: accept);
    if (current()) await _loadConversationDeals(force: true);
    final error = result.errorOrNull;
    if (error == null) return null;
    if (error is ConflictError) {
      return error.conflictCode.startsWith('price_')
          ? error.debugMessage
          : 'This deal changed. Reopen the proposal to review the latest price.';
    }
    return switch (error.kind) {
      RepositoryFailureKind.permissionDenied => 'You cannot change this price.',
      RepositoryFailureKind.validation => 'Check the proposed price and try again.',
      _ => 'The price change could not be confirmed. Retry to check safely.',
    };
  }

  Future<void> _openChatPriceEditor(String offerId) async {
    final offer = _activeChatPriceOffer(offerId);
    final current = offer?.acceptedRevision?.terms.price;
    final host = appNavigatorKey.currentContext;
    if (host == null || offer == null || current == null ||
        offer.latestRevision.status == OfferRevisionStatus.proposed) return;
    final sent = await showDialog<bool>(
      context: host,
      barrierDismissible: false,
      animationStyle: HocalistMotion.dialogStyle(host),
      builder: (_) => ChatPriceEditor(
        seller: role == UserRole.seller,
        title: offer.requestTitle ?? 'This deal',
        currentPrice: BuyerOfferView.formatOfferPrice(current),
        currentMinor: current.minorUnits,
        submit: (minor, key) => _saveChatPrice(offer: offer, priceMinor: minor, key: key),
      ),
    );
    if (sent == true && mounted) {
      showMessage('Price proposal sent. Waiting for the other person to respond.');
    }
  }

  Future<String?> _respondToChatPrice(ChatPriceProposal proposal, bool accept) async {
    final offer = _activeChatPriceOffer(proposal.offerId);
    if (offer == null || offer.latestRevision.id != proposal.revisionId ||
        offer.latestRevision.status != OfferRevisionStatus.proposed ||
        offer.latestRevision.proposedByUserId == widget.accountSession?.userId) {
      return 'This price proposal changed or was already answered.';
    }
    final error = await _saveChatPrice(
      offer: offer, proposalId: proposal.revisionId, accept: accept,
      key: 'respond-chat-price-${proposal.revisionId}-$accept',
    );
    if (error == null && mounted) {
      showMessage(accept ? 'New price confirmed.' : 'Price change declined. The current price stays in place.');
    }
    return error;
  }

  void _adoptConversationMeeting(MeetingView meeting) {
    if (!mounted || _conversationDealsFor != meeting.conversationId ||
        !meeting.matchesParticipantRole(widget.accountSession?.userId, seller: role == UserRole.seller)) {
      return;
    }
    final cached = _conversationMeetingRecords.where((row) => row.meetingId == meeting.meetingId).firstOrNull;
    if (cached != null && cached.revision > meeting.revision) return;
    setState(() {
      ++_conversationDealsGeneration;
      _conversationDealsLoading = false;
      _conversationDealsRefreshing = false;
      _conversationMeetingRecords = [
        meeting,
        ..._conversationMeetingRecords.where(
          (m) => m.meetingId != meeting.meetingId,
        ),
      ];
      final row = _dealViewFor(meeting);
      final rows = List<ApprovedDealView>.of(_conversationDeals ?? []);
      final index = rows.indexWhere(
        (d) => d.id == meeting.meetingId || d.offerId == meeting.offerId,
      );
      if (index < 0) {
        rows.add(row);
      } else {
        rows[index] = row;
      }
      _conversationDeals = rows;
      _conversationDealsError = null;
    });
  }

  ApprovedDealView _dealViewFor(MeetingView meeting, {
    bool completed = false, bool closed = false, BuyerOfferView? buyerHomeOffer,
  }) {
    final summary = meeting.offerSummary;
    final accepted = meeting.acceptedSchedule;
    final pending = meeting.pendingSchedule;
    final schedule = accepted ?? (buyerHomeOffer == null ? pending : null);
    final pendingStatus = pending?.proposedByUserId == widget.accountSession?.userId
        ? (role == UserRole.buyer ? 'Waiting for seller' : 'Waiting for buyer')
        : 'Your response needed';
    final (statusLabel, statusTone) = completed
        ? ('Purchase completed', BuyerNoticeTone.success)
        : closed ? ('Request closed', BuyerNoticeTone.neutral)
        : meeting.isCancelled
        ? ('Cancelled', BuyerNoticeTone.error)
        : pending != null && accepted != null
        ? (pendingStatus, BuyerNoticeTone.warning)
        : pending != null
        ? (
            pendingStatus,
            BuyerNoticeTone.warning,
          )
        : meeting.latestProposalDeclined
        ? (accepted != null ? 'Change declined · original meetup kept' : 'Meetup proposal declined', BuyerNoticeTone.warning)
        : accepted != null
        ? ('Meeting set', BuyerNoticeTone.success)
        : ('Offer accepted', BuyerNoticeTone.brand);
    return ApprovedDealView(
      meetingId: meeting.meetingId,
      offerId: meeting.offerId,
      title: buyerHomeOffer?.requestTitle ?? summary?.title ?? 'Deal terms unavailable',
      priceLabel: buyerHomeOffer?.priceLabel ?? summary?.priceLabel ?? 'Price unavailable',
      statusLabel: statusLabel,
      statusTone: statusTone,
      scheduleLabel: schedule == null
          ? buyerHomeOffer?.meetingLabel
          : '${schedule.date} ${schedule.startTime}',
      zoneLabel: schedule?.timezoneId,
      placeLabel: schedule?.placeAddress ?? schedule?.placeLabel ?? buyerHomeOffer?.placeLabel,
      pendingLabel: pending == null || pending == accepted
          ? null
          : 'Meetup change proposed: ${pending.date} ${pending.startTime}',
      purchaseSelected: meeting.purchaseSelected,
      completed: completed,
      canSuggestMeetup: meeting.purchaseSelected && !closed && !completed &&
          !meeting.isCancelled && pending == null,
      canShareMeetup: accepted != null && !closed && !completed && !meeting.isCancelled,
      meetingAccepted:
          accepted != null &&
          !meeting.hasPendingSchedule &&
          !meeting.isCancelled &&
          !completed,
      actionLabel: completed
          ? (role == UserRole.buyer
                ? 'View purchase and review'
                : 'Review buyer')
          : meeting.isCancelled
          ? 'View cancelled deal'
          : pending != null
          ? (pending.proposedByUserId == widget.accountSession?.userId
                ? 'View proposal · waiting for acceptance'
                : 'Review and accept meeting')
          : accepted != null
          ? (role == UserRole.buyer
                ? 'View meeting and purchase PIN'
                : 'View meeting and confirm purchase')
          : 'Arrange meeting',
    );
  }

  Future<bool> _setConversationBlocked(bool blocked) async {
    final safety = _chatSafety;
    final conversationId = _marketplace.activeConversationId;
    if (safety == null || conversationId == null || _blockWritePending) {
      return false;
    }
    _blockWritePending = true;
    try {
      final acknowledged = await safety.setBlocked(conversationId, blocked);
      if (!mounted ||
          _marketplace.activeConversationId != conversationId ||
          !acknowledged) {
        return acknowledged;
      }
      final state = await safety.loadBlockState(conversationId);
      if (!mounted || _marketplace.activeConversationId != conversationId) {
        return acknowledged;
      }
      setState(() {
        _conversationBlockState = state;
        _conversationBlockConversationId = conversationId;
      });
      return acknowledged;
    } finally {
      _blockWritePending = false;
    }
  }

  ConversationBlockState? get _activeBlockState =>
      _conversationBlockConversationId == _marketplace.activeConversationId
      ? _conversationBlockState
      : null;

  Future<PageSlice<ChatSearchHit>> _searchChatMessages(
    String query,
    String? cursor,
  ) async {
    final safety = _chatSafety;
    final conversationId = _marketplace.activeConversationId;
    if (safety == null || conversationId == null) {
      throw const ChatSafetyException(
        'unavailable',
        'Search is unavailable right now.',
      );
    }
    return safety.searchMessages(
      conversationId: conversationId,
      query: query,
      cursor: cursor,
    );
  }

  Future<PageSlice<ConversationSummary>> _searchChatConversations(
    String query,
  ) async {
    final safety = _chatSafety;
    if (safety == null) {
      throw const ChatSafetyException(
        'unavailable',
        'Search is unavailable right now.',
      );
    }
    return safety.searchConversations(query: query);
  }

  bool _canOpenNotification(NotificationInboxItem item) {
    if (widget.accountSession?.phase != AccountAccessPhase.active) return false;
    final destination = NotificationDestination.fromInbox(item);
    if (destination == null) return false;
    switch (destination.kind) {
      case NotificationDestinationKind.offer:
        return role == UserRole.seller
            ? _marketplace.isSellerOffersBacked
            : _marketplace.isBuyerOffersBacked;
      case NotificationDestinationKind.chat:
        return _marketplace.isChatBacked;
      case NotificationDestinationKind.meeting:
        return _marketplace.isMeetingsBacked;
      case NotificationDestinationKind.trustedMeetup:
      case NotificationDestinationKind.safetyAlert:
        return _trustedMeetup != null;
      case NotificationDestinationKind.billing:
      case NotificationDestinationKind.account:
      case NotificationDestinationKind.supportCase:
        return true;
      case NotificationDestinationKind.communityPost:
        return _communityFeedEnabled;
    }
  }

  /// Real seller offers backend when a configured seller session exists.
  MarketplaceSellerOffersBackend? _createSellerOffersBackend(
    HocalistAccountController? session,
  ) {
    final userId = session?.userId;
    if (session == null ||
        userId == null ||
        session.selectedRole != HocalistRole.seller) {
      return null;
    }
    return createConfiguredMarketplaceSellerOffersBackend(sellerUserId: userId);
  }

  /// Real notification backend for any configured session with an identity.
  MarketplaceNotificationsBackend? _createNotificationsBackend(
    HocalistAccountController? session,
  ) {
    if (session?.userId == null) return null;
    return createConfiguredMarketplaceNotificationsBackend();
  }

  /// Real meetings backend for any configured session with an identity.
  MarketplaceMeetingsBackend? _createMeetingsBackend(
    HocalistAccountController? session,
  ) {
    if (session?.userId == null) return null;
    return createConfiguredMarketplaceMeetingsBackend();
  }

  /// Attaches the real marketplace backends when a session becomes a seller
  /// or buyer after the initial build (the app shell is keyed by identity, not
  /// role). Callers are already inside a state update, so this only swaps the
  /// repository.
  void _attachStoreBackendIfNeeded() {
    final session = widget.accountSession;
    final needsSeller =
        session?.selectedRole == HocalistRole.seller &&
        !(_marketplace.isStoreBacked &&
            _marketplace.isLeadsBacked &&
            _marketplace.isOffersBacked &&
            _marketplace.isSellerOffersBacked);
    final needsBuyer =
        session?.selectedRole == HocalistRole.buyer &&
        !(_marketplace.isRequestsBacked && _marketplace.isBuyerOffersBacked);
    final needsChat = session?.userId != null && !_marketplace.isChatBacked;
    if (!needsSeller && !needsBuyer && !needsChat) return;
    final storeBackend = needsSeller ? _createStoreBackend(session) : null;
    final leadsBackend = needsSeller ? _createLeadsBackend(session) : null;
    final offersBackend = needsSeller ? _createOffersBackend(session) : null;
    final requestsBackend = needsBuyer ? _createRequestsBackend(session) : null;
    final buyerOffersBackend = needsBuyer
        ? _createBuyerOffersBackend(session)
        : null;
    final chatBackend = needsChat ? _createChatBackend(session) : null;
    final sellerOffersBackend = needsSeller
        ? _createSellerOffersBackend(session)
        : null;
    final notificationsBackend = needsChat
        ? _createNotificationsBackend(session)
        : null;
    final meetingsBackend = needsChat ? _createMeetingsBackend(session) : null;
    if (storeBackend == null &&
        leadsBackend == null &&
        offersBackend == null &&
        requestsBackend == null &&
        buyerOffersBackend == null &&
        chatBackend == null &&
        sellerOffersBackend == null &&
        notificationsBackend == null &&
        meetingsBackend == null) {
      return;
    }
    final previous = _marketplace;
    previous.removeListener(_onMarketplaceChanged);
    _marketplace = LocalMarketplaceRepository(
      storeBackend: storeBackend,
      leadsBackend: leadsBackend,
      offersBackend: offersBackend,
      requestsBackend: requestsBackend,
      buyerOffersBackend: buyerOffersBackend,
      chatBackend: chatBackend,
      sellerOffersBackend: sellerOffersBackend,
      notificationsBackend: notificationsBackend,
      meetingsBackend: meetingsBackend,
    );
    _marketplace.addListener(_onMarketplaceChanged);
    _configureChatRefresh();
    if (storeBackend != null) unawaited(_marketplace.refreshStore());
    if (leadsBackend != null) unawaited(_marketplace.refreshSellerLeads());
    if (offersBackend != null) {
      unawaited(_marketplace.refreshOfferTimezones());
    }
    if (requestsBackend != null) {
      unawaited(_marketplace.refreshBuyerRequests());
      unawaited(_marketplace.refreshRequestCategories());
    }
    if (buyerOffersBackend != null) {
      final request = _currentBuyerRequest;
      if (request != null) {
        unawaited(_marketplace.refreshBuyerOffers(request.id));
      }
    }
    if (chatBackend != null) {
      unawaited(_marketplace.refreshChatInbox());
    }
    if (notificationsBackend != null) {
      unawaited(_marketplace.refreshNotifications());
      unawaited(_marketplace.refreshNotificationPreferences());
    }
    if (meetingsBackend != null) {
      unawaited(_marketplace.refreshMeetings());
    }
    if (sellerOffersBackend != null) {
      unawaited(_marketplace.refreshSellerOffers());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
  }

  @override
  void dispose() {
    _meetingExpiryTimer?.cancel();
    _meetupSafetyBackend?.dispose();
    _trustedMeetupBackend?.dispose();
    _accountHealthTimer?.cancel();
    _chatRefreshTimer?.cancel();
    _buyerOffersRefreshTimer?.cancel();
    _stopChatLiveUpdates();
    WidgetsBinding.instance.removeObserver(this);
    _pushRouter?.dispose();
    unawaited(_pushSubscription?.cancel());
    widget.accountSession?.removeListener(_onAccountSessionChanged);
    _reopenFlow.dispose();
    _marketplace.removeListener(_onMarketplaceChanged);
    _marketplace.dispose();
    super.dispose();
  }

  bool get _realAccountMode => widget.accountSession != null;

  TrustedMeetup? _trustedMeetupBackend;
  TrustedMeetup? get _trustedMeetup =>
      !trustedMeetupEnabled || widget.accountSession?.phase != AccountAccessPhase.active ||
              widget.accountSession?.userId == null
          ? null
          : _trustedMeetupBackend ??= TrustedMeetup(Supabase.instance.client);

  Future<void> _openTrustedMeetup({String? alert, String? inviter}) async {
    final host = appNavigatorKey.currentContext;
    final trustedMeetup = _trustedMeetup;
    if (host == null || trustedMeetup == null) return;
    await showTrustedMeetup(host, trustedMeetup, alert: alert, inviter: inviter);
  }

  MeetupSafety? _meetupSafetyBackend;
  MeetupSafety? get _meetupSafety =>
      !meetupSafetyEnabled || widget.accountSession?.userId == null
          ? null
          : _meetupSafetyBackend ??= MeetupSafety(Supabase.instance.client);

  Future<bool> _requireMeetupVehicle(String action) async {
    final safety = _meetupSafety;
    if (safety == null) return true;
    final user = widget.accountSession?.userId;
    try {
      final hasVehicle = (await safety.vehicle())?['model_year'] is int;
      if (!mounted || user != widget.accountSession?.userId) return false;
      if (hasVehicle) return true;
      final host = appNavigatorKey.currentContext;
      if (host == null) return false;
      final saved = await showMeetupVehicleEditor(host, safety, requiredFor: action);
      return mounted && saved && user == widget.accountSession?.userId;
    } catch (_) {
      if (mounted) showMessage('Could not check your vehicle details. Try again.');
      return false;
    }
  }

  void _editMeetupVehicle() {
    final safety = _meetupSafety;
    final host = appNavigatorKey.currentContext;
    if (safety != null && host != null) {
      unawaited(showMeetupVehicleEditor(host, safety));
    }
  }

  void _shareTodayMeetup(MeetingView meeting) {
    final safety = _meetupSafety;
    final host = appNavigatorKey.currentContext;
    if (safety != null && host != null && todayConfirmedMeetup([meeting], DateTime.now()) != null) {
      unawaited(showMeetupSharing(host, safety, meeting.meetingId));
    }
  }

  void _openLiveMeetupShares() {
    final safety = _meetupSafety;
    final host = appNavigatorKey.currentContext;
    if (safety != null && host != null) {
      unawaited(showActiveMeetupShares(host, safety));
    }
  }

  Future<Map<String, dynamic>?> _loadTodayMeetupVehicle(MeetingView meeting) async =>
      await _meetupSafety?.counterpartVehicle(meeting.meetingId);

  void _enableDefaultPush() {
    if (widget.accountSession?.phase != AccountAccessPhase.active) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.accountSession?.phase != AccountAccessPhase.active ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      final push = PushServiceScope.read(context);
      if (push != null) unawaited(push.enableByDefault());
    });
  }

  void _onAccountSessionChanged() {
    _enableDefaultPush();
    final session = widget.accountSession;
    if (!mounted || session == null) return;
    if (session.phase != AccountAccessPhase.active) return;
    setState(() => _adoptAccountSession(session));
    final router = _pushRouter;
    if (router != null) unawaited(router.onAuthenticated());
  }

  void _adoptAccountSession(
    HocalistAccountController session, {
    bool initial = false,
  }) {
    unawaited(_loadSavedContactTimezone());
    final wasSeller = role == UserRole.seller;
    role = session.selectedRole == HocalistRole.seller
        ? UserRole.seller
        : UserRole.buyer;
    _configureAccountHealthRefresh();
    authenticated = true;
    if (!initial) {
      _attachStoreBackendIfNeeded();
      _restoreHomeSnapshot();
    }
    if (initial) {
      // A freshly authorized real identity starts on its own dashboard, never
      // on the signed-out welcome page or a previous identity's screen.
      history.clear();
      page = role == UserRole.seller
          ? AppPage.sellerDashboard
          : AppPage.buyerDashboard;
    }
    final displayName = session.profile?.displayName;
    if (displayName != null && displayName.trim().isNotEmpty) {
      if (role == UserRole.buyer) {
        buyerName = displayName;
      } else {
        sellerName = displayName;
      }
    }
    if (role == UserRole.seller &&
        (initial || !wasSeller) &&
        (_discoveryBackend != null || kCommercialReadsEnabled)) {
      unawaited(_refreshConfirmedMeetings());
    }
    unawaited(_loadOwnAvatar());
  }

  /// Loads the selected membership's avatar reference for the photo editors.
  /// Display is best-effort: a failure keeps the approved placeholder and
  /// never blocks the rest of the account screen.
  Future<void> _loadOwnAvatar() async {
    final backend = _profileAvatarBackend;
    final profile = widget.accountSession?.profile;
    if (backend == null || profile == null) return;
    final membershipId = profile.membershipId;
    if (mounted && _profileAvatarMediaId != null) {
      setState(() => _profileAvatarMediaId = null);
    }
    try {
      final reference = await backend.loadMemberAvatar(membershipId);
      if (!mounted ||
          widget.accountSession?.profile?.membershipId != membershipId) {
        return;
      }
      setState(() => _profileAvatarMediaId = reference.imageMediaId);
    } on ProfileAvatarUnavailableException {
      // Keep the placeholder; the editor still works for other fields.
    }
  }

  Future<void> _changeBuyerProfileAvatar(BuyerProfilePhotoAction action) =>
      _changeProfileAvatar(
        role: 'buyer',
        remove: action == BuyerProfilePhotoAction.remove,
        camera: action == BuyerProfilePhotoAction.camera,
      );

  Future<void> _changeSellerProfileAvatar(SellerProfilePhotoAction action) =>
      _changeProfileAvatar(
        role: 'seller',
        remove: action == SellerProfilePhotoAction.remove,
        camera: action == SellerProfilePhotoAction.camera,
      );

  /// Picks or removes a profile photo. Without a deployed avatar backend the
  /// approved prototype acknowledgement (or the honest real-mode notice) is
  /// preserved unchanged.
  Future<void> _changeProfileAvatar({
    required String role,
    required bool remove,
    required bool camera,
  }) async {
    final backend = _profileAvatarBackend;
    final profile = widget.accountSession?.profile;
    final avatarUserId = widget.accountSession?.userId;
    bool currentAvatarSession() =>
        mounted &&
        identical(backend, _profileAvatarBackend) &&
        widget.accountSession?.userId == avatarUserId &&
        widget.accountSession?.profile?.membershipId == profile?.membershipId;
    if (backend == null || profile == null) {
      showMessage(
        _realAccountMode
            ? 'Profile photo changes are not available yet.'
            : remove
            ? 'Profile picture removed.'
            : camera
            ? 'Camera opened.'
            : 'Photo library opened.',
      );
      return;
    }
    if (_profileAvatarBusy) return;
    if (profile.role.name != role) {
      showMessage('Switch to this account role to change its photo.');
      return;
    }
    if (_profileAvatarIntents.containsKey(role) ||
        _profileAvatarUploads.containsKey(role)) {
      showMessage('Retry or discard the earlier photo change first.');
      return;
    }
    if (remove) {
      await _applyProfileAvatar(
        role: role,
        mediaId: null,
        expectedRevision: profile.stamp.revision,
      );
      return;
    }
    final upload = configuredImageUpload('profile');
    if (upload == null) {
      showMessage('Photo upload is unavailable. Try again later.');
      return;
    }
    final XFile? picked;
    try {
      if (camera && kIsWeb) {
        final bytes = await showDialog<Uint8List>(
          context: appNavigatorKey.currentContext!,
          builder: (_) =>
              PhotoCameraPage(seller: role == 'seller', autoStart: true),
        );
        picked = bytes == null
            ? null
            : XFile.fromData(
                bytes,
                mimeType: 'image/jpeg',
                name: 'profile.jpg',
              );
      } else {
        picked = await ImagePicker().pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 85,
        );
      }
    } catch (_) {
      showMessage('The photo picker is unavailable on this device.');
      return;
    }
    if (picked == null || !currentAvatarSession()) return;
    setState(() => _profileAvatarBusy = true);
    try {
      final bytes = preparePrivatePhoto(await picked.readAsBytes());
      if (!currentAvatarSession()) return;
      if (bytes.length > 4 * 1024 * 1024) {
        if (mounted) setState(() => _profileAvatarBusy = false);
        showMessage('Choose a photo smaller than 4 MB.');
        return;
      }
      final uploadKey = newMediaUploadKey();
      _profileAvatarUploads[role] = (
        bytes: bytes,
        key: uploadKey,
        userId: widget.accountSession!.userId!,
        revision: profile.stamp.revision,
      );
      final mediaId = await upload(bytes, uploadKey);
      if (!currentAvatarSession()) {
        if (mounted) setState(() => _profileAvatarBusy = false);
        return;
      }
      _profileAvatarUploads.remove(role);
      await _applyProfileAvatar(
        role: role,
        mediaId: mediaId,
        expectedRevision: profile.stamp.revision,
      );
    } catch (error) {
      if (mounted) setState(() => _profileAvatarBusy = false);
      showMessage(photoUploadFailureMessage(error));
    }
  }

  /// Applies one avatar intent at the carried revision. An uncertain outcome
  /// keeps the same role-scoped operation key so a retry replays the committed
  /// result; a new intent is blocked until the retained one is reconciled.
  Future<void> _applyProfileAvatar({
    required String role,
    required String? mediaId,
    required int expectedRevision,
  }) async {
    final backend = _profileAvatarBackend;
    if (backend == null) return;
    final pending = _profileAvatarIntents[role];
    final matchesPending =
        pending != null &&
        pending.mediaId == mediaId &&
        pending.revision == expectedRevision;
    final key = matchesPending
        ? pending.key
        : LocalMarketplaceRepository.newStoreOperationKey('avatar');
    setState(() {
      _profileAvatarIntents[role] = (
        key: key,
        mediaId: mediaId,
        revision: expectedRevision,
      );
      _profileAvatarBusy = true;
    });
    try {
      final reference = await backend.updateAvatar(
        role: role,
        operationKey: key,
        expectedRevision: expectedRevision,
        mediaId: mediaId,
      );
      if (!mounted) return;
      _profileAvatarIntents.remove(role);
      setState(() {
        _profileAvatarBusy = false;
        _profileAvatarMediaId = reference.imageMediaId;
      });
      showMessage(
        mediaId == null ? 'Profile picture removed.' : 'Profile photo updated.',
      );
      unawaited(widget.accountSession?.refresh() ?? Future<void>.value());
    } on ProfileAvatarConflictException {
      if (!mounted) return;
      _profileAvatarIntents.remove(role);
      setState(() => _profileAvatarBusy = false);
      showMessage(
        'Your profile changed on another device. Loading the saved values.',
      );
      unawaited(widget.accountSession?.refresh() ?? Future<void>.value());
    } on ProfileAvatarUnavailableException catch (error) {
      if (!mounted) return;
      if (!error.outcomeUncertain) _profileAvatarIntents.remove(role);
      setState(() => _profileAvatarBusy = false);
      showMessage(error.message);
    }
  }

  /// Replays the retained avatar intent for [role] without uploading again.
  Future<void> _retryProfileAvatar(String role) async {
    final pendingUpload = _profileAvatarUploads[role];
    if (pendingUpload != null) {
      if (_profileAvatarBusy ||
          widget.accountSession?.userId != pendingUpload.userId ||
          this.role.name != role) {
        return;
      }
      final upload = configuredImageUpload('profile');
      if (upload == null) return;
      setState(() => _profileAvatarBusy = true);
      try {
        final mediaId = await upload(pendingUpload.bytes, pendingUpload.key);
        if (!mounted ||
            widget.accountSession?.userId != pendingUpload.userId ||
            this.role.name != role) {
          return;
        }
        _profileAvatarUploads.remove(role);
        await _applyProfileAvatar(
          role: role,
          mediaId: mediaId,
          expectedRevision: pendingUpload.revision,
        );
      } catch (error) {
        if (mounted) showMessage(photoUploadFailureMessage(error));
      } finally {
        if (mounted) setState(() => _profileAvatarBusy = false);
      }
      return;
    }
    final intent = _profileAvatarIntents[role];
    if (intent == null || _profileAvatarBusy) return;
    await _applyProfileAvatar(
      role: role,
      mediaId: intent.mediaId,
      expectedRevision: intent.revision,
    );
  }

  void _discardProfileAvatar(String role) {
    final upload = _profileAvatarUploads.remove(role);
    final intent = _profileAvatarIntents.remove(role);
    if (upload == null && intent == null) return;
    setState(() => _profileAvatarBusy = false);
    showMessage('Unconfirmed photo change discarded.');
  }

  Future<void> _restoreInitialPage() async {
    try {
      if (widget.accountSession != null) {
        await _restoreDevicePreferences();
      } else {
        await _restoreSession();
      }
    } catch (_) {
      // Unreadable saved navigation falls back to the normal entry page.
    } finally {
      if (mounted) {
        setState(() => _restoringInitialPage = false);
        unawaited(recordFirstSignedInAppOpen());
        if (role == UserRole.buyer) unawaited(_refreshBuyerHomeOffers());
        WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_showSellerMeetingReminder()));
      }
    }
  }

  /// Real mode restores only device-level preferences from local storage;
  /// identity always comes from the provider session.
  Future<void> _restoreDevicePreferences() async {
    final sessionUser = widget.accountSession?.userId;
    final sessionRole = role;
    final payoutReturn = sessionRole == UserRole.buyer &&
        widget.accountSession!.takeBuyerRewardsReturn();
    if (payoutReturn) page = AppPage.buyerRewardsDetail;
    final navigationEpoch = _navigationEpoch;
    final data = await _storage.load();
    if (!mounted) return;
    if (data == null) {
      final devicePreferences = await _storage.loadAccessibility();
      if (mounted) setState(() => accessibilityPreferences = devicePreferences);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    var savedPage = payoutReturn ? AppPage.buyerRewardsDetail.name : prefs.getString(
      'hocalist.navigation.$sessionUser.${sessionRole.name}',
    );
    if (savedPage == AppPage.withdrawal.name && sessionRole == UserRole.buyer) {
      savedPage = AppPage.buyerRewardsDetail.name;
    }
    if (!mounted ||
        widget.accountSession?.userId != sessionUser ||
        role != sessionRole ||
        _navigationEpoch != navigationEpoch) {
      return;
    }
    setState(() {
      darkMode = data.darkMode;
      accessibilityPreferences = data.accessibilityPreferences;
      restoredSession = true;
      final destination = AppPage.values
          .where((p) => p.name == savedPage)
          .firstOrNull;
      if (destination != null &&
          _restorableAccountPages.contains(destination)) {
        page = destination;
      }
    });
    final destination = AppPage.values
        .where((p) => p.name == savedPage)
        .firstOrNull;
    if (destination != null && _restorableAccountPages.contains(destination)) {
      _refreshDestinationData(destination);
    }
    final rawContext = prefs.getString(
      'hocalist.navigation.$sessionUser.${sessionRole.name}.context',
    );
    if (destination == null ||
        rawContext == null ||
        _restorableAccountPages.contains(destination)) {
      return;
    }
    bool current() =>
        mounted &&
        widget.accountSession?.userId == sessionUser &&
        role == sessionRole &&
        _navigationEpoch == navigationEpoch;
    try {
      final context = jsonDecode(rawContext) as Map<String, dynamic>;
      if (context['page'] != savedPage) return;
      final conversationId = context['conversation'] as String?;
      final requestId = context['request'] as String?;
      final offerId = context['offer'] as String?;
      final meetingId = context['meeting'] as String?;
      if ({
            AppPage.buyerChat,
            AppPage.sellerConversation,
            AppPage.buyerPublicProfile,
            AppPage.sellerPublicProfile,
          }.contains(destination) &&
          conversationId != null &&
          !(destination == AppPage.sellerPublicProfile &&
              context['sellerProfileSource'] == 'offer')) {
        await _marketplace.openChatConversation(conversationId,offerId:offerId);
        if (!current() || _marketplace.chatMessagesError != null) return;
        await _marketplace.refreshChatInbox();
        if (!current()) return;
        final summary = _marketplace.chatInbox
            .where((row) => row.conversation.id == conversationId)
            .firstOrNull;
        if (summary != null) {
          final thread = ChatThreadView.fromSummary(
            summary,
            viewerUserId: sessionUser ?? '',
          );
          _chatCounterpart = (
            name: thread.counterpartName,
            profileId: thread.counterpartProfileId,
          );
        }
        setState(() {
          _sellerProfileFromConversation =
              destination == AppPage.sellerPublicProfile;
          page = destination;
        });
        unawaited(_loadConversationDeals(force: true));
      } else if ({
            AppPage.buyerRequestDetail,
            AppPage.offersReceived,
            AppPage.buyerOfferDetail,
            AppPage.sellerPublicProfile,
          }.contains(destination) &&
          requestId != null) {
        await _marketplace.refreshBuyerRequests();
        if (!current()) return;
        final request = _marketplace.buyerRequests
            .where((row) => row.id == requestId)
            .firstOrNull;
        if (request == null) return;
        if (offerId != null || destination == AppPage.offersReceived) {
          await _marketplace.refreshBuyerOffers(requestId);
          if (!current()) return;
        }
        final offer = _marketplace.buyerOffers
            .where((row) => row.id == offerId)
            .firstOrNull;
        if (offerId != null && offer == null) return;
        setState(() {
          _activeRequest = request;
          requestTitle = request.draft.title;
          requestBudget = _formatRequestBudget(request.draft);
          if (offer != null) {
            _selectedBuyerOffer = BuyerOfferView.fromOffer(offer);
          }
          page = destination;
        });
      } else if (destination == AppPage.meetingDetails) {
        if (meetingId == null && _marketplace.isMeetingsBacked) {
          await _marketplace.refreshMeetings();
          if (current()) {
            setState(() => page = destination);
            unawaited(_refreshConfirmedBuyerMeetings());
          }
        } else if (meetingId != null) {
          final meeting = await _marketplace.loadMeeting(meetingId);
          if (current() && meeting != null) setState(() => page = destination);
        }
      }
    } catch (_) {
      // Invalid/stale navigation never restores another identity or fixture data.
    }
  }

  static const _restorableAccountPages = {
    AppPage.buyerDashboard,
    AppPage.buyerChats,
    AppPage.buyerWallet,
    AppPage.buyerRewardsDetail,
    AppPage.editProfile,
    AppPage.buyerSettings,
    AppPage.sellerDashboard,
    AppPage.sellerStore,
    AppPage.sellerMeets,
    AppPage.sellerProfile,
    AppPage.sellerBilling,
    AppPage.sellerSettings,
    AppPage.sellerMore,
    AppPage.marketplace,
    AppPage.sellerChat,
    AppPage.sellerNotifications,
    AppPage.notifications,
    AppPage.savedItems,
    AppPage.helpSupport,
    AppPage.buyerSupport,
    AppPage.accountSecurity,
    AppPage.accountLifecycle,
    AppPage.hocatrends,
    AppPage.recentActivity,
    AppPage.sellerOfferHistory,
    AppPage.sellerCustomers,
    AppPage.buyerNotificationPreferences,
    AppPage.sellerNotificationPreferences,
    AppPage.accessibility,
    AppPage.safetyGuide,
    AppPage.reportIssue,
    AppPage.withdrawal,
    AppPage.sellerPaymentMethod,
    AppPage.sellerVerification,
  };

  Future<void> _restoreSession() async {
    final data = await _storage.load();
    if (!mounted || data == null) return;
    setState(() {
      role = data.role;
      authenticated = data.authenticated;
      page = _upgradedDestination(data.page, forRole: data.role);
      buyerName = data.buyerName;
      sellerName = data.sellerName;
      requestTitle = data.requestTitle;
      requestBudget = data.requestBudget;
      offerPrice = data.offerPrice;
      requestPosted = data.requestPosted;
      sellerOfferSent = data.sellerOfferSent;
      offerSelected = data.offerSelected;
      meetingConfirmed = data.meetingConfirmed;
      dealFailed = data.dealFailed;
      requestReopened = data.requestReopened;
      dealCompleted = data.dealCompleted;
      withdrawalRequested = data.withdrawalRequested;
      dealSupportReviewRequested = data.dealSupportReviewRequested;
      reportSubmitted = data.reportSubmitted;
      darkMode = data.darkMode;
      accessibilityPreferences = data.accessibilityPreferences;
      _marketplace.restoreSnapshot(data.marketplaceSnapshot);
      restoredSession = true;
    });
  }

  Future<void> _saveSession() async {
    final userId = widget.accountSession?.userId;
    final savedRole = role;
    final savedPage = page;
    final savedContext = jsonEncode({
      'page': savedPage.name,
      'conversation': _marketplace.activeConversationId,
      'request': _activeRequest?.id,
      'offer': _selectedBuyerOffer?.offerId,
      'meeting': _marketplace.meetingDetail?.meetingId,
      'sellerProfileSource': _sellerProfileFromConversation
          ? 'conversation'
          : 'offer',
    });
    if (_realAccountMode && userId != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'hocalist.navigation.$userId.${savedRole.name}',
        savedPage.name,
      );
      await prefs.setString(
        'hocalist.navigation.$userId.${savedRole.name}.context',
        savedContext,
      );
    }
    return _storage.save(
      _LocalSessionData(
        role: role,
        // Real identity never writes the prototype authenticated flag, so a
        // later prototype run cannot restore a simulated signed-in session.
        authenticated: _realAccountMode ? false : authenticated,
        page: page,
        buyerName: buyerName,
        sellerName: sellerName,
        requestTitle: requestTitle,
        requestBudget: requestBudget,
        offerPrice: offerPrice,
        requestPosted: requestPosted,
        sellerOfferSent: sellerOfferSent,
        offerSelected: offerSelected,
        meetingConfirmed: meetingConfirmed,
        dealFailed: dealFailed,
        requestReopened: requestReopened,
        dealCompleted: dealCompleted,
        withdrawalRequested: withdrawalRequested,
        dealSupportReviewRequested: dealSupportReviewRequested,
        reportSubmitted: reportSubmitted,
        darkMode: darkMode,
        accessibilityPreferences: accessibilityPreferences,
        marketplaceSnapshot: _marketplace.encodeSnapshot(),
      ),
    );
  }

  void showMessage(String message) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void updateThemeMode(bool value) {
    setState(() => darkMode = value);
    _saveSession();
    showMessage(value ? 'Dark mode enabled.' : 'Light mode enabled.');
  }

  void updateTextSize(AppTextSize value) {
    setState(() {
      accessibilityPreferences = accessibilityPreferences.copyWith(
        textSize: value,
      );
    });
    _saveSession();
    showMessage('Text size set to ${value.label}.');
  }

  void applyAccessibilityPreferences(AccessibilityPreferences value) {
    setState(() => accessibilityPreferences = value);
    _saveSession();
    showMessage('Accessibility preferences applied.');
  }

  String? _sellerChatEntryOfferId;
  PageStorageBucket _chatViewStorage = PageStorageBucket();

  ({String? user, UserRole role, String query, int revision})?
  get _currentMarketplaceSearch {
    final search = _marketplaceSearch;
    return search != null &&
            search.role == role &&
            search.user == widget.accountSession?.userId
        ? search
        : null;
  }

  Future<void> _openMarketplaceSearch() async {
    final context = appNavigatorKey.currentContext;
    if (context == null || !signedIn) return;
    final seller = role == UserRole.seller;
    final user = widget.accountSession?.userId;
    final epoch = _navigationEpoch;
    final repository = _marketplace;
    bool isCurrent() => mounted &&
        signedIn &&
        widget.accountSession?.userId == user &&
        _navigationEpoch == epoch &&
        (role == UserRole.seller) == seller &&
        identical(_marketplace, repository);

    Future<List<String>> suggestions() async {
      if (seller) {
        if (repository.sellerLeads.isEmpty && !repository.sellerLeadsLoading) {
          await repository.refreshSellerLeads();
        }
        if (!isCurrent()) return const [];
        final now = DateTime.now();
        return [
          for (final lead in repository.sellerLeads)
            if (lead.discoveryOpen != false &&
                lead.acceptanceExpiresAt?.isAfter(now) != false)
              lead.title,
        ];
      }
      if (_hocatrends == null) await _refreshHocatrends(background: true);
      if (!isCurrent()) return const [];
      return [
        for (final topic in _hocatrends?.items ?? const <HocatrendsTopic>[])
          if (topic.hasVerifiedActivity) topic.label,
      ];
    }

    final query = await showMarketplaceSearch(
      context,
      seller: seller,
      suggestions: suggestions(),
    );
    if (query == null || !isCurrent()) return;
    if (seller) _focusedSellerLead = null;
    go(
      seller ? AppPage.marketplace : AppPage.hocatrends,
      marketplaceQuery: query,
    );
  }

  void go(
    AppPage next, {
    String? focusChatOffer,
    String? focusSupportCase,
    String? focusCommunityPost,
    bool reportAndBlock = false,
    String? marketplaceQuery,
  }) {
    final destination = _upgradedDestination(next);
    if (destination == AppPage.buyerChat || destination == AppPage.sellerConversation) {
      _chatViewStorage = PageStorageBucket();
      _sellerChatEntryOfferId = focusChatOffer;
    }
    setState(() {
      _navigationEpoch += 1;
      _supportCaseFocus = focusSupportCase;
      _communityPostFocus = focusCommunityPost;
      if (destination == AppPage.marketplace || destination == AppPage.hocatrends) {
        _marketplaceSearch = marketplaceQuery == null
            ? null
            : (
                user: widget.accountSession?.userId,
                role: role,
                query: marketplaceQuery,
                revision: _navigationEpoch,
              );
      }
      if (destination == AppPage.createRequest &&
          page != AppPage.createRequest &&
          widget.accountSession != null) {
        _newRequestTitle = '';
        _newRequestBudget = '';
      }
      if (destination == AppPage.reportIssue) {
        _supportReportAndBlock = reportAndBlock;
        _supportFromChat =
            page == AppPage.buyerChat || page == AppPage.sellerConversation;
        if (_supportFromChat && widget.accountSession == null) {
          reportSubmitted = false;
        }
        _supportSellerOfferId = role != UserRole.buyer ? null : switch (page) {
          AppPage.buyerChat => _marketplace.activeChatOfferId,
          AppPage.meetingDetails => _marketplace.meetingDetail?.offerId,
          _ => null,
        };
        _supportConversationId =
            _marketplace.isChatBacked && _supportFromChat
            ? _marketplace.activeConversationId
            : null;
      }
      if (marketplaceQuery == null || destination != page) history.add(page);
      page = destination;
    });
    _saveSession();
    _refreshDestinationData(destination);
  }

  void commit({
    required AppPage next,
    required String message,
    VoidCallback? update,
    bool resetHistory = false,
  }) {
    final destination = _upgradedDestination(next);
    setState(() {
      _navigationEpoch += 1;
      update?.call();
      if (resetHistory) {
        history.clear();
      } else {
        history.add(page);
      }
      page = destination;
    });
    _saveSession();
    _refreshDestinationData(destination);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showMessage(message);
    });
  }

  void resetTo(AppPage next) {
    final destination = _upgradedDestination(next);
    setState(() {
      _navigationEpoch += 1;
      if (destination == AppPage.marketplace || destination == AppPage.hocatrends) {
        _marketplaceSearch = null;
      }
      history.clear();
      page = destination;
    });
    _saveSession();
    _refreshDestinationData(destination);
  }

  void completeAuthentication(UserRole nextRole, AppPage nextPage) {
    final destination = _upgradedDestination(nextPage, forRole: nextRole);
    setState(() {
      _navigationEpoch += 1;
      role = nextRole;
      authenticated = true;
      history.clear();
      page = destination;
    });
    _saveSession();
    _refreshDestinationData(destination);
  }

  /// Loads destination-owned real data after navigation. Runs after the frame
  /// so a repository notification never rebuilds a route mid-build.
  void _refreshDestinationData(AppPage destination) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (destination == AppPage.sellerDashboard) unawaited(_showSellerMeetingReminder());
      if (destination == AppPage.sellerStore &&
          page == destination &&
          _marketplace.isStoreBacked &&
          !_marketplace.storeLoading &&
          !_marketplace.storeCatalogueLoaded) {
        unawaited(_marketplace.refreshStore());
      }
      if ((destination == AppPage.marketplace ||
              destination == AppPage.sellerDashboard) &&
          _marketplace.isLeadsBacked) {
        unawaited(_marketplace.refreshSellerLeads());
      }
      if (destination == AppPage.offersReceived ||
          destination == AppPage.buyerOfferDetail) {
        _refreshBuyerOffersIfNeeded();
      }
      if (destination == AppPage.buyerDashboard &&
          _marketplace.isRequestsBacked) {
        unawaited(_refreshBuyerHomeOffers());
      }
      if (destination == AppPage.buyerDashboard &&
          _marketplace.isNotificationsBacked) {
        unawaited(_marketplace.refreshNotifications());
      }
      if (destination == AppPage.buyerDashboard &&
          _marketplace.isMeetingsBacked) {
        unawaited(_marketplace.refreshMeetings());
        unawaited(_refreshConfirmedBuyerMeetings());
      }
      if (destination == AppPage.sellerDashboard && _realAccountMode) {
        unawaited(_refreshAccountHealth());
        if (!_recommendedLeadsLoading) unawaited(_refreshRecommendedLeads());
        unawaited(_refreshConfirmedMeetings());
        if (_marketplace.isChatBacked) {
          unawaited(_marketplace.refreshChatInbox(background: true));
        }
      }
      if (destination == AppPage.buyerChats ||
          destination == AppPage.sellerChat) {
        _refreshChatInboxIfNeeded();
      }
      if (destination == AppPage.buyerChat ||
          destination == AppPage.sellerConversation) {
        _refreshChatMessagesIfNeeded();
      }
      if (destination == AppPage.sellerDashboard || destination == AppPage.sellerOfferHistory) {
        if (_marketplace.isSellerOffersBacked) {
          unawaited(_marketplace.refreshSellerOffers());
        }
      }
      if (destination == AppPage.notifications ||
          destination == AppPage.recentActivity ||
          destination == AppPage.sellerNotifications ||
          destination == AppPage.buyerNotificationPreferences ||
          destination == AppPage.sellerNotificationPreferences) {
        if (_marketplace.isNotificationsBacked) {
          unawaited(_marketplace.refreshNotifications());
          unawaited(_marketplace.refreshNotificationPreferences());
        }
      }
      if (destination == AppPage.meetingDetails ||
          destination == AppPage.sellerMeets) {
        if (_marketplace.isMeetingsBacked) {
          unawaited(_marketplace.refreshMeetings());
        }
        if (destination == AppPage.sellerMeets) {
          unawaited(_refreshConfirmedMeetings());
        }
      }
    });
  }

  bool _meetingBusy = false;
  final Set<String> _confirmedPurchaseMeetings = {};
  bool _buyerCompletionLoading = false;
  String? _buyerCompletionError;
  String? _meetingError;
  String? _focusedPinMeetingId;
  final _homeMeetupMotion = HomeMeetupMotion();
  final Map<String, ({String key, bool accept, int revision, bool uncertain})>
  _meetingResponseIntents = {};
  String? _meetingCancelKey;
  String? _meetingCancelReason;
  int? _meetingCancelRevision;
  String? _meetingProposalKey;
  String? _meetingProposalConversation;
  MeetingScheduleInput? _meetingProposalInput;
  ({String conversationId, Offer offer})? _selectedMeetingOffer;
  int _notificationOpenGeneration = 0;

  Future<void> _openNotification(NotificationInboxItem item) async {
    final destination = NotificationDestination.fromInbox(item);
    if (destination == null) {
      showMessage(item.body.isEmpty ? item.title : item.body);
      return;
    }
    final generation = ++_notificationOpenGeneration;
    switch (destination.kind) {
      case NotificationDestinationKind.meeting:
        await _openMeetingById(
          destination.id,
          notificationGeneration: generation,
          reviewPending: true,
        );
      case NotificationDestinationKind.chat:
        if (!_marketplace.isChatBacked) return;
        if (role == UserRole.seller && !await _requireMeetupVehicle('chat with this buyer')) return;
        if (!mounted || generation != _notificationOpenGeneration) return;
        try {
          await _marketplace.openChatConversation(destination.id,offerId:destination.offerId,enquiryId:destination.enquiryId);
        } catch (_) {
          if(mounted) showMessage('Could not open this conversation. Please retry.');
          return;
        }
        if (!mounted || generation != _notificationOpenGeneration) return;
        if (_marketplace.chatMessagesError != null) {
          showMessage(_marketplace.chatMessagesError!);
          return;
        }
        go(
          role == UserRole.seller
              ? AppPage.sellerConversation
              : AppPage.buyerChat,
        );
      case NotificationDestinationKind.offer:
        if (role == UserRole.seller) {
          if (!_marketplace.isSellerOffersBacked) {
            showMessage('Offer details are unavailable for this account.');
            return;
          }
          await _marketplace.refreshSellerOffers();
          if (!mounted || generation != _notificationOpenGeneration) return;
          final sellerOffer = _marketplace.sellerOffers
              .where((row) => row.id == destination.id)
              .firstOrNull;
          if (sellerOffer == null) {
            showMessage(
              _marketplace.sellerOffersError ??
                  'This offer is no longer available.',
            );
            return;
          }
          await _openSellerOffer(sellerOffer);
          return;
        }
        if (!_marketplace.isBuyerOffersBacked) {
          showMessage('Switch to your buyer account to review this offer.');
          return;
        }
        await _marketplace.refreshBuyerRequests();
        if (!mounted || generation != _notificationOpenGeneration) return;
        final request = _marketplace.buyerRequests
            .where((row) => row.id == destination.requestId)
            .firstOrNull;
        if (request == null) {
          showMessage(
            'This request is unavailable. Please try again.',
          );
          return;
        }
        await _marketplace.refreshBuyerOffers(destination.requestId!);
        if (!mounted || generation != _notificationOpenGeneration) return;
        final offer = _marketplace.buyerOffers
            .where((row) => row.id == destination.id)
            .firstOrNull;
        if (_marketplace.buyerOffersError != null || offer == null) {
          showMessage(
            _marketplace.buyerOffersError ??
                'This offer is no longer available.',
          );
          return;
        }
        setState(() {
          _activeRequest = request;
          requestTitle = request.draft.title;
          _selectedBuyerOffer = BuyerOfferView.fromOffer(offer);
          _offerSelectionError = null;
          _offerSelectionKey = null;
          _offerSelectionOfferId = null;
          _offerSelectionUncertain = false;
        });
        go(AppPage.buyerOfferDetail);
      case NotificationDestinationKind.trustedMeetup:
        await _openTrustedMeetup(inviter: destination.id);
      case NotificationDestinationKind.safetyAlert:
        await _openTrustedMeetup(
          alert: destination.id,
        );
      case NotificationDestinationKind.billing:
        go(
          role == UserRole.seller
              ? AppPage.sellerBilling
              : AppPage.buyerRewardsDetail,
        );
      case NotificationDestinationKind.account:
        go(
          role == UserRole.seller ? AppPage.sellerProfile : AppPage.editProfile,
        );
      case NotificationDestinationKind.supportCase:
        final repliesRoute = _communityRepliesRoute;
        _communityRepliesRoute = null;
        if (repliesRoute?.isActive == true) repliesRoute?.navigator?.removeRoute(repliesRoute);
        go(AppPage.supportReviewStatus, focusSupportCase: destination.id);
      case NotificationDestinationKind.communityPost:
        if (_communityFeedEnabled) go(AppPage.communityFeed, focusCommunityPost: destination.id);
    }
  }

  Future<void> _sellerMeetingAction(MeetingView meeting, String action) async {
    await _openMeetingById(meeting.meetingId);
    final current = _marketplace.meetingDetail;
    if (!mounted || current?.meetingId != meeting.meetingId || current!.revision != meeting.revision) return;
    switch (action) {
      case 'accept': await _respondToMeeting(accept: true);
      case 'decline': await _respondToMeeting(accept: false);
      case 'modify': await _rescheduleMeeting();
      case 'cancel': await _cancelMeeting();
    }
  }

  Future<void> _openMeetingDirections([MeetingView? meeting, bool confirmedOnly = false]) async {
    final selectedMeeting = meeting ?? _marketplace.meetingDetail;
    final schedule = role == UserRole.seller && !confirmedOnly
        ? selectedMeeting?.pendingSchedule ?? selectedMeeting?.acceptedSchedule
        : selectedMeeting?.acceptedSchedule;
    if (!hasConfirmedMeetingDestination(
      address: schedule?.placeAddress,
      label: schedule?.placeLabel,
      placeId: schedule?.placeId,
    )) {
      showMessage('No confirmed meeting address is available.');
      return;
    }
    if (selectedMeeting == null || schedule == null) return;
    if (role == UserRole.seller) {
      final destination = schedule.latitude != null && schedule.longitude != null
          ? '${schedule.latitude},${schedule.longitude}'
          : schedule.placeAddress ?? schedule.placeLabel ?? '';
      final url = Uri.https('www.google.com', '/maps/dir/', {
        'api': '1', 'destination': destination,
        if (schedule.placeId?.isNotEmpty == true) 'destination_place_id': schedule.placeId!,
      });
      try {
        if (await launcher.launchUrl(url, mode: launcher.LaunchMode.externalApplication)) return;
      } catch (_) { /* Fall back to Hocalist directions. */ }
      if (!mounted) return;
    }
    await appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => MeetingDirectionsPage(
          places: _placesRepository,
          destinationLatitude: schedule?.latitude,
          destinationLongitude: schedule?.longitude,
          meetingId: selectedMeeting.meetingId,
          seller: role == UserRole.seller,
          destination: schedule?.placeAddress?.trim().isNotEmpty == true
              ? schedule!.placeAddress!
              : schedule!.placeLabel!,
        ),
      ),
    );
  }

  Future<void> _openMeetingChat(MeetingView meeting) async {
    final repository = _marketplace;
    final userId = widget.accountSession?.userId;
    final epoch = _navigationEpoch;
    if (!repository.isChatBacked) return;
    if (role == UserRole.seller && !await _requireMeetupVehicle('chat with this buyer')) return;
    if (!mounted || epoch != _navigationEpoch || userId != widget.accountSession?.userId) return;
    await repository.openChatConversation(meeting.conversationId,offerId:meeting.offerId);
    if (!mounted ||
        repository != _marketplace ||
        userId != widget.accountSession?.userId ||
        epoch != _navigationEpoch ||
        repository.activeConversationId != meeting.conversationId) {
      return;
    }
    if (repository.chatMessagesError != null) {
      showMessage(repository.chatMessagesError!);
      return;
    }
    setState(() {
      _chatCounterpart = null;
      _chatSendError = null;
    });
    go(
      role == UserRole.seller ? AppPage.sellerConversation : AppPage.buyerChat,
    );
  }

  Future<void> _openCall() async {
    if (_activeBlockState?.canMessage == false) {
      showMessage('Calls are unavailable in this conversation.');
      return;
    }
    final conversation = _marketplace.activeConversationId;
    if (!_marketplace.isChatBacked || conversation == null) {
      showMessage('Open an eligible conversation before calling.');
      return;
    }
    if (_callOpen) return;
    _callOpen = true;
    final callEpoch = _navigationEpoch;
    final callUser = widget.accountSession?.userId;
    try {
      final problem = await callEntryProblem(
        CallGateway(Supabase.instance.client),
      );
      if (!mounted || callEpoch != _navigationEpoch ||
          callUser != widget.accountSession?.userId ||
          conversation != _marketplace.activeConversationId) return;
      if (problem != null) {
        showMessage(problem);
        return;
      }
      await appNavigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => HocalistCallPage(conversationId: conversation),
        ),
      );
    } finally {
      _callOpen = false;
    }
  }

  Future<void> _openConversationMeeting({String? offerId}) async {
    if (!_marketplace.isMeetingsBacked) {
      go(AppPage.meetingDetails);
      return;
    }
    final conversationId = _marketplace.activeConversationId;
    if (conversationId == null || _meetingBusy) return;
    final proposalUserId = widget.accountSession?.userId;
    final proposalEpoch = _navigationEpoch;
    bool isCurrentProposal() =>
        mounted &&
        widget.accountSession?.userId == proposalUserId &&
        _navigationEpoch == proposalEpoch &&
        _marketplace.activeConversationId == conversationId;
    void abandonProposal() {
      if (mounted) setState(() => _meetingBusy = false);
    }

    setState(() => _meetingBusy = true);
    final hasVerifiedDeals =
        _conversationDealsFor == conversationId &&
        _conversationDeals != null &&
        _conversationDealsError == null &&
        !_conversationDealsTruncated;
    if (!hasVerifiedDeals) {
      await _marketplace.refreshMeetings();
      if (!isCurrentProposal()) {
        abandonProposal();
        return;
      }
      while (_marketplace.meetingsError == null &&
          _marketplace.meetingsHasMore &&
          !_marketplace.meetings.any(
            (m) =>
                m.conversationId == conversationId &&
                (offerId == null || m.offerId == offerId),
          )) {
        await _marketplace.loadMoreMeetings();
        if (!isCurrentProposal()) {
          abandonProposal();
          return;
        }
      }
      if (_marketplace.meetingsError != null) {
        setState(() => _meetingBusy = false);
        showMessage(_marketplace.meetingsError!);
        return;
      }
    }
    final existing = findDealMeeting(
      hasVerifiedDeals ? _conversationMeetingRecords : _marketplace.meetings,
      conversationId, offerId,
    );
    if (existing != null) {
      setState(() => _meetingBusy = false);
      await _openMeetingById(existing.meetingId);
      return;
    }
    final offers = _marketplace.buyerOffers.where(
      (o) => o.conversationId == conversationId,
    );
    var sourceOffer = offerId != null
        ? _conversationOfferRecords.where((o) => o.id == offerId).firstOrNull
        : _selectedMeetingOffer?.conversationId == conversationId
        ? _selectedMeetingOffer!.offer
        : offers.firstOrNull;
    if (sourceOffer == null && role == UserRole.seller && offerId != null) {
      sourceOffer = _marketplace.sellerOffers.where((o) => o.conversationId == conversationId && o.id == offerId).firstOrNull;
    }
    if (sourceOffer == null && _marketplace.isChatBacked) {
      try {
        sourceOffer = await _marketplace.loadActiveConversationOffer();
      } on StoreBackendException catch (error) {
        if (!isCurrentProposal()) {
          abandonProposal();
          return;
        }
        setState(() => _meetingBusy = false);
        showMessage(error.message);
        return;
      }
      if (!isCurrentProposal()) {
        abandonProposal();
        return;
      }
    }
    if (_marketplace.activeConversationId != conversationId) {
      setState(() => _meetingBusy = false);
      return;
    }
    if (sourceOffer == null) {
      setState(() => _meetingBusy = false);
      showMessage(
        'Open the accepted offer to propose its meeting, or ask your counterpart to send a proposal.',
      );
      return;
    }
    if (offerId != null && sourceOffer.id != offerId) {
      setState(() => _meetingBusy = false);
      showMessage('This offer is unavailable. Reopen the deal to try again.');
      return;
    }
    if (!sourceOffer.purchaseSelected) {
      setState(() => _meetingBusy = false);
      if (role == UserRole.buyer) {
        _selectedBuyerOffer = BuyerOfferView.fromOffer(sourceOffer);
        await _chooseSelectedPurchaseSeller();
        if (!isCurrentProposal()) return;
        if (_purchaseSelectionError != null) {
          showMessage(_purchaseSelectionError!);
          return;
        }
        unawaited(_loadConversationDeals(force: true));
        showMessage(
          'Seller chosen for purchase. Review the meetup details.',
        );
        await _openConversationMeeting(offerId: sourceOffer.id);
      } else {
        showMessage(
          'The buyer must confirm this seller before you arrange a meeting.',
        );
      }
      return;
    }
    final acceptedRevisionId = sourceOffer.acceptedRevisionId;
    final acceptedRevision = sourceOffer.revisions
        .where((revision) => revision.id == acceptedRevisionId)
        .firstOrNull;
    if (acceptedRevision == null) {
      setState(() => _meetingBusy = false);
      showMessage('Check the accepted offer before proposing a meeting.');
      return;
    }
    final terms = acceptedRevision.terms;
    if (_meetingProposalKey != null &&
        _meetingProposalInput?.offerId != sourceOffer.id) {
      setState(() => _meetingBusy = false);
      showMessage(
        'Check the pending meeting proposal for the other deal first.',
      );
      return;
    }
    if (_meetingProposalConversation != conversationId ||
        _meetingProposalKey == null) {
      final proposalRequestId = sourceOffer.requestId;
      final input = await prepareMeetingProposalLocation(
        schedule: terms.schedule,
        place: terms.place,
        isCurrent: isCurrentProposal,
        confirmPlace: (place) async {
          if (role == UserRole.buyer) {
            final ownedRequest = _marketplace.buyerRequests
                .where((request) => request.id == proposalRequestId)
                .firstOrNull;
            final savedPlace = buyerRequestMeetingPlace(
              request: ownedRequest,
              requestId: proposalRequestId,
              buyerUserId: widget.accountSession?.userId,
              place: place,
            );
            if (savedPlace != null) return savedPlace;
          }
          final selected = await _chooseOfferPlace(
            appNavigatorKey.currentState!.context,
          );
          if (selected == null) return null;
          return MeetingPlace(
            choice: place.choice,
            label: selected.name,
            address: selected.address,
            placeId: selected.placeId,
            latitude: selected.latitude,
            longitude: selected.longitude,
            timezoneId: selected.timezoneId,
          );
        },
      );
      if (!isCurrentProposal() || input == null) {
        abandonProposal();
        return;
      }
      _meetingProposalConversation = conversationId;
      _meetingProposalInput = input.forOffer(sourceOffer.id);
    }
    final prepared = _meetingProposalInput!;
    final proposalOfferId = sourceOffer.id;
    final dialogContext = appNavigatorKey.currentContext;
    if (dialogContext == null || !dialogContext.mounted) {
      abandonProposal();
      return;
    }
    MeetingView? proposedMeeting;
    final sent = await showDialog<bool>(
      context: dialogContext,
      barrierDismissible: false,
      animationStyle: HocalistMotion.dialogStyle(dialogContext),
      builder: (_) => ApprovedSellerRescheduleDialog(
        initialProposal: true,
        offeredPlaceLabel: prepared.placeAddress ?? prepared.placeLabel,
        onChangeLocation: () async {
          final place = await _chooseOfferPlace(
            appNavigatorKey.currentState!.context,
          );
          if (!isCurrentProposal() || place == null) return null;
          _meetingProposalInput = MeetingScheduleInput(
            schedule: prepared.schedule,
            offerId: proposalOfferId,
            placeChoice: 'specific_place',
            placeLabel: place.name,
            placeAddress: place.address,
            placeId: place.placeId,
            latitude: place.latitude,
            longitude: place.longitude,
          );
          return place.address;
        },
        customerName: role == UserRole.buyer ? 'seller' : 'buyer',
        currentDate: prepared.schedule.date.toString(),
        currentTime: prepared.schedule.startTime.toString(),
        initialDate: DateTime(
          prepared.schedule.date.year,
          prepared.schedule.date.month,
          prepared.schedule.date.day,
        ),
        initialTime: TimeOfDay(
          hour: prepared.schedule.startTime.hour,
          minute: prepared.schedule.startTime.minute,
        ),
        timezoneId: prepared.schedule.timezoneId,
        onSubmit: (date, time, occurrence, key) async {
          if (!isCurrentProposal()) {
            return const MeetingActionResult.failure(
              'This chat is no longer open.',
            );
          }
          if (_meetingProposalKey == null) {
            final destination = _meetingProposalInput ?? prepared;
            _meetingProposalKey = key;
            _meetingProposalInput = MeetingScheduleInput(
              schedule: LocalSchedule(
                date: LocalDate.fromDateTime(date),
                startTime: LocalTime(hour: time.hour, minute: time.minute),
                timezoneId: prepared.schedule.timezoneId,
                occurrence: occurrence,
              ),
              placeChoice: destination.placeChoice,
              placeLabel: destination.placeLabel,
              placeAddress: destination.placeAddress,
              placeId: destination.placeId,
              latitude: destination.latitude,
              longitude: destination.longitude,
              offerId: proposalOfferId,
            );
          }
          final result = await _marketplace.proposeMeeting(
            conversationId: conversationId,
            input: _meetingProposalInput!,
            operationKey: _meetingProposalKey!,
          );
          if (result.isSuccess && isCurrentProposal()) {
            proposedMeeting = result.meeting;
            _adoptConversationMeeting(result.meeting!);
          }
          if (!result.outcomeUncertain) _meetingProposalKey = null;
          return result;
        },
      ),
    );
    if (!isCurrentProposal()) {
      abandonProposal();
      return;
    }
    setState(() => _meetingBusy = false);
    if (sent == true) {
      _meetingProposalConversation = null;
      _meetingProposalInput = null;
      unawaited(_loadConversationDeals(force: true));
      if (isCurrentProposal()) {
        showMessage(
          'Meeting proposed. Waiting for the other person to accept.',
        );
        if (proposedMeeting case final saved?) {
          if (_marketplace.meetingDetail?.meetingId == saved.meetingId) {
            go(AppPage.meetingDetails);
          } else {
            await _openMeetingById(saved.meetingId);
          }
        }
      }
    }
  }

  void _showMeetingList() {
    if (_marketplace.isMeetingsBacked) _marketplace.clearMeetingDetail();
    go(AppPage.meetingDetails);
  }

  Future<bool> _reportPastPurchase(MeetingView meeting) async {
    final buyer = widget.accountSession?.userId;
    bool current() => mounted && role == UserRole.buyer &&
        buyer == meeting.buyerUserId && widget.accountSession?.userId == buyer;
    if (!current()) return false;
    try {
      final latest = await _marketplace.meetingsBackend!.loadMeeting(meeting.meetingId);
      if (!current() || !latest.isPastAcceptedAt(DateTime.now())) return false;
      final outcome = await createSaleConfirmationAdapter().call(latest.meetingId, 'status');
      if (!current() || outcome.status == 'confirmed' || outcome.status == 'completed_elsewhere') {
        return false;
      }
      return await (_supportAdapter ??= createSupportAdapter()).reportUnconfirmedPurchase(latest);
    } catch (_) {
      return false;
    }
  }

  Future<void> _reviewMeetingBuyer() async {
    final meeting = _marketplace.meetingDetail;
    final user = widget.accountSession?.userId;
    if (meeting == null || user == null || role != UserRole.seller) return;
    bool current() => mounted && widget.accountSession?.userId == user &&
        page == AppPage.meetingDetails && _marketplace.meetingDetail?.meetingId == meeting.meetingId;
    try {
      await _marketplace.refreshChatInbox(background: true);
      if (!current()) return;
      final conversation = _marketplace.chatInbox.where(
        (row) => row.conversation.id == meeting.conversationId,
      ).firstOrNull;
      if (conversation == null) {
        showMessage('Buyer details could not be loaded. Please try again.');
        return;
      }
      final profile = ChatThreadView.fromSummary(conversation, viewerUserId: user).counterpartProfileId;
      if (profile == null) return;
      final repository = BuyerReviewsBackend(Supabase.instance.client, profile);
      final reviews = await repository.load();
      if (!current()) return;
      if (!reviews.available || reviews.purchases.isEmpty) {
        showMessage('No purchases are awaiting your review for this buyer.');
        return;
      }
      final host = appNavigatorKey.currentState?.overlay?.context;
      if (host == null) return;
      await showProfileEditor(host, 'Review buyer',
        BuyerReviewEditor(repository: repository, purchases: reviews.purchases), seller: true);
    } catch (_) {
      if (current()) showMessage('Reviews could not be loaded. Please try again.');
    }
  }

  Future<void> _openMeetingById(
    String id, {
    int? notificationGeneration,
    bool focusPurchasePin = false,
    bool reviewPending = false,
    Offer? reviewOffer,
  }) async {
    final userId = widget.accountSession?.userId;
    var epoch = _navigationEpoch;
    final loaded = await _marketplace.loadMeeting(id);
    if (!mounted ||
        epoch != _navigationEpoch ||
        userId != widget.accountSession?.userId) {
      return;
    }
    if (notificationGeneration != null &&
        notificationGeneration != _notificationOpenGeneration) {
      return;
    }
    if (loaded == null) {
      showMessage(_marketplace.meetingsError ?? 'This meeting is unavailable.');
      return;
    }
    if (reviewPending && homeMeetupNeedsReview(loaded, userId)) {
      final offers = role == UserRole.seller ? _marketplace.sellerOffers : _buyerHomeOffers;
      await _showMeetupChangeReview(
        loaded,
        offer: reviewOffer ?? offers.where((offer) => offer.id == loaded.offerId).firstOrNull,
      );
      return;
    }
    setState(() {
      _focusedPinMeetingId = focusPurchasePin ? id : null;
      _meetingReviewDue[id] = false;
      _meetingError = null;
      _meetingCancelKey = null;
      _meetingCancelRevision = null;
    });
    if (page != AppPage.meetingDetails) go(AppPage.meetingDetails);
    epoch = _navigationEpoch;
    if (userId != null) {
      try {
        final outcome = await createSaleConfirmationAdapter().call(
          id,
          'status',
        );
        if (!mounted ||
            epoch != _navigationEpoch ||
            userId != widget.accountSession?.userId) {
          return;
        }
        _meetingReviewDue[id] = false;
        if (outcome.status == 'confirmed' ||
            outcome.status == 'completed_elsewhere') {
          _confirmedPurchaseMeetings.add(id);
        }
        if (outcome.status == 'confirmed' && role == UserRole.buyer && _reviewBackend != null) {
          final eligibility = await _reviewBackend!.loadEligibility(loaded.requestId);
          if (!mounted || epoch != _navigationEpoch || userId != widget.accountSession?.userId) return;
          _meetingReviewDue[id] = eligibility.eligible && !eligibility.hasReview;
        }
        if (mounted && epoch == _navigationEpoch && userId == widget.accountSession?.userId) {
          setState(() {});
        }
      } catch (_) {
        // The confirmation panel exposes a retryable status read on the page.
      }
    }
  }

  Future<void> _showTodayPurchasePin(MeetingView meeting, {bool seller = false}) async {
    final repository = _marketplace;
    final user = widget.accountSession?.userId;
    final epoch = _navigationEpoch;
    final expectedRole = seller ? UserRole.seller : UserRole.buyer;
    bool currentSession() => mounted && identical(repository, _marketplace) &&
        user != null && user == widget.accountSession?.userId && role == expectedRole &&
        epoch == _navigationEpoch;
    final current = await repository.loadMeeting(meeting.meetingId);
    final host = appNavigatorKey.currentContext;
    if (!currentSession() || host == null) return;
    if (current == null || current.isCancelled ||
        (seller ? current.sellerUserId : current.buyerUserId) != user) {
      showMessage('This meetup is no longer available.');
      return;
    }
    Widget confirmation() => SaleConfirmationPanel(
      adapter: createSaleConfirmationAdapter(),
      meetingId: current.meetingId,
      isBuyer: !seller,
      purchaseSelected: current.purchaseSelected,
      meetingAccepted: current.hasAcceptedSchedule && !current.hasPendingSchedule,
      revealPinOnOpen: !seller,
      onPurchaseConfirmed: () {
        if (!currentSession()) return;
        if (seller) {
          setState(() => _confirmedMeetingIds = {
            ...?_confirmedMeetingIds, current.meetingId,
          });
          unawaited(_refreshConfirmedMeetings());
        } else {
          unawaited(_refreshConfirmedBuyerMeetings());
        }
      },
    );
    await showModalBottomSheet<void>(
      context: host,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => seller
          ? SellerModalSheet(
              title: 'Type buyer’s PIN',
              subtitle: current.offerSummary?.title ?? '',
              icon: Icons.password_rounded,
              onClose: () => Navigator.pop(sheet),
              child: confirmation(),
            )
          : BuyerModalSheet(
        title: 'Purchase PIN',
        icon: Icons.password_rounded,
        onClose: () => Navigator.pop(sheet),
        child: confirmation(),
      ),
    );
  }

  Widget? _sellerTodayMeetup() {
    final user = widget.accountSession?.userId;
    if (user == null || !_marketplace.isMeetingsBacked) return null;
    final meeting = todayConfirmedMeetup(
      _marketplace.meetings.where((m) => m.matchesParticipantRole(user, seller: true) &&
          _confirmedMeetingIds?.contains(m.meetingId) != true),
      DateTime.now(),
    );
    if (meeting == null) {
      return LockedTodayMeetupCard(
        seller: true,
        loading: _marketplace.meetingsLoading,
        unavailable: _marketplace.meetingsError != null,
      );
    }
    final thread = _marketplace.chatInbox
        .where((summary) => summary.conversation.id == meeting.conversationId)
        .firstOrNull;
    final buyer = thread?.counterpartDisplayName?.trim();
    return TodayMeetupCard(
      key: ValueKey(meeting.meetingId),
      meeting: meeting,
      seller: true,
      requestTitle: meeting.offerSummary?.title,
      counterpartName: buyer?.isNotEmpty == true ? buyer! : 'Your buyer',
      counterpartProfileId: thread?.counterpartProfileId,
      loadCounterpart: (profileId) => _dealSellerReads.putIfAbsent(
        'buyer:$user:$profileId',
        () async => BuyerDealSeller(
          avatarId: (await _profileAvatarBackend?.loadMemberAvatar(profileId))?.imageMediaId,
        ),
      ),
      onPin: () => unawaited(_showTodayPurchasePin(meeting, seller: true)),
      onReschedule: () => unawaited(_rescheduleMeeting(target: meeting, fromSellerHome: true)),
      onManage: (change) => unawaited(_manageTodayMeetup(
        meeting, buyer?.isNotEmpty == true ? buyer! : 'Your buyer', change, seller: true,
      )),
      onShare: _meetupSafety == null ? null : () => _shareTodayMeetup(meeting),
      loadVehicle: _meetupSafety == null ? null : () => _loadTodayMeetupVehicle(meeting),
      onDirections: () => unawaited(_openMeetingDirections(meeting, true)),
      onChat: () => unawaited(_openMeetingChat(meeting)),
      onCall: () async {
        await _openMeetingChat(meeting);
        if (mounted && _marketplace.activeConversationId == meeting.conversationId &&
            _marketplace.activeChatOfferId == meeting.offerId) await _openCall();
      },
    );
  }

  Future<void> _manageTodayMeetup(
    MeetingView meeting, String counterpartName, BuyerMeetupChange change, {bool seller = false}
  ) async {
    final host = appNavigatorKey.currentContext;
    final schedule = meeting.acceptedSchedule;
    final expectedRole = seller ? UserRole.seller : UserRole.buyer;
    if (host == null || schedule == null || role != expectedRole) return;
    final repository = _marketplace;
    final user = widget.accountSession?.userId;
    if (!meeting.matchesParticipantRole(user, seller: seller)) return;
    final epoch = _navigationEpoch;
    bool isCurrent() => mounted && host.mounted && role == expectedRole &&
        _navigationEpoch == epoch && widget.accountSession?.userId == user &&
        identical(repository, _marketplace);
    if (change.action == BuyerMeetupAction.reschedule) {
      await _rescheduleMeeting(target: meeting, buyerChange: change);
      return;
    }
    final dateAndTime = BuyerOfferView.formatSchedule(LocalSchedule(
      date: schedule.date,
      startTime: schedule.startTime,
      timezoneId: schedule.timezoneId,
      occurrence: schedule.occurrence,
    ));
    final place = BuyerOfferView.formatPlaceLabel(
      label: schedule.placeLabel, address: schedule.placeAddress,
    );
    final confirmed = await confirmTodayMeetupCancellation(
      host,
      summary: '$counterpartName · $dateAndTime · $place',
      seller: seller,
      cancel: (key) {
        if (!isCurrent()) {
          return Future.value(const MeetingActionResult.failure('Please reopen the meetup.'));
        }
        return seller
            ? repository.cancelMeeting(
                reason: change.reason, meetingId: meeting.meetingId,
                expectedRevision: meeting.revision, operationKey: key,
              )
            : repository.manageBuyerMeetup(meeting: meeting, operationKey: key, change: change);
      },
    );
    if (confirmed == true && isCurrent()) {
      showMessage(seller ? 'Meetup canceled.' : 'Meetup canceled. Your buying request is still open.');
    }
  }

  Future<void> _rescheduleMeeting({
    MeetingView? target,
    BuyerMeetupChange? buyerChange,
    bool fromSellerHome = false,
  }) async {
    final repository = _marketplace;
    final user = widget.accountSession?.userId;
    final epoch = _navigationEpoch;
    if (fromSellerHome &&
        (role != UserRole.seller || target?.matchesParticipantRole(user, seller: true) != true)) {
      return;
    }
    bool current() => mounted && identical(repository, _marketplace) &&
        user == widget.accountSession?.userId && epoch == _navigationEpoch &&
        (!fromSellerHome || role == UserRole.seller);
    final meeting = target ?? repository.meetingDetail;
    final schedule = meeting?.pendingSchedule ?? meeting?.acceptedSchedule ?? meeting?.revisions.lastOrNull;
    if (meeting == null ||
        schedule == null ||
        meeting.isCancelled ||
        (meeting.hasPendingSchedule &&
          schedule.proposedByUserId == widget.accountSession?.userId)) {
      return;
    }
    final dialogContext = appNavigatorKey.currentContext;
    if (dialogContext == null) return;
    SellerOfferPlace? changedPlace;
    final sent = await showDialog<bool>(
      context: dialogContext,
      animationStyle: HocalistMotion.dialogStyle(dialogContext),
      barrierDismissible: false,
      builder: (_) => ApprovedSellerRescheduleDialog(
        offeredPlaceLabel: schedule.placeAddress ?? schedule.placeLabel,
        editDateImmediately: buyerChange != null || target != null,
        onChangeLocation: buyerChange != null ? null : () async {
          final place = await _chooseOfferPlace(
            appNavigatorKey.currentState!.context,
          );
          if (!current() || place == null) return null;
          changedPlace = place;
          return place.address;
        },
        customerName: role == UserRole.seller ? 'buyer' : 'seller',
        currentDate: schedule.date.toString(),
        currentTime: schedule.startTime.toString(),
        initialDate: DateTime(
          schedule.date.year,
          schedule.date.month,
          schedule.date.day,
        ),
        initialTime: TimeOfDay(
          hour: schedule.startTime.hour,
          minute: schedule.startTime.minute,
        ),
        timezoneId: schedule.timezoneId,
        onSubmit: (date, time, occurrence, key) async {
          if (!current() || (target != null && buyerChange == null && !fromSellerHome &&
              repository.activeConversationId != meeting.conversationId)) {
            return const MeetingActionResult.failure('Please reopen the meetup.');
          }
          final input = MeetingScheduleInput(
            offerId: meeting.offerId,
            schedule: LocalSchedule(
              date: LocalDate.fromDateTime(date),
              startTime: LocalTime(hour: time.hour, minute: time.minute),
              timezoneId: schedule.timezoneId,
              occurrence: occurrence,
            ),
            placeChoice: changedPlace == null
                ? schedule.placeChoice
                : 'specific_place',
            placeLabel: changedPlace?.name ?? schedule.placeLabel,
            placeAddress: changedPlace?.address ?? schedule.placeAddress,
            placeId: changedPlace == null
                ? schedule.placeId
                : changedPlace!.placeId,
            latitude: changedPlace == null
                ? schedule.latitude
                : changedPlace!.latitude,
            longitude: changedPlace == null
                ? schedule.longitude
                : changedPlace!.longitude,
          );
          final MeetingActionResult result;
          if (buyerChange != null) {
            if (role != UserRole.buyer) {
              return const MeetingActionResult.failure('Please reopen the meetup.');
            }
            result = await repository.manageBuyerMeetup(
              meeting: meeting, operationKey: key, change: buyerChange, input: input,
            );
          } else if (!meeting.hasAcceptedSchedule && !meeting.hasPendingSchedule) {
            result = await repository.proposeMeeting(
              conversationId: meeting.conversationId,
              input: input,
              operationKey: key,
            );
          } else {
            result = await repository.proposeMeetingReschedule(
              meetingId: meeting.meetingId,
              expectedRevision: meeting.revision,
              operationKey: key,
              input: input,
            );
          }
          if (result.meeting case final proposed? when current()) {
            _adoptConversationMeeting(proposed);
          }
          return result;
        },
      ),
    );
    if (!current()) return;
    setState(() {});
    if (sent == true && target != null && buyerChange == null) {
      showMessage('Meetup change sent. Waiting for the other person to respond.');
    }
  }

  /// Accepts or declines the newest pending schedule. The operation key is
  /// allocated once per intent and reused until the outcome is definite, so a
  /// retry after a lost response replays the committed result; a changed
  /// decision before a resolved outcome allocates a fresh key.
  Future<MeetingActionResult?> _respondToChatMeetup(
    MeetingView meeting, bool accept,
  ) async {
    final result = await _respondToMeeting(accept: accept, chatMeeting: meeting);
    if (mounted && result?.isSuccess == true &&
        (page == AppPage.buyerChat || page == AppPage.sellerConversation) &&
        meeting.conversationId == _marketplace.activeConversationId) {
      showMessage(accept
          ? 'Meetup confirmed.'
          : meeting.hasAcceptedSchedule
          ? 'Change declined. Your original meetup is still confirmed.'
          : 'Meetup proposal declined.');
    }
    return result;
  }

  Future<MeetingActionResult?> _respondToMeeting({
    required bool accept,
    MeetingView? chatMeeting,
    MeetingView? reviewedMeeting,
  }) async {
    final repository = _marketplace;
    final meeting = chatMeeting ?? reviewedMeeting ?? repository.meetingDetail;
    if (meeting == null) return null;
    if (_meetingBusy) {
      return const MeetingActionResult.failure('Another meetup action is in progress.');
    }
    final schedule = meeting.pendingSchedule;
    final viewer = widget.accountSession?.userId;
    final responseEpoch = _navigationEpoch;
    bool current() {
      if (!mounted || responseEpoch != _navigationEpoch ||
          !identical(repository, _marketplace) ||
          viewer != widget.accountSession?.userId) return false;
      if (chatMeeting == null) {
        return repository.meetingDetail?.meetingId == meeting.meetingId &&
            repository.meetingDetail?.revision == meeting.revision;
      }
      return (page == AppPage.buyerChat || page == AppPage.sellerConversation) &&
          repository.activeConversationId == meeting.conversationId &&
          _chatMeetupProposals.any((proposal) =>
              proposal.meeting.meetingId == meeting.meetingId &&
              proposal.meeting.revision == meeting.revision);
    }
    const changed = MeetingActionResult.failure(
      'This proposal changed or was already answered. Close this window to see the latest meetup.',
    );
    if ((chatMeeting != null || reviewedMeeting != null) && !current()) return changed;
    if (accept && role == UserRole.buyer && schedule != null) {
      _meetingBusy = true;
      try {
      if (!await _ensureBuyerMeetingRequest(meeting.requestId)) {
        return const MeetingActionResult.failure('Could not verify the buyer request. Try again.');
      }
      if (!current()) return changed;
      final preferred = preferredPlaceToReview(
        request: _marketplace.buyerRequests.where((r) => r.id == meeting.requestId).firstOrNull,
        requestId: meeting.requestId, buyerUserId: viewer,
        proposedAddress: schedule.placeAddress, latitude: schedule.latitude, longitude: schedule.longitude);
      if (preferred != null) {
        final host = appNavigatorKey.currentContext;
        if (host == null) return null;
        final agreed = await confirmOfferedMeeting(host, title: 'Confirm the proposed meeting',
          time: '${schedule.date} · ${schedule.startTime}', timezone: schedule.timezoneId,
          place: schedule.placeAddress ?? schedule.placeLabel ?? 'Meeting place not provided',
          preferredPlace: preferred);
        if (!agreed) return null;
        if (!current()) return changed;
      }
      } finally { _meetingBusy = false; }
    }
    final pending = _meetingResponseIntents[meeting.meetingId];
    if (pending?.uncertain == true &&
        pending != null &&
        pending.accept != accept) {
      setState(
        () => _meetingError =
            'Retry the unconfirmed decision before changing it.',
      );
      return const MeetingActionResult.failure(
        'Retry the unconfirmed decision before changing it.',
      );
    }
    final key = (pending != null && pending.accept == accept)
        ? pending.key
        : LocalMarketplaceRepository.newStoreOperationKey('meeting-respond');
    final revision = pending?.uncertain == true
        ? pending!.revision
        : meeting.revision;
    _meetingResponseIntents[meeting.meetingId] = (
      key: key,
      accept: accept,
      revision: revision,
      uncertain: true,
    );
    setState(() {
      _meetingBusy = true;
      _meetingError = null;
    });
    final result = await repository.respondToMeeting(
      meetingId: meeting.meetingId,
      accept: accept,
      expectedRevision: revision,
      operationKey: key,
    );
    if (!mounted || !identical(repository, _marketplace) ||
        viewer != widget.accountSession?.userId) return result;
    setState(() {
      _meetingBusy = false;
      if (result.isSuccess) {
        _meetingResponseIntents.remove(meeting.meetingId);
      } else {
        if (!result.outcomeUncertain) {
          _meetingResponseIntents.remove(meeting.meetingId);
        }
        _meetingError = result.outcomeUncertain
            ? 'The change could not be confirmed. Retry to check it safely.'
            : result.error;
      }
    });
    if (result.meeting case final saved?) _adoptConversationMeeting(saved);
    if (chatMeeting != null && repository.activeConversationId == meeting.conversationId) {
      unawaited(_loadConversationDeals(force: true, background: true));
    }
    return result;
  }

  Future<void> _cancelMeeting() async {
    final meeting = _marketplace.meetingDetail;
    if (meeting == null || _meetingBusy) return;
    final host = appNavigatorKey.currentContext;
    if (host == null) return;
    final seller = role == UserRole.seller;
    final reason = seller ? (_meetingCancelKey != null ? _meetingCancelReason : await chooseCancellationReason(host)) : null;
    final confirmed = seller ? reason != null : await confirmMeetingCancellation(host);
    if (confirmed != true || !mounted || _meetingBusy ||
        _marketplace.meetingDetail?.meetingId != meeting.meetingId ||
        _marketplace.meetingDetail?.revision != meeting.revision) return;
    _meetingCancelKey ??= LocalMarketplaceRepository.newStoreOperationKey(
      'meeting-cancel',
    );
    _meetingCancelReason = reason;
    _meetingCancelRevision ??= meeting.revision;
    setState(() {
      _meetingBusy = true;
      _meetingError = null;
    });
    final result = await _marketplace.cancelMeeting(
      reason: _meetingCancelReason,
      meetingId: meeting.meetingId,
      expectedRevision: _meetingCancelRevision!,
      operationKey: _meetingCancelKey!,
    );
    if (!mounted) return;
    setState(() {
      _meetingBusy = false;
      if (!result.outcomeUncertain) {
        _meetingCancelKey = null;
        _meetingCancelRevision = null;
      }
      if (!result.isSuccess) {
        _meetingError = result.outcomeUncertain
            ? 'The change could not be confirmed. Retry to check it safely.'
            : result.error;
      }
    });
  }

  void _refreshChatInboxIfNeeded() {
    if (!_marketplace.isChatBacked) return;
    if (_marketplace.chatInboxLoading) return;
    unawaited(_marketplace.refreshChatInbox());
  }

  void _refreshChatMessagesIfNeeded() {
    if (!_marketplace.isChatBacked) return;
    if (_marketplace.activeConversationId == null) return;
    if (_marketplace.chatMessagesLoading) return;
    unawaited(_marketplace.refreshChatMessages());
  }

  /// Opens one inbox thread, loads its history and marks the newest
  /// counterpart message read.
  Future<void> _openChatThread(ChatThreadView thread) async {
    if (!_marketplace.isChatBacked) {
      go(
        role == UserRole.seller
            ? AppPage.sellerConversation
            : AppPage.buyerChat,
      );
      return;
    }
    final epoch = _navigationEpoch;
    if (role == UserRole.seller && !await _requireMeetupVehicle('chat with this buyer')) return;
    if (!mounted || epoch != _navigationEpoch) return;
    setState(() {
      _chatSendError = null;
      _chatCounterpart = (
        name: thread.counterpartName,
        profileId: thread.counterpartProfileId,
      );
    });
    try {
      await _marketplace.openChatConversation(thread.conversationId);
    } catch (_) {
      if(mounted) showMessage('Could not open this conversation. Please retry.');
      return;
    }
    if (!mounted ||
        _marketplace.activeConversationId != thread.conversationId) {
      return;
    }
    if (_marketplace.chatMessagesError != null) {
      showMessage(_marketplace.chatMessagesError!);
      return;
    }
    final messages = _marketplace.chatMessages;
    final viewerId = widget.accountSession?.userId;
    if (!_marketplace.dealThreadsActive &&
        messages.isNotEmpty && messages.last.senderUserId != viewerId) {
      unawaited(_marketplace.markChatRead(messages.last.id));
    }
    go(
      role == UserRole.seller ? AppPage.sellerConversation : AppPage.buyerChat,
    );
  }

  /// Opens the public seller profile for the open conversation's counterpart.
  /// Configured sessions use the server-projected profile id; a missing
  /// projection is reported honestly instead of fabricating a profile.
  Future<void> _openChatCounterpartProfile() async {
    final viewingBuyer = role == UserRole.seller;
    final destination = viewingBuyer ? AppPage.buyerPublicProfile : AppPage.sellerPublicProfile;
    if (!_marketplace.isChatBacked) {
      go(destination);
      return;
    }
    var profileId = _currentChatCounterpart?.profileId;
    if (profileId == null) {
      final conversationId = _marketplace.activeConversationId;
      final userId = widget.accountSession?.userId;
      final epoch = _navigationEpoch;
      await _marketplace.refreshChatInbox();
      if (!mounted ||
          _marketplace.activeConversationId != conversationId ||
          widget.accountSession?.userId != userId ||
          _navigationEpoch != epoch) {
        return;
      }
      profileId = _currentChatCounterpart?.profileId;
    }
    if (profileId == null || profileId.isEmpty) {
      showMessage(
        'Profile details could not be loaded. Please try again.',
      );
      return;
    }
    _sellerProfileFromConversation = true;
    go(destination);
  }

  bool _openingSellerOfferChat = false;
  SellerLeadProjection? _conversationRequest;
  String? _conversationRequestError;
  bool _conversationRequestLoading = false;
  int _conversationRequestGeneration = 0;

  Future<void> _openConversationRequest() async {
    if (!_marketplace.isChatBacked) {
      go(AppPage.sellerOriginalRequest);
      return;
    }
    final repository = _marketplace;
    final backend = repository.chatBackend;
    final conversationId = repository.activeConversationId;
    final offerId = repository.activeChatOfferId;
    final generation = ++_conversationRequestGeneration;
    setState(() {
      _conversationRequest = null;
      _conversationRequestError = null;
      _conversationRequestLoading = true;
    });
    if (page != AppPage.sellerOriginalRequest) {
      go(AppPage.sellerOriginalRequest);
    }
    try {
      final request =
          backend is MarketplaceChatRequestBackend && conversationId != null
          ? await (backend as MarketplaceChatRequestBackend)
                .loadConversationRequest(conversationId, offerId: offerId)
          : null;
      if (!mounted ||
          generation != _conversationRequestGeneration ||
          !identical(repository, _marketplace) ||
          repository.activeConversationId != conversationId ||
          repository.activeChatOfferId != offerId) {
        return;
      }
      setState(() => _conversationRequest = request);
    } catch (_) {
      if (!mounted ||
          generation != _conversationRequestGeneration ||
          !identical(repository, _marketplace)) {
        return;
      }
      setState(
        () => _conversationRequestError =
            'This request could not be loaded. It may no longer be available.',
      );
    } finally {
      if (mounted &&
          generation == _conversationRequestGeneration &&
          identical(repository, _marketplace)) {
        setState(() => _conversationRequestLoading = false);
      }
    }
  }

  Future<void> _showSellerDealTerms(Offer offer) async {
    final host = appNavigatorKey.currentState?.overlay?.context;
    if (host == null) return;
    await showModalBottomSheet<void>(
      context: host,
      sheetAnimationStyle: HocalistMotion.sheetStyle(host),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => ApprovedRealDealDetailsSheet(
        deal: ApprovedDealView.fromSelectedOffer(offer, buyer: false),
        offerMessage: (offer.acceptedRevision ?? offer.latestRevision).terms.message.trim(),
        photos: (offer.acceptedRevision ?? offer.latestRevision).terms.imageMediaIds,
        viewerIsSeller: true,
        onClose: () => Navigator.pop(sheet),
        hideUnavailableAction: true,
        onOpenMeeting: offer.status == OfferStatus.selected && offer.purchaseSelected &&
                !offer.requestClosed && offer.conversationId != null &&
                offer.conversationId == _marketplace.activeConversationId
            ? () {
                Navigator.pop(sheet);
                unawaited(_openConversationMeeting(offerId: offer.id));
              }
            : null,
      ),
    );
  }

  Widget? _sellerHomeUpcomingMeetings() {
    final user = widget.accountSession?.userId;
    if (user == null || !_marketplace.isMeetingsBacked) return null;
    final now = DateTime.now();
    final completed = _sellerCompletedMeetingIds;
    final meetings = _marketplace.meetings.where((meeting) =>
      meeting.matchesParticipantRole(user, seller: true) &&
      completed?.contains(meeting.meetingId) != true &&
      meeting.isUpcomingAt(now),
    ).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Upcoming meetings', style: dealText(context, 14, bold: true))),
            TextButton(
              onPressed: () => go(AppPage.sellerMeets),
              child: Text('View all', style: dealText(context, 14)),
            ),
          ],
        ),
        if (meetings.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final meeting in meetings) _sellerUpcomingMeetingCard(meeting),
            ],
          )
        else
          Text(
            _marketplace.meetingsLoading ? 'Loading your meetings…'
                : _marketplace.meetingsError ?? 'No upcoming meetings yet',
            style: dealText(context, 12),
          ),
      ],
    );
  }

  Widget _sellerUpcomingMeetingCard(MeetingView meeting) {
    final offer = _marketplace.sellerOffers
        .where((offer) => offer.id == meeting.offerId).firstOrNull;
    return HomeUpcomingMeetingCard(
      key: ValueKey('seller-upcoming-meeting-${meeting.meetingId}'),
      meeting: meeting,
      viewerUserId: widget.accountSession?.userId,
      motion: _homeMeetupMotion,
      offer: offer,
      onOpen: () => unawaited(_openMeetingById(
        meeting.meetingId, reviewPending: true, reviewOffer: offer,
      )),
    );
  }

  Widget? _sellerHomeDealCards() {
    final now = DateTime.now();
    final offers = _marketplace.sellerOffers.where((offer) =>
      isHomeDealInProgress(offer, _meetingForOffer(offer.id), now: now)).take(3).toList();
    if (offers.isEmpty) return null;
    final leads = _recentSellerLeads;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Deals in progress', style: dealText(context, 14, bold: true)),
        const SizedBox(height: 8),
        HomeDealCards(cards: offers.map((offer) {
          final conversation = _marketplace.chatInbox.where((item) =>
            item.conversation.id == offer.conversationId).firstOrNull;
          final profileId = conversation?.counterpartProfileId;
          final lead = leads.where((item) => item.requestId == offer.requestId).firstOrNull;
          final terms = (offer.acceptedRevision ?? offer.latestRevision).terms;
          return HomeDealCard(
            key: ValueKey('seller-home-deal-${offer.id}'),
            title: offer.requestTitle ?? lead?.request ?? 'Buyer request',
            counterpart: conversation?.counterpartDisplayName ?? lead?.name ?? 'Buyer',
            price: BuyerOfferView.formatOfferPrice(terms.price),
            status: homeDealStatus(_meetingForOffer(offer.id)),
            photoId: terms.imageMediaIds.firstOrNull,
            loadAvatar: profileId == null ? null : () async =>
              (await _profileAvatarBackend?.loadMemberAvatar(profileId))?.imageMediaId,
            onDetails: () => unawaited(_showHomeDealDetails(offer, seller: true)),
          );
        }).toList()),
      ],
    );
  }

  Future<void> _openDealMap(Uri url) async {
    try {
      if (await launcher.launchUrl(url, mode: launcher.LaunchMode.externalApplication)) return;
    } catch (_) {
      // Keep Deal Details open with its address.
    }
    if (mounted) showMessage('Could not open Maps.');
  }

  Future<void> _showMeetupChangeReview(MeetingView meeting, {Offer? offer}) async {
    final user = widget.accountSession?.userId;
    final host = appNavigatorKey.currentState?.overlay?.context;
    if (host == null || user == null) return;
    final repository = _marketplace;
    final epoch = _navigationEpoch;
    bool current() => mounted && host.mounted && epoch == _navigationEpoch &&
        identical(repository, _marketplace) && widget.accountSession?.userId == user;
    final terms = offer?.acceptedRevision?.terms ?? offer?.latestRevision.terms;
    var busy = false;
    String? error;
    await showModalBottomSheet<void>(
      context: host,
      sheetAnimationStyle: HocalistMotion.sheetStyle(host),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) {
          Future<void> respond(bool accept) async {
            if (busy || !current()) return;
            update(() { busy = true; error = null; });
            final result = await _respondToMeeting(accept: accept, reviewedMeeting: meeting);
            if (result?.meeting case final saved? when current() && !saved.hasPendingSchedule) {
              setState(() => _homeMeetupMotion.recordDecision(user, saved, accepted: accept));
              if (sheet.mounted && ModalRoute.of(sheet)?.isCurrent == true) Navigator.pop(sheet);
              return;
            }
            if (sheet.mounted && current()) {
              update(() {
                busy = false;
                error = result?.error;
              });
            }
          }
          return ApprovedRealDealDetailsSheet(
            deal: _dealViewFor(meeting),
            viewerIsSeller: role == UserRole.seller,
            offerMessage: terms?.message.trim(),
            photos: terms?.imageMediaIds ?? const [],
            onClose: () { if (!busy) Navigator.pop(sheet); },
            hideUnavailableAction: true,
            onOpenMeeting: null,
            meetupLocation: DealMeetupLocation.fromSchedule(meeting.acceptedSchedule!),
            pendingMeetup: meeting.pendingSchedule,
            onOpenMap: _openDealMap,
            meetupReviewActions: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null) Semantics(liveRegion: true, child: Text(error!)),
                BuyerPrimaryButton(
                  label: busy ? 'Saving…' : 'Accept change',
                  onPressed: busy ? null : () => unawaited(respond(true)),
                ),
                const SizedBox(height: 8),
                BuyerSecondaryButton(
                  label: 'Decline change',
                  onPressed: busy ? null : () => unawaited(respond(false)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showHomeDealDetails(Offer offer, {bool seller = false}) async {
    final host = appNavigatorKey.currentState?.overlay?.context;
    if (host == null) return;
    final meeting = seller ? _meetingForOffer(offer.id) :
        _marketplace.meetings.where((record) => record.offerId == offer.id).firstOrNull ??
            _meetingForOffer(offer.id);
    if (meeting != null && homeMeetupNeedsReview(meeting, widget.accountSession?.userId)) {
      await _openMeetingById(meeting.meetingId, reviewPending: true, reviewOffer: offer);
      return;
    }
    final buyerTerms = seller ? null : BuyerHomeDealTerms(offer, meeting);
    final hasSchedule = meeting?.hasAcceptedSchedule == true;
    final pending = meeting?.pendingSchedule;
    final canAccept = !seller && !hasSchedule &&
        (pending == null || pending.proposedByUserId != widget.accountSession?.userId);
    final terms = (offer.acceptedRevision ?? offer.latestRevision).terms;
    final currentSchedule = meeting?.acceptedSchedule ?? (seller ? pending : null);
    final mapLocation = currentSchedule == null
        ? DealMeetupLocation.fromOffer(terms.place)
        : DealMeetupLocation.fromSchedule(currentSchedule);
    await showModalBottomSheet<void>(
      context: host,
      sheetAnimationStyle: HocalistMotion.sheetStyle(host),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) {
        VoidCallback leaveThen(Future<void> Function() action) => () {
          Navigator.pop(sheet);
          unawaited(action());
        };
        return ApprovedRealDealDetailsSheet(
          deal: meeting == null ? ApprovedDealView.fromSelectedOffer(offer, buyer: !seller, inProgress: true) :
            _dealViewFor(meeting, buyerHomeOffer: buyerTerms?.current),
          buyerHomeTerms: buyerTerms,
          meetupLocation: mapLocation,
          onOpenMap: _openDealMap,
          offerMessage: terms.message.trim(),
          photos: terms.imageMediaIds,
          viewerIsSeller: seller,
          onClose: () => Navigator.pop(sheet),
          hideUnavailableAction: true,
          onChat: offer.conversationId == null ? null : leaveThen(() => seller
            ? _openSellerOffer(offer) : _openBuyerOfferChat(BuyerOfferView.fromOffer(offer))),
          onAcceptOffer: canAccept ? () => unawaited(_buyerHomeMeetingAction(
            offer,
            onConfirmed: () {
              if (sheet.mounted && ModalRoute.of(sheet)?.isCurrent == true) Navigator.pop(sheet);
            },
          )) : null,
          onDeclineOffer: !seller && !hasSchedule
            ? leaveThen(() => _declineBuyerOffer(BuyerOfferView.fromOffer(offer))) : null,
          onReschedule: seller || pending != null ? null : hasSchedule
            ? leaveThen(() => _buyerHomeMeetingAction(offer, reschedule: true))
            : offer.conversationId == null ? null : leaveThen(() => _requestOfferedTimeInChat(offer)),
          onOpenMeeting: meeting != null && (seller || hasSchedule || pending != null)
            ? leaveThen(() => _openMeetingById(meeting.meetingId, reviewPending: true, reviewOffer: offer)) : null,
          meetingActionLabel: hasSchedule && pending == null ? 'View meetup' : null,
        );
      },
    );
  }

  Future<void> _requestOfferedTimeInChat(Offer offer) async {
    final host = appNavigatorKey.currentContext;
    final conversation = offer.conversationId;
    final user = widget.accountSession?.userId;
    final epoch = _navigationEpoch;
    if (host == null || conversation == null || user == null || role != UserRole.buyer) return;
    bool current() => mounted && host.mounted && role == UserRole.buyer &&
        user == widget.accountSession?.userId && epoch == _navigationEpoch;
    final terms = (offer.acceptedRevision ?? offer.latestRevision).terms;
    final today = DateUtils.dateOnly(DateTime.now());
    final offered = DateTime(terms.schedule.date.year, terms.schedule.date.month, terms.schedule.date.day);
    final initialDate = offered.isBefore(today) ? today : offered;
    final date = await showDatePicker(context: host, initialDate: initialDate, firstDate: today,
      lastDate: initialDate.add(const Duration(days: 365)), helpText: 'Request a new date');
    if (date == null || !host.mounted || !current()) return;
    final time = await showTimePicker(context: host,
      initialTime: TimeOfDay(hour: terms.schedule.startTime.hour, minute: terms.schedule.startTime.minute),
      helpText: 'Request a new time');
    if (time == null || !host.mounted || !current()) return;
    final dateLabel = MaterialLocalizations.of(host).formatFullDate(date);
    final timeLabel = time.format(host);
    final proposal = '$dateLabel at $timeLabel (${terms.schedule.timezoneId})';
    final approved = await showModalBottomSheet<bool>(
      context: host, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (sheet) => BuyerModalSheet(
        title: 'Request a new time',
        subtitle: '$proposal. This sends a chat message to the seller and leaves the offer open.',
        onClose: () => Navigator.pop(sheet),
        child: BuyerPrimaryButton(label: 'Send request', onPressed: () => Navigator.pop(sheet, true)),
      ),
    );
    if (approved != true || !current()) return;
    await _marketplace.openChatConversation(conversation, offerId: offer.id);
    if (!current() || _marketplace.activeChatOfferId != offer.id ||
        _marketplace.activeConversationId != conversation) return;
    if (_marketplace.chatMessagesError != null) {
      showMessage(_marketplace.chatMessagesError!);
      return;
    }
    final sent = await _sendChatMessage('Could we meet on $proposal instead?');
    if (!current()) return;
    if (sent) showMessage('Time request sent in chat.');
    else showMessage('Could not send the time request. Open chat to try again.');
  }

  Future<void> _showBuyerDealTerms(Offer offer) async {
    final host = appNavigatorKey.currentState?.overlay?.context;
    if (host == null) return;
    await showModalBottomSheet<void>(
      context: host,
      sheetAnimationStyle: HocalistMotion.sheetStyle(host),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => ApprovedRealDealDetailsSheet(
        deal: ApprovedDealView.fromSelectedOffer(offer, buyer: true),
        offerMessage: (offer.acceptedRevision ?? offer.latestRevision).terms.message.trim(),
        photos: (offer.acceptedRevision ?? offer.latestRevision).terms.imageMediaIds,
        viewerIsSeller: false,
        onClose: () => Navigator.pop(sheet),
        hideUnavailableAction: true,
        onMeetingOptions: offer.status == OfferStatus.selected && !offer.requestClosed ? () { Navigator.pop(sheet); unawaited(_buyerDealOptions(offer)); } : null,
        onOpenMeeting: offer.status == OfferStatus.selected && !offer.requestClosed
            ? () {
                Navigator.pop(sheet);
                unawaited(_buyerHomeMeetingAction(offer));
              }
            : null,
      ),
    );
  }

  Future<void> _openBuyerOfferChat(BuyerOfferView view) async {
    if (_offerSelectionBusy) return;
    setState(() {
      _selectedBuyerOffer = view;
      _offerSelectionError = null;
    });
    if (view.isSelectable) {
      await _selectSelectedOffer();
      if (mounted && _offerSelectionError != null) showMessage(_offerSelectionError!);
      return;
    }
    final conversation = view.conversationId;
    if (conversation == null) {
      showMessage('This offer is no longer available.');
      return;
    }
    final epoch = _navigationEpoch;
    final user = widget.accountSession?.userId;
    await _marketplace.openChatConversation(conversation, offerId: view.offerId);
    if (!mounted || epoch != _navigationEpoch || user != widget.accountSession?.userId) return;
    if (_marketplace.chatMessagesError != null) {
      showMessage(_marketplace.chatMessagesError!);
      return;
    }
    setState(() {
      _selectedConversationDealId = view.offerId;
      _chatCounterpart = (name: view.sellerName, profileId: view.sellerProfileId);
    });
    go(AppPage.buyerChat);
  }

  List<Offer> _buyerHomeOffers = const [];
  bool _buyerHomeOffersReady = false;
  bool _showBuyerGestureTip = false;

  Future<void> _loadBuyerGestureTip({bool dismiss = false}) async {
    final user = widget.accountSession?.userId;
    if (user == null) return;
    if (dismiss) setState(() => _showBuyerGestureTip = false);
    final preferences = await SharedPreferences.getInstance();
    final key = 'buyer.requestGestureTip.dismissed.$user';
    if (dismiss) {
      await preferences.setBool(key, true);
    } else if (mounted && user == widget.accountSession?.userId) {
      setState(() => _showBuyerGestureTip = !(preferences.getBool(key) ?? false));
    }
  }
  final Map<String, Future<BuyerDealSeller>> _dealSellerReads = {};

  BuyerOfferView _buyerDealView(Offer offer) => BuyerOfferView.fromOffer(
    offer, agreedTerms: true,
    meeting: _marketplace.meetings.where((m) => m.offerId == offer.id && !m.isCancelled).firstOrNull,
    origin: _marketplace.buyerRequests.where((r) => r.id == offer.requestId).firstOrNull?.draft.location.coordinates,
  );

  Future<BuyerDealSeller> _loadDealSeller(String profileId) {
    final user = widget.accountSession?.userId;
    final cacheKey = '$user:$profileId';
    return _dealSellerReads.putIfAbsent(cacheKey, () async {
      try {
        final values = await Future.wait<Object?>([
          ProfilePresentationBackend(Supabase.instance.client).publicSeller(profileId),
          if (_reviewBackend != null)
            _reviewBackend!.loadReputation(profileId).then<PublicSellerReputation?>(
              (value) => value, onError: (Object _) => null,
            ),
        ]);
        if (widget.accountSession?.userId != user) throw StateError('Account changed');
        final profile = values.first as Map<String, dynamic>;
        final reputation = values.length > 1 ? values[1] as PublicSellerReputation : null;
        if (profile['available'] != true) throw StateError('Profile unavailable');
        return BuyerDealSeller(
          avatarId: profile['avatar_media_id'] as String?,
          verified: (profile['badges'] as List? ?? []).contains('Admin reviewed'),
          plan: switch (profile['plan_code'] ?? profile['plan']) {
            'pro' => PlanCode.pro,
            'elite' => PlanCode.elite,
            'free' => PlanCode.free,
            _ => null,
          },
          rating: reputation?.available == true ? reputation!.averageRating : null,
          reviewCount: reputation?.available == true ? reputation!.ratingCount : null,
            sales: (profile['completed_sales'] as num?)?.toInt() ??
            (reputation?.available == true ? reputation!.completedDeals : null),
        );
      } catch (_) {
        _dealSellerReads.remove(cacheKey);
        rethrow;
      }
    });
  }

  bool _homeMeetingActionBusy = false;
  bool _buyerDeclineBusy = false;
  final Map<String, ({String key, int revision})> _buyerDeclineIntents = {};

  Future<void> _declineBuyerOffer(BuyerOfferView offer) async {
    if (_buyerDeclineBusy) return;
    final host = appNavigatorKey.currentContext;
    final user = widget.accountSession?.userId;
    if (host == null || user == null) return;
    final confirmed = await showModalBottomSheet<bool>(context: host,
      isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (sheet) => BuyerModalSheet(title: 'Decline this offer?',
        subtitle: 'This ends this offer. Any existing conversation stays in Past deals. Your request remains open for other sellers.',
        onClose: () => Navigator.pop(sheet, false),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          BuyerPrimaryButton(label: 'Keep offer', onPressed: () => Navigator.pop(sheet, false)),
          const SizedBox(height: 10),
          BuyerSecondaryButton(label: 'Decline offer', color: const Color(0xffd92d20),
            onPressed: () => Navigator.pop(sheet, true)),
        ])));
    if (confirmed != true || !mounted || _buyerDeclineBusy || user != widget.accountSession?.userId) return;
    final intentId = '$user:${offer.offerId}';
    final intent = _buyerDeclineIntents.putIfAbsent(intentId, () => (
      key: LocalMarketplaceRepository.newStoreOperationKey('buyer-decline'), revision: offer.offerRevision));
    setState(() => _buyerDeclineBusy = true);
    try {
      final result = await createMarketplaceDataAdapter(client: Supabase.instance.client)
        .declineBuyerOffer(offerId: offer.offerId, expectedRevision: intent.revision, key: intent.key);
      if (!mounted || user != widget.accountSession?.userId) return;
      if (result.isFailure) {
        // Keep the same receipt identity through ambiguous retries.
        final error = result.errorOrNull!;
        if ({RepositoryFailureKind.conflict, RepositoryFailureKind.permissionDenied,
             RepositoryFailureKind.notFound, RepositoryFailureKind.validation}.contains(error.kind)) {
          _buyerDeclineIntents.remove(intentId);
        }
        showMessage('The offer could not be declined. If a meeting is already agreed, cancel it in Meeting details. Otherwise refresh this offer and retry.');
        return;
      }
      _buyerDeclineIntents.remove(intentId);
      await Future.wait([
        _refreshBuyerHomeOffers(background: true),
        if (_currentBuyerRequest?.id == offer.requestId) _marketplace.refreshBuyerOffers(offer.requestId),
        _marketplace.refreshMeetings(),
      ]);
      if (mounted && user == widget.accountSession?.userId) showMessage('Offer declined. Your request is still open.');
    } finally {
      if (mounted) setState(() => _buyerDeclineBusy = false);
    }
  }
  final Map<String, ({String key, int offerRevision, int? meetingRevision})> _offeredMeetingIntents = {};

  Offer? get _buyerChatOffer {
    final id = _selectedConversationDeal?.offerId;
    return [..._conversationOfferRecords, ..._marketplace.buyerOffers, ..._buyerHomeOffers]
      .where((offer) => offer.id == id).firstOrNull;
  }

  MeetingView? _meetingForOffer(String id) =>
    [..._conversationMeetingRecords, ..._marketplace.meetings]
      .where((meeting) => meeting.offerId == id).firstOrNull;

  String get _buyerChatMeetingLabel {
    final offer = _buyerChatOffer;
    final meeting = offer == null ? null : _meetingForOffer(offer.id);
    if (meeting?.isCancelled == true || (meeting?.hasAcceptedSchedule == true && meeting?.hasPendingSchedule != true)) return 'View meeting';
    if (meeting?.pendingSchedule?.proposedByUserId == widget.accountSession?.userId) return 'View meeting';
    return offer == null ? 'View deal' : 'Accept offer and meet';
  }

  Future<void> _buyerChatMeetingAction() async {
    final offer = _buyerChatOffer;
    if (offer == null) { await _openNextConversationAction(); return; }
    await _buyerHomeMeetingAction(offer);
  }

  Future<bool> _ensureBuyerMeetingRequest(String requestId) async {
    if (!_marketplace.isRequestsBacked) return true;
    if (!_marketplace.buyerRequests.any((r) => r.id == requestId)) {
      await _marketplace.refreshBuyerRequests();
    }
    if (!mounted) return false;
    if (!_marketplace.buyerRequests.any((r) => r.id == requestId)) {
      showMessage('We could not check your requested meeting place. Please try again.');
      return false;
    }
    return true;
  }

  Future<void> _buyerHomeMeetingAction(Offer offer, {bool reschedule = false, VoidCallback? onConfirmed}) async {
    if (_homeMeetingActionBusy || role != UserRole.buyer) return;
    final user = widget.accountSession?.userId;
    final originalPage = page;
    final epoch = _navigationEpoch;
    final existing = _meetingForOffer(offer.id);
    _homeMeetingActionBusy = true;
    try {
      if (reschedule || (existing?.hasAcceptedSchedule == true && existing?.hasPendingSchedule != true) || existing?.isCancelled == true ||
          (existing?.pendingSchedule != null && existing!.pendingSchedule!.proposedByUserId == user)) {
        await _openBuyerOfferChat(BuyerOfferView.fromOffer(offer));
        if (!mounted || user != widget.accountSession?.userId || _marketplace.activeChatOfferId != offer.id) return;
        await _openConversationMeeting(offerId: offer.id);
        // Without a meeting, the existing flow already opens its initial scheduling editor.
        if (reschedule && existing != null && mounted && page == AppPage.meetingDetails) {
          if (existing.pendingSchedule?.proposedByUserId == user) {
            showMessage('Waiting for the seller to respond to your proposed meeting.');
          } else {
            await _rescheduleMeeting();
          }
        }
        return;
      }
      final host = appNavigatorKey.currentContext;
      if (host == null) return;
      if (!await _requireMeetupVehicle('accept this offer') || !mounted ||
          !host.mounted || epoch != _navigationEpoch || user != widget.accountSession?.userId) return;
      final terms = (offer.acceptedRevision ?? offer.latestRevision).terms;
      final pending = existing?.pendingSchedule;
      if (!await _ensureBuyerMeetingRequest(offer.requestId) || !mounted ||
          epoch != _navigationEpoch || user != widget.accountSession?.userId) return;
      final approved = await confirmOfferedMeeting(host, title: offer.requestTitle ?? 'Your offer',
        preferredPlace: preferredPlaceToReview(
          request: _marketplace.buyerRequests.where((r) => r.id == offer.requestId).firstOrNull,
          requestId: offer.requestId, buyerUserId: user,
          proposedAddress: pending == null ? terms.place.address : pending.placeAddress,
          latitude: pending == null ? terms.place.latitude : pending.latitude,
          longitude: pending == null ? terms.place.longitude : pending.longitude),
        time: pending == null ? BuyerOfferView.fromOffer(offer, agreedTerms: true).meetingLabel
          : '${pending.date} · ${pending.startTime}',
        timezone: pending?.timezoneId ?? terms.schedule.timezoneId,
        place: pending?.placeAddress ?? pending?.placeLabel ?? terms.place.address ?? terms.place.label ?? 'Meeting place not provided');
      if (!approved || !mounted || epoch != _navigationEpoch || page != originalPage || user != widget.accountSession?.userId) return;
      onConfirmed?.call();
      await _openBuyerOfferChat(BuyerOfferView.fromOffer(offer));
      if (!mounted || user != widget.accountSession?.userId || _marketplace.activeChatOfferId != offer.id || page != AppPage.buyerChat) return;
      final selected = _selectedBuyerOffer;
      if (selected?.offerId != offer.id) return;
      final intent = _offeredMeetingIntents.putIfAbsent(offer.id, () => (
        key: LocalMarketplaceRepository.newStoreOperationKey('accept-offered-meeting'),
        offerRevision: selected!.offerRevision, meetingRevision: existing?.revision));
      final result = await _marketplace.acceptOfferedMeeting(offerId: offer.id,
        expectedOfferRevision: intent.offerRevision, expectedMeetingRevision: intent.meetingRevision, operationKey: intent.key);
      if (!result.outcomeUncertain) _offeredMeetingIntents.remove(offer.id);
      if (!mounted || user != widget.accountSession?.userId || _marketplace.activeChatOfferId != offer.id) return;
      if (!result.isSuccess) {
        showMessage(result.error ?? 'Could not confirm the meeting. Try again.');
        unawaited(_loadConversationDeals(force: true));
        return;
      }
      _adoptConversationMeeting(result.meeting!);
      await _loadConversationDeals(force: true);
      if (!mounted || user != widget.accountSession?.userId || page != AppPage.buyerChat || _marketplace.activeChatOfferId != offer.id) return;
      showMessage('Meeting confirmed. The seller has been notified.');
      await _openMeetingById(result.meeting!.meetingId);
    } finally {
      _homeMeetingActionBusy = false;
      if (mounted) unawaited(_refreshBuyerHomeOffers(background: true));
    }
  }

  Future<void> _buyerDealOptions(Offer offer) async {
    final host = appNavigatorKey.currentContext;
    if (host == null) return;
    final action = await showModalBottomSheet<String>(context: host,
      isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (sheet) => BuyerModalSheet(title: 'Your offer',
        subtitle: offer.requestTitle, onClose: () => Navigator.pop(sheet),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          BuyerPrimaryButton(label: 'Reschedule', onPressed: () => Navigator.pop(sheet, 'reschedule')),
          const SizedBox(height: 10),
          BuyerSecondaryButton(label: 'Decline offer', onPressed: () => Navigator.pop(sheet, 'decline')),
        ])));
    if (!mounted) return;
    if (action == 'reschedule') await _buyerHomeMeetingAction(offer, reschedule: true);
    if (action == 'decline') await _declineBuyerOffer(BuyerOfferView.fromOffer(offer));
  }
  List<List<String>>? _cachedHomeRows;
  String? _cachedHomeIdentity;
  bool? _cachedHomeSeller;
  String? _homeSnapshotFingerprint;
  bool _homePaintRecorded = false;
  bool _freshHomePaintRecorded = false;

  bool _homeHasFreshData(bool seller) =>
      _marketplace.meetingsLoaded &&
      (seller ? _marketplace.sellerOffersLoaded
          : _marketplace.buyerRequestsLoaded && _buyerHomeOffersReady);

  void _restoreHomeSnapshot() {
    final session = widget.accountSession;
    final user = session?.userId;
    if (!homeCacheEnabled || user == null) return;
    final seller = session?.selectedRole == HocalistRole.seller;
    if (_cachedHomeIdentity == user && _cachedHomeSeller == seller) return;
    _cachedHomeIdentity = user;
    _cachedHomeSeller = seller;
    _cachedHomeRows = null;
    _homeSnapshotFingerprint = null;
    unawaited(HomeReadCache.instance.snapshot(user, seller).then((rows) {
      if (mounted && widget.accountSession?.userId == user &&
          _cachedHomeSeller == seller && rows != null && !_homeHasFreshData(seller)) {
        setState(() => _cachedHomeRows = rows);
      }
    }));
  }

  List<List<String>>? _visibleHomeSnapshot(bool seller) {
    if (!homeCacheEnabled || _cachedHomeSeller != seller ||
        _cachedHomeIdentity != widget.accountSession?.userId) return null;
    final fresh = _homeHasFreshData(seller);
    final rows = fresh ? null : _cachedHomeRows;
    if ((fresh && !_freshHomePaintRecorded) ||
        (!_homePaintRecorded && rows?.isNotEmpty == true)) {
      _homePaintRecorded = true;
      if (fresh) _freshHomePaintRecorded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) debugPrint('HOCALIST_HOME ${fresh ? 'fresh' : 'cached'} frame ${homeLaunchClock.elapsedMilliseconds} ms');
      });
    }
    return rows;
  }

  void _recordHomeSnapshot() {
    final user = widget.accountSession?.userId;
    final seller = role == UserRole.seller;
    if (!homeCacheEnabled || user == null ||
        widget.accountSession?.phase != AccountAccessPhase.active ||
        _cachedHomeIdentity != user || _cachedHomeSeller != seller ||
        !_homeHasFreshData(seller)) return;
    final offers = seller ? _marketplace.sellerOffers : _buyerHomeOffers;
    final active = offers.where((offer) =>
        isHomeDealInProgress(offer, _meetingForOffer(offer.id)));
    final rows = <List<String>>[
      if (!seller)
        for (final request in _marketplace.buyerRequests.where((r) =>
            r.status != RequestStatus.closed && r.status != RequestStatus.cancelled).take(2))
          ['My requests', request.draft.title, ''],
      for (final offer in active.take(3))
        ['Deals in progress', offer.requestTitle ?? 'Offer',
          (offer.acceptedRevision ?? offer.latestRevision).terms.imageMediaIds.firstOrNull ?? ''],
      for (final meeting in _marketplace.meetings.where((m) =>
          m.matchesParticipantRole(user, seller: seller) && m.isUpcomingAt(DateTime.now())).take(2))
        ['Upcoming meetings', meeting.offerSummary?.title ?? 'Meetup',
          (offers.where((o) => o.id == meeting.offerId).firstOrNull?.latestRevision
              .terms.imageMediaIds.firstOrNull ?? '')],
    ];
    final fingerprint = jsonEncode(rows);
    if (_homeSnapshotFingerprint == fingerprint) return;
    _homeSnapshotFingerprint = fingerprint;
    unawaited(HomeReadCache.instance.saveSnapshot(user, seller, rows));
  }

  bool _buyerHomeOffersLoading = false;
  Future<void>? _buyerHomeRead;
  String? _buyerHomeOffersError;
  int _buyerHomeOffersGeneration = 0;

  Future<void> _refreshBuyerHomeOffers({bool background = false}) {
    return _buyerHomeRead ??= _readBuyerHomeOffers(background: background)
        .whenComplete(() { _buyerHomeRead = null; });
  }

  Future<void> _readBuyerHomeOffers({bool background = false}) async {
    final repository = _marketplace;
    final backend = repository.buyerOffersBackend;
    if (backend == null || role != UserRole.buyer) return;
    final generation = ++_buyerHomeOffersGeneration;
    final user = widget.accountSession?.userId;
    if (!background) setState(() { _buyerHomeOffersLoading = true; _buyerHomeOffersError = null; });
    try {
      await repository.refreshBuyerRequests(background: background);
      if (!mounted || generation != _buyerHomeOffersGeneration || user != widget.accountSession?.userId) return;
      if (repository.buyerRequestsError != null) throw StateError('requests unavailable');
      final ids = {
        for (final r in repository.buyerRequests)
          if (r.status != RequestStatus.closed && r.status != RequestStatus.cancelled) r.id,
        for (final m in repository.meetings)
          if (m.isUpcomingAt(DateTime.now())) m.requestId,
      };
      final rows = <Offer>[];
      final pending = ids.toList();
      for (var index = 0; index < pending.length; index += 4) {
        final group = pending.skip(index).take(4);
        final replies = await Future.wait(group.map(backend.loadRequestOffers));
        if (!mounted || generation != _buyerHomeOffersGeneration || user != widget.accountSession?.userId) return;
        rows.addAll(replies.expand((batch) => batch));
      }
      rows.sort((a, b) => b.stamp.updatedAt.compareTo(a.stamp.updatedAt));
      if (!mounted || generation != _buyerHomeOffersGeneration || user != widget.accountSession?.userId) return;
      setState(() {
        _buyerHomeOffers = rows;
        _buyerHomeOffersReady = true;
        _buyerHomeOffersError = null;
      });
      _recordHomeSnapshot();
    } catch (_) {
      if (mounted && generation == _buyerHomeOffersGeneration && user == widget.accountSession?.userId) {
        if (!background) setState(() { _buyerHomeOffersError = 'Please retry to load your offers.'; });
      }
    } finally {
      if (mounted && generation == _buyerHomeOffersGeneration && user == widget.accountSession?.userId) {
        setState(() => _buyerHomeOffersLoading = false);
      }
    }
  }

  Future<void> _openSellerOffer(Offer record) async {
    if (_openingSellerOfferChat) return;
    final offer = _sellerOfferView(record);
    _selectedSellerOffer = offer;
    if (offer.isWithdrawable && !record.requestClosed && record.conversationId == null) {
      await _editSelectedSellerOffer(record, offer);
      return;
    }
    if (offer.conversationId == null) {
      await _showSellerDealTerms(record);
      return;
    }
    final epoch = _navigationEpoch;
    final conversationId = offer.conversationId;
    _openingSellerOfferChat = true;
    try {
      if (!await _requireMeetupVehicle('chat with this buyer') ||
          !mounted || epoch != _navigationEpoch || role != UserRole.seller) return;
      await _marketplace.openChatConversation(conversationId!, offerId: offer.offerId);
      if (!mounted ||
          epoch != _navigationEpoch || role != UserRole.seller ||
          _selectedSellerOffer?.offerId != offer.offerId ||
          _marketplace.activeConversationId != conversationId) {
        return;
      }
      if (_marketplace.chatMessagesError != null) {
        showMessage(_marketplace.chatMessagesError!);
        return;
      }
      setState(() {
        _chatSendError = null;
        _selectedConversationDealId = offer.offerId;
      });
      go(AppPage.sellerConversation, focusChatOffer: offer.offerId);
    } on StoreBackendException catch (error) {
      if (mounted) showMessage(error.message);
    } finally {
      _openingSellerOfferChat = false;
    }
  }

  /// Authoritative chat history mapped to the approved bubble entries.
  final Map<String, String> _confirmedChatReads = {};
  final Set<String> _chatReadsInFlight = {};
  final Map<String, DateTime> _chatReadAttempts = {};

  Future<void> _markVisibleChatRead() async {
    if (!mounted ||
        (page != AppPage.buyerChat && page != AppPage.sellerConversation) ||
        (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)) {
      return;
    }
    final repository = _marketplace;
    final conversation = repository.activeConversationId;
    if (conversation == null || repository.chatMessagesLoading ||
        repository.chatMessagesError != null || repository.chatMessages.isEmpty) {
      return;
    }
    final offer = repository.activeChatOfferId;
    final enquiry = repository.activeChatEnquiryId;
    if (repository.dealThreadsActive && offer == null && enquiry == null &&
        repository.chatInbox.any((row) =>
            row.conversation.id == conversation && row.conversation.requestId != null)) {
      return;
    }
    final scope = '${widget.accountSession?.userId}/$conversation/$offer/$enquiry';
    final last = repository.chatMessages.last.id;
    if (_confirmedChatReads[scope] == last || _chatReadsInFlight.contains(scope)) return;
    final previous = _chatReadAttempts[scope];
    if (previous != null && DateTime.now().difference(previous).inSeconds < 2) return;
    _chatReadAttempts[scope] = DateTime.now();
    _chatReadsInFlight.add(scope);
    try {
      if (await repository.markChatRead(last)) {
        _confirmedChatReads[scope] = last;
        _chatReadAttempts.remove(scope);
      }
    } finally {
      _chatReadsInFlight.remove(scope);
    }
  }

  List<ApprovedConversationEntry>? _realConversationEntries({bool includeOfferPitch = false}) {
    if (!_marketplace.isChatBacked ||
        _marketplace.activeConversationId == null) {
      return null;
    }
    final viewerId = widget.accountSession?.userId;
    final conversationId = _marketplace.activeConversationId;
    final offerId = _marketplace.activeChatOfferId ??
        (_conversationDealsFor == conversationId ? _selectedConversationDeal?.offerId : null);
    final pitchRevision = includeOfferPitch && offerId != null &&
            _marketplace.activeChatEnquiryId == null
        ? [
            if (_selectedMeetingOffer case final selected?)
              if (selected.conversationId == conversationId)
                selected.offer,
            ..._conversationOfferRecords,
            ..._marketplace.buyerOffers,
            ..._buyerHomeOffers,
          ]
              .where((offer) => offer.id == offerId && offer.buyerUserId == viewerId)
              .firstOrNull?.revisions.firstOrNull
        : null;
    final pitch = pitchRevision?.terms.message.trim() ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_markVisibleChatRead());
    });
    return [
      if (pitchRevision != null && pitchRevision.sequence == 1 &&
          pitch.isNotEmpty && !offerPitchContainsPhone(pitch))
        ApprovedConversationEntry(
          isOutgoing: false,
          time: conversationTimeLabel(pitchRevision.createdAt),
          sentAt: pitchRevision.createdAt,
          text: pitch,
        ),
      // Render the saved pitch above actual chat history. Only actual messages
      // have delivery state and go through the chat and HocaCredit backend.
      for (final message in _marketplace.chatMessages)
        ApprovedConversationEntry(
          isOutgoing: message.senderUserId == viewerId,
          isRead: message.readByCounterpart,
          time: conversationTimeLabel(message.sentAt),
          sentAt: message.sentAt,
          text: message.text,
          attachmentLabel: message.attachments.isEmpty
              ? null
              : message.attachments.length == 1
              ? message.attachments.first.fileName
              : '${message.attachments.length} photos',
          attachmentIsImage: message.attachments.isNotEmpty,
          attachmentMediaIds: message.attachments
              .map((attachment) => attachment.id)
              .toList(growable: false),
        ),
    ];
  }

  /// Picks one chat photo, uploads it to the authorized `chat` purpose and
  /// sends it through the attachment path. Only reachable while the repository
  /// reports `chatAttachmentsSupported`; the outcome message stays singular.
  Future<void> _suggestChatMeetup(String dealId) async {
    final deal = _conversationDeals?.where((row) => row.id == dealId).firstOrNull;
    if (deal == null || !deal.canSuggestMeetup || _meetingBusy) return;
    final meeting = _conversationMeetingRecords.where((row) =>
        row.conversationId == _marketplace.activeConversationId &&
        row.meetingId == deal.meetingId).firstOrNull;
    if (meeting != null) {
      await _rescheduleMeeting(target: meeting);
    } else if (deal.meetingId == null && deal.offerId != null) {
      await _openConversationMeeting(offerId: deal.offerId);
    }
  }

  Future<void> _pickAndSendChatAttachment({
    ImageSource source = ImageSource.gallery,
  }) async {
    if (!_marketplace.chatAttachmentsSupported || _chatSending) return;
    if (_marketplace.hasUnconfirmedChatAttachment) {
      showMessage('Retry or discard the earlier photo first.');
      return;
    }
    final repository = _marketplace;
    final conversationId = repository.activeConversationId;
    final offerId = repository.activeChatOfferId;
    final enquiryId = repository.activeChatEnquiryId;
    final sendScope = _chatSendScope;
    final userId = widget.accountSession?.userId;
    if (conversationId == null || userId == null) return;
    if (role == UserRole.seller && !await _requireMeetupVehicle('chat with this buyer')) return;
    if (!mounted || userId != widget.accountSession?.userId || sendScope != _chatSendScope) return;
    final upload = configuredImageUpload('chat');
    if (upload == null) {
      showMessage('Photo upload is unavailable. Try again later.');
      return;
    }
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      showMessage('The photo picker is unavailable on this device.');
      return;
    }
    if (picked == null || !mounted) return;
    setState(() {
      _chatSending = true;
      _chatSendError = null;
    });
    try {
      final bytes = preparePrivatePhoto(await picked.readAsBytes());
      if (bytes.length > 4 * 1024 * 1024) {
        if (!mounted) return;
        setState(() => _chatSending = false);
        showMessage('Choose a photo smaller than 4 MB.');
        return;
      }
      final mediaId = await upload(bytes, newMediaUploadKey());
      if (!mounted) return;
      // The delayed upload must never land in another session or chat. A
      // switched session discards it; a switched conversation keeps it with the
      // original conversation for an explicit retry there.
      if (!identical(repository, _marketplace) ||
          widget.accountSession?.userId != userId) {
        setState(() => _chatSending = false);
        showMessage('Your session changed. The photo was not sent.');
        return;
      }
      final result = await repository.sendChatAttachment(
        text: '',
        mediaIds: [mediaId],
        expectedConversationId: conversationId,
        expectedOfferId: offerId,
        expectedEnquiryId: enquiryId,
      );
      if (!mounted) return;
      setState(() {
        _chatSending = false;
        if (!result.isSuccess &&
            repository.isActiveConversation(conversationId)) {
          _chatSendFeedback.setError(
            sendScope, result.error ?? 'The photo could not be sent.',
          );
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _chatSending = false);
      showMessage('The photo could not be uploaded. Try again.');
    }
  }

  /// Retries the retained attachment for the active conversation without
  /// uploading the image again.
  Future<void> _retryChatAttachment() async {
    if (_chatSending) return;
    final repository = _marketplace;
    final conversationId = repository.activeConversationId;
    final sendScope = _chatSendScope;
    if (conversationId == null) return;
    setState(() {
      _chatSending = true;
      _chatSendError = null;
    });
    final result = await repository.retryChatAttachment();
    if (!mounted) return;
    setState(() {
      _chatSending = false;
      if (!result.isSuccess &&
          repository.isActiveConversation(conversationId)) {
        _chatSendFeedback.setError(
          sendScope, result.error ?? 'The photo could not be sent.',
        );
      }
    });
  }

  void _discardChatAttachment() {
    _marketplace.discardChatAttachment();
    if (mounted) setState(() {});
  }

  Future<bool> _sendChatMessage(String text) async {
    if (!_marketplace.isChatBacked) {
      if (text.isNotEmpty) showMessage('Message sent.');
      return true;
    }
    if (_chatSending) return false;
    final conversationId = _marketplace.activeConversationId;
    final sendScope = _chatSendScope;
    if (role == UserRole.seller && !await _requireMeetupVehicle('chat with this buyer')) return false;
    if (!mounted || _chatSending || sendScope != _chatSendScope) return false;
    setState(() {
      _chatSending = true;
      _chatSendError = null;
    });
    final result = await _marketplace.sendChatMessage(text);
    if (!mounted) return false;
    setState(() {
      _chatSending = false;
      if (!result.isSuccess &&
          conversationId == _marketplace.activeConversationId) {
        _chatSendFeedback.setError(
          sendScope, result.error ?? 'The message could not be sent.',
        );
      }
    });
    return result.isSuccess &&
        conversationId == _marketplace.activeConversationId &&
        sendScope == _chatSendScope;
  }

  Future<void> _toggleChatMute(bool muted) async {
    if (!_marketplace.isChatBacked) return;
    final applied = await _marketplace.setChatMuted(muted);
    if (!mounted) return;
    showMessage(
      applied
          ? (muted ? 'Chat messages muted.' : 'Chat messages unmuted.')
          : 'Mute could not be saved. Try again.',
    );
  }

  Future<void> _refreshMeetingReviewEligibility(String meetingId, String requestId) async {
    final userId = widget.accountSession?.userId;
    if (role != UserRole.buyer || _reviewBackend == null || userId == null) return;
    try {
      final eligibility = await _reviewBackend!.loadEligibility(requestId);
      if (!mounted || userId != widget.accountSession?.userId ||
          _marketplace.meetingDetail?.meetingId != meetingId) {
        return;
      }
      setState(() => _meetingReviewDue[meetingId] = eligibility.eligible && !eligibility.hasReview);
    } catch (_) {
      // Leave review unavailable until eligibility can be verified.
    }
  }

  Future<int> _loadBuyerRequestPotentialReward(String requestId) {
    final backend = createConfiguredCommercialWalletBackend();
    if (backend is CommercialRequestRewardBackend) {
      return (backend as CommercialRequestRewardBackend).loadPotentialReward(requestId);
    }
    return Future.error(const CommercialUnavailableException('The reward estimate is unavailable.'));
  }

  void _refreshBuyerOffersIfNeeded() {
    final request = _currentBuyerRequest;
    if (request == null || !_marketplace.isBuyerOffersBacked) return;
    unawaited(_marketplace.refreshMeetings(background: true));
    if (_marketplace.buyerOffersRequestId == request.id &&
        !_marketplace.buyerOffersLoading) {
      return;
    }
    unawaited(_marketplace.refreshBuyerOffers(request.id));
  }

  SellerOfferView _sellerOfferView(Offer offer) {
    String? title;
    for (final lead in _marketplace.sellerLeads) {
      if (lead.requestId == offer.requestId) {
        title = lead.title;
        break;
      }
    }
    return SellerOfferView.fromOffer(offer, requestTitle: title);
  }

  String? _offerBusinessAddress() {
    final address = _sellerBusinessAddress;
    if (address?.line1 == null || address!.line1!.trim().isEmpty) {
      return null;
    }
    return [
      address.line1,
      address.city,
      address.state,
    ].whereType<String>().join(', ');
  }

  Future<void> _addOfferBusinessAddress() async {
    final host = appNavigatorKey.currentState?.overlay?.context;
    if (widget.accountSession == null || host == null) return;
    await showModalBottomSheet<void>(context: host, isScrollControlled: true, useSafeArea: true,
      backgroundColor: Colors.transparent, builder: (sheet) => _businessAddressEditor(onDiscard: () => Navigator.pop(sheet)));
  }

  Future<void> _editSelectedSellerOffer(Offer offer, SellerOfferView selected) async {
    final host = appNavigatorKey.currentState?.overlay?.context;
    if (host == null) return;
    final eligibility = createConfiguredEntitlementBackend()?.loadEntitlement().then(
      (view) => view.effectivePlan == PlanCode.pro || view.effectivePlan == PlanCode.elite,
      onError: (Object error) => false,
    ) ?? Future.value(false);
    final lead = _recentSellerLeads.where((row) => row.requestId == offer.requestId).firstOrNull;
    final changed = await showModalBottomSheet<Offer>(
      context: host,
      sheetAnimationStyle: HocalistMotion.sheetStyle(host),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SellerOfferRevisionEditor(
        offer: offer, lead: lead, withdrawalEligibility: eligibility,
        uploadImage: configuredImageUpload('offer'), choosePlace: _chooseOfferPlace,
        resolveBusiness: _resolveBusinessPlace, businessAddress: _offerBusinessAddress,
        addBusinessAddress: _addOfferBusinessAddress,
        onWithdraw: () async {
          final intent = '${offer.id}:${offer.stamp.revision}';
          if (_withdrawOfferId != intent || _withdrawKey == null) {
            _withdrawOfferId = intent;
            _withdrawKey = LocalMarketplaceRepository.newStoreOperationKey('offer-withdraw');
          }
          final result = await _marketplace.withdrawSellerOffer(
            offerId: offer.id, expectedOfferRevision: offer.stamp.revision, operationKey: _withdrawKey!,
          );
          if (!result.outcomeUncertain) _withdrawKey = null;
          return result;
        },
        onSave: (terms, key) => _marketplace.reviseSellerOffer(
          offerId: offer.id,
          expectedOfferRevision: offer.stamp.revision,
          terms: terms,
          operationKey: key,
        ),
      ),
    );
    if (!mounted ||
        changed == null ||
        _selectedSellerOffer?.offerId != changed.id) {
      return;
    }
    setState(
      () => _selectedSellerOffer = SellerOfferView.fromOffer(
        changed,
        requestTitle: selected.requestTitle,
      ),
    );
    showMessage(changed.status == OfferStatus.withdrawn ? 'Offer withdrawn.' : 'Updated offer sent to the buyer.');
  }

  /// Selects the offer shown on the buyer offer detail screen. A changed offer
  /// intent allocates a new operation key; an uncertain outcome keeps the
  /// original key until it is reconciled.
  Future<void> _selectSelectedOffer() async {
    final view = _selectedBuyerOffer;
    if (view == null || !_marketplace.isBuyerOffersBacked) {
      commit(
        next: AppPage.buyerChat,
        message: 'Deal chat opened.',
        update: () {
          offerSelected = true;
          _marketplace.updateOfferStatus(LocalOfferStatus.selected);
        },
      );
      return;
    }
    if (_offerSelectionBusy) return;
    final selectionEpoch = _navigationEpoch;
    final selectionUser = widget.accountSession?.userId;
    bool currentSelection() =>
        mounted &&
        selectionEpoch == _navigationEpoch &&
        selectionUser == widget.accountSession?.userId &&
        _selectedBuyerOffer?.offerId == view.offerId;
    if (!view.isSelectable) {
      setState(
        () => _offerSelectionError = 'This offer can no longer be selected.',
      );
      return;
    }
    if (_offerSelectionOfferId != view.offerId) {
      _offerSelectionOfferId = view.offerId;
      _offerSelectionKey = LocalMarketplaceRepository.newStoreOperationKey(
        'offer-select',
      );
      _offerSelectionUncertain = false;
    }
    setState(() {
      _offerSelectionBusy = true;
      _offerSelectionError = null;
    });
    final result = await _marketplace.selectBuyerOffer(
      offerId: view.offerId,
      revisionId: view.revisionId,
      expectedOfferRevision: view.offerRevision,
      operationKey: _offerSelectionKey!,
    );
    if (!currentSelection()) {
      if (mounted) setState(() => _offerSelectionBusy = false);
      return;
    }
    if (result.isSuccess) {
      final selected = result.offer!;
      final conversationId = result.conversationId ?? selected.conversationId;
      if (conversationId != null) {
        _selectedMeetingOffer = (
          conversationId: conversationId,
          offer: selected,
        );
      }
      if (conversationId != null && _marketplace.isChatBacked) {
        await _marketplace.openChatConversation(conversationId,offerId:selected.id);
        if (!currentSelection()) {
          if (mounted) setState(() => _offerSelectionBusy = false);
          return;
        }
      }
      _offerSelectionKey = null;
      _offerSelectionOfferId = null;
      _offerSelectionUncertain = false;
      setState(() {
        _offerSelectionBusy = false;
        _selectedBuyerOffer = BuyerOfferView.fromOffer(selected);
        _selectedConversationDealId = selected.id;
        offerSelected = true;
      });
      _saveSession();
      commit(
        next: AppPage.buyerChat,
        message: 'Deal chat opened.',
        update: () {},
      );
      return;
    }
    setState(() {
      _offerSelectionBusy = false;
      _offerSelectionError = result.error;
      _offerSelectionUncertain = result.outcomeUncertain;
      if (!result.outcomeUncertain) {
        _offerSelectionKey = null;
        _offerSelectionOfferId = null;
      }
    });
  }

  /// Buyer identifies the accepted seller they purchased from. Only that
  /// seller can complete the request PIN; the server owns the one-purchase
  /// rule. A changed intent uses a new key; an uncertain outcome keeps the
  /// original key until it is reconciled.
  Future<void> _chooseSelectedPurchaseSeller() async {
    final view = _selectedBuyerOffer;
    if (view == null || !_marketplace.isBuyerOffersBacked) return;
    if (_purchaseSelectionBusy) return;
    final epoch = _navigationEpoch;
    if (!await _requireMeetupVehicle('accept this offer')) {
      if (mounted && epoch == _navigationEpoch && _selectedBuyerOffer?.offerId == view.offerId) {
        setState(() => _purchaseSelectionError = 'Add your vehicle details to accept this offer.');
      }
      return;
    }
    if (!mounted || epoch != _navigationEpoch || _selectedBuyerOffer?.offerId != view.offerId || _purchaseSelectionBusy) return;
    if (_purchaseSelectionOfferId != view.offerId) {
      _purchaseSelectionOfferId = view.offerId;
      _purchaseSelectionKey = LocalMarketplaceRepository.newStoreOperationKey(
        'purchase-select',
      );
    }
    setState(() {
      _purchaseSelectionBusy = true;
      _purchaseSelectionError = null;
    });
    final result = await _marketplace.selectBuyerPurchaseSeller(
      offerId: view.offerId,
      expectedOfferRevision: view.offerRevision,
      operationKey: _purchaseSelectionKey!,
    );
    if (!mounted) return;
    if (result.isSuccess) {
      _purchaseSelectionKey = null;
      _purchaseSelectionOfferId = null;
      setState(() {
        _purchaseSelectionBusy = false;
        _selectedBuyerOffer = BuyerOfferView.fromOffer(result.offer!);
        final chosen = result.offer!;
        if (_marketplace.activeConversationId == chosen.conversationId) {
          ++_conversationDealsGeneration;
          _conversationDealsLoading = false;
          _conversationOfferRecords = [
            chosen,
            ..._conversationOfferRecords.where((o) => o.id != chosen.id),
          ];
          _conversationDeals = _conversationDeals
              ?.map(
                (row) => row.offerId == chosen.id && row.meetingId == null
                    ? ApprovedDealView.fromSelectedOffer(chosen, buyer: true)
                    : row,
              )
              .toList();
        }
        if (chosen.conversationId != null) {
          _selectedMeetingOffer = (
            conversationId: chosen.conversationId!,
            offer: chosen,
          );
        }
      });
      showMessage('You chose this seller for the final purchase.');
      return;
    }
    setState(() {
      _purchaseSelectionBusy = false;
      _purchaseSelectionError = result.error;
      if (!result.outcomeUncertain) {
        _purchaseSelectionKey = null;
        _purchaseSelectionOfferId = null;
      }
    });
  }

  Future<void> _chooseMeetingPurchaseSeller() async {
    final meeting = _marketplace.meetingDetail;
    final userId = widget.accountSession?.userId;
    final epoch = _navigationEpoch;
    if (meeting == null ||
        meeting.buyerUserId != userId ||
        _purchaseSelectionBusy) {
      return;
    }
    final offer = await createMarketplaceDataAdapter(
      client: Supabase.instance.client,
    ).fetchOffer(offerId: meeting.offerId);
    if (!mounted ||
        epoch != _navigationEpoch ||
        userId != widget.accountSession?.userId ||
        meeting.meetingId != _marketplace.meetingDetail?.meetingId) {
      return;
    }
    if (offer.isFailure) {
      showMessage('Could not load this offer. Please try again.');
      return;
    }
    _selectedBuyerOffer = BuyerOfferView.fromOffer(offer.valueOrNull!);
    await _chooseSelectedPurchaseSeller();
    if (!mounted ||
        userId != widget.accountSession?.userId ||
        epoch != _navigationEpoch) {
      return;
    }
    final refreshed = await _marketplace.loadMeeting(meeting.meetingId);
    if (refreshed != null) _adoptConversationMeeting(refreshed);
    if (_purchaseSelectionError != null) showMessage(_purchaseSelectionError!);
  }

  AppPage _upgradedDestination(AppPage requested, {UserRole? forRole}) {
    return upgradedDestinationFor(requested, forRole ?? role);
  }

  Future<void> logout() async {
    final session = widget.accountSession;
    if (session != null) {
      try {
        await session.logout();
      } on AccountActionException catch (error) {
        if (mounted) showMessage(error.message);
      }
      // The real account gate owns navigation after sign-out.
      return;
    }
    setState(() {
      authenticated = false;
      history.clear();
      page = AppPage.welcome;
    });
    _saveSession();
  }

  /// Persists the edited display name through the real account command when a
  /// session is attached; prototype mode keeps the local value only.
  Future<bool> _saveProfileName(String value, {required bool seller}) async {
    final session = widget.accountSession;
    if (session == null) return true;
    try {
      await session.updateDisplayName(value);
      if (mounted) showMessage('Profile name saved.');
      return true;
    } on AccountActionException catch (error) {
      if (mounted) {
        showMessage(error.message);
        setState(() => _adoptAccountSession(session));
      }
      return false;
    }
  }

  void submitBuyerRequest() {
    setState(() {
      requestPosted = true;
      history.clear();
      page = AppPage.buyerRequestDetail;
    });
    _saveSession();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showRequestPostedDialog();
    });
  }

  void _showRequestPostedDialog() {
    final dialogContext = appNavigatorKey.currentContext;
    if (dialogContext == null || !mounted) return;
    showDialog<void>(
      context: dialogContext,
      animationStyle: HocalistMotion.dialogStyle(dialogContext),
      builder: (popupContext) => ApprovedRequestPostedDialog(
        onViewRequest: () => Navigator.of(popupContext).pop(),
        onHome: () {
          Navigator.of(popupContext).pop();
          resetTo(AppPage.buyerDashboard);
        },
      ),
    );
  }

  /// Opens the place-capture sheet for a real offer and maps the confirmed
  /// place to the offer form's place value. Manual entry stays available when
  /// Places is unconfigured or fails.
  PlaceCaptureResult? _primarySavedPlace(bool seller) {
    final address = seller ? _sellerBusinessAddress : _buyerHomeAddress;
    if (address == null || address.isEmpty) return null;
    return PlaceCaptureResult(label: seller ? 'Business / service location' : 'Home',
      address: [address.line1,address.line2,address.city,address.state,address.postalCode,address.country]
        .whereType<String>().where((p)=>p.trim().isNotEmpty).join(', '),
      postalAddress: address, source: PlaceCaptureSource.manual);
  }

  Future<SavedPlaceChoice?> _pickSavedPlace(BuildContext context, {
    required bool seller, PlaceCaptureResult? initial, bool manage = false,
  }) async {
    final identity = widget.accountSession?.userId;
    Future<PlaceCaptureResult?> capture(PlaceCaptureResult? value) => showPlaceCaptureSheet(
      context: context, initial: value, places: _placesRepository,
      requireTimezone: !manage, privateAddress: !seller, savingPlace: manage,
      loadAreas: widget.accountSession == null ? null : _loadConfiguredAreas,
      locationReader: readForegroundLocation);
    if (identity == null) {
      final result = await capture(initial);
      return result == null ? null : SavedPlaceChoice(result);
    }
    var choice = await showSavedPlacesSheet(context: context,
      repository: SavedPlacesBackend(Supabase.instance.client), capture: capture,
      primary: _primarySavedPlace(seller), primaryLabel: seller ? 'Business / service location' : 'Home',
      initial: initial, manage: manage, seller: seller);
    if (!mounted || widget.accountSession?.userId != identity) return null;
    if (choice != null && (seller || !choice.primary) && (choice.place.timezoneId?.isEmpty ?? true)) {
      if (!context.mounted) return null;
      final confirmed = await capture(choice.place);
      choice = confirmed == null ? null : SavedPlaceChoice(confirmed, primary: choice.primary);
    }
    return choice;
  }

  Future<void> _previewPublicProfile(bool seller) async {
    final account = widget.accountSession;
    final host = appNavigatorKey.currentContext;
    if (account == null || host == null) return;
    void popup(String title, Widget child) => showProfileEditor(host, title, child, seller: seller);

        final id=account.profile?.membershipId;
        if(id==null)return;
        if(!seller){
          final backend=_discoveryBackend;if(backend==null)return;
          popup('Public profile preview',BuyerPublicProfilePage(reviews:BuyerReviewsBackend(Supabase.instance.client,id),embedded:true,onBack:()=>Navigator.of(host).pop(),load:()=>backend.loadPublicProfile(id),
            loadAvatar:()async=>(await _profileAvatarBackend?.loadMemberAvatar(id))?.imageMediaId));
          return;
        }
        final store = createConfiguredSavedBackend(account.userId!);
        popup('Public profile preview', FutureBuilder<PublicSellerReputation?>(
          future: _reviewBackend?.loadReputation(id),
          builder: (context, snapshot) => SellerPublicProfileView(
            embedded: true,
            name: sellerName,
            onBack: () => Navigator.of(host).pop(),
            load: () => ProfilePresentationBackend(Supabase.instance.client).publicSeller(id),
            reputation: snapshot.data,
            reputationLoading: snapshot.connectionState == ConnectionState.waiting,
            listings: store == null ? null : PublicSellerListings(
              repository: store.adapter, sellerProfileId: id,
            ),
          ),
        ));
  }

  Widget _profileOverview(bool seller) {
    final account = widget.accountSession!;
    final host = appNavigatorKey.currentContext!;
    final profile = account.profile;
    final trusted = _trustedMeetup;
    final usernameFooter = trusted == null ? null : TrustedUsername(
      service: trusted, onDark: true, readOnly: true,
    );
    final categoryBackend = createConfiguredProfileCategoriesBackend();
    void popup(String title, Widget child) => showProfileEditor(host, title, child, seller: seller);
    Widget details() => ProfileDetailsEditor(seller: seller, readCurrent: () => account.profile,
      readDisplayName: () => seller ? sellerName : buyerName,
      onSave: account.updateProfileDetails, areaReadOnly: seller, hideRadius: seller,
      onSaved: () { if(mounted)setState((){}); });
    final vehicle = _meetupSafety == null ? null : _editMeetupVehicle;
    final liveSharing = _meetupSafety == null ? null : _openLiveMeetupShares;
    void openAddresses() => _openAddresses(seller);
    return ProfileOverviewPage(
      key: ValueKey('profile-overview-${account.userId}-$seller'),
      menuBuilder: (edit, visibility, categories) => seller
          ? SellerEditProfileMenu(onDetails: edit, onVisibility: visibility, onCategories: categories, onVehicle: vehicle, onAddresses: openAddresses, onLiveSharing: liveSharing)
          : BuyerEditProfileMenu(onDetails: edit, onVisibility: visibility, onVehicle: vehicle, onAddresses: openAddresses, onLiveSharing: liveSharing),
      seller:seller,name:seller?sellerName:buyerName,avatarId:_profileAvatarMediaId,
      area:profile?.areaLabel,about:profile?.profileNote,
      addressSummary:_buyerHomeAddress?.line1,meetingPreference:profile?.preferredMeetupType,
      categories:_sellerCategorySelection?.selected.map((c)=>c.label).toList() ?? const [],
      verificationSummary:_accountHealth?.loaded==true
        ? [if(_accountHealth!.emailVerified)'Email confirmed',if(_accountHealth!.phoneVerified)'Phone confirmed',if(seller && _accountHealth!.reviewStatus=='approved')'Admin reviewed'].join(' · ')
        : 'Manage your verification steps',
      onBack:back,
      username: trusted == null ? null : TrustedUsername(service: trusted, inProfileCard: seller),
      photoEditor: seller
          ? SellerProfilePhotoEditor(
              sellerName: sellerName, avatarMediaId: _profileAvatarMediaId,
              avatarFooter: usernameFooter,
              onProfilePhotoAction: _changeSellerProfileAvatar,
              avatarPending: _profileAvatarIntents.containsKey('seller') || _profileAvatarUploads.containsKey('seller'),
              onRetryAvatar: () => unawaited(_retryProfileAvatar('seller')),
              onDiscardAvatar: () => _discardProfileAvatar('seller'),
            )
          : BuyerProfilePhotoEditor(
              avatarMediaId: _profileAvatarMediaId,
              avatarFooter: usernameFooter,
              onProfilePhotoAction: _changeBuyerProfileAvatar,
              avatarPending: _profileAvatarIntents.containsKey('buyer') || _profileAvatarUploads.containsKey('buyer'),
              onRetryAvatar: () => unawaited(_retryProfileAvatar('buyer')),
              onDiscardAvatar: () => _discardProfileAvatar('buyer'),
            ),
      onEdit:()=>popup(seller?'Business profile':'Profile details',ProfileNameEditor(
        seller:seller,name:seller?sellerName:buyerName,save:(name) async {
          final ok=await _saveProfileName(name,seller:seller);
          if(ok && mounted)setState((){if(seller)sellerName=name;else buyerName=name;});
          return ok;
        },extra:details())),
      onAddress:()=>popup(seller?'Locations & service area':'Home address',seller?_businessAddressEditor():PrivateContactEditor(
        places:_placesRepository,onResolvedAddress:_rememberContactPlace,
        readCurrent:()=>account.contact,onSave:_savePrivateContact)),
      onSavedPlaces:()=>_pickSavedPlace(host,seller:seller,manage:true),
      onMeeting:()=>popup('Meeting preference',details()),
      onCategories:categoryBackend==null?null:()=>popup('Categories',SellerCategoryEditor(
        load:categoryBackend.loadSellerCategories,save:(revision,ids) async {
          final result=await categoryBackend.updateSellerCategories(expectedRevision:revision,categoryIds:ids,
            operationKey:LocalMarketplaceRepository.newStoreOperationKey('seller-categories'));
          await _reloadSellerCategories();return result;
        })),
      onVerification:()=>seller?go(AppPage.sellerVerification):popup('Contact & verification',ContactVerificationPanel(
        buyer: true, service:ContactVerificationService(Supabase.instance.client),onChanged:()=>unawaited(_refreshAccountHealth()))),
      onVisibility:()=>seller?popup('Contact & visibility',SellerVisibilityEditor(
        backend:ProfilePresentationBackend(Supabase.instance.client),savedPlaces:SavedPlacesBackend(Supabase.instance.client)))
        : _discoveryBackend==null?showMessage('Please sign in again.'):popup('Profile privacy',BuyerProfileVisibilityEditor(backend:_discoveryBackend!)),
      onPreview:()=>_previewPublicProfile(seller),
      onActivity:()=>go(seller?AppPage.sellerStore:AppPage.buyerDashboard),
      onHistory:()=>go(AppPage.buyerWallet),
      onPayments:()=>go(AppPage.sellerBilling),
      onSettings:()=>go(seller?AppPage.sellerSettings:AppPage.buyerSettings),
    );
  }

  void _openAddresses(bool seller) {
    final host = appNavigatorKey.currentContext;
    final account = widget.accountSession;
    if (host == null || account == null) return;
    showProfileEditor(host, seller ? 'Locations & addresses' : 'Addresses',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        profile_ui.ProfileCard(padding: const EdgeInsets.symmetric(horizontal: 12), child: ProfileActionRow(
          icon: Icons.bookmark_border_rounded, title: 'Saved places',
          subtitle: 'Manage addresses you use often',
          onTap: () => _pickSavedPlace(host, seller: seller, manage: true),
        )),
        const SizedBox(height: 18),
        if (seller) _businessAddressEditor()
        else PrivateContactEditor(
          addressTitle: 'Home address & phone',
          places: _placesRepository, onResolvedAddress: _rememberContactPlace,
          onDiscard: () => _pendingContactLocation = null,
          readCurrent: () => account.contact, onSave: _savePrivateContact,
        ),
      ]), seller: seller);
  }

  Widget _savedPlacesSettings(bool seller) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: OutlinedButton.icon(icon: const Icon(Icons.bookmark_border_rounded),
      label: const Text('Saved places'),
      onPressed: () {
        final host = appNavigatorKey.currentContext;
        if (host != null) _pickSavedPlace(host, seller: seller, manage: true);
      }));

  Future<SellerOfferPlace?> _chooseOfferPlace(
    BuildContext context, {
    PlaceCaptureResult? initial,
  }) async {
    final choice = await _pickSavedPlace(context, seller: true, initial: initial);
    final result = choice?.place;
    if (result == null) return null;
    return SellerOfferPlace(
      name: result.label,
      address: result.address,
      timezoneId: result.timezoneId,
      placeId: result.placeId,
      latitude: result.latitude,
      longitude: result.longitude,
    );
  }

  Future<List<String>> _loadConfiguredAreas() async {
    final result = await createMarketplaceDataAdapter(
      client: Supabase.instance.client,
    ).fetchLocations();
    if (result.isFailure) throw StateError('Areas unavailable');
    return result.valueOrNull!.items
        .where((area) => area.isActive)
        .map((area) => area.label)
        .toSet()
        .toList(growable: false);
  }

  Future<RequestLocation?> _chooseRequestLocation(
    BuildContext requestContext, {
    RequestLocation? initial,
    bool privateAddress = false,
  }) async {
    final address = initial?.address ??
        (initial?.useHomeAddress == true ? _buyerHomeAddress : null);
    final addressText = address == null
        ? ''
        : [
                address.line1,
                address.line2,
                address.city,
                address.state,
                address.postalCode,
                address.country,
              ]
              .whereType<String>()
              .where((part) => part.trim().isNotEmpty)
              .join(', ');
    final choice = await _pickSavedPlace(
      requestContext, seller: false,
      initial: addressText.isEmpty
          ? null
          : PlaceCaptureResult(
              label: 'Saved request location',
              address: addressText,
              latitude: initial?.coordinates?.latitude,
              longitude: initial?.coordinates?.longitude,
              timezoneId: initial?.timezoneId,
              postalAddress: address,
              source: PlaceCaptureSource.manual,
            ),
    );
    final result = choice?.place;
    if (choice?.primary == true) return RequestLocation.homeAddress(timezoneId: result?.timezoneId);
    if (result == null || result.address.trim().isEmpty) return null;
    return RequestLocation.custom(
      address: result.postalAddress ?? PostalAddress(line1: result.address),
      timezoneId: result.timezoneId,
      coordinates: result.hasCoordinates
          ? RequestCoordinates(
              latitude: result.latitude!,
              longitude: result.longitude!,
            )
          : null,
    );
  }

  /// Opens one real request from the dashboard list by its identity.
  Future<void> _closeRequestFromHome(BuyerRequestView view) async {
    final request = _marketplace.buyerRequests.where((r) => r.id == view.requestId).firstOrNull;
    final host = appNavigatorKey.currentContext;
    if (request == null || host == null) return;
    final confirm = await showModalBottomSheet<bool>(
      context: host, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (sheet) => BuyerModalSheet(
        title: 'Close and remove request?', icon: Icons.archive_outlined,
        onClose: () => Navigator.pop(sheet),
        child: Column(children: [
          Text('“${request.draft.title}” will leave Home and stop receiving offers. Its conversations stay in Past deals.'),
          const SizedBox(height: 16),
          BuyerPrimaryButton(label: 'Close request', onPressed: () => Navigator.pop(sheet, true)),
          TextButton(onPressed: () => Navigator.pop(sheet), child: const Text('Keep request')),
        ]),
      ),
    );
    if (!mounted || confirm != true) return;
    final result = await _marketplace.closeBuyerRequest(requestId: request.id,
      expectedRevision: request.stamp.revision, operationKey: 'home-close-${request.id}-${request.stamp.revision}');
    if (mounted) showMessage(result.isSuccess ? 'Request closed.' : result.error ?? 'Could not close request.');
  }

  void _openBuyerRequest(BuyerRequestView view) {
    for (final request in _marketplace.buyerRequests) {
      if (request.id == view.requestId) {
        setState(() {
          _activeRequest = request;
          requestTitle = request.draft.title;
          requestBudget = _formatRequestBudget(request.draft);
        });
        _saveSession();
        break;
      }
    }
    go(AppPage.buyerRequestDetail);
  }

  /// Opens the offers route scoped to the tapped request card. The tapped
  /// identity is adopted before navigation, prior offer selection is cleared,
  /// and the next frame refreshes that request's offers only.
  void _openBuyerRequestOffers(BuyerRequestView view) {
    for (final request in _marketplace.buyerRequests) {
      if (request.id == view.requestId) {
        setState(() {
          _activeRequest = request;
          _selectedBuyerOffer = null;
          _offerSelectionError = null;
          _offerSelectionUncertain = false;
          requestTitle = request.draft.title;
          requestBudget = _formatRequestBudget(request.draft);
        });
        _saveSession();
        break;
      }
    }
    go(AppPage.offersReceived);
    final repository = _marketplace;
    unawaited(() async {
      for (final item in repository.notifications.where((item) =>
          item.isUnread && item.kind == 'new_offer' &&
          item.payload?['request_id'] == view.requestId).toList()) {
        if (!mounted || !identical(repository, _marketplace)) return;
        await repository.markNotificationRead(item.id);
      }
    }());
  }

  /// The authoritative request shown by the detail route in real mode.
  MarketplaceRequest? get _currentBuyerRequest {
    if (!_marketplace.isRequestsBacked) return null;
    final active = _activeRequest;
    if (active != null) return active;
    final requests = _marketplace.buyerRequests;
    return requests.isEmpty ? null : requests.first;
  }

  RequestLocation? _pendingContactLocation;
  void _rememberContactPlace(PlaceDetails place) {
    _pendingContactLocation=RequestLocation.custom(
      address:contactAddressFromPlace(place),timezoneId:place.timezoneId,
      coordinates:RequestCoordinates(latitude:place.latitude,longitude:place.longitude),
    );
  }
  String? _savedContactTimezone;
  RequestCoordinates? _savedContactCoordinates;
  String? _contactTimezoneCacheKey;
  int _contactTimezoneGeneration = 0;
  Future<void> _loadSavedContactTimezone() async {
    final identity = widget.accountSession?.userId;
    final address = _buyerHomeAddress;
    final fingerprint = address == null ? null : _addressFingerprint(address);
    final cacheKey = '$identity/$fingerprint';
    if (_contactTimezoneCacheKey == cacheKey) return;
    _contactTimezoneCacheKey = cacheKey;
    final generation = ++_contactTimezoneGeneration;
    _savedContactTimezone = null;
    _savedContactCoordinates = null;
    if (identity == null || fingerprint == null) return;
    String? timezone;
    RequestCoordinates? coordinates;
    try {
      final raw = await providerStorage.read(
        key: 'hocalist.saved-address-location.$identity',
      );
      if (raw != null) {
        final value = jsonDecode(raw) as Map<String, dynamic>;
        if (value['fingerprint'] == fingerprint) {
          final cachedZone = value['timezone'];
          timezone = cachedZone is String && cachedZone.trim().isNotEmpty ? cachedZone : null;
          final latitude = value['latitude'];
          final longitude = value['longitude'];
          if (latitude is num && longitude is num &&
              latitude.isFinite && longitude.isFinite &&
              latitude.abs() <= 90 && longitude.abs() <= 180) {
            coordinates = RequestCoordinates(latitude: latitude.toDouble(), longitude: longitude.toDouble());
          }
        }
      }
    } catch (_) {
      /* An old address can be confirmed again on the map. */
    }
    if ((timezone == null || coordinates == null) && address != null) {
      try {
        final resolved = await _resolveSavedAddress(address, identity);
        timezone = resolved?.timezoneId;
        if (resolved != null) {
          coordinates = RequestCoordinates(latitude: resolved.latitude, longitude: resolved.longitude);
        }
      } catch (_) {
        // Ambiguous or unavailable locations remain selectable in the picker.
      }
    }
    if (mounted &&
        generation == _contactTimezoneGeneration &&
        _contactTimezoneCacheKey == cacheKey &&
        widget.accountSession?.userId == identity) {
      setState(() {
        _savedContactTimezone = timezone;
        _savedContactCoordinates = coordinates;
      });
    }
  }

  String _addressFingerprint(PostalAddress address) => [
    address.line1,
    address.line2,
    address.city,
    address.state,
    address.postalCode,
    address.country,
  ].map((v) => (v ?? '').trim().toLowerCase()).join('|');
  String? _addressResolutionKey;
  Future<PlaceDetails?>? _addressResolution;
  Future<PlaceDetails?> _resolveSavedAddress(PostalAddress address, String identity) {
    final key = '$identity/${_addressFingerprint(address)}';
    if (_addressResolutionKey == key && _addressResolution != null) return _addressResolution!;
    _addressResolutionKey = key;
    final query = [address.line1,address.line2,address.city,address.state,address.postalCode,address.country]
        .whereType<String>().where((part)=>part.trim().isNotEmpty).join(', ');
    return _addressResolution = (() async {
      try {
        final result = await _placesRepository?.resolveAddress(query);
        if (result == null && _addressResolutionKey == key) _addressResolutionKey = null;
        return result;
      } catch (_) {
        if (_addressResolutionKey == key) _addressResolutionKey = null;
        rethrow;
      }
    })();
  }
  Future<void> _savePrivateContact(UpdateContactCommand command) async {
    final account = widget.accountSession;
    if (account == null) return;
    final identity = account.userId;
    if (identity == null) return;
    await account.updateContact((_) => command);
    if (widget.accountSession?.userId != identity) return;
    final address = _buyerHomeAddress;
    final location = _pendingContactLocation;
    final key = 'hocalist.saved-address-location.$identity';
    if (address != null &&
        location?.address != null &&
        _addressFingerprint(address) ==
            _addressFingerprint(location!.address!)) {
      await providerStorage.write(
        key: key,
        value: jsonEncode({
          'fingerprint': _addressFingerprint(address),
          'timezone': location.timezoneId,
          'label': address.line1,
          'address': [
            address.line1,
            address.city,
            address.state,
            address.postalCode,
            address.country,
          ].whereType<String>().join(', '),
          'latitude': location.coordinates?.latitude,
          'longitude': location.coordinates?.longitude,
        }),
      );
    } else {
      final saved = await providerStorage.read(key: key);
      var sameAddress = false;
      if (saved != null && address != null) {
        try {
          sameAddress =
              (jsonDecode(saved) as Map<String, dynamic>)['fingerprint'] ==
              _addressFingerprint(address);
        } catch (_) {
          // Invalid metadata must be confirmed again on the map.
        }
      }
      if (!sameAddress) {
        await providerStorage.delete(key: key);
      }
    }
    _pendingContactLocation = null;
    _contactTimezoneCacheKey = null;
    await _loadSavedContactTimezone();
  }

  Future<SellerOfferPlace?> _resolveBusinessPlace(BuildContext context) async {
    final identity = widget.accountSession?.userId;
    if (identity == null) return null;
    await _loadBusinessAddress();
    final address = _sellerBusinessAddress;
    if (address == null) return null;
    final saved = await providerStorage.read(
      key: 'hocalist.saved-business-location.$identity',
    );
    if (!mounted || widget.accountSession?.userId != identity) return null;
    if (saved != null) {
      try {
        final value = jsonDecode(saved) as Map<String, dynamic>;
        if (value['fingerprint'] == _addressFingerprint(address) &&
            value['timezone'] is String && (value['timezone'] as String).trim().isNotEmpty) {
          return SellerOfferPlace(
            name: value['label'] as String? ?? 'Business address',
            address: value['address'] as String,
            timezoneId: value['timezone'] as String,
            latitude: (value['latitude'] as num?)?.toDouble(),
            longitude: (value['longitude'] as num?)?.toDouble(),
          );
        }
      } catch (_) {
        /* Reconfirm an old or incomplete saved location. */
      }
    }
    if (!context.mounted) return null;
    try {
      final resolved = await _resolveSavedAddress(address, identity);
      if (!mounted || widget.accountSession?.userId != identity ||
          _sellerBusinessAddress == null || _addressFingerprint(_sellerBusinessAddress!) != _addressFingerprint(address)) {
        return null;
      }
      if (resolved != null) {
        return SellerOfferPlace(name:'Business address',address:resolved.address,
          timezoneId:resolved.timezoneId,placeId:resolved.placeId,
          latitude:resolved.latitude,longitude:resolved.longitude);
      }
    } catch (_) {
      // Keep the address picker available when lookup needs user confirmation.
    }
    if (!context.mounted) return null;
    // This resolver also runs when Prepare Offer opens. Never launch UI here.
    // The offer form exposes an explicit location action when confirmation is needed.
    return null;
  }

  /// Buyer home address from the account contacts, when loaded.
  BusinessAddressBackend? _businessBackend;
  String? _businessBackendIdentity;
  BusinessAddressBackend get _sharedBusinessBackend {
    final identity=widget.accountSession?.userId;
    if (_businessBackend==null || _businessBackendIdentity!=identity) {
      _businessBackendIdentity=identity;
      _businessBackend=BusinessAddressBackend(Supabase.instance.client,places:_placesRepository);
    }
    return _businessBackend!;
  }
  PrivateContactRecord? _businessContact;
  String? _businessAddressLoadingFor;
  void _ensureBusinessAddressLoaded() {
    final identity=widget.accountSession?.userId;
    if(identity==null || _businessContact?.userId==identity || _businessAddressLoadingFor==identity) return;
    _businessAddressLoadingFor=identity;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await _loadBusinessAddress();
        if(mounted) setState(() {});
      } catch (_) {
        // The address editor offers an explicit retry without inventing values.
      } finally {
        if(_businessAddressLoadingFor==identity) _businessAddressLoadingFor=null;
      }
    });
  }
  PostalAddress? get _sellerBusinessAddress {
    final record = _businessContact;
    if(record==null || record.userId!=widget.accountSession?.userId) return null;
    final c=record.contact;
    final address=PostalAddress(line1:c.addressLine1,line2:c.addressLine2,
      city:c.city,state:c.region,postalCode:c.postalCode,country:c.countryCode);
    return address.isEmpty ? null : address;
  }
  Future<PrivateContactRecord> _loadBusinessAddress() async {
    final record=await _sharedBusinessBackend.load();
    if(mounted && record.userId==widget.accountSession?.userId) {
      _businessContact=record;
      final area=record.contact.city ?? record.contact.region;
      if(area != null && widget.accountSession?.profile?.areaLabel != area) {
        await widget.accountSession?.refresh();
      }
      await _refreshDiscoveryOrigin();
    }
    return record;
  }
  Widget _businessAddressEditor({VoidCallback? onDiscard}) {
    final backend=_sharedBusinessBackend;
    return BusinessAddressEditor(
    key:ValueKey('business-address-${widget.accountSession?.userId}'),
    places:_placesRepository, load:_loadBusinessAddress,
    readProfile: () => widget.accountSession?.profile,
    saveProfile: (command) async {
      await widget.accountSession!.updateProfileDetails(command);
      await _refreshDiscoveryOrigin();
    },
    save:(command) async {
      final record=await backend.save(command);
      if (!mounted || record.userId!=widget.accountSession?.userId) return record;
      _businessContact=record;
      await widget.accountSession?.refresh();
      await _refreshDiscoveryOrigin();
      await _marketplace.refreshSellerLeads();
      if(mounted) setState(() {});
      return record;
    },
    onDiscard:onDiscard,
    onLoaded:(record){if(mounted && record.userId==widget.accountSession?.userId) _businessContact=record;},
  );
  }

  PostalAddress? get _buyerHomeAddress {
    final contact = widget.accountSession?.contact?.contact;
    if (contact == null) return null;
    final address = PostalAddress(
      line1: contact.addressLine1,
      line2: contact.addressLine2,
      city: contact.city,
      state: contact.region,
      postalCode: contact.postalCode,
      country: contact.countryCode,
    );
    return address.isEmpty ? null : address;
  }

  String _formatRequestBudget(RequestDraft draft) {
    final range = draft.budget;
    if (range.isEmpty) return '';
    String amount(Money money) {
      final units = money.minorUnits / 100;
      return units.truncateToDouble() == units
          ? units.toStringAsFixed(0)
          : units.toStringAsFixed(2);
    }

    final minimum = range.minimum;
    final maximum = range.maximum;
    if (minimum != null && maximum != null) {
      return '\$${amount(minimum)} - \$${amount(maximum)}';
    }
    if (minimum != null) return 'From \$${amount(minimum)}';
    return 'Up to \$${amount(maximum!)}';
  }

  /// Adopts the server-created request: the approved screens show its real
  /// values and the detail route opens on the new record.
  void _adoptCreatedRequest(MarketplaceRequest request) {
    setState(() {
      _navigationEpoch += 1;
      _activeRequest = request;
      requestTitle = request.draft.title;
      requestBudget = _formatRequestBudget(request.draft);
      requestPosted = true;
      history.clear();
      page = AppPage.buyerRequestDetail;
    });
    _saveSession();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showRequestPostedDialog();
    });
  }

  void _submitSellerOffer(LocalOfferRecord offer) {
    setState(() {
      _marketplace.submitOffer(offer);
      sellerOfferSent = true;
      offerPrice = offer.price;
      requestTitle = offer.requestTitle;
      buyerName = offer.buyerName;
    });
    _saveSession();
  }

  List<ApprovedConversationEntry> _conversationEntriesFor({
    required bool viewerIsSeller,
  }) {
    return _marketplace.conversationEntries
        .map(
          (entry) => ApprovedConversationEntry(
            isOutgoing: entry.senderIsSeller == viewerIsSeller,
            time: entry.sentAtLabel,
            text: entry.text,
            attachmentLabel: entry.attachmentLabel,
            attachmentIsImage: entry.attachmentIsImage,
          ),
        )
        .toList(growable: false);
  }

  void _storeConversationEntry(
    ApprovedConversationEntry entry, {
    required bool senderIsSeller,
  }) {
    _marketplace.addConversationEntry(
      senderIsSeller: senderIsSeller,
      text: entry.text,
      attachmentLabel: entry.attachmentLabel,
      attachmentIsImage: entry.attachmentIsImage,
    );
    _saveSession();
  }

  String? get _latestConversationPreview {
    if (_marketplace.conversationEntries.isEmpty) return null;
    final entry = _marketplace.conversationEntries.last;
    if (entry.text.isNotEmpty) return entry.text;
    final attachment = entry.attachmentLabel;
    if (attachment == null) return null;
    return entry.attachmentIsImage ? 'Photo: $attachment' : 'File: $attachment';
  }

  void back() {
    if (history.isEmpty) {
      if (signedIn) {
        resetTo(
          role == UserRole.seller
              ? AppPage.sellerDashboard
              : AppPage.buyerDashboard,
        );
      }
      return;
    }
    setState(() {
      _navigationEpoch += 1;
      page = history.removeLast();
    });
    _saveSession();
    _refreshDestinationData(page);
  }

  void updateBuyerName(String value) {
    setState(() => buyerName = value);
    _saveSession();
  }

  void updateSellerName(String value) {
    setState(() => sellerName = value);
    _saveSession();
  }

  void updateRequestTitle(String value) {
    setState(() => requestTitle = value);
    _saveSession();
  }

  void updateRequestBudget(String value) {
    setState(() => requestBudget = value);
    _saveSession();
  }

  void updateOfferPrice(String value) {
    setState(() => offerPrice = value);
    _saveSession();
  }

  Future<void> _refreshCurrentPage() async {
    final destination = page;
    final requestId = _currentBuyerRequest?.id;
    switch (destination) {
      case AppPage.hocatrends:
        await _refreshHocatrends();
      case AppPage.hocatrendsSellers:
        if (_selectedTopicId != null) {
          await _openTopicSellers(_selectedTopicId!, navigate: false);
        }
      case AppPage.buyerDashboard:
      case AppPage.buyerRequestDetail:
      case AppPage.createRequest:
      case AppPage.dealRecovery:
        if (_marketplace.isRequestsBacked) await _marketplace.refreshBuyerRequests();
        if (destination == AppPage.createRequest) await _marketplace.refreshRequestCategories();
        if (mounted && page == destination && requestId != null) {
          final latest = _marketplace.buyerRequests.where((r) => r.id == requestId).firstOrNull;
          if (latest != null) {
            setState(() {
              _activeRequest = latest;
              requestTitle = latest.draft.title;
              requestBudget = _formatRequestBudget(latest.draft);
            });
          }
        }
      case AppPage.offersReceived:
      case AppPage.buyerOfferDetail:
        if (requestId != null && _marketplace.isBuyerOffersBacked) await _marketplace.refreshBuyerOffers(requestId);
      case AppPage.buyerChats:
      case AppPage.sellerChat:
        if (_marketplace.isChatBacked) await _marketplace.refreshChatInbox();
      case AppPage.buyerChat:
      case AppPage.sellerConversation:
      case AppPage.finalizeDeal:
        await Future.wait([
          if (_marketplace.isChatBacked) _marketplace.refreshChatMessages(),
          if (_marketplace.isMeetingsBacked) _marketplace.refreshMeetings(),
        ]);
      case AppPage.sellerOriginalRequest:
        await _openConversationRequest();
      case AppPage.notifications:
      case AppPage.sellerNotifications:
      case AppPage.recentActivity:
        if (_marketplace.isNotificationsBacked) await _marketplace.refreshNotifications();
      case AppPage.buyerNotificationPreferences:
      case AppPage.sellerNotificationPreferences:
        if (_marketplace.isNotificationsBacked) await _marketplace.refreshNotificationPreferences();
      case AppPage.meetingDetails:
      case AppPage.buyerConfirmation:
        final id = _marketplace.meetingDetail?.meetingId;
        if (id != null) await _openMeetingById(id);
      case AppPage.sellerMeets:
        await _marketplace.refreshMeetings();
      case AppPage.sellerOfferHistory:
      case AppPage.sellerOfferDetail:
        await _marketplace.refreshSellerOffers();
      case AppPage.sellerDashboard:
      case AppPage.marketplace:
      case AppPage.sellerRequestDetail:
      case AppPage.sendOffer:
        await _marketplace.refreshSellerLeads();
      case AppPage.sellerStore:
        await _marketplace.refreshStore();
      case AppPage.sellerPublicProfile:
        if (_sellerReputationFor != null) await _loadSellerReputation(_sellerReputationFor!);
      default:
        // Sections with their own repository register their read with the host.
        // Account/static pages reload the session without remounting form state.
        await widget.accountSession?.refresh();
        if (mounted && page == destination) setState(() {});
    }
  }

  void _openLegalPrivacy() {
    final context = appNavigatorKey.currentContext;
    if (context == null) return;
    unawaited(showLegalPrivacy(
      context,
      onAccountData: widget.accountSession == null
          ? null
          : () => go(AppPage.accountLifecycle),
    ));
  }

  Future<void> _openDeletionEmail(String token) async {
    final session = widget.accountSession;
    final user = session?.userId;
    final host = appNavigatorKey.currentContext;
    final actions = createConfiguredAccountDeletionActions();
    if (user == null || host == null || actions is! EmailAccountDeletionActions) return;
    final result = await showDeletionReview(
      host,
      actions: actions,
      operationKey: providerRequestId(),
      emailToken: token,
      sessionCurrent: () => mounted && widget.accountSession?.userId == user,
    );
    if (result != null && mounted && widget.accountSession?.userId == user) {
      setState(() => _accountDeletionReceiptRevision++);
      if (page != AppPage.accountLifecycle) {
        go(AppPage.accountLifecycle);
      }
    }
  }

  Widget _withFixedTabHeader(Widget child) {
    if (!_usesFixedTabHeader) return child;
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 16, 0),
            child: BuyerTopLevelHeader(
              onNotifications: () => go(role == UserRole.seller
                  ? AppPage.sellerNotifications : AppPage.notifications),
            ),
          ),
        ),
        Expanded(child: Builder(
          builder: (context) => MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: FixedBrandHeaderScope(child: child),
          ),
        )),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hocalist',
      scrollBehavior: const PullRefreshScrollBehavior(),
      debugShowCheckedModeBanner: false,
      theme: HocalistTheme.lightFor(accessibilityPreferences),
      darkTheme: HocalistTheme.darkFor(accessibilityPreferences),
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: appNavigatorKey,
      builder: (context, child) {
        final scaled = AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) => NotificationIndicatorScope(
            unreadCount: _marketplace.isNotificationsBacked
                ? _marketplace.notificationsUnreadCount
                : null,
            child: PullRefreshHost(onRefresh: signedIn ? _refreshCurrentPage : null,
              refreshAlongsideSections: {AppPage.editProfile, AppPage.sellerProfileSetup, AppPage.sellerPublicProfile}.contains(page),
              child: BrandHomeScope(
              onHome: signedIn ? () => resetTo(role == UserRole.seller
                  ? AppPage.sellerDashboard : AppPage.buyerDashboard) : null,
              onMore: _communityFeedEnabled ? () => go(role == UserRole.seller
                  ? AppPage.sellerMore : AppPage.buyerSupport) : null,
              onFeed: _communityFeedEnabled ? () => resetTo(AppPage.communityFeed) : null,
              child: MarketplaceSearchScope(
                onSearch: signedIn ? _openMarketplaceSearch : null,
                child: AccountRoleSwitchScope(onSelect: widget.accountSession?.selectRole,
                  child: _hocalistTextScale(context, child, accessibilityPreferences)),
              ),
            )),
          ),
        );
        final updates = AndroidUpdateNotice(
          navigatorKey: appNavigatorKey,
          child: scaled,
        );
        if (widget.accountSession == null) return updates;
        final withUpdates = !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.android &&
                const bool.fromEnvironment('HOCALIST_VERIFIED_DELETION')
            ? DeletionEmailLinkListener(
                key: ValueKey(widget.accountSession!.userId),
                onLink: (token) => unawaited(_openDeletionEmail(token)),
                child: updates,
              )
            : updates;
        final trusted = _trustedMeetup;
        return CallInvitationListener(
          child: trusted != null
              ? TrustedMeetupListener(
                  key: ValueKey(widget.accountSession!.userId),
                  sos: trusted,
                  user: widget.accountSession!.userId!,
                  onConfirmation: (confirmation) {
                    final host = appNavigatorKey.currentContext;
                    if (host == null) return;
                    unawaited(showDialog<void>(
                      context: host,
                      builder: (context) => AlertDialog(
                        title: Text(confirmation.title),
                        content: Text(confirmation.message),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    ));
                  },
                  child: withUpdates,
                )
              : withUpdates,
          canOpen: () => !_callOpen,
          onIncoming: (id, conversation) async {
            if (_callOpen) return;
            _callOpen = true;
            try {
              await appNavigatorKey.currentState!.push(
                MaterialPageRoute<void>(
                  builder: (_) => HocalistCallPage(
                    conversationId: conversation,
                    incomingId: id,
                  ),
                ),
              );
            } finally {
              _callOpen = false;
            }
          },
        );
      },
      home: Scaffold(
        body: _withFixedTabHeader(PageSwipeNavigation(
          key: ValueKey('page-swipe-${page.name}'),
          enabled: signedIn && !_restoringInitialPage && !_callOpen,
          onPrevious: () => _swipePage(forward: false),
          onNext: _isBottomNavPage(page) ? () => _swipePage(forward: true) : null,
          child: _restoringInitialPage
            ? const Center(child: SizedBox(width: 36, height: 36,
                child: HocalistLoadingIndicator(key: Key('restoring-saved-page'))))
            : _usesIntegratedPageChrome
            ? HocalistPageTransition(
                child:
                    {
                      AppPage.accountSecurity,
                      AppPage.accountLifecycle,
                      AppPage.buyerWallet,
                    }.contains(page)
                    ? SafeArea(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                              child: HocalistGlobalHeader(
                                role: role,
                                accent: roleAccent,
                                showSavedIndicator: restoredSession,
                                onNotifications: () => go(
                                  role == UserRole.seller
                                      ? AppPage.sellerNotifications
                                      : AppPage.notifications,
                                ),
                              ),
                            ),
                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey(page),
                                child: currentPage(),
                              ),
                            ),
                          ],
                        ),
                      )
                    : KeyedSubtree(key: ValueKey(page), child: currentPage()),
              )
            : SafeArea(
                child: HocalistPageTransition(
                  child: page == AppPage.accessibility
                      ? Column(
                          children: [
                            if (signedIn)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  8,
                                ),
                                child: HocalistGlobalHeader(
                                  role: role,
                                  accent: roleAccent,
                                  onNotifications: () => go(
                                    role == UserRole.seller
                                        ? AppPage.sellerNotifications
                                        : AppPage.notifications,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey(page),
                                child: currentPage(),
                              ),
                            ),
                          ],
                        )
                      : AppFrame(
                          key: ValueKey(page),
                          onRefresh: switch (page) {
                            AppPage.hocatrends => _refreshHocatrends,
                            AppPage.offersReceived when _currentBuyerRequest != null => () => _marketplace.refreshBuyerOffers(_currentBuyerRequest!.id),
                            AppPage.buyerChats when _marketplace.isChatBacked => () => _marketplace.refreshChatInbox(),
                            AppPage.notifications || AppPage.sellerNotifications => () => _marketplace.refreshNotifications(),
                            AppPage.sellerOfferHistory => () => _marketplace.refreshSellerOffers(),
                            AppPage.meetingDetails when _marketplace.meetingDetail != null => () => _openMeetingById(_marketplace.meetingDetail!.meetingId),
                            _ => null,
                          },
                          childOwnsScroll:
                              page == AppPage.communityFeed ||
                              (widget.accountSession != null &&
                                  (page == AppPage.supportReviewStatus ||
                                      page == AppPage.reportIssue)) ||
                              (role == UserRole.seller &&
                                  (page == AppPage.sellerProfileSetup ||
                                      (page == AppPage.editProfile &&
                                          !_realAccountMode))) ||
                              (page == AppPage.meetingDetails &&
                                  _marketplace.isMeetingsBacked &&
                                  _marketplace.meetingDetail == null),
                          scrollKey: PageStorageKey<String>(
                            'app-frame-${page.name}',
                          ),
                          compactBottom: page == AppPage.buyerDashboard,
                          buyerTopLevel:
                              role == UserRole.buyer &&
                              {
                                AppPage.hocatrends,
                                AppPage.buyerChats,
                                AppPage.buyerSupport,
                              }.contains(page),
                          header: signedIn && !_suppressesGlobalHeader && !_usesFixedTabHeader
                              ? HocalistGlobalHeader(
                                  role: role,
                                  accent: roleAccent,
                                  showSavedIndicator: restoredSession,
                                  onNotifications: () => go(
                                    role == UserRole.seller
                                        ? AppPage.sellerNotifications
                                        : AppPage.notifications,
                                  ),
                                )
                              : null,
                          child: _TitleBackScope(
                            seller: role == UserRole.seller,
                            onBack: showGlobalBack ? back : null,
                            child: HocalistTabPersistenceScope(
                              namespace:
                                  '${widget.accountSession?.userId ?? 'prototype'}.${role.name}',
                              child: currentPage(),
                            ),
                          ),
                        ),
                ),
              ),
        )),
        bottomNavigationBar: signedIn && !_restoringInitialPage
            ? _usesIntegratedPageChrome
                  ? null
                  : bottomNav()
            : null,
      ),
    );
  }

  Widget currentPage() {
    final content = currentPageFor(page);
    if (page != AppPage.buyerChat && page != AppPage.sellerConversation) return content;
    return PageStorage(bucket: _chatViewStorage, child: content);
  }

  @visibleForTesting
  Widget currentPageFor(AppPage requested) {
    switch (requested) {
      case AppPage.communityFeed:
        return _communityFeedEnabled
            ? CommunityFeedPage(
                key: ValueKey(widget.accountSession!.userId),
                client: Supabase.instance.client,
                sellerMode: role == UserRole.seller,
                focusPostId: _communityPostFocus,
                onRepliesRouteChanged: (route, open) {
                  if (open) {
                    _communityRepliesRoute = route;
                  } else if (identical(_communityRepliesRoute, route)) {
                    _communityRepliesRoute = null;
                  }
                },
              )
            : const SizedBox.shrink();
      case AppPage.welcome:
        return ApprovedNoAccountHomePage(
          onAccessibility: () => go(AppPage.accessibility),
          onStart: () {
            role = UserRole.buyer;
            go(AppPage.buyerSignup);
          },
          onBuyer: () {
            role = UserRole.buyer;
            go(AppPage.buyerSignup);
          },
          onSeller: () {
            role = UserRole.seller;
            go(AppPage.sellerSignup);
          },
          onHome: () => resetTo(AppPage.welcome),
          onTrends: () => go(AppPage.hocatrends),
          onWinners: () => showMessage('Winners preview is coming soon.'),
          onSignup: () {
            role = UserRole.buyer;
            go(AppPage.buyerSignup);
          },
        );
      case AppPage.chooseRole:
        return ChooseRolePage(
          onBuyer: () {
            role = UserRole.buyer;
            go(AppPage.buyerSignup);
          },
          onSeller: () {
            role = UserRole.seller;
            go(AppPage.sellerSignup);
          },
        );
      case AppPage.buyerSignup:
        return ApprovedAccountCreationPage(
          role: ApprovedAccountRole.buyer,
          draft: _signupDraft,
          name: _signupDraft.name,
          onNameChanged: updateBuyerName,
          onRoleChanged: (nextRole) {
            setState(
              () => role = nextRole == ApprovedAccountRole.buyer
                  ? UserRole.buyer
                  : UserRole.seller,
            );
            resetTo(
              nextRole == ApprovedAccountRole.buyer
                  ? AppPage.buyerSignup
                  : AppPage.sellerSignup,
            );
          },
          onClose: () => resetTo(AppPage.welcome),
          onSignup: () => go(AppPage.buyerBenefits),
          onLogin: () =>
              completeAuthentication(UserRole.buyer, AppPage.buyerDashboard),
          onUploadProfile: () => showMessage('Profile image picker opened.'),
        );
      case AppPage.buyerBenefits:
        return ApprovedBuyerBenefitsPage(
          name: buyerName,
          onClose: () =>
              completeAuthentication(UserRole.buyer, AppPage.buyerDashboard),
          onFinish: () =>
              completeAuthentication(UserRole.buyer, AppPage.buyerDashboard),
        );
      case AppPage.buyerProfile:
        return FormStepPage(
          accent: accent,
          title: 'Set up buyer profile',
          subtitle: 'These details make local offers more relevant.',
          fields: const [
            MockFieldData('Primary city', 'Chicago, IL'),
            MockFieldData('Preferred pickup distance', 'Within 12 miles'),
            MockFieldData(
              'Notification preference',
              'Offer updates and meeting reminders',
            ),
          ],
          primaryLabel: 'Go to buyer dashboard',
          onPrimary: () => resetTo(AppPage.buyerDashboard),
        );
      case AppPage.buyerDashboard:
        return AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) => ApprovedBuyerHomePage(
            onRefresh: () async {
              await Future.wait([
                if (_marketplace.isRequestsBacked) _refreshBuyerHomeOffers(),
                if (_marketplace.isMeetingsBacked) _marketplace.refreshMeetings(),
                if (_marketplace.isNotificationsBacked) _marketplace.refreshNotifications(),
              ]);
            },
            name: buyerName,
            avatarMediaId: _profileAvatarMediaId,
            startupSnapshot: _visibleHomeSnapshot(false),
            requestTitle: requestTitle,
            requestPosted: requestPosted,
            onCreate: () => go(AppPage.createRequest),
            onRequestDetails: () => go(AppPage.buyerRequestDetail),
            onOffers: () => go(AppPage.offersReceived),
            onOpenOffers: _openBuyerRequestOffers,
            onRecentActivity: () => go(AppPage.recentActivity),
            onOpenActivity: (activity) async {
              final item = _marketplace.notifications.where((row) => row.id == activity.id).firstOrNull;
              if (item == null) return;
              await _marketplace.markNotificationRead(item.id);
              if (mounted) await _openNotification(item);
            },
            onWallet: () => go(AppPage.buyerRewardsDetail),
            meetingConfirmed: meetingConfirmed,
            onMeetingDetails: _showMeetingList,
            onNotifications: () => go(AppPage.notifications),
            onHome: () => resetTo(AppPage.buyerDashboard),
            onTrends: () => resetTo(AppPage.hocatrends),
            onOffersTab: () => resetTo(AppPage.offersReceived),
            onChats: () => resetTo(AppPage.buyerChats),
            onMore: () => resetTo(AppPage.buyerSupport),
            realRequests: _marketplace.isRequestsBacked
                ? _marketplace.buyerRequests
                      .where((request) => request.status != RequestStatus.closed)
                      .map(BuyerRequestView.fromRequest)
                      .toList(growable: false)
                : null,
            requestsLoading: _marketplace.buyerRequestsLoading,
            requestsError: _marketplace.buyerRequestsError,
            onRefreshRequests: () =>
                unawaited(_marketplace.refreshBuyerRequests()),
            onOpenRequest: _openBuyerRequest,
            homeOffers: _buyerHomeOffers,
            homeOffersReady: _buyerHomeOffersReady,
            unreadOfferIds: {
              for (final item in _marketplace.notifications)
                if (item.isUnread && item.kind == 'new_offer' && item.sourceId != null)
                  item.sourceId!,
            },
            onDismissRequestTip: _showBuyerGestureTip
                ? () => unawaited(_loadBuyerGestureTip(dismiss: true))
                : null,
            negotiationsLoading: _buyerHomeOffersLoading,
            negotiationsError: _buyerHomeOffersError,
            onRefreshNegotiations: () => unawaited(_refreshBuyerHomeOffers()),
            onOpenNegotiation: (offer) => unawaited(_showHomeDealDetails(offer)),
            loadDealSeller: _loadDealSeller,
            onMeetingDirections: (meeting) => unawaited(_openMeetingDirections(meeting)),
            onMeetingMessage: (meeting) => unawaited(_openMeetingChat(meeting)),
            onMeetingCall: (meeting) async {
              await _openMeetingChat(meeting);
              if (mounted && _marketplace.activeConversationId == meeting.conversationId &&
                  _marketplace.activeChatOfferId == meeting.offerId) await _openCall();
            },
            onCloseFromHome: _closeRequestFromHome,
            meetingViewerUserId: widget.accountSession?.userId,
            homeMeetupMotion: _homeMeetupMotion,
            realMeetings: _marketplace.isMeetingsBacked
                ? _marketplace.meetings
                      .where(
                        (meeting) => meeting.matchesParticipantRole(
                          widget.accountSession?.userId, seller: false,
                        ) && !_confirmedPurchaseMeetings.contains(meeting.meetingId),
                      )
                      .toList(growable: false)
                : null,
            meetingsLoading:
                _marketplace.meetingsLoading || _buyerCompletionLoading,
            meetingsError: _marketplace.meetingsError ?? _buyerCompletionError,
            onRefreshMeetings: () {
              unawaited(_marketplace.refreshMeetings());
              unawaited(_refreshConfirmedBuyerMeetings());
            },
            onOpenMeeting: (meeting) =>
                unawaited(_openMeetingById(meeting.meetingId, reviewPending: true)),
            onOpenPinMeeting: (meeting) => unawaited(
              _openMeetingById(meeting.meetingId, focusPurchasePin: true),
            ),
            onManageTodayMeetup: (meeting, seller, change) =>
                unawaited(_manageTodayMeetup(meeting, seller, change)),
            onShowTodayPurchasePin: (meeting) => unawaited(_showTodayPurchasePin(meeting)),
            onShareTodayMeetup: _meetupSafety == null ? null : _shareTodayMeetup,
            loadTodayMeetupVehicle: _meetupSafety == null ? null : _loadTodayMeetupVehicle,
            realActivity: _marketplace.isNotificationsBacked
                ? _marketplace.notifications
                      .map(
                        (item) => ApprovedActivityView.fromNotification(item),
                      )
                      .toList(growable: false)
                : null,
            activityLoading: _marketplace.notificationsLoading,
            activityError: _marketplace.notificationsError,
            onRefreshActivity: () =>
                unawaited(_marketplace.refreshNotifications()),
            loadRealRewards: widget.accountSession == null
                ? null
                : loadBuyerRewards,
          ),
        );
      case AppPage.recentActivity:
        return ApprovedBuyerNotificationsPage(
          onBack: back,
          repository: _marketplace,
          onOpenNotification: _openNotification,
        );
      case AppPage.hocatrends:
        if (!authenticated) {
          return ApprovedPublicHocatrendsPage(
            accent: accent,
            onSeeSellers: () {
              setState(() => role = UserRole.buyer);
              go(AppPage.buyerSignup);
            },
            onHome: () => resetTo(AppPage.welcome),
            onHocatrends: () {},
            onWinners: () => showMessage('Winners preview is coming soon.'),
            onSignup: () {
              setState(() => role = UserRole.buyer);
              go(AppPage.buyerSignup);
            },
          );
        }
        return ApprovedHocatrendsPage(
          key: ValueKey(_currentMarketplaceSearch?.revision),
          initialQuery: _currentMarketplaceSearch?.query ?? '',
          accent: accent,
          realMode: _realAccountMode,
          trends: _hocatrends,
          loadSellerPhotos: _discoveryBackend?.loadTopicSellers,
          trendsLoading: _hocatrendsLoading,
          trendsError: _hocatrendsError,
          onSyncTrends: _discoveryBackend == null
              ? null
              : () => unawaited(_refreshHocatrends(background: true)),
          onRefreshTrends: _discoveryBackend == null
              ? null
              : () => unawaited(_refreshHocatrends()),
          onSeeSellersForTopic: _discoveryBackend == null
              ? null
              : (topicId) => unawaited(_openTopicSellers(topicId)),
          onSeeSellers: _realAccountMode
              ? () => showMessage(
                  'Seller results are not connected yet. Real trend ranking is pending.',
                )
              : () => go(AppPage.hocatrendsSellers),
        );
      case AppPage.hocatrendsSellers:
        return ApprovedHocatrendsPickedSellersPage(
          onBack: back,
          onChatSeller: () => go(AppPage.buyerChat),
          onNotifications: () => go(AppPage.notifications),
          realMode: _discoveryBackend != null,
          realResults: _topicSellerResults,
          topicLabel: _hocatrends?.items.where((topic) => topic.subjectId == _selectedTopicId).firstOrNull?.label,
          topicCategoryLabel: _hocatrends?.items.where((topic) => topic.subjectId == _selectedTopicId).firstOrNull?.categoryLabel,
          topicCompetition: _hocatrends?.items.where((topic) => topic.subjectId == _selectedTopicId).firstOrNull?.competition,
          resultsLoading: _topicSellersLoading,
          resultsError: _topicSellersError,
          onRetryResults: _selectedTopicId == null
              ? null
              : () => unawaited(_openTopicSellers(_selectedTopicId!)),
          onChatSellerView: (seller) async {
            final backend = _discoveryBackend;
            if (backend == null) return;
            try {
              final opened = await backend.openEnquiry(
                origin: seller.listingId == null ? DiscoveryEnquiryOrigin.hocatrendsEnquiry : DiscoveryEnquiryOrigin.storeListing,
                subjectId: seller.listingId ?? _selectedTopicId!,
                sellerProfileId: seller.sellerProfileId,
                operationKey: LocalMarketplaceRepository.newStoreOperationKey(
                  'enquiry',
                ),
              );
              await _marketplace.refreshChatInbox();
              if(opened.enquiryId==null) throw const StoreBackendException('Enquiry chat is not available yet.');
              await _marketplace.openChatConversation(opened.conversationId,enquiryId:opened.enquiryId);
              if (mounted) go(AppPage.buyerChat);
            } on StoreBackendException catch (error) {
              if (mounted) showMessage(error.message);
            }
          },
        );
      case AppPage.createRequest:
        return ApprovedRequestFlowPage(
          accent: accent,
          requestTitle: widget.accountSession == null
              ? requestTitle
              : _newRequestTitle,
          budget: widget.accountSession == null
              ? requestBudget
              : _newRequestBudget,
          onTitleChanged: widget.accountSession == null
              ? updateRequestTitle
              : (value) => setState(() => _newRequestTitle = value),
          onBudgetChanged: widget.accountSession == null
              ? updateRequestBudget
              : (value) => setState(() => _newRequestBudget = value),
          onBack: back,
          onNotifications: () => go(AppPage.notifications),
          onSubmit: submitBuyerRequest,
          includeAppChrome: true,
          onHome: () => resetTo(AppPage.buyerDashboard),
          onHocatrends: () => resetTo(AppPage.hocatrends),
          onOffers: () => resetTo(AppPage.offersReceived),
          onChats: () => resetTo(AppPage.buyerChats),
          onMore: () => resetTo(AppPage.buyerSupport),
          onSubmitDraft: _marketplace.isRequestsBacked
              ? (draft, operationKey) => _marketplace.createBuyerRequest(
                  draft: draft,
                  operationKey: operationKey,
                )
              : null,
          onCreated: _adoptCreatedRequest,
          categories: _marketplace.requestCategories,
          categoriesLoading: _marketplace.requestCategoriesLoading,
          categoriesError: _marketplace.requestCategoriesError,
          onRefreshCategories: _marketplace.refreshRequestCategories,
          savedAddresses: widget.accountSession?.userId == null || !_marketplace.isRequestsBacked ? null : SavedPlacesBackend(Supabase.instance.client),
          homeAddress: _buyerHomeAddress,
          homeTimezoneId: _savedContactTimezone,
          homeCoordinates: _savedContactCoordinates,
          places:_placesRepository,
          onManageHomeAddress: widget.accountSession == null
              ? null
              : () async {
                  final account = widget.accountSession!;
                  final sheetHostContext =
                      appNavigatorKey.currentState?.overlay?.context;
                  if (sheetHostContext == null) return;
                  await showModalBottomSheet<void>(
                    context: sheetHostContext,
                    isScrollControlled: true,
                    useSafeArea: true,
                    backgroundColor: Colors.transparent,
                    builder: (sheetContext) => PrivateContactEditor(
                      isPopup: true,
                      places: _placesRepository,
                      onResolvedAddress: _rememberContactPlace,
                      onDiscard: () {
                        _pendingContactLocation = null;
                        Navigator.of(sheetContext).pop();
                      },
                      readCurrent: () => account.contact,
                      onSave: _savePrivateContact,
                    ),
                  );
                  if (mounted) setState(() {});
                },
          onSaveLocation: widget.accountSession == null || !_marketplace.isRequestsBacked ? null : (context, location) async {
            final a = location.address;
            if (a == null) return false;
            return savePlaceForNextTime(context, SavedPlacesBackend(Supabase.instance.client),
              PlaceCaptureResult(label: 'Saved place', address: [a.line1,a.line2,a.city,a.state,a.postalCode,a.country]
                .whereType<String>().where((p)=>p.trim().isNotEmpty).join(', '),
                postalAddress:a, latitude:location.coordinates?.latitude, longitude:location.coordinates?.longitude,
                timezoneId:location.timezoneId, source:PlaceCaptureSource.manual));
          },
          onChooseLocation: _marketplace.isRequestsBacked
              ? _chooseRequestLocation
              : null,
        );
      case AppPage.requestSuccess:
        return ApprovedRequestSuccessPage(
          navigation: _approvedBuyerNavigation,
          onViewRequest: () => go(AppPage.buyerRequestDetail),
          onHome: () => resetTo(AppPage.buyerDashboard),
        );
      case AppPage.buyerRequestDetail:
        final activeRequest = _currentBuyerRequest;
        final bookmarkBackend = widget.accountSession?.userId == null
            ? null
            : createConfiguredSavedBackend(widget.accountSession!.userId!);
        final bookmarkReference = activeRequest == null
            ? null
            : SavedItemReference(id: activeRequest.id, type: 'request');
        return ApprovedBuyerRequestDetailsPage(
          bookmarkAction: bookmarkBackend == null || bookmarkReference == null
              ? null
              : SavedItemButton(
                  key: ValueKey('saved-${bookmarkReference.id}'),
                  read: () => bookmarkBackend.isSaved(bookmarkReference),
                  setSaved: (saved, key) =>
                      bookmarkBackend.setSaved(bookmarkReference, saved, key),
                ),
          accent: accent,
          requestTitle: requestTitle,
          budget: requestBudget,
          onBack: back,
          onNotifications: () => go(AppPage.notifications),
          onOffers: () => go(AppPage.offersReceived),
          onSaveRequest: () => setState(() => requestChangePending = true),
          includeAppChrome: true,
          onHome: () => resetTo(AppPage.buyerDashboard),
          onHocatrends: () => resetTo(AppPage.hocatrends),
          onChats: () => resetTo(AppPage.buyerChats),
          onMore: () => resetTo(AppPage.buyerSupport),
          onResolveHomeLocation: _placesRepository == null ? null : () async {
            final address = _buyerHomeAddress;
            if (address == null || address.line1?.trim().isNotEmpty != true) {
              throw StateError('Saved home address required');
            }
            final query = [address.line1, address.line2, address.city, address.state,
              address.postalCode, address.country].whereType<String>()
                .where((part) => part.trim().isNotEmpty).join(', ');
            final resolved = await _placesRepository!.resolveAddress(query);
            return RequestLocation.homeAddress(
              address: PostalAddress(city:resolved.postalAddress?.city ?? address.city,state:resolved.postalAddress?.state ?? address.state),
              coordinates: RequestCoordinates(latitude: resolved.latitude, longitude: resolved.longitude),
              timezoneId: resolved.timezoneId,
            );
          },
          request: activeRequest,
          onRecovery: activeRequest == null ? null : () => go(AppPage.dealRecovery),
          onUpdateRequest: activeRequest == null
              ? null
              : (draft, operationKey) => _marketplace.updateBuyerRequest(
                  requestId: activeRequest.id,
                  expectedRevision: activeRequest.stamp.revision,
                  draft: draft,
                  operationKey: operationKey,
                ),
          onCloseRequest: activeRequest == null
              ? null
              : (operationKey) => _marketplace.closeBuyerRequest(
                  requestId: activeRequest.id,
                  expectedRevision: activeRequest.stamp.revision,
                  operationKey: operationKey,
                ),
          onEditLocation: _marketplace.isRequestsBacked
              ? (context, location) => _chooseRequestLocation(
                  context,
                  initial: location,
                )
              : null,
          onUpdated: (updated) {
            setState(() {
              _activeRequest = updated;
              requestTitle = updated.draft.title;
              requestBudget = _formatRequestBudget(updated.draft);
            });
            _saveSession();
          },
        );
      case AppPage.offersReceived:
      case AppPage.buyerOfferDetail:
        return AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) => ApprovedOffersReceivedPage(
            comparisonRequestTitle: _currentBuyerRequest?.draft.title,
            rewardRequestId: _currentBuyerRequest?.id,
            loadPotentialReward: _loadBuyerRequestPotentialReward,
            onBack: back,
            onNotifications: () => go(AppPage.notifications),
            onViewOffer: _selectSelectedOffer,
            onChat: () => commit(
              next: AppPage.buyerChat,
              message: 'Deal chat opened.',
              update: () {
                offerSelected = true;
                _marketplace.updateOfferStatus(LocalOfferStatus.selected);
              },
            ),
            onFilter: _realAccountMode
                ? () {}
                : () => showMessage('Offer filters opened.'),
            navigation: _approvedBuyerNavigation,
            latestOffer: _marketplace.latestOffer,
            realOffers: _marketplace.isBuyerOffersBacked
                ? _marketplace.buyerOffers
                      .map(_buyerDealView)
                      .toList(growable: false)
                : null,
            budgetMaximum: _currentBuyerRequest?.draft.budget.maximum == null
                ? null
                : _currentBuyerRequest!.draft.budget.maximum!.minorUnits / 100,
            requestClosed:
                _currentBuyerRequest != null &&
                _currentBuyerRequest!.status != RequestStatus.active,
            offersLoading: _marketplace.buyerOffersLoading,
            selectionBusy: _offerSelectionBusy || _buyerDeclineBusy,
            selectionUncertain: _offerSelectionUncertain,
            selectionError: _offerSelectionError,
            onViewSeller: (view) {
              setState(() => _selectedBuyerOffer = view);
              _sellerProfileFromConversation = false;
              go(AppPage.sellerPublicProfile);
            },
            offersError: _marketplace.buyerOffersError,
            onRefreshOffers: _refreshBuyerOffersIfNeeded,
            onOpenOffer: (view) => unawaited(_openBuyerOfferChat(view)),
            onDeclineOffer: (view) => unawaited(_declineBuyerOffer(view)),
            loadSeller: _loadDealSeller,
          ),
        );
      case AppPage.sellerPublicProfile:
        final chatCounterpart = _currentChatCounterpart;
        final selectedOffer = _selectedBuyerOffer;
        final identity = sellerProfileIdentity(
          fromConversation: _sellerProfileFromConversation,
          conversation: chatCounterpart,
          offer: selectedOffer == null
              ? null
              : (
                  profileId: selectedOffer.sellerProfileId,
                  name: selectedOffer.sellerName,
                ),
        );
        final sellerProfileId = identity.profileId;
        final fromChat = _sellerProfileFromConversation;
        final publicStore = widget.accountSession?.userId == null
            ? null
            : createConfiguredSavedBackend(widget.accountSession!.userId!);
        if (sellerProfileId != null &&
            _reviewBackend != null &&
            (_sellerReputationFor != sellerProfileId ||
                (_sellerReputation == null &&
                    !_sellerReputationLoading &&
                    _sellerReputationError == null))) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_loadSellerReputation(sellerProfileId));
          });
        }
        return SellerPublicProfileView(
          onBack: back,
          key:ValueKey('seller-public-profile-$sellerProfileId'),
          onOpenChat: fromChat ? back : null,
          name:identity.name ?? 'Seller',
          load:() async => sellerProfileId==null ? <String,dynamic>{'available':false} : ProfilePresentationBackend(Supabase.instance.client).publicSeller(sellerProfileId),
          listings: publicStore != null && sellerProfileId != null
              ? PublicSellerListings(
                  key: ValueKey('public-store-$sellerProfileId'),
                  repository: publicStore.adapter,
                  sellerProfileId: sellerProfileId,
                  onEnquire: _marketplace.enquiryThreadsActive ? (listing) async {
                    final backend=_discoveryBackend;
                    if(backend==null) return;
                    try {
                      final opened=await backend.openEnquiry(origin:DiscoveryEnquiryOrigin.storeListing,subjectId:listing.id,operationKey:LocalMarketplaceRepository.newStoreOperationKey('store-enquiry'));
                      if(opened.enquiryId==null) throw const StoreBackendException('Enquiry chat is not available yet.');
                      await _marketplace.refreshChatInbox();
                      await _marketplace.openChatConversation(opened.conversationId,enquiryId:opened.enquiryId);
                      if(mounted) go(AppPage.buyerChat);
                    } on StoreBackendException catch(error) {
                      if(mounted) showMessage(error.message);
                    }
                  } : null,
                )
              : null,
          reputation: _sellerReputationFor == sellerProfileId
              ? _sellerReputation
              : null,
          reputationLoading:
              _reviewBackend != null &&
              (_sellerReputationFor != sellerProfileId ||
                  _sellerReputationLoading),
          reputationError: _sellerReputationFor == sellerProfileId
              ? _sellerReputationError
              : null,
          selectionBusy: !fromChat && _offerSelectionBusy,
          selectionError: fromChat ? null : _offerSelectionError,
          onSelect: fromChat
              ? null
              : _realAccountMode
              ? _selectSelectedOffer
              : () => commit(
                  next: AppPage.buyerChat,
                  message: 'Deal chat opened.',
                  update: () {
                    offerSelected = true;
                    _marketplace.updateOfferStatus(LocalOfferStatus.selected);
                  },
                ),
        );
      case AppPage.buyerPublicProfile:
        if (_realAccountMode) {
          final profileId = _currentChatCounterpart?.profileId;
          final conversationId = _marketplace.activeConversationId;
          final offerId = _marketplace.activeChatOfferId;
          final chatBackend = _marketplace.chatBackend;
          return BuyerPublicProfilePage(
            key: ValueKey('buyer-public-$profileId-$conversationId-$offerId'),
            reviews:profileId==null?null:BuyerReviewsBackend(Supabase.instance.client,profileId),
            onOpenChat: back,
            loadRequest: profileId == null || conversationId == null || chatBackend is! MarketplaceChatRequestBackend ? null : () async {
              final request = await (chatBackend as MarketplaceChatRequestBackend).loadConversationRequest(conversationId, offerId: offerId);
              if (_marketplace.activeConversationId != conversationId || _marketplace.activeChatOfferId != offerId || request?.buyerProfileId != profileId) return null;
              return request;
            },
            onBack: back,
            loadAvatar:profileId==null?null:()async=>(await _profileAvatarBackend?.loadMemberAvatar(profileId))?.imageMediaId,
            load: () async {
              final backend = _discoveryBackend;
              if (profileId == null || backend == null) {
                return const PublicBuyerProfile(available: false);
              }
              return backend.loadPublicProfile(profileId);
            },
          );
        }
        return ApprovedBuyerPublicProfilePage(onBack: back);
      case AppPage.buyerChats:
        return AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) => BuyerChatsPage(
            onBack: back,
            onOpenChat: () => go(AppPage.buyerChat),
            onOffers: () => go(AppPage.offersReceived),
            latestOffer: _marketplace.latestOffer,
            latestMessagePreview: _latestConversationPreview,
            realThreads: _marketplace.isChatBacked
                ? _marketplace.chatInbox
                      .map(
                        (summary) => ChatThreadView.fromSummary(
                          summary,
                          viewerUserId: widget.accountSession?.userId ?? '',
                        ),
                      )
                      .toList(growable: false)
                : null,
            threadsLoading: _marketplace.chatInboxLoading,
            threadsError: _marketplace.chatInboxError,
            onRefreshThreads: _refreshChatInboxIfNeeded,
            onOpenThread: _openChatThread,
            onSearchConversations: _marketplace.isChatBacked
                ? _searchChatConversations
                : null,
          ),
        );
      case AppPage.buyerChat:
        _scheduleConversationDealsLoad();
        return AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) => ApprovedBuyerChatPage(
            realContactName: _activeConversationName,
            key: ValueKey(
              'buyer-chat-${_marketplace.activeConversationId ?? 'prototype'}',
            ),
            enquiries: _marketplace.chatEnquiries,
            selectedEnquiryId: _marketplace.activeChatEnquiryId,
            onSelectEnquiry: (id) => unawaited(_selectConversationEnquiry(id)),
            realDeals: _withDealUnreadCounts(_conversationDeals),
            selectedDealId:
                _marketplace.activeChatEnquiryId ??
                _selectedConversationDeal?.offerId ??
                _selectedConversationDeal?.id,
            onSelectRealDeal: _selectConversationDeal,
            meetupProposals: _chatMeetupProposals,
            onRespondToMeetup: _respondToChatMeetup,
            priceProposals: _chatPriceProposals,
            onRespondToPrice: _respondToChatPrice,
            onProposePrice: _openChatPriceEditor,
            onSuggestMeetup: _suggestChatMeetup,
            onTakePhoto: _marketplace.chatAttachmentsSupported
                ? () => unawaited(_pickAndSendChatAttachment(source: ImageSource.camera))
                : null,
            previousDeals: _withDealUnreadCounts(_previousConversationDeals),
            realDealsLoading: _conversationDealsLoading,
            realDealsError: _conversationDealsError,
            realDealsTruncated: _conversationDealsTruncated,
            onRefreshRealDeals: _marketplace.isMeetingsBacked
                ? () => unawaited(_loadConversationDeals(force: true))
                : null,
            onOpenRealDeal: _marketplace.isMeetingsBacked
                ? (meetingId) => unawaited(_openConversationDeal(meetingId))
                : null,
            onBack: back,
            onPrimary: _marketplace.isMeetingsBacked
                ? _buyerChatMeetingAction
                : () => commit(
                    next: AppPage.buyerDashboard,
                    message:
                        'Meeting confirmed and added to Upcoming meetings.',
                    update: () {
                      offerSelected = true;
                      meetingConfirmed = true;
                      _marketplace.updateOfferStatus(
                        LocalOfferStatus.meetingConfirmed,
                      );
                    },
                  ),
            primaryLabel: _marketplace.isMeetingsBacked
                ? _buyerChatMeetingLabel
                : 'Accept to meet',
            onCall: _openCall,
            onMore: () => go(AppPage.reportIssue),
            onReportAndBlock: _reportAndBlockAction,
            onRequestChange: () => showMessage('Request change opened.'),
            onMeetingOptions: _buyerChatOffer == null ? null : () => unawaited(_buyerDealOptions(_buyerChatOffer!)),
            onChangeLocation: _openConversationMeeting,
            onAttach: _marketplace.chatAttachmentsSupported
                ? () => unawaited(_pickAndSendChatAttachment())
                : () => showMessage(
                    'Attachments are not connected yet. Text messages still send.',
                  ),
            attachmentsEnabled: _marketplace.chatAttachmentsSupported,
            pendingAttachmentMediaId:
                _marketplace.pendingChatAttachment?.mediaIds.isNotEmpty == true
                ? _marketplace.pendingChatAttachment!.mediaIds.first
                : null,
            attachmentRetryBusy: _chatSending,
            onRetryAttachment: () => unawaited(_retryChatAttachment()),
            onDiscardAttachment: _discardChatAttachment,
            onSend: _sendChatMessage,
            onSubmitMessage: _marketplace.isChatBacked
                ? _sendChatMessage
                : null,
            initialDraft: _marketplace.unconfirmedChatText,
            onLearnMore: () => go(AppPage.safetyGuide),
            onViewProfile: _openChatCounterpartProfile,
            navigation: _approvedBuyerNavigation,
            meetingConfirmed: _conversationMeetingConfirmed,
            offerRevisionPending: offerRevisionPending,
            onOfferRevisionAccepted: () => commit(
              next: AppPage.buyerDashboard,
              message:
                  'Updated offer accepted. Meeting added to Upcoming meetings.',
              update: () {
                offerRevisionPending = false;
                meetingConfirmed = true;
                _marketplace.updateOfferStatus(
                  LocalOfferStatus.meetingConfirmed,
                );
              },
            ),
            offer: _marketplace.latestOffer,
            sentEntries: _conversationEntriesFor(viewerIsSeller: false),
            onEntrySent: (entry) =>
                _storeConversationEntry(entry, senderIsSeller: false),
            realEntries: _realConversationEntries(includeOfferPitch: true),
            messagesLoading: _marketplace.chatMessagesLoading,
            messagesError: _marketplace.chatMessagesError,
            onRefreshMessages: _refreshChatMessagesIfNeeded,
            onLoadOlder: _marketplace.chatHasOlder
                ? _marketplace.loadOlderChatMessages
                : null,
            olderLoading: _marketplace.chatOlderLoading,
            olderError: _marketplace.chatOlderError,
            sending: _chatSending,
            sendError: _chatSendError,
            muted: _marketplace.isChatBacked ? _marketplace.chatMuted : null,
            onMuteChanged: _marketplace.isChatBacked ? _toggleChatMute : null,
            blockState: _activeBlockState,
            blockWritePending: _blockWritePending,
            onBlockChanged: _marketplace.isChatBacked
                ? _setConversationBlocked
                : null,
            onSearchMessages: _marketplace.isChatBacked && _marketplace.activeChatOfferId==null
                ? _searchChatMessages
                : null,
          ),
        );
      case AppPage.finalizeDeal:
        // Alias to the role conversation: the legacy ScreenBlock page is not a
        // reachable destination and the accepted deal opens in chat.
        return currentPageFor(_upgradedDestination(AppPage.finalizeDeal));
      case AppPage.meetingDetails:
        if (_marketplace.isMeetingsBacked &&
            _marketplace.meetingDetail == null) {
          if (role == UserRole.seller) {
            return Scaffold(
              appBar: AppBar(
                title: const Text('Meetings'),
                leading: BackButton(onPressed: back),
              ),
              body: AnimatedBuilder(
                animation: _marketplace,
                builder: (context, _) => ApprovedSellerMeetsPage(
                  onOpenChat: () {},
                  meetings: _marketplace.meetings,
                  hasMore: _marketplace.meetingsHasMore,
                  onLoadMore: _marketplace.loadMoreMeetings,
                  loading: _marketplace.meetingsLoading,
                  error: _marketplace.meetingsError,
                  onRefresh: () => _marketplace.refreshMeetings(),
                  onOpenMeeting: (meeting) =>
                      _openMeetingById(meeting.meetingId),
                ),
              ),
            );
          }
          return AnimatedBuilder(
            animation: _marketplace,
            builder: (context, _) => ApprovedBuyerMeetingsPage(
              onBack: back,
              meetings: _marketplace.meetings
                  .where(
                    (meeting) =>
                        !_confirmedPurchaseMeetings.contains(meeting.meetingId),
                  )
                  .toList(growable: false),
              loading: _marketplace.meetingsLoading || _buyerCompletionLoading,
              error: _marketplace.meetingsError ?? _buyerCompletionError,
              onLoadMore: _marketplace.meetingsHasMore ? _marketplace.loadMoreMeetings : null,
              onReportPurchase: _reportPastPurchase,
              onRefresh: () {
                unawaited(_marketplace.refreshMeetings());
                unawaited(_refreshConfirmedBuyerMeetings());
              },
              onOpenMeeting: (meeting) =>
                  unawaited(_openMeetingById(meeting.meetingId)),
            ),
          );
        }
        final confirmationMeetingId = _marketplace.meetingDetail?.meetingId;
        return AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) {
            if (_marketplace.isMeetingsBacked &&
                _marketplace.meetingDetail == null) {
              return BuyerStateNotice(
                icon: Icons.event_outlined,
                title: 'Meeting details are updating',
                body:
                    _marketplace.meetingsError ??
                    'Your saved meeting is loading.',
                actionLabel: confirmationMeetingId == null ? 'Back' : 'Try again',
                onAction: confirmationMeetingId == null
                    ? back
                    : () => unawaited(_openMeetingById(confirmationMeetingId)),
              );
            }
            final currentMeeting = _marketplace.meetingDetail;
            final buyerMeetingLayout = role == UserRole.buyer && currentMeeting != null;
            final meetingOffer = buyerMeetingLayout
                ? [..._conversationOfferRecords, ..._marketplace.buyerOffers, ..._buyerHomeOffers]
                    .where((offer) => offer.id == currentMeeting.offerId).firstOrNull
                : null;
            final meetingDetails = ApprovedMeetingDetailsPage(
              buyerMeetupLayout: buyerMeetingLayout,
              sellerDisplayName: meetingOffer?.sellerDisplayName,
              sellerProfileId: meetingOffer?.sellerProfileId,
              loadSeller: buyerMeetingLayout ? _loadDealSeller : null,
              focusPurchasePin: role == UserRole.buyer && _focusedPinMeetingId != null &&
                  _focusedPinMeetingId == _marketplace.meetingDetail?.meetingId,
              competingOffers: role == UserRole.seller &&
                  _marketplace.meetingDetail?.acceptedSchedule != null &&
                  !_marketplace.meetingDetail!.isCancelled
                  ? CompetingOffersPanel(
                      key: ValueKey('competing-${_marketplace.meetingDetail!.requestId}'),
                      requestId: _marketplace.meetingDetail!.requestId,
                    )
                  : null,
              onChoosePurchaseSeller: role == UserRole.buyer
                  ? _chooseMeetingPurchaseSeller
                  : null,
              onReviewBuyer: role == UserRole.seller && widget.accountSession != null
                  ? _reviewMeetingBuyer : null,
              onReviewPurchase: role == UserRole.buyer && _reviewBackend != null && _meetingReviewDue[confirmationMeetingId] == true
                  ? () async {
                      final id = confirmationMeetingId;
                      final userId = widget.accountSession?.userId;
                      await _refreshConfirmedBuyerMeetings();
                      if (!mounted ||
                          userId != widget.accountSession?.userId ||
                          page != AppPage.meetingDetails ||
                          id != _marketplace.meetingDetail?.meetingId) {
                        return;
                      }
                      final purchase = _confirmedPurchaseDetails.values
                          .where((row) => row.meetingId == id)
                          .firstOrNull;
                      if (purchase == null) {
                        showMessage(
                          'Purchase details are still updating. Please try again.',
                        );
                        return;
                      }
                      final eligibility = await _reviewBackend!.loadEligibility(purchase.requestId);
                      if (!mounted || userId != widget.accountSession?.userId || page != AppPage.meetingDetails) return;
                      if (!eligibility.eligible || eligibility.hasReview) {
                        setState(() => _meetingReviewDue[id!] = false);
                        showMessage(eligibility.hasReview ? 'You have already reviewed this purchase.' : 'This purchase is not ready for review.');
                        return;
                      }
                      _reviewRequestId = purchase.requestId;
                      _reviewPurchase = purchase;
                      go(AppPage.buyerReview);
                    }
                  : null,
              purchaseConfirmed: _confirmedPurchaseMeetings.contains(
                _marketplace.meetingDetail?.meetingId,
              ),
              saleConfirmation:
                  _marketplace.isMeetingsBacked &&
                      _marketplace.meetingDetail != null
                  ? SaleConfirmationPanel(
                      key: ValueKey(
                        'sale-${_marketplace.meetingDetail!.meetingId}-${_marketplace.meetingDetail!.revision}',
                      ),
                      adapter: createSaleConfirmationAdapter(),
                      meetingId: _marketplace.meetingDetail!.meetingId,
                      onRefreshMeeting: () async {
                        final id = confirmationMeetingId;
                        if (id == null ||
                            _marketplace.meetingDetail?.meetingId != id) {
                          return;
                        }
                        await _marketplace.loadMeeting(id);
                      },
                      isBuyer: role == UserRole.buyer,
                      compactBuyer: buyerMeetingLayout,
                      purchaseSelected:
                          _marketplace.meetingDetail!.purchaseSelected,
                      meetingAccepted:
                          _marketplace.meetingDetail!.hasAcceptedSchedule &&
                          !_marketplace.meetingDetail!.hasPendingSchedule &&
                          !_marketplace.meetingDetail!.isCancelled,
                      onPurchaseConfirmed: () {
                        final id = confirmationMeetingId;
                        if (mounted && id != null) {
                          if (!_confirmedPurchaseMeetings.contains(id)) {
                            setState(() => _confirmedPurchaseMeetings.add(id));
                          }
                          if (role == UserRole.seller) {
                            unawaited(_refreshConfirmedMeetings());
                          } else {
                            unawaited(_refreshConfirmedBuyerMeetings());
                            unawaited(_refreshMeetingReviewEligibility(id, _marketplace.meetingDetail!.requestId));
                          }
                        }
                      },
                    )
                  : null,
              onBack: back,
              onConfirm:
                  _marketplace.isMeetingsBacked &&
                      _marketplace.meetingDetail != null
                  ? () => _respondToMeeting(accept: true)
                  : () => commit(
                      next: AppPage.buyerConfirmation,
                      message: 'Meeting details saved for both sides.',
                      update: () => meetingConfirmed = true,
                    ),
              meeting: _marketplace.meetingDetail,
              viewerUserId: widget.accountSession?.userId,
              onDirections: _marketplace.isMeetingsBacked
                  ? _openMeetingDirections
                  : null,
              onReschedule: _marketplace.isMeetingsBacked
                  ? _rescheduleMeeting
                  : null,
              busy: _meetingBusy,
              error: _meetingError,
              onDecline: _marketplace.isMeetingsBacked
                  ? () => _respondToMeeting(accept: false)
                  : null,
              onCancel: _marketplace.isMeetingsBacked ? _cancelMeeting : null,
            );
            return role == UserRole.seller
                ? RoleAssetVariant(
                    sourceRoot: 'assets/approved_onboarding_home',
                    variantRoot: 'assets/approved_seller/onboarding_home',
                    child: meetingDetails,
                  )
                : meetingDetails;
          },
        );
      case AppPage.buyerConfirmation:
        return ApprovedBuyerAfterMeetupPage(
          requestTitle: requestTitle,
          onBack: back,
          navigation: _approvedBuyerNavigation,
          onReview: () => commit(
            next: AppPage.buyerReview,
            message: 'Deal marked completed. Review is ready.',
            update: () {
              dealCompleted = true;
              dealFailed = false;
            },
          ),
          onDealIssue: () => go(AppPage.dealRecovery),
          onReport: () => go(AppPage.reportIssue),
        );
      case AppPage.dealRecovery:
        return AnimatedBuilder(
          animation: _reopenFlow,
          builder: (context, _) => ApprovedBuyerDealRecoveryPage(
            realRequestTitle: _marketplace.isRequestsBacked ? _currentBuyerRequest?.draft.title : null,
            realRequestBudget: _marketplace.isRequestsBacked && _currentBuyerRequest != null
                ? _formatRequestBudget(_currentBuyerRequest!.draft) : null,
            onBack: back,
            navigation: _approvedBuyerNavigation,
            actionBusy: _reopenFlow.busy,
            actionError: _reopenFlow.error,
            actionUncertain: _reopenFlow.uncertain,
            onDiscard: _marketplace.isRequestsBacked
                ? _discardReopenIntent
                : null,
            onReopen: _marketplace.isRequestsBacked
                ? () => unawaited(_reopenCurrentRequest())
                : () => commit(
                    next: AppPage.buyerRequestDetail,
                    message: 'Request reopened. Backup offers are available.',
                    update: () {
                      offerSelected = false;
                      meetingConfirmed = false;
                      dealFailed = true;
                      requestReopened = true;
                    },
                  ),
            onBackup: _marketplace.isRequestsBacked
                ? () => go(AppPage.offersReceived)
                : () => commit(
              next: AppPage.offersReceived,
              message: 'Backup offers restored for comparison.',
              update: () {
                offerSelected = false;
                meetingConfirmed = false;
                dealFailed = true;
                requestReopened = true;
              },
            ),
            onReport: () => go(AppPage.reportIssue),
          ),
        );
      case AppPage.buyerReview:
        return ApprovedBuyerReviewPage(
          imageUpload: const bool.fromEnvironment('HOCALIST_REVIEW_PHOTOS')
              ? configuredImageUpload('purchase_review')
              : null,
          onNotifications: () => go(AppPage.notifications),
          onBack: back,
          navigation: _approvedBuyerNavigation,
          onFinish: () {
            final meetingId = _reviewPurchase?.meetingId;
            if (meetingId != null) _meetingReviewDue[meetingId] = false;
            resetTo(AppPage.buyerWallet);
          },
          backend: _reviewBackend,
          requestId: _reviewRequestId ?? _currentBuyerRequest?.id,
          purchase: _reviewPurchase,
          sellerName: _reviewRequestId == null
              ? _selectedBuyerOffer?.sellerName
              : null,
        );
      case AppPage.buyerWallet:
        final historyBackend = widget.accountSession != null
            ? createConfiguredCommercialWalletBackend()
            : null;
        return ApprovedBuyerDealHistoryPage(
          realContent: widget.accountSession != null
              ? ApprovedBuyerDealHistoryRealSections(
                  load: historyBackend?.loadSaleHistory,
                  loadDetail: historyBackend?.loadSaleDetail,
                  loadSummary: historyBackend is CommercialDealSummaryBackend
                      ? (historyBackend as CommercialDealSummaryBackend)
                            .loadDealSummary
                      : null,
                  onReview: _reviewBackend == null
                      ? null
                      : (detail) {
                          _reviewRequestId = detail.requestId;
                          _reviewPurchase = detail;
                          go(AppPage.buyerReview);
                        },
                  supportReviewRequested: dealSupportReviewRequested,
                  onSupport: () => go(AppPage.reportIssue),
                )
              : null,
          onBack: history.isEmpty
              ? () => resetTo(AppPage.buyerDashboard)
              : back,
          navigation: _approvedBuyerNavigation,
          dealCompleted: dealCompleted,
          dealFailed: dealFailed,
          requestReopened: requestReopened,
          supportReviewRequested: dealSupportReviewRequested,
          requestTitle: requestTitle,
          sellerName: sellerName,
          offerPrice: offerPrice,
          onSupport: widget.accountSession != null
              ? () => go(AppPage.reportIssue)
              : () {
                  setState(() => dealSupportReviewRequested = true);
                  _saveSession();
                  showMessage('Support review request saved.');
                },
        );
      case AppPage.buyerRewardsDetail:
        final rewardsBackend = widget.accountSession != null
            ? createConfiguredCommercialWalletBackend()
            : null;
        final statusLoader = widget.accountSession != null
            ? createConfiguredWithdrawalStatusLoader()
            : null;
        return ApprovedBuyerRewardsDetailPage(
          realContent: widget.accountSession != null
              ? ApprovedBuyerRewardsRealSections(

                  payoutSetup: BuyerPayoutSetup(key: ValueKey(widget.accountSession?.userId)),
                  load: rewardsBackend?.loadRewardWallet,
                  loadWithdrawals: statusLoader,
                  openWithdrawal: (context) => showModalBottomSheet<bool>(
                    context: context, isScrollControlled: true, useSafeArea: true,
                    enableDrag: false,
                    backgroundColor: Colors.transparent,
                    builder: (sheet) {
                      final backend = createConfiguredWithdrawalBackend();
                      if (backend == null && statusLoader == null) {
                        return BuyerModalSheet(title: 'Withdraw rewards',
                          onClose: () => Navigator.pop(sheet),
                          child: const Text('Withdrawals are currently unavailable.'));
                      }
                      return BuyerPayoutSetup(
                        backend: backend,
                        loadWithdrawals: backend?.loadStatus ?? statusLoader,
                      );
                    },
                  ),
                  onDealHistory: () => go(AppPage.buyerWallet),
                )
              : null,
          onBack: back,
          onDealHistory: () => go(AppPage.buyerWallet),
          onWithdraw: () => go(AppPage.withdrawal),
        );
      case AppPage.withdrawal:
        return ApprovedBuyerWithdrawalPage(
          onBack: back,
          onComplete: () {
            setState(() => withdrawalRequested = true);
            _saveSession();
            showMessage('Withdrawal request saved for payout processing.');
          },
        );
      case AppPage.supportReviewStatus:
        if (widget.accountSession != null) return _realSupportPage();
        return BuyerSupportStatusPage(
          accent: accent,
          actionLabel: history.isEmpty
              ? 'View Buyer deal history'
              : 'Back to Help & Support',
          onAction: history.isEmpty ? () => go(AppPage.buyerWallet) : back,
        );
      case AppPage.buyerSupport:
        return SupportPage(
          onTrustedContacts: _trustedMeetup == null
              ? null
              : () => unawaited(_openTrustedMeetup()),
          onLegalPrivacy: _openLegalPrivacy,
          onViewPublicProfile: _realAccountMode ? () => _previewPublicProfile(false) : null,
          accent: accent,
          name: buyerName,
          avatarMediaId: _profileAvatarMediaId,
          email: _realAccountMode
              ? (widget.accountSession?.email ?? 'Signed in')
              : 'maya.chen@example.com',
          onRewards: () => go(AppPage.buyerRewardsDetail),
          onSaved: () => go(AppPage.savedItems),
          onSafety: () => go(AppPage.safetyGuide),
          onReport: () => go(AppPage.reportIssue),
          onHelp: () => go(AppPage.helpSupport),
          onEditProfile: () => go(AppPage.editProfile),
          onSettings: () => go(AppPage.buyerSettings),
          onLogout: logout,
          onProfilePhotoAction: _changeBuyerProfileAvatar,
        );
      case AppPage.notifications:
        return ApprovedBuyerNotificationsPage(
          onBack: back,
          title: 'Notifications',
          repository: _marketplace,
          onOpenNotification: _openNotification,
        );
      case AppPage.buyerNotificationPreferences:
        return BuyerNotificationPreferencesPage(
          accent: accent,
          repository: _marketplace,
        );
      case AppPage.savedItems:
        final savedBackend = widget.accountSession?.userId == null
            ? null
            : createConfiguredSavedBackend(widget.accountSession!.userId!);
        return SavedItemsPage(
          accent: accent,
          realMode: widget.accountSession != null,
          load: savedBackend?.load,
          remove: savedBackend == null
              ? null
              : (reference, key) =>
                    savedBackend.setSaved(reference, false, key),
        );
      case AppPage.safetyGuide:
        if (role == UserRole.seller) {
          return ApprovedSellerSafetyGuidePage(
            onBack: back,
            onHelp: () => go(AppPage.helpSupport),
          );
        }
        return SafetyGuidePage(accent: accent);
      case AppPage.reportIssue:
        if (widget.accountSession != null) return _realSupportPage();
        return ReportIssuePage(
          accent: accent,
          chatViewerIsSeller: _supportFromChat ? role == UserRole.seller : null,
          submitted: reportSubmitted,
          onSubmit: () => commit(
            next: AppPage.reportIssue,
            message: 'Sample report saved on this device.',
            update: () => reportSubmitted = true,
            resetHistory: true,
          ),
        );
      case AppPage.helpSupport:
        if (role == UserRole.seller) {
          return ApprovedSellerHelpSupportPage(
            onBack: back,
            onSafety: () => go(AppPage.safetyGuide),
            onContactSupport: _realAccountMode
                ? () => go(AppPage.supportReviewStatus)
                : null,
            onReportSafety: _realAccountMode
                ? () => go(AppPage.reportIssue)
                : null,
          );
        }
        return HelpSupportPage(
          accent: accent,
          connected: _realAccountMode,
          onReport: () => go(AppPage.reportIssue),
          onContactSupport: () => go(AppPage.supportReviewStatus),
        );
      case AppPage.buyerSettings:
        return BuyerSettingsPage(
          onBack: back,
          darkMode: darkMode,
          textSize: textSize,
          onEditProfile: () => go(AppPage.editProfile),
          onThemeChanged: updateThemeMode,
          onAccessibility: () => go(AppPage.accessibility),
          onSecurity: widget.accountSession == null
              ? null
              : () => go(AppPage.accountSecurity),
          securityContent: widget.accountSession == null
              ? null
              : AccountSecurityPage(
                  controller: widget.accountSession!,
                  onBack: back,
                  embedded: true,
                ),
          securityStatus: widget.accountSession == null ? null : 'Available',
          pendingEmailChange: widget.accountSession?.pendingEmailChange,
          onAccountLifecycle: widget.accountSession == null
              ? null
              : () => go(AppPage.accountLifecycle),
          onNotificationPreferences: () => go(AppPage.buyerNotificationPreferences),
        );
      case AppPage.sellerSettings:
        return ApprovedSellerSettingsPage(
          darkMode: darkMode,
          textSizeLabel: textSize.label,
          onBack: back,
          onEditProfile: () => go(AppPage.editProfile),
          onThemeChanged: updateThemeMode,
          onAccessibility: () => go(AppPage.accessibility),
          onSecurity: widget.accountSession == null
              ? null
              : () => go(AppPage.accountSecurity),
          securityContent: widget.accountSession == null
              ? null
              : AccountSecurityPage(
                  controller: widget.accountSession!,
                  onBack: back,
                  embedded: true,
                ),
          securityStatus: widget.accountSession == null ? null : 'Available',
          pendingEmailChange: widget.accountSession?.pendingEmailChange,
          onAccountLifecycle: widget.accountSession == null
              ? null
              : () => go(AppPage.accountLifecycle),
          onNotificationPreferences: () => go(AppPage.sellerNotificationPreferences),
        );
      case AppPage.accountSecurity:
        final securitySession = widget.accountSession;
        if (securitySession == null) {
          return BuyerStateNotice(
            icon: Icons.lock_outline,
            title: 'Sign in to manage security',
            body: 'Password and email settings require an active account.',
            actionLabel: 'Back',
            onAction: back,
          );
        }
        return AccountSecurityPage(controller: securitySession, onBack: back);
      case AppPage.accountLifecycle:
        final lifecycleSession = widget.accountSession;
        final lifecycleUserId = lifecycleSession?.userId;
        return AccountLifecyclePage(
          key: ValueKey((lifecycleUserId, _accountDeletionReceiptRevision)),
          seller: role == UserRole.seller,
          backend: createConfiguredAccountLifecycleBackend(),
          deletionActions: createConfiguredAccountDeletionActions(
            signOut: lifecycleSession == null ? null : () {
              lifecycleSession.returnToLogin = true;
              return lifecycleSession.logout();
            },
          ),
          isSessionCurrent: lifecycleSession == null || lifecycleUserId == null
              ? null
              : () => lifecycleSession.userId == lifecycleUserId,
          onBack: back,
        );
      case AppPage.accessibility:
        return AccessibilityPage(
          seller: role == UserRole.seller,
          appliedPreferences: accessibilityPreferences,
          onApply: applyAccessibilityPreferences,
          onBack: back,
        );
      case AppPage.sellerProfileSetup:
      case AppPage.editProfile:
        if (_realAccountMode && page == AppPage.editProfile) return _profileOverview(role == UserRole.seller);
        final account = widget.accountSession;
        final categoryBackend = createConfiguredProfileCategoriesBackend();
        final contactEditor = account == null
            ? null
            : PrivateContactEditor(
                places:_placesRepository,
                onResolvedAddress:_rememberContactPlace,
                onDiscard:()=>_pendingContactLocation=null,
                readCurrent: () => account.contact,
                onSave: _savePrivateContact,
              );
        if (role == UserRole.seller) {
          return ApprovedSellerEditProfilePage(
            name: sellerName,
            onNameChanged: updateSellerName,
            onBack: back,
            email: widget.accountSession?.email,
            serviceAreaLabel: widget.accountSession?.profile?.areaLabel,
            profileNote: widget.accountSession?.profile?.profileNote,
            avatarMediaId: _profileAvatarMediaId,
            avatarPending:
                _profileAvatarIntents.containsKey('seller') ||
                _profileAvatarUploads.containsKey('seller'),
            onRetryAvatar: () => unawaited(_retryProfileAvatar('seller')),
            onDiscardAvatar: () => _discardProfileAvatar('seller'),
            onProfilePhotoAction: _changeSellerProfileAvatar,
            profileDetailsEditor: account == null
                ? null
                : ProfileDetailsEditor(
                    seller: true,
                    areaReadOnly: true,
                    hideRadius: true,
                    readCurrent: () => account.profile,
                    onSave: account.updateProfileDetails,
                    readDisplayName: () => sellerName,
                    onSaved: () { showMessage('Profile saved.'); unawaited(_refreshDiscoveryOrigin()); },
                  ),
            contactEditor: account == null ? null : KeyedSubtree(key: _sellerLocationSettingsKey, child: _businessAddressEditor()),
            categoryEditor: categoryBackend == null
                ? null
                : SellerCategoryEditor(
                    load: categoryBackend.loadSellerCategories,
                    save: (revision, ids) =>
                        categoryBackend.updateSellerCategories(
                          expectedRevision: revision,
                          categoryIds: ids,
                          operationKey:
                              LocalMarketplaceRepository.newStoreOperationKey(
                                'seller-categories',
                              ),
                        ),
                    onSaved: _reloadSellerCategoriesAfterEdit,
                  ),
            onDone: () async {
              if (!await _saveProfileName(sellerName, seller: true)) return;
              if (mounted) {
                resetTo(
                  page == AppPage.sellerProfileSetup
                      ? AppPage.sellerDashboard
                      : AppPage.sellerProfile,
                );
              }
            },
          );
        }
        return BuyerProfileEditPage(
          realEmail: account?.email,
          contactEditor: contactEditor,
          profileDetailsEditor: account == null
              ? null
              : ProfileDetailsEditor(
                  readCurrent: () => account.profile,
                  readDisplayName: () => buyerName,
                  onSave: account.updateProfileDetails,
                  onSaved: () => showMessage('Profile saved.'),
                ),
          visibilityEditor: _discoveryBackend == null
              ? null
              : BuyerProfileVisibilityEditor(
                  key: ValueKey('buyer-visibility-${account?.userId}'),
                  backend: _discoveryBackend!,
                ),
          name: buyerName,
          avatarMediaId: _profileAvatarMediaId,
          avatarPending:
              _profileAvatarIntents.containsKey('buyer') ||
              _profileAvatarUploads.containsKey('buyer'),
          onRetryAvatar: () => unawaited(_retryProfileAvatar('buyer')),
          onDiscardAvatar: () => _discardProfileAvatar('buyer'),
          onNameChanged: updateBuyerName,
          onDone: () async {
            if (!await _saveProfileName(buyerName, seller: false)) return;
            if (mounted) resetTo(AppPage.buyerSettings);
          },
          onProfilePhotoAction: _changeBuyerProfileAvatar,
        );
      case AppPage.sellerSignup:
        return RoleAssetVariant(
          sourceRoot: 'assets/approved_onboarding_home',
          variantRoot: 'assets/approved_seller/onboarding_home',
          child: ApprovedAccountCreationPage(
            role: ApprovedAccountRole.seller,
            draft: _signupDraft,
            name: _signupDraft.name,
            onNameChanged: updateSellerName,
            onRoleChanged: (nextRole) {
              setState(
                () => role = nextRole == ApprovedAccountRole.buyer
                    ? UserRole.buyer
                    : UserRole.seller,
              );
              resetTo(
                nextRole == ApprovedAccountRole.buyer
                    ? AppPage.buyerSignup
                    : AppPage.sellerSignup,
              );
            },
            onClose: () => resetTo(AppPage.welcome),
            onSignup: () => go(AppPage.sellerTutorial),
            onLogin: () => completeAuthentication(
              UserRole.seller,
              AppPage.sellerDashboard,
            ),
            onUploadProfile: () => showMessage('Profile image picker opened.'),
          ),
        );
      case AppPage.sellerTutorial:
        return ApprovedSellerTutorialPage(
          name: widget.accountSession?.profile?.displayName ?? _signupDraft.name,
          avatarMediaId: _profileAvatarMediaId,
          onContinue: () => completeAuthentication(
            UserRole.seller,
            AppPage.sellerProfileSetup,
          ),
          onClose: () =>
              completeAuthentication(UserRole.seller, AppPage.sellerDashboard),
        );
      case AppPage.sellerVerification:
        _ensureBusinessAddressLoaded();
        final trustBackend = createConfiguredTrustBackend();
        return ApprovedSellerVerificationPage(
          onBack: back,
          onFinish: () => resetTo(AppPage.sellerDashboard),
          identityStatus: trustBackend == null
              ? null
              : switch (_accountHealth?.reviewStatus) {
                  'approved' => 'Review approved',
                  'pending' => 'Under review',
                  'rejected' => 'Review not approved',
                  'not_submitted' => 'Not submitted',
                  _ => 'Checking status…',
                },
          phoneStatus: trustBackend == null
              ? null
              : _accountHealth == null
              ? 'Checking status…'
              : _accountHealth!.phoneVerified
              ? 'Verified'
              : 'Not verified',
          emailStatus: _accountHealth == null ? 'Checking…' : _accountHealth!.emailVerified ? 'Verified' : 'Not verified',
          emailSection: trustBackend == null ? null : ContactVerificationPanel(
            showPhone: false,
            service: ContactVerificationService(Supabase.instance.client),
            onChanged: () => unawaited(_refreshAccountHealth()),
          ),
          areaSection: widget.accountSession == null ? null : Column(children:[
            _businessAddressEditor(),
          ]),
          areaStatus: trustBackend == null
              ? null
              : (_sellerBusinessAddress?.isEmpty == false || (widget.accountSession?.profile?.areaLabel?.trim().isNotEmpty ?? false))
              ? 'Area saved'
              : 'No area saved',
          contactSection: trustBackend == null ? null : ContactVerificationPanel(
                  showEmail: false,
                  key: ValueKey('contact-verification-${widget.accountSession?.userId}'),
                  service: ContactVerificationService(Supabase.instance.client),
                  onChanged: () => unawaited(_refreshAccountHealth()),
                ),
          reviewSection: trustBackend == null
              ? null
              : VerificationReviewPanel(
                  load: trustBackend.loadStatus,
                  onStatusChanged: () => unawaited(_refreshAccountHealth()),
                  submit: (kind, note, operationKey) =>
                      trustBackend.submitVerification(
                        kind: kind,
                        note: note,
                        operationKey: operationKey,
                      ),
                  appeal: (restrictionId, body, operationKey) =>
                      trustBackend.submitAppeal(
                        restrictionId: restrictionId,
                        body: body,
                        operationKey: operationKey,
                      ),
                  evidenceUpload: configuredImageUpload('review'),
                  attachEvidence: (id, media, key) =>
                      trustBackend.attachReviewEvidence(
                        submissionId: id,
                        mediaIds: media,
                        operationKey: key,
                      ),
                  detachEvidence: (id, media, key) =>
                      trustBackend.detachReviewEvidence(
                        submissionId: id,
                        mediaId: media,
                        operationKey: key,
                      ),
                ),
        );
      case AppPage.sellerDashboard:
        return _sellerShell(
          selected: SellerNavDestination.home,
          child: AnimatedBuilder(
            animation: _marketplace,
            builder: (context, _) => ApprovedSellerHomePage(
              key:ValueKey('seller-home-${widget.accountSession?.userId ?? 'demo'}'),
              avatarMediaId:_profileAvatarMediaId,
              startupSnapshot: _visibleHomeSnapshot(true),
              loadSummary:_realAccountMode ? _loadSellerHomeSummary : null,
              loadPlan: _realAccountMode ? _loadSellerHomePlan : null,
              todayMeetup: _sellerTodayMeetup(),
              dealsInProgress: _sellerHomeDealCards(),
              upcomingMeetings: _sellerHomeUpcomingMeetings(),
              onRefresh: () async {
                await Future.wait([_marketplace.refreshSellerLeads(), _marketplace.refreshSellerOffers(),
                  _refreshRecommendedLeads(),_refreshAccountHealth(),
                  if (_marketplace.isMeetingsBacked) _marketplace.refreshMeetings(),
                  if (_marketplace.isChatBacked) _marketplace.refreshChatInbox(),
                  _refreshConfirmedMeetings()]);
              },
              onSetupBusiness:()=>go(AppPage.editProfile),
              onLeads: () {
                _focusedSellerLead = null;
                resetTo(AppPage.marketplace);
              },
              onOpenLead: (lead) {
                _rememberLead(lead);
                final offer = _marketplace.sellerOffers.where((offer) =>
                    offer.requestId == lead.requestId &&
                    (offer.status == OfferStatus.submitted || offer.status == OfferStatus.selected)).firstOrNull;
                if (offer != null) {
                  unawaited(_openSellerOffer(offer));
                  return;
                }
                _focusedSellerLead = lead;
                resetTo(AppPage.marketplace);
              },
              onOpenRecentOffer: (offer) => unawaited(_openSellerOffer(offer)),
              onBrowseRequests: () => resetTo(AppPage.marketplace),
              onOfferHistory: () => go(AppPage.sellerOfferHistory),
              sellerName: sellerName,
              realLeads: _marketplace.isLeadsBacked ? _homeSellerLeads : null,
              sellerOffers: _marketplace.sellerOffers,
              leadsLoading: _marketplace.sellerLeadsLoading,
              leadsError: _marketplace.sellerLeadsError,
              onRefreshLeads: _marketplace.refreshSellerLeads,
              offersCount: _marketplace.isSellerOffersBacked
                  ? _marketplace.sellerOffers.length
                  : null,
              offersLoading: _marketplace.sellerOffersLoading,
              offersError: _marketplace.sellerOffersError,
              onRefreshOffers: _marketplace.isSellerOffersBacked
                  ? () => unawaited(_marketplace.refreshSellerOffers())
                  : null,
              recommendedLeads: _recommendedLeads,
              recommendationsLocked: _recommendationsLocked,
              recommendedLoading: _recommendedLeadsLoading,
              recommendedError: _recommendedLeadsError,
              onRefreshRecommended: _discoveryBackend == null
                  ? null
                  : () => unawaited(_refreshRecommendedLeads()),
              accountHealth: _accountHealth,
              serviceAreaSaved: _sellerBusinessAddress?.isEmpty == false || (widget.accountSession?.profile?.areaLabel?.trim().isNotEmpty ?? false),
              accountHealthLoading: _accountHealthLoading,
              accountHealthError: _accountHealthError,
              onRefreshAccountHealth: () => unawaited(_refreshAccountHealth()),
              onOpenVerification: kTrustReviewEnabled
                  ? () => go(AppPage.sellerVerification)
                  : null,
              onAppealRestriction: kTrustReviewEnabled
                  ? (_) => go(AppPage.sellerVerification)
                  : null,
            ),
          ),
        );
      case AppPage.sellerStore:
        final storeProfileId = widget.accountSession?.profile?.membershipId;
        final leadLoader = _marketplace.leadsBackend;
        return _sellerShell(
          selected: SellerNavDestination.store,
          child: ApprovedSellerStorePage(
            key: ValueKey('seller-store-$storeProfileId'),
            loadPublicProfile: storeProfileId == null
                ? null
                : () => ProfilePresentationBackend(Supabase.instance.client)
                    .publicSeller(storeProfileId),
            loadEntitlement: !_realAccountMode ? null : () async =>
                await createConfiguredEntitlementBackend()?.loadEntitlement(),
            loadMatchingRequests: leadLoader is! MarketplacePagedLeadsBackend
                ? null
                : (listing) async {
                    final matches = await (leadLoader as MarketplacePagedLeadsBackend).loadLeadPage(
                      filter: DiscoveryLeadFilter(
                        categoryId: listing.categoryId,
                        kind: listing.kind == LocalListingKind.product
                            ? RequestKind.product : RequestKind.service,
                      ),
                      limit: 10,
                    );
                    return [
                      for (var i = 0; i < matches.items.length; i++)
                        SellerLeadView.fromProjection(
                          matches.items[i],
                          matchReasons: i < matches.matchReasons.length
                              ? matches.matchReasons[i] : const [],
                        ),
                    ];
                  },
            onOpenMatchingRequest: (lead) {
              _rememberLead(lead);
              _focusedSellerLead = lead;
              go(AppPage.marketplace);
            },
            hocatrendsControl: _discoveryBackend == null ? null : (id) => HocatrendsOfferPanel(
              key: ValueKey(id), forListing: true,
              load: () => _discoveryBackend!.hocatrendsListingPreference(id),
              save: (enabled) => _discoveryBackend!.hocatrendsListingPreference(id, enabled: enabled),
            ),
            repository: _marketplace,
            sellerName: sellerName,
            sellerProfileId: storeProfileId,
            onStoreSettings: () => go(AppPage.sellerProfile),
          ),
        );
      case AppPage.marketplace:
        _ensureBusinessAddressLoaded();
        return _sellerShell(
          selected: SellerNavDestination.home,
          child: AnimatedBuilder(
            animation: _marketplace,
            builder: (context, _) => ApprovedSellerLeadsPage(
              key: ValueKey(_currentMarketplaceSearch?.revision),
              initialQuery: _currentMarketplaceSearch?.query ?? '',
              automaticTimezone: true,
              resolveBusinessPlace: _resolveBusinessPlace,
              readBusinessAddress: _offerBusinessAddress,
              onAddBusinessAddress: _addOfferBusinessAddress,
              focusedLead: _focusedSellerLead,
              onInteract: _rememberLead,
              sellerName: sellerName,
              onOfferSubmitted: _submitSellerOffer,
              loadLeadInsights: _discoveryBackend?.loadLeadInsights,
              onComparePlans: _realAccountMode ? () {
                _billingUpgradeRequested = true;
                go(AppPage.sellerBilling);
              } : null,
              onValidateLead: _marketplace.isOffersBacked
                  ? (lead) async {
                      final client = Supabase.instance.client;
                      final identity = client.auth.currentUser?.id;
                      if (identity == null || lead.requestId == null) {
                        return null;
                      }
                      final result = await createMarketplaceDataAdapter(
                        client: client,
                      ).fetchSellerRequest(lead.requestId!);
                      if (!mounted ||
                          page != AppPage.marketplace ||
                          identity != client.auth.currentUser?.id) {
                        return null;
                      }
                      final fresh = result.valueOrNull;
                      if (fresh == null ||
                          fresh.discoveryOpen == false ||
                          (fresh.acceptanceExpiresAt != null &&
                              !fresh.acceptanceExpiresAt!.isAfter(
                                DateTime.now().toUtc(),
                              ))) {
                        return null;
                      }
                      return SellerLeadView.fromProjection(fresh);
                    }
                  : null,
              leads: _marketplace.isLeadsBacked
                  ? _marketplace.sellerLeads
                        .map(SellerLeadView.fromProjection)
                        .toList(growable: false)
                  : null,
              leadsLoading: _marketplace.sellerLeadsLoading,
              leadsError: _marketplace.sellerLeadsError,
              onRefreshLeads: _marketplace.refreshSellerLeads,
              categories: _marketplace.storeCategories,
              categoriesLoading: _marketplace.leadCategoriesLoading,
              categoriesError: _marketplace.leadCategoriesError,
              onRefreshCategories: _marketplace.isStoreBacked
                  ? () => unawaited(_marketplace.refreshLeadCategories())
                  : null,
              offerTimezones: _marketplace.offerTimezones,
              offeredRequestIds: _marketplace.sellerOffers
                  .where(
                    (offer) =>
                        offer.status == OfferStatus.submitted ||
                        offer.status == OfferStatus.selected,
                  )
                  .map((offer) => offer.requestId)
                  .toSet(),
              uploadImage: _marketplace.isOffersBacked
                  ? configuredImageUpload('offer')
                  : null,
              onSubmitOffer: _marketplace.isOffersBacked
                  ? (lead, terms, operationKey) =>
                        _marketplace.submitOfferForRequest(
                          requestId: lead.requestId!,
                          terms: terms,
                          operationKey: operationKey,
                        )
                  : null,
              onChooseSpecificLocation: _marketplace.isOffersBacked
                  ? _chooseOfferPlace
                  : null,
              leadPaging:
                  _marketplace.leadsBackend is MarketplacePagedLeadsBackend
                  ? _marketplace.leadsBackend as MarketplacePagedLeadsBackend
                  : null,
              onOpenLocationSettings: () => _openAddresses(true),
              onLoadSearchLocation: () async {
                final origin = await _sellerSearchLocation.load();
                if (mounted) setState(() => _discoveryOrigin = origin);
                return origin;
              },
              onSearchLocations: (query) {
                if (_discoveryPlacesSession == null || _discoveryPlacesSession!.isExpiredAt(DateTime.now())) _discoveryPlacesSession = PlacesSession.start();
                return _placesRepository!.search(input: query, session: _discoveryPlacesSession!);
              },
              onSelectSearchLocation: (option) async {
                final place = await _placesRepository!.resolve(placeId: option.placeId, session: _discoveryPlacesSession!);
                _discoveryPlacesSession = null;
                final input = SellerDiscoveryOriginInput(areaLabel: place.address, latitude: place.latitude, longitude: place.longitude);
                _sellerSearchLocation.remember(input);
                return input;
              },
              discoveryOrigin: _discoveryOrigin,
              discoveryOriginLoading: _discoveryOriginLoading,
              onSaveDiscoveryOrigin: _discoveryBackend == null
                  ? null
                  : (input, operationKey) => _sellerSearchLocation.save(input, operationKey),
              onDiscoveryOriginSaved: (saved) {
                setState(() => _discoveryOrigin = saved);
                unawaited(_refreshRecommendedLeads());
              },
            ),
          ),
        );
      case AppPage.sellerMeets:
        return _sellerShell(
          selected: SellerNavDestination.meets,
          child: AnimatedBuilder(
            animation: _marketplace,
            builder: (context, _) => ApprovedSellerMeetsPage(
              meetings: _marketplace.isMeetingsBacked
                  ? _marketplace.meetings
                  : null,
              loading: _marketplace.meetingsLoading,
              hasMore: _marketplace.meetingsHasMore,
              onLoadMore: _marketplace.loadMoreMeetings,
              error: _marketplace.meetingsError,
              onRefresh: () async {
                await Future.wait([
                  _marketplace.refreshMeetings(),
                  _refreshConfirmedMeetings(),
                ]);
              },
              onOpenMeeting: (meeting) => _openMeetingById(meeting.meetingId),
              onMeetingAction: _sellerMeetingAction,
              onMessageMeeting: (meeting) =>
                  unawaited(_openMeetingChat(meeting)),
              onDirectionsMeeting: (meeting) =>
                  unawaited(_openMeetingDirections(meeting)),
              onOpenChat: () => go(AppPage.sellerConversation),
              dealCompleted: dealCompleted,
              completedMeetingIds: _sellerCompletedMeetingIds,
              onPinVerified: () {
                setState(() {
                  dealCompleted = true;
                  dealFailed = false;
                  _marketplace.updateOfferStatus(LocalOfferStatus.completed);
                });
                _saveSession();
              },
            ),
          ),
        );
      case AppPage.sellerChat:
        return _sellerShell(
          selected: SellerNavDestination.chats,
          child: AnimatedBuilder(
            animation: _marketplace,
            builder: (context, _) => ApprovedSellerChatsPage(
              onOpenConversation: () => go(AppPage.sellerConversation),
              latestOffer: _marketplace.latestOffer,
              latestMessagePreview: _latestConversationPreview,
              realThreads: _marketplace.isChatBacked
                  ? _marketplace.chatInbox
                        .map(
                          (summary) => ChatThreadView.fromSummary(
                            summary,
                            viewerUserId: widget.accountSession?.userId ?? '',
                          ),
                        )
                        .toList(growable: false)
                  : null,
              threadsLoading: _marketplace.chatInboxLoading,
              threadsError: _marketplace.chatInboxError,
              onRefreshThreads: _refreshChatInboxIfNeeded,
              onOpenThread: _openChatThread,
              onSearchConversations: _marketplace.isChatBacked
                  ? _searchChatConversations
                  : null,
            ),
          ),
        );
      case AppPage.sellerMore:
        return _sellerShell(
          selected: SellerNavDestination.more,
          child: ApprovedSellerMorePage(
            onTrustedContacts: _trustedMeetup == null
                ? null
                : () => unawaited(_openTrustedMeetup()),
            onLegalPrivacy: _openLegalPrivacy,
            onViewPublicProfile: _realAccountMode ? () => _previewPublicProfile(true) : null,
            sellerName: sellerName,
            avatarMediaId: _profileAvatarMediaId,
            sellerEmail: widget.accountSession == null
                ? 'northside.tech@example.com'
                : (widget.accountSession?.email ?? ''),
            onProfile: () => go(AppPage.sellerProfile),
            onEditProfile: () => go(AppPage.editProfile),
            onSettings: () => go(AppPage.sellerSettings),
            onAccessibility: () => go(AppPage.accessibility),
            onSafety: () => go(AppPage.safetyGuide),
            onHelp: () => go(AppPage.helpSupport),
            onOfferHistory: () => go(AppPage.sellerOfferHistory),
            onCustomers: const bool.fromEnvironment('HOCALIST_CUSTOMER_TOOLS') && _discoveryBackend != null
                ? () => go(AppPage.sellerCustomers) : null,
            onBilling: () => go(AppPage.sellerBilling),
            onLogout: logout,
          ),
        );
      case AppPage.sellerCustomers:
        final customersBackend = _discoveryBackend;
        if (customersBackend == null) {
          return _sellerShell(
            selected: SellerNavDestination.more,
            child: SellerResponsivePage(
              builder: (context, metrics) => ListView(
                padding: EdgeInsets.all(metrics.pageHorizontalPadding(16)),
                children: [
                  SellerNestedHeader(title: 'Customers', subtitle: 'Keep your confirmed buyers close.', onBack: back),
                  SizedBox(height: metrics.spacing(18)),
                  const SellerStateNotice(icon: Icons.people_outline, title: 'Customers unavailable',
                    body: 'Your customer list could not be loaded.'),
                ],
              ),
            ),
          );
        }
        return _sellerShell(
          selected: SellerNavDestination.more,
          child: SellerCustomersPage(
            key: ValueKey(widget.accountSession?.userId),
            load: customersBackend.loadCustomers,
            onUpgrade: () {
              _billingUpgradeRequested = true;
              go(AppPage.sellerBilling);
            },
            save: customersBackend.saveCustomer,
            history: customersBackend.loadCustomerHistory,
            onBack: back,
          ),
        );
      case AppPage.sellerRequestDetail:
        return SellerRequestDetailPage(
          accent: accent,
          onOffer: () => go(AppPage.sendOffer),
        );
      case AppPage.sendOffer:
        return SendOfferPage(
          accent: accent,
          price: offerPrice,
          onPriceChanged: updateOfferPrice,
          onSubmit: () => commit(
            next: AppPage.offerSuccess,
            message: 'Offer saved on this device.',
            update: () => sellerOfferSent = true,
          ),
        );
      case AppPage.offerSuccess:
        return ResultPage(
          accent: accent,
          icon: Icons.outgoing_mail,
          title: 'Offer sent',
          body:
              'The buyer can now compare your offer and choose whether to open chat.',
          primaryLabel: 'View offer',
          onPrimary: () => go(AppPage.sellerOfferHistory),
          secondaryLabel: 'Offer history',
          onSecondary: () => resetTo(AppPage.sellerOfferHistory),
        );
      case AppPage.sellerOfferDetail:
      case AppPage.sellerOfferHistory:
        return AnimatedBuilder(
          animation: _marketplace,
          builder: (context, _) => ApprovedSellerOfferHistoryPage(
            onBack: back,
            sellerOfferSent: sellerOfferSent,
            offerSelected: offerSelected,
            onOpen: () => go(AppPage.sellerConversation),
            latestOffer: _marketplace.latestOffer,
            realOffers: _marketplace.isSellerOffersBacked
                ? _marketplace.sellerOffers
                      .map(_sellerOfferView)
                      .toList(growable: false)
                : null,
            offersLoading: _marketplace.sellerOffersLoading,
            offersError: _marketplace.sellerOffersError,
            onRefreshOffers: () =>
                unawaited(_marketplace.refreshSellerOffers()),
            onOpenOffer: (view) {
              final offer = _marketplace.sellerOffers.where((row) => row.id == view.offerId).firstOrNull;
              if (offer == null) {
                showMessage('This offer is no longer available.');
                return;
              }
              unawaited(_openSellerOffer(offer));
            },
          ),
        );
      case AppPage.sellerOriginalRequest:
        return ApprovedSellerOriginalRequestPage(
          onBack: back,
          onReturnToChat: () => resetTo(AppPage.sellerConversation),
          realMode: _marketplace.isChatBacked,
          request: _conversationRequest,
          loading: _conversationRequestLoading,
          error: _conversationRequestError,
          onRetry: _openConversationRequest,
        );
      case AppPage.sellerConversation:
        _scheduleConversationDealsLoad();
        return _sellerShell(
          selected: SellerNavDestination.chats,
          showHeader: false,
          child: RoleAssetVariant(
            sourceRoot: 'assets/approved_offers_chat',
            variantRoot: 'assets/approved_seller/chat',
            child: AnimatedBuilder(
              animation: _marketplace,
              builder: (context, _) => ApprovedConversationBody(
                realContactName: _activeConversationName,
                entryOfferId: _sellerChatEntryOfferId,
                key: _marketplace.isChatBacked
                    ? ValueKey(
                        'seller-chat-${_marketplace.activeConversationId}',
                      )
                    : const Key('sellerConversationCurrent'),
                enquiries: _marketplace.chatEnquiries,
            selectedEnquiryId: _marketplace.activeChatEnquiryId,
            onSelectEnquiry: (id) => unawaited(_selectConversationEnquiry(id)),
            realDeals: _withDealUnreadCounts(_conversationDeals),
                selectedDealId:
                    _marketplace.activeChatEnquiryId ??
                    _selectedConversationDeal?.offerId ??
                    _selectedConversationDeal?.id,
                onSelectRealDeal: _selectConversationDeal,
                meetupProposals: _chatMeetupProposals,
                onRespondToMeetup: _respondToChatMeetup,
                priceProposals: _chatPriceProposals,
                onRespondToPrice: _respondToChatPrice,
                onProposePrice: _openChatPriceEditor,
                onSuggestMeetup: _suggestChatMeetup,
                onTakePhoto: _marketplace.chatAttachmentsSupported
                    ? () => unawaited(_pickAndSendChatAttachment(source: ImageSource.camera))
                    : null,
                previousDeals: _withDealUnreadCounts(_previousConversationDeals),
                realDealsLoading: _conversationDealsLoading,
                realDealsError: _conversationDealsError,
                realDealsTruncated: _conversationDealsTruncated,
                onRefreshRealDeals: _marketplace.isMeetingsBacked
                    ? () => unawaited(_loadConversationDeals(force: true))
                    : null,
                onOpenRealDeal: _marketplace.isMeetingsBacked
                    ? (meetingId) => unawaited(_openConversationDeal(meetingId))
                    : null,
                onBack: back,
                onPrimary: _marketplace.isMeetingsBacked
                    ? _openNextConversationAction
                    : () => showMessage(
                        'Review and update this deal from the active-deal sheet.',
                      ),
                onCall: _openCall,
                onMore: () => go(AppPage.reportIssue),
                onReportAndBlock: _reportAndBlockAction,
                onRequestChange: () => showMessage('Request change opened.'),
                onChangeLocation: _openConversationMeeting,
                onAttach: _marketplace.chatAttachmentsSupported
                    ? () => unawaited(_pickAndSendChatAttachment())
                    : () => showMessage(
                        'Attachments are not connected yet. Text messages still send.',
                      ),
                attachmentsEnabled: _marketplace.chatAttachmentsSupported,
                pendingAttachmentMediaId:
                    _marketplace.pendingChatAttachment?.mediaIds.isNotEmpty ==
                        true
                    ? _marketplace.pendingChatAttachment!.mediaIds.first
                    : null,
                attachmentRetryBusy: _chatSending,
                onRetryAttachment: () => unawaited(_retryChatAttachment()),
                onDiscardAttachment: _discardChatAttachment,
                onSend: _sendChatMessage,
                onSubmitMessage: _marketplace.isChatBacked
                    ? _sendChatMessage
                    : null,
                initialDraft: _marketplace.unconfirmedChatText,
                onLearnMore: () => go(AppPage.safetyGuide),
                onViewProfile: _openChatCounterpartProfile,
                onViewOriginalRequest: _openConversationRequest,
                primaryLabel: _marketplace.isMeetingsBacked
                    ? (_nextConversationDeal?.actionLabel ?? 'View deal')
                    : 'Review deal details',
                viewerIsSeller: true,
                meetingConfirmed: _conversationMeetingConfirmed,
                offerRevisionPending: offerRevisionPending,
                onOfferRevised: () => commit(
                  next: AppPage.sellerConversation,
                  message: 'Updated offer sent. The buyer has been notified.',
                  update: () => offerRevisionPending = true,
                ),
                requestChangePending: requestChangePending,
                onContinueWithRequest: () =>
                    setState(() => requestChangePending = false),
                onWithdrawFromRequest: () => commit(
                  next: AppPage.sellerChat,
                  message:
                      'Seller withdrew. Targeting credit restoration is pending database connection.',
                  update: () => requestChangePending = false,
                ),
                offer: _marketplace.latestOffer,
                sentEntries: _conversationEntriesFor(viewerIsSeller: true),
                onEntrySent: (entry) =>
                    _storeConversationEntry(entry, senderIsSeller: true),
                realEntries: _realConversationEntries(),
                messagesLoading: _marketplace.chatMessagesLoading,
                messagesError: _marketplace.chatMessagesError,
                onRefreshMessages: _refreshChatMessagesIfNeeded,
                onLoadOlder: _marketplace.chatHasOlder
                    ? _marketplace.loadOlderChatMessages
                    : null,
                olderLoading: _marketplace.chatOlderLoading,
                olderError: _marketplace.chatOlderError,
                sending: _chatSending,
                sendError: _chatSendError,
                onManagePayment: _marketplace.chatPaymentRequired
                    ? () => go(AppPage.sellerBilling)
                    : null,
                muted: _marketplace.isChatBacked
                    ? _marketplace.chatMuted
                    : null,
                onMuteChanged: _marketplace.isChatBacked
                    ? _toggleChatMute
                    : null,
                blockState: _activeBlockState,
                blockWritePending: _blockWritePending,
                onBlockChanged: _marketplace.isChatBacked
                    ? _setConversationBlocked
                    : null,
                onSearchMessages: _marketplace.isChatBacked && _marketplace.activeChatOfferId==null
                    ? _searchChatMessages
                    : null,
              ),
            ),
          ),
        );
      case AppPage.sellerBilling:
        return ApprovedSellerBillingPage(
          focusUpgrade: _billingUpgradeRequested,
          realContent: widget.accountSession != null
              ? const CreditWalletPanel()
              : null,
          onBack: () { _billingUpgradeRequested = false; back(); },
          onPayment: () => go(AppPage.sellerPaymentMethod),
        );
      case AppPage.sellerPaymentMethod:
        return ApprovedSellerPaymentMethodPage(
          onBack: back,
          realMode: widget.accountSession != null,
          onDone: () => resetTo(AppPage.sellerBilling),
        );
      case AppPage.sellerNotifications:
        return ApprovedSellerNotificationsPage(
          onBack: back,
          onPreferences: () => go(AppPage.sellerNotificationPreferences),
          repository: _marketplace,
          onOpenNotification: _openNotification,
        );
      case AppPage.sellerNotificationPreferences:
        return ApprovedSellerNotificationPreferencesPage(
          onBack: back,
          repository: _marketplace,
        );
      case AppPage.sellerProfile:
        if (_realAccountMode && !_sellerCategoriesRequested) {
          unawaited(_reloadSellerCategories());
        }
        if (_realAccountMode) return _profileOverview(true);
        final sellerCategories = _sellerCategorySelection;
        return ApprovedSellerProfilePage(
          sellerName: sellerName,
          onBack: back,
          onEditProfile: () => go(AppPage.editProfile),
          showPrototypeTrustDetails: !_realAccountMode,
          serviceAreaLabel: widget.accountSession?.profile?.areaLabel,
          categoryLabels: sellerCategories?.selected
              .map((option) => option.label)
              .toList(growable: false),
          retiredCategoryCount: sellerCategories?.retiredSelected.length ?? 0,
        );
    }
  }

  Widget bottomNav() {
    final items = role == UserRole.buyer
        ? _buyerBottomNavItems
        : _sellerBottomNavItems;
    final selected = role == UserRole.buyer
        ? _buyerSelectedNavIndex(page, items)
        : items.indexWhere((item) => item.page == page);

    if (role == UserRole.buyer) {
      final selectedIndex = selected < 0 ? 0 : selected;
      return BuyerBottomNavigation(
        navigationKey: const ValueKey('global-buyer-bottom-navigation'),
        contentKey: const ValueKey('global-buyer-bottom-navigation-content'),
        selected: page == AppPage.communityFeed
            ? ApprovedBuyerNavSelection.feed
            : ApprovedBuyerNavSelection.values[selectedIndex],
        callbacks: _approvedBuyerNavigation,
        accentColor: BuyerUiTokens.action,
      );
    }

    return SellerBottomNavigation(
      navigationKey: const ValueKey('global-seller-bottom-navigation'),
      selected: _sellerSelectedNavigation(page),
      callbacks: _sellerNavigation,
    );
  }

  Widget _sellerShell({
    required SellerNavDestination selected,
    required Widget child,
    bool showHeader = true,
  }) {
    return SellerAppShell(
      selected: selected,
      navigation: _sellerNavigation,
      onNotifications: () => go(AppPage.sellerNotifications),
      showHeader: showHeader,
      child: PullRefreshAction(
        onRefresh: switch (page) {
          AppPage.sellerStore when _marketplace.isStoreBacked => () => _marketplace.refreshStore(),
          AppPage.marketplace => () => _marketplace.refreshSellerLeads(),
          AppPage.sellerChat when _marketplace.isChatBacked => () => _marketplace.refreshChatInbox(),
          _ => null,
        },
        child: child,
      ),
    );
  }

  SellerNavDestination? _sellerSelectedNavigation(AppPage target) {
    if (target == AppPage.communityFeed) return SellerNavDestination.feed;
    if (target == AppPage.sellerDashboard) {
      return SellerNavDestination.home;
    }
    if ({AppPage.sellerStore}.contains(target)) {
      return SellerNavDestination.store;
    }
    if ({
      AppPage.marketplace,
      AppPage.sellerRequestDetail,
      AppPage.sellerOfferHistory,
      AppPage.sellerOfferDetail,
      AppPage.sendOffer,
    }.contains(target)) {
      return SellerNavDestination.home;
    }
    if (target == AppPage.sellerMeets) {
      return SellerNavDestination.meets;
    }
    if ({
      AppPage.sellerChat,
      AppPage.sellerConversation,
      AppPage.finalizeDeal,
      AppPage.meetingDetails,
      AppPage.sellerOriginalRequest,
      AppPage.buyerPublicProfile,
    }.contains(target)) {
      return SellerNavDestination.chats;
    }
    if ({
      AppPage.sellerMore,
      AppPage.sellerCustomers,
      AppPage.sellerProfileSetup,
      AppPage.sellerVerification,
      AppPage.sellerProfile,
      AppPage.sellerSettings,
      AppPage.sellerBilling,
      AppPage.sellerPaymentMethod,
      AppPage.sellerNotifications,
      AppPage.sellerNotificationPreferences,
      AppPage.accessibility,
      AppPage.editProfile,
      AppPage.safetyGuide,
      AppPage.reportIssue,
      AppPage.helpSupport,
      AppPage.supportReviewStatus,
    }.contains(target)) {
      return SellerNavDestination.more;
    }
    return null;
  }

  int _buyerSelectedNavIndex(AppPage page, List<_NavItem> items) {
    if ({
      AppPage.createRequest,
      AppPage.recentActivity,
      AppPage.buyerRewardsDetail,
      AppPage.meetingDetails,
    }.contains(page)) {
      return 0;
    }
    if (page == AppPage.hocatrendsSellers) {
      return items.indexWhere((item) => item.page == AppPage.hocatrends);
    }
    if ({
      AppPage.buyerOfferDetail,
      AppPage.sellerPublicProfile,
      AppPage.buyerChat,
      AppPage.finalizeDeal,
      AppPage.buyerConfirmation,
      AppPage.dealRecovery,
    }.contains(page)) {
      return items.indexWhere((item) => item.page == AppPage.buyerChats);
    }
    if ({
      AppPage.buyerSupport,
      AppPage.buyerSettings,
      AppPage.accessibility,
      AppPage.editProfile,
      AppPage.buyerWallet,
      AppPage.withdrawal,
      AppPage.supportReviewStatus,
      AppPage.notifications,
      AppPage.buyerNotificationPreferences,
      AppPage.savedItems,
      AppPage.safetyGuide,
      AppPage.reportIssue,
      AppPage.helpSupport,
    }.contains(page)) {
      return items.indexWhere((item) => item.page == AppPage.buyerSupport);
    }
    return items.indexWhere((item) => item.page == page);
  }
}

class _LocalSessionData {
  const _LocalSessionData({
    required this.role,
    required this.authenticated,
    required this.page,
    required this.buyerName,
    required this.sellerName,
    required this.requestTitle,
    required this.requestBudget,
    required this.offerPrice,
    required this.requestPosted,
    required this.sellerOfferSent,
    required this.offerSelected,
    required this.meetingConfirmed,
    required this.dealFailed,
    required this.requestReopened,
    required this.dealCompleted,
    required this.withdrawalRequested,
    required this.dealSupportReviewRequested,
    required this.reportSubmitted,
    required this.darkMode,
    required this.accessibilityPreferences,
    required this.marketplaceSnapshot,
  });

  final UserRole role;
  final bool authenticated;
  final AppPage page;
  final String buyerName;
  final String sellerName;
  final String requestTitle;
  final String requestBudget;
  final String offerPrice;
  final bool requestPosted;
  final bool sellerOfferSent;
  final bool offerSelected;
  final bool meetingConfirmed;
  final bool dealFailed;
  final bool requestReopened;
  final bool dealCompleted;
  final bool withdrawalRequested;
  final bool dealSupportReviewRequested;
  final bool reportSubmitted;
  final bool darkMode;
  final AccessibilityPreferences accessibilityPreferences;
  final String marketplaceSnapshot;
}

class _LocalSessionStore {
  const _LocalSessionStore();

  static const _hasSession = 'hocalist.hasSession';
  static const _authenticated = 'hocalist.authenticated';
  static const _role = 'hocalist.role';
  static const _page = 'hocalist.page';
  static const _buyerName = 'hocalist.buyerName';
  static const _sellerName = 'hocalist.sellerName';
  static const _requestTitle = 'hocalist.requestTitle';
  static const _requestBudget = 'hocalist.requestBudget';
  static const _offerPrice = 'hocalist.offerPrice';
  static const _requestPosted = 'hocalist.requestPosted';
  static const _sellerOfferSent = 'hocalist.sellerOfferSent';
  static const _offerSelected = 'hocalist.offerSelected';
  static const _meetingConfirmed = 'hocalist.meetingConfirmed';
  static const _dealFailed = 'hocalist.dealFailed';
  static const _requestReopened = 'hocalist.requestReopened';
  static const _dealCompleted = 'hocalist.dealCompleted';
  static const _withdrawalRequested = 'hocalist.withdrawalRequested';
  static const _dealSupportReviewRequested =
      'hocalist.dealSupportReviewRequested';
  static const _reportSubmitted = 'hocalist.reportSubmitted';
  static const _darkMode = 'hocalist.darkMode';
  static const _textSize = 'hocalist.textSize';
  static const _accessibilityVersion = 'hocalist.accessibility.version';
  static const _accessibilityTextSize = 'hocalist.accessibility.textSize';
  static const _accessibilityFontStyle = 'hocalist.accessibility.fontStyle';
  static const _accessibilityButtonStyle = 'hocalist.accessibility.buttonStyle';
  static const _marketplaceSnapshot = 'hocalist.marketplace.snapshot.v1';

  AccessibilityPreferences _readAccessibility(SharedPreferences prefs) => AccessibilityPreferences(
    textSize: _parseTextSize(prefs.getString(_accessibilityTextSize) ?? prefs.getString(_textSize)),
    fontStyle: _parseFontStyle(prefs.getString(_accessibilityFontStyle)),
    buttonStyle: _parseButtonStyle(prefs.getString(_accessibilityButtonStyle)),
  );

  Future<AccessibilityPreferences> loadAccessibility() async =>
      _readAccessibility(await SharedPreferences.getInstance());

  Future<void> saveAccessibility(AccessibilityPreferences value) async =>
      _writeAccessibility(await SharedPreferences.getInstance(), value);

  Future<void> _writeAccessibility(SharedPreferences prefs, AccessibilityPreferences value) async {
    await prefs.setInt(_accessibilityVersion, 1);
    await prefs.setString(_accessibilityTextSize, value.textSize.name);
    await prefs.setString(_accessibilityFontStyle, value.fontStyle.name);
    await prefs.setString(_accessibilityButtonStyle, value.buttonStyle.name);
    await prefs.setString(_textSize, value.textSize.name);
  }

  Future<_LocalSessionData?> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_hasSession) ?? false)) return null;
    final restoredPage = _parsePage(prefs.getString(_page));
    return _LocalSessionData(
      role: _parseRole(prefs.getString(_role)),
      authenticated:
          prefs.getBool(_authenticated) ??
          _legacyPageWasAuthenticated(restoredPage),
      page: restoredPage,
      buyerName: prefs.getString(_buyerName) ?? 'Maya Chen',
      sellerName: prefs.getString(_sellerName) ?? 'Northside Tech',
      requestTitle:
          prefs.getString(_requestTitle) ?? 'iPad Air, 5th gen or newer',
      requestBudget: prefs.getString(_requestBudget) ?? '\$350 - \$480',
      offerPrice: prefs.getString(_offerPrice) ?? '\$420',
      requestPosted: prefs.getBool(_requestPosted) ?? false,
      sellerOfferSent: prefs.getBool(_sellerOfferSent) ?? false,
      offerSelected: prefs.getBool(_offerSelected) ?? false,
      meetingConfirmed: prefs.getBool(_meetingConfirmed) ?? false,
      dealFailed: prefs.getBool(_dealFailed) ?? false,
      requestReopened: prefs.getBool(_requestReopened) ?? false,
      dealCompleted: prefs.getBool(_dealCompleted) ?? false,
      withdrawalRequested: prefs.getBool(_withdrawalRequested) ?? false,
      dealSupportReviewRequested:
          prefs.getBool(_dealSupportReviewRequested) ?? false,
      reportSubmitted: prefs.getBool(_reportSubmitted) ?? false,
      darkMode: prefs.getBool(_darkMode) ?? false,
      accessibilityPreferences: _readAccessibility(prefs),
      marketplaceSnapshot: prefs.getString(_marketplaceSnapshot) ?? '',
    );
  }

  Future<void> save(_LocalSessionData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hasSession, true);
    await prefs.setBool(_authenticated, data.authenticated);
    await prefs.setString(_role, data.role.name);
    await prefs.setString(_page, data.page.name);
    await prefs.setString(_buyerName, data.buyerName);
    await prefs.setString(_sellerName, data.sellerName);
    await prefs.setString(_requestTitle, data.requestTitle);
    await prefs.setString(_requestBudget, data.requestBudget);
    await prefs.setString(_offerPrice, data.offerPrice);
    await prefs.setBool(_requestPosted, data.requestPosted);
    await prefs.setBool(_sellerOfferSent, data.sellerOfferSent);
    await prefs.setBool(_offerSelected, data.offerSelected);
    await prefs.setBool(_meetingConfirmed, data.meetingConfirmed);
    await prefs.setBool(_dealFailed, data.dealFailed);
    await prefs.setBool(_requestReopened, data.requestReopened);
    await prefs.setBool(_dealCompleted, data.dealCompleted);
    await prefs.setBool(_withdrawalRequested, data.withdrawalRequested);
    await prefs.setBool(
      _dealSupportReviewRequested,
      data.dealSupportReviewRequested,
    );
    await prefs.setBool(_reportSubmitted, data.reportSubmitted);
    await prefs.setBool(_darkMode, data.darkMode);
    await _writeAccessibility(prefs, data.accessibilityPreferences);
    await prefs.setString(_marketplaceSnapshot, data.marketplaceSnapshot);
  }

  UserRole _parseRole(String? value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.buyer,
    );
  }

  AppPage _parsePage(String? value) {
    return AppPage.values.firstWhere(
      (page) => page.name == value,
      orElse: () => AppPage.welcome,
    );
  }

  bool _legacyPageWasAuthenticated(AppPage page) {
    return !{
      AppPage.welcome,
      AppPage.chooseRole,
      AppPage.buyerSignup,
      AppPage.buyerBenefits,
      AppPage.sellerSignup,
      AppPage.sellerTutorial,
      AppPage.hocatrends,
    }.contains(page);
  }

  AppTextSize _parseTextSize(String? value) {
    return AppTextSize.values.firstWhere(
      (size) => size.name == value,
      orElse: () => AppTextSize.medium,
    );
  }

  AccessibilityFontStyle _parseFontStyle(String? value) {
    return AccessibilityFontStyle.values.firstWhere(
      (style) => style.name == value,
      orElse: () => AccessibilityFontStyle.standard,
    );
  }

  AccessibilityButtonStyle _parseButtonStyle(String? value) {
    return AccessibilityButtonStyle.values.firstWhere(
      (style) => style.name == value,
      orElse: () => AccessibilityButtonStyle.rounded,
    );
  }
}

class _NavItem {
  const _NavItem(
    this.label,
    this.icon,
    this.page, {
    this.selectedIcon,
    this.asset,
  });
  final String label;
  final IconData icon;
  final AppPage page;
  final IconData? selectedIcon;
  final String? asset;
}

class AppFrame extends StatelessWidget {
  const AppFrame({
    required this.child,
    this.compactBottom = false,
    this.buyerTopLevel = false,
    this.header,
    this.scrollKey,
    this.childOwnsScroll = false,
    this.onRefresh,
    super.key,
  });

  final Widget child;
  final bool compactBottom;
  final bool buyerTopLevel;
  final Widget? header;
  final Key? scrollKey;
  final bool childOwnsScroll;
  final Future<void> Function()? onRefresh;

  Widget _withRefresh(Widget child) => onRefresh == null ? child : PullRefreshAction(onRefresh: onRefresh!, child: child);

  @override
  Widget build(BuildContext context) {
    if (childOwnsScroll) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) ...[header!, const SizedBox(height: 18)],
            Expanded(child: child),
          ],
        ),
      );
    }
    if (buyerTopLevel) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final metrics = ApprovedReplicaMetrics.resolve(
            availableWidth: constraints.maxWidth,
            textScaler: MediaQuery.textScalerOf(context),
          );
          final horizontal = metrics.pageHorizontalPadding(18);
          return ApprovedReplicaScope(
            metrics: metrics,
            child: _withRefresh(ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              key: scrollKey ?? const ValueKey('buyer-top-level-page-scroll'),
              padding: EdgeInsets.fromLTRB(
                horizontal,
                metrics.spacing(8),
                horizontal,
                metrics.spacing(24),
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: metrics.innerContentMaxWidth(
                        referenceHorizontalInset: 18,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (header != null) ...[
                          header!,
                          SizedBox(height: metrics.spacing(6)),
                        ],
                        child,
                      ],
                    ),
                  ),
                ),
              ],
            )),
          );
        },
      );
    }

    return _withRefresh(ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      key: scrollKey,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 56),
      children: [
        if (header != null) ...[header!, const SizedBox(height: 18)],
        child,
      ],
    ));
  }
}

class WelcomePageFrame extends StatelessWidget {
  const WelcomePageFrame({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 86),
      children: [child],
    );
  }
}

class AuthPageFrame extends StatelessWidget {
  const AuthPageFrame({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
      children: [child],
    );
  }
}
