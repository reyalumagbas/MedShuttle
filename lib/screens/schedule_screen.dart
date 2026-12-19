import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/booking_store.dart';

enum _RideFilter { upcoming, history }

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  _RideFilter _selectedFilter = _RideFilter.upcoming;
  Timer? _countdownTicker;

  @override
  void initState() {
    super.initState();
    _countdownTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    super.dispose();
  }

  bool _isUpcoming(RideBooking ride) {
    if (ride.status == RideStatus.cancelled ||
        ride.status == RideStatus.completed) {
      return false;
    }

    final now = DateTime.now();
    return ride.scheduledAt.isAfter(now.subtract(const Duration(hours: 6)));
  }

  List<RideBooking> _ridesForSelectedFilter(List<RideBooking> rides) {
    if (_selectedFilter == _RideFilter.upcoming) {
      final upcomingRides = rides.where(_isUpcoming).toList()
        ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      return upcomingRides;
    }

    final historyRides = rides.where((ride) => !_isUpcoming(ride)).toList()
      ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
    return historyRides;
  }

  Color _statusBackground(RideStatus status) {
    return status.color.withAlpha(32);
  }

  Widget _statusPill(RideStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _statusBackground(status),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: status.color,
        ),
      ),
    );
  }

  bool _showsArrivalCountdown(RideStatus status) {
    return status == RideStatus.confirmed ||
        status == RideStatus.dispatched ||
        status == RideStatus.onTheWay;
  }

  String _arrivalTimeLabel(DateTime scheduledAt) {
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

  Widget _optionChip({required IconData icon, required String text}) {
    return Container(
      margin: const EdgeInsets.only(right: 8, bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EFFD),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF315DB3)),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF315DB3),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _routePoint({
    required IconData icon,
    required Color iconColor,
    required String address,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 19, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            address,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF32323B),
              height: 1.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _routeConnector() {
    return const Padding(
      padding: EdgeInsets.only(left: 30, top: 3, bottom: 3),
      child: Text(
        'to',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: Color(0xFF54545E),
        ),
      ),
    );
  }

  void _showRideDetails(RideBooking ride) {
    final scheduledLabel = DateFormat(
      'EEE, MMM d, yyyy • h:mm a',
    ).format(ride.scheduledAt);
    final bookedLabel = DateFormat(
      'MMM d, yyyy • h:mm a',
    ).format(ride.bookedAt);

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Booking ${ride.id}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    _statusPill(ride.status),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Pickup',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 4),
                Text(ride.pickupAddress, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 12),
                Text(
                  'Destination',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 4),
                Text(
                  ride.destinationAddress,
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 12),
                Text(
                  'Scheduled: $scheduledLabel',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
                const SizedBox(height: 4),
                Text(
                  'Booked: $bookedLabel',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                if (ride.isReturnTrip || ride.needsWheelchair)
                  const SizedBox(height: 12),
                if (ride.isReturnTrip || ride.needsWheelchair)
                  Wrap(
                    children: [
                      if (ride.isReturnTrip)
                        _optionChip(
                          icon: Icons.swap_horiz,
                          text: 'Return Trip',
                        ),
                      if (ride.needsWheelchair)
                        _optionChip(icon: Icons.accessible, text: 'Wheelchair'),
                    ],
                  ),
                if (_showsArrivalCountdown(ride.status))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _arrivalTimeLabel(ride.scheduledAt),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF315DB3),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5B8DEF),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _upcomingRideCard(RideBooking ride) {
    final scheduleText = DateFormat(
      'EEEE, MMM d yyyy | h:mm a',
    ).format(ride.scheduledAt);
    final showCountdown = _showsArrivalCountdown(ride.status);

    return InkWell(
      onTap: () => _showRideDetails(ride),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F1F4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF8AA8E5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4437),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Upcoming Rides',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  ride.id,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF69738B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              scheduleText,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3D3D45),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(190),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD7E2F5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _routePoint(
                    icon: Icons.near_me,
                    iconColor: const Color(0xFF2E7D32),
                    address: ride.pickupAddress,
                  ),
                  _routeConnector(),
                  _routePoint(
                    icon: Icons.local_taxi,
                    iconColor: const Color(0xFF2B2B31),
                    address: ride.destinationAddress,
                  ),
                ],
              ),
            ),
            if (ride.isReturnTrip || ride.needsWheelchair)
              const SizedBox(height: 12),
            if (ride.isReturnTrip || ride.needsWheelchair)
              Wrap(
                children: [
                  if (ride.isReturnTrip)
                    _optionChip(icon: Icons.swap_horiz, text: 'Return Trip'),
                  if (ride.needsWheelchair)
                    _optionChip(icon: Icons.accessible, text: 'Wheelchair'),
                ],
              ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: showCountdown
                    ? const Color(0xFF5B8DEF)
                    : ride.status.color,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                showCountdown
                    ? '${ride.status.label} • ${_arrivalTimeLabel(ride.scheduledAt)}'
                    : 'Status: ${ride.status.label}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyRideCard(RideBooking ride) {
    final scheduleText = DateFormat(
      'EEE, MMM d • h:mm a',
    ).format(ride.scheduledAt);

    return InkWell(
      onTap: () => _showRideDetails(ride),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE8EDF6)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  ride.id,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                _statusPill(ride.status),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.trip_origin,
                  size: 16,
                  color: Color(0xFF43A047),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ride.pickupAddress,
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on,
                  size: 16,
                  color: Color(0xFFE53935),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ride.destinationAddress,
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today,
                  size: 14,
                  color: Colors.black54,
                ),
                const SizedBox(width: 6),
                Text(
                  scheduleText,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const Spacer(),
                const Text(
                  'View details',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5B8DEF),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _rideCard(RideBooking ride) {
    if (_selectedFilter == _RideFilter.upcoming) {
      return _upcomingRideCard(ride);
    }
    return _historyRideCard(ride);
  }

  Widget _filterButton({required _RideFilter filter, required String label}) {
    final selected = _selectedFilter == filter;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedFilter = filter;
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: const BoxDecoration(color: Color(0xFFF4F6FA)),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MedShuttle',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF5B8DEF),
                      ),
                    ),
                    SizedBox(height: 6),
                    Text('Your Rides', style: TextStyle(fontSize: 16)),
                  ],
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _filterButton(
                    filter: _RideFilter.upcoming,
                    label: 'Upcoming Rides',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _filterButton(
                    filter: _RideFilter.history,
                    label: 'History',
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _selectedFilter == _RideFilter.upcoming
                    ? 'Upcoming rides you booked'
                    : 'Past rides and booking history',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2F3C56),
                ),
              ),
            ),
          ),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: ValueListenableBuilder<List<RideBooking>>(
                valueListenable: BookingStore.bookings,
                builder: (context, rides, _) {
                  final filteredRides = _ridesForSelectedFilter(rides);
                  if (filteredRides.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE8EDF6)),
                      ),
                      child: Text(
                        _selectedFilter == _RideFilter.upcoming
                            ? 'No upcoming rides yet. Book from Home to see them here.'
                            : 'No history yet. Completed or cancelled rides will appear here.',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black54,
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: filteredRides.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      return _rideCard(filteredRides[index]);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
