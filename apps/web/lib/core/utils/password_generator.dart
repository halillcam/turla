import 'dart:math';

/// Panelden açılan hesaplar için geçici şifre (bir kez gösterilir, hesap sahibine iletilir).
///
/// Karıştırılan karakterler (0/O, 1/l/I) yoktur; Edge Function'daki şifre sıfırlama
/// kuralıyla aynı alfabe. Güvenli rastgele kaynak kullanılır.
abstract final class PasswordGenerator {
  static const String _alphabet = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int length = 10;

  static String generate([Random? random]) {
    final source = random ?? Random.secure();
    return List.generate(length, (_) => _alphabet[source.nextInt(_alphabet.length)]).join();
  }
}
