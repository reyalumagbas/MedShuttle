import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthUser {
  final String fullName;
  final String phone;
  final String email;
  final String medicalCondition;
  final String dialysisSchedule;
  final String hospitalName;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String? profilePhotoBase64;

  const AuthUser({
    required this.fullName,
    required this.phone,
    required this.email,
    this.medicalCondition = '',
    this.dialysisSchedule = '',
    this.hospitalName = '',
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.profilePhotoBase64,
  });

  AuthUser copyWith({
    String? fullName,
    String? phone,
    String? email,
    String? medicalCondition,
    String? dialysisSchedule,
    String? hospitalName,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? profilePhotoBase64,
    bool clearProfilePhoto = false,
  }) {
    return AuthUser(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      medicalCondition: medicalCondition ?? this.medicalCondition,
      dialysisSchedule: dialysisSchedule ?? this.dialysisSchedule,
      hospitalName: hospitalName ?? this.hospitalName,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactPhone:
          emergencyContactPhone ?? this.emergencyContactPhone,
      profilePhotoBase64: clearProfilePhoto
          ? null
          : (profilePhotoBase64 ?? this.profilePhotoBase64),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'phone': phone,
      'email': email,
      'medicalCondition': medicalCondition,
      'dialysisSchedule': dialysisSchedule,
      'hospitalName': hospitalName,
      'emergencyContactName': emergencyContactName,
      'emergencyContactPhone': emergencyContactPhone,
      'profilePhotoBase64': profilePhotoBase64,
    };
  }

  static AuthUser? fromJson(Map<String, dynamic> json) {
    final fullName = json['fullName'];
    final phone = json['phone'];
    final email = json['email'];
    final medicalCondition = json['medicalCondition'];
    final dialysisSchedule = json['dialysisSchedule'];
    final hospitalName = json['hospitalName'];
    final emergencyContactName = json['emergencyContactName'];
    final emergencyContactPhone = json['emergencyContactPhone'];
    final profilePhotoBase64 = json['profilePhotoBase64'];

    if (fullName is! String || phone is! String || email is! String) {
      return null;
    }

    return AuthUser(
      fullName: fullName,
      phone: phone,
      email: email,
      medicalCondition: medicalCondition is String ? medicalCondition : '',
      dialysisSchedule: dialysisSchedule is String ? dialysisSchedule : '',
      hospitalName: hospitalName is String ? hospitalName : '',
      emergencyContactName: emergencyContactName is String
          ? emergencyContactName
          : '',
      emergencyContactPhone: emergencyContactPhone is String
          ? emergencyContactPhone
          : '',
      profilePhotoBase64:
          profilePhotoBase64 is String && profilePhotoBase64.isNotEmpty
          ? profilePhotoBase64
          : null,
    );
  }
}

class AuthResult {
  final bool success;
  final String message;

  const AuthResult({required this.success, required this.message});
}

class _StoredAccount {
  final AuthUser user;
  final String passwordHash;
  final String salt;

  const _StoredAccount({
    required this.user,
    required this.passwordHash,
    required this.salt,
  });

  Map<String, dynamic> toJson() {
    return {...user.toJson(), 'passwordHash': passwordHash, 'salt': salt};
  }

  static _StoredAccount? fromJson(Map<String, dynamic> json) {
    final passwordHash = json['passwordHash'];
    final salt = json['salt'];
    final user = AuthUser.fromJson(json);

    if (user == null || passwordHash is! String || salt is! String) {
      return null;
    }

    return _StoredAccount(user: user, passwordHash: passwordHash, salt: salt);
  }
}

class AuthService {
  AuthService._internal() {
    _initFuture = _initialize();
  }

  static final AuthService instance = AuthService._internal();
  static const String _accountsKeyV2 = 'auth.accounts.v2';
  static const String _accountsKeyV1 = 'auth.accounts.v1';
  static const String _currentEmailStorageKey = 'auth.currentEmail.v1';

  static final _emailRegex = RegExp(r'^[\w.\+\-]+@[\w\-]+\.[\w\-\.]+$');
  static const int _minPasswordLength = 6;

  final ValueNotifier<AuthUser?> currentUser = ValueNotifier<AuthUser?>(null);
  final ValueNotifier<bool> isReady = ValueNotifier<bool>(false);
  final Map<String, _StoredAccount> _accountsByEmail = {};

  late final Future<void> _initFuture;

  Future<void> _ensureReady() => _initFuture;

  Future<void> _initialize() async {
    await _restoreFromStorage();
  }

  // ─── Hashing ───

  static String _generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  static String _hashPassword(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }

  bool _checkPassword(String password, _StoredAccount account) {
    return _hashPassword(password, account.salt) == account.passwordHash;
  }

  // ─── Validation ───

  static String? validateEmail(String email) {
    if (email.trim().isEmpty) return 'Email is required.';
    if (!_emailRegex.hasMatch(email.trim())) return 'Invalid email format.';
    return null;
  }

  static String? validatePassword(String password) {
    if (password.isEmpty) return 'Password is required.';
    if (password.length < _minPasswordLength) {
      return 'Password must be at least $_minPasswordLength characters.';
    }
    return null;
  }

  static String? validatePhone(String phone) {
    if (phone.trim().isEmpty) return 'Phone number is required.';
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)\+]'), '');
    if (cleaned.length < 7 || !RegExp(r'^\d+$').hasMatch(cleaned)) {
      return 'Invalid phone number.';
    }
    return null;
  }

  static String? validateFullName(String name) {
    if (name.trim().isEmpty) return 'Full name is required.';
    if (name.trim().length < 2) return 'Name is too short.';
    return null;
  }

  static String? validateOptionalPhone(String phone) {
    if (phone.trim().isEmpty) return null;
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)\+]'), '');
    if (cleaned.length < 7 || !RegExp(r'^\d+$').hasMatch(cleaned)) {
      return 'Invalid emergency contact phone number.';
    }
    return null;
  }

  // ─── Seed ───

  void _seedDefaultAccount() {
    const email = 'reya@medshuttle.app';
    if (_accountsByEmail.containsKey(email)) return;
    final salt = _generateSalt();
    _accountsByEmail[email] = _StoredAccount(
      user: const AuthUser(
        fullName: 'Reya Lumagbas',
        phone: '+63 912 345 6789',
        email: email,
      ),
      passwordHash: _hashPassword('medshuttle123', salt),
      salt: salt,
    );
  }

  // ─── Storage ───

  Future<void> _restoreFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final rawV2 = prefs.getString(_accountsKeyV2);
      if (rawV2 != null && rawV2.isNotEmpty) {
        final decoded = jsonDecode(rawV2);
        if (decoded is List) {
          _accountsByEmail.clear();
          for (final entry in decoded) {
            if (entry is! Map) continue;
            final parsed = _StoredAccount.fromJson(
              Map<String, dynamic>.from(entry),
            );
            if (parsed == null) continue;
            _accountsByEmail[_normalizeEmail(parsed.user.email)] = parsed;
          }
        }
      } else {
        // Migrate from v1 (plain text passwords)
        final rawV1 = prefs.getString(_accountsKeyV1);
        if (rawV1 != null && rawV1.isNotEmpty) {
          final decoded = jsonDecode(rawV1);
          if (decoded is List) {
            _accountsByEmail.clear();
            for (final entry in decoded) {
              if (entry is! Map) continue;
              final map = Map<String, dynamic>.from(entry);
              final plainPassword = map['password'];
              final fullName = map['fullName'];
              final phone = map['phone'];
              final email = map['email'];
              if (plainPassword is! String ||
                  fullName is! String ||
                  phone is! String ||
                  email is! String) {
                continue;
              }
              final salt = _generateSalt();
              _accountsByEmail[_normalizeEmail(email)] = _StoredAccount(
                user: AuthUser(fullName: fullName, phone: phone, email: email),
                passwordHash: _hashPassword(plainPassword, salt),
                salt: salt,
              );
            }
            await prefs.remove(_accountsKeyV1);
            debugPrint(
              'AuthService: Migrated ${_accountsByEmail.length} accounts from v1 to v2.',
            );
          }
        }
      }

      if (_accountsByEmail.isEmpty) {
        _seedDefaultAccount();
      }

      final currentEmail = prefs.getString(_currentEmailStorageKey);
      if (currentEmail != null) {
        currentUser.value =
            _accountsByEmail[_normalizeEmail(currentEmail)]?.user;
      }

      await _persistToStorage();
    } catch (error) {
      debugPrint('AuthService: Failed to restore from storage: $error');
      if (_accountsByEmail.isEmpty) {
        _seedDefaultAccount();
      }
    } finally {
      isReady.value = true;
    }
  }

  Future<void> _persistToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final payload = _accountsByEmail.values
          .map((account) => account.toJson())
          .toList(growable: false);

      await prefs.setString(_accountsKeyV2, jsonEncode(payload));

      final activeEmail = currentUser.value?.email;
      if (activeEmail == null) {
        await prefs.remove(_currentEmailStorageKey);
      } else {
        await prefs.setString(
          _currentEmailStorageKey,
          _normalizeEmail(activeEmail),
        );
      }
    } catch (error) {
      debugPrint('AuthService: Failed to persist to storage: $error');
    }
  }

  // ─── Public API ───

  Future<AuthResult> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    String medicalCondition = '',
  }) async {
    await _ensureReady();

    final nameError = validateFullName(fullName);
    if (nameError != null) {
      return AuthResult(success: false, message: nameError);
    }

    final phoneError = validatePhone(phone);
    if (phoneError != null) {
      return AuthResult(success: false, message: phoneError);
    }

    final emailError = validateEmail(email);
    if (emailError != null) {
      return AuthResult(success: false, message: emailError);
    }

    final passwordError = validatePassword(password);
    if (passwordError != null) {
      return AuthResult(success: false, message: passwordError);
    }

    final normalizedEmail = _normalizeEmail(email);

    if (_accountsByEmail.containsKey(normalizedEmail)) {
      return const AuthResult(
        success: false,
        message: 'Email is already registered.',
      );
    }

    final salt = _generateSalt();
    final user = AuthUser(
      fullName: fullName.trim(),
      phone: phone.trim(),
      email: normalizedEmail,
      medicalCondition: medicalCondition.trim(),
    );

    _accountsByEmail[normalizedEmail] = _StoredAccount(
      user: user,
      passwordHash: _hashPassword(password, salt),
      salt: salt,
    );
    currentUser.value = user;
    await _persistToStorage();

    return const AuthResult(
      success: true,
      message: 'Registration successful. You are now logged in.',
    );
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    await _ensureReady();

    final normalizedEmail = _normalizeEmail(email);
    final account = _accountsByEmail[normalizedEmail];

    if (account == null || !_checkPassword(password, account)) {
      return const AuthResult(
        success: false,
        message: 'Invalid email or password.',
      );
    }

    currentUser.value = account.user;
    await _persistToStorage();

    return const AuthResult(success: true, message: 'Login successful.');
  }

  Future<AuthResult> updateCurrentUser({
    required String fullName,
    required String phone,
    required String email,
    String? currentPassword,
    String? newPassword,
    String? medicalCondition,
    String? dialysisSchedule,
    String? hospitalName,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? profilePhotoBase64,
    bool clearProfilePhoto = false,
  }) async {
    await _ensureReady();

    final activeUser = currentUser.value;
    if (activeUser == null) {
      return const AuthResult(
        success: false,
        message: 'You need to login first.',
      );
    }

    final nameError = validateFullName(fullName);
    if (nameError != null) {
      return AuthResult(success: false, message: nameError);
    }

    final phoneError = validatePhone(phone);
    if (phoneError != null) {
      return AuthResult(success: false, message: phoneError);
    }

    final emailError = validateEmail(email);
    if (emailError != null) {
      return AuthResult(success: false, message: emailError);
    }

    final emergencyPhoneError = validateOptionalPhone(
      emergencyContactPhone ?? activeUser.emergencyContactPhone,
    );
    if (emergencyPhoneError != null) {
      return AuthResult(success: false, message: emergencyPhoneError);
    }

    final normalizedEmail = _normalizeEmail(email);
    final currentEmail = _normalizeEmail(activeUser.email);
    final currentAccount = _accountsByEmail[currentEmail];

    if (currentAccount == null) {
      return const AuthResult(
        success: false,
        message: 'Current account was not found.',
      );
    }

    if (normalizedEmail != currentEmail &&
        _accountsByEmail.containsKey(normalizedEmail)) {
      return const AuthResult(
        success: false,
        message: 'Email is already registered by another account.',
      );
    }

    String resolvedHash = currentAccount.passwordHash;
    String resolvedSalt = currentAccount.salt;

    if (newPassword != null && newPassword.isNotEmpty) {
      if (currentPassword == null || currentPassword.isEmpty) {
        return const AuthResult(
          success: false,
          message: 'Current password is required to change password.',
        );
      }

      if (!_checkPassword(currentPassword, currentAccount)) {
        return const AuthResult(
          success: false,
          message: 'Current password is incorrect.',
        );
      }

      final passwordError = validatePassword(newPassword);
      if (passwordError != null) {
        return AuthResult(success: false, message: passwordError);
      }

      resolvedSalt = _generateSalt();
      resolvedHash = _hashPassword(newPassword, resolvedSalt);
    }

    final updatedUser = activeUser.copyWith(
      fullName: fullName.trim(),
      phone: phone.trim(),
      email: normalizedEmail,
      medicalCondition: medicalCondition?.trim(),
      dialysisSchedule: dialysisSchedule?.trim(),
      hospitalName: hospitalName?.trim(),
      emergencyContactName: emergencyContactName?.trim(),
      emergencyContactPhone: emergencyContactPhone?.trim(),
      profilePhotoBase64: profilePhotoBase64,
      clearProfilePhoto: clearProfilePhoto,
    );

    if (normalizedEmail != currentEmail) {
      _accountsByEmail.remove(currentEmail);
    }

    _accountsByEmail[normalizedEmail] = _StoredAccount(
      user: updatedUser,
      passwordHash: resolvedHash,
      salt: resolvedSalt,
    );
    currentUser.value = updatedUser;
    await _persistToStorage();

    return const AuthResult(
      success: true,
      message: 'Profile updated successfully.',
    );
  }

  Future<void> logout() async {
    await _ensureReady();
    currentUser.value = null;
    await _persistToStorage();
  }

  String _normalizeEmail(String email) {
    return email.trim().toLowerCase();
  }
}
