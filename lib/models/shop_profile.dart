import '../core/formatters.dart';
import 'firestore_dates.dart';

/// The shop's own details and settings, saved in `shops/{shopId}`.
/// Times are minutes since midnight, so 480 is 8:00 AM.
class ShopProfile {
  const ShopProfile({
    required this.id,
    this.name = 'My Grocery Shop',
    this.address = '',
    this.addressNote = '',
    this.phone = '',
    this.mobile = '',
    this.weekdayOpen = 480,
    this.weekdayClose = 1200,
    this.sundayOpen = 480,
    this.sundayClose = 840,
    this.sundayClosed = false,
    this.orderNotifications = true,
    this.slotMinutes = 30,
    this.maxOrdersPerSlot = 5,
    this.notificationsReadAt,
  });

  final String id;
  final String name;

  /// Where customers collect their orders.
  final String address;

  /// Extra pickup hint, for example "Front dispatch counter".
  final String addressNote;
  final String phone;
  final String mobile;

  /// Monday to Saturday opening and closing time.
  final int weekdayOpen;
  final int weekdayClose;
  final int sundayOpen;
  final int sundayClose;
  final bool sundayClosed;

  /// Whether new order alerts are shown.
  final bool orderNotifications;

  /// Length of one pickup slot offered to customers.
  final int slotMinutes;

  /// How many orders the shop accepts for the same pickup slot.
  final int maxOrdersPerSlot;

  /// Alerts older than this are shown as read.
  final DateTime? notificationsReadAt;

  String get weekdayHoursLabel =>
      '${formatMinutesOfDay(weekdayOpen)} – ${formatMinutesOfDay(weekdayClose)}';

  String get sundayHoursLabel => sundayClosed
      ? 'Closed'
      : '${formatMinutesOfDay(sundayOpen)} – ${formatMinutesOfDay(sundayClose)}';

  /// Opening time on [day] in minutes since midnight. Null when closed.
  int? openMinutesOn(DateTime day) {
    final isSunday = day.weekday == DateTime.sunday;
    if (isSunday && sundayClosed) return null;
    return isSunday ? sundayOpen : weekdayOpen;
  }

  /// Closing time on [day] in minutes since midnight. Null when closed.
  int? closeMinutesOn(DateTime day) {
    final isSunday = day.weekday == DateTime.sunday;
    if (isSunday && sundayClosed) return null;
    return isSunday ? sundayClose : weekdayClose;
  }

  /// True when the shop is open at [time].
  bool isOpenAt(DateTime time) {
    final open = openMinutesOn(time);
    final close = closeMinutesOn(time);
    if (open == null || close == null) return false;
    final minutes = time.hour * 60 + time.minute;
    return minutes >= open && minutes < close;
  }

  /// "Open until 8:00 PM", "Opens at 8:00 AM" or "Closed today", shown to
  /// customers next to the shop name.
  String openStatusLabel(DateTime now) {
    final open = openMinutesOn(now);
    final close = closeMinutesOn(now);
    if (open == null || close == null) return 'Closed today';
    final minutes = now.hour * 60 + now.minute;
    if (minutes < open) return 'Opens at ${formatMinutesOfDay(open)}';
    if (minutes >= close) return 'Closed for today';
    return 'Open until ${formatMinutesOfDay(close)}';
  }

  /// The pickup slots a customer can still choose on [day]: slots that have
  /// not started yet and leave the shop [leadMinutes] to prepare the order.
  List<DateTime> bookableSlotsOn(
    DateTime day, {
    required DateTime now,
    int leadMinutes = 20,
  }) {
    final earliest = now.add(Duration(minutes: leadMinutes));
    return [
      for (final start in pickupSlotsFor(day))
        DateTime(day.year, day.month, day.day, start ~/ 60, start % 60),
    ].where((slot) => !slot.isBefore(earliest)).toList();
  }

  /// "9:00 AM – 9:30 AM" for a slot starting at [start].
  String slotLabel(DateTime start) {
    final step = slotMinutes <= 0 ? 30 : slotMinutes;
    return '${formatClock(start)} – '
        '${formatClock(start.add(Duration(minutes: step)))}';
  }

  /// Start times (minutes since midnight) of the pickup slots on [day].
  List<int> pickupSlotsFor(DateTime day) {
    final isSunday = day.weekday == DateTime.sunday;
    if (isSunday && sundayClosed) return const <int>[];
    final open = isSunday ? sundayOpen : weekdayOpen;
    final close = isSunday ? sundayClose : weekdayClose;
    final step = slotMinutes <= 0 ? 30 : slotMinutes;
    return [
      for (var start = open; start + step <= close; start += step) start,
    ];
  }

  ShopProfile copyWith({
    String? name,
    String? address,
    String? addressNote,
    String? phone,
    String? mobile,
    int? weekdayOpen,
    int? weekdayClose,
    int? sundayOpen,
    int? sundayClose,
    bool? sundayClosed,
    bool? orderNotifications,
    int? slotMinutes,
    int? maxOrdersPerSlot,
    DateTime? notificationsReadAt,
  }) {
    return ShopProfile(
      id: id,
      name: name ?? this.name,
      address: address ?? this.address,
      addressNote: addressNote ?? this.addressNote,
      phone: phone ?? this.phone,
      mobile: mobile ?? this.mobile,
      weekdayOpen: weekdayOpen ?? this.weekdayOpen,
      weekdayClose: weekdayClose ?? this.weekdayClose,
      sundayOpen: sundayOpen ?? this.sundayOpen,
      sundayClose: sundayClose ?? this.sundayClose,
      sundayClosed: sundayClosed ?? this.sundayClosed,
      orderNotifications: orderNotifications ?? this.orderNotifications,
      slotMinutes: slotMinutes ?? this.slotMinutes,
      maxOrdersPerSlot: maxOrdersPerSlot ?? this.maxOrdersPerSlot,
      notificationsReadAt: notificationsReadAt ?? this.notificationsReadAt,
    );
  }

  factory ShopProfile.fromMap(String id, Map<String, dynamic> map) {
    int number(String key, int fallback) {
      return (map[key] as num?)?.toInt() ?? fallback;
    }

    return ShopProfile(
      id: id,
      name: map['name'] as String? ?? 'My Grocery Shop',
      address: map['address'] as String? ?? '',
      addressNote: map['addressNote'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      mobile: map['mobile'] as String? ?? '',
      weekdayOpen: number('weekdayOpen', 480),
      weekdayClose: number('weekdayClose', 1200),
      sundayOpen: number('sundayOpen', 480),
      sundayClose: number('sundayClose', 840),
      sundayClosed: map['sundayClosed'] as bool? ?? false,
      orderNotifications: map['orderNotifications'] as bool? ?? true,
      slotMinutes: number('slotMinutes', 30),
      maxOrdersPerSlot: number('maxOrdersPerSlot', 5),
      notificationsReadAt: readDate(map['notificationsReadAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'address': address,
      'addressNote': addressNote,
      'phone': phone,
      'mobile': mobile,
      'weekdayOpen': weekdayOpen,
      'weekdayClose': weekdayClose,
      'sundayOpen': sundayOpen,
      'sundayClose': sundayClose,
      'sundayClosed': sundayClosed,
      'orderNotifications': orderNotifications,
      'slotMinutes': slotMinutes,
      'maxOrdersPerSlot': maxOrdersPerSlot,
      'notificationsReadAt': writeDate(notificationsReadAt),
    };
  }
}
