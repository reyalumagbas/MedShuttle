import 'package:flutter/material.dart';

import 'data/booking_store.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/schedule_screen.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';

void main() {
  runApp(const MedShuttleApp());
}

class MedShuttleApp extends StatefulWidget {
  const MedShuttleApp({super.key});

  @override
  State<MedShuttleApp> createState() => _MedShuttleAppState();
}

class _MedShuttleAppState extends State<MedShuttleApp> {
  final AuthService _authService = AuthService.instance;
  int currentIndex = 1;
  bool _didOpenRidesAfterLogin = false;

  final List<Widget> screens = [
    const HomeScreen(),
    const ScheduleScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _authService.currentUser.addListener(_handleAuthChange);
  }

  @override
  void dispose() {
    _authService.currentUser.removeListener(_handleAuthChange);
    super.dispose();
  }

  void _handleAuthChange() {
    final user = _authService.currentUser.value;
    if (user == null) {
      BookingStore.reset();
      _didOpenRidesAfterLogin = false;
      if (currentIndex != 1) {
        setState(() {
          currentIndex = 1;
        });
      }
    } else {
      if (!_didOpenRidesAfterLogin && currentIndex != 1) {
        setState(() {
          currentIndex = 1;
        });
      }
      _didOpenRidesAfterLogin = true;

      BookingStore.init(
        email: user.email,
        fullName: user.fullName,
        phone: user.phone,
      );
      // Sync user profile to remote DB
      ApiService.syncUser(
        email: user.email,
        fullName: user.fullName,
        phone: user.phone,
        medicalCondition: user.medicalCondition,
        dialysisSchedule: user.dialysisSchedule,
        hospitalName: user.hospitalName,
        emergencyContactName: user.emergencyContactName,
        emergencyContactPhone: user.emergencyContactPhone,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MedShuttle',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Roboto',
      ),
      home: ValueListenableBuilder<bool>(
        valueListenable: _authService.isReady,
        builder: (context, isReady, child) {
          if (!isReady) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          return ValueListenableBuilder<AuthUser?>(
            valueListenable: _authService.currentUser,
            builder: (context, user, child) {
              if (user == null) {
                return const AuthScreen();
              }

              return Scaffold(
                body: screens[currentIndex],
                bottomNavigationBar: BottomNavigationBar(
                  currentIndex: currentIndex,
                  onTap: (index) => setState(() => currentIndex = index),
                  selectedItemColor: const Color(0xFF5B8DEF),
                  unselectedItemColor: Colors.grey,
                  showSelectedLabels: true,
                  showUnselectedLabels: true,
                  type: BottomNavigationBarType.fixed,
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.home),
                      label: 'Home',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.directions_bus),
                      label: 'Rides',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.person),
                      label: 'Profile',
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
