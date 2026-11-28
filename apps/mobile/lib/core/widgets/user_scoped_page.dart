import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/auth/presentation/bloc/session_bloc.dart';

/// Hesaba özel sayfa (bilet detayı, aktif tur, sohbet, duyurular).
///
/// Alt menünün her sekmesi kendi sayfa yığınını saklar; çıkış yapılıp başka hesapla
/// girildiğinde önceki hesabın açık bıraktığı sayfa görünmesin diye, oturumdaki kullanıcı
/// değişince sayfa kendini kapatır ve sekme kök ekranına (Turlarım listesi) döner.
class UserScopedPage extends StatefulWidget {
  const UserScopedPage({required this.child, super.key});

  final Widget child;

  @override
  State<UserScopedPage> createState() => _UserScopedPageState();
}

class _UserScopedPageState extends State<UserScopedPage> {
  late final String? _ownerId = context.read<SessionBloc>().state.profile?.id;
  bool _closing = false;

  @override
  Widget build(BuildContext context) {
    return BlocListener<SessionBloc, SessionState>(
      listenWhen: (_, current) => current.profile?.id != _ownerId,
      listener: (context, _) => _close(),
      child: widget.child,
    );
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }
}
