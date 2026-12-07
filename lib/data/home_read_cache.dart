import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

const homeCacheEnabled = bool.fromEnvironment('HOCALIST_HOME_CACHE');
const homeStartupOptimized = bool.fromEnvironment('HOCALIST_HOME_STARTUP_FAST');

void traceHomeStartup(String stage) {
  if (homeStartupOptimized && kDebugMode) {
    debugPrint(
      'HOCALIST_STARTUP $stage ${homeLaunchClock.elapsedMilliseconds} ms',
    );
  }
}

final homeLaunchClock = Stopwatch();

class HomeReadCache {
  HomeReadCache._();
  static final instance = HomeReadCache._();
  static const _maxAge = Duration(hours: 1);
  static const _maxPhotos = 48;
  final _loads = <String, Future<Uint8List>>{};
  final _invalidations = <String, int>{};

  Future<Directory> _folder(String user) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(user)) {
      throw const FormatException('Invalid cache account');
    }
    final cache = await getTemporaryDirectory();
    return Directory('${cache.path}/home-v1/$user');
  }

  Future<Uint8List?> _read(File file) async {
    try {
      final stat = await file.stat();
      if (stat.type == FileSystemEntityType.file &&
          DateTime.now().difference(stat.modified) < _maxAge) {
        return await file.readAsBytes();
      }
    } on FileSystemException {
      // A cleaned or unavailable cache is a miss.
    }
    return null;
  }

  Future<List<List<String>>?> snapshot(String user, bool seller) async {
    try {
      final folder = await _folder(user);
      final data = await _read(File('${folder.path}/home-$seller.json'));
      return data == null
          ? null
          : (jsonDecode(utf8.decode(data)) as List)
                .map((row) => List<String>.from(row as List))
                .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSnapshot(
    String user,
    bool seller,
    List<List<String>> rows,
  ) async {
    final generation = _invalidations[user];
    try {
      final folder = await _folder(user);
      if (generation != _invalidations[user]) return;
      await folder.create(recursive: true);
      if (generation != _invalidations[user]) return;
      final file = File('${folder.path}/home-$seller.json');
      final temporary = await folder.createTemp('snapshot-');
      try {
        final next = await File(
          '${temporary.path}/next',
        ).writeAsBytes(utf8.encode(jsonEncode(rows)));
        if (generation == _invalidations[user]) await next.rename(file.path);
      } finally {
        await temporary.delete(recursive: true);
      }
    } catch (_) {
      // Cache availability never blocks server data.
    }
  }

  Future<Uint8List> thumbnail(
    String user,
    String id,
    Future<Uint8List> Function() fetch,
  ) {
    if (!RegExp(r'^[a-f0-9-]{36}$', caseSensitive: false).hasMatch(id))
      return fetch();
    final key = '$user/${_invalidations[user] ?? 0}/$id';
    final pending = _loads[key];
    if (pending != null) return pending;
    final result = Completer<Uint8List>();
    _loads[key] = result.future;
    unawaited(() async {
      try {
        await _thumbnail(user, id, fetch, result);
      } catch (error, stack) {
        if (!result.isCompleted) result.completeError(error, stack);
      } finally {
        _loads.remove(key);
      }
    }());
    return result.future;
  }

  Future<void> _thumbnail(
    String user,
    String id,
    Future<Uint8List> Function() fetch,
    Completer<Uint8List> result,
  ) async {
    final generation = _invalidations[user];
    Directory? folder;
    try {
      folder = await _folder(user);
      final bytes = await _read(File('${folder.path}/$id.jpg'));
      if (generation == _invalidations[user] && bytes != null) {
        if (kDebugMode) debugPrint('HOCALIST_HOME thumbnail disk hit');
        result.complete(bytes);
        return;
      }
    } catch (_) {
      // Fetch still works when storage is unavailable.
    }
    final source = await fetch();
    traceHomeStartup('dashboard photo downloaded');
    if (homeStartupOptimized) result.complete(source);
    Uint8List bytes;
    try {
      bytes = await compute(_encodeThumbnail, source);
    } catch (_) {
      if (!result.isCompleted) result.complete(source);
      return;
    }
    if (folder != null && generation == _invalidations[user]) {
      try {
        await folder.create(recursive: true);
        if (generation == _invalidations[user]) {
          final next = await File(
            '${folder.path}/$id.part',
          ).writeAsBytes(bytes);
          if (generation == _invalidations[user]) {
            await next.rename('${folder.path}/$id.jpg');
            await _trim(folder);
          }
        }
      } catch (_) {
        // The decoded thumbnail is usable without a disk write.
      }
    }
    if (!result.isCompleted) result.complete(bytes);
  }

  Future<void> _trim(Directory folder) async {
    final files = <(File, DateTime)>[];
    await for (final entry in folder.list()) {
      if (entry is File && entry.path.endsWith('.jpg')) {
        files.add((entry, (await entry.stat()).modified));
      }
    }
    files.sort((a, b) => b.$2.compareTo(a.$2));
    for (final (file, _) in files.skip(_maxPhotos)) {
      await file.delete();
    }
  }

  Future<void> clear(String user) async {
    _invalidations[user] = (_invalidations[user] ?? 0) + 1;
    try {
      final folder = await _folder(user);
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (_) {
      // Logout remains possible when the OS cleared the cache already.
    }
  }
}

Uint8List _encodeThumbnail(Uint8List source) {
  final decoder = img.findDecoderForData(source);
  final info = decoder?.startDecode(source);
  if (info == null || info.width * info.height > 24 * 1024 * 1024) {
    throw const FormatException('Unsupported thumbnail image');
  }
  final oriented = img.bakeOrientation(decoder!.decodeFrame(0)!);
  final resized = oriented.width <= 480 && oriented.height <= 480
      ? oriented
      : img.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? 480 : null,
          height: oriented.width < oriented.height ? 480 : null,
        );
  final clean = img.Image(
    width: resized.width,
    height: resized.height,
    numChannels: 3,
  );
  img.compositeImage(clean, resized);
  return img.encodeJpg(clean, quality: 76);
}
