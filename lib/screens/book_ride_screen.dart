import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class BookingPageResult {
  final String pickupAddress;
  final String destinationAddress;
  final LatLng pickupLatLng;
  final LatLng destinationLatLng;
  final DateTime date;
  final TimeOfDay time;
  final bool isReturnTrip;
  final bool needsWheelchair;

  const BookingPageResult({
    required this.pickupAddress,
    required this.destinationAddress,
    required this.pickupLatLng,
    required this.destinationLatLng,
    required this.date,
    required this.time,
    required this.isReturnTrip,
    required this.needsWheelchair,
  });
}

enum _MapSelectionTarget { pickup, destination }

class BookRideScreen extends StatefulWidget {
  final LatLng? initialCenter;

  const BookRideScreen({super.key, this.initialCenter});

  @override
  State<BookRideScreen> createState() => _BookRideScreenState();
}

class _BookRideScreenState extends State<BookRideScreen> {
  static const LatLng _fallbackCenter = LatLng(10.6840, 122.9563);

  late LatLng _mapCenter;
  bool _didAutoCenterOnLoad = false;
  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionStream;

  LatLng? _deviceLatLng;
  String _locationStatus = 'Locating your device...';

  _MapSelectionTarget _selectionTarget = _MapSelectionTarget.destination;

  String _pickupAddress = 'Use current location or tap map for pickup';
  LatLng? _pickupLatLng;

  String _destinationAddress = 'Tap map to select destination';
  LatLng? _destinationLatLng;

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  bool _isReturnTrip = false;
  bool _needsWheelchair = false;

  @override
  void initState() {
    super.initState();
    _mapCenter = widget.initialCenter ?? _fallbackCenter;
    _startLiveLocation();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        setState(() {
          _locationStatus = 'Turn on location services to continue.';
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
        _locationStatus = 'Live location active';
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
    if (_didAutoCenterOnLoad ||
        _deviceLatLng == null ||
        _mapController == null) {
      return;
    }

    await _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _deviceLatLng!, zoom: 16.5),
      ),
    );

    _didAutoCenterOnLoad = true;
  }

  Future<String> _addressFromLatLng(LatLng point) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        point.latitude,
        point.longitude,
      );

      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final address = [
          p.street,
          p.subLocality,
          p.locality,
          p.postalCode,
        ].where((value) => value != null && value.isNotEmpty).join(', ');

        if (address.isNotEmpty) {
          return address;
        }
      }
    } catch (_) {
      // Fallback to coordinates when reverse geocoding is unavailable.
    }

    return '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
  }

  Future<void> _setPickupFromPoint(LatLng point) async {
    setState(() {
      _pickupLatLng = point;
      _pickupAddress = 'Reading pickup address...';
    });

    final address = await _addressFromLatLng(point);
    if (!mounted) {
      return;
    }

    setState(() {
      _pickupAddress = address;
    });
  }

  Future<void> _setDestinationFromPoint(LatLng point) async {
    setState(() {
      _destinationLatLng = point;
      _destinationAddress = 'Reading destination address...';
    });

    final address = await _addressFromLatLng(point);
    if (!mounted) {
      return;
    }

    setState(() {
      _destinationAddress = address;
    });
  }

  Future<void> _onMapTapped(LatLng point) async {
    if (_selectionTarget == _MapSelectionTarget.pickup) {
      await _setPickupFromPoint(point);
    } else {
      await _setDestinationFromPoint(point);
    }
  }

  Future<void> _useCurrentLocationForPickup() async {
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

    await _setPickupFromPoint(_deviceLatLng!);
    if (!mounted) {
      return;
    }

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

    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _deviceLatLng!, zoom: 16.5),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (!mounted || picked == null) {
      return;
    }

    setState(() {
      _selectedDate = picked;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (!mounted || picked == null) {
      return;
    }

    setState(() {
      _selectedTime = picked;
    });
  }

  Future<void> _confirmBooking() async {
    if (_pickupLatLng == null && _deviceLatLng != null) {
      await _setPickupFromPoint(_deviceLatLng!);
    }

    if (!mounted) {
      return;
    }

    if (_pickupLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set pickup location.')),
      );
      return;
    }

    if (_destinationLatLng == null ||
        _selectedDate == null ||
        _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all booking fields.')),
      );
      return;
    }

    Navigator.pop(
      context,
      BookingPageResult(
        pickupAddress: _pickupAddress,
        destinationAddress: _destinationAddress,
        pickupLatLng: _pickupLatLng!,
        destinationLatLng: _destinationLatLng!,
        date: _selectedDate!,
        time: _selectedTime!,
        isReturnTrip: _isReturnTrip,
        needsWheelchair: _needsWheelchair,
      ),
    );
  }

  String get _dateText {
    if (_selectedDate == null) {
      return 'Select date';
    }
    final date = _selectedDate!;
    return '${date.month}/${date.day}/${date.year}';
  }

  String get _timeText {
    if (_selectedTime == null) {
      return 'Select time';
    }
    return _selectedTime!.format(context);
  }

  Set<Marker> get _mapMarkers {
    final markers = <Marker>{};

    if (_pickupLatLng != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('pickup'),
          position: _pickupLatLng!,
          infoWindow: InfoWindow(title: 'Pickup', snippet: _pickupAddress),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
        ),
      );
    }

    if (_destinationLatLng != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: _destinationLatLng!,
          infoWindow: InfoWindow(
            title: 'Destination',
            snippet: _destinationAddress,
          ),
        ),
      );
    }

    return markers;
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

  Widget _selectionButton({
    required _MapSelectionTarget target,
    required String label,
  }) {
    final selected = _selectionTarget == target;

    return InkWell(
      onTap: () {
        setState(() {
          _selectionTarget = target;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5B8DEF) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF5B8DEF) : const Color(0xFFD8E1EF),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF2F3C56),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _addressTile({
    required String label,
    required String value,
    required IconData icon,
    VoidCallback? trailingAction,
    String? trailingLabel,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6FA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.black54),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54,
                ),
              ),
              const Spacer(),
              if (trailingAction != null && trailingLabel != null)
                GestureDetector(
                  onTap: trailingAction,
                  child: Text(
                    trailingLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF5B8DEF),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 13, color: Colors.black87),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _actionField({
    required String text,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 50,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F6FA),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Colors.black54),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 14),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _bookingOptionToggle({
    required bool selected,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDCE9FF) : const Color(0xFFF4F6FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF5B8DEF) : const Color(0xFFD8E1EF),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? const Color(0xFF2F57A8) : Colors.black54,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? const Color(0xFF2F57A8)
                      : const Color(0xFF2F3C56),
                ),
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: selected ? const Color(0xFF2F57A8) : Colors.black45,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Book Ride'),
        backgroundColor: const Color(0xFF5B8DEF),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: _deviceLatLng ?? _mapCenter,
                      zoom: 15,
                    ),
                    onMapCreated: (controller) {
                      _mapController = controller;
                      _tryAutoCenterOnLoad();
                    },
                    onTap: _onMapTapped,
                    myLocationEnabled: false,
                    myLocationButtonEnabled: false,
                    mapToolbarEnabled: false,
                    zoomControlsEnabled: false,
                    markers: _mapMarkers,
                    circles: _locationCircles,
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(235),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.gps_fixed,
                          size: 16,
                          color: Color(0xFF5B8DEF),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _locationStatus,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _goToMyLocation,
                          child: const Icon(
                            Icons.my_location,
                            size: 18,
                            color: Color(0xFF5B8DEF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(235),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _selectionTarget == _MapSelectionTarget.pickup
                          ? 'Tap map to set pickup'
                          : 'Tap map to set destination',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _selectionTarget == _MapSelectionTarget.pickup
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFFC62828),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _selectionButton(
                          target: _MapSelectionTarget.pickup,
                          label: 'Select Pickup',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _selectionButton(
                          target: _MapSelectionTarget.destination,
                          label: 'Select Destination',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _addressTile(
                    label: 'Pickup Location',
                    value: _pickupAddress,
                    icon: Icons.my_location_outlined,
                    trailingAction: _useCurrentLocationForPickup,
                    trailingLabel: 'Use Current',
                  ),
                  _addressTile(
                    label: 'Destination',
                    value: _destinationAddress,
                    icon: Icons.flag_outlined,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _actionField(
                          text: _dateText,
                          icon: Icons.calendar_today_outlined,
                          onTap: _pickDate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _actionField(
                          text: _timeText,
                          icon: Icons.access_time_outlined,
                          onTap: _pickTime,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _bookingOptionToggle(
                          selected: _isReturnTrip,
                          label: 'Return Trip',
                          icon: Icons.swap_horiz,
                          onTap: () {
                            setState(() {
                              _isReturnTrip = !_isReturnTrip;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _bookingOptionToggle(
                          selected: _needsWheelchair,
                          label: 'Wheelchair',
                          icon: Icons.accessible,
                          onTap: () {
                            setState(() {
                              _needsWheelchair = !_needsWheelchair;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _confirmBooking,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF43A047),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Confirm Booking',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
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
