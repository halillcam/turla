import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/errors/panel_failure.dart';
import '../../../../core/utils/password_generator.dart';
import '../../../staff/domain/entities/new_account.dart';
import '../../../staff/domain/entities/staff_member.dart';
import '../../../staff/domain/repositories/account_repository.dart';
import '../../../tours/domain/entities/departure.dart';
import '../../../tours/domain/repositories/tour_admin_repository.dart';
import '../../domain/entities/participant_ticket.dart';
import '../../domain/repositories/ticket_admin_repository.dart';

/// Bir tarihin merkezi: katılımcı / bilet listesi, tur sorumlusu, yönetici iptali,
/// panelden bilet kesme ve tek adımda dış müşteri ekleme.
/// İşlemlerden sonra liste yeniden çekilmez, yerelde güncellenir.
class ParticipantsCubit extends Cubit<ParticipantsState> {
  ParticipantsCubit({
    required this.companyId,
    required Departure departure,
    required TicketAdminRepository ticketRepository,
    required AccountRepository accountRepository,
    required TourAdminRepository tourRepository,
    String Function()? passwordGenerator,
  }) : _tickets = ticketRepository,
       _accounts = accountRepository,
       _tours = tourRepository,
       _generatePassword = passwordGenerator ?? PasswordGenerator.generate,
       super(ParticipantsState(departure: departure));

  final String companyId;
  final TicketAdminRepository _tickets;
  final AccountRepository _accounts;
  final TourAdminRepository _tours;
  final String Function() _generatePassword;

  Departure get departure => state.departure;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final results = await Future.wait([
        _tickets.listDepartureTickets(departure.id),
        // Firmanın panelden açtığı aktif hesaplar: bilet kesilebilecek müşteriler ve
        // atanabilecek tur sorumluları (tek istek).
        _accounts.listMembers(
          companyId,
          roles: const [UserRole.customer, UserRole.guide],
          activeOnly: true,
        ),
      ]);
      final members = results[1] as List<StaffMember>;
      emit(
        state.copyWith(
          status: LoadStatus.ready,
          tickets: results[0] as List<ParticipantTicket>,
          customers: members.where((m) => m.role == UserRole.customer).toList(),
          guides: members.where((m) => m.role == UserRole.guide).toList(),
        ),
      );
    } on PanelFailure catch (failure) {
      emit(state.copyWith(status: LoadStatus.failure, loadFailure: failure.reason));
    }
  }

  Future<ActionResult<ParticipantTicket>> cancel(String ticketId) => _busy(() async {
    final updated = await _tickets.cancelTicket(ticketId);
    emit(
      state.copyWith(
        tickets: [for (final ticket in state.tickets) ticket.id == updated.id ? updated : ticket],
      ),
    );
    return updated;
  });

  Future<ActionResult<ParticipantTicket>> issue({
    required String customerId,
    String? passengerName,
  }) => _busy(() async {
    final created = await _tickets.issueTicket(
      departureId: departure.id,
      customerId: customerId,
      passengerName: passengerName,
    );
    emit(state.copyWith(tickets: [...state.tickets, created]));
    return created;
  });

  /// Tarihin tur sorumlusunu değiştirir (null: atamayı kaldırır). Diğer alanlar aynen kalır.
  Future<ActionResult<Departure>> changeGuide(String? guideId) =>
      _busy(() => _assignGuide(guideId));

  /// Dış müşteri: MUS- hesabı açılır (geçici şifre burada üretilir) ve bu tarihe bilet kesilir.
  /// Hesap açılıp bilet kesilemezse müşteri listeye eklenir; "Bilet kes" ile yeniden denenir.
  Future<ActionResult<NewLogin>> addOutsideCustomer({required String fullName, String? phone}) =>
      _busy(() async {
        final (member, password) = await _openAccount(UserRole.customer, fullName, phone);
        emit(state.copyWith(customers: [...state.customers, member]));
        var completed = true;
        try {
          final ticket = await _tickets.issueTicket(
            departureId: departure.id,
            customerId: member.id,
          );
          emit(state.copyWith(tickets: [...state.tickets, ticket]));
        } on PanelFailure {
          completed = false;
        }
        return NewLogin(loginId: member.loginId!, password: password, completed: completed);
      });

  /// Yeni tur sorumlusu: REH- hesabı açılır ve bu tarihe atanır. Atanamazsa hesap listede
  /// kalır; "Değiştir" ile yeniden seçilir.
  Future<ActionResult<NewLogin>> addGuide({required String fullName, String? phone}) =>
      _busy(() async {
        final (member, password) = await _openAccount(UserRole.guide, fullName, phone);
        emit(state.copyWith(guides: [...state.guides, member]));
        var completed = true;
        try {
          await _assignGuide(member.id);
        } on PanelFailure {
          completed = false;
        }
        return NewLogin(loginId: member.loginId!, password: password, completed: completed);
      });

  /// Firma hesabı açar (geçici şifre istemcide güvenli rastgele üretilir).
  Future<(StaffMember, String)> _openAccount(UserRole role, String fullName, String? phone) async {
    final password = _generatePassword();
    final name = fullName.trim();
    final trimmedPhone = phone?.trim() ?? '';
    final account = await _accounts.createAccount(
      NewAccount(
        role: role,
        companyId: companyId,
        fullName: name,
        password: password,
        phone: trimmedPhone.isEmpty ? null : trimmedPhone,
      ),
    );
    final member = StaffMember(
      id: account.userId,
      fullName: name,
      role: role,
      isActive: true,
      loginId: account.loginId ?? account.email,
      phone: trimmedPhone.isEmpty ? null : trimmedPhone,
    );
    return (member, password);
  }

  Future<Departure> _assignGuide(String? guideId) async {
    final current = departure.toDraft();
    final updated = await _tours.updateDeparture(
      departure.id,
      DepartureDraft(
        departureAt: current.departureAt,
        capacity: current.capacity,
        guideId: guideId,
        busPlate: current.busPlate,
        driverName: current.driverName,
        driverPhone: current.driverPhone,
      ),
    );
    emit(state.copyWith(departure: updated));
    return updated;
  }

  Future<ActionResult<T>> _busy<T>(Future<T> Function() action) async {
    emit(state.copyWith(isBusy: true));
    final result = await runAction(action);
    emit(state.copyWith(isBusy: false));
    return result;
  }
}

/// Tarih penceresinden açılan hesabın giriş bilgisi (şifre bir kez gösterilir).
/// [completed]: ikinci adım (bilet kesme / tarihe atama) da başarılı oldu.
final class NewLogin extends Equatable {
  const NewLogin({required this.loginId, required this.password, required this.completed});

  final String loginId;
  final String password;
  final bool completed;

  @override
  List<Object?> get props => [loginId, password, completed];
}

final class ParticipantsState extends Equatable {
  const ParticipantsState({
    required this.departure,
    this.status = LoadStatus.initial,
    this.tickets = const [],
    this.customers = const [],
    this.guides = const [],
    this.loadFailure,
    this.isBusy = false,
  });

  /// Güncel tarih (tur sorumlusu değişince yenilenir; pencere kapanınca tabloya döner).
  final Departure departure;
  final LoadStatus status;
  final List<ParticipantTicket> tickets;

  /// Bilet kesilebilecek aktif müşteriler.
  final List<StaffMember> customers;

  /// Atanabilecek aktif tur sorumluları.
  final List<StaffMember> guides;
  final PanelFailureReason? loadFailure;
  final bool isBusy;

  /// Koltuk tutan bilet sayısı (tarih listesindeki "satılan" sütunu bununla güncellenir).
  int get soldSeats => tickets.where((ticket) => ticket.holdsSeat).length;

  /// Tarihin tur sorumlusu (listede yoksa, ör. pasifleştirildiyse null).
  StaffMember? get guide {
    final id = departure.guideId;
    if (id == null) return null;
    for (final member in guides) {
      if (member.id == id) return member;
    }
    return null;
  }

  /// Önce geçerli biletler, sonra iptaller; her grup alış sırasına göre.
  List<ParticipantTicket> get sortedTickets => [
    ...tickets.where((ticket) => ticket.holdsSeat),
    ...tickets.where((ticket) => !ticket.holdsSeat),
  ];

  ParticipantsState copyWith({
    Departure? departure,
    LoadStatus? status,
    List<ParticipantTicket>? tickets,
    List<StaffMember>? customers,
    List<StaffMember>? guides,
    PanelFailureReason? loadFailure,
    bool? isBusy,
  }) => ParticipantsState(
    departure: departure ?? this.departure,
    status: status ?? this.status,
    tickets: tickets ?? this.tickets,
    customers: customers ?? this.customers,
    guides: guides ?? this.guides,
    loadFailure: loadFailure ?? this.loadFailure,
    isBusy: isBusy ?? this.isBusy,
  );

  @override
  List<Object?> get props => [departure, status, tickets, customers, guides, loadFailure, isBusy];
}
