import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService.instance;
  final ImagePicker _imagePicker = ImagePicker();

  final TextEditingController _editNameController = TextEditingController();
  final TextEditingController _editPhoneController = TextEditingController();
  final TextEditingController _editEmailController = TextEditingController();
  final TextEditingController _editMedicalConditionController =
      TextEditingController();
  final TextEditingController _editDialysisScheduleController =
      TextEditingController();
  final TextEditingController _editHospitalController = TextEditingController();
  final TextEditingController _editEmergencyNameController =
      TextEditingController();
  final TextEditingController _editEmergencyPhoneController =
      TextEditingController();
  final TextEditingController _editOldPasswordController =
      TextEditingController();
  final TextEditingController _editNewPasswordController =
      TextEditingController();
  final TextEditingController _editConfirmPasswordController =
      TextEditingController();

  bool _isEditing = false;
  bool _isSavingProfile = false;
  bool _isPickingPhoto = false;
  bool _obscureOldPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  bool _clearProfilePhoto = false;
  String? _editingProfilePhotoBase64;

  @override
  void dispose() {
    _editNameController.dispose();
    _editPhoneController.dispose();
    _editEmailController.dispose();
    _editMedicalConditionController.dispose();
    _editDialysisScheduleController.dispose();
    _editHospitalController.dispose();
    _editEmergencyNameController.dispose();
    _editEmergencyPhoneController.dispose();
    _editOldPasswordController.dispose();
    _editNewPasswordController.dispose();
    _editConfirmPasswordController.dispose();
    super.dispose();
  }

  Widget infoCard({required Widget child, Color? color}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF5B8DEF).withAlpha(80)),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withAlpha(25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _displayValue(String value) {
    return value.trim().isEmpty ? 'Not set yet' : value.trim();
  }

  Uint8List? _profileImageBytes(AuthUser user) {
    final photoBase64 = _isEditing
        ? _editingProfilePhotoBase64
        : user.profilePhotoBase64;
    if (photoBase64 == null || photoBase64.isEmpty) {
      return null;
    }

    try {
      return base64Decode(photoBase64);
    } catch (_) {
      return null;
    }
  }

  Widget _profileAvatar(AuthUser user) {
    final bytes = _profileImageBytes(user);

    if (bytes != null) {
      return CircleAvatar(
        radius: 45,
        backgroundColor: const Color(0xFFE8EEF9),
        backgroundImage: MemoryImage(bytes),
      );
    }

    return const CircleAvatar(
      radius: 45,
      backgroundColor: Color(0xFFE8EEF9),
      child: Icon(Icons.person, size: 46, color: Color(0xFF5B8DEF)),
    );
  }

  Future<void> _pickProfilePhoto() async {
    if (_isPickingPhoto) {
      return;
    }

    setState(() {
      _isPickingPhoto = true;
    });

    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 900,
        maxHeight: 900,
      );

      if (pickedFile == null || !mounted) {
        return;
      }

      final bytes = await pickedFile.readAsBytes();
      if (!mounted || bytes.isEmpty) {
        return;
      }

      setState(() {
        _editingProfilePhotoBase64 = base64Encode(bytes);
        _clearProfilePhoto = false;
      });
    } catch (_) {
      _showMessage('Could not load selected photo.');
    } finally {
      if (mounted) {
        setState(() {
          _isPickingPhoto = false;
        });
      }
    }
  }

  void _removeProfilePhoto() {
    setState(() {
      _editingProfilePhotoBase64 = null;
      _clearProfilePhoto = true;
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isEditing = false);
      await _authService.logout();
    }
  }

  Future<void> _pickSchedule() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) return;

    final formatted =
        '${DateFormat('MMM d, yyyy').format(date)} at ${time.format(context)}';

    setState(() {
      _editDialysisScheduleController.text = formatted;
    });
  }

  void _startEditing(AuthUser user) {
    setState(() {
      _editNameController.text = user.fullName;
      _editPhoneController.text = user.phone;
      _editEmailController.text = user.email;
      _editMedicalConditionController.text = user.medicalCondition;
      _editDialysisScheduleController.text = user.dialysisSchedule;
      _editHospitalController.text = user.hospitalName;
      _editEmergencyNameController.text = user.emergencyContactName;
      _editEmergencyPhoneController.text = user.emergencyContactPhone;
      _editingProfilePhotoBase64 = user.profilePhotoBase64;
      _clearProfilePhoto = false;
      _editOldPasswordController.clear();
      _editNewPasswordController.clear();
      _editConfirmPasswordController.clear();
      _isEditing = true;
    });
  }

  void _cancelEditing() {
    setState(() {
      _isEditing = false;
      _clearProfilePhoto = false;
      _editingProfilePhotoBase64 = null;
      _editOldPasswordController.clear();
      _editNewPasswordController.clear();
      _editConfirmPasswordController.clear();
    });
  }

  Future<void> _saveProfile() async {
    final fullName = _editNameController.text.trim();
    final phone = _editPhoneController.text.trim();
    final email = _editEmailController.text.trim();
    final medicalCondition = _editMedicalConditionController.text.trim();
    final dialysisSchedule = _editDialysisScheduleController.text.trim();
    final hospitalName = _editHospitalController.text.trim();
    final emergencyName = _editEmergencyNameController.text.trim();
    final emergencyPhone = _editEmergencyPhoneController.text.trim();
    final oldPassword = _editOldPasswordController.text;
    final newPassword = _editNewPasswordController.text;
    final confirmPassword = _editConfirmPasswordController.text;

    if (fullName.isEmpty || phone.isEmpty || email.isEmpty) {
      _showMessage('Please complete all required fields.');
      return;
    }

    String? passwordToSend;
    String? currentPasswordToSend;

    if (oldPassword.isNotEmpty ||
        newPassword.isNotEmpty ||
        confirmPassword.isNotEmpty) {
      if (oldPassword.isEmpty ||
          newPassword.isEmpty ||
          confirmPassword.isEmpty) {
        _showMessage(
          'Please fill all password fields to change your password.',
        );
        return;
      }
      if (newPassword != confirmPassword) {
        _showMessage('New passwords do not match.');
        return;
      }
      passwordToSend = newPassword;
      currentPasswordToSend = oldPassword;
    }

    setState(() {
      _isSavingProfile = true;
    });

    final result = await _authService.updateCurrentUser(
      fullName: fullName,
      phone: phone,
      email: email,
      medicalCondition: medicalCondition,
      dialysisSchedule: dialysisSchedule,
      hospitalName: hospitalName,
      emergencyContactName: emergencyName,
      emergencyContactPhone: emergencyPhone,
      profilePhotoBase64: _editingProfilePhotoBase64,
      clearProfilePhoto: _clearProfilePhoto,
      currentPassword: currentPasswordToSend,
      newPassword: passwordToSend,
    );

    if (!mounted) {
      return;
    }

    _showMessage(result.message);

    if (result.success) {
      // Sync updated profile to remote API
      ApiService.syncUser(
        email: email,
        fullName: fullName,
        phone: phone,
        medicalCondition: medicalCondition,
        dialysisSchedule: dialysisSchedule,
        hospitalName: hospitalName,
        emergencyContactName: emergencyName,
        emergencyContactPhone: emergencyPhone,
      );
    }

    setState(() {
      _isSavingProfile = false;
      if (result.success) {
        _isEditing = false;
        _clearProfilePhoto = false;
        _editingProfilePhotoBase64 = null;
        _editOldPasswordController.clear();
        _editNewPasswordController.clear();
        _editConfirmPasswordController.clear();
      }
    });
  }

  Widget _editableField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    VoidCallback? onToggleObscure,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscureText,
        maxLines: obscureText ? 1 : maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 18),
          suffixIcon: onToggleObscure != null
              ? IconButton(
                  icon: Icon(
                    obscureText ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                  ),
                  onPressed: onToggleObscure,
                )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF5B8DEF), width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    Color color = const Color(0xFF5B8DEF),
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildSignedInSection(AuthUser user) {
    return Column(
      children: [
        _profileAvatar(user),
        const SizedBox(height: 12),
        Text(
          user.fullName,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          user.phone,
          style: TextStyle(color: Colors.grey[600], fontSize: 14),
        ),
        const SizedBox(height: 14),
        if (!_isEditing)
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5B8DEF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () => _startEditing(user),
                  child: const Text('Edit Profile'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF5B8DEF),
                    side: const BorderSide(color: Color(0xFF5B8DEF)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: _confirmLogout,
                  child: const Text('Logout'),
                ),
              ),
            ],
          )
        else
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF43A047),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: _isSavingProfile ? null : _saveProfile,
                      child: _isSavingProfile
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save Changes'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF5B8DEF),
                        side: const BorderSide(color: Color(0xFF5B8DEF)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: _cancelEditing,
                      child: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF5B8DEF),
                    side: const BorderSide(color: Color(0xFF5B8DEF)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: _confirmLogout,
                  child: const Text('Logout'),
                ),
              ),
            ],
          ),
        const SizedBox(height: 22),
        if (_isEditing)
          infoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeader(icon: Icons.edit_note, title: 'Edit Profile'),
                const SizedBox(height: 12),
                Center(child: _profileAvatar(user)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isPickingPhoto ? null : _pickProfilePhoto,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Choose Photo'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _editingProfilePhotoBase64 == null
                          ? null
                          : _removeProfilePhoto,
                      child: const Text('Remove'),
                    ),
                  ],
                ),
                if (_isPickingPhoto)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                _editableField(
                  controller: _editNameController,
                  label: 'Full Name',
                  icon: Icons.person_outline,
                ),
                _editableField(
                  controller: _editPhoneController,
                  label: 'Phone Number',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                ),
                _editableField(
                  controller: _editEmailController,
                  label: 'Email Address',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Medical Information',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 8),
                _editableField(
                  controller: _editMedicalConditionController,
                  label: 'Medical Condition',
                  icon: Icons.medical_services_outlined,
                  maxLines: 2,
                ),
                GestureDetector(
                  onTap: _pickSchedule,
                  child: AbsorbPointer(
                    child: _editableField(
                      controller: _editDialysisScheduleController,
                      label: 'Schedule (tap to pick date & time)',
                      icon: Icons.calendar_today_outlined,
                    ),
                  ),
                ),
                _editableField(
                  controller: _editHospitalController,
                  label: 'Hospital or Clinic',
                  icon: Icons.local_hospital_outlined,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Emergency Contact',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 8),
                _editableField(
                  controller: _editEmergencyNameController,
                  label: 'Contact Name',
                  icon: Icons.emergency_outlined,
                ),
                _editableField(
                  controller: _editEmergencyPhoneController,
                  label: 'Contact Phone',
                  icon: Icons.phone_in_talk_outlined,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Change Password (optional)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 8),
                _editableField(
                  controller: _editOldPasswordController,
                  label: 'Current Password',
                  icon: Icons.lock_outline,
                  obscureText: _obscureOldPassword,
                  onToggleObscure: () {
                    setState(() => _obscureOldPassword = !_obscureOldPassword);
                  },
                ),
                _editableField(
                  controller: _editNewPasswordController,
                  label: 'New Password',
                  icon: Icons.lock_reset,
                  obscureText: _obscureNewPassword,
                  onToggleObscure: () {
                    setState(() => _obscureNewPassword = !_obscureNewPassword);
                  },
                ),
                _editableField(
                  controller: _editConfirmPasswordController,
                  label: 'Confirm New Password',
                  icon: Icons.lock_reset,
                  obscureText: _obscureConfirmPassword,
                  onToggleObscure: () {
                    setState(
                      () => _obscureConfirmPassword = !_obscureConfirmPassword,
                    );
                  },
                ),
              ],
            ),
          )
        else
          infoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeader(
                  icon: Icons.badge_outlined,
                  title: 'Account Details',
                ),
                const SizedBox(height: 8),
                Text('Name: ${_displayValue(user.fullName)}'),
                const SizedBox(height: 4),
                Text('Phone: ${_displayValue(user.phone)}'),
                const SizedBox(height: 4),
                Text('Email: ${_displayValue(user.email)}'),
              ],
            ),
          ),
        infoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                icon: Icons.medical_services,
                title: 'Medical Info',
              ),
              const SizedBox(height: 8),
              Text('Condition: ${_displayValue(user.medicalCondition)}'),
              const SizedBox(height: 4),
              Text('Schedule: ${_displayValue(user.dialysisSchedule)}'),
              const SizedBox(height: 4),
              Text('Hospital: ${_displayValue(user.hospitalName)}'),
            ],
          ),
        ),
        infoCard(
          color: const Color(0xFFFFF3E0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                icon: Icons.emergency,
                title: 'Emergency Contact',
                color: const Color(0xFFE53935),
              ),
              const SizedBox(height: 8),
              Text('Name: ${_displayValue(user.emergencyContactName)}'),
              const SizedBox(height: 4),
              Text('Phone: ${_displayValue(user.emergencyContactPhone)}'),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ValueListenableBuilder<bool>(
          valueListenable: _authService.isReady,
          builder: (context, isReady, child) {
            if (!isReady) {
              return const Center(child: CircularProgressIndicator());
            }

            return ValueListenableBuilder<AuthUser?>(
              valueListenable: _authService.currentUser,
              builder: (context, user, child) {
                if (user == null) {
                  return const Center(child: CircularProgressIndicator());
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.directions_bus,
                            color: Color(0xFF43A047),
                            size: 26,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'MedShuttle',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF5B8DEF),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(
                              Icons.settings,
                              color: Colors.grey,
                            ),
                            onPressed: () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildSignedInSection(user),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
