import '../../theme/adaptive_palette.dart';
import '../../theme/seller_ui_foundation.dart' show SellerUiColors, ApprovedReplicaScope;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../media/private_remote_image.dart';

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

  Future<Map<String, dynamic>?> username([String? value]) async {
    final row = await _rpc('username', {'p_username': value});
    return row == null ? null : Map<String, dynamic>.from(row as Map);
  }

  Future<Map<String, dynamic>?> lookup(String username) async {
    final row = await _rpc('lookup', {'p_username': username});
    return row == null ? null : Map<String, dynamic>.from(row as Map);
  }

  Future<void> invite(Map<String, dynamic> match) => _rpc('invite_username', {
    'p_contact': match['id'],
    'p_username': match['username'],
  });

  Future<void> allowInvites(bool allowed) =>
      _rpc('allow_invites', {'p_allowed': allowed});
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
  String? inviter,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      _TrustedMeetupPanel(service: service, alert: alert, inviter: inviter),
);

class _TrustedMeetupPanel extends StatefulWidget {
  const _TrustedMeetupPanel({required this.service, this.alert, this.inviter});

  final TrustedMeetup service;
  final String? alert, inviter;

  @override
  State<_TrustedMeetupPanel> createState() => _TrustedMeetupPanelState();
}

class _TrustedMeetupPanelState extends State<_TrustedMeetupPanel>
    with WidgetsBindingObserver {
  final _handle = TextEditingController();
  Timer? _lookupTimer;
  int _lookupRevision = 0;
  bool _searching = false;
  bool _noMatch = false;
  bool _selected = false;
  Map<String, dynamic>? _match;

  void _search(String value) {
    _lookupTimer?.cancel();
    final revision = ++_lookupRevision;
    final valid = RegExp(r'^@?[a-zA-Z0-9_]{3,24}$').hasMatch(value.trim());
    setState(() {
      _match = null;
      _selected = false;
      _noMatch = false;
      _searching = valid;
    });
    if (!valid) return;
    _lookupTimer = Timer(const Duration(milliseconds: 450), () async {
      try {
        final result = await widget.service.lookup(value);
        if (!mounted ||
            revision != _lookupRevision ||
            widget.service.client.auth.currentUser?.id != _user)
          return;
        setState(() {
          _match = result;
          _searching = false;
          _noMatch = result == null;
        });
      } catch (_) {
        if (!mounted || revision != _lookupRevision) return;
        setState(() {
          _searching = false;
          _noMatch = true;
        });
      }
    });
  }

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
    _lookupTimer?.cancel();
    _handle.dispose();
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
                    widget.inviter != null
                        ? 'Trusted Contacts invitation'
                        : _alert == null
                        ? 'Trusted contacts'
                        : 'Meetup safety alert',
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
              ...(widget.inviter != null
                  ? _inviteDetails(data, widget.inviter!)
                  : _alert == null
                  ? _settings(data)
                  : _detail(data)),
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
      Text('${data['slots_used']} of 3 contact slots used'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Allow new invitations'),
        subtitle: const Text(
          'Keep your current contacts when invitations are paused.',
        ),
        value: data['allow_invites'] == true,
        onChanged: _busy
            ? null
            : (value) => _change(() => service.allowInvites(value)),
      ),
      TrustedUsername(
        service: service,
        key: ValueKey(_user),
        initialUsername: data['username'] as String?,
        onChanged: _refresh,
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _handle,
        onChanged: _search,
        enabled: !_busy && (data['slots_used'] as int) < 3,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(
          labelText: 'Their @username',
          hintText: '@username',
        ),
      ),
      if (_searching) const LinearProgressIndicator(),
      if (_noMatch)
        const Text(
          'No matching username found. Check the spelling and try again.',
        ),
      if (_match case final match?)
        Card(
          child: ListTile(
            selected: _selected,
            leading: match['avatar'] is String
                ? ClipOval(
                    child: PrivateRemoteImage(
                      id: match['avatar'] as String,
                      size: 40,
                    ),
                  )
                : const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text(match['name'] as String),
            subtitle: Text('@${match['username']}'),
            trailing: Icon(
              _selected ? Icons.check_circle : Icons.add_circle_outline,
            ),
            onTap: () => setState(() => _selected = true),
          ),
        ),
      TextButton(
        onPressed:
            !_selected ||
                _match == null ||
                _busy ||
                (data['slots_used'] as int) >= 3
            ? null
            : () => _change(() async {
                await service.invite(_match!);
                if (!mounted) return;
                _handle.clear();
                _search('');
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
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy
              ? null
              : () => showTrustedMeetup(
                  context,
                  service,
                  inviter: contact['id'] as String,
                ).then((_) => _refresh()),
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

  List<Widget> _inviteDetails(Map<String, dynamic> data, String inviter) {
    final matches = (data['invitations'] as List).where(
      (item) => item['id'] == inviter,
    );
    if (matches.isEmpty)
      return [const Text('This invitation is no longer pending.')];
    final name = matches.first['name'] as String;
    Future<void> respond(String action) async {
      await _change(() async {
        await widget.service.contactAction(
          owner: inviter,
          contact: _user!,
          action: action,
        );
        if (!mounted) return;
        if (action == 'report') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invitation reported to Hocalist.')),
          );
        }
        Navigator.of(context).pop();
      });
    }

    return [
      Text(
        '$name wants to add you as a trusted contact.',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      const Text(
        'If you accept, Hocalist can send you their meetup safety alerts. An alert may include their meetup details and latest available location.',
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : () => respond('accept'),
        child: const Text('Accept'),
      ),
      OutlinedButton(
        onPressed: _busy ? null : () => respond('remove'),
        child: const Text('Decline'),
      ),
      TextButton(
        onPressed: _busy
            ? null
            : () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Report invitation?'),
                    content: const Text(
                      'Hocalist will review this invitation. It will also be declined.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Report'),
                      ),
                    ],
                  ),
                );
                if (mounted && confirmed == true) await respond('report');
              },
        child: const Text('Report invitation'),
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

/// The user's own handle, reused on the profile and in the expanded avatar.
class TrustedUsername extends StatefulWidget {
  const TrustedUsername({
    required this.service,
    this.initialUsername,
    this.onChanged,
    this.onDark = false,
    this.readOnly = false,
    this.inProfileCard = false,
    super.key,
  });

  final TrustedMeetup service;
  final String? initialUsername;
  final VoidCallback? onChanged;
  final bool onDark, readOnly, inProfileCard;

  @override
  State<TrustedUsername> createState() => _TrustedUsernameState();
}

class _TrustedUsernameState extends State<TrustedUsername> {
  String? _name;
  bool _available = false;
  int? _changesLeft;
  late final String? _user = widget.service.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _name = widget.initialUsername;
    _available = widget.initialUsername != null;
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final row = await widget.service.username();
      if (!mounted || _user != widget.service.client.auth.currentUser?.id)
        return;
      setState(() {
        _available = row != null;
        _name = row?['username'] as String?;
        _changesLeft = row?['changes_left'] as int?;
      });
    } catch (_) {
      // The handle is optional when the pilot is unavailable.
    }
  }

  Future<void> _edit() async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _TrustedUsernameEditor(
        service: widget.service,
        initial: _name,
        changesLeft: _changesLeft,
      ),
    );
    if (!mounted || saved == null) return;
    setState(() => _name = saved);
    await _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!_available || (widget.readOnly && _name == null))
      return const SizedBox.shrink();
    final name = _name;
    final color = widget.onDark
        ? Colors.white
        : Theme.of(context).colorScheme.primary;
    final canEdit = !widget.readOnly && (name == null || _changesLeft != 0);
    final handle = name == null
        ? null
        : Flexible(
            child: Text(
              '@$name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: widget.inProfileCard
                    ? HocalistPalette.text(context, SellerUiColors.ink)
                    : color,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
    final copy = name == null
        ? null
        : IconButton(
            tooltip: 'Copy username',
            color: color,
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: '@$name'));
              if (!context.mounted) return;
              ScaffoldMessenger.maybeOf(
                context,
              )?.showSnackBar(const SnackBar(content: Text('Username copied')));
            },
          );
    final edit = !canEdit
        ? null
        : TextButton(
            onPressed: _edit,
            style: widget.inProfileCard
                ? TextButton.styleFrom(
                    textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  )
                : null,
            child: Text(name == null ? 'Create @username' : 'Edit'),
          );
    if (!widget.inProfileCard) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [?handle, ?copy, ?edit],
      );
    }
    final row = Row(
      children: [
        if (handle != null) Expanded(child: Row(children: [handle, ?copy])),
        ?edit,
      ],
    );
    final horizontal = ApprovedReplicaScope.of(context).spacing(14);
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(
            height: 1,
            color: HocalistPalette.border(context, SellerUiColors.line),
          ),
          row,
        ],
      ),
    );
  }
}

class _TrustedUsernameEditor extends StatefulWidget {
  const _TrustedUsernameEditor({
    required this.service,
    this.initial,
    this.changesLeft,
  });

  final TrustedMeetup service;
  final String? initial;
  final int? changesLeft;

  @override
  State<_TrustedUsernameEditor> createState() => _TrustedUsernameEditorState();
}

class _TrustedUsernameEditorState extends State<_TrustedUsernameEditor> {
  late final _input = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final row = await widget.service.username(_input.text);
      if (!mounted) return;
      final name = row?['username'] as String?;
      if (name != null) {
        Navigator.of(context).pop(name);
      } else {
        setState(() => _error = 'This account can’t set a username right now.');
      }
    } on PostgrestException catch (error) {
      if (mounted)
        setState(
          () => _error = error.code == 'P0001'
              ? error.message
              : 'Couldn’t save your username.',
        );
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn’t save your username.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your Hocalist username'),
    content: TextField(
      controller: _input,
      enabled: !_saving,
      autofocus: true,
      autocorrect: false,
      decoration: InputDecoration(
        prefixText: '@',
        helperText: widget.initial != null && widget.changesLeft != null
            ? ' username changes left'
            : '3–24 letters, numbers, or underscores',
        errorText: _error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}
