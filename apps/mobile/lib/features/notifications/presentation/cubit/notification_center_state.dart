part of 'notification_center_cubit.dart';

/// Push bildirimine dokunuldu: açılacak tur tarihi (yoksa bildirim kutusu açılır).
final class OpenRequest extends Equatable {
  const OpenRequest(this.departureId, this.seq);

  final String? departureId;
  final int seq;

  @override
  List<Object?> get props => [departureId, seq];
}

final class NotificationCenterState extends Equatable {
  const NotificationCenterState({
    this.isActive = false,
    this.unreadCount = 0,
    this.pushPermissionGranted = true,
    this.openRequest,
  });

  /// Müşteri oturumu açık.
  final bool isActive;
  final int unreadCount;

  /// İzin reddedildiyse bildirim kutusunda uyarı gösterilir.
  final bool pushPermissionGranted;
  final OpenRequest? openRequest;

  /// Her olayda artan sıra (aynı içerikli iki olay da ayrı yakalansın).
  int get eventSeq => openRequest?.seq ?? 0;

  NotificationCenterState copyWith({
    bool? isActive,
    int? unreadCount,
    bool? pushPermissionGranted,
    OpenRequest? openRequest,
  }) => NotificationCenterState(
    isActive: isActive ?? this.isActive,
    unreadCount: unreadCount ?? this.unreadCount,
    pushPermissionGranted: pushPermissionGranted ?? this.pushPermissionGranted,
    openRequest: openRequest ?? this.openRequest,
  );

  @override
  List<Object?> get props => [isActive, unreadCount, pushPermissionGranted, openRequest];
}
