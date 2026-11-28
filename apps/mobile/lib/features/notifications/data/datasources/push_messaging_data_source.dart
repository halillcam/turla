import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Push mesajı (başlık, metin, tur tarihi).
typedef PushMessage = ({String title, String body, String? departureId});

/// Firebase Cloud Messaging sarmalayıcısı. Firebase yapılandırılmamışsa
/// ([isAvailable] false) tüm çağrılar etkisizdir.
abstract interface class PushMessagingDataSource {
  bool get isAvailable;

  Future<bool> requestPermission();

  Future<bool> hasPermission();

  /// FCM kaydını başlatır; token [tokens] akışından gelir (yenilenince de).
  Future<void> register();

  /// FCM kaydını siler (bu telefona artık push gelmez).
  Future<void> unregister();

  Stream<String> get tokens;

  /// En son bilinen token (çıkışta sunucudan silmek için).
  String? get currentToken;

  /// Bildirime dokunulunca (uygulama arka planda/kapalıyken) mesaj.
  Stream<PushMessage> get opened;

  /// Uygulama açıkken gelen mesaj (sistem bildirimi göstermez).
  Stream<PushMessage> get foreground;

  /// Uygulama kapalıyken bildirime dokunup açıldıysa o mesaj.
  Future<PushMessage?> initialMessage();
}

/// Klasik FCM kayıt token'ı kullanılır (`getToken` + `onTokenRefresh`). firebase_messaging
/// 17'nin yeni `register()`/`onRegistered` API'si token yerine Firebase Installation ID verir ve
/// ikinci girişte olay yeniden gelmeyebilir; FCM HTTP v1 `message.token` ise kayıt token'ı
/// bekler (son düzlük testinde gerçek telefonda hiç kayıt oluşmadığı görüldü).
// ignore_for_file: deprecated_member_use
class FirebasePushMessagingDataSource implements PushMessagingDataSource {
  FirebasePushMessagingDataSource._(this._available) {
    if (_available) {
      _refreshSubscription = FirebaseMessaging.instance.onTokenRefresh.listen(_emit);
    }
  }

  /// Firebase'i başlatır; google-services.json yoksa push kapalı döner.
  static Future<FirebasePushMessagingDataSource> initialize() async {
    try {
      await Firebase.initializeApp();
      return FirebasePushMessagingDataSource._(true);
    } on Object {
      return FirebasePushMessagingDataSource._(false);
    }
  }

  final bool _available;
  final StreamController<String> _tokens = StreamController<String>.broadcast();
  String? _currentToken;
  // Uygulama boyu yaşar (token yenilemesi kaçmasın).
  // ignore: unused_field
  StreamSubscription<String>? _refreshSubscription;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  void _emit(String token) {
    _currentToken = token;
    _tokens.add(token);
  }

  @override
  bool get isAvailable => _available;

  @override
  String? get currentToken => _currentToken;

  @override
  Future<bool> requestPermission() async {
    if (!_available) return false;
    final settings = await _messaging.requestPermission();
    return _granted(settings.authorizationStatus);
  }

  @override
  Future<bool> hasPermission() async {
    if (!_available) return false;
    final settings = await _messaging.getNotificationSettings();
    return _granted(settings.authorizationStatus);
  }

  @override
  Future<void> register() async {
    if (!_available) return;
    final token = await _messaging.getToken();
    if (token != null && token.isNotEmpty) _emit(token);
  }

  @override
  Future<void> unregister() async {
    if (!_available) return;
    _currentToken = null;
    // Token silinir: bu telefona önceki hesabın push'u gelmez; sonraki girişte yenisi alınır.
    await _messaging.deleteToken();
  }

  @override
  Stream<String> get tokens => _tokens.stream;

  @override
  Stream<PushMessage> get opened =>
      _available ? FirebaseMessaging.onMessageOpenedApp.map(_toMessage) : const Stream.empty();

  @override
  Stream<PushMessage> get foreground =>
      _available ? FirebaseMessaging.onMessage.map(_toMessage) : const Stream.empty();

  @override
  Future<PushMessage?> initialMessage() async {
    if (!_available) return null;
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _toMessage(message);
  }

  static bool _granted(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized || status == AuthorizationStatus.provisional;

  static PushMessage _toMessage(RemoteMessage message) => (
    title: message.notification?.title ?? '',
    body: message.notification?.body ?? '',
    departureId: message.data['departure_id'] as String?,
  );
}
