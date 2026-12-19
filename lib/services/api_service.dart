import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl =
      'https://orange-gazelle-903423.hostingersite.com/api';
  static const String _apiKey = 'mds_a8f3e9b2c1d4_2026';

  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'X-API-Key': _apiKey,
  };

  static Future<Map<String, dynamic>?> _post(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/$endpoint'),
        headers: _headers,
        body: jsonEncode(body),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      debugPrint('ApiService: $endpoint returned ${response.statusCode}');
    } catch (e) {
      debugPrint('ApiService: $endpoint error: $e');
    }
    return null;
  }

  // ─── Bookings ───

  static Future<bool> createBooking({
    required String bookingId,
    required String userEmail,
    required String userName,
    required String userPhone,
    required String pickupAddress,
    required String destinationAddress,
    required double pickupLat,
    required double pickupLng,
    required double destinationLat,
    required double destinationLng,
    required String scheduledAt,
    required String bookedAt,
    required String status,
    bool isReturnTrip = false,
    bool needsWheelchair = false,
  }) async {
    final result = await _post('bookings.php', {
      'action': 'create',
      'booking_id': bookingId,
      'user_email': userEmail,
      'user_name': userName,
      'user_phone': userPhone,
      'pickup_address': pickupAddress,
      'destination_address': destinationAddress,
      'pickup_lat': pickupLat,
      'pickup_lng': pickupLng,
      'destination_lat': destinationLat,
      'destination_lng': destinationLng,
      'scheduled_at': scheduledAt,
      'booked_at': bookedAt,
      'status': status,
      'return_trip': isReturnTrip,
      'wheelchair': needsWheelchair,
    });
    return result?['success'] == true;
  }

  static Future<List<Map<String, dynamic>>> getUserBookings(
    String email,
  ) async {
    final result = await _post('bookings.php', {
      'action': 'user',
      'email': email,
    });
    if (result?['success'] == true && result!['bookings'] is List) {
      return List<Map<String, dynamic>>.from(result['bookings']);
    }
    return [];
  }

  // ─── Users ───

  static Future<bool> syncUser({
    required String email,
    required String fullName,
    required String phone,
    String medicalCondition = '',
    String dialysisSchedule = '',
    String hospitalName = '',
    String emergencyContactName = '',
    String emergencyContactPhone = '',
  }) async {
    final result = await _post('users.php', {
      'action': 'sync',
      'email': email,
      'full_name': fullName,
      'phone': phone,
      'medical_condition': medicalCondition,
      'dialysis_schedule': dialysisSchedule,
      'hospital_name': hospitalName,
      'emergency_contact_name': emergencyContactName,
      'emergency_contact_phone': emergencyContactPhone,
    });
    return result?['success'] == true;
  }
}
