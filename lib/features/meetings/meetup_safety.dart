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
      <String, ({StreamSubscription<Position> stream, Timer timer})>{};

  Future<dynamic> _rpc(String name, [Map<String, dynamic>? params]) =>
      client.schema('hocalist').rpc(name, params: params);

  Future<Map<String, dynamic>?> vehicle() async {
    final data = await _rpc('meetup_vehicle_details_get');
    return data == null ? null : Map<String, dynamic>.from(data as Map);
  }

  Future<void> saveVehicle({
    required String color,
    required String make,
    required String model,
    required bool shareVehicle,
    required bool shareProfile,
  }) async {
    await _rpc('meetup_vehicle_details_save', {
      'p_color': color,
      'p_make': make,
      'p_model': model,
      'p_share_vehicle': shareVehicle,
      'p_share_profile': shareProfile,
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
                notificationText: 'Open Manage in Hocalist to stop sharing.',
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
      DateTime? latest;
      var sending = false;
      final stream = Geolocator.getPositionStream(locationSettings: settings)
          .listen((point) async {
            if (client.auth.currentUser?.id != user) {
              endTracking(meeting);
              return;
            }
            final now = DateTime.now();
            if (sending ||
                now.difference(point.timestamp) > const Duration(minutes: 1) ||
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
              if (allowed != true) endTracking(meeting);
            } catch (_) {
              // Keep the last server point until it goes stale. The stream can
              // recover on the next position when the connection comes back.
            } finally {
              sending = false;
            }
          }, onError: (Object error) => endTracking(meeting));
      _tracking[meeting] = (
        stream: stream,
        timer: Timer(
          expiry.difference(DateTime.now()),
          () => endTracking(meeting),
        ),
      );
    }
    return data;
  }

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
  late final String? _editorUser;
  bool _allowCar = false;
  bool _allowProfile = false;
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
      _allowCar = data?['share_vehicle'] == true;
      _allowProfile = data?['share_profile'] == true;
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
        shareVehicle: _allowCar,
        shareProfile: _allowProfile,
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
            field('Color', _color, 40),
            field('Make', _make, 60),
            field('Model', _model, 60),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow my vehicle details in meetup shares'),
              value: _allowCar,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _allowCar = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Allow my profile name and photo in meetup shares',
              ),
              value: _allowProfile,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _allowProfile = value),
            ),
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
    final code = share?['code'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Share meetup', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'The link shows the meetup time and place, plus the other person’s profile or vehicle details when they allow it. It ends after two hours or when the meetup ends.',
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
        if (token != null && code != null) ...[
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
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await Clipboard.setData(ClipboardData(text: code));
                    _message =
                        'Access code copied. Send it separately from the link.';
                  }),
            child: const Text('Copy access code'),
          ),
        ],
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
