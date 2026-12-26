import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _enabled = bool.fromEnvironment('HOCALIST_WEBSITE_UPDATES');
const _qa = bool.fromEnvironment('HOCALIST_UPDATE_TEST');
const _channel = MethodChannel('hocalist/website_updates');
final _manifestUrl = Uri.parse(
  _qa
      ? 'http://127.0.0.1:48915/latest.json'
      : 'https://www.hocalist.com/download/android-preview/latest',
);

class AndroidUpdateRelease {
  const AndroidUpdateRelease(
    this.build,
    this.bytes,
    this.sha256, {
    this.notes = const [],
    this.sections = const {},
  });

  final int build;
  final int bytes;
  final String sha256;
  final List<String> notes;
  final Map<String, List<String>> sections;

  static AndroidUpdateRelease? parse(Object? value, int installedBuild) {
    if (value is! Map<String, dynamic>) return null;
    final build = value['build'];
    final bytes = value['bytes'];
    final hash = value['sha256'];
    if (build is! int ||
        build <= installedBuild ||
        bytes is! int ||
        bytes <= 0 ||
        bytes > 250000000 ||
        hash is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
      return null;
    }
    final rawNotes = value['notes'];
    final notes = rawNotes is List
        ? rawNotes
              .whereType<String>()
              .map((note) => note.trim())
              .where((note) => note.isNotEmpty && note.length <= 240)
              .toList(growable: false)
        : const <String>[];
    final sections = <String, List<String>>{};
    final rawSections = value['sections'];
    if (rawSections is Map) {
      for (final entry in rawSections.entries) {
        final heading = entry.key;
        final items = entry.value;
        if (heading is! String ||
            heading.trim().isEmpty ||
            heading.length > 60 ||
            items is! List) {
          continue;
        }
        final lines = items
            .whereType<String>()
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty && line.length <= 240)
            .toList(growable: false);
        if (lines.isNotEmpty) sections[heading.trim()] = lines;
      }
    }
    return AndroidUpdateRelease(
      build,
      bytes,
      hash,
      notes: notes,
      sections: sections,
    );
  }

  Future<bool?> download() => _channel.invokeMethod<bool>('download', {
    'build': build,
    'bytes': bytes,
    'sha256': sha256,
  });
}

class AndroidUpdateNotice extends StatefulWidget {
  const AndroidUpdateNotice({
    required this.navigatorKey,
    required this.child,
    this.showStartupPrompt = true,
    @visibleForTesting this.loadRelease,
    super.key,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final bool showStartupPrompt;
  final Future<AndroidUpdateRelease?> Function()? loadRelease;

  @override
  State<AndroidUpdateNotice> createState() => _AndroidUpdateNoticeState();
}

class _AndroidUpdateNoticeState extends State<AndroidUpdateNotice>
    with WidgetsBindingObserver {
  // The guest and signed-in shells can replace one another in the same launch.
  static int _handledBuild = 0;
  DateTime? _lastCheck;
  bool _checking = false;
  bool _showing = false;
  AndroidUpdateRelease? _available;
  int _readBuild = 0;

  bool get _supported =>
      (_enabled || _qa || widget.loadRelease != null) &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (!_supported) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_check()));
  }

  @override
  void dispose() {
    if (_supported) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AndroidUpdateNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.showStartupPrompt && widget.showStartupPrompt) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _presentAvailable());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _presentAvailable();
      unawaited(_check());
    }
  }

  Future<AndroidUpdateRelease?> _loadRelease(http.Client client) async {
    final override = widget.loadRelease;
    if (override != null) return override();
    final installed = await _channel.invokeMethod<int>('installedBuild');
    if (installed == null || !mounted) return null;
    final response = await client
        .get(_manifestUrl)
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return null;
    return AndroidUpdateRelease.parse(jsonDecode(response.body), installed);
  }

  void _presentAvailable() {
    if (!mounted ||
        !widget.showStartupPrompt ||
        _showing ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    final release = _available;
    final navigator = widget.navigatorKey.currentState;
    final overlay = navigator?.overlay;
    if (release == null ||
        release.build <= _handledBuild ||
        navigator == null ||
        overlay == null)
      return;
    _showing = true;
    unawaited(
      navigator
          .push<void>(
            DialogRoute<void>(
              context: overlay.context,
              barrierDismissible: false,
              builder: (_) => _UpdateDialog(
                release: release,
                requireChoice: true,
                onChoice: () {
                  if (release.build > _handledBuild)
                    _handledBuild = release.build;
                },
              ),
            ),
          )
          .whenComplete(() => _showing = false),
    );
  }

  Future<void> _check() async {
    if (!mounted || _checking) return;
    final now = DateTime.now();
    final last = _lastCheck;
    if (last != null && now.difference(last) < const Duration(seconds: 30))
      return;
    _lastCheck = now;
    _checking = true;
    final client = http.Client();
    try {
      final release = await _loadRelease(client);
      if (!mounted) return;
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _available = release;
        _readBuild = preferences.getInt('hocalist.update_read_build') ?? 0;
      });
      _presentAvailable();
    } catch (_) {
      // A version check should never block the app when offline.
    } finally {
      client.close();
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final release = _available;
    return AndroidUpdateInboxScope(
      release: release,
      unread: release != null && release.build > _readBuild,
      markRead: () async {
        if (release == null) return;
        setState(() => _readBuild = release.build);
        final preferences = await SharedPreferences.getInstance();
        await preferences.setInt('hocalist.update_read_build', release.build);
      },
      child: widget.child,
    );
  }
}

class AndroidUpdateInboxScope extends InheritedWidget {
  const AndroidUpdateInboxScope({
    required this.release,
    required this.unread,
    required this.markRead,
    required super.child,
    super.key,
  });

  final AndroidUpdateRelease? release;
  final bool unread;
  final Future<void> Function() markRead;

  static AndroidUpdateInboxScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AndroidUpdateInboxScope>();

  @override
  bool updateShouldNotify(AndroidUpdateInboxScope oldWidget) =>
      release != oldWidget.release || unread != oldWidget.unread;
}

class AndroidUpdateInboxNotice extends StatelessWidget {
  const AndroidUpdateInboxNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final inbox = AndroidUpdateInboxScope.of(context);
    final release = inbox?.release;
    if (release == null) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        key: const Key('androidUpdateInboxNotice'),
        leading: const Icon(Icons.system_update_rounded),
        title: const Text('Hocalist update available'),
        subtitle: Text('Build ${release.build} · See what’s new'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          unawaited(inbox!.markRead().catchError((Object _) {}));
          showDialog<void>(
            context: context,
            builder: (_) => _UpdateDialog(release: release),
          );
        },
      ),
    );
  }
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({
    required this.release,
    this.requireChoice = false,
    this.onChoice,
  });
  final AndroidUpdateRelease release;
  final bool requireChoice;
  final VoidCallback? onChoice;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _busy = false;
  bool _downloaded = false;
  bool _needsPermission = false;
  String? _message;
  final _scroll = ScrollController();
  bool _more = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _refreshCue() {
    if (!mounted || !_scroll.hasClients) return;
    final more = _scroll.position.extentAfter > 1;
    if (more != _more) setState(() => _more = more);
  }

  Future<void> _update() async {
    widget.onChoice?.call();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!_downloaded) {
        if (await widget.release.download() != true)
          throw StateError('Download unavailable');
        if (!mounted) return;
        setState(() => _downloaded = true);
      }
      final opened = await _channel.invokeMethod<bool>('install');
      if (!mounted) return;
      setState(() => _needsPermission = opened == false);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == 'update_unavailable') _downloaded = false;
        _message = _downloaded
            ? 'Couldn’t open the Android installer. Try again.'
            : 'Couldn’t download the update. Check your connection and try again.';
      });
    } catch (_) {
      if (mounted)
        setState(() => _message = 'The update is unavailable. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod<bool>('settings');
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Couldn’t open Android settings.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = (widget.release.bytes / 1000000).toStringAsFixed(1);
    final sections = widget.release.sections;
    final hasNotes = sections.isNotEmpty || widget.release.notes.isNotEmpty;
    final height = MediaQuery.sizeOf(context).height;
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshCue());
    return PopScope(
      canPop: !_busy && !widget.requireChoice,
      child: AlertDialog(
        constraints: BoxConstraints(maxHeight: height * .8, maxWidth: 480),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
        title: const Text('Update available'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _downloaded
                  ? 'Hocalist build ${widget.release.build} is ready to install.'
                  : 'Download Hocalist build ${widget.release.build} ($size MB).',
            ),
            if (hasNotes) ...[
              const SizedBox(height: 12),
              Text(
                'What’s new',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
            ],
            Flexible(
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _refreshCue(),
                  );
                  return false;
                },
                child: Scrollbar(
                  controller: _scroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (sections.isEmpty)
                          for (final note in widget.release.notes) _note(note),
                        for (final section in sections.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Text(
                              section.key,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          for (final note in section.value) _note(note),
                        ],
                        if (_busy && !_downloaded) ...[
                          const SizedBox(height: 16),
                          const LinearProgressIndicator(
                            semanticsLabel: 'Downloading update',
                          ),
                        ],
                        if (_needsPermission) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Allow Hocalist to install updates in Android settings, then come back to install.',
                          ),
                          TextButton(
                            onPressed: _busy ? null : _openSettings,
                            child: const Text('Android settings'),
                          ),
                        ],
                        if (_message case final message?) ...[
                          const SizedBox(height: 12),
                          Text(message),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_more && hasNotes)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Scroll for more',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Icon(Icons.keyboard_arrow_down, size: 18),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    widget.onChoice?.call();
                    Navigator.of(context).pop();
                  },
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: _busy ? null : _update,
            child: Text(_downloaded ? 'Install update' : 'Download update'),
          ),
        ],
      ),
    );
  }

  Widget _note(String note) => Padding(
    padding: const EdgeInsets.only(top: 6, right: 8),
    child: Text('• $note'),
  );
}
