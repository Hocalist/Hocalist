import '../../theme/marketplace_ui_foundation.dart';
import '../media/listing_image_placeholder.dart';
import 'buyer_deal_card.dart';
import '../../domain/phase2/schedule.dart';
import 'offers_chat_pages.dart' show BuyerOfferView;
import '../meetings/sale_confirmation_panel.dart' show PurchasePinCard;
import '../meetings/buyer_meetup_manage.dart' show BuyerMeetupManagePanel;
import '../meetings/meetup_safety.dart' show MeetupCounterpartVehicle;
import '../../data/phase2/meetings/meeting_adapter.dart' show BuyerMeetupChange;
import '../../components/pull_refresh.dart';
import '../../components/hocalist_section_tabs.dart';
import 'package:hocalist/components/hocalist_loading_indicator.dart';
import 'package:hocalist/theme/adaptive_palette.dart';
import 'dart:async';
import '../../theme/original_gift_artwork.dart';
import '../../components/notification_indicator.dart';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import '../commercial/money_help.dart';
import '../../components/hocalist_motion.dart';

import '../../data/local_marketplace_repository.dart';
import '../../data/phase2/commercial/withdrawal_backend.dart';
import '../../data/phase2/meetings/meeting_codecs.dart';
import '../../data/phase2/maps/meeting_directions.dart';
import '../../data/phase2/reviews/review_backend.dart';
import '../../data/phase2/media/image_gateway.dart';
import '../media/private_image_picker.dart';
import '../media/private_remote_image.dart';
import '../../theme/control_foundation.dart';
import '../../domain/phase2/commercial/commercial.dart';
import '../../domain/phase2/money.dart';
import '../../domain/phase2/notifications.dart';
import '../../domain/phase2/requests.dart';
import '../../domain/phase2/offers.dart';
import '../../domain/phase2/reviews.dart';
import '../../theme/accessibility_visuals.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../account/hocalist_account_controller.dart';
import 'approved_replica_metrics.dart';
import 'buyer_bottom_navigation.dart';

const _approvedAssetRoot = 'assets/approved_onboarding_home';
const _navy = BuyerUiTokens.text;
const _blue = BuyerUiTokens.action;
const _muted = BuyerUiTokens.muted;
const _green = Color(0xff078b2d);
const _line = BuyerUiTokens.border;
const _lavender = BuyerUiTokens.softSurface;

enum ApprovedAccountRole { buyer, seller }

/// One submitted account form with the values the user actually typed.
class ApprovedAccountSubmission {
  const ApprovedAccountSubmission({
    required this.role,
    required this.loginMode,
    required this.name,
    required this.email,
    required this.password,
    required this.phone,
  });

  final ApprovedAccountRole role;
  final bool loginMode;
  final String name;
  final String email;
  final String password;
  final String phone;
}

typedef ApprovedAccountSubmit =
    Future<void> Function(ApprovedAccountSubmission submission);
typedef ApprovedPhoneRequest =
    Future<void> Function(String phone, {required bool signup});
typedef ApprovedPhoneConfirm = Future<void> Function(String phone, String code);

/// Ephemeral signup intent shared across role changes; never persisted to disk.
class ApprovedAccountDraft {
  String name = '', email = '', phone = '', password = '', confirmation = '';
  bool? loginMode;
  void clear() {
    name = email = phone = password = confirmation = '';
    loginMode = null;
  }
}

class ApprovedAccountCreationPage extends StatefulWidget {
  const ApprovedAccountCreationPage({
    required this.role,
    required this.name,
    required this.onNameChanged,
    required this.onRoleChanged,
    this.onClose,
    required this.onSignup,
    required this.onLogin,
    this.onGoogle,
    this.onApple,
    this.onFacebook,
    this.onUploadProfile,
    this.onRealSubmit,
    this.onRealGoogle,
    this.onRealEmailLink,
    this.onResendConfirmation,
    this.onPhoneRequestCode,
    this.onPhoneConfirmCode,
    this.initialLoginMode = false,
    this.phoneSheet = false,
    this.draft,
    this.onForgotPassword,
    this.onAccessibility,
    super.key,
  });

  final ApprovedAccountRole role;
  final String name;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<ApprovedAccountRole> onRoleChanged;

  /// Hidden when null; the real account gate has no previous screen to close.
  final VoidCallback? onClose;

  /// Prototype callbacks, used only when no real submit handler is supplied.
  final VoidCallback onSignup;
  final VoidCallback onLogin;
  final VoidCallback? onGoogle;
  final VoidCallback? onApple;
  final VoidCallback? onFacebook;
  final VoidCallback? onUploadProfile;

  /// Real-provider handlers. When [onRealSubmit] is set, the form values are
  /// validated and submitted through it instead of the prototype callbacks.
  final ApprovedAccountSubmit? onRealSubmit;
  final Future<void> Function()? onRealGoogle;
  final Future<void> Function(String email, String name)? onRealEmailLink;
  final ApprovedPhoneRequest? onPhoneRequestCode;
  final ApprovedPhoneConfirm? onPhoneConfirmCode;
  final Future<void> Function(String email)? onResendConfirmation;
  final bool initialLoginMode;
  final bool phoneSheet;
  final ApprovedAccountDraft? draft;
  final VoidCallback? onForgotPassword;
  final VoidCallback? onAccessibility;

  @override
  State<ApprovedAccountCreationPage> createState() =>
      _ApprovedAccountCreationPageState();
}

class _ApprovedAccountCreationPageState
    extends State<ApprovedAccountCreationPage> {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _phonePattern = RegExp(r'^\+[1-9][0-9]{7,14}$');

  String? _unconfirmedEmail;
  bool _loginMode = false;
  bool _passwordVisible = false;
  bool _confirmPasswordVisible = false;
  bool _submitting = false;
  String? _formError;
  String? _providerNotice;
  String _email = '';
  String _phone = '';
  String _password = '';
  String _confirmPassword = '';
  String _name = '';

  bool _phoneMode = false;
  bool _codeSent = false;
  String _code = '';
  int _cooldown = 0;
  Timer? _cooldownTimer;

  bool get _phoneAvailable =>
      widget.onPhoneRequestCode != null && widget.onPhoneConfirmCode != null;

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    _name = draft?.name.isNotEmpty == true ? draft!.name : widget.name;
    _email = draft?.email ?? '';
    _phone = draft?.phone ?? '';
    _password = draft?.password ?? '';
    _confirmPassword = draft?.confirmation ?? '';
    _loginMode = draft?.loginMode ?? widget.initialLoginMode;
    _phoneMode = widget.phoneSheet;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = 30);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _cooldown -= 1;
        if (_cooldown <= 0) timer.cancel();
      });
    });
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String fallback,
  }) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _formError = null;
      _providerNotice = null;
    });
    try {
      await action();
    } on AccountActionException catch (error) {
      if (mounted) setState(() => _formError = error.message);
    } catch (_) {
      if (mounted) setState(() => _formError = fallback);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _validateEmailForm() {
    if (!_loginMode && _name.trim().isEmpty) return 'Enter your name.';
    final email = _email.trim();
    if (email.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
    if (_password.isEmpty) return 'Enter your password.';
    if (_password.length < 6) {
      return 'Passwords must be at least 6 characters.';
    }
    if (!_loginMode && _password != _confirmPassword) {
      return 'Passwords do not match.';
    }
    return null;
  }

  Future<void> _submitEmail() async {
    final handler = widget.onRealSubmit;
    if (handler == null) {
      // Explicit prototype mode keeps its original callback behavior.
      if (_loginMode) {
        widget.onLogin();
        widget.draft?.clear();
      } else {
        widget.onSignup();
        widget.draft?.clear();
      }
      return;
    }
    final problem = _validateEmailForm();
    if (problem != null) {
      setState(() => _formError = problem);
      return;
    }
    await _run(() async {
      final submittedEmail = _email.trim();
      _unconfirmedEmail = null;
      try {
        await handler(
          ApprovedAccountSubmission(
            role: widget.role,
            loginMode: _loginMode,
            name: _name.trim(),
            email: submittedEmail,
            password: _password,
            phone: _phone.trim(),
          ),
        );
      } on AccountActionException catch (error) {
        if (_loginMode && error.code == 'email_not_confirmed' &&
            submittedEmail == _email.trim()) {
          _unconfirmedEmail = submittedEmail;
        }
        rethrow;
      }
      widget.draft?.clear();
    }, fallback: 'Sign-in failed. Try again.');
  }

  Future<void> _submitGoogle() async {
    if (_submitting) return;
    final handler = widget.onRealGoogle;
    if (handler == null) {
      if (widget.onGoogle != null) {
        widget.onGoogle!();
      } else {
        _providerUnavailable('Google');
      }
      return;
    }
    await _run(() async {
      await handler();
      if (mounted) {
        setState(
          () => _providerNotice =
              'Finish signing in with Google in your browser.',
        );
      }
    }, fallback: 'Google sign-in could not start. Try again.');
  }

  Future<void> _requestEmailLink() async {
    final handler = widget.onRealEmailLink;
    if (handler == null || _submitting) return;
    final email = _email.trim();
    if (email.isEmpty || !_emailPattern.hasMatch(email)) {
      setState(() => _formError = 'Enter a valid email address.');
      return;
    }
    if (!_loginMode && _name.trim().isEmpty) {
      setState(() => _formError = 'Enter your name.');
      return;
    }
    await _run(() async {
      await handler(email, _name.trim());
      if (mounted) {
        setState(
          () => _providerNotice = 'Check your email for a sign-in link.',
        );
      }
    }, fallback: 'The sign-in link could not be sent. Try again.');
  }

  void _providerUnavailable(String provider) {
    setState(
      () => _providerNotice =
          '$provider sign-in is unavailable. Use email or phone instead.',
    );
  }

  Future<void> _requestCode() async {
    if (!_loginMode && _name.trim().isEmpty) {
      setState(() => _formError = 'Enter your name.');
      return;
    }
    final phone = _phone.trim();
    if (phone.isEmpty) {
      setState(() => _formError = 'Enter your phone number.');
      return;
    }
    if (!_phonePattern.hasMatch(phone)) {
      setState(
        () => _formError = 'Use a country code, for example +14155550123.',
      );
      return;
    }
    await _run(() async {
      await widget.onPhoneRequestCode!(phone, signup: !_loginMode);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _code = '';
      });
      _startCooldown();
    }, fallback: 'The code could not be sent. Try again.');
  }

  Future<void> _confirmCode() async {
    final code = _code.trim();
    if (code.isEmpty) {
      setState(() => _formError = 'Enter the code from the SMS message.');
      return;
    }
    await _run(() async {
      await widget.onPhoneConfirmCode!(_phone.trim(), code);
      widget.draft?.clear();
      if (mounted && widget.phoneSheet) Navigator.of(context).pop();
    }, fallback: 'The code could not be verified. Try again.');
  }

  Future<void> _openPhoneSheet() async {
    final draft = widget.draft ?? ApprovedAccountDraft();
    draft.name = _name;
    draft.phone = _phone;
    draft.loginMode = _loginMode;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: HocalistPalette.surface(context, Colors.white),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .9,
          ),
          child: ApprovedAccountCreationPage(
            role: widget.role,
            name: _name,
            draft: draft,
            phoneSheet: true,
            initialLoginMode: _loginMode,
            onNameChanged: widget.onNameChanged,
            onRoleChanged: widget.onRoleChanged,
            onSignup: widget.onSignup,
            onLogin: widget.onLogin,
            onClose: () => Navigator.of(sheetContext).pop(),
            onPhoneRequestCode: widget.onPhoneRequestCode,
            onPhoneConfirmCode: widget.onPhoneConfirmCode,
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _name = draft.name;
      _phone = draft.phone;
    });
  }

  void _cancelPhone() {
    if (widget.phoneSheet) {
      Navigator.of(context).pop();
      return;
    }
    _cooldownTimer?.cancel();
    setState(() {
      _phoneMode = false;
      _codeSent = false;
      _code = '';
      _cooldown = 0;
      _formError = null;
      _providerNotice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final accessibilityReflow = metrics.accessibilityReflow;
    final loginMode = _loginMode;
    final phoneMode = _phoneMode;
    final title = phoneMode
        ? (_codeSent ? 'Enter your code' : 'Continue with phone')
        : (loginMode ? 'Log in to your account' : 'Create your account');
    final subtitle = phoneMode
        ? (_codeSent
              ? 'Enter the code we texted to your phone.'
              : 'We will text a verification code. Standard message rates may apply.')
        : (loginMode
              ? 'Welcome back to Hocalist.'
              : 'Join Hocalist to get started.');

    return Material(
      color: HocalistPalette.surface(context, Colors.white),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: metrics.geometryInsets(
            const EdgeInsets.fromLTRB(22, 6, 22, 16),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: metrics.innerContentMaxWidth(
                  referenceHorizontalInset: 22,
                ),
              ),
              child: Column(
                children: [
                  if (!widget.phoneSheet && widget.onAccessibility != null)
                    Align(alignment: Alignment.centerRight, child: _WelcomeAccessibilityLink(onTap: widget.onAccessibility!)),
                  SizedBox(
                    key: const ValueKey('approved-account-modal-header'),
                    height: metrics.geometry(widget.phoneSheet ? 40 : 103),
                    child: Stack(
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: Container(
                            width: metrics.geometry(38),
                            height: metrics.geometry(4),
                            decoration: BoxDecoration(
                              color: HocalistPalette.surface(
                                context,
                                const Color(0xffc8c9d9),
                              ),
                              borderRadius: BorderRadius.circular(
                                metrics.geometry(99),
                              ),
                            ),
                          ),
                        ),
                        if (widget.onClose != null)
                          Positioned(
                            top: metrics.geometry(4),
                            right: 0,
                            child: _ApprovedAssetButton(
                              tooltip: 'Close',
                              asset: 'account-close.png',
                              size: 36,
                              onTap: widget.onClose!,
                            ),
                          ),
                        if (!widget.phoneSheet)
                          Positioned(
                            top: metrics.geometry(29),
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Semantics(
                                button: true,
                                label: 'Upload profile image',
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: widget.onUploadProfile,
                                  child: Image.asset(
                                    '$_approvedAssetRoot/account-profile-add.png',
                                    width: metrics.geometry(74),
                                    height: metrics.geometry(74),
                                    filterQuality: FilterQuality.high,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: metrics.geometry(8)),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: _text(
                      context,
                      size: 22,
                      weight: FontWeight.w800,
                      color: _navy,
                      height: 1.15,
                    ),
                  ),
                  SizedBox(height: metrics.geometry(5)),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: _text(context, size: 12.5, color: _muted),
                  ),
                  SizedBox(height: metrics.geometry(23)),
                  if (!widget.phoneSheet && !loginMode) ...[
                    _ApprovedRoleSelector(
                      role: widget.role,
                      stacked: accessibilityReflow,
                      onChanged: widget.onRoleChanged,
                    ),
                    SizedBox(height: metrics.geometry(23)),
                  ],
                  if (!phoneMode) ...[
                    if (!loginMode) ...[
                      _ApprovedField(
                        key: const ValueKey('approved-account-name-field'),
                        iconAsset: 'account-person.png',
                        hint: widget.role == ApprovedAccountRole.buyer
                            ? 'Full name'
                            : 'Store or seller name',
                        initialValue: _name,
                        onChanged: (value) {
                          _name = value;
                          widget.draft?.name = value;
                          widget.draft?.name = value;
                          widget.onNameChanged(value);
                        },
                      ),
                      SizedBox(height: metrics.geometry(9)),
                    ],
                    _ApprovedField(
                      key: const ValueKey('approved-account-email-field'),
                      iconAsset: 'account-mail.png',
                      hint: 'Email address',
                      keyboardType: TextInputType.emailAddress,
                      initialValue: _email,
                      onChanged: (value) {
                        if (_unconfirmedEmail != null && value.trim() != _unconfirmedEmail) {
                          setState(() {
                            _unconfirmedEmail = null;
                            _formError = null;
                            _providerNotice = null;
                          });
                        }
                        _email = value;
                        widget.draft?.email = value;
                      },
                    ),
                    SizedBox(height: metrics.geometry(9)),
                    if (!loginMode) ...[
                      _ApprovedField(
                        key: const ValueKey('approved-account-phone-field'),
                        iconAsset: 'account-phone.png',
                        hint: 'Phone number (optional)',
                        keyboardType: TextInputType.phone,
                        initialValue: _phone,
                        onChanged: (value) {
                          _phone = value;
                          widget.draft?.phone = value;
                        },
                      ),
                      SizedBox(height: metrics.geometry(9)),
                    ],
                    _ApprovedField(
                      key: const ValueKey('approved-account-password-field'),
                      iconAsset: 'account-lock.png',
                      hint: 'Password',
                      obscureText: !_passwordVisible,
                      initialValue: _password,
                      onChanged: (value) {
                        _password = value;
                        widget.draft?.password = value;
                      },
                      suffix: _ApprovedFieldAssetButton(
                        key: const ValueKey('approved-account-password-eye'),
                        tooltip: _passwordVisible
                            ? 'Hide password'
                            : 'Show password',
                        asset: 'account-eye.png',
                        onTap: () => setState(
                          () => _passwordVisible = !_passwordVisible,
                        ),
                      ),
                    ),
                    if (!loginMode) ...[
                      SizedBox(height: metrics.geometry(9)),
                      _ApprovedField(
                        key: const ValueKey(
                          'approved-account-confirm-password-field',
                        ),
                        iconAsset: 'account-lock.png',
                        hint: 'Confirm password',
                        obscureText: !_confirmPasswordVisible,
                        initialValue: _confirmPassword,
                        onChanged: (value) {
                          _confirmPassword = value;
                          widget.draft?.confirmation = value;
                        },
                        suffix: _ApprovedFieldAssetButton(
                          key: const ValueKey(
                            'approved-account-confirm-password-eye',
                          ),
                          tooltip: _confirmPasswordVisible
                              ? 'Hide confirm password'
                              : 'Show confirm password',
                          asset: 'account-eye.png',
                          onTap: () => setState(
                            () => _confirmPasswordVisible =
                                !_confirmPasswordVisible,
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
                    if (!loginMode) ...[
                      _ApprovedField(
                        key: const ValueKey('approved-account-name-field'),
                        iconAsset: 'account-person.png',
                        hint: widget.role == ApprovedAccountRole.buyer
                            ? 'Full name'
                            : 'Store or seller name',
                        initialValue: _name,
                        readOnly: _codeSent,
                        onChanged: (value) {
                          _name = value;
                          widget.draft?.name = value;
                          widget.onNameChanged(value);
                        },
                      ),
                      SizedBox(height: metrics.geometry(9)),
                    ],
                    _ApprovedField(
                      key: const ValueKey('approved-account-phone-field'),
                      iconAsset: 'account-phone.png',
                      hint: 'Phone number (+country code)',
                      keyboardType: TextInputType.phone,
                      readOnly: _codeSent,
                      initialValue: _phone,
                      onChanged: (value) {
                        _phone = value;
                        widget.draft?.phone = value;
                      },
                    ),
                    if (_codeSent) ...[
                      SizedBox(height: metrics.geometry(9)),
                      _ApprovedField(
                        key: const ValueKey('approved-account-code-field'),
                        iconAsset: 'account-lock.png',
                        hint: 'Verification code',
                        keyboardType: TextInputType.number,
                        onChanged: (value) => _code = value,
                      ),
                    ],
                  ],
                  if (loginMode && !phoneMode)
                    TextButton(
                      key: const ValueKey('approved-account-forgot-password'),
                      onPressed: _submitting
                          ? null
                          : widget.onForgotPassword ??
                                () => setState(
                                  () => _providerNotice =
                                      'Password recovery requires the connected account service.',
                                ),
                      child: const Text('Forgot password?'),
                    ),
                  if (_formError != null) ...[
                    SizedBox(height: metrics.geometry(10)),
                    Text(
                      _formError!,
                      key: const ValueKey('approved-account-error'),
                      textAlign: TextAlign.center,
                      style: _text(
                        context,
                        size: 12,
                        weight: FontWeight.w600,
                        color: const Color(0xffb3261e),
                      ),
                    ),
                  ],
                  if (!phoneMode && loginMode && _unconfirmedEmail != null &&
                      widget.onResendConfirmation != null)
                    TextButton(
                      onPressed: _submitting || _cooldown > 0 ? null : () {
                        final email = _unconfirmedEmail!;
                        _run(() async {
                          await widget.onResendConfirmation!(email);
                          if (!mounted || _unconfirmedEmail != email) return;
                          setState(() => _providerNotice = 'Check $email for a new confirmation link.');
                          _startCooldown();
                        }, fallback: 'Could not resend the confirmation email. Try again.');
                      },
                      child: Text(_cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend confirmation email'),
                    ),
                  if (_providerNotice != null) ...[
                    SizedBox(height: metrics.geometry(10)),
                    Text(
                      _providerNotice!,
                      key: const ValueKey('approved-account-provider-notice'),
                      textAlign: TextAlign.center,
                      style: _text(
                        context,
                        size: 12,
                        weight: FontWeight.w600,
                        color: _blue,
                      ),
                    ),
                  ],
                  SizedBox(height: metrics.geometry(15)),
                  _ApprovedPrimaryButton(
                    key: const ValueKey('approved-account-primary-action'),
                    label: phoneMode
                        ? (_codeSent ? 'Verify code' : 'Send code')
                        : (loginMode ? 'Log in' : 'Create account'),
                    busy: _submitting,
                    onTap: phoneMode
                        ? (_codeSent ? _confirmCode : _requestCode)
                        : _submitEmail,
                  ),
                  if (!phoneMode && widget.onRealEmailLink != null) ...[
                    SizedBox(height: metrics.geometry(4)),
                    TextButton(
                      key: const ValueKey('approved-account-email-link'),
                      onPressed: _submitting ? null : _requestEmailLink,
                      child: Text(
                        'Email me a test sign-in link',
                        style: _text(
                          context,
                          size: 11.5,
                          weight: FontWeight.w800,
                          color: _blue,
                        ),
                      ),
                    ),
                  ],
                  if (phoneMode) ...[
                    SizedBox(height: metrics.geometry(4)),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_codeSent)
                          TextButton(
                            key: const ValueKey('approved-account-resend-code'),
                            onPressed: (_submitting || _cooldown > 0)
                                ? null
                                : _requestCode,
                            child: Text(
                              _cooldown > 0
                                  ? 'Resend code (${_cooldown}s)'
                                  : 'Resend code',
                              style: _text(
                                context,
                                size: 11.5,
                                weight: FontWeight.w800,
                                color: _blue,
                              ),
                            ),
                          ),
                        TextButton(
                          key: const ValueKey('approved-account-phone-cancel'),
                          onPressed: _submitting ? null : _cancelPhone,
                          child: Text(
                            _codeSent ? 'Cancel' : 'Use email instead',
                            style: _text(
                              context,
                              size: 11.5,
                              weight: FontWeight.w800,
                              color: _blue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    SizedBox(height: metrics.geometry(14)),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: _line)),
                        Padding(
                          padding: metrics.geometryInsets(
                            const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: Text(
                            'or continue with',
                            style: _text(context, size: 11, color: _muted),
                          ),
                        ),
                        const Expanded(child: Divider(color: _line)),
                      ],
                    ),
                    SizedBox(height: metrics.geometry(11)),
                    _ApprovedSocialButton(
                      key: const ValueKey('approved-account-google-action'),
                      label: 'Continue with Google',
                      asset: 'social-google.png',
                      onTap: _submitGoogle,
                    ),
                    SizedBox(height: metrics.geometry(5)),
                    _ApprovedSocialButton(
                      key: const ValueKey('approved-account-apple-action'),
                      label: 'Continue with Apple',
                      asset: 'social-apple.png',
                      onTap:
                          widget.onApple ?? () => _providerUnavailable('Apple'),
                    ),
                    SizedBox(height: metrics.geometry(5)),
                    _ApprovedSocialButton(
                      key: const ValueKey('approved-account-facebook-action'),
                      label: 'Continue with Facebook',
                      asset: 'social-facebook.png',
                      onTap:
                          widget.onFacebook ??
                          () => _providerUnavailable('Facebook'),
                    ),
                    if (_phoneAvailable) ...[
                      SizedBox(height: metrics.geometry(8)),
                      TextButton(
                        key: const ValueKey('approved-account-phone-action'),
                        onPressed: _submitting ? null : _openPhoneSheet,
                        child: Text(
                          'Continue with phone',
                          style: _text(
                            context,
                            size: 11.5,
                            weight: FontWeight.w800,
                            color: _blue,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: metrics.geometry(8)),
                    Wrap(
                      key: const ValueKey('approved-account-login-row'),
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          loginMode
                              ? 'Don\'t have an account? '
                              : 'Already have an account? ',
                          style: _text(context, size: 11.5, color: _muted),
                        ),
                        TextButton(
                          onPressed: _submitting
                              ? null
                              : () => setState(() {
                                  _unconfirmedEmail = null;
                                  _loginMode = !loginMode;
                                  widget.draft?.loginMode = _loginMode;
                                  widget.draft?.loginMode = _loginMode;
                                  _formError = null;
                                  _providerNotice = null;
                                }),
                          style: TextButton.styleFrom(
                            minimumSize: metrics.geometrySize(
                              const Size(44, 36),
                            ),
                            padding: metrics.geometryInsets(
                              const EdgeInsets.symmetric(horizontal: 4),
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(
                            loginMode ? 'Sign up' : 'Log in',
                            style: _text(
                              context,
                              size: 11.5,
                              weight: FontWeight.w800,
                              color: _blue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedRoleSelector extends StatelessWidget {
  const _ApprovedRoleSelector({
    required this.role,
    required this.stacked,
    required this.onChanged,
  });

  final ApprovedAccountRole role;
  final bool stacked;
  final ValueChanged<ApprovedAccountRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final buyer = _ApprovedRoleButton(
      label: 'I am buying',
      iconAsset: 'account-role-buyer.png',
      selected: role == ApprovedAccountRole.buyer,
      onTap: () => onChanged(ApprovedAccountRole.buyer),
    );
    final seller = _ApprovedRoleButton(
      label: 'I am selling',
      iconAsset: 'account-role-seller.png',
      selected: role == ApprovedAccountRole.seller,
      onTap: () => onChanged(ApprovedAccountRole.seller),
    );
    if (stacked) {
      return Column(
        children: [
          buyer,
          SizedBox(height: metrics.geometry(10)),
          seller,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: buyer),
        SizedBox(width: metrics.geometry(8)),
        Expanded(child: seller),
      ],
    );
  }
}

class _ApprovedRoleButton extends StatelessWidget {
  const _ApprovedRoleButton({
    required this.label,
    required this.iconAsset,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String iconAsset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: HocalistPalette.surface(
          context,
          selected ? const Color(0xfff7f6ff) : Colors.white,
        ),
        borderRadius: BorderRadius.circular(metrics.geometry(10)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(metrics.geometry(10)),
          child: Container(
            key: ValueKey('approved-account-role-$label'),
            constraints: BoxConstraints(minHeight: metrics.geometry(42)),
            padding: metrics.geometryInsets(
              const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(metrics.geometry(10)),
              border: Border.all(
                color: HocalistPalette.border(
                  context,
                  selected ? const Color(0xffaaa6ff) : const Color(0xffdfe3ee),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BuyerAssetIcon(
                  asset: '$_approvedAssetRoot/$iconAsset',
                  slotSize: metrics.geometry(22),
                ),
                SizedBox(width: metrics.geometry(8)),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: _text(
                      context,
                      size: 12.5,
                      weight: FontWeight.w800,
                      color: selected ? _blue : _navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedField extends StatelessWidget {
  const _ApprovedField({
    required this.iconAsset,
    required this.hint,
    this.initialValue,
    this.onChanged,
    this.obscureText = false,
    this.keyboardType,
    this.suffix,
    this.readOnly = false,
    super.key,
  });

  final String iconAsset;
  final String hint;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return TextFormField(
      initialValue: initialValue,
      onChanged: onChanged,
      obscureText: obscureText,
      keyboardType: keyboardType,
      readOnly: readOnly,
      style: _text(context, size: 12, color: _navy),
      decoration: InputDecoration(
        isDense: true,
        constraints: BoxConstraints(minHeight: metrics.geometry(44)),
        hintText: hint,
        hintStyle: _text(context, size: 12, color: _muted),
        prefixIcon: Padding(
          padding: EdgeInsets.all(metrics.geometry(10)),
          child: BuyerAssetIcon(
            asset: '$_approvedAssetRoot/$iconAsset',
            slotSize: metrics.geometry(20),
          ),
        ),
        prefixIconConstraints: BoxConstraints(
          minWidth: metrics.geometry(42),
          minHeight: metrics.geometry(42),
        ),
        suffixIconConstraints: BoxConstraints(
          minWidth: metrics.geometry(42),
          minHeight: metrics.geometry(42),
        ),
        suffixIcon: suffix,
        contentPadding: metrics.geometryInsets(
          const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        ),
        filled: true,
        fillColor: HocalistPalette.surface(context, Colors.white),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(metrics.geometry(10)),
          borderSide: BorderSide(
            color: HocalistPalette.border(context, const Color(0xffdfe3ee)),
            width: metrics.geometry(1),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(metrics.geometry(10)),
          borderSide: BorderSide(
            color: HocalistPalette.border(context, _blue),
            width: metrics.geometry(1.5),
          ),
        ),
      ),
    );
  }
}

class _ApprovedFieldAssetButton extends StatelessWidget {
  const _ApprovedFieldAssetButton({
    required this.tooltip,
    required this.asset,
    required this.onTap,
    super.key,
  });

  final String tooltip;
  final String asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: SizedBox(
          width: metrics.geometry(36),
          height: metrics.geometry(36),
          child: Material(
            color: HocalistPalette.surface(context, Colors.transparent),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.all(metrics.geometry(4)),
                child: BuyerAssetIcon(
                  asset: '$_approvedAssetRoot/$asset',
                  slotSize: metrics.geometry(28),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedSocialButton extends StatelessWidget {
  const _ApprovedSocialButton({
    required this.label,
    required this.asset,
    required this.onTap,
    super.key,
  });

  final String label;
  final String asset;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: HocalistPalette.text(context, _navy),
          minimumSize: Size.fromHeight(metrics.geometry(42)),
          side: BorderSide(
            color: HocalistPalette.border(context, const Color(0xffdfe3ee)),
            width: metrics.geometry(1),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(metrics.geometry(99)),
          ),
        ),
        icon: Image.asset(
          '$_approvedAssetRoot/$asset',
          width: metrics.geometry(18),
          height: metrics.geometry(18),
        ),
        label: Text(
          label,
          style: _text(
            context,
            size: 11.5,
            weight: FontWeight.w700,
            color: onTap == null ? _muted : _navy,
          ),
        ),
      ),
    );
  }
}

class ApprovedBuyerBenefitsPage extends StatefulWidget {
  const ApprovedBuyerBenefitsPage({
    required this.name,
    required this.onClose,
    required this.onFinish,
    this.initialStep = 0,
    super.key,
  });

  final String name;
  final VoidCallback onClose;
  final VoidCallback onFinish;
  final int initialStep;

  @override
  State<ApprovedBuyerBenefitsPage> createState() =>
      _ApprovedBuyerBenefitsPageState();
}

class _ApprovedBuyerBenefitsPageState extends State<ApprovedBuyerBenefitsPage> {
  static const _videoPreviewDuration = Duration(seconds: 8);

  final _benefitsScrollController = ScrollController();
  Timer? _videoPreviewTimer;
  int _videoIndex = 0;
  bool _showScrollCue = true;

  static const _firstBenefits = [
    _ApprovedBenefit(
      'benefit-reward.png',
      'Earn rewards on eligible purchases',
      'Eligible purchases earn rewards after PIN confirmation and fee collection. Reviews are optional.',
    ),
    _ApprovedBenefit(
      'benefit-tag.png',
      'Compare offers from sellers',
      'Sellers compete for your business so you get better deals.',
    ),
    _ApprovedBenefit(
      'benefit-shield.png',
      'Post safely and privately',
      'Sellers only see a name, but can\'t contact you until you choose to talk to them.',
    ),
    _ApprovedBenefit(
      'benefit-chat.png',
      'Chat and compare easily',
      'Chat with sellers, compare offers, and choose what\'s best for you.',
    ),
  ];

  static const _secondBenefits = [
    _ApprovedBenefit(
      'benefit-location.png',
      'Mileage logic for less driving',
      'Only sellers within the mileage distance you choose will be able to target you.',
    ),
    _ApprovedBenefit(
      'benefit-medal.png',
      'Build your reputation for better offers',
      'Buying more means you\'re a prime customer, sellers get a notification when you post to offer you special deals.',
    ),
    _ApprovedBenefit(
      'benefit-payment-shield.png',
      'Choose who to meet and how to pay',
      'Choose who to talk to, meet safely, and complete item payment on your terms outside the app.',
    ),
    _ApprovedBenefit(
      'benefit-review-dollar.png',
      'Reviewing Your Seller Pays Off',
      'Get extra commissions when reviewing a seller; honesty pays off every time.',
    ),
  ];

  static const _videoPreviews = [
    'buyer-video-welcome.png',
    'buyer-video-payment.png',
  ];

  @override
  void initState() {
    super.initState();
    _benefitsScrollController.addListener(_updateScrollCue);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollCue());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !HocalistMotion.reduced(context)) {
        _videoPreviewTimer = Timer(_videoPreviewDuration, _showSecondVideo);
      }
    });
  }

  void _showSecondVideo() {
    if (!mounted ||
        HocalistMotion.reduced(context) ||
        _videoIndex == _videoPreviews.length - 1) {
      return;
    }
    setState(() => _videoIndex = 1);
  }

  void _updateScrollCue() {
    if (!mounted || !_benefitsScrollController.hasClients) return;
    final position = _benefitsScrollController.position;
    final shouldShow =
        position.maxScrollExtent > 8 &&
        position.pixels < position.maxScrollExtent - 8;
    if (_showScrollCue != shouldShow) {
      setState(() => _showScrollCue = shouldShow);
    }
  }

  @override
  void dispose() {
    _videoPreviewTimer?.cancel();
    _benefitsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final firstName = widget.name.trim().isEmpty
        ? ''
        : widget.name.trim().split(RegExp(r'\s+')).first;
    final videoPreview = _videoPreviews[_videoIndex];
    return Material(
      color: HocalistPalette.surface(context, Colors.white),
      child: SafeArea(
        child: Padding(
          padding: metrics.geometryInsets(
            const EdgeInsets.fromLTRB(26, 18, 26, 14),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: metrics.innerContentMaxWidth(
                  referenceHorizontalInset: 26,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: _ApprovedAssetButton(
                      tooltip: 'Close',
                      asset: 'account-close.png',
                      size: 36,
                      onTap: widget.onClose,
                    ),
                  ),
                  SizedBox(height: metrics.geometry(5)),
                  _ApprovedBuyerWelcome(name: firstName, avatarName: widget.name),
                  SizedBox(height: metrics.geometry(14)),
                  Center(
                    child: SizedBox(
                      key: const ValueKey('approved-benefits-video'),
                      width: metrics.geometry(272),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          metrics.geometry(10),
                        ),
                        child: Column(
                          children: [
                            Container(
                              height: metrics.geometry(12),
                              color: HocalistPalette.surface(
                                context,
                                Colors.black,
                              ),
                              padding: EdgeInsets.only(
                                left: metrics.geometry(7),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Row(
                                children: List.generate(
                                  3,
                                  (index) => Container(
                                    width: metrics.geometry(6),
                                    height: metrics.geometry(6),
                                    margin: EdgeInsets.only(
                                      right: metrics.geometry(4),
                                    ),
                                    decoration: BoxDecoration(
                                      color: HocalistPalette.surface(
                                        context,
                                        Color(0xffa9a9a9),
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: HocalistMotion.duration(context, 240),
                              child: Semantics(
                                key: ValueKey(videoPreview),
                                image: true,
                                label:
                                    'Buyer welcome video ${_videoIndex + 1} of ${_videoPreviews.length} preview',
                                child: Image.asset(
                                  '$_approvedAssetRoot/$videoPreview',
                                  fit: BoxFit.fitWidth,
                                  filterQuality: FilterQuality.high,
                                  excludeFromSemantics: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: metrics.geometry(14)),
                  Expanded(
                    child: Stack(
                      children: [
                        SingleChildScrollView(
                          key: const ValueKey('approved-benefits-scroll'),
                          controller: _benefitsScrollController,
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.only(
                            bottom: metrics.geometry(42),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'As a buyer, you will:',
                                style: _text(
                                  context,
                                  size: 16,
                                  weight: FontWeight.w800,
                                  color: _navy,
                                ),
                              ),
                              SizedBox(height: metrics.geometry(7)),
                              for (final benefit in _firstBenefits) ...[
                                _ApprovedBenefitCard(benefit: benefit),
                                SizedBox(height: metrics.geometry(6)),
                              ],
                              for (final benefit in _secondBenefits) ...[
                                _ApprovedBenefitCard(benefit: benefit),
                                SizedBox(height: metrics.geometry(6)),
                              ],
                              const _ApprovedFairnessBanner(),
                              SizedBox(height: metrics.geometry(20)),
                              _ApprovedPrimaryButton(
                                key: const ValueKey(
                                  'approved-benefits-primary',
                                ),
                                label: 'Jump to dashboard',
                                referenceHeight: 54,
                                onTap: widget.onFinish,
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: _showScrollCue ? 1 : 0,
                              duration: HocalistMotion.duration(context, 180),
                              child: const _ApprovedBenefitsScrollCue(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedBenefitsScrollCue extends StatelessWidget {
  const _ApprovedBenefitsScrollCue();

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      height: metrics.geometry(42),
      alignment: Alignment.bottomCenter,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0x00ffffff),
            HocalistPalette.surface(context, Colors.white),
          ],
        ),
      ),
      child: BuyerGlyphIcon(
        icon: Icons.keyboard_arrow_down_rounded,
        slotSize: metrics.geometry(24),
        glyphSize: metrics.geometry(24),
        color: HocalistPalette.text(context, _blue),
        semanticLabel: 'More Buyer benefits below',
      ),
    );
  }
}

class _ApprovedBuyerWelcome extends StatelessWidget {
  const _ApprovedBuyerWelcome({required this.name, this.avatarName});

  final String name;
  final String? avatarName;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = _replicaMetrics(context).accessibilityReflow;
        final parts = (avatarName ?? name).trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
        final initials = parts.isEmpty ? '?' : '${parts.first.characters.first}${parts.length > 1 ? parts.last.characters.first : ''}'.toUpperCase();
        final avatar = Container(
          key: const ValueKey('approved-benefits-avatar'),
          width: metrics.geometry(70),
          height: metrics.geometry(70),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: HocalistPalette.surface(context, const Color(0xfff1edff)),
          ),
          child: Text(initials, style: _text(context, size: 24, weight: FontWeight.w800, color: _navy)),
        );
        final copy = Column(
          crossAxisAlignment: stack
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text(
              name.isEmpty ? 'Welcome to Hocalist  🎉' : 'Welcome, $name  🎉',
              textAlign: stack ? TextAlign.center : TextAlign.left,
              style: _text(
                context,
                size: 18,
                weight: FontWeight.w800,
                color: _navy,
                height: 1.15,
              ),
            ),
            SizedBox(height: metrics.geometry(3)),
            Text(
              'Compare offers and earn rewards on eligible, confirmed purchases.',
              textAlign: stack ? TextAlign.center : TextAlign.left,
              style: _text(context, size: 11.5, color: _muted, height: 1.28),
            ),
          ],
        );
        if (stack) {
          return Column(
            children: [
              avatar,
              SizedBox(height: metrics.geometry(10)),
              copy,
            ],
          );
        }
        return Row(
          children: [
            avatar,
            SizedBox(width: metrics.geometry(12)),
            Expanded(child: copy),
          ],
        );
      },
    );
  }
}

class _ApprovedBenefitCard extends StatelessWidget {
  const _ApprovedBenefitCard({required this.benefit});

  final _ApprovedBenefit benefit;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      key: ValueKey('approved-benefit-${benefit.asset}'),
      constraints: BoxConstraints(minHeight: metrics.geometry(64)),
      padding: metrics.geometryInsets(const EdgeInsets.fromLTRB(9, 7, 9, 7)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, Colors.white),
        border: Border.all(
          color: HocalistPalette.border(context, _line),
          width: metrics.geometry(1),
        ),
        borderRadius: BorderRadius.circular(metrics.geometry(10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          BuyerAssetIcon(
            asset: '$_approvedAssetRoot/${benefit.asset}',
            slotSize: metrics.geometry(44),
          ),
          SizedBox(width: metrics.geometry(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  benefit.title,
                  style: _text(
                    context,
                    size: 11,
                    weight: FontWeight.w700,
                    color: _navy,
                    height: 1.2,
                  ),
                ),
                SizedBox(height: metrics.geometry(1)),
                Text(
                  benefit.body,
                  style: _text(context, size: 9.5, color: _muted, height: 1.22),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedFairnessBanner extends StatelessWidget {
  const _ApprovedFairnessBanner();

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      key: const ValueKey('approved-benefits-fairness-banner'),
      padding: metrics.geometryInsets(
        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      ),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, const Color(0xffeef7f1)),
        borderRadius: BorderRadius.circular(metrics.geometry(9)),
      ),
      child: Row(
        children: [
          BuyerAssetIcon(
            asset: '$_approvedAssetRoot/benefit-green-shield.png',
            slotSize: metrics.geometry(34),
          ),
          SizedBox(width: metrics.geometry(9)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fair, transparent, and built for you.',
                  style: _text(
                    context,
                    size: 11,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                SizedBox(height: metrics.geometry(1)),
                Text(
                  'Find products and services by posting what you need.',
                  style: _text(context, size: 9.5, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedBenefit {
  const _ApprovedBenefit(this.asset, this.title, this.body);

  final String asset;
  final String title;
  final String body;
}

class _ApprovedPrimaryButton extends StatelessWidget {
  const _ApprovedPrimaryButton({
    required this.label,
    required this.onTap,
    this.referenceHeight = 50,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final double referenceHeight;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return BuyerPrimaryButton(
      label: label,
      onPressed: busy ? null : onTap,
      compact: referenceHeight <= 44,
      minimumHeight: referenceHeight,
      trailing: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: HocalistLoadingIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : null,
    );
  }
}

class _ApprovedAssetButton extends StatelessWidget {
  const _ApprovedAssetButton({
    required this.tooltip,
    required this.asset,
    required this.size,
    required this.onTap,
  });

  final String tooltip;
  final String asset;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      constraints: BoxConstraints.tightFor(
        width: metrics.geometry(size),
        height: metrics.geometry(size),
      ),
      padding: EdgeInsets.zero,
      icon: asset == 'notification.png'
          ? NotificationArtwork(
              child: BuyerAssetIcon(
                asset: '$_approvedAssetRoot/$asset',
                slotSize: metrics.geometry(size - 8),
              ),
            )
          : BuyerAssetIcon(
              asset: '$_approvedAssetRoot/$asset',
              slotSize: metrics.geometry(size - 8),
            ),
    );
  }
}

class _WelcomeAccessibilityLink extends StatelessWidget {
  const _WelcomeAccessibilityLink({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => BuyerPrimaryButton(
    key: const ValueKey('welcome-accessibility-action'),
    onPressed: onTap,
    leading: Icon(Icons.accessibility_new_rounded,
        size: _replicaMetrics(context).artSize(18)),
    label: 'Accessibility',
    fontSize: 13,
    minimumHeight: 44,
    colors: const [BuyerUiTokens.softSurface, BuyerUiTokens.softSurface],
    foreground: BuyerUiTokens.action,
  );
}

class ApprovedNoAccountHomePage extends StatefulWidget {
  const ApprovedNoAccountHomePage({
    required this.onStart,
    required this.onBuyer,
    required this.onSeller,
    this.onAccessibility,
    this.onNotifications,
    this.onHome,
    this.onTrends,
    this.onWinners,
    this.onSignup,
    super.key,
  });

  final VoidCallback onStart;
  final VoidCallback onBuyer;
  final VoidCallback onSeller;
  final VoidCallback? onAccessibility;
  final VoidCallback? onNotifications;
  final VoidCallback? onHome;
  final VoidCallback? onTrends;
  final VoidCallback? onWinners;
  final VoidCallback? onSignup;

  @override
  State<ApprovedNoAccountHomePage> createState() =>
      _ApprovedNoAccountHomePageState();
}

class _ApprovedNoAccountHomePageState extends State<ApprovedNoAccountHomePage> {
  int _openFaq = 0;

  static const _benefits = [
    _ApprovedHomeBenefit(
      'home-benefit-reward.png',
      'Earn rewards on eligible purchases',
      'Earn rewards after PIN confirmation and collection of the eligible seller fee.',
    ),
    _ApprovedHomeBenefit(
      'home-benefit-target.png',
      'Businesses Don\'t Waste Money On Ads Just To Reach People',
      'Sellers target real buyers who are actively looking.',
    ),
    _ApprovedHomeBenefit(
      'home-benefit-handshake.png',
      'A System designed to give both sides & Better Outcome',
      'Fair, transparent, and built to create more value for everyone.',
    ),
    _ApprovedHomeBenefit(
      'home-benefit-shield.png',
      'Safe, private, and in your control',
      'You decide who to talk to and complete the deal on your terms.',
    ),
  ];

  static const _faqs = [
    _ApprovedFaq(
      'faq-question.png',
      'What is Hocalist?',
      'Hocalist is a reverse marketplace where buyers post what they need and sellers compete for the opportunity to earn your business.',
    ),
    _ApprovedFaq(
      'faq-gift.png',
      'Does Hocalist sell the items I buy?',
      'No. Buyers choose sellers and arrange the item handoff directly after selection.',
    ),
    _ApprovedFaq(
      'faq-store.png',
      'Why pay through Hocalist?',
      'Seller payments are for seller tools, credits, and access. Item payment stays outside Hocalist.',
    ),
    _ApprovedFaq(
      'faq-buyer.png',
      'What Incentive do I get as a buyer?',
      'Buyers can earn rewards after an eligible purchase is confirmed with the PIN and the seller fee is collected.',
    ),
    _ApprovedFaq(
      'faq-target.png',
      'What Incentive do I get as a seller?',
      'Sellers can target real buyers who are actively looking instead of spending broadly on ads.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Material(
      color: HocalistPalette.surface(context, const Color(0xfffbfcff)),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: metrics.geometryInsets(
                  const EdgeInsets.fromLTRB(16, 10, 16, 24),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: metrics.innerContentMaxWidth(
                        referenceHorizontalInset: 16,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ApprovedHeader(
                          onNotifications: widget.onNotifications ?? () {},
                        ),
                        if (widget.onAccessibility != null)
                          Align(alignment: Alignment.centerRight, child: _WelcomeAccessibilityLink(onTap: widget.onAccessibility!)),
                        SizedBox(height: metrics.geometry(16)),
                        _ApprovedImageAction(
                          semanticLabel:
                              'I am buying. Post a request and compare offers from sellers.',
                          asset: 'home-buyer-card.png',
                          aspectRatio: 786 / 460,
                          onTap: widget.onBuyer,
                        ),
                        SizedBox(height: metrics.geometry(14)),
                        _ApprovedImageAction(
                          semanticLabel:
                              'I am selling. Browse buyer requests and send offers.',
                          asset: 'home-seller-card.png',
                          aspectRatio: 786 / 303,
                          onTap: widget.onSeller,
                        ),
                        SizedBox(height: metrics.geometry(20)),
                        Text(
                          'We Are The Better Option',
                          style: _text(
                            context,
                            size: 14,
                            weight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                        SizedBox(height: metrics.geometry(4)),
                        Text(
                          'Our reverse marketplace works, plain and simple',
                          style: _text(context, size: 10, color: _navy),
                        ),
                        SizedBox(height: metrics.geometry(14)),
                        _ApprovedHomeBenefits(benefits: _benefits),
                        SizedBox(height: metrics.geometry(22)),
                        Text(
                          'See How Hocalist Works',
                          style: _text(
                            context,
                            size: 20,
                            weight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                        SizedBox(height: metrics.geometry(4)),
                        Text(
                          'Watch a quick 60-second overview',
                          style: _text(context, size: 13.5, color: _navy),
                        ),
                        SizedBox(height: metrics.geometry(10)),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            metrics.geometry(8),
                          ),
                          child: Image.asset(
                            '$_approvedAssetRoot/home-video.png',
                            bundle: DefaultAssetBundle.of(context),
                            fit: BoxFit.fitWidth,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                        SizedBox(height: metrics.geometry(20)),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Frequently Asked Questions',
                                style: _text(
                                  context,
                                  size: 19,
                                  weight: FontWeight.w800,
                                  color: _navy,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _openFaq = -2),
                              child: Text(
                                'View all',
                                style: _text(
                                  context,
                                  size: 13,
                                  weight: FontWeight.w700,
                                  color: _blue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: metrics.geometry(6)),
                        _ApprovedFaqPanel(
                          faqs: _faqs,
                          openFaq: _openFaq,
                          onTap: (index) => setState(
                            () => _openFaq = _openFaq == index ? -1 : index,
                          ),
                        ),
                        SizedBox(height: metrics.geometry(28)),
                        _ApprovedStartBanner(onTap: widget.onStart),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ApprovedNoAccountBottomNavigation(
              selectedIndex: 0,
              onHome: widget.onHome ?? () {},
              onHocatrends: widget.onTrends ?? () {},
              onWinners: widget.onWinners ?? () {},
              onSignup: widget.onSignup ?? widget.onStart,
            ),
          ],
        ),
      ),
    );
  }
}

class _ApprovedHeader extends StatelessWidget {
  const _ApprovedHeader({
    required this.onNotifications,
    this.buyerMode = false,
  });

  final VoidCallback onNotifications;
  final bool buyerMode;

  @override
  Widget build(BuildContext context) {
    if (buyerMode) {
      return BuyerTopLevelHeader(onNotifications: onNotifications);
    }

    final metrics = _replicaMetrics(context);
    final logo = Image.asset(
      'assets/brand/hocalist-wordmark.png',
              cacheWidth: 528,
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xfff3f3ff)
          : null,
      width: metrics.geometry(buyerMode ? 88 : 104),
      height: metrics.geometry(buyerMode ? 54 : 62),
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      filterQuality: FilterQuality.high,
    );
    final notification = _ApprovedAssetButton(
      tooltip: 'Notifications',
      asset: 'notification.png',
      size: buyerMode ? 44 : 40,
      onTap: onNotifications,
    );
    final modePill = Container(
      constraints: BoxConstraints(minHeight: metrics.geometry(38)),
      padding: metrics.geometryInsets(
        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      ),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, _lavender),
        borderRadius: BorderRadius.circular(metrics.geometry(99)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BuyerAssetIcon(
            asset: '$_approvedAssetRoot/buyer-mode-check.png',
            slotSize: metrics.geometry(22),
          ),
          SizedBox(width: metrics.geometry(6)),
          Text(
            'Buyer mode',
            style: _text(
              context,
              size: 12,
              weight: FontWeight.w800,
              color: _blue,
              height: 1.05,
            ),
          ),
        ],
      ),
    );

    if (buyerMode && metrics.accessibilityReflow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [logo, const Spacer(), notification]),
          Align(alignment: Alignment.centerRight, child: modePill),
        ],
      );
    }

    return Row(
      children: [
        logo,
        const Spacer(),
        if (buyerMode) ...[modePill, SizedBox(width: metrics.geometry(8))],
        notification,
      ],
    );
  }
}

class _ApprovedImageAction extends StatelessWidget {
  const _ApprovedImageAction({
    required this.semanticLabel,
    required this.asset,
    required this.aspectRatio,
    required this.onTap,
  });

  final String semanticLabel;
  final String asset;
  final double aspectRatio;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        key: ValueKey('approved-home-$asset'),
        color: HocalistPalette.surface(context, Colors.transparent),
        borderRadius: BorderRadius.circular(metrics.geometry(8)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: Image.asset(
              '$_approvedAssetRoot/$asset',
              bundle: DefaultAssetBundle.of(context),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovedHomeBenefits extends StatelessWidget {
  const _ApprovedHomeBenefits({required this.benefits});

  final List<_ApprovedHomeBenefit> benefits;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Column(
      children: [
        for (var index = 0; index < benefits.length; index++) ...[
          Container(
            key: ValueKey('approved-home-benefit-${benefits[index].asset}'),
            constraints: BoxConstraints(minHeight: metrics.geometry(51)),
            padding: metrics.geometryInsets(
              const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            ),
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, Colors.white),
              borderRadius: BorderRadius.circular(metrics.geometry(12)),
              border: Border.all(
                color: HocalistPalette.border(context, const Color(0xffe8ebf5)),
                width: metrics.geometry(1),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x1000036c),
                  blurRadius: metrics.geometry(14),
                  offset: Offset(0, metrics.geometry(5)),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                BuyerAssetIcon(
                  asset: '$_approvedAssetRoot/${benefits[index].asset}',
                  slotSize: metrics.geometry(34),
                ),
                SizedBox(width: metrics.geometry(11)),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        benefits[index].title,
                        style: _text(
                          context,
                          size: 9.5,
                          weight: FontWeight.w700,
                          color: _navy,
                          height: 1.12,
                        ),
                      ),
                      SizedBox(height: metrics.geometry(2)),
                      Text(
                        benefits[index].body,
                        style: _text(
                          context,
                          size: 8.5,
                          color: _muted,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (index != benefits.length - 1)
            SizedBox(height: metrics.geometry(7)),
        ],
      ],
    );
  }
}

class _ApprovedFaqPanel extends StatelessWidget {
  const _ApprovedFaqPanel({
    required this.faqs,
    required this.openFaq,
    required this.onTap,
  });

  final List<_ApprovedFaq> faqs;
  final int openFaq;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      decoration: _panelDecoration(context),
      child: Column(
        children: [
          for (var index = 0; index < faqs.length; index++) ...[
            InkWell(
              onTap: () => onTap(index),
              child: Padding(
                padding: metrics.geometryInsets(
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BuyerAssetIcon(
                      asset: '$_approvedAssetRoot/${faqs[index].asset}',
                      slotSize: metrics.geometry(28),
                    ),
                    SizedBox(width: metrics.geometry(10)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            faqs[index].question,
                            style: _text(
                              context,
                              size: 12.5,
                              weight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                          if (openFaq == index || openFaq == -2) ...[
                            SizedBox(height: metrics.geometry(6)),
                            Text(
                              faqs[index].answer,
                              style: _text(
                                context,
                                size: 11.5,
                                color: _muted,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    BuyerGlyphIcon(
                      icon: openFaq == index || openFaq == -2
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      slotSize: metrics.geometry(24),
                      glyphSize: metrics.geometry(24),
                      color: HocalistPalette.text(context, _navy),
                    ),
                  ],
                ),
              ),
            ),
            if (index != faqs.length - 1)
              Divider(
                height: metrics.geometry(1),
                indent: metrics.geometry(48),
                color: const Color(0xffedf0f8),
              ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedStartBanner extends StatelessWidget {
  const _ApprovedStartBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accessibility = hocalistAccessibilityVisualsOf(context);
    final metrics = _replicaMetrics(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = _replicaMetrics(context).accessibilityReflow;
        final copy = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ready to start earning?',
                style: _text(
                  context,
                  size: 15,
                  weight: FontWeight.w800,
                  color: _blue,
                ),
              ),
              SizedBox(height: metrics.geometry(4)),
              Text(
                'Post a request and compare offers from sellers.',
                style: _text(context, size: 12, color: _navy),
              ),
            ],
          ),
        );
        final action = FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: HocalistPalette.surface(
              context,
              accessibility.backgroundOr(_blue),
            ),
            foregroundColor: HocalistPalette.text(
              context,
              accessibility.foregroundOr(Colors.white),
            ),
            minimumSize: Size(0, metrics.geometry(48)),
            padding: EdgeInsets.symmetric(
              horizontal: metrics.geometry(12),
              vertical: metrics.geometry(10),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                accessibility.radiusOr(metrics.geometry(99)),
              ),
            ),
          ),
          child: Text(
            'Create Free Account',
            textAlign: TextAlign.center,
            style: _text(
              context,
              size: 12,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        );
        return Container(
          padding: EdgeInsets.all(metrics.geometry(14)),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, _lavender),
            borderRadius: BorderRadius.circular(metrics.geometry(8)),
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          '$_approvedAssetRoot/ready-gift.png',
                          bundle: DefaultAssetBundle.of(context),
                          width: metrics.geometry(74),
                          height: metrics.geometry(74),
                        ),
                        SizedBox(width: metrics.geometry(10)),
                        copy,
                      ],
                    ),
                    SizedBox(height: metrics.geometry(10)),
                    action,
                  ],
                )
              : Row(
                  children: [
                    Image.asset(
                      '$_approvedAssetRoot/ready-gift.png',
                      bundle: DefaultAssetBundle.of(context),
                      width: metrics.geometry(70),
                      height: metrics.geometry(70),
                    ),
                    SizedBox(width: metrics.geometry(10)),
                    copy,
                    SizedBox(width: metrics.geometry(10)),
                    action,
                  ],
                ),
        );
      },
    );
  }
}

class _ApprovedBottomNav extends StatelessWidget {
  const _ApprovedBottomNav({required this.items, required this.selectedIndex});

  final List<_ApprovedNavItem> items;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Center(
      child: SizedBox(
        width: metrics.contentMaxWidth,
        child: Container(
          key: const ValueKey('approved-bottom-navigation'),
          constraints: BoxConstraints(minHeight: metrics.geometry(78)),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, Colors.white),
            border: Border(
              top: BorderSide(
                color: HocalistPalette.border(context, const Color(0xffedf0f8)),
                width: metrics.geometry(1),
              ),
            ),
          ),
          child: Row(
            children: [
              for (var index = 0; index < items.length; index++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: index == selectedIndex,
                    label: items[index].label,
                    child: InkWell(
                      key: ValueKey(
                        'approved-public-nav-${items[index].label.toLowerCase().replaceAll(' ', '-')}',
                      ),
                      onTap: items[index].onTap,
                      child: Container(
                        margin: metrics.geometryInsets(
                          const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                        ),
                        padding: EdgeInsets.symmetric(
                          vertical: metrics.geometry(6),
                        ),
                        decoration: BoxDecoration(
                          color: HocalistPalette.surface(
                            context,
                            index == selectedIndex ? _lavender : Colors.white,
                          ),
                          borderRadius: BorderRadius.circular(
                            metrics.geometry(8),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BuyerAssetIcon(
                              asset:
                                  '$_approvedAssetRoot/${items[index].asset}',
                              slotSize: metrics.geometry(28),
                            ),
                            SizedBox(height: metrics.geometry(3)),
                            Text(
                              items[index].label,
                              maxLines: metrics.accessibilityReflow ? 2 : 1,
                              textAlign: TextAlign.center,
                              style: _text(
                                context,
                                size: 11,
                                weight: index == selectedIndex
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: index == selectedIndex ? _blue : _muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The screenshot-approved navigation shared by every logged-out surface.
/// Keeping this public prevents public Hocatrends from falling back to the
/// older generic navigation component.
class ApprovedNoAccountBottomNavigation extends StatelessWidget {
  const ApprovedNoAccountBottomNavigation({
    required this.onHome,
    required this.onHocatrends,
    required this.onWinners,
    required this.onSignup,
    this.selectedIndex = 0,
    super.key,
  });

  final VoidCallback onHome;
  final VoidCallback onHocatrends;
  final VoidCallback onWinners;
  final VoidCallback onSignup;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return _ApprovedBottomNav(
      selectedIndex: selectedIndex,
      items: [
        _ApprovedNavItem('Home', 'nav-home.png', onHome),
        _ApprovedNavItem('Hocatrends', 'nav-hocatrends.png', onHocatrends),
        _ApprovedNavItem('Winners', 'nav-winners.png', onWinners),
        _ApprovedNavItem('Sign Up', 'nav-signup.png', onSignup),
      ],
    );
  }
}

class _ApprovedHomeBenefit {
  const _ApprovedHomeBenefit(this.asset, this.title, this.body);
  final String asset;
  final String title;
  final String body;
}

class _ApprovedFaq {
  const _ApprovedFaq(this.asset, this.question, this.answer);
  final String asset;
  final String question;
  final String answer;
}

class _ApprovedNavItem {
  const _ApprovedNavItem(this.label, this.asset, this.onTap);
  final String label;
  final String asset;
  final VoidCallback onTap;
}

ApprovedReplicaMetrics _replicaMetrics(BuildContext context) {
  return ApprovedReplicaScope.maybeOf(context) ??
      ApprovedReplicaMetrics.resolve(
        brightness: Theme.of(context).brightness,
        availableWidth: MediaQuery.sizeOf(context).width,
        textScaler: MediaQuery.textScalerOf(context),
      );
}

BoxDecoration _panelDecoration(BuildContext context) {
  final metrics = _replicaMetrics(context);
  return BoxDecoration(
    color: HocalistPalette.surface(context, Colors.white),
    borderRadius: BorderRadius.circular(metrics.geometry(8)),
    border: Border.all(
      color: HocalistPalette.border(context, const Color(0xffe8ebf5)),
      width: metrics.geometry(1),
    ),
    boxShadow: [
      BoxShadow(
        color: const Color(0x1000036c),
        blurRadius: metrics.geometry(14),
        offset: Offset(0, metrics.geometry(5)),
      ),
    ],
  );
}

/// Buyer-facing dashboard projection of one authoritative request.
@immutable
class BuyerRequestView {
  const BuyerRequestView({
    required this.requestId,
    required this.revision,
    required this.title,
    required this.budgetLabel,
    required this.statusLabel,
    this.acceptanceExpiresAt,
    this.createdAt,
    this.isActive = true,
    this.canViewOffers = true,
    this.purchaseOfferId,
  });

  factory BuyerRequestView.fromRequest(MarketplaceRequest request) {
    final draft = request.draft;
    return BuyerRequestView(
      requestId: request.id,
      purchaseOfferId: request.purchaseOfferId,
      revision: request.stamp.revision,
      createdAt: request.homeActivityAt ?? request.stamp.createdAt,
      isActive: request.status == RequestStatus.active,
      title: draft.title,
      budgetLabel: _formatBudget(draft.budget),
      statusLabel: switch (request.status) {
        RequestStatus.active => 'Active request',
        RequestStatus.draft => 'Draft request',
        RequestStatus.closed => 'Closed request',
        RequestStatus.expired => 'Expired request',
        RequestStatus.cancelled => 'Cancelled request',
      },
      acceptanceExpiresAt: request.acceptanceExpiresAt,
      canViewOffers: request.status == RequestStatus.active,
    );
  }

  final String requestId;
  final String? purchaseOfferId;
  final int revision;
  final String title;
  final String budgetLabel;
  final String statusLabel;
  final bool canViewOffers;

  /// Exclusive end of the request acceptance window, when the server supplied
  /// it. Shown as the authoritative countdown on the request card.
  final DateTime? acceptanceExpiresAt;
  final DateTime? createdAt;
  final bool isActive;

  /// Device-local "Offers close …" label, or null before the first acceptance.
  String? get windowLabel {
    final expires = acceptanceExpiresAt;
    if (expires == null) return null;
    final local = expires.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = local.hour;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    return 'Offers close ${months[local.month - 1]} ${local.day}, '
        '$displayHour:$minute $period';
  }

  static String _formatBudget(MoneyRange range) {
    String amount(Money money) {
      final units = money.minorUnits / 100;
      return units.truncateToDouble() == units
          ? units.toStringAsFixed(0)
          : units.toStringAsFixed(2);
    }

    if (range.isEmpty) return 'No budget set';
    final minimum = range.minimum;
    final maximum = range.maximum;
    if (minimum != null && maximum != null) {
      return '\$${amount(minimum)} - \$${amount(maximum)}';
    }
    if (minimum != null) return 'From \$${amount(minimum)}';
    return 'Up to \$${amount(maximum!)}';
  }
}

/// One safe inbox summary shown in the home Recent activity section. Only
/// server-authored title, kind, time and read state are projected; amounts and
/// review claims never enter this view.
@immutable
class ApprovedActivityView {
  const ApprovedActivityView({
    required this.id,
    required this.kind,
    required this.title,
    required this.timeLabel,
    this.summary = '',
    this.unread = false,
  });

  factory ApprovedActivityView.fromNotification(
    NotificationInboxItem item, {
    DateTime? now,
  }) {
    return ApprovedActivityView(
      id: item.id,
      kind: item.kind,
      title: item.title,
      summary: item.activitySummary,
      timeLabel: _relativeTime(item.createdAt, now ?? DateTime.now()),
      unread: item.isUnread,
    );
  }

  final String id;
  final String kind;
  final String title;
  final String timeLabel;
  final String summary;
  final bool unread;

  String get asset => switch (kind) {
    'new_offer' || 'new_message' => 'activity-chat.png',
    'meeting_update' => 'activity-check.png',
    'billing_update' => 'activity-reward.png',
    _ => 'activity-star.png',
  };

  static String _relativeTime(DateTime createdAt, DateTime now) {
    final local = createdAt.toLocal();
    final difference = now.difference(local);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    if (difference.inDays == 1) return 'Yesterday';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}';
  }
}

/// Buyer meeting-list route used when no single meeting detail is selected.
/// It keeps the approved Buyer meeting-card grammar instead of rendering the
/// Seller Meets page inside the Buyer flow.
class ApprovedBuyerMeetingsPage extends StatelessWidget {
  const ApprovedBuyerMeetingsPage({
    required this.onBack,
    required this.meetings,
    required this.loading,
    required this.error,
    this.onRefresh,
    this.onOpenMeeting,
    this.onReportPurchase,
    this.onLoadMore,
    super.key,
  });

  final VoidCallback onBack;
  final List<MeetingView> meetings;
  final bool loading;
  final String? error;
  final VoidCallback? onRefresh;
  final ValueChanged<MeetingView>? onOpenMeeting;
  final Future<bool> Function(MeetingView)? onReportPurchase;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HocalistPalette.surface(context, const Color(0xfffbfcff)),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 14, 0),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('approvedBuyerMeetingsBack'),
                    tooltip: 'Back',
                    onPressed: onBack,
                    icon: Icon(
                      Icons.arrow_back,
                      color: HocalistPalette.text(context, _navy),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text(
                      'Your meetings',
                      style: _text(
                        context,
                        size: 18,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const Key('approvedBuyerMeetingsList'),
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                children: [
                  if (loading && meetings.isEmpty)
                    const _ApprovedDashboardNotice(
                      key: Key('buyerMeetingsListLoading'),
                      message: 'Loading your meetings…',
                    )
                  else if (error != null && meetings.isEmpty)
                    _ApprovedDashboardNotice(
                      key: const Key('buyerMeetingsListError'),
                      message: error!,
                      onRetry: onRefresh,
                    )
                  else
                    HocalistSectionTabs(
                      accent: _blue,
                      underlined: true,
                      sections: {
                        for (final past in [false, true])
                          (past ? 'Past' : 'Upcoming'): [
                            _ApprovedRealMeetingsPanel(
                              meetings: meetings,
                              loading: loading,
                              error: error,
                              onRetry: onRefresh,
                              onOpen: onOpenMeeting,
                              limit: null,
                              past: past,
                              onReport: onReportPurchase,
                            ),
                          ],
                      },
                    ),
                  if (onLoadMore != null && !loading && error == null)
                    TextButton(onPressed: onLoadMore, child: const Text('Load more meetings')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ApprovedBuyerHomePage extends StatelessWidget {
  const ApprovedBuyerHomePage({
    required this.name,
    this.avatarMediaId,
    required this.requestTitle,
    required this.requestPosted,
    required this.onCreate,
    required this.onRequestDetails,
    required this.onOffers,
    required this.onRecentActivity,
    required this.onWallet,
    this.onOpenOffers,
    this.meetingConfirmed = false,
    this.onMeetingDetails,
    this.onNotifications,
    this.onHome,
    this.onTrends,
    this.onOffersTab,
    this.onChats,
    this.onMore,
    this.realRequests,
    this.requestsLoading = false,
    this.requestsError,
    this.onRefreshRequests,
    this.onOpenRequest,
    this.onCloseFromHome,
    this.loadRealRewards,
    this.realMeetings,
    this.meetingsLoading = false,
    this.meetingsError,
    this.onRefreshMeetings,
    this.onOpenMeeting,
    this.onOpenPinMeeting,
    this.onShowTodayPurchasePin,
    this.onManageTodayMeetup,
    this.onShareTodayMeetup,
    this.loadTodayMeetupVehicle,
    this.homeOffers = const [],
    this.homeOffersReady = false,
    this.unreadOfferIds = const {},
    this.onDismissRequestTip,
    this.negotiationsLoading = false,
    this.negotiationsError,
    this.onRefreshNegotiations,
    this.onOpenNegotiation,
    this.onAcceptNegotiation,
    this.onNegotiationOptions,
    this.loadDealSeller,
    this.presentHomeOffer,
    this.onMeetingDirections,
    this.onMeetingMessage,
    this.onMeetingCall,
    this.realActivity,
    this.activityLoading = false,
    this.activityError,
    this.onRefreshActivity,
    this.onOpenActivity,
    this.onRefresh,
    super.key,
  });

  final String name;
  final String? avatarMediaId;
  final String requestTitle;
  final bool requestPosted;
  final VoidCallback onCreate;
  final VoidCallback onRequestDetails;
  final VoidCallback onOffers;
  final VoidCallback onRecentActivity;
  final VoidCallback onWallet;

  /// Opens the offers route scoped to the tapped real request. Prototype mode
  /// keeps the shared [onOffers] navigation.
  final ValueChanged<BuyerRequestView>? onOpenOffers;
  final bool meetingConfirmed;
  final VoidCallback? onMeetingDetails;
  final VoidCallback? onNotifications;
  final VoidCallback? onHome;
  final VoidCallback? onTrends;
  final VoidCallback? onOffersTab;
  final VoidCallback? onChats;
  final VoidCallback? onMore;

  /// Real buyer requests for the "My requests" section. Null keeps the
  /// approved prototype card.
  final List<BuyerRequestView>? realRequests;
  final bool requestsLoading;
  final String? requestsError;
  final VoidCallback? onRefreshRequests;
  final ValueChanged<BuyerRequestView>? onOpenRequest;
  final ValueChanged<BuyerRequestView>? onCloseFromHome;

  /// When set, dashboard reward cards use the authenticated ledger instead of
  /// the approved prototype figures.
  final Future<Map<String, dynamic>> Function()? loadRealRewards;
  final List<MeetingView>? realMeetings;
  final bool meetingsLoading;
  final String? meetingsError;
  final VoidCallback? onRefreshMeetings;
  final ValueChanged<MeetingView>? onOpenMeeting;
  final ValueChanged<MeetingView>? onOpenPinMeeting;
  final ValueChanged<MeetingView>? onShowTodayPurchasePin;
  final void Function(MeetingView, String, BuyerMeetupChange)? onManageTodayMeetup;
  final ValueChanged<MeetingView>? onShareTodayMeetup;
  final Future<Map<String, dynamic>?> Function(MeetingView)? loadTodayMeetupVehicle;
  final List<Offer> homeOffers;
  final bool homeOffersReady;
  final Set<String> unreadOfferIds;
  final VoidCallback? onDismissRequestTip;
  final bool negotiationsLoading;
  final String? negotiationsError;
  final VoidCallback? onRefreshNegotiations;
  final ValueChanged<Offer>? onOpenNegotiation;
  final ValueChanged<Offer>? onAcceptNegotiation, onNegotiationOptions;
  final BuyerDealSellerLoader? loadDealSeller;
  final BuyerOfferView Function(Offer)? presentHomeOffer;
  final ValueChanged<MeetingView>? onMeetingDirections, onMeetingMessage, onMeetingCall;

  /// Real inbox summaries for the home Recent activity section. Null keeps the
  /// approved prototype activity card.
  final List<ApprovedActivityView>? realActivity;
  final bool activityLoading;
  final String? activityError;
  final VoidCallback? onRefreshActivity;
  final ValueChanged<ApprovedActivityView>? onOpenActivity;
  final Future<void> Function()? onRefresh;

  void _openRequestPin(BuildContext context, BuyerRequestView request) {
    final matches = (realMeetings ?? const <MeetingView>[])
        .where((meeting) => meeting.requestId == request.requestId && !meeting.isCancelled)
        .toList();
    final selected = matches.where((meeting) => request.purchaseOfferId != null
        ? meeting.offerId == request.purchaseOfferId
        : meeting.purchaseSelected).toList();
    if (request.purchaseOfferId == null && selected.isEmpty) {
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheet) => _ApprovedBuyerFlowSheet(
          icon: Icons.password_rounded,
          title: 'Purchase PIN',
          subtitle: 'Choose a seller to access the purchase PIN.',
          onClose: () => Navigator.pop(sheet),
          children: const [],
        ),
      );
      return;
    }
    final open = onOpenPinMeeting ?? onOpenMeeting;
    if (selected.length == 1 && open != null) {
      open(selected.single);
    } else {
      onMeetingDetails?.call();
    }
  }

  bool get usesRealRequests => realRequests != null;

  bool get usesRealData =>
      realRequests != null ||
      realMeetings != null ||
      realActivity != null ||
      loadRealRewards != null;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, viewport) {
        final metrics = ApprovedReplicaMetrics.resolve(
          brightness: Theme.of(context).brightness,
          availableWidth: viewport.maxWidth,
          textScaler: MediaQuery.textScalerOf(context),
        );
        final submitted = <String, List<Offer>>{};
        for (final offer in homeOffers) {
          if (offer.status == OfferStatus.submitted) {
            (submitted[offer.requestId] ??= []).add(offer);
          }
        }
        int unreadFor(String id) =>
            submitted[id]?.where((offer) => unreadOfferIds.contains(offer.id)).length ?? 0;
        Set<String>? submittedIds(BuyerRequestView request) {
          if (!request.isActive || !homeOffersReady ||
              negotiationsError != null) {
            return null;
          }
          return {
            for (final offer in submitted[request.requestId] ?? const <Offer>[])
              offer.id,
          };
        }

        ({String detail, String? offerCount}) requestMeta(
          BuyerRequestView request,
        ) {
          if (request.isActive && homeOffersReady && negotiationsError == null) {
            final offers = submitted[request.requestId] ?? const <Offer>[];
            if (offers.isEmpty && request.purchaseOfferId == null &&
                !homeOffers.any((offer) => offer.requestId == request.requestId &&
                    offer.status == OfferStatus.selected)) {
              return (detail: 'Waiting for offers', offerCount: null);
            }
            if (offers.isNotEmpty) {
              final unread = unreadFor(request.requestId);
              final count = unread > 0 ? unread : offers.length;
              final latest = offers.reduce((a, b) =>
                  b.stamp.updatedAt.isAfter(a.stamp.updatedAt) ? b : a);
              return (
                offerCount: '$count${unread > 0 ? ' new' : ''} ${count == 1 ? 'offer' : 'offers'}',
                detail: ' · Latest offer ${BuyerOfferView.fromOffer(latest).priceLabel}',
              );
            }
          }
          return (
            detail: [
              request.statusLabel,
              request.budgetLabel,
              if (request.windowLabel != null) request.windowLabel!,
            ].join(' · '),
            offerCount: null,
          );
        }
        final today = todayConfirmedMeetup(realMeetings ?? const [], DateTime.now());
        final todayPin =
            onShowTodayPurchasePin ?? onOpenPinMeeting ?? onOpenMeeting;
        final todayOffer = today == null ? null : homeOffers.where((offer) =>
          offer.id == today.offerId && offer.requestId == today.requestId).firstOrNull;
        final requests = realRequests == null
            ? null
            : (List<BuyerRequestView>.of(realRequests!)..sort((a, b) {
                final aHasNew = unreadFor(a.requestId) > 0;
                final bHasNew = unreadFor(b.requestId) > 0;
                if (aHasNew != bHasNew) return aHasNew ? -1 : 1;
                final createdOrder = (b.createdAt ?? DateTime(1970)).compareTo(
                  a.createdAt ?? DateTime(1970),
                );
                return createdOrder != 0
                    ? createdOrder
                    : a.requestId.compareTo(b.requestId);
              }));
        return ApprovedReplicaScope(
          metrics: metrics,
          child: Material(
            color: HocalistPalette.surface(context, const Color(0xfffbfcff)),
            child: SafeArea(
              child: _ApprovedBuyerHomeLayout(
                onRefresh: onRefresh,
                metrics: metrics,
                welcome: Padding(
                  key: const ValueKey('approved-buyer-fixed-welcome'),
                  padding: metrics.geometryInsets(
                    const EdgeInsets.fromLTRB(18, 8, 18, 0),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: metrics.innerContentMaxWidth(
                          referenceHorizontalInset: 18,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ApprovedHeader(
                            buyerMode: true,
                            onNotifications: onNotifications ?? () {},
                          ),
                          SizedBox(height: metrics.geometry(6)),
                          _ApprovedDashboardHero(
                            name: name,
                            avatarMediaId: avatarMediaId,
                          ),
                          SizedBox(height: metrics.geometry(10)),
                        ],
                      ),
                    ),
                  ),
                ),
                content: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: metrics.innerContentMaxWidth(
                        referenceHorizontalInset: 18,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (loadRealRewards != null)
                          _ApprovedRealRewardCards(
                            load: loadRealRewards!,
                            onTap: onWallet,
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final stacked = metrics.accessibilityReflow;
                              final cards = [
                                _ApprovedRewardCard(
                                  onTap: onWallet,
                                  alignActionToBottom: !stacked,
                                ),
                                const _ApprovedPendingCard(),
                              ];
                              if (stacked) {
                                return Column(
                                  children: [
                                    cards[0],
                                    SizedBox(height: metrics.geometry(10)),
                                    cards[1],
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: cards[0]),
                                  SizedBox(width: metrics.geometry(8)),
                                  Expanded(child: cards[1]),
                                ],
                              );
                            },
                          ),
                        SizedBox(height: metrics.geometry(10)),
                        _ApprovedPostRequest(onTap: onCreate),
                        if (realMeetings != null) ...[
                          SizedBox(height: metrics.geometry(8)),
                          if (today != null && todayPin != null)
                            TodayMeetupCard(
                              key: ValueKey(today.meetingId),
                              meeting: today,
                              requestTitle: requests
                                  ?.where((r) => r.requestId == today.requestId)
                                  .firstOrNull?.title,
                              counterpartName:
                                  todayOffer?.sellerDisplayName ?? 'Your seller',
                              counterpartProfileId: todayOffer?.sellerProfileId,
                              loadCounterpart: loadDealSeller,
                              onPin: () => todayPin(today),
                              onShare: onShareTodayMeetup == null ? null : () => onShareTodayMeetup!(today),
                              loadVehicle: loadTodayMeetupVehicle == null ? null : () => loadTodayMeetupVehicle!(today),
                              onManage: onManageTodayMeetup == null
                                  ? null
                                  : (change) => onManageTodayMeetup!(
                                      today,
                                      todayOffer?.sellerDisplayName ?? 'Your seller',
                                      change,
                                    ),
                              onDirections: onMeetingDirections == null
                                  ? null
                                  : () => onMeetingDirections!(today),
                              onCall: onMeetingCall == null
                                  ? null
                                  : () => onMeetingCall!(today),
                              onChat: onMeetingMessage == null
                                  ? null
                                  : () => onMeetingMessage!(today),
                            )
                          else
                            LockedTodayMeetupCard(
                              loading: meetingsLoading,
                              unavailable: meetingsError != null,
                            ),
                        ],
                        if (requestPosted || usesRealRequests) ...[
                          SizedBox(height: metrics.geometry(10)),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'My requests',
                                  style: _text(
                                    context,
                                    size: 14,
                                    weight: FontWeight.w800,
                                    color: _navy,
                                  ),
                                ),
                              ),
                              if (usesRealRequests && requests!.isNotEmpty)
                                _BuyerHomeSectionLink(
                                  onPressed: () => showModalBottomSheet<void>(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    builder: (sheetContext) => BuyerModalSheet(
                                      title: 'My requests',
                                      icon: Icons.assignment_outlined,
                                      onClose: () => Navigator.pop(sheetContext),
                                      child: Column(
                                        children: [
                                            for (final request in requests) ...[
                                              _ApprovedActiveRequest(
                                                key: ValueKey(request.requestId),
                                                title: request.title,
                                                onClose: request.isActive && onCloseFromHome != null ? () {
                                                  Navigator.pop(sheetContext);
                                                  onCloseFromHome!(request);
                                                } : null,
                                                showOffers:
                                                    request.canViewOffers,
                                                onPin: () {
                                                  Navigator.pop(sheetContext);
                                                  _openRequestPin(context, request);
                                                },
                                                metadata: requestMeta(request),
                                                hasNewOffers: unreadFor(request.requestId) > 0,
                                                onDetails: () {
                                                  Navigator.pop(sheetContext);
                                                  onOpenRequest?.call(request);
                                                },
                                                onOffers: () {
                                                  Navigator.pop(sheetContext);
                                                  onOpenOffers?.call(request);
                                                },
                                              ),
                                              const SizedBox(height: 8),
                                            ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: metrics.geometry(6)),
                          if (usesRealRequests) ...[
                            if (requestsLoading)
                              const _ApprovedDashboardNotice(
                                key: Key('buyerRequestsLoading'),
                                message: 'Loading your requests…',
                              )
                            else if (requestsError != null)
                              _ApprovedDashboardNotice(
                                key: const Key('buyerRequestsError'),
                                message: requestsError!,
                                onRetry: onRefreshRequests,
                              )
                            else if (requests!.isEmpty)
                              _ApprovedEmptySectionCard(
                                key: const Key('buyerRequestsEmpty'),
                                asset: 'dashboard-clipboard.png',
                                title: 'No active requests yet',
                                body:
                                    'Post a request to receive seller offers. '
                                    'Your requests appear here with their status '
                                    'and budget.',
                                actionLabel: 'Post a request',
                                onAction: onCreate,
                              )
                            else
                              for (final request in requests.take(4)) ...[
                                _ApprovedActiveRequest(
                                  key: ValueKey(request.requestId),
                                  title: request.title,
                                  onClose: request.isActive && onCloseFromHome != null ? () => onCloseFromHome!(request) : null,
                                  showOffers: request.canViewOffers,
                                  onPin: () => _openRequestPin(context, request),
                                  metadata: requestMeta(request),
                                  submittedOfferIds: submittedIds(request),
                                  hasNewOffers: unreadFor(request.requestId) > 0,
                                  onDetails: () => onOpenRequest?.call(request),
                                  onOffers: () {
                                    final open = onOpenOffers;
                                    if (open != null) {
                                      open(request);
                                    } else {
                                      onOffers();
                                    }
                                  },
                                ),
                                SizedBox(height: metrics.geometry(8)),
                              ],
                          ] else
                            _ApprovedActiveRequest(
                              title: requestTitle,
                              onDetails: onRequestDetails,
                              onOffers: onOffers,
                            ),
                          if (requests?.isNotEmpty == true && onDismissRequestTip != null)
                            Row(children: [
                              const Icon(Icons.info_outline, size: 16),
                              const SizedBox(width: 6),
                              const Expanded(child: Text('Hold for options. Swipe left for the PIN.')),
                              IconButton(
                                tooltip: 'Dismiss request tip',
                                onPressed: onDismissRequestTip,
                                icon: const Icon(Icons.close, size: 17),
                              ),
                            ]),
                        ],
                        SizedBox(height: metrics.geometry(8)),
                        _BuyerNegotiationsPanel(
                          offers: homeOffers,
                          meetings: realMeetings ?? const [],
                          loading: negotiationsLoading,
                          error: negotiationsError,
                          onRetry: onRefreshNegotiations,
                          onOpen: onOpenNegotiation,
                          onAccept: onAcceptNegotiation,
                          onOptions: onNegotiationOptions,
                          loadSeller: loadDealSeller,
                          presentOffer: presentHomeOffer,
                          onViewAll: onChats,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Upcoming meetings',
                                style: _text(
                                  context,
                                  size: 14,
                                  weight: FontWeight.w800,
                                  color: _navy,
                                ),
                              ),
                            ),
                            _BuyerHomeSectionLink(onPressed: onMeetingDetails),
                          ],
                        ),
                        if (realMeetings != null)
                          _ApprovedRealMeetingsPanel(
                            meetings: realMeetings!,
                            loading: meetingsLoading,
                            error: meetingsError,
                            onRetry: onRefreshMeetings,
                            onOpen: onOpenMeeting,
                            homeOffers: homeOffers,
                            loadSeller: loadDealSeller,
                            onMessage: onMeetingMessage,
                            onManage: onManageTodayMeetup,
                          )
                        else
                          _ApprovedUpcomingMeetingsPanel(
                            onTap: onMeetingDetails ?? onRecentActivity,
                            meetingConfirmed: meetingConfirmed,
                          ),
                        SizedBox(height: metrics.geometry(12)),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Recent activity',
                                style: _text(
                                  context,
                                  size: 14,
                                  weight: FontWeight.w800,
                                  color: _navy,
                                ),
                              ),
                            ),
                            _BuyerHomeSectionLink(onPressed: onRecentActivity),
                          ],
                        ),
                        SizedBox(height: metrics.geometry(6)),
                        if (realActivity != null)
                          _ApprovedRealActivityPanel(
                            items: realActivity!,
                            loading: activityLoading,
                            error: activityError,
                            onRetry: onRefreshActivity,
                            onOpen: onRecentActivity,
                            onOpenItem: onOpenActivity,
                          )
                        else if (usesRealData)
                          const _ApprovedEmptySectionCard(
                            key: Key('buyerActivityUnavailable'),
                            asset: 'activity-star.png',
                            title: 'Activity unavailable',
                            body:
                                'Recent offer, meeting and account updates '
                                'could not be loaded. Open the inbox to retry.',
                          )
                        else
                          _ApprovedActivityPanel(onTap: onRecentActivity),
                        SizedBox(height: metrics.geometry(12)),
                        const _ApprovedKeepEarningBanner(),
                      ],
                    ),
                  ),
                ),
                navigation: BuyerBottomNavigation(
                  selected: ApprovedBuyerNavSelection.home,
                  accentColor: _blue,
                  callbacks: ApprovedBuyerNavigation(
                    onHome: onHome ?? () {},
                    onHocatrends: onTrends ?? () {},
                    onOffers: onOffersTab ?? onOffers,
                    onChats: onChats ?? () {},
                    onMore: onMore ?? () {},
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ApprovedBuyerHomeLayout extends StatelessWidget {
  const _ApprovedBuyerHomeLayout({
    required this.metrics,
    this.onRefresh,
    required this.welcome,
    required this.content,
    required this.navigation,
  });

  final ApprovedReplicaMetrics metrics;
  final Future<void> Function()? onRefresh;
  Widget _refresh(Widget child) => onRefresh == null
      ? child
      : PullRefreshAction(onRefresh: onRefresh!, child: child);
  final Widget welcome;
  final Widget content;
  final Widget navigation;

  @override
  Widget build(BuildContext context) {
    if (metrics.accessibilityReflow) {
      return _refresh(
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                key: const ValueKey('approved-buyer-home-accessibility-scroll'),
                child: Column(
                  children: [
                    welcome,
                    Padding(
                      padding: metrics.geometryInsets(
                        const EdgeInsets.fromLTRB(18, 0, 18, 24),
                      ),
                      child: content,
                    ),
                  ],
                ),
              ),
            ),
            navigation,
          ],
        ),
      );
    }

    return _refresh(
      Column(
        children: [
          welcome,
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: metrics.geometryInsets(
                const EdgeInsets.fromLTRB(18, 0, 18, 24),
              ),
              child: content,
            ),
          ),
          navigation,
        ],
      ),
    );
  }
}

/// Upgraded rewards destination reached from the approved buyer dashboard.
/// It deliberately avoids the legacy ScreenBlock/MetricRow surface family.
class ApprovedBuyerRewardsDetailPage extends StatelessWidget {
  const ApprovedBuyerRewardsDetailPage({
    required this.onBack,
    required this.onDealHistory,
    this.onWithdraw,
    this.heading = 'Rewards',
    this.subheading = 'Your earned buyer rewards.',
    this.realContent,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onDealHistory;
  final VoidCallback? onWithdraw;
  final Widget? realContent;
  final String heading, subheading;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    if (realContent != null) {
      return ApprovedReplicaScope(
        metrics: metrics,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ApprovedDetailHeading(
              title: heading,
              subtitle: subheading,
              onBack: onBack,
            ),
            SizedBox(height: metrics.spacing(16)),
            realContent!,
          ],
        ),
      );
    }
    return ApprovedReplicaScope(
      metrics: metrics,
      child: Column(
        key: const ValueKey('approved-rewards-detail-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Rewards',
            subtitle: 'Track your earned rewards and withdrawal requests.',
            onBack: onBack,
          ),
          SizedBox(height: metrics.spacing(16)),
          Container(
            padding: metrics.geometryInsets(const EdgeInsets.all(18)),
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, _lavender),
              borderRadius: BorderRadius.circular(metrics.geometry(18)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total rewards earned',
                        style: _text(
                          context,
                          size: 13,
                          weight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                      SizedBox(height: metrics.geometry(6)),
                      Text(
                        '\$128.45',
                        style: _text(
                          context,
                          size: 31,
                          weight: FontWeight.w800,
                          color: _blue,
                        ),
                      ),
                      SizedBox(height: metrics.geometry(5)),
                      Text(
                        'From 42 completed purchases',
                        style: _text(context, size: 11.5, color: _muted),
                      ),
                    ],
                  ),
                ),
                BuyerAssetIconSurface(
                  asset: '$_approvedAssetRoot/dashboard-trophy-glyph.png',
                  surfaceSize: metrics.artSize(74),
                  iconSize: metrics.artSize(42),
                  backgroundColor: HocalistPalette.surface(
                    context,
                    const Color(0xffe9e4ff),
                  ),
                  shape: BuyerIconSurfaceShape.circle,
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(12)),
          Row(
            children: [
              Expanded(
                child: _ApprovedRewardMetric(
                  asset: 'dashboard-calendar.png',
                  label: 'Pending',
                  value: '\$24.80',
                ),
              ),
              SizedBox(width: metrics.spacing(10)),
              const Expanded(
                child: _ApprovedRewardMetric(
                  asset: 'ready-gift.png',
                  label: 'Until payout',
                  value: '\$0.20',
                ),
              ),
            ],
          ),
          SizedBox(height: metrics.spacing(12)),
          _ApprovedDetailSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Withdrawal minimum',
                        style: _text(
                          context,
                          size: 14,
                          weight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                    ),
                    Text(
                      'May 20, 2025',
                      style: _text(
                        context,
                        size: 11,
                        weight: FontWeight.w700,
                        color: _blue,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: metrics.geometry(12)),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: .992,
                    minHeight: 9,
                    backgroundColor: HocalistPalette.surface(
                      context,
                      _lavender,
                    ),
                    valueColor: AlwaysStoppedAnimation<Color>(_blue),
                  ),
                ),
                SizedBox(height: metrics.geometry(8)),
                Text(
                  '\$24.80 of \$25.00 ready',
                  style: _text(
                    context,
                    size: 11.5,
                    weight: FontWeight.w700,
                    color: _navy,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(16)),
          Text(
            'Payout destination',
            style: _text(
              context,
              size: 16,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(8)),
          _ApprovedDetailSurface(
            child: InkWell(
              key: const Key('approved-rewards-payout-destination'),
              onTap: onWithdraw,
              borderRadius: BorderRadius.circular(metrics.geometry(12)),
              child: Padding(
                padding: metrics.geometryInsets(
                  const EdgeInsets.symmetric(vertical: 4),
                ),
                child: Row(
                  children: [
                    Container(
                      width: metrics.artSize(38),
                      height: metrics.artSize(38),
                      decoration: BoxDecoration(
                        color: HocalistPalette.surface(context, _lavender),
                        shape: BoxShape.circle,
                      ),
                      child: BuyerGlyphIcon(
                        icon: Icons.account_balance_outlined,
                        slotSize: metrics.artSize(38),
                        glyphSize: metrics.artSize(20),
                        color: HocalistPalette.text(context, _blue),
                      ),
                    ),
                    SizedBox(width: metrics.geometry(10)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add or manage payout method',
                            style: _text(
                              context,
                              size: 12.5,
                              weight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: metrics.geometry(2)),
                          Text(
                            'Choose where eligible rewards will be sent.',
                            style: _text(context, size: 10.5, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    BuyerGlyphIcon(
                      icon: Icons.chevron_right,
                      slotSize: metrics.artSize(24),
                      glyphSize: metrics.artSize(20),
                      color: HocalistPalette.text(context, _muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: metrics.spacing(16)),
          Text(
            'Payout history',
            style: _text(
              context,
              size: 16,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(8)),
          _ApprovedDetailSurface(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                _ApprovedRewardActivityRow(
                  asset: 'dashboard-calendar.png',
                  title: 'Next reward payout',
                  subtitle: 'May 20, 2025 • Pending',
                  value: '\$24.80',
                  valueColor: _blue,
                ),
                Divider(height: 1, color: _line),
                _ApprovedRewardActivityRow(
                  asset: 'ready-gift.png',
                  title: 'Reward payout',
                  subtitle: 'Apr 20, 2025 • Sent',
                  value: '\$42.15',
                  valueColor: _navy,
                ),
                Divider(height: 1, color: _line),
                _ApprovedRewardActivityRow(
                  asset: 'ready-gift.png',
                  title: 'Reward payout',
                  subtitle: 'Mar 20, 2025 • Sent',
                  value: '\$31.20',
                  valueColor: _navy,
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(16)),
          BuyerPrimaryButton(
            key: const ValueKey('approved-rewards-withdraw-button'),
            label: 'Manage payout & withdraw',
            onPressed: onWithdraw,
          ),
          SizedBox(height: metrics.spacing(10)),
          BuyerSecondaryButton(
            key: const ValueKey('approved-rewards-history-button'),
            label: 'View buyer deal history',
            onPressed: onDealHistory,
          ),
          SizedBox(height: metrics.spacing(12)),
          _ApprovedDetailSurface(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BuyerGlyphIcon(
                  icon: Icons.info_outline_rounded,
                  slotSize: 24,
                  glyphSize: 20,
                  color: HocalistPalette.text(context, _blue),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Reward payouts are separate from item payment. Buyers and sellers still complete item payment offline.',
                    style: BuyerTypography.style(
                      context,
                      metrics,
                      BuyerTextRole.secondaryBody,
                      color: _muted,
                      height: 1.4,
                    ).copyWith(fontSize: metrics.fontSize(11)),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(16)),
          Text(
            'Reward activity',
            style: _text(
              context,
              size: 16,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(8)),
          _ApprovedDetailSurface(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                _ApprovedRewardActivityRow(
                  asset: 'dashboard-clipboard.png',
                  title: 'iPad Air purchase',
                  subtitle: 'Pending review',
                  value: '+\$0.40',
                ),
                Divider(height: 1, color: _line),
                _ApprovedRewardActivityRow(
                  asset: 'dashboard-trophy.png',
                  title: 'Samsung TV purchase',
                  subtitle: 'Reward earned',
                  value: '+\$3.20',
                ),
                Divider(height: 1, color: _line),
                _ApprovedRewardActivityRow(
                  asset: 'dashboard-clipboard.png',
                  title: 'MacBook Air purchase',
                  subtitle: 'Reward earned',
                  value: '+\$6.40',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Real-mode binding for the approved Buyer rewards sections.
///
/// The approved hero, pending/until-payout metrics, next-payout progress,
/// reward activity, payout destination and payout history sections are
/// preserved. Every amount comes from `commercial_reward_wallet` and
/// `withdrawal_status`; a missing ledger or policy renders a designed
/// loading/unavailable state instead of a fabricated value.
class ApprovedBuyerRewardsRealSections extends StatefulWidget {
  const ApprovedBuyerRewardsRealSections({
    this.load,
    this.loadWithdrawals,
    this.payoutSetup,
    this.previewBalanceMinor,
    this.onWithdraw,
    this.openWithdrawal,
    this.onDealHistory,
    super.key,
  });

  final Widget? payoutSetup;
  final int? previewBalanceMinor;
  final Future<RewardWalletView> Function()? load;
  final Future<WithdrawalStatusView> Function()? loadWithdrawals;
  final VoidCallback? onWithdraw;
  final Future<bool?> Function(BuildContext)? openWithdrawal;
  final VoidCallback? onDealHistory;

  @override
  State<ApprovedBuyerRewardsRealSections> createState() =>
      _ApprovedBuyerRewardsRealSectionsState();
}

class _ApprovedBuyerRewardsRealSectionsState
    extends State<ApprovedBuyerRewardsRealSections> {
  RewardWalletView? _wallet;
  WithdrawalStatusView? _withdrawals;
  Timer? _payoutRefresh;
  bool _busy = true;
  bool _withdrawalsBusy = false;
  String? _error;
  String? _withdrawalsError;
  int _generation = 0;

  static String _usd(int cents) =>
      '\$${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

  static String _date(DateTime value) {
    final date = value.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '${months[date.month - 1]} ${date.day}, ${date.year} · $hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'} ${date.timeZoneName}';
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _payoutRefresh?.cancel();
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    _payoutRefresh?.cancel();
    final run = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
      _withdrawalsError = null;
    });
    final load = widget.load;
    if (load == null) {
      if (mounted && run == _generation) setState(() => _busy = false);
      // The withdrawal read is independent of the rewards wallet, so payout
      // history can still load while the wallet is unavailable.
      await _loadWithdrawals(run);
      return;
    }
    try {
      final value = await load();
      if (!mounted || run != _generation) return;
      setState(() => _wallet = value);
    } catch (_) {
      if (mounted && run == _generation) {
        setState(() => _error = 'Rewards could not be loaded. Please retry.');
      }
    } finally {
      if (mounted && run == _generation) setState(() => _busy = false);
    }
    await _loadWithdrawals(run);
  }

  Future<void> _loadWithdrawals(int run, {bool background = false}) async {
    final load = widget.loadWithdrawals;
    if (load == null) return;
    if (mounted && run == _generation) {
      setState(() {
        _withdrawalsBusy = !background;
        _withdrawalsError = null;
      });
    }
    try {
      final value = await load();
      if (!mounted || run != _generation) return;
      final previouslyProcessing = _withdrawals?.requests
          .where((row) => row.status == 'processing').map((row) => row.id).toSet();
      setState(() => _withdrawals = value);
      if (background && value.requests.any((row) =>
          row.status != 'processing' && (previouslyProcessing?.contains(row.id) ?? false))) {
        await _load();
        return;
      }
    } catch (_) {
      if (mounted && run == _generation) {
        setState(
          () => _withdrawalsError = 'Payout history could not be loaded.',
        );
      }
    } finally {
      if (mounted && run == _generation) {
        setState(() => _withdrawalsBusy = false);
        if (_withdrawals?.requests.any((row) => row.status == 'processing') == true) {
          _payoutRefresh?.cancel();
          _payoutRefresh = Timer(const Duration(seconds: 20), () => _loadWithdrawals(run, background: true));
        }
      }
    }
  }

  bool get _walletFailed => _wallet == null && !_busy && _error != null;

  @override
  Widget build(BuildContext context) {
    final wallet = _wallet;
    final status = _withdrawals;
    final minimum = status?.minimumMinor ?? wallet?.withdrawal.minimumMinor;
    final available = widget.previewBalanceMinor ?? status?.availableMinor ?? wallet?.availableMinor;
    final canWithdraw = wallet != null && !_busy && !_walletFailed && !_withdrawalsBusy &&
        (widget.loadWithdrawals == null || (status != null && _withdrawalsError == null)) &&
        minimum != null && minimum > 0 && available != null && available >= minimum &&
        (widget.previewBalanceMinor ?? wallet.availableMinor) >= minimum;
    final metrics = _replicaMetrics(context);
    return Column(
      key: const ValueKey('approved-rewards-real-sections'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.previewBalanceMinor != null)
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Test balance · preview only')),
        _hero(wallet, metrics),
        SizedBox(height: metrics.spacing(12)),
        _metricsRow(wallet, metrics),
        Align(alignment: Alignment.centerRight, child: TextButton(
          onPressed: () => showMoneyHelp(context, title: 'Rewards and withdrawals', answers: {
            'When can I withdraw a reward?': 'An eligible purchase must be confirmed with the request PIN and the related seller fees collected. Only the available balance can be withdrawn.',
            if (minimum != null) 'How much can I withdraw?': 'The minimum withdrawal is ${_usd(minimum)}. You can request up to your available balance.',
            if (status?.feeMinor != null || wallet?.withdrawal.feeMinor != null)
              'What goes to my bank?': 'The payout fee is ${_usd(status?.feeMinor ?? wallet!.withdrawal.feeMinor!)}. Review the amount after the fee before you confirm.',
            'Where can I track it?': 'Open payout history in Buyer Rewards to check the status of your withdrawal.',
          }), child: const Text('How rewards and withdrawals work'))),

        if (wallet?.estimatedMinor != null) ...[
          SizedBox(height: metrics.spacing(8)),
          Text(
            'Pending estimates cannot be withdrawn. Eligible contributions '
            'become earned after a PIN-confirmed purchase and fee collection. '
            'Estimates expire if no purchase is confirmed.',
            key: const ValueKey('approved-rewards-estimate-explanation'),
            style: _text(context, size: 11.5, color: _muted),
          ),
        ],
        SizedBox(height: metrics.spacing(12)),
        _nextPayoutSection(wallet, metrics),
        SizedBox(height: metrics.spacing(16)),
        _sectionHeading('Payout destination'),
        SizedBox(height: metrics.geometry(8)),
        widget.payoutSetup ?? _payoutDestinationSection(wallet, metrics),
        SizedBox(height: metrics.spacing(16)),
        _sectionHeading('Payout history'),
        SizedBox(height: metrics.geometry(8)),
        _ApprovedDetailSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: _payoutHistory(wallet, metrics),
        ),
        SizedBox(height: metrics.spacing(16)),
        BuyerPrimaryButton(
          key: const ValueKey('approved-rewards-withdraw-button'),
          label: widget.payoutSetup == null ? 'Manage payout & withdraw' : 'Withdraw rewards',
          onPressed: !canWithdraw ? null : widget.openWithdrawal == null ? widget.onWithdraw : () async {
            final submitted = await widget.openWithdrawal!(context);
            if (mounted && submitted == true) await _load();
          },
        ),
        SizedBox(height: metrics.spacing(10)),
        BuyerSecondaryButton(
          key: const ValueKey('approved-rewards-history-button'),
          label: 'View buyer deal history',
          onPressed: widget.onDealHistory,
        ),
        SizedBox(height: metrics.spacing(12)),
        _rewardPaymentNotice(metrics),
        SizedBox(height: metrics.spacing(16)),
        _sectionHeading('Reward activity'),
        SizedBox(height: metrics.geometry(8)),
        _activitySection(wallet, metrics),
      ],
    );
  }

  Widget _sectionHeading(String title) => Text(
    title,
    style: _text(context, size: 16, weight: FontWeight.w800, color: _navy),
  );

  Widget _heroLabel() => Text(
    'Total rewards earned',
    style: _text(context, size: 13, weight: FontWeight.w800, color: _navy),
  );

  /// Approved hero. Non-ready states show the designed placeholder ('—') and
  /// never a fabricated or prototype amount; the trophy artwork is preserved.
  Widget _hero(RewardWalletView? wallet, ApprovedReplicaMetrics metrics) {
    final Widget body;
    if (wallet != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heroLabel(),
          SizedBox(height: metrics.geometry(6)),
          Text(
            _usd(widget.previewBalanceMinor ?? wallet.earnedMinor),
            key: const ValueKey('approved-rewards-earned'),
            style: _text(
              context,
              size: 31,
              weight: FontWeight.w800,
              color: _blue,
            ),
          ),
        ],
      );
    } else if (_busy) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heroLabel(),
          SizedBox(height: metrics.geometry(6)),
          Text(
            '—',
            style: _text(
              context,
              size: 31,
              weight: FontWeight.w800,
              color: _blue,
            ),
          ),
          SizedBox(height: metrics.geometry(5)),
          Text(
            'Updating your rewards…',
            style: _text(context, size: 11.5, color: _muted),
          ),
          SizedBox(height: metrics.geometry(8)),
          const BuyerProgressStrip(),
        ],
      );
    } else if (_walletFailed) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heroLabel(),
          SizedBox(height: metrics.geometry(6)),
          Text(
            '—',
            style: _text(
              context,
              size: 31,
              weight: FontWeight.w800,
              color: _blue,
            ),
          ),
          SizedBox(height: metrics.geometry(5)),
          Text(_error!, style: _text(context, size: 11.5, color: _muted)),
          SizedBox(height: metrics.geometry(8)),
          BuyerSecondaryButton(
            key: const ValueKey('approved-rewards-retry'),
            compact: true,
            label: 'Retry',
            onPressed: _load,
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heroLabel(),
          SizedBox(height: metrics.geometry(6)),
          Text(
            '—',
            style: _text(
              context,
              size: 31,
              weight: FontWeight.w800,
              color: _blue,
            ),
          ),
          SizedBox(height: metrics.geometry(5)),
          Text(
            'Rewards are not available yet.',
            style: _text(context, size: 11.5, color: _muted),
          ),
        ],
      );
    }
    final hero = HocalistEntrance(
      key: ValueKey((
        'rewards-hero',
        _busy,
        _walletFailed,
        wallet?.earnedMinor,
      )),
      child: Container(
        key: const ValueKey('approved-rewards-hero'),
        padding: metrics.geometryInsets(const EdgeInsets.all(18)),
        decoration: BoxDecoration(
          color: HocalistPalette.surface(context, _lavender),
          borderRadius: BorderRadius.circular(metrics.geometry(18)),
        ),
        child: Row(
          children: [
            Expanded(child: body),
            BuyerAssetIconSurface(
              asset: '$_approvedAssetRoot/dashboard-trophy-glyph.png',
              surfaceSize: metrics.artSize(74),
              iconSize: metrics.artSize(42),
              backgroundColor: const Color(0xffe9e4ff),
              shape: BuyerIconSurfaceShape.circle,
            ),
          ],
        ),
      ),
    );
    if (wallet != null) return hero;
    final phaseKey = _busy
        ? 'approved-rewards-loading'
        : _walletFailed
        ? 'approved-rewards-error'
        : 'approved-rewards-unavailable';
    return KeyedSubtree(key: ValueKey(phaseKey), child: hero);
  }

  Widget _metricsRow(RewardWalletView? wallet, ApprovedReplicaMetrics metrics) {
    final configured =
        wallet != null &&
        wallet.withdrawal.configured &&
        wallet.withdrawal.minimumMinor != null;
    final minimum = configured ? wallet.withdrawal.minimumMinor : null;
    final untilPayout = minimum == null || wallet == null
        ? null
        : (minimum - (widget.previewBalanceMinor ?? wallet.availableMinor)).clamp(0, minimum);
    final pending = wallet == null
        ? '—'
        : _usd(wallet.estimatedMinor ?? wallet.pendingMinor);
    final placeholderNote = _busy ? 'Loading…' : 'Not available';
    final untilNote = wallet == null
        ? placeholderNote
        : untilPayout == null
        ? 'Policy not configured'
        : null;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ApprovedRewardMetric(
              asset: 'dashboard-calendar.png',
              label: wallet?.estimatedMinor == null
                  ? 'Pending'
                  : 'Pending estimated',
              value: pending,
              note: wallet == null ? placeholderNote : null,
              valueKey: const ValueKey('approved-rewards-pending'),
            ),
          ),
          SizedBox(width: metrics.spacing(10)),
          Expanded(
            child: _ApprovedRewardMetric(
              asset: 'ready-gift.png',
              label: 'Until payout',
              value: untilPayout == null ? '—' : _usd(untilPayout),
              note: untilNote,
              valueKey: const ValueKey('approved-rewards-until-payout'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nextPayoutSection(
    RewardWalletView? wallet,
    ApprovedReplicaMetrics metrics,
  ) {
    if (wallet != null) {
      final minimum = wallet.withdrawal.minimumMinor;
      if (wallet.withdrawal.configured && minimum != null) {
        return _nextPayoutSurface(wallet, minimum, metrics);
      }
      return const _ApprovedDetailSurface(
        child: BuyerStateNotice(
          key: ValueKey('approved-rewards-next-payout-unavailable'),
          icon: Icons.account_balance_outlined,
          tone: BuyerNoticeTone.warning,
          title: 'Withdrawal terms are not configured yet',
          body:
              'Your withdrawal minimum is currently unavailable.',
        ),
      );
    }
    if (_busy) {
      return _ApprovedDetailSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Withdrawal minimum',
                    style: _text(
                      context,
                      size: 14,
                      weight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                ),
                Text(
                  'Loading…',
                  style: _text(context, size: 11, color: _muted),
                ),
              ],
            ),
            SizedBox(height: metrics.geometry(12)),
            const BuyerProgressStrip(
              key: ValueKey('approved-rewards-next-payout-loading'),
            ),
            SizedBox(height: metrics.geometry(8)),
            Text(
              'Payout progress will appear here.',
              style: _text(context, size: 11.5, color: _muted),
            ),
          ],
        ),
      );
    }
    return _nextPayoutUnavailable(
      title: 'Payout progress is unavailable',
      body: _walletFailed
          ? 'We couldn’t load your rewards balance. Try again.'
          : 'Your withdrawal progress is currently unavailable.',
    );
  }

  Widget _nextPayoutUnavailable({required String title, required String body}) {
    return _ApprovedDetailSurface(
      child: BuyerStateNotice(
        key: const ValueKey('approved-rewards-next-payout-unavailable'),
        icon: Icons.hourglass_empty_rounded,
        tone: BuyerNoticeTone.warning,
        title: title,
        body: body,
      ),
    );
  }

  Widget _activitySection(
    RewardWalletView? wallet,
    ApprovedReplicaMetrics metrics,
  ) {
    if (wallet != null) {
      return _ApprovedDetailSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: wallet.items.isEmpty && wallet.testCreditMinor == 0
            ? _emptyState(
                metrics,
                icon: Icons.savings_outlined,
                title: 'No earned rewards yet.',
                body:
                    'Rewards from eligible confirmed purchases will appear here.',
                key: const ValueKey('approved-rewards-activity-empty'),
              )
            : Column(
                children: [
                  if (wallet.testCreditMinor > 0) ...[
                    _ApprovedRewardActivityRow(
                      asset: 'ready-gift.png',
                      title: 'Test credit',
                      subtitle: 'Added for payout testing',
                      value: '+${_usd(wallet.testCreditMinor)}',
                      valueColor: _green,
                    ),
                    if (wallet.items.isNotEmpty) Divider(height: 1, color: _line),
                  ],
                  for (var index = 0; index < wallet.items.length; index++) ...[
                    _activityRow(wallet.items[index], metrics),
                    if (index != wallet.items.length - 1)
                      Divider(height: 1, color: _line),
                  ],
                ],
              ),
      );
    }
    if (_busy) {
      return const _ApprovedDetailSurface(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: BuyerProgressStrip(
          key: ValueKey('approved-rewards-activity-loading'),
          label: 'Loading reward activity…',
        ),
      );
    }
    return _ApprovedDetailSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: _emptyState(
        metrics,
        icon: Icons.cloud_off_rounded,
        title: 'Reward activity is unavailable',
        body: _walletFailed
            ? 'Reward activity could not be loaded. Nothing is estimated locally.'
            : 'Reward activity will appear once the rewards ledger is enabled for this build.',
        key: const ValueKey('approved-rewards-activity-unavailable'),
      ),
    );
  }

  Widget _payoutDestinationSection(
    RewardWalletView? wallet,
    ApprovedReplicaMetrics metrics,
  ) {
    if (wallet == null) {
      return _payoutDestination(
        metrics,
        payoutEnabled: false,
        subtitle: _busy
            ? 'Loading payout details…'
            : _walletFailed
            ? 'Unavailable while the rewards ledger cannot be read.'
            : 'Payout details will appear once the rewards ledger is enabled.',
      );
    }
    final payoutEnabled =
        wallet.payout.providerConfigured && wallet.payout.executionEnabled;
    return _payoutDestination(
      metrics,
      payoutEnabled: payoutEnabled,
      subtitle: payoutEnabled
          ? 'Choose where eligible rewards will be sent.'
          : 'Withdrawals are currently unavailable.',
    );
  }

  Widget _rewardPaymentNotice(ApprovedReplicaMetrics metrics) {
    return _ApprovedDetailSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BuyerGlyphIcon(
            icon: Icons.info_outline_rounded,
            slotSize: 24,
            glyphSize: 20,
            color: _blue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Reward payouts are separate from item payment. Buyers and sellers still complete item payment offline.',
              style: BuyerTypography.style(
                context,
                metrics,
                BuyerTextRole.secondaryBody,
                color: _muted,
                height: 1.4,
              ).copyWith(fontSize: metrics.fontSize(11)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nextPayoutSurface(
    RewardWalletView wallet,
    int minimum,
    ApprovedReplicaMetrics metrics,
  ) {
    final available = widget.previewBalanceMinor ?? wallet.availableMinor;
    final ready = available >= minimum;
    final progress = minimum <= 0
        ? 1.0
        : (available / minimum).clamp(0.0, 1.0);
    return _ApprovedDetailSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Withdrawal minimum',
                  style: _text(
                    context,
                    size: 14,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
              Text(
                ready ? 'Minimum reached' : 'Minimum ${_usd(minimum)}',
                key: const ValueKey('approved-rewards-next-payout-state'),
                style: _text(
                  context,
                  size: 11,
                  weight: FontWeight.w700,
                  color: _blue,
                ),
              ),
            ],
          ),
          SizedBox(height: metrics.geometry(12)),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Semantics(
              container: true,
              child: LinearProgressIndicator(
                key: const ValueKey('approved-rewards-next-payout-progress'),
                semanticsLabel: 'Progress toward the withdrawal minimum',
                value: progress,
                minHeight: 9,
                backgroundColor: _lavender,
                valueColor: const AlwaysStoppedAnimation<Color>(_blue),
              ),
            ),
          ),
          SizedBox(height: metrics.geometry(8)),
          Text(
            '${_usd(widget.previewBalanceMinor ?? wallet.availableMinor)} of ${_usd(minimum)} ready',
            key: const ValueKey('approved-rewards-next-payout-caption'),
            style: _text(
              context,
              size: 11.5,
              weight: FontWeight.w700,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityRow(RewardItemView item, ApprovedReplicaMetrics metrics) {
    final earned = item.status == RewardItemStatus.earned;
    return _ApprovedRewardActivityRow(
      asset: earned ? 'dashboard-trophy.png' : 'dashboard-clipboard.png',
      title: item.itemTitle ?? 'Confirmed purchase',
      subtitle:
          '${earned ? (item.holdMinor > 0 ? 'Earned — on hold' : 'Reward earned') : 'On hold'}'
          ' • ${_date(item.createdAt)}',
      value: '${earned ? '+' : ''}${_usd(item.amountMinor)}',
      valueColor: earned ? _green : const Color(0xffb35b00),
    );
  }

  Widget _payoutDestination(
    ApprovedReplicaMetrics metrics, {
    required bool payoutEnabled,
    required String subtitle,
  }) {
    return _ApprovedDetailSurface(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('approved-rewards-payout-destination'),
          onTap: payoutEnabled ? widget.onWithdraw : null,
          borderRadius: BorderRadius.circular(metrics.geometry(12)),
          child: Padding(
            padding: metrics.geometryInsets(
              const EdgeInsets.symmetric(vertical: 4),
            ),
            child: Row(
              children: [
                Container(
                  width: metrics.artSize(38),
                  height: metrics.artSize(38),
                  decoration: const BoxDecoration(
                    color: _lavender,
                    shape: BoxShape.circle,
                  ),
                  child: BuyerGlyphIcon(
                    icon: payoutEnabled
                        ? Icons.account_balance_outlined
                        : Icons.hourglass_empty_rounded,
                    slotSize: metrics.artSize(38),
                    glyphSize: metrics.artSize(20),
                    color: _blue,
                  ),
                ),
                SizedBox(width: metrics.geometry(10)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payoutEnabled
                            ? 'Add or manage payout method'
                            : 'Payout destination',
                        style: _text(
                          context,
                          size: 12.5,
                          weight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                      SizedBox(height: metrics.geometry(2)),
                      Text(
                        subtitle,
                        key: const ValueKey('approved-rewards-payout-state'),
                        style: _text(context, size: 10.5, color: _muted),
                      ),
                    ],
                  ),
                ),
                if (payoutEnabled)
                  const BuyerGlyphIcon(
                    icon: Icons.chevron_right,
                    slotSize: 24,
                    glyphSize: 20,
                    color: _muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Approved payout-history section. The authoritative withdrawal read is
  /// independent of the rewards wallet, so loaded requests render even while
  /// the wallet is missing; otherwise a designed state is shown.
  Widget _payoutHistory(
    RewardWalletView? wallet,
    ApprovedReplicaMetrics metrics,
  ) {
    final requests = _withdrawals?.requests ?? const <WithdrawalRequestView>[];
    if (requests.isNotEmpty) {
      return Column(
        children: [
          for (var index = 0; index < requests.length; index++) ...[
            _payoutRow(requests[index]),
            if (index != requests.length - 1) Divider(height: 1, color: _line),
          ],
        ],
      );
    }
    if (_withdrawals != null) {
      return _emptyState(
        metrics,
        icon: Icons.receipt_long_outlined,
        title: 'No payout requests yet.',
        body: 'Requested payouts and their provider status will appear here.',
        key: const ValueKey('approved-rewards-history-empty'),
      );
    }
    if (widget.loadWithdrawals == null) {
      return _emptyState(
        metrics,
        icon: Icons.receipt_long_outlined,
        title: 'Payout history is not available yet',
        body: wallet == null
            ? 'Payout history is currently unavailable.'
            : !wallet.withdrawal.configured
            ? 'Withdrawal terms are not published, so payout requests cannot '
                  'be recorded.'
            : 'Payout history is currently unavailable.',
        key: const ValueKey('approved-rewards-history-unavailable'),
      );
    }
    if (_withdrawalsBusy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: BuyerProgressStrip(
          key: ValueKey('approved-rewards-history-loading'),
          label: 'Loading payout history…',
        ),
      );
    }
    if (_withdrawalsError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: BuyerStateNotice(
          key: const ValueKey('approved-rewards-history-error'),
          icon: Icons.cloud_off_rounded,
          tone: BuyerNoticeTone.error,
          title: 'Payout history could not be loaded',
          body: _withdrawalsError,
          actionLabel: 'Retry history',
          onAction: () => _loadWithdrawals(_generation),
        ),
      );
    }
    return _emptyState(
      metrics,
      icon: Icons.receipt_long_outlined,
      title: 'No payout requests yet.',
      body: 'Requested payouts and their provider status will appear here.',
      key: const ValueKey('approved-rewards-history-empty'),
    );
  }

  Widget _payoutRow(WithdrawalRequestView row) {
    final label = switch (row.status) {
      'processing' => 'Processing • funds reserved',
      'failed' => 'Failed • funds restored',
      'paid' => 'Paid',
      _ => 'Unknown',
    };
    final color = switch (row.status) {
      'paid' => _green,
      'failed' => const Color(0xffc62828),
      _ => _blue,
    };
    return _ApprovedRewardActivityRow(
      asset: row.isPaid ? 'ready-gift.png' : 'dashboard-calendar.png',
      title: 'Withdrawal',
      subtitle: '$label • ${_date(row.createdAt)}',
      value: _usd(row.netMinor),
      valueColor: color,
    );
  }

  Widget _emptyState(
    ApprovedReplicaMetrics metrics, {
    required IconData icon,
    required String title,
    required String body,
    required Key key,
  }) {
    return Padding(
      key: key,
      padding: EdgeInsets.symmetric(vertical: metrics.geometry(16)),
      child: Column(
        children: [
          BuyerGlyphIcon(
            icon: icon,
            slotSize: BuyerIconTokens.feature,
            color: _blue,
          ),
          SizedBox(height: metrics.geometry(8)),
          Text(
            title,
            textAlign: TextAlign.center,
            style: _text(
              context,
              size: 12.5,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(4)),
          Text(
            body,
            textAlign: TextAlign.center,
            style: _text(context, size: 10.5, color: _muted, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class ApprovedBuyerWithdrawalPage extends StatefulWidget {
  const ApprovedBuyerWithdrawalPage({
    required this.onBack,
    required this.onComplete,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onComplete;

  @override
  State<ApprovedBuyerWithdrawalPage> createState() =>
      _ApprovedBuyerWithdrawalPageState();
}

class _ApprovedBuyerWithdrawalPageState
    extends State<ApprovedBuyerWithdrawalPage> {
  final _amountController = TextEditingController(text: '128.45');
  String? _payoutDestination;
  bool _submitted = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _addDestination() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      sheetAnimationStyle: HocalistMotion.sheetStyle(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ApprovedPayoutDestinationSheet(
        onClose: () => Navigator.pop(sheetContext, false),
        onSave: () => Navigator.pop(sheetContext, true),
      ),
    );
    if (added == true && mounted) {
      setState(() => _payoutDestination = 'Payout account •••• 8421');
    }
  }

  Future<void> _reviewWithdrawal() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0 || amount > 128.45) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(r'Enter an amount up to $128.45.')),
      );
      return;
    }
    if (_payoutDestination == null) {
      await _addDestination();
      if (!mounted || _payoutDestination == null) return;
    }
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      sheetAnimationStyle: HocalistMotion.sheetStyle(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ApprovedWithdrawalReviewSheet(
        amount: amount,
        destination: _payoutDestination!,
        onClose: () => Navigator.pop(sheetContext, false),
        onConfirm: () => Navigator.pop(sheetContext, true),
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _submitted = true);
      widget.onComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    if (_submitted) {
      return ApprovedReplicaScope(
        metrics: metrics,
        child: Column(
          key: const ValueKey('approved-withdrawal-success-page'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ApprovedDetailHeading(
              title: 'Withdrawal requested',
              subtitle: 'Your request is ready for payout processing.',
              onBack: widget.onBack,
            ),
            SizedBox(height: metrics.spacing(18)),
            _ApprovedDetailSurface(
              child: Column(
                children: [
                  BuyerAssetIconSurface(
                    asset: '$_approvedAssetRoot/dashboard-calendar.png',
                    surfaceSize: metrics.artSize(72),
                    iconSize: metrics.artSize(38),
                    backgroundColor: HocalistPalette.surface(
                      context,
                      const Color(0xffe7f7ef),
                    ),
                    shape: BuyerIconSurfaceShape.circle,
                  ),
                  SizedBox(height: metrics.spacing(12)),
                  Text(
                    '\$${_amountController.text.trim()}',
                    style: _text(
                      context,
                      size: 30,
                      weight: FontWeight.w900,
                      color: _blue,
                    ),
                  ),
                  SizedBox(height: metrics.spacing(5)),
                  Text(
                    'Pending payout connection',
                    style: _text(
                      context,
                      size: 13,
                      weight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                  SizedBox(height: metrics.spacing(6)),
                  Text(
                    'The UI request is saved locally. Transfer timing and final status will come from the payout backend.',
                    textAlign: TextAlign.center,
                    style: _text(
                      context,
                      size: 11.5,
                      color: _muted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: metrics.spacing(14)),
            BuyerPrimaryButton(
              key: const Key('approved-withdrawal-done'),
              label: 'Back to rewards',
              onPressed: widget.onBack,
            ),
          ],
        ),
      );
    }

    return ApprovedReplicaScope(
      metrics: metrics,
      child: Column(
        key: const ValueKey('approved-withdrawal-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Withdraw rewards',
            subtitle: 'Choose an amount and where you want to receive it.',
            onBack: widget.onBack,
          ),
          SizedBox(height: metrics.spacing(16)),
          _ApprovedDetailSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Available to withdraw',
                  style: _text(context, size: 12, color: _muted),
                ),
                SizedBox(height: metrics.spacing(4)),
                Text(
                  '\$128.45',
                  style: _text(
                    context,
                    size: 28,
                    weight: FontWeight.w900,
                    color: _blue,
                  ),
                ),
                SizedBox(height: metrics.spacing(14)),
                const BuyerFieldLabel('Withdrawal amount', uppercase: true),
                SizedBox(height: metrics.spacing(5)),
                TextField(
                  key: const Key('approved-withdrawal-amount'),
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: buyerInputDecoration(
                    context,
                    hintText: '0.00',
                    prefixText: '\$ ',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(12)),
          _ApprovedDetailSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payout destination',
                  style: _text(
                    context,
                    size: 14,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                SizedBox(height: metrics.spacing(10)),
                Material(
                  color: HocalistPalette.surface(context, Colors.transparent),
                  child: ListTile(
                    key: const Key('approved-withdrawal-destination'),
                    contentPadding: EdgeInsets.zero,
                    leading: BuyerGlyphIcon(
                      icon: Icons.account_balance_outlined,
                      slotSize: metrics.artSize(30),
                      glyphSize: metrics.artSize(24),
                      color: HocalistPalette.text(context, _blue),
                    ),
                    title: Text(
                      _payoutDestination ?? 'Add a payout account',
                      style: _text(
                        context,
                        size: 12.5,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    subtitle: Text(
                      _payoutDestination == null
                          ? 'Secure provider connection will be added with the backend.'
                          : 'Selected for this withdrawal',
                      style: _text(context, size: 10.5, color: _muted),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: HocalistPalette.text(context, _blue),
                    ),
                    onTap: _addDestination,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(10)),
          Text(
            'Only available rewards can be withdrawn.',
            style: _text(context, size: 10.5, color: _muted, height: 1.4),
          ),
          SizedBox(height: metrics.spacing(16)),
          BuyerPrimaryButton(
            key: const Key('approved-withdrawal-review'),
            label: 'Review withdrawal',
            onPressed: _reviewWithdrawal,
          ),
        ],
      ),
    );
  }
}

class _ApprovedPayoutDestinationSheet extends StatelessWidget {
  const _ApprovedPayoutDestinationSheet({
    required this.onClose,
    required this.onSave,
  });

  final VoidCallback onClose;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return _ApprovedBuyerFlowSheet(
      key: const Key('approved-payout-destination-sheet'),
      icon: Icons.account_balance_outlined,
      title: 'Add payout destination',
      subtitle:
          'Enter preview details now. Secure account collection will be handled by the payout provider later.',
      onClose: onClose,
      children: [
        const _ApprovedBuyerSheetField(
          fieldKey: Key('approved-payout-account-name'),
          label: 'Account holder name',
          hintText: 'Maya Chen',
        ),
        const SizedBox(height: 10),
        const _ApprovedBuyerSheetField(
          fieldKey: Key('approved-payout-account-ending'),
          label: 'Account last four digits',
          hintText: '8421',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 14),
        BuyerPrimaryButton(
          key: const Key('approved-payout-save'),
          label: 'Save payout destination',
          onPressed: onSave,
        ),
      ],
    );
  }
}

class _ApprovedWithdrawalReviewSheet extends StatelessWidget {
  const _ApprovedWithdrawalReviewSheet({
    required this.amount,
    required this.destination,
    required this.onClose,
    required this.onConfirm,
  });

  final double amount;
  final String destination;
  final VoidCallback onClose;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return _ApprovedBuyerFlowSheet(
      key: const Key('approved-withdrawal-review-sheet'),
      icon: Icons.payments_outlined,
      title: 'Review withdrawal',
      subtitle: 'Confirm the amount and destination before continuing.',
      onClose: onClose,
      children: [
        _ApprovedDetailSurface(
          child: Column(
            children: [
              _ApprovedSummaryLine(
                label: 'Amount',
                value: '\$${amount.toStringAsFixed(2)}',
              ),
              const Divider(color: _line),
              _ApprovedSummaryLine(label: 'To', value: destination),
              const Divider(color: _line),
              const _ApprovedSummaryLine(
                label: 'Status',
                value: 'Pending provider connection',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BuyerPrimaryButton(
          key: const Key('approved-withdrawal-confirm'),
          label: 'Confirm withdrawal',
          onPressed: onConfirm,
        ),
      ],
    );
  }
}

class _ApprovedBuyerFlowSheet extends StatelessWidget {
  const _ApprovedBuyerFlowSheet({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onClose,
    required this.children,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onClose;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return BuyerModalSheet(
      title: title,
      subtitle: subtitle,
      icon: icon,
      titleKey: const Key('approvedBuyerSheetTitle'),
      onClose: onClose,
      child: Column(
        key: const Key('approvedBuyerSheetContent'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ApprovedBuyerSheetField extends StatelessWidget {
  const _ApprovedBuyerSheetField({
    required this.fieldKey,
    required this.label,
    required this.hintText,
    this.keyboardType,
  });

  final Key fieldKey;
  final String label;
  final String hintText;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuyerFieldLabel(label),
        const SizedBox(height: 5),
        TextField(
          key: fieldKey,
          keyboardType: keyboardType,
          style: _text(context, size: 12, color: _navy),
          decoration: buyerInputDecoration(context, hintText: hintText),
        ),
      ],
    );
  }
}

class _ApprovedSummaryLine extends StatelessWidget {
  const _ApprovedSummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: _text(context, size: 11, color: _muted)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: _text(
                context,
                size: 11.5,
                weight: FontWeight.w800,
                color: _navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ApprovedSellerPublicProfilePage extends StatelessWidget {
  const ApprovedSellerPublicProfilePage({
    required this.onBack,
    this.onSelect,
    this.realSellerName,
    this.realMode = false,
    this.subtitle = 'Seller details from the selected offer.',
    this.selectionBusy = false,
    this.selectionError,
    this.publishedListings,
    this.reputation,
    this.reputationLoading = false,
    this.reputationError,
    this.verificationLabel,
    super.key,
  });

  final VoidCallback onBack;

  /// Selection action for the offer flow. Null when the profile is opened from
  /// a conversation and there is no offer to select.
  final VoidCallback? onSelect;
  final String? realSellerName;
  final bool realMode;
  final String subtitle;
  final bool selectionBusy;
  final String? selectionError;
  final Widget? publishedListings;

  /// Authoritative public reputation from published reviews. Null keeps the
  /// honest "not available yet" state.
  final PublicSellerReputation? reputation;
  final bool reputationLoading;
  final String? reputationError;

  /// Reviewed verification state supplied by the trust projection.
  final String? verificationLabel;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    if (realMode) {
      final reputation = this.reputation;
      return ApprovedReplicaScope(
        metrics: metrics,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ApprovedDetailHeading(
              title: 'Seller profile',
              subtitle: subtitle,
              onBack: onBack,
            ),
            SizedBox(height: metrics.spacing(14)),
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: metrics.geometry(56),
                        height: metrics.geometry(56),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: HocalistPalette.surface(
                            context,
                            BuyerUiTokens.activeSurface,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          realSellerName?.trim().isNotEmpty == true
                              ? realSellerName!
                                    .trim()
                                    .substring(0, 1)
                                    .toUpperCase()
                              : '—',
                          style: _text(
                            context,
                            size: 23,
                            weight: FontWeight.w900,
                            color: BuyerUiTokens.action,
                          ),
                        ),
                      ),
                      SizedBox(width: metrics.spacing(12)),
                      Expanded(
                        child: Text(
                          realSellerName ?? 'Seller details unavailable',
                          style: _text(
                            context,
                            size: 19,
                            weight: FontWeight.w900,
                            color: _navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (verificationLabel != null) ...[
                    SizedBox(height: metrics.spacing(4)),
                    Text(
                      verificationLabel!,
                      style: _text(context, size: 11.5, color: _green),
                    ),
                  ],
                  SizedBox(height: metrics.spacing(12)),
                  if (reputationLoading && reputation == null)
                    Text(
                      'Loading public seller reputation…',
                      style: _text(context, size: 12, color: _muted),
                    )
                  else if (reputation == null || !reputation.available)
                    BuyerStateNotice(
                      icon: Icons.rate_review_outlined,
                      title: 'Public reputation',
                      body:
                          reputationError ??
                          'Public ratings and verified history are not available for this seller yet.',
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: _ApprovedProfileMetric(
                            value: reputation.averageRating == null
                                ? '—'
                                : reputation.averageRating!.toStringAsFixed(1),
                            label: 'Rating',
                          ),
                        ),
                        Expanded(
                          child: _ApprovedProfileMetric(
                            value: '${reputation.completedDeals}',
                            label: 'Confirmed deals',
                          ),
                        ),
                        Expanded(
                          child: _ApprovedProfileMetric(
                            value: '${reputation.ratingCount}',
                            label: 'Reviews',
                          ),
                        ),
                      ],
                    ),
                    if (reputation.reviews.isNotEmpty) ...[
                      SizedBox(height: metrics.spacing(12)),
                      for (final review in reputation.reviews) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: HocalistPalette.surface(
                              context,
                              Colors.white,
                            ),
                            border: Border.all(
                              color: HocalistPalette.border(context, _line),
                            ),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${review.rating} / 5 · '
                                '${review.reviewerLabel}',
                                style: _text(
                                  context,
                                  size: 11.5,
                                  weight: FontWeight.w800,
                                  color: _navy,
                                ),
                              ),
                              if (review.body.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  review.body,
                                  style: _text(
                                    context,
                                    size: 11.5,
                                    color: _navy,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                              if (review.imageMediaIds.isNotEmpty)
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final id in review.imageMediaIds)
                                      Semantics(
                                        label: 'Purchase review photo',
                                        image: true,
                                        child: PrivateRemoteImage(id: id),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'No published reviews yet.',
                          style: _text(context, size: 11.5, color: _muted),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            SizedBox(height: metrics.spacing(12)),
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ApprovedProfileInfoRow(
                    icon: Icons.verified_user_outlined,
                    title: 'Trust details',
                    body:
                        verificationLabel ??
                        'Public verification details are not available for this seller.',
                  ),
                  const Divider(color: _line),
                  const _ApprovedProfileInfoRow(
                    icon: Icons.inventory_2_outlined,
                    title: 'What this seller offers',
                    body:
                        'Published listings appear below when available. Other service details are unavailable.',
                  ),
                  const Divider(color: _line),
                  const _ApprovedProfileInfoRow(
                    icon: Icons.handshake_outlined,
                    title: 'Meetup preferences',
                    body:
                        'Meetup preferences are unavailable. Agree on the place and time in your conversation.',
                  ),
                ],
              ),
            ),
            if (selectionError != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  selectionError!,
                  style: TextStyle(
                    color: HocalistPalette.text(
                      context,
                      Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            if (onSelect != null) ...[
              SizedBox(height: metrics.spacing(16)),
              BuyerPrimaryButton(
                key: const Key('approved-public-profile-select-seller'),
                label: selectionBusy
                    ? 'Selecting seller…'
                    : 'Select seller and open chat',
                onPressed: selectionBusy || realSellerName == null
                    ? null
                    : onSelect,
              ),
            ],
            if (publishedListings != null) ...[
              SizedBox(height: metrics.spacing(18)),
              publishedListings!,
            ],
          ],
        ),
      );
    }
    return ApprovedReplicaScope(
      metrics: metrics,
      child: Column(
        key: const ValueKey('approved-seller-public-profile-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Seller profile',
            subtitle: 'Review trust and service details before selecting.',
            onBack: onBack,
          ),
          SizedBox(height: metrics.spacing(14)),
          _ApprovedDetailSurface(
            child: Column(
              children: [
                Row(
                  children: [
                    ClipOval(
                      child: Image.asset(
                        'assets/approved_offers_chat/john-avatar.png',
                        width: metrics.artSize(66),
                        height: metrics.artSize(66),
                        fit: BoxFit.cover,
                      ),
                    ),
                    SizedBox(width: metrics.spacing(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'John D.',
                            style: _text(
                              context,
                              size: 19,
                              weight: FontWeight.w900,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: metrics.spacing(4)),
                          Text(
                            'Verified seller • Active now',
                            style: _text(
                              context,
                              size: 11.5,
                              weight: FontWeight.w700,
                              color: _green,
                            ),
                          ),
                          SizedBox(height: metrics.spacing(4)),
                          Text(
                            'Yonkers, NY • 2.1 mi',
                            style: _text(context, size: 11, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: metrics.spacing(14)),
                const Row(
                  children: [
                    Expanded(
                      child: _ApprovedProfileMetric(
                        value: '4.9',
                        label: 'Rating',
                      ),
                    ),
                    Expanded(
                      child: _ApprovedProfileMetric(
                        value: '126',
                        label: 'Deals',
                      ),
                    ),
                    Expanded(
                      child: _ApprovedProfileMetric(
                        value: '98%',
                        label: 'Response',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(12)),
          const _ApprovedDetailSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ApprovedProfileInfoRow(
                  icon: Icons.verified_user_outlined,
                  title: 'Trust details',
                  body:
                      'Identity verified and marketplace safety checks complete.',
                ),
                Divider(color: _line),
                _ApprovedProfileInfoRow(
                  icon: Icons.inventory_2_outlined,
                  title: 'What this seller offers',
                  body: 'Electronics, tablets, televisions, and accessories.',
                ),
                Divider(color: _line),
                _ApprovedProfileInfoRow(
                  icon: Icons.handshake_outlined,
                  title: 'Meetup preferences',
                  body: 'Public pickup locations and in-store handoffs.',
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.spacing(16)),
          BuyerPrimaryButton(
            key: const Key('approved-public-profile-select-seller'),
            label: 'Select seller and open chat',
            onPressed: onSelect,
          ),
        ],
      ),
    );
  }
}

class _ApprovedProfileMetric extends StatelessWidget {
  const _ApprovedProfileMetric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: _text(
            context,
            size: 16,
            weight: FontWeight.w900,
            color: _navy,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: _text(context, size: 10.5, color: _muted)),
      ],
    );
  }
}

class _ApprovedProfileInfoRow extends StatelessWidget {
  const _ApprovedProfileInfoRow({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BuyerGlyphIcon(
            icon: icon,
            slotSize: 26,
            glyphSize: 23,
            color: HocalistPalette.text(context, _blue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: _text(
                    context,
                    size: 12.5,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: _text(
                    context,
                    size: 10.5,
                    color: _muted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ApprovedMeetingDetailsPage extends StatefulWidget {
  const ApprovedMeetingDetailsPage({
    required this.onBack,
    required this.onConfirm,
    this.meeting,
    this.busy = false,
    this.error,
    this.onDecline,
    this.onCancel,
    this.onReschedule,
    this.viewerUserId,
    this.onDirections,
    this.saleConfirmation,
    this.focusPurchasePin = false,
    this.onReviewPurchase,
    this.onReviewBuyer,
    this.onChoosePurchaseSeller,
    this.purchaseConfirmed = false,
    this.competingOffers,
    this.buyerMeetupLayout = false,
    this.sellerDisplayName,
    this.sellerProfileId,
    this.loadSeller,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onConfirm;

  /// Authoritative meeting detail. When null the approved prototype rows stay
  /// unchanged; when present only server facts are rendered.
  final MeetingView? meeting;
  final bool busy;
  final String? error;
  final VoidCallback? onDecline;
  final VoidCallback? onCancel;
  final VoidCallback? onReschedule;
  final String? viewerUserId;
  final VoidCallback? onDirections;
  final Widget? saleConfirmation;
  final bool focusPurchasePin;
  final VoidCallback? onReviewPurchase;
  final VoidCallback? onReviewBuyer;
  final VoidCallback? onChoosePurchaseSeller;
  final bool purchaseConfirmed;
  final Widget? competingOffers;
  final bool buyerMeetupLayout;
  final String? sellerDisplayName;
  final String? sellerProfileId;
  final BuyerDealSellerLoader? loadSeller;

  @override
  State<ApprovedMeetingDetailsPage> createState() =>
      _ApprovedMeetingDetailsPageState();
}

class _ApprovedMeetingDetailsPageState
    extends State<ApprovedMeetingDetailsPage> {
  bool _showDealHistory = false;
  bool _showMeetupManagement = false;
  MeetingView? get _meeting => widget.meeting;

  MeetingScheduleView? get _schedule =>
      _meeting?.acceptedSchedule ??
      _meeting?.pendingSchedule ??
      _meeting?.revisions.lastOrNull;

  bool get _needsNewProposal =>
      _meeting != null &&
      !_meeting!.isCancelled &&
      !_meeting!.hasPendingSchedule &&
      !_meeting!.hasAcceptedSchedule &&
      _meeting!.revisions.lastOrNull?.status == 'rejected';

  String get _title =>
      _meeting?.offerSummary?.title ?? 'Offer details unavailable';

  String get _price => _meeting?.offerSummary?.priceLabel ?? '';

  String get _statusLabel => widget.purchaseConfirmed
      ? (_meeting != null && !_meeting!.purchaseSelected
            ? 'Purchased from another seller'
            : 'Purchase completed')
      : _meeting?.isCancelled == true
      ? 'Meeting cancelled'
      : _meeting != null && !_meeting!.purchaseSelected
      ? 'Awaiting buyer confirmation'
      : _meeting?.latestProposalDeclined == true &&
            _meeting!.hasAcceptedSchedule
      ? _meeting!.declinedProposalMessage
      : _needsNewProposal
      ? 'Meeting time declined'
      : switch (_meeting?.status) {
          'accepted' => 'Meeting confirmed',
          'proposed' || 'reschedule_proposed' => _pendingStatus,
          'cancelled' => 'Meeting cancelled',
          _ => 'Offer accepted',
        };

  String get _pendingStatus {
    final meeting = _meeting!;
    final proposer = meeting.pendingSchedule?.proposedByUserId;
    if (proposer != widget.viewerUserId) return 'Your response needed';
    return proposer == meeting.buyerUserId
        ? 'Waiting for seller'
        : 'Waiting for buyer';
  }

  Color get _statusColor => widget.purchaseConfirmed
      ? _green
      : _meeting?.isCancelled == true ||
            _meeting?.latestProposalDeclined == true
      ? Theme.of(context).colorScheme.error
      : _meeting?.hasPendingSchedule == true ||
            _meeting?.purchaseSelected == false
      ? const Color(0xff946000)
      : _green;

  String get _placeLabel {
    final schedule = _schedule;
    for (final value in [schedule?.placeAddress, schedule?.placeLabel]) {
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }
    return switch (schedule?.placeChoice) {
      'buyer_location' => 'Buyer location — confirm the address in chat',
      'seller_business' => 'Seller business — confirm the address in chat',
      _ => 'Address not confirmed',
    };
  }

  bool get _hasDirections => hasConfirmedMeetingDestination(
    address: _meeting?.acceptedSchedule?.placeAddress,
    label: _meeting?.acceptedSchedule?.placeLabel,
    placeId: _meeting?.acceptedSchedule?.placeId,
  );

  String get _timeLabel {
    final schedule = _schedule;
    if (schedule == null) return '—';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = schedule.startTime.hour;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    final minute = schedule.startTime.minute.toString().padLeft(2, '0');
    return '${months[schedule.date.month - 1]} ${schedule.date.day} • '
        '$displayHour:$minute $period · ${schedule.timezoneId}';
  }

  String _readableMeetingTime(MeetingScheduleView schedule) {
    final zone = switch (schedule.timezoneId) {
      'America/New_York' => 'ET',
      'America/Chicago' => 'CT',
      'America/Denver' => 'MT',
      'America/Los_Angeles' => 'PT',
      final id => id.replaceAll('_', ' '),
    };
    return '${BuyerOfferView.formatSchedule(LocalSchedule(date: schedule.date, startTime: schedule.startTime, timezoneId: schedule.timezoneId, occurrence: schedule.occurrence))} $zone';
  }

  Widget _buyerMeetupSummary(BuildContext context) {
    final profile = widget.sellerProfileId;
    final name = widget.sellerDisplayName?.trim();
    final badge =
        _meeting!.purchaseSelected &&
            _meeting!.hasAcceptedSchedule &&
            !_meeting!.isCancelled &&
            !_meeting!.latestProposalDeclined
        ? 'Meeting confirmed'
        : _statusLabel;
    final badgeColor = badge == 'Meeting confirmed' ? _green : _statusColor;
    return _ApprovedDetailSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FutureBuilder<BuyerDealSeller>(
                future: profile == null
                    ? null
                    : widget.loadSeller?.call(profile),
                builder: (context, snapshot) {
                  final image = snapshot.data?.avatarId;
                  return ClipOval(
                    child: image != null
                        ? PrivateRemoteImage(id: image, size: 42)
                        : CircleAvatar(
                            radius: 21,
                            backgroundColor: HocalistPalette.surface(
                              context,
                              BuyerUiTokens.softSurface,
                            ),
                            foregroundColor: HocalistPalette.text(
                              context,
                              _navy,
                            ),
                            child: const Icon(Icons.person_outline, size: 22),
                          ),
                  );
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      style: _text(
                        context,
                        size: 14,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    Text(
                      name == null || name.isEmpty
                          ? 'Seller'
                          : '$name · Seller',
                      style: _text(context, size: 11, color: _muted),
                    ),
                  ],
                ),
              ),
              if (_price.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(maxWidth: 105),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: HocalistPalette.surface(
                      context,
                      BuyerUiTokens.softSurface,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _price,
                    style: _text(
                      context,
                      size: 17,
                      color: _blue,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 7),
          Container(
            key: const ValueKey('buyer-meetup-status-below-photo'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: HocalistPalette.surface(
                context,
                badgeColor.withValues(alpha: .12),
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badge,
              style: _text(
                context,
                size: 10,
                weight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buyerMeetupFacts(BuildContext context) {
    final schedule = _schedule;
    final pending = _meeting!.pendingSchedule;
    final hasPending =
        pending != null && !widget.purchaseConfirmed && !_meeting!.isCancelled;
    Widget fact(
      IconData icon,
      String label,
      String value, {
      Widget? trailing,
    }) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: HocalistPalette.text(context, _blue)),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _text(context, size: 11, color: _muted)),
              const SizedBox(height: 2),
              Text(
                value,
                style: _text(
                  context,
                  size: 13,
                  weight: FontWeight.w700,
                  color: _navy,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Align(alignment: Alignment.bottomRight, child: trailing),
          ),
        ],
      ],
    );
    return _ApprovedDetailSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fact(
            Icons.calendar_today_outlined,
            _meeting!.hasAcceptedSchedule
                ? 'Date and time'
                : 'Proposed date and time',
            schedule == null
                ? 'Time not confirmed'
                : _readableMeetingTime(schedule),
          ),
          const SizedBox(height: 11),
          IntrinsicHeight(
            child: fact(
              Icons.location_on_outlined,
              'Pickup location',
              _placeLabel,
              trailing:
                  widget.onDirections != null &&
                      _meeting!.hasAcceptedSchedule &&
                      !_meeting!.isCancelled &&
                      !widget.purchaseConfirmed
                  ? OutlinedButton(
                      key: const ValueKey('approved-meeting-directions'),
                      onPressed: widget.busy || !_hasDirections
                          ? null
                          : widget.onDirections,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Tooltip(
                        message: 'Open pickup location in Maps',
                        child: Icon(Icons.map_outlined, size: 20),
                      ),
                    )
                  : null,
            ),
          ),
          if (hasPending) ...[
            const SizedBox(height: 8),
            BuyerStateNotice(
              icon: Icons.schedule_outlined,
              title: _meeting!.hasAcceptedSchedule
                  ? 'New time requested'
                  : _pendingStatus,
              body:
                  '${_meeting!.hasAcceptedSchedule ? "Your original meetup is still scheduled until ${pending.proposedByUserId == widget.viewerUserId ? 'the seller agrees' : 'you agree'}.\n" : ''}'
                  '${_readableMeetingTime(pending)} · ${pending.placeAddress ?? pending.placeLabel ?? 'Location not confirmed'}',
              tone: BuyerNoticeTone.warning,
            ),
          ],
        ],
      ),
    );
  }

  Widget _meetingAction({
    required Key key,
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    bool destructive = false,
  }) {
    final color = destructive
        ? Theme.of(context).colorScheme.error
        : HocalistPalette.text(context, _navy);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: onTap == null
                      ? Theme.of(context).disabledColor
                      : color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: onTap == null
                          ? Theme.of(context).disabledColor
                          : color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final viewport = MediaQuery.sizeOf(context);
    final compactViewport = viewport.width <= 340 || viewport.height <= 700;
    final realMode = _meeting != null;
    final redesignedBuyer = realMode && widget.buyerMeetupLayout;
    final dealHistory = realMode
        ? <Widget>[
            const SizedBox(height: 12),
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextButton(
                    key: const ValueKey('meeting-deal-history'),
                    onPressed: () =>
                        setState(() => _showDealHistory = !_showDealHistory),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Deal history',
                            style: _text(
                              context,
                              size: 14,
                              weight: FontWeight.w700,
                              color: _navy,
                            ),
                          ),
                        ),
                        Icon(
                          _showDealHistory
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: metrics.geometry(20),
                          color: _blue,
                        ),
                      ],
                    ),
                  ),
                  if (_showDealHistory) ...[
                    if (_meeting!.purchaseSelectedAt != null)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Buyer confirmed the seller',
                          style: _text(context, size: 12, color: _navy),
                        ),
                      ),
                    for (final revision in _meeting!.revisions)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${revision.sequence == 1 ? "Meeting proposal" : "Meeting change"} · ${switch (revision.status) {
                                'accepted' => 'Accepted',
                                'rejected' => 'Declined',
                                'proposed' => 'Waiting for acceptance',
                                'superseded' => 'Replaced by a later proposal',
                                _ => 'No longer active',
                              }}',
                              style: _text(
                                context,
                                size: 12,
                                weight: FontWeight.w700,
                                color: _navy,
                              ),
                            ),
                            Text(
                              '${revision.date} · ${revision.startTime} · ${revision.timezoneId}',
                              style: _text(context, size: 11, color: _muted),
                            ),
                          ],
                        ),
                      ),
                    if (widget.purchaseConfirmed)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Purchase completed',
                          style: _text(context, size: 12, color: _navy),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ]
        : const <Widget>[];
    final canDecline =
        realMode &&
        _meeting!.purchaseSelected &&
        !widget.purchaseConfirmed &&
        _meeting!.hasPendingSchedule &&
        !_meeting!.isCancelled &&
        _meeting!.pendingSchedule!.proposedByUserId != widget.viewerUserId;
    final canCancel =
        realMode &&
        !widget.purchaseConfirmed &&
        !_meeting!.isCancelled &&
        !_meeting!.hasPendingSchedule &&
        _meeting!.hasAcceptedSchedule;
    return ApprovedReplicaScope(
      metrics: metrics,
      child: Column(
        key: const ValueKey('approved-meeting-details-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Meeting details',
            subtitle: redesignedBuyer
                ? ''
                : 'Confirm the place and time both sides will see.',
            onBack: widget.onBack,
          ),
          SizedBox(height: metrics.spacing(compactViewport ? 8 : 16)),
          if (widget.focusPurchasePin &&
              realMode &&
              !_meeting!.isCancelled &&
              !(redesignedBuyer && widget.purchaseConfirmed)) ...[
            if (_meeting!.purchaseSelected &&
                _meeting!.hasAcceptedSchedule &&
                widget.saleConfirmation != null)
              widget.saleConfirmation!
            else
              const PurchasePinCard(isBuyer: true),
            SizedBox(height: metrics.spacing(8)),
          ],
          if (redesignedBuyer)
            _buyerMeetupSummary(context)
          else
            _ApprovedDetailSurface(
              padding: EdgeInsets.all(compactViewport ? 10 : 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: metrics.artSize(compactViewport ? 56 : 68),
                    height: metrics.artSize(compactViewport ? 62 : 76),
                    padding: metrics.geometryInsets(const EdgeInsets.all(5)),
                    decoration: BoxDecoration(
                      color: HocalistPalette.surface(
                        context,
                        const Color(0xfff8f8ff),
                      ),
                      borderRadius: BorderRadius.circular(metrics.geometry(12)),
                    ),
                    child: realMode
                        ? const BuyerAssetIcon(
                            asset: 'assets/approved_offers_chat/chat-time.png',
                            slotSize: 24,
                          )
                        : Image.asset(
                            'assets/approved_offers_chat/chat-ipad.png',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                  ),
                  SizedBox(width: metrics.geometry(12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          realMode ? _title : 'iPad Air 5th Gen 64GB',
                          style: _text(
                            context,
                            size: 15,
                            weight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                        if (!realMode || _price.isNotEmpty) ...[
                          SizedBox(height: metrics.geometry(4)),
                          Text(
                            realMode ? _price : '\$650',
                            style: _text(
                              context,
                              size: 20,
                              weight: FontWeight.w800,
                              color: _blue,
                            ),
                          ),
                        ],
                        SizedBox(height: metrics.geometry(6)),
                        Container(
                          padding: metrics.geometryInsets(
                            const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                          decoration: BoxDecoration(
                            color: HocalistPalette.surface(
                              context,
                              _statusColor.withValues(alpha: .10),
                            ),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            realMode ? _statusLabel : 'Offer accepted',
                            style: _text(
                              context,
                              size: 10,
                              weight: FontWeight.w700,
                              color: _statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(height: metrics.spacing(compactViewport ? 8 : 12)),
          if (redesignedBuyer)
            _buyerMeetupFacts(context)
          else
            _ApprovedDetailSurface(
              padding: EdgeInsets.all(compactViewport ? 10 : 14),
              child: Column(
                children: [
                  _ApprovedMeetingField(
                    key: const ValueKey('approved-meeting-location-field'),
                    asset: 'chat-location.png',
                    label: 'Pickup location',
                    initialValue: realMode ? _placeLabel : 'Yonkers, NY',
                    readOnly: realMode,
                  ),
                  SizedBox(height: metrics.geometry(compactViewport ? 8 : 12)),
                  _ApprovedMeetingField(
                    key: const ValueKey('approved-meeting-time-field'),
                    asset: 'chat-time.png',
                    label: _meeting?.hasAcceptedSchedule == true
                        ? 'Confirmed date and time'
                        : 'Proposed date and time',
                    initialValue: realMode ? _timeLabel : 'Today • 5:00 PM',
                    readOnly: realMode,
                  ),
                  SizedBox(height: metrics.geometry(compactViewport ? 8 : 12)),
                ],
              ),
            ),
          if (!redesignedBuyer &&
              realMode &&
              _meeting!.hasPendingSchedule &&
              !widget.purchaseConfirmed &&
              !_meeting!.isCancelled)
            BuyerStateNotice(
              icon: Icons.schedule_outlined,
              title: _pendingStatus,
              body:
                  '${_meeting!.hasAcceptedSchedule ? "Proposed change" : "Meeting proposal"}: '
                  '${_meeting!.pendingSchedule!.date} · ${_meeting!.pendingSchedule!.startTime} · ${_meeting!.pendingSchedule!.timezoneId}\n'
                  '${_meeting!.pendingSchedule!.placeAddress ?? _meeting!.pendingSchedule!.placeLabel ?? "Location not confirmed"}'
                  '${_meeting!.hasAcceptedSchedule ? "\nYour confirmed meeting stays unchanged until this change is accepted." : "\nThe meeting is set only after the other person accepts."}',
              tone: BuyerNoticeTone.warning,
            ),
          if (realMode &&
              !widget.purchaseConfirmed &&
              !_meeting!.isCancelled &&
              !_meeting!.purchaseSelected &&
              widget.viewerUserId == _meeting!.buyerUserId &&
              widget.onChoosePurchaseSeller != null) ...[
            BuyerStateNotice(
              icon: Icons.shopping_bag_outlined,
              title: 'Confirm your seller first',
              body:
                  'Confirm this seller before either person proposes a meeting. Item payment stays offline.',
            ),
            BuyerPrimaryButton(
              label: 'Confirm this seller',
              onPressed: widget.busy ? null : widget.onChoosePurchaseSeller,
            ),
          ],
          if (redesignedBuyer) const SizedBox(height: 10),
          if (redesignedBuyer && widget.purchaseConfirmed)
            BuyerStateNotice(
              key: const ValueKey('buyer-meetup-purchase-complete'),
              icon: Icons.check_circle_outline,
              title: _meeting!.purchaseSelected
                  ? 'Purchase confirmed'
                  : 'Purchased from another seller',
              body: _meeting!.purchaseSelected
                  ? 'Your purchase with this seller is recorded.'
                  : 'This meetup did not record the purchase.',
              tone: BuyerNoticeTone.success,
            )
          else if (!widget.focusPurchasePin &&
              widget.saleConfirmation != null &&
              (!realMode ||
                  _meeting!.purchaseSelected &&
                      _meeting!.hasAcceptedSchedule &&
                      !_meeting!.isCancelled))
            widget.saleConfirmation!,
          if (realMode) ...[
            if (!widget.purchaseConfirmed && widget.competingOffers != null)
              _ApprovedDetailSurface(child: widget.competingOffers!),
            if (!redesignedBuyer) ...dealHistory,
          ],
          if (widget.error != null) ...[
            SizedBox(height: metrics.spacing(8)),
            Text(
              widget.error!,
              key: const ValueKey('approved-meeting-error'),
              textAlign: TextAlign.center,
              style: _text(
                context,
                size: 11,
                color: const Color(0xffc23131),
                height: 1.3,
              ),
            ),
          ],
          SizedBox(height: metrics.spacing(compactViewport ? 9 : 16)),
          if (widget.busy)
            const Center(
              key: ValueKey('approved-meeting-busy'),
              child: SizedBox(
                width: 22,
                height: 22,
                child: HocalistLoadingIndicator(strokeWidth: 2.4),
              ),
            )
          else if (!realMode || canDecline)
            BuyerPrimaryButton(
              key: const ValueKey('approved-confirm-meeting-button'),
              label: _meeting?.hasAcceptedSchedule == true
                  ? 'Accept change'
                  : 'Accept meeting',
              onPressed: widget.onConfirm,
              minimumHeight: 44,
            ),
          if (canDecline) ...[
            SizedBox(height: metrics.spacing(6)),
            BuyerSecondaryButton(
              key: const ValueKey('approved-decline-meeting-button'),
              onPressed: widget.busy ? null : widget.onDecline,
              label: _meeting?.hasAcceptedSchedule == true
                  ? 'Decline change'
                  : 'Decline proposal',
              minimumHeight: 44,
            ),
          ],
          if (widget.purchaseConfirmed && widget.onReviewPurchase != null)
            BuyerPrimaryButton(
              label: 'Review your purchase',
              onPressed: widget.onReviewPurchase,
            ),
          if (widget.purchaseConfirmed && widget.onReviewBuyer != null)
            BuyerPrimaryButton(
              label: 'Review buyer',
              onPressed: widget.onReviewBuyer,
            ),
          if (realMode &&
              !widget.purchaseConfirmed &&
              _meeting!.purchaseSelected &&
              !_meeting!.isCancelled &&
              (canCancel ||
                  (!redesignedBuyer &&
                      _meeting!.hasAcceptedSchedule &&
                      widget.onDirections != null) ||
                  ((_meeting!.status == 'accepted' || _needsNewProposal) &&
                      widget.onReschedule != null))) ...[
            const SizedBox(height: 12),
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (redesignedBuyer)
                    TextButton(
                      key: const ValueKey('buyer-meetup-manage-toggle'),
                      style: TextButton.styleFrom(
                        alignment: AlignmentDirectional.centerStart,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: () => setState(
                        () => _showMeetupManagement = !_showMeetupManagement,
                      ),
                      child: Row(
                        children: [
                          const Expanded(child: Text('Manage meeting')),
                          Icon(
                            _showMeetupManagement
                                ? Icons.expand_less
                                : Icons.expand_more,
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      'Manage meeting',
                      style: _text(
                        context,
                        size: 14,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                  if (!redesignedBuyer || _showMeetupManagement) ...[
                    const SizedBox(height: 8),
                    if (!redesignedBuyer &&
                        _meeting!.hasAcceptedSchedule &&
                        widget.onDirections != null)
                      _meetingAction(
                        key: const ValueKey('approved-meeting-directions'),
                        icon: Icons.map_outlined,
                        label: 'View directions in Hocalist',
                        onTap: widget.busy || !_hasDirections
                            ? null
                            : widget.onDirections,
                      ),
                    if ((_meeting!.status == 'accepted' || _needsNewProposal) &&
                        widget.onReschedule != null)
                      _meetingAction(
                        key: const ValueKey(
                          'approved-reschedule-meeting-button',
                        ),
                        icon: Icons.event_repeat_outlined,
                        label: _needsNewProposal
                            ? 'Propose another time'
                            : 'Reschedule meeting',
                        onTap: widget.busy ? null : widget.onReschedule,
                      ),
                    if (canCancel)
                      _meetingAction(
                        key: const ValueKey('approved-cancel-meeting-button'),
                        icon: Icons.event_busy_outlined,
                        label: 'Cancel meeting',
                        destructive: true,
                        onTap: widget.busy ? null : widget.onCancel,
                      ),
                  ],
                ],
              ),
            ),
          ],
          if (redesignedBuyer) ...dealHistory,
          SizedBox(height: metrics.spacing(compactViewport ? 8 : 12)),
          Container(
            key: const ValueKey('meeting-safety-caution'),
            padding: metrics.geometryInsets(
              EdgeInsets.all(compactViewport ? 10 : 13),
            ),
            decoration: BoxDecoration(
              color: redesignedBuyer
                  ? null
                  : HocalistPalette.surface(context, const Color(0xffeef9f2)),
              border: redesignedBuyer
                  ? Border(
                      top: BorderSide(
                        color: HocalistPalette.border(context, _line),
                      ),
                    )
                  : null,
              borderRadius: BorderRadius.circular(metrics.geometry(14)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BuyerAssetIcon(
                  asset: 'assets/approved_offers_chat/chat-deal-shield.png',
                  slotSize: metrics.artSize(redesignedBuyer ? 18 : 34),
                ),
                SizedBox(width: metrics.geometry(10)),
                Expanded(
                  child: redesignedBuyer
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Meet safely',
                              style: _text(
                                context,
                                size: 12,
                                weight: FontWeight.w800,
                                color: _navy,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Choose a busy, well-lit public place and tell someone where you’re going. Inspect the item before paying the seller offline. If you feel unsafe, leave.',
                              style: _text(
                                context,
                                size: 11,
                                color: _muted,
                                height: 1.35,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          'Meet in a public place, inspect the item, and pay the seller offline only when you are satisfied.',
                          style: _text(
                            context,
                            size: 11,
                            color: _muted,
                            height: 1.35,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Upgraded Buyer continuation after a confirmed meetup.
///
/// This page intentionally carries the same deal facts shown in the approved
/// chat sheet. The Buyer shows the PIN to the seller after inspecting the item;
/// the seller submits it from Meets. Item payment remains offline.
class ApprovedRequestPostedDialog extends StatelessWidget {
  const ApprovedRequestPostedDialog({
    required this.onViewRequest,
    required this.onHome,
    super.key,
  });
  final VoidCallback onViewRequest;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
    backgroundColor: HocalistPalette.surface(context, Colors.white),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BuyerStateNotice(
              icon: Icons.check_circle_outline,
              title: 'Request posted',
              body:
                  'Your request is ready for sellers to review. Item payment stays offline.',
            ),
            const SizedBox(height: 20),
            BuyerPrimaryButton(label: 'View request', onPressed: onViewRequest),
            const SizedBox(height: 12),
            BuyerSecondaryButton(label: 'Back to dashboard', onPressed: onHome),
          ],
        ),
      ),
    ),
  );
}

class ApprovedRequestSuccessPage extends StatelessWidget {
  const ApprovedRequestSuccessPage({
    required this.navigation,
    required this.onViewRequest,
    required this.onHome,
    super.key,
  });
  final ApprovedBuyerNavigation navigation;
  final VoidCallback onViewRequest;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => _ApprovedBuyerLifecycleScaffold(
    pageKey: const ValueKey('approved-request-success-page'),
    navigation: navigation,
    selected: ApprovedBuyerNavSelection.home,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ApprovedDetailHeading(
          title: 'Request posted',
          subtitle: 'Your request is ready for sellers to review.',
          onBack: onHome,
        ),
        const SizedBox(height: 20),
        const BuyerStateNotice(
          icon: Icons.check_circle_outline,
          title: 'You’re ready to receive offers',
          body:
              'Review your request or return home to follow its progress. Item payment stays offline.',
        ),
        const SizedBox(height: 20),
        BuyerPrimaryButton(label: 'View request', onPressed: onViewRequest),
        const SizedBox(height: 12),
        BuyerSecondaryButton(label: 'Back to dashboard', onPressed: onHome),
      ],
    ),
  );
}

class ApprovedBuyerAfterMeetupPage extends StatelessWidget {
  const ApprovedBuyerAfterMeetupPage({
    required this.onBack,
    required this.navigation,
    required this.onReview,
    required this.onDealIssue,
    required this.onReport,
    this.requestTitle,
    super.key,
  });

  final VoidCallback onBack;
  final ApprovedBuyerNavigation navigation;
  final VoidCallback onReview;
  final VoidCallback onDealIssue;
  final VoidCallback onReport;
  final String? requestTitle;

  @override
  Widget build(BuildContext context) {
    return _ApprovedBuyerLifecycleScaffold(
      pageKey: const ValueKey('approved-buyer-after-meetup-page'),
      navigation: navigation,
      selected: ApprovedBuyerNavSelection.home,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'After the meetup',
            subtitle:
                'Confirm what happened only after you meet and inspect the item.',
            onBack: onBack,
          ),
          const SizedBox(height: 16),
          const _ApprovedLifecycleDealSummary(
            status: 'Meeting confirmed',
            statusColor: _green,
          ),
          const SizedBox(height: 12),
          const _ApprovedLifecycleFacts(),
          const SizedBox(height: 12),
          _ApprovedLifecyclePinNotice(
            title: 'Your confirmation PIN: 15230',
            body:
                'Show this PIN to the seller only after you check ${requestTitle?.trim().isNotEmpty == true ? requestTitle!.trim() : 'the agreed product or service'} and pay them offline. The seller submits it in Meets to confirm the purchase. Any eligible reward follows the configured policy.',
          ),
          const SizedBox(height: 16),
          Text(
            'How did the meetup go?',
            style: _text(
              context,
              size: 16,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          const SizedBox(height: 8),
          _ApprovedLifecycleAction(
            key: const ValueKey('approved-deal-completed-action'),
            asset: 'detail-select.png',
            title: 'Deal completed',
            body: 'The item was inspected and payment was completed offline.',
            accent: _green,
            onTap: onReview,
          ),
          const SizedBox(height: 9),
          _ApprovedLifecycleAction(
            key: const ValueKey('approved-deal-recovery-action'),
            asset: 'chat-time.png',
            title: 'The deal did not happen',
            body:
                'Return to backup offers or reopen the request without starting over.',
            accent: _blue,
            onTap: onDealIssue,
          ),
          const SizedBox(height: 9),
          _ApprovedLifecycleAction(
            key: const ValueKey('approved-deal-report-action'),
            asset: 'chat-safety.png',
            title: 'Report a safety issue',
            body: 'Report an unsafe meetup, seller, or item concern.',
            accent: const Color(0xffc62828),
            onTap: onReport,
          ),
        ],
      ),
    );
  }
}

/// Current Buyer deal history, replacing the legacy single-record surface.
class ApprovedBuyerDealHistoryPage extends StatefulWidget {
  const ApprovedBuyerDealHistoryPage({
    required this.onBack,
    required this.navigation,
    required this.dealCompleted,
    required this.dealFailed,
    required this.requestReopened,
    required this.supportReviewRequested,
    required this.onSupport,
    this.requestTitle = 'iPad Air, 5th gen or newer',
    this.sellerName = 'Northside Tech',
    this.offerPrice = '\$650',
    this.realContent,
    super.key,
  });

  final VoidCallback onBack;
  final ApprovedBuyerNavigation navigation;
  final Widget? realContent;
  final bool dealCompleted;
  final bool dealFailed;
  final bool requestReopened;
  final bool supportReviewRequested;
  final VoidCallback onSupport;
  final String requestTitle;
  final String sellerName;
  final String offerPrice;

  @override
  State<ApprovedBuyerDealHistoryPage> createState() =>
      _ApprovedBuyerDealHistoryPageState();
}

class _ApprovedBuyerDealHistoryPageState
    extends State<ApprovedBuyerDealHistoryPage> {
  _ApprovedDealHistoryFilter _filter = _ApprovedDealHistoryFilter.all;
  _ApprovedDealHistoryRecord? _selectedRecord;

  List<_ApprovedDealHistoryRecord> get _records {
    final currentStatus = widget.dealCompleted
        ? _ApprovedDealHistoryStatus.completed
        : widget.requestReopened
        ? _ApprovedDealHistoryStatus.reopened
        : widget.dealFailed
        ? _ApprovedDealHistoryStatus.attention
        : _ApprovedDealHistoryStatus.confirmed;
    return [
      _ApprovedDealHistoryRecord(
        id: 'current-ipad-deal',
        item: widget.requestTitle,
        seller: widget.sellerName,
        price: widget.offerPrice,
        date: 'May 17, 2025 • 2:00 PM',
        location: 'Yonkers, NY',
        reward: '\$1.40',
        status: currentStatus,
        productAsset: 'assets/approved_offers_chat/chat-ipad.png',
        supportReviewRequested: widget.supportReviewRequested,
      ),
      const _ApprovedDealHistoryRecord(
        id: 'samsung-tv-deal',
        item: 'Samsung 65-inch TV',
        seller: 'Citywide Electronics',
        price: '\$480',
        date: 'May 9, 2025 • 6:30 PM',
        location: 'Hocalist Safe Meet Center',
        reward: '\$1.15',
        status: _ApprovedDealHistoryStatus.completed,
        productAsset: 'assets/approved_offers_chat/chat-tv.png',
      ),
      const _ApprovedDealHistoryRecord(
        id: 'macbook-deal',
        item: 'MacBook Air M2',
        seller: 'Gadget Buyer',
        price: '\$525',
        date: 'May 2, 2025 • 4:00 PM',
        location: 'Your Home',
        reward: '\$0.00',
        status: _ApprovedDealHistoryStatus.cancelled,
        productAsset: 'assets/approved_offers_chat/chat-ipad.png',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final selectedRecord = _selectedRecord;
    if (widget.realContent != null) {
      return _ApprovedBuyerLifecycleScaffold(
        pageKey: const ValueKey('real-buyer-deal-history-page'),
        navigation: widget.navigation,
        selected: ApprovedBuyerNavSelection.more,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ApprovedDetailHeading(
              title: 'Buyer deal history',
              subtitle: 'Your confirmed Hocalist purchases.',
              onBack: widget.onBack,
            ),
            const SizedBox(height: 16),
            widget.realContent!,
          ],
        ),
      );
    }
    if (selectedRecord != null) {
      return _buildDetail(context, selectedRecord);
    }

    final records = _records
        .where((record) => _filter.includes(record.status))
        .toList(growable: false);

    return _ApprovedBuyerLifecycleScaffold(
      pageKey: const ValueKey('approved-buyer-deal-history-page'),
      navigation: widget.navigation,
      selected: ApprovedBuyerNavSelection.more,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Buyer deal history',
            subtitle:
                'Review every deal, meetup outcome, and reward in one place.',
            onBack: widget.onBack,
          ),
          const SizedBox(height: 16),
          _ApprovedHistoryMetrics(
            completed: _records
                .where((record) => record.status.isCompleted)
                .length,
            active: _records.where((record) => record.status.isActive).length,
            attention: _records
                .where((record) => record.status.needsAttention)
                .length,
          ),
          const SizedBox(height: 14),
          _ApprovedDealHistoryFilters(
            selected: _filter,
            onChanged: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  _filter == _ApprovedDealHistoryFilter.all
                      ? 'All deals'
                      : _filter.label,
                  style: _text(
                    context,
                    size: 16,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
              Text(
                '${records.length} ${records.length == 1 ? 'record' : 'records'}',
                style: _text(context, size: 10.5, color: _muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (records.isEmpty)
            const _ApprovedDealHistoryEmptyState()
          else
            for (var index = 0; index < records.length; index++) ...[
              _ApprovedDealHistoryCard(
                record: records[index],
                onTap: () => setState(() => _selectedRecord = records[index]),
              ),
              if (index != records.length - 1) const SizedBox(height: 9),
            ],
        ],
      ),
    );
  }

  Widget _buildDetail(BuildContext context, _ApprovedDealHistoryRecord record) {
    final completed = record.status.isCompleted;
    return _ApprovedBuyerLifecycleScaffold(
      pageKey: const ValueKey('approved-buyer-deal-history-detail-page'),
      navigation: widget.navigation,
      selected: ApprovedBuyerNavSelection.more,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Deal record',
            subtitle: 'Review the saved details and outcome of this deal.',
            onBack: () => setState(() => _selectedRecord = null),
          ),
          const SizedBox(height: 16),
          _ApprovedLifecycleDealSummary(record: record),
          const SizedBox(height: 10),
          _ApprovedLifecycleFacts(record: record),
          const SizedBox(height: 10),
          _ApprovedLifecyclePinNotice(
            title: completed ? 'PIN verified' : 'Confirmation PIN: 15230',
            body: completed
                ? 'The seller verified the meetup and ${record.reward} was credited to your rewards.'
                : 'Share this PIN only after the meetup, inspection, and offline payment are complete.',
            completed: completed,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, const Color(0xffeef9f2)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BuyerAssetIcon(
                  asset: 'assets/approved_offers_chat/chat-deal-shield.png',
                  slotSize: 30,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Hocalist records the deal and rewards only. The ${record.price} item payment was arranged directly with the seller and was not processed or verified by Hocalist.',
                    style: _text(
                      context,
                      size: 11,
                      color: _muted,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (record.supportReviewRequested) ...[
            const SizedBox(height: 10),
            const _ApprovedHistorySupportNotice(),
          ],
          const SizedBox(height: 16),
          BuyerSecondaryButton(
            key: const ValueKey('approved-deal-history-support'),
            label: record.supportReviewRequested
                ? 'Support review requested'
                : 'Ask support to review this deal',
            onPressed: record.supportReviewRequested ? null : widget.onSupport,
            fontSize: 12.5,
          ),
        ],
      ),
    );
  }
}

/// Real-mode binding for the approved Buyer deal-history sections.
///
/// The approved metrics, filters, record cards and detail blocks are
/// preserved. Records and drill-downs come from `commercial_sale_history` and
/// `commercial_sale_detail`; counts or statuses without an authoritative
/// backend field render designed unavailable states, never fabricated values.
class ApprovedBuyerDealHistoryRealSections extends StatefulWidget {
  const ApprovedBuyerDealHistoryRealSections({
    this.load,
    this.loadDetail,
    this.loadSummary,
    this.onSupport,
    this.onReview,
    this.supportReviewRequested = false,
    super.key,
  });

  final Future<List<SaleHistoryEntryView>> Function({
    DateTime? beforeTime,
    String? beforeId,
  })?
  load;
  final Future<SaleDetailView> Function(String outcomeId)? loadDetail;
  final Future<DealSummaryView> Function()? loadSummary;
  final VoidCallback? onSupport;
  final ValueChanged<SaleDetailView>? onReview;
  final bool supportReviewRequested;

  @override
  State<ApprovedBuyerDealHistoryRealSections> createState() =>
      _ApprovedBuyerDealHistoryRealSectionsState();
}

class _ApprovedBuyerDealHistoryRealSectionsState
    extends State<ApprovedBuyerDealHistoryRealSections> {
  final _entries = <SaleHistoryEntryView>[];
  bool _busy = false;
  bool _more = true;
  String? _error;
  int _generation = 0;
  String? _expandedId;
  SaleDetailView? _detail;
  bool _detailBusy = false;
  String? _detailError;
  DealSummaryView? _summary;
  int _summaryGeneration = 0;
  _ApprovedDealHistoryFilter _filter = _ApprovedDealHistoryFilter.all;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_loadSummary());
  }

  Future<void> _loadSummary() async {
    final generation = ++_summaryGeneration;
    final load = widget.loadSummary;
    if (load == null) return;
    try {
      final value = await load();
      if (mounted && generation == _summaryGeneration) {
        setState(() => _summary = value);
      }
    } catch (_) {
      if (mounted && generation == _summaryGeneration) {
        setState(() => _summary = null);
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_busy) return;
    if (refresh) unawaited(_loadSummary());
    final run = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
      if (refresh) {
        _entries.clear();
        _more = true;
        _expandedId = null;
        _detail = null;
      }
    });
    final load = widget.load;
    if (load == null) {
      if (mounted && run == _generation) {
        setState(() {
          _busy = false;
          _error = 'The live deal history has not been enabled for this build.';
        });
      }
      return;
    }
    try {
      final rows = await load(
        beforeTime: _entries.isEmpty ? null : _entries.last.confirmedAt,
        beforeId: _entries.isEmpty ? null : _entries.last.id,
      );
      if (!mounted || run != _generation) return;
      setState(() {
        for (final row in rows) {
          if (!_entries.any((old) => old.id == row.id)) _entries.add(row);
        }
        _more = rows.length == 25;
      });
    } catch (_) {
      if (mounted && run == _generation) {
        setState(
          () =>
              _error = 'Completed purchases could not be loaded. Please retry.',
        );
      }
    } finally {
      if (mounted && run == _generation) setState(() => _busy = false);
    }
  }

  /// Every row in the confirmed sale-history read is a completed outcome; the
  /// read carries no active/attention status, so those filters render the
  /// approved empty state instead of an invented record.
  bool _matchesFilter(SaleHistoryEntryView entry) => switch (_filter) {
    _ApprovedDealHistoryFilter.all => true,
    _ApprovedDealHistoryFilter.completed => true,
    _ApprovedDealHistoryFilter.attention => false,
  };

  Future<void> _toggleDetail(SaleHistoryEntryView entry) async {
    if (_expandedId == entry.id) {
      setState(() {
        _expandedId = null;
        _detail = null;
        _detailError = null;
      });
      return;
    }
    setState(() {
      _expandedId = entry.id;
      _detail = null;
      _detailError = null;
      _detailBusy = true;
    });
    await _loadDetail(entry);
  }

  Future<void> _loadDetail(SaleHistoryEntryView entry) async {
    final load = widget.loadDetail;
    if (load == null) {
      if (mounted && _expandedId == entry.id) {
        setState(() {
          _detailBusy = false;
          _detailError = 'Deal details are currently unavailable.';
        });
      }
      return;
    }
    try {
      final value = await load(entry.id);
      if (!mounted || _expandedId != entry.id) return;
      setState(() {
        _detail = value;
        _detailBusy = false;
      });
    } catch (_) {
      if (!mounted || _expandedId != entry.id) return;
      setState(() {
        _detailBusy = false;
        _detailError = 'Deal details could not be loaded. Please retry.';
      });
    }
  }

  static String _money(String currency, int minor) {
    final symbol = currency == 'USD' ? '\$' : '$currency ';
    return '$symbol${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';
  }

  static String _date(DateTime value) {
    final date = value.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '${months[date.month - 1]} ${date.day}, ${date.year} · $hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'} ${date.timeZoneName}';
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final visible = _entries.where(_matchesFilter).toList(growable: false);
    return Column(
      key: const ValueKey('approved-deal-history-real-sections'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy && _entries.isEmpty)
          const BuyerProgressStrip(label: 'Loading your history…'),
        if (_error != null) ...[
          BuyerStateNotice(
            key: const ValueKey('approved-history-error'),
            icon: Icons.cloud_off_rounded,
            tone: BuyerNoticeTone.error,
            title: 'Deal history is unavailable',
            body: _error,
            actionLabel: 'Retry',
            onAction: () => unawaited(_load()),
          ),
          SizedBox(height: metrics.spacing(12)),
        ],
        _ApprovedHistoryMetrics(
          completed: _summary?.completed,
          active: _summary?.active,
          attention: _summary?.attention,
          unavailableNote: _summary != null
              ? null
              : 'Live deal counts are not available from this read yet; the '
                    'records below are the server history.',
        ),
        SizedBox(height: metrics.spacing(14)),
        _ApprovedDealHistoryFilters(
          selected: _filter,
          onChanged: (value) => setState(() => _filter = value),
        ),
        SizedBox(height: metrics.spacing(14)),
        Row(
          children: [
            Expanded(
              child: Text(
                _filter == _ApprovedDealHistoryFilter.all
                    ? 'Completed purchases'
                    : _filter.label,
                style: _text(
                  context,
                  size: 16,
                  weight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ),
            Text(
              '${visible.length} loaded',
              style: _text(context, size: 10.5, color: _muted),
            ),
          ],
        ),
        SizedBox(height: metrics.geometry(8)),
        if (!_busy && _error == null && visible.isEmpty)
          _ApprovedDealHistoryEmptyState(
            message: _entries.isEmpty
                ? 'No confirmed purchases yet'
                : 'No deals match this filter',
            detail: _entries.isEmpty
                ? 'Completed Hocalist purchases will appear here.'
                : null,
          )
        else
          for (var index = 0; index < visible.length; index++) ...[
            _ApprovedHistoryRealCard(
              entry: visible[index],
              expanded: _expandedId == visible[index].id,
              onTap: () => unawaited(_toggleDetail(visible[index])),
            ),
            if (_expandedId == visible[index].id) ...[
              SizedBox(height: metrics.spacing(8)),
              _detailSection(visible[index], metrics),
            ],
            if (index != visible.length - 1)
              SizedBox(height: metrics.spacing(9)),
          ],
        if (_more && _entries.isNotEmpty) ...[
          SizedBox(height: metrics.spacing(12)),
          BuyerSecondaryButton(
            key: const ValueKey('approved-history-load-more'),
            label: 'Load more',
            onPressed: _busy ? null : () => unawaited(_load()),
          ),
        ],
        SizedBox(height: metrics.spacing(8)),
        BuyerSecondaryButton(
          key: const ValueKey('approved-history-refresh'),
          label: 'Refresh history',
          onPressed: _busy ? null : () => unawaited(_load(refresh: true)),
        ),
      ],
    );
  }

  Widget _detailSection(
    SaleHistoryEntryView entry,
    ApprovedReplicaMetrics metrics,
  ) {
    if (_detailBusy) {
      return const _ApprovedDetailSurface(
        child: BuyerProgressStrip(label: 'Loading deal details…'),
      );
    }
    if (_detailError != null) {
      return _ApprovedDetailSurface(
        child: BuyerStateNotice(
          key: ValueKey('approved-history-detail-error-${entry.id}'),
          icon: Icons.error_outline_rounded,
          tone: BuyerNoticeTone.error,
          title: 'Deal details are unavailable',
          body: _detailError,
          actionLabel: 'Retry details',
          onAction: () => unawaited(_loadDetail(entry)),
        ),
      );
    }
    final detail = _detail;
    if (detail == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ApprovedHistoryRealSummary(detail: detail),
        SizedBox(height: metrics.spacing(10)),
        _ApprovedHistoryRealFacts(detail: detail),
        if (detail.side == SaleSide.purchase && detail.reward != null) ...[
          SizedBox(height: metrics.spacing(10)),
          _ApprovedDetailSurface(
            child: Column(
              key: ValueKey('approved-history-reward-${detail.id}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Buyer rewards',
                  style: _text(
                    context,
                    size: 13,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                SizedBox(height: metrics.spacing(5)),
                if (detail.reward!.earnedMinor != null)
                  Text(
                    'Earned ${_money('USD', detail.reward!.earnedMinor!)} • '
                    'On hold ${_money('USD', detail.reward!.heldMinor!)} • '
                    'Reversed ${_money('USD', detail.reward!.reversedMinor!)}',
                    style: _text(context, size: 11.5, color: _muted),
                  )
                else
                  Text(
                    '${_money('USD', detail.reward!.amountMinor)} • ${detail.reward!.status}',
                    style: _text(context, size: 11.5, color: _muted),
                  ),
              ],
            ),
          ),
        ],
        SizedBox(height: metrics.spacing(10)),
        const _ApprovedLifecyclePinNotice(
          title: 'Purchase confirmed',
          body:
              'Hocalist recorded the confirmed outcome for this deal. The '
              'purchase PIN itself is not stored in this history.',
          completed: true,
        ),
        SizedBox(height: metrics.spacing(10)),
        Container(
          padding: metrics.geometryInsets(const EdgeInsets.all(13)),
          decoration: BoxDecoration(
            color: const Color(0xffeef9f2),
            borderRadius: BorderRadius.circular(metrics.geometry(14)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BuyerAssetIcon(
                asset: 'assets/approved_offers_chat/chat-deal-shield.png',
                slotSize: 30,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Hocalist records the deal and rewards only. The '
                  '${_money(detail.currency, detail.priceMinor)} item payment '
                  'was arranged directly with the seller and was not processed '
                  'or verified by Hocalist.',
                  style: _text(context, size: 11, color: _muted, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        if (widget.supportReviewRequested) ...[
          SizedBox(height: metrics.spacing(10)),
          const _ApprovedHistorySupportNotice(),
        ],
        SizedBox(height: metrics.spacing(16)),
        if (widget.onReview != null && detail.side == SaleSide.purchase) ...[
          BuyerPrimaryButton(
            key: const ValueKey('approved-deal-history-review'),
            label: 'View purchase review',
            onPressed: () => widget.onReview!(detail),
          ),
          SizedBox(height: metrics.spacing(10)),
        ],
        BuyerSecondaryButton(
          key: const ValueKey('approved-deal-history-support'),
          label: widget.supportReviewRequested
              ? 'Support review requested'
              : 'Ask support to review this deal',
          onPressed: widget.supportReviewRequested ? null : widget.onSupport,
          fontSize: 12.5,
        ),
      ],
    );
  }
}

class _ApprovedHistoryRealCard extends StatelessWidget {
  const _ApprovedHistoryRealCard({
    required this.entry,
    required this.expanded,
    required this.onTap,
  });

  final SaleHistoryEntryView entry;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HocalistPalette.surface(context, Colors.white),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        key: ValueKey('approved-deal-history-record-${entry.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(
              color: HocalistPalette.border(context, expanded ? _blue : _line),
              width: expanded ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 58,
                decoration: BoxDecoration(
                  color: HocalistPalette.surface(context, _lavender),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: BuyerGlyphIcon(
                    icon: Icons.devices_other_outlined,
                    slotSize: 30,
                    color: HocalistPalette.text(context, _blue),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            entry.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              context,
                              size: 12.5,
                              weight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const _ApprovedDealHistoryBadge(
                          status: _ApprovedDealHistoryStatus.completed,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      entry.side == SaleSide.purchase
                          ? 'Confirmed offline purchase'
                          : 'Confirmed offline sale',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(context, size: 10.5, color: _muted),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _ApprovedBuyerDealHistoryRealSectionsState._date(
                              entry.confirmedAt,
                            ),
                            maxLines: 2,
                            style: _text(context, size: 9.5, color: _muted),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _ApprovedBuyerDealHistoryRealSectionsState._money(
                            entry.currency,
                            entry.priceMinor,
                          ),
                          style: _text(
                            context,
                            size: 13,
                            weight: FontWeight.w800,
                            color: _blue,
                          ),
                        ),
                        const SizedBox(width: 2),
                        BuyerGlyphIcon(
                          icon: expanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.chevron_right_rounded,
                          slotSize: 20,
                          glyphSize: 20,
                          color: HocalistPalette.text(context, _blue),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApprovedHistoryRealSummary extends StatelessWidget {
  const _ApprovedHistoryRealSummary({required this.detail});

  final SaleDetailView detail;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return _ApprovedDetailSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 66,
            height: 76,
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, const Color(0xfff6f5ff)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: BuyerGlyphIcon(
                icon: Icons.devices_other_outlined,
                slotSize: 34,
                color: HocalistPalette.text(context, _blue),
              ),
            ),
          ),
          SizedBox(width: metrics.geometry(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detail.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _text(
                    context,
                    size: 13,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                SizedBox(height: metrics.geometry(3)),
                Text(
                  '${detail.side == SaleSide.purchase ? 'Purchase' : 'Sale'}'
                  ' • Confirmed '
                  '${_ApprovedBuyerDealHistoryRealSectionsState._date(detail.confirmedAt)}',
                  style: _text(context, size: 10.5, color: _muted),
                ),
                SizedBox(height: metrics.geometry(5)),
                Text(
                  _ApprovedBuyerDealHistoryRealSectionsState._money(
                    detail.currency,
                    detail.priceMinor,
                  ),
                  style: _text(
                    context,
                    size: 14,
                    weight: FontWeight.w800,
                    color: _blue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const _ApprovedDealHistoryBadge(
            status: _ApprovedDealHistoryStatus.completed,
          ),
        ],
      ),
    );
  }
}

class _ApprovedHistoryRealFacts extends StatelessWidget {
  const _ApprovedHistoryRealFacts({required this.detail});

  final SaleDetailView detail;

  @override
  Widget build(BuildContext context) {
    return _ApprovedDetailSurface(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'chat-location.png',
                  label: 'Pickup location',
                  value: detail.schedule.placeLabel ?? 'Not specified',
                ),
              ),
              const _ApprovedLifecycleFactDivider(),
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'chat-time.png',
                  label: 'Meet date',
                  value: '${detail.schedule.date}'.split(' ').first,
                ),
              ),
            ],
          ),
          const Divider(height: 22, color: _line),
          Row(
            children: [
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'chat-time.png',
                  label: 'Meet time',
                  value:
                      '${detail.schedule.time} • ${detail.schedule.timezone}',
                ),
              ),
              const _ApprovedLifecycleFactDivider(),
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'detail-star.png',
                  label: 'Item payment',
                  value: 'Offline',
                  valueColor: _green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ApprovedBuyerReviewPage extends StatefulWidget {
  const ApprovedBuyerReviewPage({
    required this.onBack,
    required this.navigation,
    required this.onFinish,
    this.onNotifications,
    this.imageUpload,
    this.backend,
    this.requestId,
    this.sellerName,
    this.purchase,
    this.chatEnabled = false,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback? onNotifications;
  final ImageUpload? imageUpload;
  final ApprovedBuyerNavigation navigation;
  final VoidCallback onFinish;

  /// Configured review backend. Null keeps the prototype presentation.
  final ReviewBackend? backend;

  /// Confirmed-purchase request under review. Required in configured mode.
  final String? requestId;
  final String? sellerName;
  final SaleDetailView? purchase;

  /// Reserved for the communications package: a review-based chat entry opens
  /// only through the authorized conversation boundary.
  final bool chatEnabled;

  @override
  State<ApprovedBuyerReviewPage> createState() =>
      _ApprovedBuyerReviewPageState();
}

class _ApprovedBuyerReviewPageState extends State<ApprovedBuyerReviewPage> {
  int _rating = 0;
  final TextEditingController _bodyController = TextEditingController();
  ReviewEligibilityView? _eligibility;
  bool _loading = false;
  bool _submitting = false;
  String? _error;
  bool _outcomeUncertain = false;
  String? _operationKey;
  bool _submitted = false;
  int? _lastAttemptRating;
  String? _lastAttemptBody;
  List<String> _savedImages = const [];
  List<String> _newImages = const [];
  List<String>? _lastAttemptImages;
  bool _photoPending = false;
  List<String> get _images => [..._savedImages, ..._newImages];

  bool get _configured => widget.backend != null && widget.requestId != null;

  @override
  void initState() {
    super.initState();
    if (_configured) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadEligibility());
      });
    }
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _loadEligibility() async {
    final backend = widget.backend;
    final requestId = widget.requestId;
    if (backend == null || requestId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final eligibility = await backend.loadEligibility(requestId);
      if (!mounted) return;
      setState(() {
        _eligibility = eligibility;
        final review = eligibility.review;
        if (review != null) {
          _rating = review.rating;
          _bodyController.text = review.body;
          _savedImages = review.imageMediaIds;
          _submitted = true;
        }
      });
    } on StoreBackendException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _outcomeUncertain = error.ambiguous;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_rating < 1 || _rating > 5) {
      setState(
        () => _error = 'Choose a star rating before submitting your review.',
      );
      return;
    }
    final backend = widget.backend;
    final requestId = widget.requestId;
    if (backend == null || requestId == null) {
      widget.onFinish();
      return;
    }
    final review = _eligibility?.review;
    final body = _bodyController.text.trim();
    // An unchanged payload keeps the same intent key so an uncertain retry
    // cannot create a duplicate review; a changed payload starts a new intent.
    final unchangedIntent =
        _operationKey != null &&
        _lastAttemptRating == _rating &&
        _lastAttemptBody == body &&
        _lastAttemptImages?.join(',') == _images.join(',');
    if (!unchangedIntent) {
      _operationKey = LocalMarketplaceRepository.newStoreOperationKey('review');
    }
    final key = _operationKey!;
    _lastAttemptRating = _rating;
    _lastAttemptBody = body;
    _lastAttemptImages = _images;
    setState(() {
      _submitting = true;
      _error = null;
      _outcomeUncertain = false;
    });
    try {
      final OutcomeReview saved;
      if (review == null) {
        saved = await backend.submitReview(
          SubmitReviewCommand(
            requestId: requestId,
            rating: _rating,
            body: body,
            imageMediaIds: _images,
            idempotencyKey: key,
          ),
        );
      } else {
        saved = await backend.updateReview(
          UpdateReviewCommand(
            reviewId: review.id,
            expectedRevision: review.revision,
            rating: _rating,
            body: body,
            imageMediaIds: widget.imageUpload == null ? null : _images,
            idempotencyKey: key,
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _submitted = true;
        _eligibility = ReviewEligibilityView(
          requestId: requestId,
          eligible: true,
          reason: 'confirmed_purchase',
          outcomeId: _eligibility?.outcomeId,
          review: saved,
        );
      });
      widget.onFinish();
    } on StoreBackendException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _outcomeUncertain = error.ambiguous;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_configured) return _buildConfigured(context);
    return _buildPrototype(context);
  }

  Widget _buildConfigured(BuildContext context) {
    final eligibility = _eligibility;
    final eligible = eligibility?.eligible ?? false;
    final review = eligibility?.review;
    return _ApprovedBuyerLifecycleScaffold(
      pageKey: const ValueKey('approved-buyer-review-page'),
      navigation: widget.navigation,
      selected: ApprovedBuyerNavSelection.home,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BuyerTopLevelHeader(onNotifications: widget.onNotifications ?? () {}),
          const SizedBox(height: 12),
          _ApprovedDetailHeading(
            title: 'Review seller',
            subtitle: widget.sellerName == null
                ? 'Rate your confirmed purchase experience.'
                : 'Rate your purchase from ${widget.sellerName}.',
            onBack: widget.onBack,
          ),
          const SizedBox(height: 16),
          _ApprovedDetailSurface(
            child: Row(
              children: [
                BuyerGlyphIcon(
                  icon: Icons.receipt_long_outlined,
                  slotSize: BuyerIconTokens.feature,
                  color: HocalistPalette.text(context, _blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.purchase?.title ??
                            'Purchase details unavailable',
                        style: _text(
                          context,
                          size: 14,
                          weight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                      if (widget.purchase case final purchase?)
                        Text(
                          _ApprovedBuyerDealHistoryRealSectionsState._money(
                            purchase.currency,
                            purchase.priceMinor,
                          ),
                          style: _text(
                            context,
                            size: 18,
                            color: _blue,
                            weight: FontWeight.w800,
                          ),
                        ),
                      Text(
                        _loading
                            ? 'Checking confirmed purchase…'
                            : eligible
                            ? 'Purchase confirmed'
                            : 'Purchase verification required',
                        style: _text(context, size: 11, color: _muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: HocalistLoadingIndicator()),
            )
          else if (_error != null && !eligible)
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _error!,
                    style: _text(context, size: 12.5, color: _navy),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const ValueKey('approved-review-retry'),
                    onPressed: _loadEligibility,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (!eligible)
            _ApprovedDetailSurface(
              child: Text(
                eligibility?.reason == 'not_confirmed'
                    ? 'A review is available after a confirmed purchase for '
                          'this request.'
                    : 'You cannot review this purchase from this account.',
                style: _text(context, size: 12.5, color: _navy, height: 1.4),
              ),
            )
          else ...[
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    review == null
                        ? 'How was your experience?'
                        : 'Your published review',
                    style: _text(
                      context,
                      size: 14,
                      weight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: List.generate(5, (index) {
                      final selected = index < _rating;
                      return IconButton(
                        key: ValueKey('approved-review-star-$index'),
                        tooltip: '${index + 1} stars',
                        onPressed: _submitting
                            ? null
                            : () => setState(() => _rating = index + 1),
                        icon: BuyerAssetIcon(
                          asset: 'assets/approved_offers_chat/detail-star.png',
                          slotSize: BuyerIconTokens.card,
                          color: HocalistPalette.textOrNull(
                            context,
                            selected ? null : const Color(0xffc9cbe0),
                          ),
                          colorBlendMode: BlendMode.srcIn,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  const BuyerFieldLabel('Your review'),
                  const SizedBox(height: 5),
                  TextField(
                    key: const ValueKey('approved-review-body'),
                    controller: _bodyController,
                    minLines: 3,
                    maxLines: 5,
                    enabled: !_submitting,
                    decoration: buyerInputDecoration(
                      context,
                      hintText: 'Share what future buyers should know.',
                    ),
                  ),
                  if (review != null && review.moderationReason != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Moderation note: ${review.moderationReason}',
                      style: _text(
                        context,
                        size: 11,
                        color: _navy,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (widget.imageUpload case final upload?) ...[
                    const SizedBox(height: 12),
                    const BuyerFieldLabel('Photos (optional)'),
                    const Text(
                      'Add up to 4 photos of your purchase. Avoid personal details.',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final id in _savedImages)
                          Column(
                            children: [
                              PrivateRemoteImage(id: id),
                              TextButton(
                                onPressed: _submitting
                                    ? null
                                    : () => setState(() {
                                        _savedImages = _savedImages
                                            .where((item) => item != id)
                                            .toList();
                                      }),
                                child: const Text('Remove photo'),
                              ),
                            ],
                          ),
                      ],
                    ),
                    PrivateImagePicker(
                      upload: upload,
                      role: HocalistControlRole.buyer,
                      maxImages: 4,
                      existingImageCount: _savedImages.length,
                      enabled: !_submitting,
                      onPendingChanged: (pending) {
                        if (mounted) setState(() => _photoPending = pending);
                      },
                      onChanged: (ids) => setState(() => _newImages = ids),
                    ),
                  ],
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _outcomeUncertain
                    ? '$_error Retry to check safely; the same submission '
                          'will not create a duplicate.'
                    : _error!,
                style: TextStyle(
                  color: HocalistPalette.text(
                    context,
                    Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            BuyerPrimaryButton(
              key: const ValueKey('approved-submit-review'),
              label: _submitting
                  ? 'Saving…'
                  : review == null
                  ? 'Submit review'
                  : 'Update review',
              onPressed: _submitting || _photoPending || _rating == 0
                  ? null
                  : _submit,
            ),
            if (_submitted) ...[
              const SizedBox(height: 8),
              Text(
                'Review saved. Thank you for helping future buyers.',
                style: _text(context, size: 11.5, color: _green),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildPrototype(BuildContext context) {
    return _ApprovedBuyerLifecycleScaffold(
      pageKey: const ValueKey('approved-buyer-review-page'),
      navigation: widget.navigation,
      selected: ApprovedBuyerNavSelection.home,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BuyerTopLevelHeader(onNotifications: widget.onNotifications ?? () {}),
          const SizedBox(height: 12),
          _ApprovedDetailHeading(
            title: 'Review seller',
            subtitle: 'Help future buyers understand this seller experience.',
            onBack: widget.onBack,
          ),
          const SizedBox(height: 16),
          const _ApprovedLifecycleDealSummary(
            status: 'Deal completed',
            statusColor: _green,
          ),
          const SizedBox(height: 12),
          _ApprovedDetailSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How was your experience?',
                  style: _text(
                    context,
                    size: 14,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: List.generate(5, (index) {
                    final selected = index < _rating;
                    return IconButton(
                      key: ValueKey('approved-review-star-$index'),
                      tooltip: '${index + 1} stars',
                      onPressed: () => setState(() => _rating = index + 1),
                      icon: BuyerAssetIcon(
                        asset: 'assets/approved_offers_chat/detail-star.png',
                        slotSize: BuyerIconTokens.card,
                        color: HocalistPalette.textOrNull(
                          context,
                          selected ? null : const Color(0xffc9cbe0),
                        ),
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                const BuyerFieldLabel('Your review'),
                const SizedBox(height: 5),
                TextFormField(
                  initialValue:
                      'Clear photos, fair price, and an easy public pickup.',
                  minLines: 3,
                  maxLines: 5,
                  decoration: buyerInputDecoration(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          BuyerPrimaryButton(
            key: const ValueKey('approved-submit-review'),
            label: 'Submit review',
            onPressed: widget.onFinish,
          ),
        ],
      ),
    );
  }
}

class ApprovedBuyerDealRecoveryPage extends StatelessWidget {
  const ApprovedBuyerDealRecoveryPage({
    required this.onBack,
    required this.navigation,
    required this.onReopen,
    required this.onBackup,
    required this.onReport,
    this.actionBusy = false,
    this.actionError,
    this.actionUncertain = false,
    this.onDiscard,
    this.realRequestTitle,
    this.realRequestBudget,
    super.key,
  });

  final VoidCallback onBack;
  final ApprovedBuyerNavigation navigation;
  final VoidCallback onReopen;
  final VoidCallback onBackup;
  final VoidCallback onReport;
  final String? realRequestTitle;
  final String? realRequestBudget;

  /// True while a reopen/backup server command is in flight; actions stay
  /// disabled so a second unknown outcome cannot start.
  final bool actionBusy;

  /// User-safe failure from the last reopen/backup command.
  final String? actionError;

  /// True when the last reopen outcome is unknown and the intent is retained.
  final bool actionUncertain;

  /// Abandons the retained reopen intent before changing anything.
  final VoidCallback? onDiscard;

  @override
  Widget build(BuildContext context) {
    return _ApprovedBuyerLifecycleScaffold(
      pageKey: const ValueKey('approved-buyer-deal-recovery-page'),
      navigation: navigation,
      selected: ApprovedBuyerNavSelection.home,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ApprovedDetailHeading(
            title: 'Deal did not happen',
            subtitle:
                'Keep your request moving if the seller or meetup did not work out.',
            onBack: onBack,
          ),
          const SizedBox(height: 16),
          if (realRequestTitle != null)
            _ApprovedDetailSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    realRequestTitle!,
                    style: _text(
                      context,
                      size: 16,
                      color: const Color(0xff151515),
                      weight: FontWeight.w800,
                    ),
                  ),
                  if (realRequestBudget != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      realRequestBudget!,
                      style: _text(
                        context,
                        size: 13,
                        color: const Color(0xff666666),
                      ),
                    ),
                  ],
                ],
              ),
            )
          else
            const _ApprovedLifecycleDealSummary(
              status: 'Needs action',
              statusColor: Color(0xffb35b00),
            ),
          const SizedBox(height: 12),
          _ApprovedLifecycleAction(
            asset: 'offers-envelope.png',
            title: 'Compare backup offers',
            body: 'Return to sellers whose offers are still valid.',
            accent: _blue,
            onTap: actionBusy ? null : onBackup,
          ),
          const SizedBox(height: 9),
          _ApprovedLifecycleAction(
            asset: 'detail-description.png',
            title: 'Reopen this request',
            body: 'Let sellers respond again without rebuilding the request.',
            accent: _blue,
            onTap: actionBusy ? null : onReopen,
          ),
          const SizedBox(height: 9),
          _ApprovedLifecycleAction(
            asset: 'chat-safety.png',
            title: 'Report a safety issue',
            body: 'Use this for unsafe behavior, fraud, or a serious concern.',
            accent: const Color(0xffc62828),
            onTap: onReport,
          ),
          if (actionBusy) ...[
            const SizedBox(height: 10),
            Text(
              'Sending the request…',
              key: const ValueKey('approved-recovery-busy'),
              style: _text(context, size: 11.5, color: _muted),
            ),
          ],
          if (actionError != null) ...[
            const SizedBox(height: 10),
            Text(
              actionError!,
              key: const ValueKey('approved-recovery-error'),
              style: TextStyle(
                color: HocalistPalette.text(
                  context,
                  Theme.of(context).colorScheme.error,
                ),
              ),
            ),
            if (actionUncertain && onDiscard != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('approved-recovery-discard'),
                  onPressed: onDiscard,
                  child: const Text('Discard attempt'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedBuyerLifecycleScaffold extends StatelessWidget {
  const _ApprovedBuyerLifecycleScaffold({
    required this.pageKey,
    required this.navigation,
    required this.selected,
    required this.child,
  });

  final Key pageKey;
  final ApprovedBuyerNavigation navigation;
  final ApprovedBuyerNavSelection selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return ApprovedReplicaScope(
      metrics: metrics,
      child: Material(
        key: pageKey,
        color: HocalistPalette.surface(context, const Color(0xfffafbff)),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: metrics.geometryInsets(
                    const EdgeInsets.fromLTRB(16, 10, 16, 22),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: metrics.innerContentMaxWidth(
                          referenceHorizontalInset: 16,
                        ),
                      ),
                      child: child,
                    ),
                  ),
                ),
              ),
              BuyerBottomNavigation(
                selected: selected,
                accentColor: _blue,
                callbacks: navigation,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ApprovedDealHistoryStatus {
  confirmed,
  completed,
  attention,
  reopened,
  cancelled;

  String get label => switch (this) {
    confirmed => 'Meeting confirmed',
    completed => 'Completed',
    attention => 'Needs attention',
    reopened => 'Request reopened',
    cancelled => 'Cancelled',
  };

  Color get color => switch (this) {
    completed => _green,
    attention || reopened => const Color(0xffb35b00),
    cancelled => _muted,
    confirmed => _blue,
  };

  bool get isCompleted => this == completed;
  bool get isActive => this == confirmed;
  bool get needsAttention => this == attention || this == reopened;
}

enum _ApprovedDealHistoryFilter {
  all('All'),
  completed('Completed'),
  attention('Needs attention');

  const _ApprovedDealHistoryFilter(this.label);
  final String label;

  bool includes(_ApprovedDealHistoryStatus status) => switch (this) {
    all => true,
    completed => status.isCompleted,
    attention => status.needsAttention,
  };
}

class _ApprovedDealHistoryRecord {
  const _ApprovedDealHistoryRecord({
    required this.id,
    required this.item,
    required this.seller,
    required this.price,
    required this.date,
    required this.location,
    required this.reward,
    required this.status,
    required this.productAsset,
    this.supportReviewRequested = false,
  });

  final String id;
  final String item;
  final String seller;
  final String price;
  final String date;
  final String location;
  final String reward;
  final _ApprovedDealHistoryStatus status;
  final String productAsset;
  final bool supportReviewRequested;
}

const _approvedDefaultDealRecord = _ApprovedDealHistoryRecord(
  id: 'default-ipad-deal',
  item: 'iPad Air 5th Gen 64GB',
  seller: 'Northside Tech',
  price: '\$650',
  date: 'May 17, 2025 • 2:00 PM',
  location: 'Yonkers, NY',
  reward: '\$1.40',
  status: _ApprovedDealHistoryStatus.confirmed,
  productAsset: 'assets/approved_offers_chat/chat-ipad.png',
);

class _ApprovedDealHistoryFilters extends StatelessWidget {
  const _ApprovedDealHistoryFilters({
    required this.selected,
    required this.onChanged,
  });

  final _ApprovedDealHistoryFilter selected;
  final ValueChanged<_ApprovedDealHistoryFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final filter in _ApprovedDealHistoryFilter.values)
          ChoiceChip(
            key: ValueKey('approved-deal-history-filter-${filter.name}'),
            label: Text(filter.label),
            selected: filter == selected,
            onSelected: (_) => onChanged(filter),
            showCheckmark: false,
            labelStyle: _text(
              context,
              size: 10.5,
              weight: FontWeight.w700,
              color: filter == selected ? Colors.white : _navy,
            ),
            selectedColor: _blue,
            backgroundColor: HocalistPalette.surface(context, Colors.white),
            side: BorderSide(
              color: HocalistPalette.border(
                context,
                filter == selected ? _blue : _line,
              ),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _ApprovedDealHistoryCard extends StatelessWidget {
  const _ApprovedDealHistoryCard({required this.record, required this.onTap});

  final _ApprovedDealHistoryRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HocalistPalette.surface(context, Colors.white),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        key: ValueKey('approved-deal-history-record-${record.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: HocalistPalette.border(context, _line)),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 58,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: HocalistPalette.surface(context, _lavender),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Image.asset(
                  record.productAsset,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => BuyerGlyphIcon(
                    icon: Icons.devices_other_outlined,
                    slotSize: 30,
                    color: HocalistPalette.text(context, _blue),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            record.item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              context,
                              size: 12.5,
                              weight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _ApprovedDealHistoryBadge(status: record.status),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      record.seller,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(context, size: 10.5, color: _muted),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.date,
                            maxLines: 2,
                            style: _text(context, size: 9.5, color: _muted),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          record.price,
                          style: _text(
                            context,
                            size: 13,
                            weight: FontWeight.w800,
                            color: _blue,
                          ),
                        ),
                        const SizedBox(width: 2),
                        BuyerGlyphIcon(
                          icon: Icons.chevron_right_rounded,
                          slotSize: 20,
                          glyphSize: 20,
                          color: HocalistPalette.text(context, _blue),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApprovedDealHistoryBadge extends StatelessWidget {
  const _ApprovedDealHistoryBadge({required this.status});
  final _ApprovedDealHistoryStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(
          context,
          status.color.withValues(alpha: .1),
        ),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        status.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _text(
          context,
          size: 8.5,
          weight: FontWeight.w800,
          color: status.color,
        ),
      ),
    );
  }
}

class _ApprovedDealHistoryEmptyState extends StatelessWidget {
  const _ApprovedDealHistoryEmptyState({
    this.message = 'No deals match this filter',
    this.detail,
  });

  final String message;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return _ApprovedDetailSurface(
      child: Column(
        children: [
          BuyerGlyphIcon(
            icon: Icons.history_rounded,
            slotSize: BuyerIconTokens.feature,
            color: HocalistPalette.text(context, _blue),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: _text(
              context,
              size: 12.5,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(
              detail!,
              textAlign: TextAlign.center,
              style: _text(context, size: 10.5, color: _muted, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedLifecycleDealSummary extends StatelessWidget {
  const _ApprovedLifecycleDealSummary({
    this.record = _approvedDefaultDealRecord,
    this.status,
    this.statusColor,
  });

  final _ApprovedDealHistoryRecord record;
  final String? status;
  final Color? statusColor;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus = status ?? record.status.label;
    final effectiveStatusColor = statusColor ?? record.status.color;
    return _ApprovedDetailSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 66,
            height: 76,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: HocalistPalette.surface(context, const Color(0xfff6f5ff)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(
              record.productAsset,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.item,
                  style: _text(
                    context,
                    size: 14.5,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${record.seller} • Verified seller',
                  style: _text(context, size: 10.5, color: _muted),
                ),
                const SizedBox(height: 5),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final reflow =
                        constraints.maxWidth < 185 ||
                        MediaQuery.textScalerOf(context).scale(1) >= 1.3;
                    final price = Text(
                      record.price,
                      style: _text(
                        context,
                        size: 19,
                        weight: FontWeight.w800,
                        color: _blue,
                      ),
                    );
                    final badge = Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: HocalistPalette.surface(
                          context,
                          effectiveStatusColor.withValues(alpha: .11),
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        effectiveStatus,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(
                          context,
                          size: 9.5,
                          weight: FontWeight.w800,
                          color: effectiveStatusColor,
                        ),
                      ),
                    );
                    if (reflow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          price,
                          const SizedBox(height: 4),
                          Align(alignment: Alignment.centerLeft, child: badge),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        price,
                        const Spacer(),
                        Flexible(child: badge),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedLifecycleFacts extends StatelessWidget {
  const _ApprovedLifecycleFacts({this.record = _approvedDefaultDealRecord});

  final _ApprovedDealHistoryRecord record;

  @override
  Widget build(BuildContext context) {
    return _ApprovedDetailSurface(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'chat-location.png',
                  label: 'Pickup location',
                  value: record.location,
                ),
              ),
              const _ApprovedLifecycleFactDivider(),
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'chat-time.png',
                  label: 'Meet date',
                  value: record.date,
                ),
              ),
            ],
          ),
          const Divider(height: 22, color: _line),
          Row(
            children: [
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'detail-star.png',
                  label: record.status.isCompleted
                      ? 'Reward credited'
                      : 'Estimated reward',
                  value: record.reward,
                  valueColor: _green,
                ),
              ),
              const _ApprovedLifecycleFactDivider(),
              Expanded(
                child: _ApprovedLifecycleFact(
                  asset: 'detail-pin.png',
                  label: 'Meetup verification',
                  value: record.status.isCompleted
                      ? 'PIN verified'
                      : 'PIN pending',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ApprovedLifecycleFactDivider extends StatelessWidget {
  const _ApprovedLifecycleFactDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 42,
      child: VerticalDivider(width: 12, color: _line),
    );
  }
}

class _ApprovedLifecycleFact extends StatelessWidget {
  const _ApprovedLifecycleFact({
    required this.asset,
    required this.label,
    required this.value,
    this.valueColor = _navy,
  });

  final String asset;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BuyerAssetIcon(
          asset: 'assets/approved_offers_chat/$asset',
          slotSize: 26,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _text(context, size: 9.5, color: _muted)),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 2,
                style: _text(
                  context,
                  size: 10.5,
                  weight: FontWeight.w800,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ApprovedLifecyclePinNotice extends StatelessWidget {
  const _ApprovedLifecyclePinNotice({
    required this.title,
    required this.body,
    this.completed = false,
  });

  final String title;
  final String body;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(
          context,
          completed ? const Color(0xffeef9f2) : _lavender,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: HocalistPalette.border(
            context,
            completed ? const Color(0xffcdebd7) : _line,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BuyerAssetIcon(
            asset: 'assets/approved_offers_chat/detail-pin.png',
            slotSize: 38,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: _text(
                    context,
                    size: 12.5,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: _text(
                    context,
                    size: 10.5,
                    color: _muted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedLifecycleAction extends StatelessWidget {
  const _ApprovedLifecycleAction({
    required this.asset,
    required this.title,
    required this.body,
    required this.accent,
    required this.onTap,
    super.key,
  });

  final String asset;
  final String title;
  final String body;
  final Color accent;

  /// Null renders the action disabled (for example while a server command is
  /// in flight) without changing the approved layout.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HocalistPalette.surface(context, Colors.white),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            border: Border.all(color: HocalistPalette.border(context, _line)),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              BuyerAssetIconSurface(
                asset: 'assets/approved_offers_chat/$asset',
                surfaceSize: 42,
                iconSize: 26,
                backgroundColor: HocalistPalette.surface(
                  context,
                  accent.withValues(alpha: .1),
                ),
                shape: BuyerIconSurfaceShape.circle,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: _text(
                        context,
                        size: 13,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: _text(
                        context,
                        size: 10.5,
                        color: _muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              BuyerGlyphIcon(
                icon: Icons.chevron_right_rounded,
                slotSize: BuyerIconTokens.control,
                glyphSize: BuyerIconTokens.control,
                color: HocalistPalette.text(context, _blue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApprovedHistoryMetrics extends StatelessWidget {
  const _ApprovedHistoryMetrics({
    required this.completed,
    required this.active,
    required this.attention,
    this.unavailableNote,
  });

  /// Null renders the designed unavailable placeholder instead of a count.
  final int? completed;
  final int? active;
  final int? attention;
  final String? unavailableNote;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _ApprovedHistoryMetric(
                value: active == null ? '—' : '$active',
                label: 'Active',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ApprovedHistoryMetric(
                value: completed == null ? '—' : '$completed',
                label: 'Completed',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ApprovedHistoryMetric(
                value: attention == null ? '—' : '$attention',
                label: 'Needs attention',
              ),
            ),
          ],
        ),
        if (unavailableNote != null) ...[
          const SizedBox(height: 8),
          Text(
            unavailableNote!,
            key: const ValueKey('approved-history-counts-unavailable'),
            textAlign: TextAlign.center,
            style: _text(context, size: 10.5, color: _muted, height: 1.35),
          ),
        ],
      ],
    );
  }
}

class _ApprovedHistoryMetric extends StatelessWidget {
  const _ApprovedHistoryMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, _lavender),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: _text(
              context,
              size: 22,
              weight: FontWeight.w800,
              color: _blue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: _text(context, size: 9.5, color: _muted),
          ),
        ],
      ),
    );
  }
}

class _ApprovedHistorySupportNotice extends StatelessWidget {
  const _ApprovedHistorySupportNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, const Color(0xfffff7e8)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Support review requested. Your local deal record remains available while support tools are connected.',
        style: _text(context, size: 10.5, color: _muted, height: 1.35),
      ),
    );
  }
}

class _ApprovedDetailHeading extends StatelessWidget {
  const _ApprovedDetailHeading({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return BuyerNestedHeader(
      title: title,
      subtitle: subtitle,
      onBack: onBack,
      backKey: ValueKey(
        'approved-${title.toLowerCase().replaceAll(' ', '-')}-back',
      ),
    );
  }
}

class _ApprovedDetailSurface extends StatelessWidget {
  const _ApprovedDetailSurface({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      padding: metrics.geometryInsets(padding),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, Colors.white),
        borderRadius: BorderRadius.circular(metrics.geometry(16)),
        border: Border.all(color: HocalistPalette.border(context, _line)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0c00036c),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ApprovedRewardMetric extends StatelessWidget {
  const _ApprovedRewardMetric({
    required this.asset,
    required this.label,
    required this.value,
    this.note,
    this.valueKey,
  });

  final String asset;
  final String label;
  final String value;

  /// Designed unavailable note (for example when a policy is not configured).
  final String? note;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return _ApprovedDetailSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BuyerAssetIcon(
            asset: '$_approvedAssetRoot/$asset',
            slotSize: metrics.artSize(40),
          ),
          SizedBox(height: metrics.geometry(8)),
          Text(
            value,
            key: valueKey,
            style: _text(
              context,
              size: 20,
              weight: FontWeight.w800,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(3)),
          Text(label, style: _text(context, size: 11, color: _muted)),
          if (note != null) ...[
            SizedBox(height: metrics.geometry(3)),
            Text(
              note!,
              style: _text(
                context,
                size: 9.5,
                weight: FontWeight.w700,
                color: const Color(0xffb35b00),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedRewardActivityRow extends StatelessWidget {
  const _ApprovedRewardActivityRow({
    required this.asset,
    required this.title,
    required this.subtitle,
    required this.value,
    this.valueColor = _green,
  });

  final String asset;
  final String title;
  final String subtitle;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Padding(
      padding: metrics.geometryInsets(const EdgeInsets.symmetric(vertical: 12)),
      child: Row(
        children: [
          BuyerAssetIcon(
            asset: '$_approvedAssetRoot/$asset',
            slotSize: metrics.artSize(42),
          ),
          SizedBox(width: metrics.geometry(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: _text(
                    context,
                    size: 12.5,
                    weight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                SizedBox(height: metrics.geometry(2)),
                Text(
                  subtitle,
                  style: _text(context, size: 10.5, color: _muted),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: _text(
              context,
              size: 12,
              weight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedMeetingField extends StatelessWidget {
  const _ApprovedMeetingField({
    required this.asset,
    required this.label,
    required this.initialValue,
    this.readOnly = false,
    super.key,
  });

  final String asset;
  final String label;
  final String initialValue;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuyerFieldLabel(label),
        SizedBox(height: metrics.spacing(5)),
        Semantics(
          label: label,
          textField: true,
          readOnly: readOnly,
          child: TextFormField(
            key: ValueKey(initialValue),
            readOnly: readOnly,
            initialValue: initialValue,
            maxLines: 1,
            style: _text(context, size: 12.5, color: _navy),
            decoration: buyerInputDecoration(
              context,
              prefixIcon: Padding(
                padding: metrics.geometryInsets(const EdgeInsets.all(12)),
                child: BuyerAssetIcon(
                  asset: 'assets/approved_offers_chat/$asset',
                  slotSize: metrics.artSize(24),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ApprovedDashboardHero extends StatelessWidget {
  const _ApprovedDashboardHero({required this.name, this.avatarMediaId});

  final String name;
  final String? avatarMediaId;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = metrics.usesStackedLayout;
        final displayName = name.trim();
        final portraitSize = metrics.artSize(44).clamp(36.0, 52.0).toDouble();
        final mediaId = avatarMediaId;
        final portrait = SizedBox.square(
          key: const ValueKey('approved-buyer-home-avatar'),
          dimension: portraitSize,
          child: mediaId != null && mediaId.isNotEmpty
              ? Semantics(
                  label: 'Profile picture',
                  image: true,
                  child: ClipOval(
                    child: PrivateRemoteImage(id: mediaId, size: portraitSize),
                  ),
                )
              : CircleAvatar(
                  backgroundColor: HocalistPalette.surface(
                    context,
                    BuyerUiTokens.softSurface,
                  ),
                  foregroundColor: HocalistPalette.text(context, _navy),
                  child: Icon(Icons.person_outline, size: portraitSize * 0.52),
                ),
        );
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              displayName.isEmpty ? 'Buyer' : displayName,
              key: const ValueKey('approved-buyer-home-name'),
              style: _text(
                context,
                size: 18,
                weight: FontWeight.w800,
                color: _navy,
                height: 1.15,
              ),
            ),
            SizedBox(height: metrics.geometry(4)),
            Text(
              'Post what you need and compare offers from sellers.',
              style: _text(context, size: 11.5, color: _muted, height: 1.3),
            ),
          ],
        );
        final identity = Row(
          children: [
            portrait,
            SizedBox(width: metrics.geometry(8)),
            Expanded(child: copy),
          ],
        );
        final art = OriginalGiftArtwork(
          asset: 'assets/buyer_dashboard/dashboard-gift-art.png',
          width: metrics.geometry(90),
          height: metrics.geometry(70),
        );
        if (stacked) {
          return Column(
            children: [
              identity,
              SizedBox(height: metrics.geometry(8)),
              art,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: identity),
            SizedBox(width: metrics.geometry(8)),
            art,
          ],
        );
      },
    );
  }
}

class _ApprovedRealRewardCards extends StatefulWidget {
  const _ApprovedRealRewardCards({required this.load, required this.onTap});

  final Future<Map<String, dynamic>> Function() load;
  final VoidCallback onTap;

  @override
  State<_ApprovedRealRewardCards> createState() =>
      _ApprovedRealRewardCardsState();
}

class _ApprovedRealRewardCardsState extends State<_ApprovedRealRewardCards> {
  late Future<Map<String, dynamic>> _result;
  late final Timer _refreshTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _result = widget.load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_refreshRewards()),
    );
  }

  Future<void> _refreshRewards() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (_refreshing ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    final previous = _result;
    final load = widget.load;
    _refreshing = true;
    try {
      await previous.then<void>((_) {}, onError: (Object _) {});
      if (!mounted || _result != previous) return;
      final latest = await load();
      if (!mounted || _result != previous) return;
      setState(() {
        _result = Future.value(latest);
      });
    } catch (_) {
      // Keep the last response visible on a background network failure.
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ApprovedRealRewardCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.load != widget.load) _result = widget.load();
  }

  String _usd(int minor) =>
      '\$${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _result,
    builder: (context, snapshot) {
      int? earned;
      int? held;
      final data = snapshot.data;
      if (data != null &&
          data['currency'] == 'USD' &&
          data['earned_minor'] is int &&
          (data['earned_minor'] as int) >= 0 &&
          data['items'] is List) {
        var valid = true;
        var heldTotal = 0;
        for (final item in data['items'] as List) {
          if (item is! Map ||
              item['amount_minor'] is! int ||
              (item['amount_minor'] as int) <= 0 ||
              !['earned', 'held'].contains(item['status'])) {
            valid = false;
            break;
          }
          if (item['status'] == 'held') {
            heldTotal += item['amount_minor'] as int;
          }
        }
        if (valid) {
          earned = data['earned_minor'] as int;
          held = heldTotal;
        }
      }
      final loading = snapshot.connectionState != ConnectionState.done;
      final metrics = _replicaMetrics(context);
      return LayoutBuilder(
        builder: (context, constraints) {
          final stacked = metrics.accessibilityReflow;
          final cards = [
            _ApprovedRewardCard(
              onTap: widget.onTap,
              alignActionToBottom: !stacked,
              amount: earned == null ? '—' : _usd(earned),
              earnedMinor: earned,
              detail: loading && earned == null
                  ? 'Loading rewards…'
                  : earned == null
                  ? 'Rewards unavailable'
                  : 'From confirmed, eligible sales',
            ),
            _ApprovedPendingCard(
              amount: held == null ? '—' : _usd(held),
              detail: loading && held == null
                  ? 'Checking reward status…'
                  : held == null
                  ? 'Status unavailable'
                  : 'After fee reversals',
              realMode: true,
            ),
          ];
          if (stacked) {
            return Column(
              children: [
                cards[0],
                SizedBox(height: metrics.geometry(10)),
                cards[1],
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: cards[0]),
              SizedBox(width: metrics.geometry(8)),
              Expanded(child: cards[1]),
            ],
          );
        },
      );
    },
  );
}

class _ApprovedRewardCard extends StatelessWidget {
  const _ApprovedRewardCard({
    required this.onTap,
    required this.alignActionToBottom,
    this.amount = '\$128.45',
    this.detail = 'From 42 completed purchases',
    this.earnedMinor,
  });

  final VoidCallback onTap;
  final bool alignActionToBottom;
  final String amount;
  final String detail;
  final int? earnedMinor;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return _ApprovedDashboardCard(
      key: const ValueKey('approved-total-rewards-card'),
      referenceHeight: 144,
      padding: EdgeInsets.all(metrics.geometry(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total rewards earned  ⓘ',
            style: _text(
              context,
              size: 10.5,
              weight: FontWeight.w700,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(4)),
          LayoutBuilder(
            builder: (context, constraints) {
              final iconSize = metrics.artSize(
                constraints.maxWidth < 180 ? 36 : BuyerIconTokens.feature + 4,
              );
              return Row(
                children: [
                  Expanded(
                    child: HocalistEventFeedback<int>(
                      key: const Key('buyerRewardCreditFeedback'),
                      value: earnedMinor,
                      isNewEvent: (previous, current) => current > previous,
                      duration: const Duration(milliseconds: 1000),
                      builder: (context, progress, child) {
                        final intensity = 1 - Curves.easeIn.transform(progress);
                        final highlight = HocalistPalette.surface(
                          context,
                          const Color(0xffffeab0),
                        );
                        return Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: highlight.withValues(alpha: intensity),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: child,
                          ),
                        );
                      },
                      child: Text(
                        amount,
                        style: _text(
                          context,
                          size: 23,
                          weight: FontWeight.w700,
                          color: _blue,
                        ),
                      ),
                    ),
                  ),
                  BuyerAssetIcon(
                    asset: '$_approvedAssetRoot/dashboard-trophy.png',
                    slotSize: iconSize,
                  ),
                ],
              );
            },
          ),
          SizedBox(height: metrics.geometry(5)),
          Text(detail, style: _text(context, size: 10.5, color: _muted)),
          SizedBox(height: metrics.geometry(6)),
          if (alignActionToBottom) const Spacer(),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              backgroundColor: HocalistPalette.surface(context, _lavender),
              foregroundColor: HocalistPalette.text(context, _blue),
              minimumSize: metrics.geometrySize(const Size(0, 30)),
              padding: metrics.geometryInsets(
                const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(metrics.geometry(99)),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'View all rewards  ›',
              style: _text(
                context,
                size: 10.5,
                weight: FontWeight.w700,
                color: _blue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedPendingCard extends StatelessWidget {
  const _ApprovedPendingCard({
    this.amount = '\$24.80',
    this.detail = 'Pay date: May 20, 2025',
    this.realMode = false,
  });

  final String amount;
  final String detail;
  final bool realMode;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return _ApprovedDashboardCard(
      key: const ValueKey('approved-pending-rewards-card'),
      referenceHeight: 144,
      padding: metrics.geometryInsets(const EdgeInsets.fromLTRB(10, 10, 10, 8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            realMode ? 'Rewards on hold  ⓘ' : 'Sample estimates  ⓘ',
            style: _text(
              context,
              size: 10.5,
              weight: FontWeight.w700,
              color: _navy,
            ),
          ),
          SizedBox(height: metrics.geometry(3)),
          LayoutBuilder(
            builder: (context, constraints) {
              final iconSize = metrics.artSize(
                constraints.maxWidth < 180 ? 36 : BuyerIconTokens.feature + 4,
              );
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      amount,
                      style: _text(
                        context,
                        size: 23,
                        weight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ),
                  BuyerAssetIcon(
                    asset: '$_approvedAssetRoot/dashboard-calendar.png',
                    slotSize: iconSize,
                  ),
                ],
              );
            },
          ),
          SizedBox(height: metrics.geometry(3)),
          Text(detail, style: _text(context, size: 10.5, color: _muted)),
          if (!realMode) ...[
            SizedBox(height: metrics.geometry(4)),
            ClipRRect(
              borderRadius: BorderRadius.circular(metrics.geometry(99)),
              child: LinearProgressIndicator(
                value: .992,
                minHeight: metrics.geometry(6),
                backgroundColor: HocalistPalette.surface(context, _lavender),
                valueColor: AlwaysStoppedAnimation<Color>(_blue),
              ),
            ),
            SizedBox(height: metrics.geometry(2)),
            Text(
              '\$24.80 of \$25.00',
              style: _text(
                context,
                size: 10.5,
                weight: FontWeight.w700,
                color: _navy,
              ),
            ),
            Text(
              '\$0.20 to minimum',
              style: _text(context, size: 10, color: _muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedPostRequest extends StatelessWidget {
  const _ApprovedPostRequest({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Material(
      color: HocalistPalette.surface(context, const Color(0xfffbfaff)),
      borderRadius: BorderRadius.circular(metrics.geometry(8)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(metrics.geometry(8)),
        child: Container(
          key: const ValueKey('approved-dashboard-post-request'),
          padding: metrics.geometryInsets(
            const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(metrics.geometry(8)),
            border: Border.all(
              color: HocalistPalette.border(context, const Color(0xffa997ff)),
              width: metrics.geometry(1),
            ),
          ),
          child: Row(
            children: [
              BuyerAssetIcon(
                    asset: '$_approvedAssetRoot/dashboard-plus.png',
                    slotSize: metrics.artSize(BuyerIconTokens.feature - 2),
              ),
              SizedBox(width: metrics.geometry(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Post a new request',
                      style: _text(
                        context,
                        size: 12.5,
                        weight: FontWeight.w800,
                        color: _blue,
                      ),
                    ),
                    SizedBox(height: metrics.geometry(2)),
                    Text(
                      'Need something else? Post another product or service.',
                      maxLines: metrics.screenshotLocked ? 1 : null,
                      style: _text(context, size: 10, color: _muted),
                    ),
                  ],
                ),
              ),
              Text('›', style: _text(context, size: 23, color: _blue)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact loading/error/empty notice for the real dashboard request list.
class _ApprovedDashboardNotice extends StatelessWidget {
  const _ApprovedDashboardNotice({
    required this.message,
    this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      padding: EdgeInsets.all(metrics.geometry(10)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, _lavender),
        borderRadius: BorderRadius.circular(metrics.geometry(9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: _text(
              context,
              size: 10.5,
              weight: FontWeight.w700,
              color: _navy,
            ),
          ),
          if (onRetry != null) ...[
            SizedBox(height: metrics.geometry(2)),
            TextButton(
              key: const Key('buyerRequestsRetry'),
              onPressed: onRetry,
              style: TextButton.styleFrom(
                minimumSize: Size(0, metrics.geometry(32)),
                padding: EdgeInsets.zero,
                foregroundColor: HocalistPalette.text(context, _blue),
              ),
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Designed empty card that keeps an approved section's place and card
/// geometry when an authoritative list is genuinely empty.
class _ApprovedEmptySectionCard extends StatelessWidget {
  const _ApprovedEmptySectionCard({
    required this.asset,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String asset;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final heading = Text(
      title,
      style: _text(context, size: 12, weight: FontWeight.w800, color: _navy),
    );
    final description = Text(
      body,
      style: _text(context, size: 10, weight: FontWeight.w500, color: _muted, height: 1.35),
    );
    final action = actionLabel == null || onAction == null
        ? null
        : TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              backgroundColor: HocalistPalette.surface(context, _lavender),
              minimumSize: Size(0, metrics.geometry(34)),
              padding: metrics.geometryInsets(
                const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel!,
              style: _text(context, size: 10.5, weight: FontWeight.w700, color: _blue),
            ),
          );

    return Container(
      padding: EdgeInsets.all(metrics.geometry(12)),
      decoration: _panelDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BuyerAssetIcon(
            asset: '$_approvedAssetRoot/$asset',
            slotSize: metrics.artSize(44),
          ),
          SizedBox(width: metrics.geometry(9)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = action != null && constraints.maxWidth < 360;
                final copy = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading,
                    if (!compact) ...[
                      SizedBox(height: metrics.geometry(3)),
                      description,
                    ],
                  ],
                );
                if (action == null) return copy;
                final row = Row(
                  children: [
                    Expanded(child: copy),
                    SizedBox(width: metrics.geometry(8)),
                    action,
                  ],
                );
                if (!compact) return row;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [row, SizedBox(height: metrics.geometry(3)), description],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedActiveRequest extends StatefulWidget {
  const _ApprovedActiveRequest({
    required this.title,
    required this.onDetails,
    required this.onOffers,
    this.showOffers = true,
    this.onClose,
    this.onPin,
    this.metadata,
    this.submittedOfferIds,
    this.hasNewOffers = false,
    super.key,
  });

  final String title;
  final VoidCallback onDetails;
  final VoidCallback onOffers;
  final bool showOffers;
  final VoidCallback? onClose;
  final VoidCallback? onPin;
  final ({String detail, String? offerCount})? metadata;
  final Set<String>? submittedOfferIds;
  final bool hasNewOffers;

  @override
  State<_ApprovedActiveRequest> createState() => _ApprovedActiveRequestState();
}

class _ApprovedActiveRequestState extends State<_ApprovedActiveRequest> {
  static const double _pinSwipeThreshold = 48;
  double _dragDistance = 0;

  Widget _summary(BuildContext context, ApprovedReplicaMetrics metrics) {
    final detail =
        widget.metadata?.detail ?? 'Posted on May 13    2 offers received';
    final count = widget.metadata?.offerCount;
    final style = _text(
      context,
      size: 9.5,
      color: widget.hasNewOffers ? _blue : _muted,
      weight: widget.hasNewOffers ? FontWeight.w700 : FontWeight.w400,
    );
    return HocalistEventFeedback<Set<String>>(
      key: const Key('buyerNewOfferFeedback'),
      value: widget.submittedOfferIds,
      isNewEvent: (previous, current) => current.difference(previous).isNotEmpty,
      duration: const Duration(milliseconds: 440),
      builder: (context, progress, child) {
        if (count == null) return child;
        final numberEnd = count.indexOf(' ');
        final pulse = progress < 0.4
            ? Curves.easeOut.transform(progress / 0.4)
            : 1 - Curves.easeInOut.transform((progress - 0.4) / 0.6);
        return Text.rich(
          TextSpan(children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Transform.scale(
                scale: 1 + 0.12 * pulse,
                child: Text(count.substring(0, numberEnd), style: style),
              ),
            ),
            TextSpan(text: '${count.substring(numberEnd)}$detail'),
          ]),
          semanticsLabel: '$count$detail',
          maxLines: metrics.screenshotLocked ? 1 : null,
          style: style,
        );
      },
      child: Text(
        '${count ?? ''}$detail',
        maxLines: metrics.screenshotLocked ? 1 : null,
        style: style,
      ),
    );
  }

  void _showOptions() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheet) => _ApprovedBuyerFlowSheet(
      icon: Icons.edit_note_rounded,
      title: 'Request options',
      subtitle: widget.title,
      onClose: () => Navigator.pop(sheet),
      children: [
        BuyerPrimaryButton(
          label: 'Edit request',
          onPressed: () {
            Navigator.pop(sheet);
            widget.onDetails();
          },
        ),
        if (widget.onClose != null) ...[
          const SizedBox(height: 12),
          BuyerSecondaryButton(
            label: 'Close request',
            onPressed: () {
              Navigator.pop(sheet);
              widget.onClose?.call();
            },
          ),
        ],
      ],
    ),
  );

  void _resetDrag() => setState(() => _dragDistance = 0);

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final onPin = widget.onPin;
    return _ApprovedDashboardCard(
      key: const ValueKey('approved-active-request-card'),
      padding: EdgeInsets.zero,
      child: Semantics(
        hint: widget.showOffers ? 'Opens offers' : null,
        customSemanticsActions: onPin == null
            ? null
            : {const CustomSemanticsAction(label: 'Show purchase PIN'): onPin},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: onPin == null
              ? null
              : (details) => setState(() {
                  _dragDistance = (_dragDistance + details.delta.dx)
                      .clamp(-72.0, 0.0);
                }),
          onHorizontalDragEnd: onPin == null
              ? null
              : (_) {
                  final showPin = _dragDistance <= -_pinSwipeThreshold;
                  _resetDrag();
                  if (showPin) onPin();
                },
          onHorizontalDragCancel: onPin == null ? null : _resetDrag,
          child: InkWell(
            onLongPress: _showOptions,
            onTap: widget.showOffers ? widget.onOffers : null,
            borderRadius: BorderRadius.circular(metrics.geometry(9)),
            child: ClipRect(
              child: Transform.translate(
                offset: Offset(_dragDistance, 0),
                child: Padding(
                  padding: metrics.geometryInsets(
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  child: Row(
                    children: [
                      BuyerAssetIcon(
                        asset: '$_approvedAssetRoot/dashboard-clipboard.png',
                        slotSize: metrics.artSize(44),
                      ),
                      SizedBox(width: metrics.geometry(8)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: metrics.accessibilityReflow ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: _text(
                                context,
                                size: 14,
                                weight: FontWeight.w800,
                                color: _navy,
                              ),
                            ),
                            SizedBox(height: metrics.geometry(2)),
                            _summary(context, metrics),
                          ],
                        ),
                      ),
                      if (widget.showOffers)
                        Icon(
                          Icons.chevron_right,
                          color: HocalistPalette.text(context, _blue),
                          size: metrics.artSize(18),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
class LockedTodayMeetupCard extends StatelessWidget {
  const LockedTodayMeetupCard({
    this.seller = false,
    this.loading = false,
    this.unavailable = false,
    super.key,
  });

  final bool seller;
  final bool loading;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final palette = MarketplaceColors.of(
      context,
      surface: MarketplaceSurface.meetup,
    );
    final status = loading
        ? 'Checking today’s meetups…'
        : unavailable
        ? 'Meetup status unavailable'
        : 'No meetup today';
    final counterpart = seller ? 'buyer' : 'seller';
    final disabledFill = palette.dark
        ? const Color(0xff413758)
        : const Color(0xffe6dff6);
    final pin = MarketplaceButton(
      label: seller ? 'Type buyer’s PIN' : 'Show purchase PIN',
      onPressed: null,
      icon: Icons.key_outlined,
      background: disabledFill,
      foreground: palette.muted,
      keepColorsWhenDisabled: true,
      fontSize: 13,
    );
    final manage = MarketplaceButton(
      label: 'Manage',
      onPressed: null,
      icon: Icons.tune,
      background: Colors.transparent,
      foreground: palette.muted,
      keepColorsWhenDisabled: true,
      border: BorderSide(color: palette.border),
      fontSize: 13,
    );

    return Container(
      key: Key(seller ? 'seller-locked-meetup' : 'buyer-locked-meetup'),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.dark
            ? const Color(0xff312946)
            : const Color(0xffefebfa),
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.event_outlined, size: 14, color: palette.muted),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            status,
                            style: MarketplaceTypography.text(
                              context, 12, palette.muted, weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Your meetup',
                      style: MarketplaceTypography.text(
                        context, 20, palette.ink,
                        weight: FontWeight.w700, height: 1.15,
                      ).copyWith(letterSpacing: -.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                label: 'Meetup tools locked',
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: palette.paper,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.border),
                  ),
                  child: Icon(Icons.lock_outline, size: 20, color: palette.brand),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'When a meetup for today is confirmed, you’ll find the $counterpart’s details and PIN tools here.',
            style: MarketplaceTypography.text(context, 13, palette.muted),
          ),
          const SizedBox(height: 10),
          if (MediaQuery.textScalerOf(context).scale(1) > 1.35) ...[
            pin,
            const SizedBox(height: 6),
            manage,
          ] else
            Row(
              children: [
                Expanded(flex: 7, child: pin),
                const SizedBox(width: 7),
                Expanded(flex: 4, child: manage),
              ],
            ),
        ],
      ),
    );
  }
}

class TodayMeetupCard extends StatefulWidget {
  const TodayMeetupCard({
    required this.meeting,
    required this.onPin,
    this.onManage,
    this.onOpenManage,
    this.onShare,
    this.loadVehicle,
    this.onDirections,
    this.onCall,
    this.onChat,
    this.requestTitle,
    required this.counterpartName,
    this.counterpartProfileId,
    this.loadCounterpart,
    this.seller = false,
    super.key,
  });

  final MeetingView meeting;
  final String? requestTitle;
  final String counterpartName;
  final String? counterpartProfileId;
  final BuyerDealSellerLoader? loadCounterpart;
  final bool seller;
  final VoidCallback onPin;
  final ValueChanged<BuyerMeetupChange>? onManage;
  final VoidCallback? onOpenManage;
  final VoidCallback? onShare;
  final Future<Map<String, dynamic>?> Function()? loadVehicle;
  final VoidCallback? onDirections, onCall, onChat;

  @override
  State<TodayMeetupCard> createState() => _TodayMeetupCardState();
}

class _TodayMeetupCardState extends State<TodayMeetupCard> {
  bool _manageOpen = false;
  final _panelKey = GlobalKey();

  Widget? _vehicleDetails() {
    final load = widget.loadVehicle;
    return load == null ? null : MeetupCounterpartVehicle(load: load, seller: widget.seller);
  }

  void _closeManage() {
    if (_manageOpen) setState(() => _manageOpen = false);
  }

  void _toggleManage() {
    setState(() => _manageOpen = !_manageOpen);
    if (!_manageOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _panelKey.currentContext;
      if (!mounted || !_manageOpen || panel == null) return;
      Scrollable.ensureVisible(panel, duration: const Duration(milliseconds: 180), alignment: .72);
    });
  }

  TextStyle _cardText(double size, Color color, {
    FontWeight weight = FontWeight.w400, double height = 1.35,
  }) => MarketplaceTypography.text(context, size, color, weight: weight, height: height);

  @override
  Widget build(BuildContext context) {
    final meeting = widget.meeting;
    final schedule = meeting.acceptedSchedule!;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: schedule.startTime.hour, minute: schedule.startTime.minute),
    );
    final place = BuyerOfferView.formatPlaceLabel(address: schedule.placeAddress, label: schedule.placeLabel);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = MarketplaceColors.of(context, surface: MarketplaceSurface.meetup);
    final ink = palette.ink;
    final muted = palette.muted;
    final purple = palette.brand;
    final surface = palette.paper;
    final primary = palette.primary;
    final outline = dark ? const Color(0xff8e77c9) : const Color(0xffa99bd8);
    Widget action(String label, IconData icon, VoidCallback run, {
      required Color background, required Color foreground,
      BorderSide? border, double fontSize = 12,
    }) => MarketplaceButton(label: label, onPressed: run,
      background: background, foreground: foreground, border: border,
      fontSize: fontSize, lineHeight: 1.2, icon: icon,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4));
    final quickActions = <Widget>[
      if (widget.onDirections != null)
        action('Maps', Icons.map_outlined, () { _closeManage(); widget.onDirections!(); },
          background: surface, foreground: purple),
      if (widget.onCall != null)
        action('Call', Icons.phone_outlined, () { _closeManage(); widget.onCall!(); },
          background: surface, foreground: purple),
      if (widget.onChat != null)
        action('Chat', Icons.chat_bubble_outline_rounded, () { _closeManage(); widget.onChat!(); },
          background: surface, foreground: purple),
    ];
    return Container(
      key: Key(widget.seller ? 'seller-today-meetup' : 'buyer-today-meetup'),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xff322452), Color(0xff282041)]
              : const [Color(0xfff1edff), Color(0xffe9e2fe)],
        ),
        border: Border.all(color: dark ? const Color(0xff38324f) : const Color(0xffe7e1f4)),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Row(children: [
            Expanded(child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.event_outlined, size: 14, color: purple),
                  const SizedBox(width: 5),
                  Flexible(child: Text('Today · $time',
                    style: _cardText(12, purple, weight: FontWeight.w700))),
                ]),
                const SizedBox(height: 5),
                Text('Your meetup is today', style: _cardText(20, ink, weight: FontWeight.w700, height: 1.15)
                    .copyWith(letterSpacing: -.4)),
              ],
            )),
            const SizedBox(width: 9),
            SizedBox(width: 72, child: BuyerDealSellerHeader(
              name: widget.counterpartName,
              profileId: widget.counterpartProfileId,
              load: widget.loadCounterpart,
              stackedIdentity: true,
            )),
          ]),
        ),
        if (widget.requestTitle != null) ...[
          const SizedBox(height: 5),
          Text(widget.requestTitle!, style: _cardText(14, ink, weight: FontWeight.w600)),
        ],
        const SizedBox(height: 5),
        Row(children: [
          Icon(Icons.location_on_outlined, size: 14, color: muted),
          const SizedBox(width: 5),
          Expanded(child: Text(place, style: _cardText(12, muted))),
        ]),
        if (quickActions.isNotEmpty) ...[
          const SizedBox(height: 11),
          Row(children: [
            for (var index = 0; index < quickActions.length; index++) ...[
              if (index > 0) const SizedBox(width: 7),
              Expanded(child: quickActions[index]),
            ],
          ]),
        ],
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          final pin = action(widget.seller ? 'Type buyer’s PIN' : 'Show purchase PIN',
            Icons.key_outlined, () { _closeManage(); widget.onPin(); },
            background: primary, foreground: Colors.white, fontSize: 13);
          if (widget.onManage == null && widget.onOpenManage == null && widget.onShare == null) return pin;
          final manage = action('Manage', Icons.tune,
            widget.onShare != null ? _toggleManage : widget.onOpenManage ?? _toggleManage,
            background: Colors.transparent, foreground: purple,
            border: BorderSide(color: outline), fontSize: 13);
          if (MediaQuery.textScalerOf(context).scale(1) > 1.35) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              pin, const SizedBox(height: 6), manage,
            ]);
          }
          return Row(children: [
            Expanded(flex: 7, child: pin),
            const SizedBox(width: 7),
            Expanded(flex: 4, child: manage),
          ]);
        }),
        if (meeting.pendingSchedule case final pending?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _proposalStatus(pending.proposedByUserId == meeting.buyerUserId),
              style: _cardText(12, purple, weight: FontWeight.w600),
            ),
          ),
        if (_manageOpen && widget.onManage != null) ...[
          const SizedBox(height: 8),
          BuyerMeetupManagePanel(
            key: _panelKey,
            canReschedule: !meeting.hasPendingSchedule,
            onClose: _closeManage,
            vehicleDetails: _vehicleDetails(),
            onShare: widget.onShare == null ? null : () {
              _closeManage();
              widget.onShare?.call();
            },
            onContinue: (change) {
              _closeManage();
              widget.onManage?.call(change);
            },
          ),
        ],
        if (_manageOpen && widget.onManage == null && widget.onShare != null)
          Column(
            key: _panelKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_vehicleDetails() case final vehicle?) vehicle,
              TextButton.icon(
                icon: const Icon(Icons.share_outlined), label: const Text('Share meetup'),
                onPressed: () { _closeManage(); widget.onShare?.call(); },
              ),
              if (widget.onOpenManage != null)
                TextButton(
                  onPressed: () { _closeManage(); widget.onOpenManage?.call(); },
                  child: const Text('Manage meetup details'),
                ),
            ],
          ),
      ]),
    );
  }

  String _proposalStatus(bool proposedByBuyer) {
    final other = widget.seller ? 'buyer' : 'seller';
    return proposedByBuyer != widget.seller
        ? 'Waiting for $other confirmation. Your original meetup is still scheduled.'
        : 'The $other proposed a change. Your original meetup is still scheduled.';
  }
}

class _BuyerHomeSectionLink extends StatelessWidget {
  const _BuyerHomeSectionLink({required this.onPressed});
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => TextButton(onPressed: onPressed,
    style: TextButton.styleFrom(minimumSize: Size.zero,
      padding: _replicaMetrics(context).geometryInsets(const EdgeInsets.all(4)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    child: Text('View all', style: _text(context, size: 13,
      weight: FontWeight.w700, color: _blue)));
}

class _BuyerNegotiationsPanel extends StatelessWidget {
  const _BuyerNegotiationsPanel({required this.offers, required this.meetings,
    required this.loading, required this.error, this.onRetry, this.onOpen,
    this.onAccept, this.onOptions, this.loadSeller, this.onViewAll, this.presentOffer});
  final List<Offer> offers;
  final List<MeetingView> meetings;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry, onViewAll;
  final ValueChanged<Offer>? onOpen, onAccept, onOptions;
  final BuyerDealSellerLoader? loadSeller;
  final BuyerOfferView Function(Offer)? presentOffer;

  @override
  Widget build(BuildContext context) {
    final negotiating = offers.where((offer) =>
      (offer.status == OfferStatus.submitted || offer.status == OfferStatus.selected) &&
      !offer.requestClosed &&
      !meetings.any((m) => m.offerId == offer.id && (m.hasAcceptedSchedule || m.isCancelled))).toList();
    if (!loading && error == null && negotiating.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('Deals in progress', style: _text(context, size: 14, weight: FontWeight.w800, color: _navy))),
        _BuyerHomeSectionLink(onPressed: onViewAll),
      ]),
      if (loading) const BuyerProgressStrip(label: 'Loading your conversations…')
      else if (error != null) BuyerStateNotice(title: 'Conversations could not be loaded',
        icon: Icons.chat_bubble_outline, body: error, onAction: onRetry, actionLabel: 'Retry')
      else for (final offer in negotiating.take(3)) BuyerDealCard(
        key: ValueKey('home-negotiation-${offer.id}'),
        sellerName: offer.sellerDisplayName ?? 'Seller', sellerProfileId: offer.sellerProfileId,
        loadSeller: loadSeller, title: offer.requestTitle ?? 'Your request',
        price: BuyerOfferView.fromOffer(offer, agreedTerms: true).priceLabel,
        meeting: (presentOffer?.call(offer) ?? BuyerOfferView.fromOffer(offer, agreedTerms: true)).meetingLabel,
        place: (presentOffer?.call(offer) ?? BuyerOfferView.fromOffer(offer, agreedTerms: true)).placeLabel,
        distanceLabel: presentOffer?.call(offer).distanceLabel,
        message: (offer.acceptedRevision ?? offer.latestRevision).terms.message,
        photos: (offer.acceptedRevision ?? offer.latestRevision).terms.imageMediaIds,
        onChat: onOpen == null ? null : () => onOpen!(offer),
        onAccept: onAccept == null ? null : () => onAccept!(offer),
        onOptions: onOptions == null ? null : () => onOptions!(offer),
      ),
    ]);
  }
}

class _BuyerHomeMeetingSummary extends StatefulWidget {
  const _BuyerHomeMeetingSummary({
    required this.meeting,
    this.offer,
    this.onMessage,
    this.onManage,
    this.loadSeller,
    super.key,
  });

  final MeetingView meeting;
  final Offer? offer;
  final ValueChanged<MeetingView>? onMessage;
  final void Function(MeetingView, String, BuyerMeetupChange)? onManage;
  final BuyerDealSellerLoader? loadSeller;

  @override
  State<_BuyerHomeMeetingSummary> createState() =>
      _BuyerHomeMeetingSummaryState();
}

class _BuyerHomeMeetingSummaryState extends State<_BuyerHomeMeetingSummary> {
  bool _manageOpen = false;
  final _panelKey = GlobalKey();

  void _toggleManage() {
    setState(() => _manageOpen = !_manageOpen);
    if (!_manageOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _panelKey.currentContext;
      if (!mounted || !_manageOpen || panel == null) return;
      Scrollable.ensureVisible(
        panel,
        duration: const Duration(milliseconds: 180),
        alignment: .72,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final meeting = widget.meeting;
    final offer = widget.offer;
    final schedule = meeting.acceptedSchedule ?? meeting.pendingSchedule;
    final terms = (offer?.acceptedRevision ?? offer?.latestRevision)?.terms;
    final image = terms?.imageMediaIds.firstOrNull;
    final sellerName = offer?.sellerDisplayName ?? 'Your seller';
    final message = widget.onMessage;
    final manage = meeting.hasAcceptedSchedule ? widget.onManage : null;
    final price =
        meeting.offerSummary?.priceLabel ??
        (offer == null
            ? null
            : BuyerOfferView.fromOffer(offer, agreedTerms: true).priceLabel);
    final soft = HocalistPalette.surface(context, BuyerUiTokens.softSurface);
    final border = HocalistPalette.border(context, BuyerUiTokens.border);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BuyerDealSellerHeader(
          name: sellerName,
          profileId: offer?.sellerProfileId,
          load: widget.loadSeller,
          showSales: false,
          compact: true,
          sellerLabelBelow: true,
          trailing: message == null
              ? null
              : IconButton(
                  key: const ValueKey('buyer-upcoming-meetup-message'),
                  tooltip: 'Chat with seller',
                  onPressed: () => message(meeting),
                  icon: dealArtwork('nav-chats', size: 24),
                ),
        ),
        Divider(height: 16, color: border),
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: image == null
                  ? const ListingImagePlaceholder(size: 74)
                  : PrivateRemoteImage(
                      id: image,
                      size: 74,
                      showWholeImage: true,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meeting.offerSummary?.title ??
                        offer?.requestTitle ??
                        'Meeting',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: dealText(context, 14, bold: true),
                  ),
                  if (price != null) ...[
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: soft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const BuyerAssetIcon(
                            asset: 'assets/post_request/field-title-tag.png',
                            slotSize: 16,
                          ),
                          Text(
                            price,
                            style: dealText(
                              context,
                              20,
                              bold: true,
                              color: BuyerUiTokens.action,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (schedule != null) ...[
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: soft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final time = _UpcomingMeetingFact(
                  asset: 'offers-calendar',
                  label: 'Meet-up',
                  value: BuyerOfferView.formatSchedule(
                    LocalSchedule(
                      date: schedule.date,
                      startTime: schedule.startTime,
                      timezoneId: schedule.timezoneId,
                      occurrence: schedule.occurrence,
                    ),
                  ),
                );
                final place = _UpcomingMeetingFact(
                  asset: 'detail-location',
                  label: 'Meet-up place',
                  value: BuyerOfferView.formatPlaceLabel(
                    address: schedule.placeAddress,
                    label: schedule.placeLabel,
                  ),
                );
                if (constraints.maxWidth < 220 ||
                    MediaQuery.textScalerOf(context).scale(14) >= 20) {
                  return Column(
                    children: [time, const SizedBox(height: 6), place],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 4, child: time),
                      VerticalDivider(width: 12, thickness: 1, color: border),
                      Expanded(flex: 5, child: place),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
        if (meeting.hasPendingSchedule)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              meeting.hasAcceptedSchedule
                  ? 'Change awaiting agreement · original details shown'
                  : 'Awaiting agreement',
              style: _text(context, size: 11, color: _muted),
            ),
          ),
        if (manage != null) ...[
          const SizedBox(height: 9),
          OutlinedButton(
            key: const ValueKey('buyer-upcoming-meetup-manage'),
            onPressed: _toggleManage,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 46),
              backgroundColor: soft,
              side: BorderSide(color: HocalistPalette.border(context, _blue)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: Text(
              'Manage',
              style: dealText(
                context,
                14,
                bold: true,
                color: BuyerUiTokens.action,
              ),
            ),
          ),
          if (_manageOpen) ...[
            const SizedBox(height: 7),
            BuyerMeetupManagePanel(
              key: _panelKey,
              canReschedule: !meeting.hasPendingSchedule,
              onClose: _toggleManage,
              onContinue: (change) {
                _toggleManage();
                manage(meeting, sellerName, change);
              },
            ),
          ],
        ],
      ],
    );
  }
}

class _UpcomingMeetingFact extends StatelessWidget {
  const _UpcomingMeetingFact({
    required this.asset,
    required this.label,
    required this.value,
  });

  final String asset;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      dealArtwork(asset, size: 15),
      const SizedBox(width: 5),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: dealText(context, 10, color: BuyerUiTokens.muted),
            ),
            Text(value, style: dealText(context, 11)),
          ],
        ),
      ),
    ],
  );
}

class _ApprovedRealMeetingsPanel extends StatelessWidget {
  const _ApprovedRealMeetingsPanel({
    required this.meetings,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpen,
    this.past = false,
    this.limit = 3,
    this.onReport,
    this.homeOffers = const [],
    this.loadSeller,
    this.onMessage,
    this.onManage,
  });

  final List<MeetingView> meetings;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final ValueChanged<MeetingView>? onOpen;
  final bool past;
  final int? limit;
  final Future<bool> Function(MeetingView)? onReport;
  final List<Offer> homeOffers;
  final BuyerDealSellerLoader? loadSeller;
  final ValueChanged<MeetingView>? onMessage;
  final void Function(MeetingView, String, BuyerMeetupChange)? onManage;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const _ApprovedDashboardNotice(
        key: Key('buyerMeetingsLoading'),
        message: 'Loading your meetings…',
      );
    }
    if (error != null) {
      return _ApprovedDashboardNotice(
        key: const Key('buyerMeetingsError'),
        message: error!,
        onRetry: onRetry,
      );
    }
    final now = DateTime.now();
    final matching = meetings.where((meeting) => past
        ? meeting.isPastAcceptedAt(now)
        : meeting.isUpcomingAt(now));
    final rows = limit == null ? matching : matching.take(limit!);
    if (rows.isEmpty && past) {
      return const _ApprovedEmptySectionCard(
        asset: 'dashboard-calendar.png',
        title: 'No past meetings to follow up',
        body: 'Agreed meetings without a recorded purchase appear here after the PIN expires.',
      );
    }
    if (rows.isEmpty) {
      return const _ApprovedEmptySectionCard(
        key: Key('buyerMeetingsEmpty'),
        asset: 'dashboard-calendar.png',
        title: 'No upcoming meetings yet',
        body:
            'Agreed meetings appear here after you select a seller and confirm '
            'a time.',
      );
    }
    final metrics = _replicaMetrics(context);
    return Container(
      key: const Key('buyerRealMeetings'),
      decoration: past ? _panelDecoration(context) : null,
      child: Column(
        children: [
          for (final meeting in rows)
            Container(
              margin: EdgeInsets.only(
                bottom: past || meeting == rows.last ? 0 : metrics.geometry(12),
              ),
              decoration: past ? null : onManage == null
                  ? _panelDecoration(context)
                  : _panelDecoration(context).copyWith(
                      borderRadius: BorderRadius.circular(18),
                    ),
              child: InkWell(
              key: ValueKey('buyerMeeting-${meeting.meetingId}'),
              borderRadius: BorderRadius.circular(onManage == null ? metrics.geometry(14) : 18),
              onTap: onOpen == null ? null : () => onOpen!(meeting),
              child: Padding(
                padding: metrics.geometryInsets(
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!past && (onMessage != null || onManage != null)) ...[
                      _BuyerHomeMeetingSummary(
                        key: ValueKey('buyer-upcoming-summary-${meeting.meetingId}'),
                        loadSeller: loadSeller,
                        meeting: meeting,
                        offer: homeOffers.where((o) => o.id == meeting.offerId).firstOrNull,
                        onMessage: onMessage,
                        onManage: onManage,
                      ),
                    ] else ...[
                    Text(
                      meeting.offerSummary?.title ?? 'Meeting',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(
                        context,
                        size: 12,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    if (meeting.acceptedSchedule ?? meeting.pendingSchedule
                        case final schedule?) ...[
                      Text(
                        '${schedule.date} · ${schedule.startTime} · ${schedule.timezoneId}',
                        style: _text(context, size: 10.5, color: _muted),
                      ),
                      Text(
                          BuyerOfferView.formatPlaceLabel(address: schedule.placeAddress, label: schedule.placeLabel),
                          style: _text(context, size: 10.5, color: _muted),
                        ),
                    ],
                    Text(past ? 'No purchase recorded' : meeting.latestProposalDeclined ? meeting.declinedProposalMessage : switch (meeting.status) {
                      'accepted' => 'Confirmed',
                      'proposed' => 'Proposed',
                      'reschedule_proposed' => 'Reschedule requested',
                      _ => 'Awaiting update',
                    }, style: _text(context, size: 10, color: _blue)),
                    ],
                    if (past && onReport != null)
                      _PastPurchaseReport(
                        key: ValueKey(meeting.meetingId),
                        meeting: meeting,
                        submit: onReport!,
                      ),
                  ],
                ),
              ),
            ),
            ),
        ],
      ),
    );
  }
}

class _PastPurchaseReport extends StatefulWidget {
  const _PastPurchaseReport({required this.meeting, required this.submit, super.key});

  final MeetingView meeting;
  final Future<bool> Function(MeetingView) submit;

  @override
  State<_PastPurchaseReport> createState() => _PastPurchaseReportState();
}

class _PastPurchaseReportState extends State<_PastPurchaseReport> {
  bool _sending = false;
  bool _sent = false;
  bool _failed = false;

  Future<void> _report() async {
    final meeting = widget.meeting;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheet) => _ApprovedBuyerFlowSheet(
        icon: Icons.receipt_long_outlined,
        title: 'Report unconfirmed purchase',
        subtitle: 'Did you complete this purchase without the seller confirming your PIN?',
        onClose: () => Navigator.pop(sheet, false),
        children: [
          _ApprovedDetailSurface(child: Text(meeting.offerSummary?.title ?? 'Meeting on ${meeting.acceptedSchedule!.date}')),
          const SizedBox(height: 12),
          BuyerPrimaryButton(label: 'Send report', onPressed: () => Navigator.pop(sheet, true)),
        ],
      ),
    );
    if (!mounted || confirmed != true || _sending || _sent) return;
    setState(() { _sending = true; _failed = false; });
    var sent = false;
    try {
      sent = await widget.submit(meeting);
    } finally {
      if (mounted) setState(() { _sending = false; _sent = sent; _failed = !sent; });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (_failed) const Text('Could not send your report. Please try again.'),
      TextButton.icon(
        onPressed: _sending || _sent ? null : _report,
        icon: Icon(_sent ? Icons.check_circle_outline : Icons.flag_outlined, size: 17),
        label: Text(_sent ? 'Report sent to support' : _sending ? 'Sending report…' : 'Report unconfirmed purchase'),
      ),
    ],
  );
}

class _ApprovedUpcomingMeetingsPanel extends StatelessWidget {
  const _ApprovedUpcomingMeetingsPanel({
    required this.onTap,
    required this.meetingConfirmed,
  });

  final VoidCallback onTap;
  final bool meetingConfirmed;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final meetings = [
      _ApprovedMeeting(
        day: '17',
        weekday: 'SAT',
        initials: 'NT',
        seller: 'Northside Tech',
        item: 'Samsung TV 65"',
        location: 'Starbucks – Main St.',
        time: 'May 17, 2025  •  2:00 PM',
        status: meetingConfirmed ? 'On schedule' : 'Pending confirmation',
        statusColor: meetingConfirmed ? _green : _blue,
      ),
      const _ApprovedMeeting(
        day: '18',
        weekday: 'SUN',
        initials: 'LR',
        seller: 'Loop Resale',
        item: 'iPad Air 5, 256GB',
        location: 'Hocalist Safe Meet Center',
        time: 'May 18, 2025  •  11:00 AM',
        status: 'On schedule',
        statusColor: _green,
      ),
      const _ApprovedMeeting(
        day: '19',
        weekday: 'MON',
        initials: 'GB',
        seller: 'Gadget Buyer',
        item: 'MacBook Air M2',
        location: 'Your Home',
        time: 'May 19, 2025  •  4:00 PM',
        status: 'Pending confirmation',
        statusColor: _blue,
      ),
    ];
    return Container(
      key: const ValueKey('approved-upcoming-meetings-panel'),
      decoration: _panelDecoration(context),
      child: Column(
        children: [
          for (var index = 0; index < meetings.length; index++) ...[
            InkWell(
              key: ValueKey('approved-upcoming-meeting-$index'),
              onTap: onTap,
              child: Padding(
                padding: metrics.geometryInsets(
                  const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                ),
                child: _ApprovedMeetingRow(meeting: meetings[index]),
              ),
            ),
            if (index != meetings.length - 1)
              Divider(
                height: metrics.geometry(1),
                color: const Color(0xffedf0f8),
              ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedMeetingRow extends StatelessWidget {
  const _ApprovedMeetingRow({required this.meeting});

  final _ApprovedMeeting meeting;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 330;
        final date = Container(
          width: metrics.geometry(39),
          padding: EdgeInsets.only(bottom: metrics.geometry(4)),
          decoration: BoxDecoration(
            color: HocalistPalette.surface(context, const Color(0xfff2f1ff)),
            borderRadius: BorderRadius.circular(metrics.geometry(6)),
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: metrics.geometry(2)),
                decoration: BoxDecoration(
                  color: HocalistPalette.surface(context, _blue),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(metrics.geometry(6)),
                  ),
                ),
                child: Text(
                  'MAY',
                  textAlign: TextAlign.center,
                  style: _text(
                    context,
                    size: 7,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              Text(
                meeting.day,
                style: _text(
                  context,
                  size: 14,
                  weight: FontWeight.w800,
                  color: _navy,
                ),
              ),
              Text(
                meeting.weekday,
                style: _text(context, size: 7.5, color: _muted),
              ),
            ],
          ),
        );
        final identity = CircleAvatar(
          radius: metrics.geometry(17),
          backgroundColor: HocalistPalette.surface(context, Colors.black),
          child: Text(
            meeting.initials,
            style: _text(
              context,
              size: 10,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        );
        final details = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      meeting.seller,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(
                        context,
                        size: 10.5,
                        weight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                  ),
                  SizedBox(width: metrics.geometry(2)),
                  BuyerGlyphIcon(
                    icon: Icons.verified,
                    slotSize: metrics.geometry(11),
                    glyphSize: metrics.geometry(11),
                    color: HocalistPalette.text(context, _blue),
                  ),
                ],
              ),
              Text(
                meeting.item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _text(context, size: 9, color: _navy),
              ),
              SizedBox(height: metrics.geometry(1.5)),
              Row(
                children: [
                  BuyerGlyphIcon(
                    icon: Icons.location_on,
                    slotSize: metrics.geometry(9),
                    glyphSize: metrics.geometry(9),
                    color: HocalistPalette.text(context, _blue),
                  ),
                  SizedBox(width: metrics.geometry(2)),
                  Expanded(
                    child: Text(
                      meeting.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(context, size: 8, color: _muted),
                    ),
                  ),
                ],
              ),
              SizedBox(height: metrics.geometry(1.5)),
              Row(
                children: [
                  BuyerGlyphIcon(
                    icon: Icons.schedule,
                    slotSize: metrics.geometry(9),
                    glyphSize: metrics.geometry(9),
                    color: HocalistPalette.text(context, _blue),
                  ),
                  SizedBox(width: metrics.geometry(2)),
                  Expanded(
                    child: Text(
                      meeting.time,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(context, size: 8, color: _muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
        final action = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: metrics.geometry(6),
                vertical: metrics.geometry(3),
              ),
              decoration: BoxDecoration(
                color: HocalistPalette.surface(
                  context,
                  meeting.statusColor.withValues(alpha: 0.1),
                ),
                borderRadius: BorderRadius.circular(metrics.geometry(999)),
              ),
              child: Text(
                compact && meeting.status.startsWith('Pending')
                    ? 'Pending'
                    : meeting.status,
                style: _text(
                  context,
                  size: 7.5,
                  weight: FontWeight.w700,
                  color: meeting.statusColor,
                ),
              ),
            ),
            SizedBox(height: metrics.geometry(9)),
            Text(
              'View details  ›',
              style: _text(
                context,
                size: 8.5,
                weight: FontWeight.w700,
                color: _blue,
              ),
            ),
          ],
        );
        return Row(
          children: [
            date,
            SizedBox(width: metrics.geometry(9)),
            identity,
            SizedBox(width: metrics.geometry(9)),
            details,
            SizedBox(width: metrics.geometry(7)),
            action,
          ],
        );
      },
    );
  }
}

class _ApprovedMeeting {
  const _ApprovedMeeting({
    required this.day,
    required this.weekday,
    required this.initials,
    required this.seller,
    required this.item,
    required this.location,
    required this.time,
    required this.status,
    required this.statusColor,
  });

  final String day;
  final String weekday;
  final String initials;
  final String seller;
  final String item;
  final String location;
  final String time;
  final String status;
  final Color statusColor;
}

// Kept for the dedicated recent-activity route while the dashboard now shows
// upcoming meetings.
// ignore: unused_element
class _ApprovedActivityPanel extends StatelessWidget {
  const _ApprovedActivityPanel({required this.onTap});

  final VoidCallback onTap;

  static const _items = [
    _ApprovedActivity(
      'activity-chat.png',
      'Northside Tech sent you a new offer',
      '2 minutes ago',
      '\$420',
      _green,
    ),
    _ApprovedActivity(
      'activity-check.png',
      'Loop Resale accepted your request',
      '1 hour ago',
      '\$390',
      _green,
    ),
    _ApprovedActivity(
      'activity-star.png',
      'You earned a new review',
      'Yesterday',
      '★★★★★',
      Color(0xffffb300),
    ),
    _ApprovedActivity(
      'activity-reward.png',
      'Sample reward payout',
      '2 days ago',
      '\$24.80',
      _blue,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      key: const ValueKey('approved-dashboard-activity-panel'),
      decoration: _panelDecoration(context),
      child: Column(
        children: [
          for (var index = 0; index < _items.length; index++) ...[
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: metrics.geometryInsets(
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
                ),
                child: Row(
                  children: [
                    BuyerAssetIcon(
                      asset: '$_approvedAssetRoot/${_items[index].asset}',
                      slotSize: metrics.geometry(30),
                    ),
                    SizedBox(width: metrics.geometry(8)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _items[index].title,
                            style: _text(
                              context,
                              size: 10,
                              weight: FontWeight.w700,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: metrics.geometry(2)),
                          Text(
                            _items[index].time,
                            style: _text(context, size: 9, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: metrics.geometry(6)),
                    Text(
                      _items[index].value,
                      style: _text(
                        context,
                        size: _items[index].value.length > 5 ? 11 : 12,
                        weight: FontWeight.w700,
                        color: _items[index].color,
                      ),
                    ),
                    SizedBox(width: metrics.geometry(2)),
                    Text('›', style: _text(context, size: 20, color: _muted)),
                  ],
                ),
              ),
            ),
            if (index != _items.length - 1)
              Divider(
                height: metrics.geometry(1),
                indent: metrics.geometry(48),
                color: const Color(0xffedf0f8),
              ),
          ],
        ],
      ),
    );
  }
}

/// Home Recent activity section backed by safe inbox summaries. It keeps the
/// approved row grammar and distinguishes loading, error, empty and populated
/// states without inventing amounts, reviews or payout dates.
class _ApprovedRealActivityPanel extends StatelessWidget {
  const _ApprovedRealActivityPanel({
    required this.items,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpen,
    this.onOpenItem,
  });

  final List<ApprovedActivityView> items;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onOpen;
  final ValueChanged<ApprovedActivityView>? onOpenItem;

  @override
  Widget build(BuildContext context) {
    if (loading && items.isEmpty) {
      return const _ApprovedDashboardNotice(
        key: Key('buyerActivityLoading'),
        message: 'Loading recent activity…',
      );
    }
    if (error != null && items.isEmpty) {
      return _ApprovedDashboardNotice(
        key: const Key('buyerActivityError'),
        message: error!,
        onRetry: onRetry,
      );
    }
    if (items.isEmpty) {
      return const _ApprovedEmptySectionCard(
        key: Key('buyerActivityEmpty'),
        asset: 'activity-star.png',
        title: 'No recent activity yet',
        body: 'Offer, meeting and account updates appear here as they happen.',
      );
    }
    final metrics = _replicaMetrics(context);
    final visible = items.take(4).toList(growable: false);
    return Container(
      key: const ValueKey('approved-real-activity-panel'),
      decoration: _panelDecoration(context),
      child: Column(
        children: [
          for (var index = 0; index < visible.length; index++) ...[
            InkWell(
              key: ValueKey('buyerActivity-${visible[index].id}'),
              onTap: onOpenItem == null
                  ? onOpen
                  : () => onOpenItem!(visible[index]),
              child: Padding(
                padding: metrics.geometryInsets(
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
                ),
                child: Row(
                  children: [
                    BuyerAssetIcon(
                      asset: '$_approvedAssetRoot/${visible[index].asset}',
                      slotSize: metrics.geometry(30),
                    ),
                    SizedBox(width: metrics.geometry(8)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            visible[index].title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              context,
                              size: 10,
                              weight: visible[index].unread
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              color: _navy,
                            ),
                          ),
                          if (visible[index].summary.isNotEmpty)
                            Text(
                              visible[index].summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _text(context, size: 9, color: _muted),
                            ),
                          SizedBox(height: metrics.geometry(2)),
                          Text(
                            visible[index].timeLabel,
                            style: _text(context, size: 9, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: metrics.geometry(6)),
                    if (visible[index].unread)
                      Container(
                        key: const ValueKey('buyerActivityUnreadDot'),
                        width: metrics.geometry(7),
                        height: metrics.geometry(7),
                        decoration: BoxDecoration(
                          color: HocalistPalette.surface(context, _blue),
                          shape: BoxShape.circle,
                        ),
                      ),
                    SizedBox(width: metrics.geometry(2)),
                    Text('›', style: _text(context, size: 20, color: _muted)),
                  ],
                ),
              ),
            ),
            if (index != visible.length - 1)
              Divider(
                height: metrics.geometry(1),
                indent: metrics.geometry(48),
                color: const Color(0xffedf0f8),
              ),
          ],
        ],
      ),
    );
  }
}

class _ApprovedKeepEarningBanner extends StatelessWidget {
  const _ApprovedKeepEarningBanner();

  static const _heading = 'How rewards work';
  static const _description =
      'Eligible rewards follow PIN confirmation and seller fee collection.';

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    return Container(
      key: const ValueKey('approved-keep-earning-banner'),
      padding: metrics.geometryInsets(const EdgeInsets.fromLTRB(10, 8, 10, 8)),
      constraints: BoxConstraints(minHeight: metrics.geometry(64)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, _lavender),
        borderRadius: BorderRadius.circular(metrics.geometry(8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              constraints.maxWidth < 300 && metrics.textScale >= 1.6;
          final shield = BuyerAssetIcon(
            key: const ValueKey('approved-keep-earning-shield'),
            asset: '$_approvedAssetRoot/home-benefit-shield.png',
            slotSize: metrics.artSize(BuyerIconTokens.feature + 8),
          );
          final copy = SizedBox(
            key: const ValueKey('approved-keep-earning-copy'),
            width: metrics.geometry(170),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _heading,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                  style: _text(
                    context,
                    size: 11,
                    weight: FontWeight.w800,
                    color: _blue,
                  ),
                ),
                SizedBox(height: metrics.geometry(4)),
                Text(
                  _description,
                  key: const ValueKey('approved-keep-earning-description'),
                  style: _text(context, size: 9, color: _muted, height: 1.3),
                ),
              ],
            ),
          );
          final artwork = Image.asset(
            '$_approvedAssetRoot/reward-network-full.png',
            key: const ValueKey('approved-keep-earning-artwork'),
            width: metrics.artSize(stacked ? 150 : 110),
            height: metrics.artSize(stacked ? 62 : 44),
            fit: BoxFit.contain,
            alignment: Alignment.centerRight,
            filterQuality: FilterQuality.high,
          );
          if (metrics.accessibilityReflow) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                shield,
                SizedBox(width: metrics.geometry(8)),
                Expanded(
                  child: Column(
                    key: const ValueKey('approved-keep-earning-copy-adaptive'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _heading,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _text(
                          context,
                          size: 11,
                          weight: FontWeight.w800,
                          color: _blue,
                        ),
                      ),
                      SizedBox(height: metrics.geometry(4)),
                      Text(
                        _description,
                        key: const ValueKey(
                          'approved-keep-earning-description-adaptive',
                        ),
                        style: _text(
                          context,
                          size: 9,
                          color: _muted,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: metrics.geometry(6)),
                SizedBox(
                  width: metrics.artSize(86),
                  height: metrics.artSize(52),
                  child: Image.asset(
                    '$_approvedAssetRoot/reward-network-full.png',
                    key: const ValueKey(
                      'approved-keep-earning-artwork-adaptive',
                    ),
                    fit: BoxFit.contain,
                    alignment: Alignment.topRight,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ],
            );
          }
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    shield,
                    SizedBox(width: metrics.geometry(10)),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: copy,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: metrics.geometry(8)),
                Align(alignment: Alignment.centerRight, child: artwork),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              shield,
              SizedBox(width: metrics.geometry(8)),
              Expanded(
                child: Column(
                  key: const ValueKey('approved-keep-earning-copy'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _heading,
                      style: _text(
                        context,
                        size: 11,
                        weight: FontWeight.w800,
                        color: _blue,
                      ),
                    ),
                    SizedBox(height: metrics.geometry(4)),
                    Text(
                      _description,
                      key: const ValueKey('approved-keep-earning-description'),
                      style: _text(
                        context,
                        size: 9,
                        color: _muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: metrics.geometry(6)),
              SizedBox(
                width: metrics.artSize(constraints.maxWidth < 340 ? 72 : 100),
                height: metrics.artSize(48),
                child: artwork,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ApprovedDashboardCard extends StatelessWidget {
  const _ApprovedDashboardCard({
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.referenceHeight,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final double? referenceHeight;

  @override
  Widget build(BuildContext context) {
    final metrics = _replicaMetrics(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final approvedHeight = referenceHeight == null
        ? null
        : metrics.geometry(referenceHeight!);
    final fixedHeight = approvedHeight == null
        ? null
        : approvedHeight * (1 + (textScale - 1).clamp(0, .15)) +
              (metrics.isTablet ? 8 : 0);
    return HocalistEntrance(
      child: HocalistPressFeedback(
        child: Container(
          height: metrics.screenshotLocked && referenceHeight != null
              ? fixedHeight
              : null,
          padding: padding,
          decoration: _panelDecoration(context),
          child: child,
        ),
      ),
    );
  }
}

class _ApprovedActivity {
  const _ApprovedActivity(
    this.asset,
    this.title,
    this.time,
    this.value,
    this.color,
  );

  final String asset;
  final String title;
  final String time;
  final String value;
  final Color color;
}

TextStyle _text(
  BuildContext context, {
  required double size,
  required Color color,
  FontWeight weight = FontWeight.w400,
  double? height,
}) {
  final metrics = _replicaMetrics(context);
  return BuyerTypography.homeStyle(context, metrics,
    size: size, color: color, weight: weight, height: height);
}
