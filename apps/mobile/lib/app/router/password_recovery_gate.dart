/// Şifre sıfırlama bağlantısıyla gelen "yeni şifre ekranına git" isteğini, oturum hazır
/// olana kadar bekletir.
///
/// Bağlantıya dokununca Supabase kurtarma olayını, oturum profili daha yüklenmeden yayar.
/// O anda yeni şifre ekranına gidilirse yönlendirme kuralı (oturum yoksa yeni şifre ekranı
/// açılmaz) girişe çevirir, oturum gelince de Turlar'a atar; kullanıcı ekranı hiç görmez.
/// Bu sınıf isteği not eder ve oturum açıldığı anda bir kez "şimdi git" der.
class PasswordRecoveryGate {
  bool _pending = false;

  /// Kurtarma olayı geldi. Oturum zaten açıksa hemen gidilir (true); değilse beklenir.
  bool onRecoveryRequested({required bool isSignedIn}) {
    if (isSignedIn) {
      _pending = false;
      return true;
    }
    _pending = true;
    return false;
  }

  /// Oturum değişti. Bekleyen istek varsa ve oturum açıldıysa bir kez true döner.
  bool onSessionChanged({required bool isSignedIn}) {
    if (!_pending || !isSignedIn) return false;
    _pending = false;
    return true;
  }
}
