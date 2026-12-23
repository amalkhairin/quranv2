import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/models.dart';

enum DownloadStatus { none, queued, downloading, done, failed }

class _Job {
  _Job(this.qari, this.surah);
  final Qari qari;
  final Surah surah;
  final Completer<bool> completer = Completer<bool>();
  bool cancelled = false;
  String get key => '${qari.id}:${surah.number}';
}

/// Unduhan audio murottal per surat (file per ayat). Audio wajib diunduh dulu
/// sebelum diputar, jadi bisa didengar tanpa internet.
class DownloadManager extends ChangeNotifier {
  late Directory _root;
  final Map<String, Set<int>> _done = {};
  final Map<String, double> _progress = {};
  final Set<String> _failed = {};
  final Queue<_Job> _queue = Queue<_Job>();
  _Job? _active;
  final HttpClient _http = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  static const int _workers = 4;

  static String _pad3(int n) => n.toString().padLeft(3, '0');

  /// [root] hanya diisi di test; di aplikasi memakai folder data aplikasi.
  Future<void> init({Directory? root}) async {
    _root = root ?? Directory(p.join((await getApplicationSupportDirectory()).path, 'audio'));
    if (!await _root.exists()) await _root.create(recursive: true);
    await for (final dir in _root.list()) {
      if (dir is! Directory) continue;
      final qariId = p.basename(dir.path);
      final set = _done.putIfAbsent(qariId, () => <int>{});
      await for (final f in dir.list()) {
        final name = p.basename(f.path);
        if (name.endsWith('.done')) {
          final n = int.tryParse(name.substring(0, 3));
          if (n != null) set.add(n);
        }
      }
    }
  }

  String _dir(String qariId) => p.join(_root.path, qariId);

  String ayahPath(String qariId, int surah, int ayah) => p.join(_dir(qariId), '${_pad3(surah)}${_pad3(ayah)}.mp3');

  String _marker(String qariId, int surah) => p.join(_dir(qariId), '${_pad3(surah)}.done');

  bool isDownloaded(String qariId, int surah) => _done[qariId]?.contains(surah) ?? false;

  int downloadedCount(String qariId) => _done[qariId]?.length ?? 0;

  DownloadStatus status(String qariId, int surah) {
    final key = '$qariId:$surah';
    if (isDownloaded(qariId, surah)) return DownloadStatus.done;
    if (_active?.key == key) return DownloadStatus.downloading;
    if (_queue.any((j) => j.key == key)) return DownloadStatus.queued;
    if (_failed.contains(key)) return DownloadStatus.failed;
    return DownloadStatus.none;
  }

  double progress(String qariId, int surah) => _progress['$qariId:$surah'] ?? 0;

  bool get busy => _active != null || _queue.isNotEmpty;

  int get queueLength => _queue.length + (_active == null ? 0 : 1);

  /// Masukkan surat ke antrean unduhan. Future selesai saat surat itu
  /// selesai diunduh (true) atau gagal/dibatalkan (false).
  Future<bool> download(Qari qari, Surah surah) {
    if (isDownloaded(qari.id, surah.number)) return Future.value(true);
    final key = '${qari.id}:${surah.number}';
    if (_active?.key == key) return _active!.completer.future;
    for (final j in _queue) {
      if (j.key == key) return j.completer.future;
    }
    final job = _Job(qari, surah);
    _failed.remove(key);
    _queue.add(job);
    notifyListeners();
    _pump();
    return job.completer.future;
  }

  void cancel(String qariId, int surah) {
    final key = '$qariId:$surah';
    if (_active?.key == key) {
      _active!.cancelled = true;
    }
    _queue.removeWhere((j) {
      if (j.key == key) {
        j.completer.complete(false);
        return true;
      }
      return false;
    });
    notifyListeners();
  }

  void cancelAll() {
    _active?.cancelled = true;
    while (_queue.isNotEmpty) {
      _queue.removeFirst().completer.complete(false);
    }
    notifyListeners();
  }

  Future<void> delete(String qariId, int surah) async {
    cancel(qariId, surah);
    final dir = Directory(_dir(qariId));
    if (await dir.exists()) {
      final prefix = _pad3(surah);
      await for (final f in dir.list()) {
        final name = p.basename(f.path);
        if (name.startsWith(prefix) && name.length >= 3) {
          await f.delete();
        }
      }
    }
    _done[qariId]?.remove(surah);
    _progress.remove('$qariId:$surah');
    notifyListeners();
  }

  Future<int> usedBytes() async {
    var total = 0;
    if (!await _root.exists()) return 0;
    await for (final f in _root.list(recursive: true)) {
      if (f is File) total += await f.length();
    }
    return total;
  }

  Future<void> _pump() async {
    if (_active != null || _queue.isEmpty) return;
    final job = _active = _queue.removeFirst();
    notifyListeners();
    bool ok;
    try {
      ok = await _run(job);
    } catch (_) {
      ok = false;
    }
    if (ok) {
      _done.putIfAbsent(job.qari.id, () => <int>{}).add(job.surah.number);
    } else if (!job.cancelled) {
      _failed.add(job.key);
    }
    _progress.remove(job.key);
    _active = null;
    job.completer.complete(ok);
    notifyListeners();
    unawaited(_pump());
  }

  Future<bool> _run(_Job job) async {
    final qariId = job.qari.id;
    final s = job.surah.number;
    await Directory(_dir(qariId)).create(recursive: true);
    final pending = Queue<int>.of(List.generate(job.surah.ayahCount, (i) => i + 1));
    var finished = 0;
    var failed = false;

    Future<void> worker() async {
      while (pending.isNotEmpty && !failed && !job.cancelled) {
        final a = pending.removeFirst();
        final ok = await _fetch(job.qari.ayahUrl(s, a), ayahPath(qariId, s, a), job);
        if (!ok) {
          failed = true;
          return;
        }
        finished++;
        _progress[job.key] = finished / job.surah.ayahCount;
        notifyListeners();
      }
    }

    await Future.wait(List.generate(_workers, (_) => worker()));
    if (failed || job.cancelled) return false;
    await File(_marker(qariId, s)).writeAsString('ok');
    return true;
  }

  /// Unduh satu file ke .part lalu ganti nama, supaya file setengah jadi
  /// tidak pernah dianggap lengkap. File yang sudah ada dilewati.
  Future<bool> _fetch(String url, String path, _Job job) async {
    final target = File(path);
    if (await target.exists() && await target.length() > 0) return true;
    final part = File('$path.part');
    for (var attempt = 0; attempt < 3; attempt++) {
      if (job.cancelled) return false;
      try {
        final req = await _http.getUrl(Uri.parse(url));
        final res = await req.close().timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) {
          await res.drain<void>();
          throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
        }
        final sink = part.openWrite();
        await res.timeout(const Duration(seconds: 30)).pipe(sink);
        if (await part.length() == 0) throw const FileSystemException('File kosong');
        await part.rename(path);
        return true;
      } catch (e) {
        if (await part.exists()) await part.delete();
        if (attempt == 2) {
          debugPrint('Gagal mengunduh $url: $e');
          return false;
        }
        await Future<void>.delayed(Duration(seconds: 1 + attempt * 2));
      }
    }
    return false;
  }
}
