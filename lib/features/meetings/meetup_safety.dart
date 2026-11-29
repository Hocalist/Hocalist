import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const meetupSafetyEnabled = bool.fromEnvironment('HOCALIST_MEETUP_SAFETY');
const _meetupShareViewer = String.fromEnvironment(
  'HOCALIST_MEETUP_SHARE_VIEWER_URL',
  defaultValue: 'https://www.hocalist.com/meetup-share',
);
const _shareChannel = MethodChannel('hocalist/meetup_sharing');

class MeetupSafety {
  MeetupSafety(this.client);

  final SupabaseClient client;
  final _tracking =
      <
        String,
        ({String shareId, StreamSubscription<Position> stream, Timer timer})
      >{};

  Future<dynamic> _rpc(String name, [Map<String, dynamic>? params]) =>
      client.schema('hocalist').rpc(name, params: params);

  Future<Map<String, dynamic>?> vehicle() async {
    final data = await _rpc('meetup_vehicle_details_get');
    return data == null ? null : Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>?> counterpartVehicle(String meeting) async {
    final data = await _rpc('meetup_counterpart_vehicle_info', {
      'p_meeting': meeting,
    });
    return data == null ? null : Map<String, dynamic>.from(data as Map);
  }

  Future<List<Map<String, dynamic>>> liveShares() async {
    final data = await _rpc('meetup_active_live_shares') as List;
    return data
        .map((share) => Map<String, dynamic>.from(share as Map))
        .toList();
  }

  Future<void> saveVehicle({
    required String color,
    required String make,
    required String model,
    required int modelYear,
  }) async {
    await _rpc('meetup_vehicle_details_save_with_year', {
      'p_color': color,
      'p_make': make,
      'p_model': model,
      'p_model_year': modelYear,
    });
  }

  Future<bool> active(String meeting) async =>
      await _rpc('meetup_share_active', {'p_meeting': meeting}) == true;

  Future<Map<String, dynamic>> start(
    String meeting, {
    required bool live,
  }) async {
    final user = client.auth.currentUser?.id;
    if (user == null) throw StateError('Sign in again to share this meetup.');
    if (live) {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Turn on location on your phone first.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw StateError('Allow location access to share your live location.');
      }
    }
    if (client.auth.currentUser?.id != user) {
      throw StateError('Your account changed. Reopen the meetup to continue.');
    }
    final raw = await _rpc('meetup_share_create', {
      'p_meeting': meeting,
      'p_live': live,
    });
    final data = Map<String, dynamic>.from(raw as Map);
    endTracking(meeting);
    if (live) {
      final settings = defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
              intervalDuration: const Duration(seconds: 15),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'Hocalist meetup location is on',
                notificationText:
                    'Open Edit profile → Live meetup sharing to stop.',
                notificationChannelName: 'Meetup location sharing',
                setOngoing: true,
                enableWakeLock: true,
              ),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 15,
            );
      final expiry = DateTime.parse(data['expires_at'] as String);
      final shareId = data['id'] as String;
      DateTime? latest;
      var sending = false;
      final stream = Geolocator.getPositionStream(locationSettings: settings)
          .listen(
            (point) async {
              if (client.auth.currentUser?.id != user) {
                if (_tracking[meeting]?.shareId == shareId)
                  endTracking(meeting);
                return;
              }
              final now = DateTime.now();
              if (sending ||
                  now.difference(point.timestamp) >
                      const Duration(minutes: 1) ||
                  (latest != null &&
                      now.difference(latest!) < const Duration(seconds: 12))) {
                return;
              }
              latest = now;
              sending = true;
              try {
                final allowed = await _rpc('meetup_share_position', {
                  'p_id': data['id'],
                  'p_lat': point.latitude,
                  'p_lon': point.longitude,
                });
                if (allowed != true && _tracking[meeting]?.shareId == shareId) {
                  endTracking(meeting);
                }
              } catch (_) {
                // Keep the last server point until it goes stale. The stream can
                // recover on the next position when the connection comes back.
              } finally {
                sending = false;
              }
            },
            onError: (Object error) {
              if (_tracking[meeting]?.shareId == shareId) endTracking(meeting);
            },
          );
      _tracking[meeting] = (
        shareId: shareId,
        stream: stream,
        timer: _trackingTimer(meeting, shareId, expiry),
      );
    }
    return data;
  }

  Timer _trackingTimer(
    String meeting,
    String shareId,
    DateTime expiry,
  ) => Timer(expiry.difference(DateTime.now()), () async {
    try {
      final shares = await liveShares().timeout(const Duration(seconds: 10));
      final active = _tracking[meeting];
      if (active?.shareId != shareId) return;
      final next = shares.where((share) => share['id'] == shareId).firstOrNull;
      final expires = DateTime.tryParse(next?['expires_at'] as String? ?? '');
      if (expires != null && expires.isAfter(DateTime.now())) {
        _tracking[meeting] = (
          shareId: shareId,
          stream: active!.stream,
          timer: _trackingTimer(meeting, shareId, expires),
        );
        return;
      }
    } catch (_) {
      // Fail closed if the extended sharing window cannot be confirmed.
    }
    if (_tracking[meeting]?.shareId == shareId) endTracking(meeting);
  });

  Future<void> stop(String meeting) async {
    endTracking(meeting);
    await _rpc('meetup_share_stop', {'p_meeting': meeting});
  }

  void endTracking(String meeting) {
    final item = _tracking.remove(meeting);
    if (item == null) return;
    item.timer.cancel();
    unawaited(item.stream.cancel());
  }

  void dispose() {
    for (final id in _tracking.keys.toList()) {
      endTracking(id);
    }
  }
}

Future<bool> showMeetupVehicleEditor(
  BuildContext context,
  MeetupSafety safety, {
  String? requiredFor,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _SheetBody(
        child: MeetupVehicleForm(safety: safety, requiredFor: requiredFor),
      ),
    ) ??
    false;

class MeetupVehicleForm extends StatefulWidget {
  const MeetupVehicleForm({
    required this.safety,
    this.requiredFor,
    this.embedded = false,
    super.key,
  });

  final MeetupSafety safety;
  final String? requiredFor;
  final bool embedded;

  @override
  State<MeetupVehicleForm> createState() => _MeetupVehicleFormState();
}

class _MeetupVehicleFormState extends State<MeetupVehicleForm> {
  final _form = GlobalKey<FormState>();
  final _color = TextEditingController();
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  late final String? _editorUser;
  bool _busy = true;
  bool _loaded = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _editorUser = widget.safety.client.auth.currentUser?.id;
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await widget.safety.vehicle();
      if (!mounted) return;
      if (_editorUser != widget.safety.client.auth.currentUser?.id) {
        throw StateError('The account changed.');
      }
      _color.text = data?['color'] as String? ?? '';
      _make.text = data?['make'] as String? ?? '';
      _model.text = data?['model'] as String? ?? '';
      _year.text = data?['model_year']?.toString() ?? '';
      _loaded = true;
    } catch (_) {
      _message = 'Vehicle details couldn’t be loaded.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_editorUser == null ||
        _editorUser != widget.safety.client.auth.currentUser?.id) {
      setState(
        () => _message = 'Your account changed. Reopen the form to continue.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.safety.saveVehicle(
        color: _color.text.trim(),
        make: _make.text.trim(),
        model: _model.text.trim(),
        modelYear: int.parse(_year.text),
      );
      if (!mounted) return;
      if (!widget.embedded) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _message = 'Vehicle details saved.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Vehicle details couldn’t be saved. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _color.dispose();
    _make.dispose();
    _model.dispose();
    _year.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String label, TextEditingController controller, int limit) =>
        TextFormField(
          controller: controller,
          enabled: !_busy,
          maxLength: limit,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: label, counterText: ''),
          validator: (value) => value?.trim().isNotEmpty == true
              ? null
              : 'Enter the vehicle ${label.toLowerCase()}.',
        );
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Vehicle details',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (widget.requiredFor case final action?)
            Text('Add your vehicle details before you $action.'),
          if (_loaded) ...[
            const SizedBox(height: 16),
            field('Color', _color, 40),
            const SizedBox(height: 12),
            field('Make', _make, 60),
            const SizedBox(height: 12),
            field('Model', _model, 60),
            const SizedBox(height: 12),
            TextFormField(
              controller: _year,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 4,
              decoration: const InputDecoration(
                labelText: 'Year',
                counterText: '',
              ),
              validator: (value) {
                final year = int.tryParse(value ?? '');
                if (year == null ||
                    year < 1886 ||
                    year > DateTime.now().year + 2) {
                  return 'Enter a valid four-digit model year.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Text(
              'For both people’s safety, check that the person and vehicle '
              'that arrive match the Hocalist profile and vehicle details. '
              'If either doesn’t match, don’t go ahead with the meetup.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Save vehicle details'),
            ),
          ] else if (!_busy)
            OutlinedButton(onPressed: _load, child: const Text('Try again')),
          if (_busy) const LinearProgressIndicator(),
          if (_message case final message?) Text(message),
        ],
      ),
    );
  }
}

class MeetupCounterpartVehicle extends StatefulWidget {
  const MeetupCounterpartVehicle({
    required this.load,
    required this.seller,
    super.key,
  });

  final Future<Map<String, dynamic>?> Function() load;
  final bool seller;

  @override
  State<MeetupCounterpartVehicle> createState() =>
      _MeetupCounterpartVehicleState();
}

class _MeetupCounterpartVehicleState extends State<MeetupCounterpartVehicle> {
  late final _vehicle = _load();
  Timer? _hideAtMidnight;

  Future<Map<String, dynamic>?> _load() async {
    final vehicle = await widget.load();
    if (!mounted || vehicle == null) return vehicle;
    final until = DateTime.parse(vehicle['visible_until'] as String);
    _hideAtMidnight = Timer(until.difference(DateTime.now()), () {
      if (mounted) setState(() {});
    });
    return vehicle;
  }

  @override
  void dispose() {
    _hideAtMidnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _vehicle,
    builder: (context, snapshot) {
      final vehicle = snapshot.data;
      final label = widget.seller ? 'Buyer’s vehicle' : 'Seller’s vehicle';
      if (snapshot.hasError) {
        return ListTile(
          leading: const Icon(Icons.directions_car_outlined),
          title: Text(label),
          subtitle: const Text('Vehicle details couldn’t be loaded.'),
        );
      }
      if (vehicle == null ||
          !DateTime.parse(
            vehicle['visible_until'] as String,
          ).isAfter(DateTime.now())) {
        return const SizedBox.shrink();
      }
      return ListTile(
        leading: const Icon(Icons.directions_car_outlined),
        title: Text(label),
        subtitle: Text(
          [
            vehicle['color'],
            vehicle['model_year'],
            vehicle['make'],
            vehicle['model'],
          ].nonNulls.join(' '),
        ),
      );
    },
  );
}

Future<void> showActiveMeetupShares(BuildContext context, MeetupSafety safety) {
  var shares = safety.liveShares();
  String? stopping;
  String? error;
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => _SheetBody(
      child: StatefulBuilder(
        builder: (context, setState) {
          return FutureBuilder(
            future: shares,
            builder: (context, snapshot) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Live meetup sharing',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator()
                else if (snapshot.hasError)
                  const Text(
                    'Couldn’t check active links. Try reopening this screen.',
                  )
                else if (snapshot.data?.isEmpty != false)
                  const Text('You have no active live location links.')
                else
                  for (final share in snapshot.data!)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(share['place'] as String? ?? 'Shared meetup'),
                      subtitle: Text(
                        'Link expires ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(share['expires_at'] as String).toLocal())} at ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(DateTime.parse(share['expires_at'] as String).toLocal()))}',
                      ),
                      trailing: TextButton(
                        onPressed: stopping != null
                            ? null
                            : () async {
                                setState(() {
                                  stopping = share['id'] as String;
                                  error = null;
                                });
                                try {
                                  await safety.stop(share['meeting'] as String);
                                  if (context.mounted)
                                    setState(
                                      () => shares = safety.liveShares(),
                                    );
                                } catch (_) {
                                  if (context.mounted)
                                    setState(
                                      () => error =
                                          'Couldn’t revoke the link. Try again.',
                                    );
                                } finally {
                                  if (context.mounted)
                                    setState(() => stopping = null);
                                }
                              },
                        child: const Text('Stop sharing'),
                      ),
                    ),
                if (error != null) Text(error!),
              ],
            ),
          );
        },
      ),
    ),
  );
}

Future<void> showMeetupSharing(
  BuildContext context,
  MeetupSafety safety,
  String meeting,
) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (_) => _SheetBody(
    child: _MeetupSharingPanel(safety: safety, meeting: meeting),
  ),
);

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: child,
  );
}

class _MeetupSharingPanel extends StatefulWidget {
  const _MeetupSharingPanel({required this.safety, required this.meeting});
  final MeetupSafety safety;
  final String meeting;

  @override
  State<_MeetupSharingPanel> createState() => _MeetupSharingPanelState();
}

class _MeetupSharingPanelState extends State<_MeetupSharingPanel> {
  bool _live = false;
  bool _active = false;
  bool _busy = false;
  String? _message;
  Map<String, dynamic>? _share;

  @override
  void initState() {
    super.initState();
    unawaited(
      _run(() async {
        _active = await widget.safety.active(widget.meeting);
      }),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on StateError catch (error) {
      _message = error.message;
    } catch (_) {
      _message =
          'Couldn’t update sharing. Check that the meetup is still confirmed for today.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final share = _share;
    final token = share?['token'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Share meetup', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Anyone with this link can view what you share. Send it only to someone you trust. The link ends in up to two hours unless the purchase PIN is confirmed while live location is on. Then it ends 10 hours after confirmation. You can stop sharing anytime.',
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Include my live location'),
          value: _live,
          onChanged: _busy || share != null
              ? null
              : (value) => setState(() => _live = value),
        ),
        if (share == null)
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    _share = await widget.safety.start(
                      widget.meeting,
                      live: _live,
                    );
                    _active = true;
                  }),
            child: Text(
              _active ? 'Replace current share' : 'Create private link',
            ),
          ),
        if (token != null)
          FilledButton.icon(
            icon: const Icon(Icons.share_outlined),
            label: const Text('Send private link'),
            onPressed: _busy
                ? null
                : () => _run(() async {
                    final url = Uri.parse(
                      _meetupShareViewer,
                    ).replace(fragment: token).toString();
                    if (!kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android) {
                      await _shareChannel.invokeMethod<void>('shareLink', url);
                    } else {
                      await Clipboard.setData(ClipboardData(text: url));
                      _message = 'Link copied.';
                    }
                  }),
          ),
        if (_active)
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await widget.safety.stop(widget.meeting);
                    _active = false;
                    _share = null;
                    _message = 'Sharing stopped.';
                  }),
            child: const Text('Stop sharing'),
          ),
        if (_busy) const LinearProgressIndicator(),
        if (_message case final message?) Text(message),
      ],
    );
  }
}
