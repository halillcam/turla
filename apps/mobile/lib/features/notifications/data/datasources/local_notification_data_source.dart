import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../core/constants/strings.dart';
import 'push_messaging_data_source.dart';

/// Telefonun bildirim çubuğuna düşen yerel bildirimler ve tur duyuruları kanalı.
///
/// Android, FCM bildirimini sadece uygulama arka plandayken kendisi gösterir; uygulama
/// açıkken gelen duyuru buradan sistem bildirimi olarak gösterilir. Kanal yüksek
/// önemlidir: sesli ve ekranın üstünden düşer (heads-up). Arka plandaki FCM bildirimleri
/// de aynı kanala gelir (manifest `default_notification_channel_id` + send-push).
abstract interface class LocalNotificationDataSource {
  /// Duyuruyu sistem bildirimi olarak gösterir.
  Future<void> show(PushMessage message);

  /// Kullanıcı bu kaynaktan gösterilen bir bildirime dokundu: tur tarihi (yoksa null).
  Stream<String?> get taps;
}

/// Android kanalı. Kimlik `AndroidManifest.xml` ve `send-push/rules.ts` ile aynı olmalı.
abstract final class NotificationChannels {
  static const String announcements = 'turla_announcements';

  /// `res/drawable/ic_notification.xml` (tek renkli "T").
  static const String smallIcon = 'ic_notification';
}

class FlutterLocalNotificationDataSource implements LocalNotificationDataSource {
  FlutterLocalNotificationDataSource._(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<String?> _taps = StreamController<String?>.broadcast();
  int _nextId = 0;

  /// Kanalı oluşturur ve eklentiyi başlatır. Başarısız olursa sessiz bir örnek döner
  /// (uygulama içi bildirim kutusu yine çalışır).
  static Future<LocalNotificationDataSource> initialize() async {
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      final source = FlutterLocalNotificationDataSource._(plugin);
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(NotificationChannels.smallIcon),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          source._taps.add(payload == null || payload.isEmpty ? null : payload);
        },
      );
      await plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              NotificationChannels.announcements,
              AppStrings.announcementsChannelName,
              description: AppStrings.announcementsChannelDescription,
              importance: Importance.high,
            ),
          );
      return source;
    } on Object {
      return const DisabledLocalNotificationDataSource();
    }
  }

  @override
  Future<void> show(PushMessage message) => _plugin.show(
    id: _nextId++,
    title: message.title,
    body: message.body,
    payload: message.departureId ?? '',
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        NotificationChannels.announcements,
        AppStrings.announcementsChannelName,
        channelDescription: AppStrings.announcementsChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: NotificationChannels.smallIcon,
        color: AppColors.primary,
      ),
    ),
  );

  @override
  Stream<String?> get taps => _taps.stream;
}

/// Bildirim eklentisi kullanılamıyorsa (ör. testler) hiçbir şey yapmaz.
class DisabledLocalNotificationDataSource implements LocalNotificationDataSource {
  const DisabledLocalNotificationDataSource();

  @override
  Future<void> show(PushMessage message) async {}

  @override
  Stream<String?> get taps => const Stream.empty();
}
