/// Real-provider bootstrap and account gate.
///
/// Initializes [HocalistProviderConnections] exactly once from an explicit
/// public client configuration, then renders the account gate for the
/// controller phase. Initialization or backend failures are visible states;
/// there is no silent fallback to simulated authentication.
library;

import 'dart:async';

import 'package:app_links/app_links.dart';

import 'package:hocalist/components/hocalist_loading_indicator.dart';

import 'package:hocalist/theme/adaptive_palette.dart';

import 'package:flutter/material.dart';
import 'analytics_consent_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../meetings/meetup_safety.dart';

import '../../data/phase2/providers/provider_connections.dart';
import '../../data/phase2/providers/provider_runtime.dart';
import '../../data/phase2/trust/trust_backend.dart';
import '../../domain/phase2/profiles.dart';
import '../../components/account_role_components.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../../theme/seller_ui_foundation.dart' show SellerUiColors, sellerText;
import '../approved/approved_replica_metrics.dart';
import '../approved/onboarding_home_pages.dart';
import '../seller/approved_seller_tutorial_page.dart';
import '../support/support_email.dart';
import 'account_auth_gateway.dart';
import 'account_recovery_pages.dart';
import 'deletion_review_sheet.dart' show deletionEmailToken;
import 'push_service_scope.dart';
import 'restricted_account_panel.dart';
import 'hocalist_account_controller.dart';
import 'legal_privacy.dart';

typedef HocalistConnectionsInitializer =
    Future<HocalistAccountServices> Function(String publishableKey);
typedef HocalistActiveBuilder =
    Widget Function(BuildContext context, HocalistAccountController controller);
typedef HocalistGateShellBuilder = Widget Function(Widget child);

class HocalistRealProviderBootstrap extends StatefulWidget {
  const HocalistRealProviderBootstrap({
    required this.publishableKey,
    required this.activeBuilder,
    this.initialize,
    this.shellBuilder,
    this.loadingShellBuilder,
    this.trustBackend,
    this.trustBackendFactory,
    super.key,
  });

  final String publishableKey;
  final HocalistActiveBuilder activeBuilder;

  /// Test seam for initialization failure paths. Production uses
  /// [HocalistProviderConnections.initialize].
  final HocalistConnectionsInitializer? initialize;

  /// Wraps every pre-access state in the application shell (theme,
  /// accessibility scaling, messenger, directionality). The active subtree
  /// brings its own shell, so MaterialApps are never nested.
  final HocalistGateShellBuilder? shellBuilder;
  final HocalistGateShellBuilder? loadingShellBuilder;

  /// Manual review status/appeal capability for restricted accounts. Null keeps
  /// the honest refresh/logout-only state.
  final TrustBackend? trustBackend;

  /// Resolve only after provider initialization has made its client available.
  final TrustBackend? Function()? trustBackendFactory;

  @override
  State<HocalistRealProviderBootstrap> createState() =>
      _HocalistRealProviderBootstrapState();
}

class _HocalistRealProviderBootstrapState
    extends State<HocalistRealProviderBootstrap> {
  late Future<HocalistAccountServices> _future;
  HocalistAccountController? _controller;
  bool _started = false;
  HocalistRole _restoredRole = HocalistRole.buyer;

  @override
  void initState() {
    super.initState();
    _future = _initialize();
  }

  Future<HocalistAccountServices> _initialize() async {
    final preferences = await SharedPreferences.getInstance();
    _restoredRole =
        preferences.getString('hocalist.auth.selected_role') == 'seller'
        ? HocalistRole.seller
        : HocalistRole.buyer;
    final initializer = widget.initialize;
    if (initializer != null) {
      return initializer(widget.publishableKey);
    }
    return HocalistProviderConnections.initialize(
      publicKey: widget.publishableKey,
    );
  }

  void _retry() {
    setState(() {
      _controller?.dispose();
      _controller = null;
      _started = false;
      _future = _initialize();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Widget _wrap(Widget child) => widget.shellBuilder?.call(child) ?? child;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<HocalistAccountServices>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          if (const bool.fromEnvironment('HOCALIST_USB_QA')) {
            debugPrint('USB QA init: ');
            debugPrintStack(stackTrace: snapshot.stackTrace);
          }
          return _wrap(
            _AccountGatePage(
              key: const ValueKey('real-account-init-failure'),
              title: 'Account connection unavailable',
              body: _initializationMessage(snapshot.error),
              primaryLabel: 'Try again',
              onPrimary: _retry,
            ),
          );
        }
        final services = snapshot.data;
        if (services == null) {
          const loading = _AccountGateLoadingPage();
          return widget.loadingShellBuilder?.call(loading) ?? _wrap(loading);
        }
        final controller = _controller ??= HocalistAccountController(
          auth: services.accountAuth,
          accounts: services.accounts,
          disablePush: services.disablePush,
          lookupProfileErasure:
              const bool.fromEnvironment('HOCALIST_VERIFIED_DELETION') &&
                  services is HocalistProviderConnections
              ? (userId) async {
                  final client = services.client;
                  if (client.auth.currentUser?.id != userId) return false;
                  final result = await client.schema('hocalist').rpc<bool>(
                    'account_marketplace_profile_erased',
                  );
                  return client.auth.currentUser?.id == userId && result;
                }
              : null,
          initialRole: _restoredRole,
        );
        if (!_started) {
          _started = true;
          controller.start();
        }
        return PushServiceScope(
          service: services is HocalistProviderConnections
              ? services.push
              : null,
          child: HocalistRealAccountGate(
            controller: controller,
            activeBuilder: widget.activeBuilder,
            shellBuilder: widget.shellBuilder,
            loadingShellBuilder: widget.loadingShellBuilder,
            trustBackend:
                widget.trustBackend ?? widget.trustBackendFactory?.call(),
          ),
        );
      },
    );
  }

  static String _initializationMessage(Object? error) {
    if (error is ProviderOperationException) {
      return switch (error.code) {
        'mobile_only' =>
          'Hocalist accounts are available in the Android and iOS app.',
        'public_client_key_required' =>
          'Hocalist could not start on this device. Try again later.',
        _ =>
          'Hocalist could not connect to your account. '
              'Check your connection and try again.',
      };
    }
    return 'Hocalist could not connect to your account. '
        'Check your connection and try again.';
  }
}

/// Phase-driven account gate. Never renders app content for a membership that
/// is missing, pending, restricted or disabled.
class HocalistRealAccountGate extends StatelessWidget {
  const HocalistRealAccountGate({
    required this.controller,
    required this.activeBuilder,
    this.shellBuilder,
    this.loadingShellBuilder,
    this.trustBackend,
    super.key,
  });

  final HocalistAccountController controller;
  final HocalistActiveBuilder activeBuilder;
  final HocalistGateShellBuilder? shellBuilder;
  final HocalistGateShellBuilder? loadingShellBuilder;

  /// When provided, the restricted phase renders the manual-review status and
  /// appeal surface without mounting marketplace content.
  final TrustBackend? trustBackend;

  Widget _wrap(Widget child) => shellBuilder?.call(child) ?? child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        switch (controller.phase) {
          case AccountAccessPhase.booting:
            const loading = _AccountGateLoadingPage();
            return loadingShellBuilder?.call(loading) ?? _wrap(loading);
          case AccountAccessPhase.signedOut:
            return _wrap(_AccountAuthForm(controller: controller));
          case AccountAccessPhase.emailConfirmationPending:
            return _wrap(
              _AccountGatePage(
                key: const ValueKey('real-account-confirmation-pending'),
                seller: controller.selectedRole == HocalistRole.seller,
                title: 'Confirm your email',
                body:
                    'We sent a confirmation link to your email address. '
                    'Open it before logging in. Signup is not complete until '
                    'the address is confirmed.',
                primaryLabel: 'Back to log in',
                onPrimary: controller.leaveConfirmationPending,
              ),
            );
          case AccountAccessPhase.passwordRecovery:
            return _wrap(_AccountRecoveryPasswordGate(controller: controller));
          case AccountAccessPhase.recoveryEmailSent:
            return _wrap(
              AccountRecoveryEmailSentPage(
                email: controller.recoveryEmail,
                onBack: controller.leaveRecoveryEmailSent,
              ),
            );
          case AccountAccessPhase.recoveryLinkExpired:
            return _wrap(
              AccountRecoveryLinkExpiredPage(
                expired:
                    controller.recoveryLinkFailure?.kind ==
                    AccountRecoverySignalKind.expired,
                onBack: controller.leaveRecoveryLinkExpired,
              ),
            );
          case AccountAccessPhase.onboarding:
            return _wrap(_AccountOnboardingPage(controller: controller));
          case AccountAccessPhase.membershipPending:
            return _wrap(
              _AccountGatePage(
                key: const ValueKey('real-account-membership-pending'),
                seller: controller.selectedRole == HocalistRole.seller,
                title: '${_roleLabel(controller.selectedRole)} account pending',
                body:
                    'Your ${controller.selectedRole.name} account is waiting '
                    'for review. App access starts after it is active.',
                primaryLabel: 'Check account status',
                onPrimary: controller.refresh,
                secondaryLabel: controller.returnRole == null
                    ? 'Log out'
                    : 'Back to ${controller.returnRole!.name} mode',
                onSecondary: controller.returnRole == null
                    ? controller.logout
                    : () async => controller.returnToPreviousRole(),
              ),
            );
          case AccountAccessPhase.membershipRestricted:
            return _wrap(
              RestrictedAccountPanel(
                key: const ValueKey('real-account-membership-restricted'),
                controller: controller,
                backend: trustBackend,
              ),
            );
          case AccountAccessPhase.marketplaceProfileErased:
            return _wrap(
              _AccountGatePage(
                key: const ValueKey('real-account-deleted'),
                title: 'Account deleted',
                body: 'Your Hocalist marketplace profile was deleted. You can no longer access the marketplace with this account.',
                primaryLabel: 'Log out',
                onPrimary: controller.logout,
                secondaryLabel: 'Contact support',
                onSecondary: () => showSupportEmail(context),
              ),
            );
          case AccountAccessPhase.active:
            if (controller.needsIntroduction) {
              return _wrap(
                controller.selectedRole == HocalistRole.seller
                    ? ApprovedSellerTutorialPage(
                        name: controller.profile?.displayName ?? '',
                        onContinue: controller.finishIntroduction,
                        onClose: controller.finishIntroduction,
                      )
                    : ApprovedBuyerBenefitsPage(
                        name: controller.profile?.displayName ?? '',
                        onFinish: controller.finishIntroduction,
                        onClose: controller.finishIntroduction,
                      ),
              );
            }
            return activeBuilder(context, controller);
          case AccountAccessPhase.failed:
            return _wrap(
              _AccountGatePage(
                key: const ValueKey('real-account-failed'),
                seller: controller.selectedRole == HocalistRole.seller,
                title: 'Account unavailable',
                body:
                    controller.errorMessage ??
                    'Hocalist could not load your account. Try again.',
                primaryLabel: 'Try again',
                onPrimary: controller.refresh,
                secondaryLabel: 'Log out',
                onSecondary: controller.logout,
              ),
            );
        }
      },
    );
  }

  static String _roleLabel(HocalistRole role) =>
      role == HocalistRole.seller ? 'Seller' : 'Buyer';
}

class _AccountAuthForm extends StatefulWidget {
  const _AccountAuthForm({required this.controller});

  final HocalistAccountController controller;

  @override
  State<_AccountAuthForm> createState() => _AccountAuthFormState();
}

class _AccountAuthFormState extends State<_AccountAuthForm> {
  bool _showRecoveryRequest = false;
  final ApprovedAccountDraft _signupDraft = ApprovedAccountDraft();
  String? _recoveryError;
  StreamSubscription<Uri>? _deletionLinks;
  bool _deletionLogin = false;

  @override
  void initState() {
    super.initState();
    if (!const bool.fromEnvironment('HOCALIST_VERIFIED_DELETION')) return;
    final links = AppLinks();
    _deletionLinks = links.uriLinkStream.listen(_openDeletionLogin);
    unawaited(links.getLatestLink().then(_openDeletionLogin));
  }

  void _openDeletionLogin(Uri? link) {
    if (!mounted || _deletionLogin || deletionEmailToken(link) == null) return;
    setState(() => _deletionLogin = true);
  }

  @override
  void dispose() {
    unawaited(_deletionLinks?.cancel());
    super.dispose();
  }

  Future<void> _requestReset(String email) async {
    setState(() => _recoveryError = null);
    try {
      await widget.controller.requestPasswordReset(email: email);
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _recoveryError = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (_showRecoveryRequest) {
      return AccountRecoveryRequestPage(
        onSubmit: _requestReset,
        onBack: () {
          setState(() {
            _showRecoveryRequest = false;
            _recoveryError = null;
            widget.controller.returnToLogin = true;
          });
        },
        busy: controller.formBusy,
        error: _recoveryError,
      );
    }
    final role = controller.selectedRole == HocalistRole.seller
        ? ApprovedAccountRole.seller
        : ApprovedAccountRole.buyer;
    void unsupported(String message) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: ApprovedAccountCreationPage(
              key: ValueKey(
                _deletionLogin ? 'deletion-login-form' : 'real-account-form',
              ),
              onAccessibility: () =>
                  Navigator.of(context).pushNamed('/accessibility'),
              onLegalPrivacy: () => showLegalPrivacy(context),
              draft: _signupDraft,
              role: role,
              initialLoginMode: _deletionLogin || controller.returnToLogin,
              name: controller.suggestedDisplayName,
              onNameChanged: (name) => _signupDraft.name = name,
              onForgotPassword: () =>
                  setState(() => _showRecoveryRequest = true),
              onRoleChanged: (next) async {
                final selected = next == ApprovedAccountRole.seller
                    ? HocalistRole.seller
                    : HocalistRole.buyer;
                // This preference retains an explicit choice across a browser
                // callback. Membership authorization still comes from the server.
                final preferences = await SharedPreferences.getInstance();
                await preferences.setString(
                  'hocalist.auth.selected_role',
                  selected.name,
                );
                if (mounted) controller.selectRole(selected);
              },
              onSignup: () {},
              onLogin: () {},
              onUploadProfile: () =>
                  unsupported('Profile photo upload is not available yet.'),
              onRealSubmit: (submission) => submission.loginMode
                  ? controller.logInWithEmail(
                      email: submission.email,
                      password: submission.password,
                    )
                  : controller.signUpWithEmail(
                      name: submission.name,
                      email: submission.email,
                      password: submission.password,
                    ),
              onResendConfirmation: controller.resendSignupConfirmation,
              onRealGoogle: controller.signInWithGoogle,
              onRealEmailLink: hocalistLocalWebTest
                  ? (email, name) =>
                        controller.requestEmailLink(email: email, name: name)
                  : null,
              onPhoneRequestCode: (phone, {required signup}) =>
                  controller.requestPhoneCode(
                    phone: phone,
                    signup: signup,
                    name: _signupDraft.name,
                  ),
              onPhoneConfirmCode: (phone, code) => controller.confirmPhoneCode(
                phone: phone,
                code: code,
                name: _signupDraft.loginMode == true ? null : _signupDraft.name,
              ),
              onApple: null,
              onFacebook: null,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountRecoveryPasswordGate extends StatefulWidget {
  const _AccountRecoveryPasswordGate({required this.controller});

  final HocalistAccountController controller;

  @override
  State<_AccountRecoveryPasswordGate> createState() =>
      _AccountRecoveryPasswordGateState();
}

class _AccountRecoveryPasswordGateState
    extends State<_AccountRecoveryPasswordGate> {
  String? _error;
  String? _logoutError;

  Future<void> _submit(String password) async {
    setState(() => _error = null);
    try {
      await widget.controller.updateRecoveredPassword(password: password);
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _cancel() async {
    setState(() => _logoutError = null);
    try {
      await widget.controller.logout();
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _logoutError = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _logoutError = 'Could not sign out. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Stack(
      children: [
        AccountRecoveryPasswordPage(
          onSubmit: _submit,
          onCancel: _cancel,
          busy: controller.formBusy,
          error: _error ?? _logoutError,
        ),
      ],
    );
  }
}

class _AccountOnboardingPage extends StatefulWidget {
  const _AccountOnboardingPage({required this.controller});

  final HocalistAccountController controller;

  @override
  State<_AccountOnboardingPage> createState() => _AccountOnboardingPageState();
}

class _AccountOnboardingPageState extends State<_AccountOnboardingPage> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.controller.suggestedDisplayName,
  );
  String? _error;
  String? _logoutError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the name shown on your account.');
      return;
    }
    setState(() => _error = null);
    try {
      await widget.controller.onboardSelectedRole(displayName: name);
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _logout() async {
    setState(() => _logoutError = null);
    try {
      await widget.controller.logout();
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _logoutError = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _logoutError = 'Could not sign out. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final role = controller.selectedRole == HocalistRole.seller
        ? 'seller'
        : 'buyer';
    return Scaffold(
      backgroundColor: HocalistPalette.surface(context, Colors.white),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final reducedMotion = MediaQuery.disableAnimationsOf(context);
              return Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: reducedMotion ? 1 : 0, end: 1),
                  duration: Duration(milliseconds: reducedMotion ? 0 : 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - value)),
                      child: child,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: constraints.maxWidth.clamp(0, 420).toDouble(),
                      child: Column(
                        key: const ValueKey('real-account-onboarding-group'),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              decoration: const BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    Color(0xfff1edff),
                                    Color(0x00ffffff),
                                  ],
                                ),
                              ),
                              child: Image.asset(
                                'assets/brand/hocalist-wordmark.png',
                                cacheWidth: 528,
                                key: const ValueKey(
                                  'real-account-onboarding-logo',
                                ),
                                width: 150,
                                height: 72,
                                fit: BoxFit.contain,
                                semanticLabel: 'Hocalist, Reverse Marketplace',
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Finish your $role account',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: HocalistPalette.text(
                                context,
                                BuyerUiTokens.text,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Choose the name other people will see on Hocalist.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: HocalistPalette.text(
                                context,
                                BuyerUiTokens.muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            key: const ValueKey('real-account-onboarding-name'),
                            controller: _nameController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Display name',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: HocalistPalette.border(
                                    context,
                                    Color(0xffddd8f2),
                                  ),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: HocalistPalette.border(
                                    context,
                                    Color(0xff3210ff),
                                  ),
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                          if (meetupSafetyEnabled)
                            OutlinedButton.icon(
                              icon: const Icon(Icons.directions_car_outlined),
                              label: const Text('Add vehicle details'),
                              onPressed: () => showMeetupVehicleEditor(
                                context,
                                MeetupSafety(Supabase.instance.client),
                              ),
                            ),
                          const AnalyticsConsentSetting(),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _error!,
                              key: const ValueKey(
                                'real-account-onboarding-error',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: HocalistPalette.text(
                                  context,
                                  Color(0xffb3261e),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          BuyerPrimaryButton(
                            key: const ValueKey(
                              'real-account-onboarding-submit',
                            ),
                            colors: const [
                              Color(0xff3210ff),
                              Color(0xff3210ff),
                            ],
                            minimumHeight: 48,
                            leading: controller.formBusy
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: HocalistLoadingIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : null,
                            label: controller.formBusy
                                ? 'Creating account...'
                                : 'Create $role account',
                            onPressed: controller.formBusy ? null : _submit,
                          ),
                          const SizedBox(height: 8),
                          AccountSecondaryButton(
                            seller:
                                controller.selectedRole == HocalistRole.seller,
                            key: const ValueKey(
                              'real-account-onboarding-logout',
                            ),
                            onPressed: controller.busy
                                ? null
                                : controller.returnRole == null
                                ? _logout
                                : controller.returnToPreviousRole,
                            label: controller.returnRole == null
                                ? 'Log out'
                                : 'Back to ${controller.returnRole!.name} mode',
                          ),
                          if (_logoutError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _logoutError!,
                              key: const ValueKey('real-account-gate-error'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: HocalistPalette.text(
                                  context,
                                  Color(0xffb3261e),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AccountGateLoadingPage extends StatelessWidget {
  const _AccountGateLoadingPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      key: ValueKey('real-account-loading'),
      body: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: HocalistLoadingIndicator(strokeWidth: 3),
        ),
      ),
    );
  }
}

class _AccountGatePage extends StatefulWidget {
  const _AccountGatePage({
    this.seller = false,
    required this.title,
    required this.body,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    super.key,
  });

  final bool seller;
  final String title;
  final String body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;

  /// Async secondary action (logout). Failures are shown inline on this page
  /// so no ScaffoldMessenger from outside the app shell is required.
  final Future<void> Function()? onSecondary;

  @override
  State<_AccountGatePage> createState() => _AccountGatePageState();
}

class _AccountGatePageState extends State<_AccountGatePage> {
  String? _actionError;

  Future<void> _runSecondary() async {
    final action = widget.onSecondary;
    if (action == null) return;
    setState(() => _actionError = null);
    try {
      await action();
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _actionError = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _actionError = 'Could not sign out. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = ApprovedReplicaMetrics.resolve(
      brightness: Theme.of(context).brightness,
      availableWidth: MediaQuery.sizeOf(
        context,
      ).width.clamp(0.0, 420.0).toDouble(),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final titleStyle = widget.seller
        ? sellerText(metrics, 16, weight: FontWeight.w800)
        : BuyerTypography.style(context, metrics, BuyerTextRole.pageTitle);
    final bodyStyle = widget.seller
        ? sellerText(metrics, 12, color: SellerUiColors.body, height: 1.45)
        : BuyerTypography.style(context, metrics, BuyerTextRole.primaryBody);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
              children: [
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: titleStyle,
                ),
                const SizedBox(height: 10),
                Text(
                  widget.body,
                  textAlign: TextAlign.center,
                  style: bodyStyle,
                ),
                if (widget.primaryLabel != null &&
                    widget.onPrimary != null) ...[
                  const SizedBox(height: 22),
                  AccountActionButton(
                    seller: widget.seller,
                    label: widget.primaryLabel!,
                    onPressed: widget.onPrimary,
                  ),
                ],
                if (widget.secondaryLabel != null &&
                    widget.onSecondary != null) ...[
                  const SizedBox(height: 10),
                  AccountSecondaryButton(
                    seller: widget.seller,
                    onPressed: _runSecondary,
                    label: widget.secondaryLabel!,
                  ),
                ],
                if (_actionError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _actionError!,
                    key: const ValueKey('real-account-gate-error'),
                    textAlign: TextAlign.center,
                    style: bodyStyle.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
