import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

const trustedMeetupEnabled = bool.fromEnvironment('HOCALIST_TRUSTED_MEETUP');
const _channel = MethodChannel('hocalist/meetup_sos');

typedef TrustedMeetupConfirmation = ({String title, String message});

class TrustedMeetup {
  TrustedMeetup(this.client);

  final SupabaseClient client;

  final settingsRevision = ValueNotifier<int>(0);
  String? _trackingId;
  StreamSubscription<Position>? _tracking;
  Timer? _expiry;

  Future<dynamic> _rpc(String name, [Map<String, dynamic>? params]) =>
      client.schema('hocalist').rpc('trusted_meetup_$name', params: params);

  Future<Map<String, dynamic>> settings() async =>
      Map<String, dynamic>.from(await _rpc('settings') as Map);

  Future<Map<String, dynamic>> windows() async =>
      Map<String, dynamic>.from(await _rpc('windows') as Map);

  Future<Map<String, dynamic>?> detail(String alert) async {
    final row = await _rpc('alert_detail', {'p_alert': alert});
    return row == null ? null : Map<String, dynamic>.from(row as Map);
  }

  Future<void> invite(String code) => _rpc('invite', {'p_code': code.trim()});

  Future<void> contactAction({
    required String owner,
    required String contact,
    required String action,
  }) => _rpc('contact_action', {
    'p_owner': owner,
    'p_contact': contact,
    'p_action': action,
  });

  Future<void> acknowledge(String alert) async {
    if (await _rpc('ack', {'p_alert': alert}) != true) {
      throw StateError('This alert is no longer available.');
    }
  }

  Future<void> enable(bool enabled) async {
    if (enabled) {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError(
          'Turn on location on your phone before enabling alerts.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw StateError('Allow location access in Android settings first.');
      }
    }
    await _rpc('enable', {'p_enabled': enabled});
    if (!enabled) stopTracking();
    settingsRevision.value++;
  }

  Future<TrustedMeetupConfirmation?> activate(String meeting) async {
    final user = client.auth.currentUser?.id;
    if (user == null) return null;
    try {
      final created = await _rpc('activate', {'p_meeting': meeting}) as Map;
      if (client.auth.currentUser?.id != user) return null;
      if (created['duplicate'] == true) return null;
      _startLocation(
        created['id'] as String,
        user,
        DateTime.parse(created['expires_at'] as String),
      );
      final count = created['queued'] as int;
      final contact = count == 1 ? 'trusted contact' : 'trusted contacts';
      return (
        title: 'Safety alert queued',
        message:
            'Hocalist queued the alert for $count $contact. '
            'Check Trusted contacts to see who acknowledges it.',
      );
    } catch (_) {
      if (client.auth.currentUser?.id != user) return null;
      return (
        title: 'Alert delivery unconfirmed',
        message:
            'Check Trusted contacts for the alert. If you need urgent help, '
            'use your phone’s Emergency SOS.',
      );
    }
  }

  void _startLocation(String id, String user, DateTime expires) {
    stopTracking();
    _trackingId = id;
    DateTime? last;
    var busy = false;
    _tracking =
        Geolocator.getPositionStream(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.high,
            intervalDuration: Duration(seconds: 15),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Hocalist location sharing',
              notificationText:
                  'Manage location sharing in your Hocalist profile.',
              notificationChannelName: 'Meetup location sharing',
              enableWakeLock: true,
              setOngoing: true,
            ),
          ),
        ).listen(
          (point) async {
            if (client.auth.currentUser?.id != user) {
              if (_trackingId == id) stopTracking();
              return;
            }
            final now = DateTime.now();
            if (busy ||
                now.difference(point.timestamp) > const Duration(minutes: 1) ||
                (last != null &&
                    now.difference(last!) < const Duration(seconds: 12))) {
              return;
            }
            busy = true;
            last = now;
            try {
              final ok = await _rpc('position', {
                'p_alert': id,
                'p_lat': point.latitude,
                'p_lon': point.longitude,
              });
              if (ok != true && _trackingId == id) stopTracking();
            } catch (_) {
              // The alert still works with a timestamped last known location.
            } finally {
              busy = false;
            }
          },
          onError: (Object _) {
            if (_trackingId == id) stopTracking();
          },
        );
    _expiry = Timer(expires.difference(DateTime.now()), stopTracking);
  }

  void stopTracking() {
    _expiry?.cancel();
    unawaited(_tracking?.cancel());
    _tracking = null;
    _trackingId = null;
  }

  Future<void> stopAlert(String id) async {
    if (_trackingId == id) stopTracking();
    await _rpc('stop', {'p_alert': id});
  }

  void dispose() {
    stopTracking();

    settingsRevision.dispose();
  }
}

class TrustedMeetupListener extends StatefulWidget {
  const TrustedMeetupListener({
    required this.sos,
    required this.user,
    required this.child,
    required this.onConfirmation,
    super.key,
  });

  final TrustedMeetup sos;
  final String user;
  final Widget child;
  final ValueChanged<TrustedMeetupConfirmation> onConfirmation;

  @override
  State<TrustedMeetupListener> createState() => _TrustedMeetupListenerState();
}

class _TrustedMeetupListenerState extends State<TrustedMeetupListener>
    with WidgetsBindingObserver {
  Timer? _poll;
  var _generation = 0;
  TrustedMeetupConfirmation? _pendingConfirmation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.sos.settingsRevision.addListener(_settingsChanged);
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'activate' &&
          call.arguments is String &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_activate(call.arguments as String));
      }
    });
    unawaited(_refresh());
  }

  void _settingsChanged() => unawaited(_refresh());

  Future<void> _activate(String meeting) async {
    final confirmation = await widget.sos.activate(meeting);
    if (!mounted ||
        confirmation == null ||
        widget.sos.client.auth.currentUser?.id != widget.user)
      return;
    _pendingConfirmation = confirmation;
    _showConfirmation();
  }

  void _showConfirmation() {
    final confirmation = _pendingConfirmation;
    if (confirmation == null ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    _pendingConfirmation = null;
    widget.onConfirmation(confirmation);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
      _showConfirmation();
    } else {
      _generation++;
      _poll?.cancel();
    }
  }

  Future<void> _refresh() async {
    final generation = ++_generation;
    _poll?.cancel();
    try {
      final config = await widget.sos.windows();
      if (!mounted ||
          generation != _generation ||
          widget.sos.client.auth.currentUser?.id != widget.user)
        return;
      setWindows(config);
      if (config['enabled'] == true) {
        _poll = Timer(const Duration(seconds: 45), () => unawaited(_refresh()));
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setWindows(const {});
        _poll = Timer(const Duration(seconds: 45), () => unawaited(_refresh()));
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.sos.settingsRevision.removeListener(_settingsChanged);
    _channel.setMethodCallHandler(null);
    _poll?.cancel();
    setWindows(const {});
    widget.sos.stopTracking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void setWindows(Map<String, dynamic> config) {
  final windows = config['enabled'] == true
      ? (config['windows'] as List? ?? [])
      : [];
  unawaited(
    _channel
        .invokeMethod<void>('setWindows', [
          for (final entry in windows)
            {
              'meeting': entry['meeting'],
              'start': DateTime.parse(
                entry['start'] as String,
              ).millisecondsSinceEpoch,
              'end': DateTime.parse(
                entry['end'] as String,
              ).millisecondsSinceEpoch,
            },
        ])
        .catchError((Object _) {}),
  );
}

Future<void> showTrustedMeetup(
  BuildContext context,
  TrustedMeetup service, {
  String? alert,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _TrustedMeetupPanel(service: service, alert: alert),
);

class _TrustedMeetupPanel extends StatefulWidget {
  const _TrustedMeetupPanel({required this.service, this.alert});

  final TrustedMeetup service;
  final String? alert;

  @override
  State<_TrustedMeetupPanel> createState() => _TrustedMeetupPanelState();
}

class _TrustedMeetupPanelState extends State<_TrustedMeetupPanel>
    with WidgetsBindingObserver {
  final _code = TextEditingController();
  Map<String, dynamic>? _data;
  late final String? _user = widget.service.client.auth.currentUser?.id;
  late String? _alert = widget.alert;
  String? _error;
  bool _loading = true;
  bool _busy = false;
  bool _fetching = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
    _poll = Timer.periodic(const Duration(seconds: 8), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_refresh());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_fetching || _busy || !mounted) return;
    _fetching = true;
    final alert = _alert;
    try {
      final service = widget.service;
      if (_user == null || _user != service.client.auth.currentUser?.id) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final data = alert == null
          ? await service.settings()
          : await service.detail(alert);
      if (!mounted ||
          _user != service.client.auth.currentUser?.id ||
          _alert != alert)
        return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (_) {
      if (mounted && _alert == alert) {
        setState(() {
          _data = null;
          _loading = false;
          _error =
              'Couldn’t load trusted contacts. Check your connection and try again.';
        });
      }
    } finally {
      _fetching = false;
      if (mounted && alert != _alert) unawaited(_refresh());
    }
  }

  Future<void> _change(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
    } on PostgrestException catch (error) {
      if (mounted)
        setState(
          () => _error = error.code == 'P0001'
              ? error.message
              : 'Couldn’t save that change. Try again.',
        );
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Couldn’t save that change. Try again.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _refresh();
      }
    }
  }

  void _open(String? alert) {
    setState(() {
      _alert = alert;
      _data = null;
      _error = null;
      _loading = true;
    });
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _contact(
    String id, {
    required bool incoming,
    required String action,
  }) => _change(
    () => widget.service.contactAction(
      owner: incoming ? id : _user!,
      contact: incoming ? _user! : id,
      action: action,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _data;
    final insets = MediaQuery.viewInsetsOf(context);
    return Padding(
      padding: EdgeInsets.only(bottom: insets.bottom),
      child: FractionallySizedBox(
        heightFactor: .88,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          children: [
            Row(
              children: [
                Icon(
                  Icons.health_and_safety_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _alert == null ? 'Trusted contacts' : 'Meetup safety alert',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            if (_loading) const LinearProgressIndicator(),
            if (!_loading && data == null && _error == null)
              const Text(
                'This alert has expired or is no longer shared with you.',
              ),
            if (!_loading && data == null && _error != null)
              TextButton(onPressed: _refresh, child: const Text('Try again')),
            if (data != null)
              ...(_alert == null ? _settings(data) : _detail(data)),
            if (_alert != null && widget.alert == null)
              TextButton(
                onPressed: () => _open(null),
                child: const Text('Back to trusted contacts'),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _settings(Map<String, dynamic> data) {
    final service = widget.service;
    final contacts = data['contacts'] as List;
    final invitations = data['invitations'] as List;
    final accepted = data['accepted'] as List;
    final alerts = data['alerts'] as List;
    final enabled = data['enabled'] == true;
    final ready = contacts.any((contact) => contact['status'] == 'Ready');
    return [
      const Text(
        'Choose up to 3 Hocalist members. Each person needs to accept and turn on Hocalist notifications.',
      ),
      const SizedBox(height: 12),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Enable meetup safety gesture'),
        subtitle: const Text(
          'Hold one finger down and tap 5 times with another. Available from one hour before to two hours after the agreed meetup time.',
        ),
        value: enabled,
        onChanged: _busy || (!ready && !enabled)
            ? null
            : (value) => _change(() => service.enable(value)),
      ),
      if (!ready)
        const Text(
          'You need at least one ready contact. In an emergency, use your phone’s Emergency SOS.',
        ),
      if (data['device_ready'] != true)
        const Text(
          'To receive alerts on this account, enable device notifications in Hocalist and allow them in Android settings.',
        ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        icon: const Icon(Icons.copy),
        label: const Text('Copy my contact code'),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: data['code'] as String));
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Contact code copied')),
            );
        },
      ),
      TextField(
        controller: _code,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(
          labelText: 'Their Hocalist contact code',
        ),
      ),
      TextButton(
        onPressed: _busy || contacts.length >= 3
            ? null
            : () => _change(() async {
                await service.invite(_code.text);
                if (mounted) _code.clear();
              }),
        child: const Text('Invite trusted contact'),
      ),
      for (final contact in contacts)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(contact['name'] as String),
          subtitle: Text(contact['status'] as String),
          trailing: IconButton(
            tooltip: 'Remove contact',
            onPressed: _busy
                ? null
                : () => _contact(
                    contact['id'] as String,
                    incoming: false,
                    action: 'remove',
                  ),
            icon: const Icon(Icons.person_remove_outlined),
          ),
        ),
      for (final contact in invitations)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(contact['name'] as String),
          subtitle: const Text('Invited you to receive meetup safety alerts'),
          trailing: Wrap(
            children: [
              IconButton(
                tooltip: 'Decline invitation',
                onPressed: _busy
                    ? null
                    : () => _contact(
                        contact['id'] as String,
                        incoming: true,
                        action: 'remove',
                      ),
                icon: const Icon(Icons.close),
              ),
              IconButton(
                tooltip: 'Accept invitation',
                onPressed: _busy
                    ? null
                    : () => _contact(
                        contact['id'] as String,
                        incoming: true,
                        action: 'accept',
                      ),
                icon: const Icon(Icons.check_circle_outline),
              ),
            ],
          ),
        ),
      for (final contact in accepted)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(contact['name'] as String),
          subtitle: const Text('You accepted their invitation'),
          trailing: IconButton(
            tooltip: 'Stop receiving their alerts',
            onPressed: _busy
                ? null
                : () => _contact(
                    contact['id'] as String,
                    incoming: true,
                    action: 'remove',
                  ),
            icon: const Icon(Icons.person_remove_outlined),
          ),
        ),
      for (final alert in alerts)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.warning_amber),
          title: Text(
            alert['sent'] == true
                ? 'Your active safety alert'
                : 'Safety alert from a contact',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(alert['id'] as String),
        ),
    ];
  }

  List<Widget> _detail(Map<String, dynamic> data) {
    final alert = _alert!;
    if (data['sent'] == true) {
      return [
        const Text(
          'A contact appears as seen after they acknowledge the alert in Hocalist.',
        ),
        for (final contact in data['contacts'] as List)
          ListTile(
            title: Text(contact['name'] as String),
            subtitle: Text(
              contact['seen_at'] == null
                  ? 'Awaiting acknowledgment'
                  : 'Acknowledged',
            ),
          ),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _change(() => widget.service.stopAlert(alert)),
          child: const Text('End alert and stop sharing location'),
        ),
      ];
    }
    final time = DateTime.tryParse(data['time'] as String? ?? '')?.toLocal();
    final positionTime = DateTime.tryParse(
      data['located_at'] as String? ?? '',
    )?.toLocal();
    final lat = data['latitude'];
    final lon = data['longitude'];
    final localizations = MaterialLocalizations.of(context);
    return [
      Text(
        '${data['name']} sent a meetup safety alert.',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'I need help. Please call the authorities. I may be unable to answer.',
      ),
      if (time != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(localizations.formatFullDate(time)),
          subtitle: Text(
            localizations.formatTimeOfDay(TimeOfDay.fromDateTime(time)),
          ),
        ),
      if (data['place'] case final String place when place.isNotEmpty)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.location_on_outlined),
          title: Text(place),
          subtitle: const Text('Agreed meetup location'),
        ),
      if (lat is num && lon is num && positionTime != null)
        OutlinedButton.icon(
          onPressed: () => launchUrl(
            Uri.https('www.google.com', '/maps/search/', {
              'api': '1',
              'query': '$lat,$lon',
            }),
            mode: LaunchMode.externalApplication,
          ),
          icon: const Icon(Icons.map_outlined),
          label: Text(
            'Open last location · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(positionTime))}',
          ),
        )
      else
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('No recent location is available.'),
        ),
      FilledButton(
        onPressed: _busy || data['seen_at'] != null
            ? null
            : () => _change(() => widget.service.acknowledge(alert)),
        child: Text(
          data['seen_at'] == null ? 'I saw this alert' : 'Alert acknowledged',
        ),
      ),
    ];
  }
}
