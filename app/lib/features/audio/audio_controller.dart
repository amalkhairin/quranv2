import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../data/models.dart';
import 'download_manager.dart';

enum PlaybackRepeat { off, ayah, surah }

/// Pemutar murottal. Memutar file per ayat yang sudah diunduh, sehingga ayat
/// yang sedang dibaca bisa di-highlight dan diulang.
class AudioController extends ChangeNotifier {
  /// Pemutar dibuat saat pertama kali dibutuhkan, supaya startup tetap ringan.
  AudioPlayer? _instance;
  final List<StreamSubscription<dynamic>> _subs = [];

  AudioPlayer get _player => _instance ??= _createPlayer();

  AudioPlayer _createPlayer() {
    final player = AudioPlayer();
    _subs.add(
      player.currentIndexStream.listen((i) {
        if (i == null || _surah == null) return;
        _ayah = i + 1;
        notifyListeners();
      }),
    );
    _subs.add(
      player.playerStateStream.listen((state) {
        final completed = state.processingState == ProcessingState.completed;
        final nowPlaying = state.playing && !completed;
        final nowLoading = state.processingState == ProcessingState.loading || state.processingState == ProcessingState.buffering;
        if (completed) {
          unawaited(player.pause());
          unawaited(player.seek(Duration.zero, index: 0));
        }
        if (nowPlaying != _playing || nowLoading != _loading || completed) {
          _playing = nowPlaying;
          _loading = nowLoading;
          if (completed) _finished = true;
          notifyListeners();
        }
      }),
    );
    return player;
  }

  Surah? _surah;
  Qari? _qari;
  int _ayah = 1;
  bool _playing = false;
  bool _loading = false;
  bool _finished = false;
  PlaybackRepeat _repeat = PlaybackRepeat.off;

  Surah? get surah => _surah;
  Qari? get qari => _qari;
  int get ayah => _ayah;
  bool get playing => _playing;
  bool get loading => _loading;
  bool get hasSession => _surah != null;
  PlaybackRepeat get repeat => _repeat;

  /// Benar kalau surat selesai diputar sampai akhir (dipakai untuk notifikasi kecil).
  bool consumeFinished() {
    final f = _finished;
    _finished = false;
    return f;
  }

  bool isPlayingAyah(int surah, int ayah) => _playing && _surah?.number == surah && _ayah == ayah;

  bool isCurrent(int surah, int ayah) => _surah?.number == surah && _ayah == ayah;

  Future<void> playSurah({required Surah surah, required int fromAyah, required Qari qari, required DownloadManager downloads}) async {
    final sameSession = _surah?.number == surah.number && _qari?.id == qari.id;
    _surah = surah;
    _qari = qari;
    _ayah = fromAyah;
    _finished = false;
    notifyListeners();
    if (sameSession && _player.audioSources.isNotEmpty) {
      await _player.seek(Duration.zero, index: fromAyah - 1);
    } else {
      final sources = List<AudioSource>.generate(surah.ayahCount, (i) {
        final a = i + 1;
        return AudioSource.file(
          downloads.ayahPath(qari.id, surah.number, a),
          tag: MediaItem(id: '${qari.id}:${surah.number}:$a', title: '${surah.latin} · Ayat $a', album: 'Al-Quran', artist: qari.name),
        );
      });
      await _player.setAudioSources(sources, initialIndex: fromAyah - 1);
    }
    await _applyRepeat();
    unawaited(_player.play());
  }

  Future<void> toggle() async {
    if (_surah == null) return;
    if (_playing) {
      await _player.pause();
    } else {
      unawaited(_player.play());
    }
  }

  Future<void> next() async {
    if (_surah != null && _player.hasNext) await _player.seekToNext();
  }

  Future<void> previous() async {
    if (_surah != null && _player.hasPrevious) await _player.seekToPrevious();
  }

  Future<void> stop() async {
    await _instance?.stop();
    _surah = null;
    _qari = null;
    _playing = false;
    notifyListeners();
  }

  Future<void> cycleRepeat() async {
    _repeat = PlaybackRepeat.values[(_repeat.index + 1) % PlaybackRepeat.values.length];
    if (_instance != null) await _applyRepeat();
    notifyListeners();
  }

  Future<void> _applyRepeat() => _player.setLoopMode(switch (_repeat) {
    PlaybackRepeat.off => LoopMode.off,
    PlaybackRepeat.ayah => LoopMode.one,
    PlaybackRepeat.surah => LoopMode.all,
  });

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _instance?.dispose();
    super.dispose();
  }
}
