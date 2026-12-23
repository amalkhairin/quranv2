import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/painted_icons.dart';
import '../../data/quran_repository.dart';
import '../../services/app_services.dart';
import '../../services/prayer_widget.dart';
import '../audio/download_manager.dart';
import '../bookmark/bookmark_store.dart';
import '../bookmark/bookmark_widgets.dart';
import '../stabilo/stabilo_store.dart';
import '../stabilo/stabilo_widgets.dart';
import '../tajweed/tajweed_sheets.dart';
import '../prayer/prayer_calc.dart';
import '../prayer/prayer_tab.dart';
import '../prayer/prayer_widget_sheet.dart';
import '../reader/reader_sheets.dart';
import '../sedekah/sedekah_store.dart';
import '../sedekah/sedekah_widgets.dart';
import '../settings/settings_store.dart';
import 'reliability.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key, required this.bottomSpace});
  final double bottomSpace;

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    final stats = context.watch<SedekahStore>().stats;
    final repo = context.read<QuranRepository>();
    final downloads = context.watch<DownloadManager>();
    final bookmarkCount = context.select<BookmarkStore, int>((b) => b.count);
    final stabiloCount = context.select<StabiloStore, int>((b) => b.count);
    final adzanCount = Prayer.values.where((p) => p.isFard && s.adzanEnabled(p)).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 10, 18, bottomSpace),
      children: [
        Text('Pengaturan', style: TextStyle(fontSize: 12, color: c.muted)),
        const Text('Lainnya', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const GroupLabel('Sedekah'),
        SettingGroup(
          children: [
            SettingRow(
              icon: Icons.local_fire_department_rounded,
              flame: true,
              title: 'Riwayat sedekah',
              subtitle: 'Streak ${stats.current} hari · rekor ${stats.best} hari',
              onTap: () => showSedekahHistory(context),
            ),
            SettingRow(
              icon: Icons.notifications_active_outlined,
              flame: true,
              title: 'Pengingat sedekah',
              subtitle: s.sedekahReminder
                  ? 'Jam ${s.reminderFirst.label}${s.reminderSecondEnabled ? ' dan ${s.reminderSecond.label}' : ''} jika belum check-in'
                  : 'Mati',
              onTap: () => _push(context, const ReminderPage()),
            ),
          ],
        ),
        const GroupLabel('Bacaan'),
        SettingGroup(
          children: [
            SettingRow(
              icon: Icons.bookmarks_outlined,
              title: 'Bookmark',
              subtitle: bookmarkCount == 0 ? 'Belum ada ayat yang disimpan' : '$bookmarkCount ayat disimpan',
              onTap: () => _push(context, const BookmarksPage()),
            ),
            SettingRow(
              icon: Icons.border_color_outlined,
              title: 'Stabilo ayat',
              subtitle: stabiloCount == 0 ? 'Tandai ayat dengan warna dan kelompokkan' : '$stabiloCount ayat di koleksi warna',
              onTap: () => _push(context, const StabiloPage()),
            ),
            SettingRow(
              icon: Icons.palette_outlined,
              title: 'Tajwid berwarna',
              subtitle: s.showTajweed ? 'Aktif · ketuk untuk keterangan warna' : 'Mati · warnai hukum bacaan di halaman baca',
              onTap: () => showTajweedLegend(context),
            ),
          ],
        ),
        const GroupLabel('Audio'),
        SettingGroup(
          children: [
            SettingRow(
              icon: Icons.download_rounded,
              title: 'Unduhan audio',
              subtitle: downloads.busy
                  ? 'Sedang mengunduh · ${downloads.queueLength} surat dalam antrean'
                  : '${downloads.downloadedCount(s.qariId)} surat tersimpan untuk ${repo.qari(s.qariId).name}',
              onTap: () => _push(context, const DownloadsPage()),
            ),
            SettingRow(icon: Icons.mic_none_rounded, title: 'Qari', subtitle: repo.qari(s.qariId).name, onTap: () => _showQariPicker(context)),
          ],
        ),
        const GroupLabel('Tampilan'),
        SettingGroup(
          children: [
            SettingRow(
              icon: Icons.text_fields_rounded,
              title: 'Teks dan terjemahan',
              subtitle: [if (s.showLatin) 'Latin', if (s.showIndonesian) 'Indonesia', if (s.showEnglish) 'English'].join(', ').ifEmpty('Hanya teks Arab'),
              onTap: () => showDisplaySettings(context),
            ),
            SettingRow(
              icon: Icons.contrast_rounded,
              title: 'Tema',
              subtitle: switch (s.themeMode) {
                ThemeMode.system => 'Ikuti sistem',
                ThemeMode.light => 'Terang',
                ThemeMode.dark => 'Gelap',
              },
              onTap: () => showDisplaySettings(context),
            ),
          ],
        ),
        const GroupLabel('Sholat'),
        SettingGroup(
          children: [
            SettingRow(
              icon: Icons.notifications_none_rounded,
              title: 'Notifikasi adzan',
              subtitle: '$adzanCount waktu aktif',
              onTap: () => _push(context, const AdzanSettingsPage()),
            ),
            SettingRow(
              icon: Icons.verified_outlined,
              title: 'Keandalan notifikasi',
              subtitle: 'Pastikan adzan dan pengingat muncul saat aplikasi ditutup',
              onTap: () => _push(context, const ReliabilityPage()),
            ),
            SettingRow(
              icon: Icons.widgets_outlined,
              title: 'Widget layar utama',
              subtitle: 'Waktu sholat berikutnya dan hitung mundur, tanpa membuka aplikasi',
              onTap: () => showPrayerWidgetSheet(context),
            ),
            SettingRow(
              icon: Icons.place_outlined,
              title: 'Lokasi',
              subtitle: '${s.location.label} · metode Kemenag RI',
              onTap: () => showLocationPicker(context),
            ),
            SettingRow(
              icon: Icons.event_note_rounded,
              title: 'Koreksi tanggal Hijriah',
              subtitle: '${toHijri(DateTime.now(), adjustDays: s.hijriAdjust).label} (${s.hijriAdjust >= 0 ? '+' : ''}${s.hijriAdjust} hari)',
              onTap: () => _showHijriAdjust(context),
            ),
          ],
        ),
        const GroupLabel('Tentang'),
        SettingGroup(
          children: [
            SettingRow(
              icon: Icons.info_outline_rounded,
              title: 'Sumber data',
              subtitle: 'Kemenag RI, quran.gading.dev, equran.id',
              onTap: () => _showAbout(context),
            ),
            SettingRow(
              icon: Icons.description_outlined,
              title: 'Lisensi',
              subtitle: 'Font dan pustaka yang dipakai',
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Al-Quran',
                applicationIcon: const Padding(padding: EdgeInsets.all(8), child: _LogoBadge()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showQariPicker(BuildContext context) {
    final repo = context.read<QuranRepository>();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (context) {
        final s = context.watch<SettingsStore>();
        final dl = context.watch<DownloadManager>();
        final c = AppColors.of(context);
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            const Text('Pilih qari', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final q in repo.qaris)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(
                  q.id == s.qariId ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: q.id == s.qariId ? c.primary : c.muted,
                ),
                title: Text(q.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${dl.downloadedCount(q.id)} surat tersimpan', style: TextStyle(fontSize: 12, color: c.muted)),
                onTap: () {
                  s.setQariId(q.id);
                  Navigator.of(context).pop();
                },
              ),
          ],
        );
      },
    );
  }

  /// Tanggal Hijriah juga tampil di widget layar utama, jadi widget ikut diperbarui.
  Future<void> _setHijriAdjust(SettingsStore s, int v) async {
    await s.setHijriAdjust(v);
    await PrayerWidget.sync(s);
  }

  void _showHijriAdjust(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (context) {
        final s = context.watch<SettingsStore>();
        final c = AppColors.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Koreksi tanggal Hijriah', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                'Tanggal Hijriah dihitung dengan kalender tabular. Awal bulan di Indonesia ditetapkan lewat sidang isbat, jadi bisa berbeda 1 hari. Sesuaikan di sini bila perlu.',
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Kurangi satu hari',
                    onPressed: s.hijriAdjust > -2 ? () => _setHijriAdjust(s, s.hijriAdjust - 1) : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    children: [
                      Text(
                        toHijri(DateTime.now(), adjustDays: s.hijriAdjust).label,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      Text('${s.hijriAdjust >= 0 ? '+' : ''}${s.hijriAdjust} hari', style: TextStyle(color: c.muted, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(width: 16),
                  IconButton.filledTonal(
                    tooltip: 'Tambah satu hari',
                    onPressed: s.hijriAdjust < 2 ? () => _setHijriAdjust(s, s.hijriAdjust + 1) : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAbout(BuildContext context) {
    final c = AppColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sumber data', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final (title, body) in const [
              (
                'Teks Arab, terjemahan, dan tafsir',
                'Terjemahan dan tafsir Kementerian Agama RI, diambil melalui api.quran.gading.dev. Terjemahan Inggris: Saheeh International.',
              ),
              ('Bacaan latin, audio, dan doa', 'equran.id. Audio murottal dari 6 qari, diunduh per surat dan disimpan di HP.'),
              (
                'Jadwal sholat',
                'Dihitung di HP dengan kriteria Kemenag RI (Subuh 20°, Isya 18°, ihtiyat). Hasilnya sudah dicocokkan dengan jadwal resmi Kemenag.',
              ),
              ('Font', 'Amiri Quran dan Plus Jakarta Sans, keduanya berlisensi SIL Open Font License.'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(body, style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _LogoBadge extends StatelessWidget {
  const _LogoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(color: AppColors.light.primary, borderRadius: BorderRadius.circular(16)),
      padding: const EdgeInsets.all(6),
      child: const AppLogo(size: 52),
    );
  }
}

/// Pengaturan pengingat sedekah.
class ReminderPage extends StatelessWidget {
  const ReminderPage({super.key});

  Future<void> _pick(BuildContext context, ReminderTime current, Future<void> Function(ReminderTime) save) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      helpText: 'Pilih jam pengingat',
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null || !context.mounted) return;
    await save(ReminderTime(picked.hour, picked.minute));
    if (!context.mounted) return;
    unawaited(context.read<AppServices>().rescheduleSedekah());
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    final services = context.read<AppServices>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('Pengingat sedekah')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            SettingGroup(
              children: [
                SettingRow(
                  icon: Icons.notifications_active_outlined,
                  flame: true,
                  title: 'Ingatkan kalau belum check-in',
                  trailing: Switch(
                    value: s.sedekahReminder,
                    onChanged: (v) async {
                      await s.setSedekahReminder(v);
                      unawaited(services.rescheduleSedekah());
                    },
                  ),
                ),
                if (s.sedekahReminder) ...[
                  SettingRow(
                    icon: Icons.schedule_rounded,
                    flame: true,
                    title: 'Pengingat pertama',
                    subtitle: 'Jam ${s.reminderFirst.label}',
                    onTap: () => _pick(context, s.reminderFirst, s.setReminderFirst),
                  ),
                  SettingRow(
                    icon: Icons.nightlight_outlined,
                    flame: true,
                    title: 'Pengingat kedua',
                    subtitle: s.reminderSecondEnabled ? 'Jam ${s.reminderSecond.label}' : 'Mati',
                    onTap: s.reminderSecondEnabled ? () => _pick(context, s.reminderSecond, s.setReminderSecond) : null,
                    trailing: Switch(
                      value: s.reminderSecondEnabled,
                      onChanged: (v) async {
                        await s.setReminderSecondEnabled(v);
                        unawaited(services.rescheduleSedekah());
                      },
                    ),
                  ),
                ],
              ],
            ),
            const NotificationHealthBanner(),
            const SizedBox(height: 12),
            SettingGroup(
              children: [
                SettingRow(
                  icon: Icons.verified_outlined,
                  flame: true,
                  title: 'Keandalan notifikasi',
                  subtitle: 'Izin, latar belakang, dan notifikasi uji',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReliabilityPage())),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Pengingat hanya muncul kalau hari itu belum check-in. Di notifikasi ada tombol "Sudah sedekah" untuk langsung mencatat check-in.',
              style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Notifikasi adzan per waktu sholat dan izin alarm tepat waktu.
class AdzanSettingsPage extends StatefulWidget {
  const AdzanSettingsPage({super.key});

  @override
  State<AdzanSettingsPage> createState() => _AdzanSettingsPageState();
}

class _AdzanSettingsPageState extends State<AdzanSettingsPage> {
  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    final services = context.read<AppServices>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('Notifikasi adzan')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            SettingGroup(
              children: [
                for (final p in Prayer.values.where((p) => p.isFard))
                  SettingRow(
                    icon: Icons.notifications_none_rounded,
                    title: p.label,
                    trailing: Switch(
                      value: s.adzanEnabled(p),
                      onChanged: (v) async {
                        await s.setAdzanEnabled(p, v);
                        unawaited(services.rescheduleAdzan());
                      },
                    ),
                  ),
              ],
            ),
            const NotificationHealthBanner(),
            const SizedBox(height: 12),
            SettingGroup(
              children: [
                SettingRow(
                  icon: Icons.verified_outlined,
                  title: 'Keandalan notifikasi',
                  subtitle: 'Izin, latar belakang, dan notifikasi uji',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReliabilityPage())),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Bunyi notifikasi mengikuti suara notifikasi HP; ubah lewat pengaturan kanal "Waktu sholat" di pengaturan aplikasi Android.',
              style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kelola audio yang sudah diunduh, per qari.
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  late String _qariId = context.read<SettingsStore>().qariId;
  int? _bytes;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshSize());
  }

  Future<void> _refreshSize() async {
    final b = await context.read<DownloadManager>().usedBytes();
    if (mounted) setState(() => _bytes = b);
  }

  String _formatBytes(int b) {
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
    if (b < 1024 * 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _downloadAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unduh semua surat?'),
        content: const Text('Seluruh 114 surat untuk qari ini akan diunduh, kira-kira beberapa ratus MB. Sebaiknya memakai Wi-Fi dan aplikasi tetap terbuka.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Unduh semua')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final repo = context.read<QuranRepository>();
    final dl = context.read<DownloadManager>();
    final qari = repo.qari(_qariId);
    for (final s in repo.surahs) {
      unawaited(dl.download(qari, s).then((_) => _refreshSize()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = context.read<QuranRepository>();
    final dl = context.watch<DownloadManager>();
    final qari = repo.qari(_qariId);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Unduhan audio'),
          actions: [
            if (dl.busy)
              TextButton(onPressed: dl.cancelAll, child: const Text('Batalkan'))
            else
              TextButton(onPressed: _downloadAll, child: const Text('Unduh semua')),
          ],
        ),
        body: Column(
          children: [
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final q in repo.qaris)
                    Padding(
                      padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4),
                      child: ChoiceChip(
                        label: Text('${q.name} (${dl.downloadedCount(q.id)})'),
                        selected: q.id == _qariId,
                        onSelected: (_) => setState(() => _qariId = q.id),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
              child: Row(
                children: [
                  Icon(Icons.sd_storage_outlined, size: 16, color: c.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${dl.downloadedCount(_qariId)} dari 114 surat tersimpan · total semua qari ${_bytes == null ? '...' : _formatBytes(_bytes!)}',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 16 + MediaQuery.paddingOf(context).bottom),
                itemCount: repo.surahs.length,
                itemBuilder: (context, i) {
                  final s = repo.surahs[i];
                  final status = dl.status(qari.id, s.number);
                  final Widget trailing = switch (status) {
                    DownloadStatus.done => IconButton(
                      tooltip: 'Hapus audio ${s.latin}',
                      icon: Icon(Icons.delete_outline_rounded, color: c.muted),
                      onPressed: () async {
                        await dl.delete(qari.id, s.number);
                        unawaited(_refreshSize());
                      },
                    ),
                    DownloadStatus.downloading => SizedBox(
                      width: 48,
                      child: Center(
                        child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(value: dl.progress(qari.id, s.number), strokeWidth: 3)),
                      ),
                    ),
                    DownloadStatus.queued => IconButton(
                      tooltip: 'Batalkan',
                      icon: Icon(Icons.schedule_rounded, color: c.muted),
                      onPressed: () => dl.cancel(qari.id, s.number),
                    ),
                    DownloadStatus.failed || DownloadStatus.none => IconButton(
                      tooltip: 'Unduh ${s.latin}',
                      icon: Icon(
                        status == DownloadStatus.failed ? Icons.refresh_rounded : Icons.download_rounded,
                        color: status == DownloadStatus.failed ? c.warn : c.primary,
                      ),
                      onPressed: () => dl.download(qari, s).then((_) => _refreshSize()),
                    ),
                  };
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: StarNumber(text: '${s.number}', color: c.primary),
                    title: Text(s.latin, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(switch (status) {
                      DownloadStatus.done => 'Tersimpan · ${s.ayahCount} ayat',
                      DownloadStatus.downloading => 'Mengunduh ${(dl.progress(qari.id, s.number) * 100).round()}%',
                      DownloadStatus.queued => 'Dalam antrean',
                      DownloadStatus.failed => 'Gagal, ketuk untuk coba lagi',
                      DownloadStatus.none => '${s.ayahCount} ayat',
                    }, style: TextStyle(fontSize: 12, color: status == DownloadStatus.failed ? c.warn : c.muted)),
                    trailing: trailing,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
