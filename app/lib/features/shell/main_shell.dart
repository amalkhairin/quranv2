import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/notch_nav_bar.dart';
import '../../services/app_services.dart';
import '../../services/notification_service.dart';
import '../../services/prayer_widget.dart';
import '../audio/audio_controller.dart';
import '../audio/audio_ui.dart';
import '../doa/doa_tab.dart';
import '../home/home_tab.dart';
import '../more/reliability.dart';
import '../more/more_tab.dart';
import '../prayer/prayer_tab.dart';
import '../reader/reader_page.dart';
import '../sedekah/sedekah_store.dart';
import '../sedekah/sedekah_widgets.dart';

/// Kerangka utama: 4 tab dengan navigasi notch dan pemutar mini.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _items = [
    NotchNavItem(icon: Icons.auto_stories_rounded, label: 'Quran'),
    NotchNavItem(icon: Icons.wb_sunny_outlined, label: 'Sholat'),
    NotchNavItem(icon: Icons.nightlight_round, label: 'Doa'),
    NotchNavItem(icon: Icons.grid_view_rounded, label: 'Lainnya'),
  ];

  int _index = 0;
  int _previous = 0;
  final List<GlobalKey> _keys = List.generate(4, (_) => GlobalKey());
  late final AnimationController _switch = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  StreamSubscription<NotificationResponse>? _notifSub;
  DateTime _lastReschedule = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final services = context.read<AppServices>();
    _notifSub = NotificationService.instance.responses.listen(_onNotification);
    PrayerWidget.setOpenTabHandler(_openTab);
    unawaited(services.rescheduleAll().then((_) => services.refreshHealth()));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final launch = NotificationService.instance.takeLaunchResponse();
      if (launch != null) {
        _onNotification(launch);
        return;
      }
      // Dibuka dengan mengetuk widget layar utama.
      final tab = await PrayerWidget.takeLaunchTab();
      if (tab != null) {
        _openTab(tab);
        return;
      }
      if (mounted) await maybeAskBackground(context);
    });
  }

  void _openTab(String tab) {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (tab == 'prayer') _go(1);
  }

  @override
  void dispose() {
    PrayerWidget.setOpenTabHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    _notifSub?.cancel();
    _switch.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final services = context.read<AppServices>();
    services.sedekah.refreshDay();
    // Izin bisa berubah di pengaturan HP; kalau berubah, jadwal langsung dibuat ulang.
    unawaited(services.refreshHealth());
    // Perbarui jadwal notifikasi paling sering sekali per jam.
    if (DateTime.now().difference(_lastReschedule) > const Duration(hours: 1)) {
      _lastReschedule = DateTime.now();
      unawaited(services.rescheduleAll());
    }
  }

  void _onNotification(NotificationResponse r) {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (r.actionId == kActionSedekahDone) {
      _go(0);
      unawaited(performCheckIn(context));
    } else if (r.payload == kPayloadSedekah) {
      _go(0);
    } else if (r.payload == kPayloadAdzan) {
      _go(1);
    }
  }

  void _go(int i) {
    if (i == _index) return;
    setState(() {
      _previous = _index;
      _index = i;
    });
    if (MediaQuery.of(context).disableAnimations) {
      _switch.value = 1;
    } else {
      _switch.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final hasPlayer = context.select<AudioController, bool>((a) => a.hasSession);
    final playerHeight = hasPlayer ? 74.0 : 0.0;
    final bottomSpace = media.padding.bottom + NotchNavBar.totalHeight + playerHeight + 24;
    // Kartu sedekah ikut berganti hari walau aplikasi tidak ditutup.
    context.watch<SedekahStore>();

    final tabs = [
      HomeTab(onOpenPrayer: () => _go(1), bottomSpace: bottomSpace),
      PrayerTab(bottomSpace: bottomSpace),
      DoaTab(bottomSpace: bottomSpace),
      MoreTab(bottomSpace: bottomSpace),
    ];

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(context),
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _switch,
                  builder: (context, _) {
                    final t = Curves.easeOutCubic.transform(_switch.value);
                    final dir = _index >= _previous ? 1.0 : -1.0;
                    return Stack(fit: StackFit.expand, children: [for (var i = 0; i < tabs.length; i++) _buildTab(i, tabs[i], t, dir)]);
                  },
                ),
              ),
              // Latar di belakang status bar supaya konten yang digulir tidak menimpa jam dan ikon.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: media.padding.top,
                child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
              ),
              if (hasPlayer)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: media.padding.bottom + NotchNavBar.totalHeight + 16,
                  child: PlayerBar(
                    showClose: true,
                    onOpen: () {
                      final audio = context.read<AudioController>();
                      final surah = audio.surah;
                      if (surah == null) return;
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReaderPage.surah(surah: surah.number, initialAyah: audio.ayah),
                        ),
                      );
                    },
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                bottom: media.padding.bottom + 14,
                child: NotchNavBar(items: _items, index: _index, onChanged: _go),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Semua tab tetap hidup (state terjaga); yang tidak aktif disembunyikan.
  /// Struktur widget dibuat selalu sama supaya state tab tidak hilang.
  Widget _buildTab(int i, Widget tab, double t, double dir) {
    final active = i == _index;
    final leaving = i == _previous && _switch.isAnimating && _previous != _index;
    final visible = active || leaving;
    final opacity = active ? t : (leaving ? 1 - t : 0.0);
    final dx = active ? (1 - t) * 28 * dir : (leaving ? -t * 28 * dir : 0.0);
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: visible,
        child: IgnorePointer(
          ignoring: !active,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(dx, 0),
              child: KeyedSubtree(key: _keys[i], child: tab),
            ),
          ),
        ),
      ),
    );
  }
}
