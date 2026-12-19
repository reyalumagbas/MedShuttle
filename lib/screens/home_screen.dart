import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../data/booking_store.dart';
import '../services/auth_service.dart';
import 'book_ride_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const LatLng _defaultCenter = LatLng(10.6840, 122.9563);

  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionStream;
  Timer? _statusTicker;
  LatLng? _deviceLatLng;
  String _locationStatus = 'Locating your device...';

  String _statusTitle = 'No active booking';
  String _statusSubtitle = 'Tap booking to schedule your ride.';
  LatLng _mapCenter = _defaultCenter;
  bool _didAutoCenterOnLoad = false;

  @override
  void initState() {
    super.initState();
    _startLiveLocation();
    BookingStore.bookings.addListener(_onBookingsChanged);
    AuthService.instance.currentUser.addListener(_onUserChanged);
    _statusTicker = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshTripStatus(),
    );
    _refreshTripStatus();
  }

  @override
  void dispose() {
    BookingStore.bookings.removeListener(_onBookingsChanged);
    AuthService.instance.currentUser.removeListener(_onUserChanged);
    _positionStream?.cancel();
    _statusTicker?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  void _onBookingsChanged() => _refreshTripStatus();

  void _onUserChanged() {
    if (mounted) setState(() {});
  }

  void _refreshTripStatus() {
    final active = _getLatestActiveBooking();
    if (!mounted) return;
    if (active != null) {
      final scheduleText =
          '${_formatDate(active.scheduledAt)} at ${_formatTime(active.scheduledAt)}';
      final liveCountdown = _showsArrivalCountdown(active.status)
          ? ' • ${_countdownLabel(active.scheduledAt)}'
          : '';

      setState(() {
        _statusTitle = active.status.label;
        _statusSubtitle = '${active.id} • $scheduleText$liveCountdown';
      });
    } else {
      setState(() {
        _statusTitle = 'No active booking';
        _statusSubtitle = 'Tap booking to schedule your ride.';
      });
    }
  }

  bool _showsArrivalCountdown(RideStatus status) {
    return status == RideStatus.confirmed ||
        status == RideStatus.dispatched ||
        status == RideStatus.onTheWay;
  }

  String _countdownLabel(DateTime scheduledAt) {
    final diff = scheduledAt.difference(DateTime.now());
    if (diff.inSeconds <= 0) {
      return 'Arriving now';
    }

    final totalMinutes = (diff.inSeconds / 60).ceil();

    if (totalMinutes < 60) {
      if (totalMinutes == 1) {
        return 'Arriving in 1 min';
      }
      return 'Arriving in $totalMinutes mins';
    }

    final days = totalMinutes ~/ (24 * 60);
    final hours = (totalMinutes % (24 * 60)) ~/ 60;
    final mins = totalMinutes % 60;

    final parts = <String>[];
    if (days > 0) {
      parts.add('$days day${days == 1 ? '' : 's'}');
    }
    if (hours > 0) {
      parts.add('$hours hr${hours == 1 ? '' : 's'}');
    }
    if (mins > 0) {
      parts.add('$mins min${mins == 1 ? '' : 's'}');
    }

    if (parts.isEmpty) {
      return 'Arriving soon';
    }

    return 'Arriving in ${parts.join(' ')}';
  }

  RideBooking? _getLatestActiveBooking() {
    for (final booking in BookingStore.bookings.value) {
      if (booking.status != RideStatus.completed &&
          booking.status != RideStatus.cancelled) {
        return booking;
      }
    }
    return null;
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  Widget _userAvatar() {
    final user = AuthService.instance.currentUser.value;
    if (user != null &&
        user.profilePhotoBase64 != null &&
        user.profilePhotoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(user.profilePhotoBase64!);
        return CircleAvatar(radius: 18, backgroundImage: MemoryImage(bytes));
      } catch (_) {}
    }
    return const CircleAvatar(
      radius: 18,
      backgroundColor: Color(0xFFE8EEF9),
      child: Icon(Icons.person, size: 20, color: Color(0xFF5B8DEF)),
    );
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        setState(() {
          _locationStatus = 'Turn on location services for live pickup.';
        });
      }
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      if (mounted) {
        setState(() {
          _locationStatus = 'Location permission denied.';
        });
      }
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() {
          _locationStatus = 'Location permission permanently denied.';
        });
      }
      return false;
    }

    return true;
  }

  Future<void> _startLiveLocation() async {
    final permissionGranted = await _ensureLocationPermission();
    if (!permissionGranted || !mounted) {
      return;
    }

    try {
      final initialPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!mounted) {
        return;
      }
      _setDeviceLocation(initialPosition);
      setState(() {
        _locationStatus = 'Live location ready for booking.';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _locationStatus = 'Could not read current location.';
      });
    }

    _positionStream?.cancel();
    _positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 10,
          ),
        ).listen(
          (position) {
            if (!mounted) {
              return;
            }
            _setDeviceLocation(position);
          },
          onError: (Object _) {
            if (!mounted) {
              return;
            }
            setState(() {
              _locationStatus = 'Live location tracking paused.';
            });
          },
        );
  }

  void _setDeviceLocation(Position position) {
    final currentPoint = LatLng(position.latitude, position.longitude);

    setState(() {
      _deviceLatLng = currentPoint;
      if (!_didAutoCenterOnLoad) {
        _mapCenter = currentPoint;
      }
    });

    _tryAutoCenterOnLoad();
  }

  Future<void> _tryAutoCenterOnLoad() async {
    if (_didAutoCenterOnLoad || _deviceLatLng == null) {
      return;
    }

    _didAutoCenterOnLoad = true;

    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _deviceLatLng!, zoom: 16.5),
      ),
    );
  }

  Future<void> _goToMyLocation() async {
    if (_deviceLatLng == null) {
      await _startLiveLocation();
      if (!mounted) {
        return;
      }
    }

    if (_deviceLatLng == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to locate your current position.'),
        ),
      );
      return;
    }

    final location = _deviceLatLng!;
    setState(() {
      _mapCenter = location;
    });

    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: location, zoom: 16.5),
      ),
    );
  }

  Future<void> _openBookingPage() async {
    final booking = await Navigator.push<BookingPageResult>(
      context,
      MaterialPageRoute(
        builder: (context) => BookRideScreen(initialCenter: _deviceLatLng),
      ),
    );

    if (!mounted || booking == null) {
      return;
    }

    final scheduledAt = DateTime(
      booking.date.year,
      booking.date.month,
      booking.date.day,
      booking.time.hour,
      booking.time.minute,
    );

    BookingStore.addBooking(
      pickupAddress: booking.pickupAddress,
      destinationAddress: booking.destinationAddress,
      pickupLatLng: booking.pickupLatLng,
      destinationLatLng: booking.destinationLatLng,
      scheduledAt: scheduledAt,
      isReturnTrip: booking.isReturnTrip,
      needsWheelchair: booking.needsWheelchair,
    );

    setState(() {
      _mapCenter = booking.pickupLatLng;
    });

    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: booking.pickupLatLng, zoom: 15.5),
      ),
    );
  }

  Set<Circle> get _locationCircles {
    if (_deviceLatLng == null) {
      return {};
    }

    return {
      Circle(
        circleId: const CircleId('device-location-circle'),
        center: _deviceLatLng!,
        radius: 80,
        fillColor: const Color(0x335B8DEF),
        strokeColor: const Color(0xFF5B8DEF),
        strokeWidth: 2,
      ),
      Circle(
        circleId: const CircleId('device-location-center-ring'),
        center: _deviceLatLng!,
        radius: 16,
        fillColor: const Color(0x995B8DEF),
        strokeColor: Colors.white,
        strokeWidth: 2,
      ),
      Circle(
        circleId: const CircleId('device-location-center-dot'),
        center: _deviceLatLng!,
        radius: 6,
        fillColor: const Color(0xFF5B8DEF),
        strokeColor: const Color(0xFF0D47A1),
        strokeWidth: 1,
      ),
    };
  }

  String get _locationPreview {
    if (_deviceLatLng == null) {
      return _locationStatus;
    }

    final lat = _deviceLatLng!.latitude.toStringAsFixed(5);
    final lng = _deviceLatLng!.longitude.toStringAsFixed(5);
    return 'Current location: $lat, $lng';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _mapCenter,
                zoom: 14,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
                _tryAutoCenterOnLoad();
              },
              mapToolbarEnabled: false,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              markers: const <Marker>{},
              circles: _locationCircles,
            ),
          ),

          Positioned(
            right: 16,
            bottom: 190,
            child: SafeArea(
              child: FloatingActionButton.extended(
                heroTag: 'home-go-to-location',
                onPressed: _goToMyLocation,
                backgroundColor: Colors.white.withAlpha(232),
                foregroundColor: const Color(0xFF5B8DEF),
                icon: const Icon(Icons.my_location),
                label: const Text('My Location'),
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(240),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(22),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEFF4FF),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.airport_shuttle,
                                size: 20,
                                color: Color(0xFF5B8DEF),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Trip Status',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const ProfileScreen(),
                                ),
                              ),
                              child: _userAvatar(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _statusTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1F2A44),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _statusSubtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(240),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(22),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Home Map',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.gps_fixed,
                              size: 15,
                              color: Color(0xFF5B8DEF),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _locationPreview,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: _startLiveLocation,
                              child: const Icon(
                                Icons.refresh,
                                size: 18,
                                color: Color(0xFF5B8DEF),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _openBookingPage,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF5B8DEF),
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.bookmark_add_outlined),
                            label: const Text(
                              'Bookmark Location & Book Ride',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
