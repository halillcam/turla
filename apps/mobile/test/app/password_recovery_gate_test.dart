import 'package:flutter_test/flutter_test.dart';
import 'package:turla_mobile/app/router/password_recovery_gate.dart';

void main() {
  test('oturum henüz yüklenmeden gelen kurtarma isteği oturum açılınca bir kez yönlendirir', () {
    final gate = PasswordRecoveryGate();
    expect(gate.onRecoveryRequested(isSignedIn: false), isFalse);
    expect(gate.onSessionChanged(isSignedIn: false), isFalse);
    expect(gate.onSessionChanged(isSignedIn: true), isTrue);
    expect(gate.onSessionChanged(isSignedIn: true), isFalse);
  });

  test('oturum zaten açıksa hemen yönlendirir, sonra tekrar etmez', () {
    final gate = PasswordRecoveryGate();
    expect(gate.onRecoveryRequested(isSignedIn: true), isTrue);
    expect(gate.onSessionChanged(isSignedIn: true), isFalse);
  });

  test('kurtarma isteği yokken oturum değişimi yönlendirmez', () {
    expect(PasswordRecoveryGate().onSessionChanged(isSignedIn: true), isFalse);
  });
}
