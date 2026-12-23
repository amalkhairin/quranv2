import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../settings/settings_store.dart';
import 'audio_controller.dart';
import 'download_manager.dart';

/// Putar surat mulai dari [ayah]. Kalau audionya belum diunduh untuk qari
/// terpilih, tampilkan lembar unduhan dulu.
Future<void> requestPlay(BuildContext context, Surah surah, int ayah) async {
  final repo = context.read<QuranRepository>();
  final settings = context.read<SettingsStore>();
  final downloads = context.read<DownloadManager>();
  final audio = context.read<AudioController>();

  var qari = repo.qari(settings.qariId);
  if (!downloads.isDownloaded(qari.id, surah.number)) {
    final chosen = await showModalBottomSheet<Qari>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DownloadSheet(surah: surah, initialQari: qari),
    );
    if (chosen == null || !context.mounted) return;
    qari = chosen;
    if (settings.qariId != qari.id) await settings.setQariId(qari.id);
  }
  try {
    await audio.playSurah(surah: surah, fromAyah: ayah, qari: qari, downloads: downloads);
  } catch (e) {
    if (context.mounted) showToast(context, 'Audio tidak bisa diputar. Coba unduh ulang surat ini.');
  }
}

/// Lembar "Unduh audio dulu": pilih qari, unduh semua file ayat surat ini.
/// Hasil pop: qari yang siap diputar, atau null kalau dibatalkan.
class DownloadSheet extends StatefulWidget {
  const DownloadSheet({super.key, required this.surah, required this.initialQari});
  final Surah surah;
  final Qari initialQari;

  @override
  State<DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<DownloadSheet> {
  late Qari _qari = widget.initialQari;
  bool _started = false;
  bool _failed = false;

  Future<void> _start() async {
    final downloads = context.read<DownloadManager>();
    setState(() {
      _started = true;
      _failed = false;
    });
    final ok = await downloads.download(_qari, widget.surah);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(_qari);
    } else {
      setState(() {
        _started = false;
        _failed = downloads.status(_qari.id, widget.surah.number) == DownloadStatus.failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = context.read<QuranRepository>();
    final downloads = context.watch<DownloadManager>();
    final status = downloads.status(_qari.id, widget.surah.number);
    final busy = _started && (status == DownloadStatus.downloading || status == DownloadStatus.queued);
    final progress = downloads.progress(_qari.id, widget.surah.number);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Unduh audio dulu', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Audio ${widget.surah.latin} belum tersimpan di HP. Pilih qari, lalu unduh ${widget.surah.ayahCount} file audio per ayat supaya bisa diputar tanpa internet.',
            style: TextStyle(fontSize: 13, color: c.muted, height: 1.5),
          ),
          const SizedBox(height: 14),
          for (final q in repo.qaris)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: q.id == _qari.id ? c.soft : c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: q.id == _qari.id ? c.primary : c.line),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: busy
                      ? null
                      : () {
                          if (downloads.isDownloaded(q.id, widget.surah.number)) {
                            Navigator.of(context).pop(q);
                          } else {
                            setState(() => _qari = q);
                          }
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          q.id == _qari.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                          size: 20,
                          color: q.id == _qari.id ? c.primary : c.muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(q.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                        ),
                        if (downloads.isDownloaded(q.id, widget.surah.number))
                          Text(
                            'Tersimpan',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.primary),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (busy) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: status == DownloadStatus.queued ? null : progress, minHeight: 6),
            ),
            const SizedBox(height: 6),
            Text(
              status == DownloadStatus.queued
                  ? 'Menunggu antrean unduhan...'
                  : '${(progress * widget.surah.ayahCount).round()} dari ${widget.surah.ayahCount} file',
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            const SizedBox(height: 10),
          ],
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Unduhan gagal. Periksa koneksi internet, lalu coba lagi.',
                style: TextStyle(fontSize: 12.5, color: c.warn, fontWeight: FontWeight.w600),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    if (busy) downloads.cancel(_qari.id, widget.surah.number);
                    Navigator.of(context).pop();
                  },
                  child: Text(busy ? 'Batal' : 'Nanti'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: busy ? null : _start,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(_failed ? 'Coba lagi' : 'Unduh'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pemutar ringkas. [contextSurah] adalah surat yang sedang dibuka di halaman
/// baca (supaya tombol putar tahu surat mana yang dimaksud saat belum ada sesi).
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, this.contextSurah, this.onOpen, this.showClose = false});
  final Surah? contextSurah;
  final VoidCallback? onOpen;
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final audio = context.watch<AudioController>();
    final settings = context.watch<SettingsStore>();
    final downloads = context.watch<DownloadManager>();
    final repo = context.read<QuranRepository>();

    final sessionHere = audio.hasSession && (contextSurah == null || audio.surah!.number == contextSurah!.number);
    final surah = sessionHere ? audio.surah! : contextSurah;
    if (surah == null) return const SizedBox.shrink();
    final qari = sessionHere ? audio.qari! : repo.qari(settings.qariId);
    final ayah = sessionHere ? audio.ayah : 1;
    final downloaded = downloads.isDownloaded(qari.id, surah.number);
    final progress = sessionHere && surah.ayahCount > 0 ? (ayah - 1) / surah.ayahCount : 0.0;

    return Material(
      color: c.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${surah.latin} : $ayah', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                        Row(
                          children: [
                            Icon(downloaded ? Icons.offline_pin_rounded : Icons.download_rounded, size: 13, color: downloaded ? c.primary : c.muted),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                downloaded ? qari.name : 'Audio belum diunduh',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: c.muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (sessionHere)
                    IconButton(
                      tooltip: switch (audio.repeat) {
                        PlaybackRepeat.off => 'Ulangi: mati',
                        PlaybackRepeat.ayah => 'Ulangi ayat',
                        PlaybackRepeat.surah => 'Ulangi surat',
                      },
                      onPressed: audio.cycleRepeat,
                      icon: Icon(
                        audio.repeat == PlaybackRepeat.ayah ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                        color: audio.repeat == PlaybackRepeat.off ? c.muted : c.primary,
                        size: 20,
                      ),
                    ),
                  IconButton(tooltip: 'Ayat sebelumnya', onPressed: sessionHere ? audio.previous : null, icon: const Icon(Icons.skip_previous_rounded)),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: Material(
                      color: c.primary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          if (sessionHere) {
                            audio.toggle();
                          } else {
                            unawaited(requestPlay(context, surah, 1));
                          }
                        },
                        child: audio.loading && sessionHere
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onPrimary),
                              )
                            : Icon(
                                sessionHere && audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                color: c.onPrimary,
                                semanticLabel: sessionHere && audio.playing ? 'Jeda' : 'Putar',
                              ),
                      ),
                    ),
                  ),
                  IconButton(tooltip: 'Ayat berikutnya', onPressed: sessionHere ? audio.next : null, icon: const Icon(Icons.skip_next_rounded)),
                  if (showClose && sessionHere)
                    IconButton(
                      tooltip: 'Tutup pemutar',
                      onPressed: audio.stop,
                      icon: Icon(Icons.close_rounded, color: c.muted, size: 20),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(value: progress, minHeight: 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
