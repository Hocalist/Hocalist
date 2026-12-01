import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/hocalist_auth_service.dart';
import '../providers/hocalist_client_config.dart';
import '../providers/provider_runtime.dart';
import 'account_lifecycle_backend.dart';
import 'fresh_session_token.dart';

enum DeletionVerification { password, google, phone }

class AccountDeletionReview {
  const AccountDeletionReview({
    required this.subscriptionLabels,
    required this.creditsMinor,
    required this.rewardsMinor,
    required this.payoutsMinor,
    required this.activeMeetups,
  });

  factory AccountDeletionReview.fromJson(Map<String, dynamic> data) {
    return AccountDeletionReview(
      subscriptionLabels: [
        for (final plan in data['subscriptions'] as List)
          '${plan['plan'] as String}${plan['status'] == 'trialing' ? ' trial' : ''}'
              '${plan['cancel_at_period_end'] == true ? ' · already set to end' : ''}',
      ],
      creditsMinor: data['credits_minor'] as int,
      rewardsMinor: data['rewards_minor'] as int,
      payoutsMinor: data['payouts_minor'] as int,
      activeMeetups: data['active_meetups'] as int,
    );
  }

  final List<String> subscriptionLabels;
  final int creditsMinor, rewardsMinor, payoutsMinor, activeMeetups;
}

abstract interface class AccountDeletionActions {
  List<DeletionVerification> get methods;
  Future<AccountDeletionReview> review();
  Future<void> sendPhoneCode();
  Future<bool> confirm({
    required String operationKey,
    required DeletionVerification method,
    required String secret,
  });
}

AccountDeletionActions? createConfiguredAccountDeletionActions() {
  if (!kAccountLifecycleEnabled ||
      !const bool.fromEnvironment('HOCALIST_VERIFIED_DELETION'))
    return null;
  try {
    return SupabaseAccountDeletionActions(Supabase.instance.client);
  } catch (_) {
    return null;
  }
}

class SupabaseAccountDeletionActions implements AccountDeletionActions {
  SupabaseAccountDeletionActions(this.client)
    : auth = HocalistAuthService(
        client,
        publishableKey: HocalistClientConfig.fromEnvironment.publishableKey,
      );

  final SupabaseClient client;
  final HocalistAuthService auth;

  @override
  List<DeletionVerification> get methods => [
    if (auth.supportsDeletionGoogle) DeletionVerification.google,
    if (auth.supportsDeletionPassword) DeletionVerification.password,
    if (auth.supportsDeletionPhone) DeletionVerification.phone,
  ];

  @override
  Future<AccountDeletionReview> review() async {
    final data = await _invoke(const {'action': 'review'});
    try {
      return AccountDeletionReview.fromJson(data);
    } catch (_) {
      throw const AccountLifecycleUnavailableException(
        'Could not load the deletion review.',
      );
    }
  }

  @override
  Future<void> sendPhoneCode() async {
    try {
      await auth.sendDeletionPhoneCode();
    } on ProviderOperationException {
      throw const AccountLifecycleUnavailableException(
        'Could not send the code. Try again shortly.',
      );
    }
  }

  @override
  Future<bool> confirm({
    required String operationKey,
    required DeletionVerification method,
    required String secret,
  }) async {
    try {
      final result = await auth.withDeletionIdentity(
        method: method.name,
        secret: secret,
        perform: (proof) => _invoke({
          'action': 'confirm',
          'request_key': operationKey,
        }, proof: proof),
      );
      return result['renewals_stopped'] == true;
    } on ProviderOperationException {
      throw const AccountLifecycleUnavailableException(
        'Identity verification failed. Check your details and try again.',
      );
    }
  }

  Future<Map<String, dynamic>> _invoke(
    Map<String, dynamic> body, {
    String? proof,
  }) async {
    final identity = client.auth.currentUser?.id;
    try {
      final token = await freshSessionToken(client);
      if (identity == null ||
          token == null ||
          client.auth.currentUser?.id != identity) {
        throw const AccountLifecycleUnavailableException(
          'Sign in again to continue.',
        );
      }
      final result = await client.functions.invoke(
        'hocalist-account-deletion',
        body: body,
        headers: {
          'Authorization': 'Bearer $token',
          if (proof != null) 'x-hocalist-deletion-verification': proof,
        },
      );
      if (client.auth.currentUser?.id != identity) {
        throw const AccountLifecycleUnavailableException(
          'The signed-in account changed. Sign in again to check your request.',
        );
      }
      return Map<String, dynamic>.from(result.data as Map);
    } on FunctionException catch (error) {
      if (error.status == 401 || error.status == 403) {
        throw const AccountLifecycleUnavailableException(
          'Verify your identity again to continue.',
        );
      }
      throw const AccountLifecycleUnavailableException(
        'Could not confirm the deletion request. You can safely try again.',
        outcomeUncertain: true,
      );
    } on AccountLifecycleUnavailableException {
      rethrow;
    } catch (_) {
      throw const AccountLifecycleUnavailableException(
        'Could not confirm the deletion request. You can safely try again.',
        outcomeUncertain: true,
      );
    }
  }
}
