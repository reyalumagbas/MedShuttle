import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../services/api_service.dart';

enum RideStatus {
  pending,
  confirmed,
  onTheWay,
  dispatched,
  completed,
  cancelled,
}

RideStatus rideStatusFromApi(String status) {
  switch (status) {
    case 'confirmed':
      return RideStatus.confirmed;
    case 'on_the_way':
      return RideStatus.onTheWay;
    case 'dispatched':
      return RideStatus.dispatched;
    case 'completed':
      return RideStatus.completed;
    case 'cancelled':
      return RideStatus.cancelled;
    default:
      return RideStatus.pending;
  }
}

extension RideStatusPresentation on RideStatus {
  String get label {
    switch (this) {
      case RideStatus.pending:
        return 'Pending';
      case RideStatus.confirmed:
        return 'Confirmed';
      case RideStatus.onTheWay:
        return 'On the way';
      case RideStatus.dispatched:
        return 'Dispatched';
      case RideStatus.completed:
        return 'Completed';
      case RideStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get color {
    switch (this) {
      case RideStatus.pending:
        return const Color(0xFFF9A825);
      case RideStatus.confirmed:
        return const Color(0xFF1E88E5);
      case RideStatus.onTheWay:
        return const Color(0xFF43A047);
      case RideStatus.dispatched:
        return const Color(0xFF7B1FA2);
      case RideStatus.completed:
        return const Color(0xFF00897B);
      case RideStatus.cancelled:
        return const Color(0xFFE53935);
    }
  }

  String get apiString {
    switch (this) {
      case RideStatus.pending:
        return 'pending';
      case RideStatus.confirmed:
        return 'confirmed';
      case RideStatus.onTheWay:
        return 'on_the_way';
      case RideStatus.dispatched:
        return 'dispatched';
      case RideStatus.completed:
        return 'completed';
      case RideStatus.cancelled:
        return 'cancelled';
    }
  }
}

class RideBooking {
  final String id;
  final String pickupAddress;
  final String destinationAddress;
  final LatLng pickupLatLng;
  final LatLng destinationLatLng;
  final DateTime scheduledAt;
  final DateTime bookedAt;
  final RideStatus status;
  final bool isReturnTrip;
  final bool needsWheelchair;

  const RideBooking({
    required this.id,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.pickupLatLng,
    required this.destinationLatLng,
    required this.scheduledAt,
    required this.bookedAt,
    required this.status,
    required this.isReturnTrip,
    required this.needsWheelchair,
  });
}

class BookingStore {
  static int _nextId = 5000 + (DateTime.now().millisecondsSinceEpoch % 10000);
  static String? _currentUserEmail;
  static String? _currentUserName;
  static String? _currentUserPhone;
  static Timer? _pollTimer;

  static final ValueNotifier<List<RideBooking>> bookings =
      ValueNotifier<List<RideBooking>>([]);

  /// Initialise for the logged-in user and start periodic sync.
  static Future<void> init({
    required String email,
    required String fullName,
    required String phone,
  }) async {
    if (_currentUserEmail == email && _pollTimer != null) return;
    _currentUserEmail = email;
    _currentUserName = fullName;
    _currentUserPhone = phone;
    await refreshFromApi();
    _startPolling();
  }

  /// Stop polling and clear data (call on logout).
  static void reset() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _currentUserEmail = null;
    _currentUserName = null;
    _currentUserPhone = null;
    bookings.value = [];
  }

  /// Fetch the user's bookings from the remote API.
  static Future<void> refreshFromApi() async {
    if (_currentUserEmail == null) return;
    try {
      final remote = await ApiService.getUserBookings(_currentUserEmail!);
      final rides = remote.map(_parseRemoteBooking).toList();
      bookings.value = rides;
      for (final ride in rides) {
        final match = RegExp(r'BK-(\d+)').firstMatch(ride.id);
        if (match != null) {
          final num = int.tryParse(match.group(1)!) ?? 0;
          if (num >= _nextId) _nextId = num + 1;
        }
      }
    } catch (e) {
      debugPrint('BookingStore: refreshFromApi error: $e');
    }
  }

  /// Create a booking locally and sync to the remote API.
  static void addBooking({
    required String pickupAddress,
    required String destinationAddress,
    required LatLng pickupLatLng,
    required LatLng destinationLatLng,
    required DateTime scheduledAt,
    bool isReturnTrip = false,
    bool needsWheelchair = false,
  }) {
    final bookingId = 'BK-$_nextId';
    _nextId += 1;

    final ride = RideBooking(
      id: bookingId,
      pickupAddress: pickupAddress,
      destinationAddress: destinationAddress,
      pickupLatLng: pickupLatLng,
      destinationLatLng: destinationLatLng,
      scheduledAt: scheduledAt,
      bookedAt: DateTime.now(),
      status: RideStatus.pending,
      isReturnTrip: isReturnTrip,
      needsWheelchair: needsWheelchair,
    );

    bookings.value = [ride, ...bookings.value];
    _syncNewBooking(ride);
  }

  // ─── Private helpers ───

  static Future<void> _syncNewBooking(RideBooking ride) async {
    if (_currentUserEmail == null) return;
    try {
      await ApiService.createBooking(
        bookingId: ride.id,
        userEmail: _currentUserEmail!,
        userName: _currentUserName ?? '',
        userPhone: _currentUserPhone ?? '',
        pickupAddress: ride.pickupAddress,
        destinationAddress: ride.destinationAddress,
        pickupLat: ride.pickupLatLng.latitude,
        pickupLng: ride.pickupLatLng.longitude,
        destinationLat: ride.destinationLatLng.latitude,
        destinationLng: ride.destinationLatLng.longitude,
        scheduledAt: ride.scheduledAt.toIso8601String(),
        bookedAt: ride.bookedAt.toIso8601String(),
        status: ride.status.apiString,
        isReturnTrip: ride.isReturnTrip,
        needsWheelchair: ride.needsWheelchair,
      );
    } catch (e) {
      debugPrint('BookingStore: _syncNewBooking error: $e');
    }
  }

  static void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshFromApi(),
    );
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    final raw = value?.toString().toLowerCase() ?? '';
    return raw == '1' || raw == 'true' || raw == 'yes';
  }

  static RideBooking _parseRemoteBooking(Map<String, dynamic> json) {
    return RideBooking(
      id: json['booking_id']?.toString() ?? '',
      pickupAddress: json['pickup_address']?.toString() ?? '',
      destinationAddress: json['destination_address']?.toString() ?? '',
      pickupLatLng: LatLng(
        double.tryParse('${json['pickup_lat']}') ?? 0,
        double.tryParse('${json['pickup_lng']}') ?? 0,
      ),
      destinationLatLng: LatLng(
        double.tryParse('${json['destination_lat']}') ?? 0,
        double.tryParse('${json['destination_lng']}') ?? 0,
      ),
      scheduledAt:
          DateTime.tryParse('${json['scheduled_at']}') ?? DateTime.now(),
      bookedAt: DateTime.tryParse('${json['booked_at']}') ?? DateTime.now(),
      status: rideStatusFromApi(json['status']?.toString() ?? 'pending'),
      isReturnTrip: _parseBool(json['return_trip']),
      needsWheelchair: _parseBool(json['wheelchair']),
    );
  }
}
