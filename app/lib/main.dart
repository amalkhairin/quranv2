import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app.dart';
import 'services/app_services.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await JustAudioBackground.init(
    androidNotificationChannelId: 'id.quran.alquran.audio',
    androidNotificationChannelName: 'Pemutar murottal',
    androidNotificationIcon: 'drawable/ic_stat_notify',
    androidNotificationOngoing: true,
    notificationColor: const Color(0xFF0E7A5A),
  );
  await NotificationService.instance.init();

  final services = AppServices();
  await services.init();

  LicenseRegistry.addLicense(() async* {
    for (final (pkg, file) in [('Amiri Quran', 'OFL-AmiriQuran.txt'), ('Plus Jakarta Sans', 'OFL-PlusJakartaSans.txt')]) {
      yield LicenseEntryWithLineBreaks([pkg], await rootBundle.loadString('assets/fonts/$file'));
    }
  });

  runApp(QuranApp(services: services));
}
