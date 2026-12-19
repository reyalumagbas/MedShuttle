import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const List<String> _patientTypes = [
    'Dialysis Patient',
    'Elderly Patients',
    'Chronic Illness Patient',
    'PWD Patient',
    'Outpatient',
    'Therapy/Rehabilitation Patients',
  ];

  final AuthService _authService = AuthService.instance;

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isRegisterMode = false;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _selectedPatientType;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({required String hint, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF70707A),
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      filled: true,
      fillColor: const Color(0xFFF3F3F7),
      suffixIcon: suffixIcon,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: const Color(0xFF5B8DEF).withAlpha(180),
          width: 1.7,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF5B8DEF), width: 2),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    bool obscureText = false,
    VoidCallback? onToggleObscure,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        decoration: _inputDecoration(
          hint: hint,
          suffixIcon: onToggleObscure == null
              ? null
              : IconButton(
                  icon: Icon(
                    obscureText ? Icons.visibility_off : Icons.visibility,
                    size: 20,
                    color: const Color(0xFF454551),
                  ),
                  onPressed: onToggleObscure,
                ),
        ),
      ),
    );
  }

  Widget _patientTypeField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Patient Type',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3A3A44),
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _selectedPatientType,
            isExpanded: true,
            decoration: _inputDecoration(hint: 'Select type'),
            icon: const Icon(Icons.arrow_drop_down),
            items: _patientTypes
                .map(
                  (type) => DropdownMenuItem<String>(
                    value: type,
                    child: Text(type, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              setState(() {
                _selectedPatientType = value;
              });
            },
          ),
        ],
      ),
    );
  }

  void _toggleAuthMode() {
    setState(() {
      _isRegisterMode = !_isRegisterMode;
      _fullNameController.clear();
      _phoneController.clear();
      _emailController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
      _selectedPatientType = null;
      _obscurePassword = true;
      _obscureConfirmPassword = true;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    void finishAuthFlow() {
      if (navigator.canPop()) {
        navigator.pop(true);
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      if (_isRegisterMode) {
        final fullName = _fullNameController.text.trim();
        final phone = _phoneController.text.trim();
        final email = _emailController.text.trim();
        final password = _passwordController.text;
        final confirmPassword = _confirmPasswordController.text;

        if (fullName.isEmpty ||
            phone.isEmpty ||
            email.isEmpty ||
            password.isEmpty ||
            confirmPassword.isEmpty) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Please complete all registration fields.'),
            ),
          );
          return;
        }

        if (password != confirmPassword) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Passwords do not match.')),
          );
          return;
        }

        if (_selectedPatientType == null || _selectedPatientType!.isEmpty) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Please select a patient type.')),
          );
          return;
        }

        final result = await _authService.register(
          fullName: fullName,
          phone: phone,
          email: email,
          password: password,
          medicalCondition: _selectedPatientType!,
        );

        if (!mounted) {
          return;
        }

        if (!result.success) {
          messenger.showSnackBar(SnackBar(content: Text(result.message)));
          return;
        }

        finishAuthFlow();
        return;
      }

      final email = _emailController.text.trim();
      final password = _passwordController.text;

      if (email.isEmpty || password.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Please enter your email and password.'),
          ),
        );
        return;
      }

      final result = await _authService.login(email: email, password: password);
      if (!mounted) {
        return;
      }

      if (!result.success) {
        messenger.showSnackBar(SnackBar(content: Text(result.message)));
        return;
      }

      finishAuthFlow();
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Widget _buildBrandHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6D7282), Color(0xFFEDEEF4)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Column(
        children: [
          Text(
            'MedShuttle',
            style: TextStyle(
              fontSize: 50,
              fontWeight: FontWeight.w800,
              color: Color(0xFF3563BC),
              letterSpacing: -1,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Book your MedRides easily',
            style: TextStyle(
              fontSize: 22,
              color: Color(0xFF7A7A84),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const actionColor = Color(0xFF5B8DEF);

    return Scaffold(
      backgroundColor: const Color(0xFFEFEFF3),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useSplitPasswordFields = constraints.maxWidth >= 760;

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 8, 26, 20),
              child: Column(
                children: [
                  _buildBrandHeader(),
                  const SizedBox(height: 18),
                  _isRegisterMode
                      ? _field(
                          controller: _fullNameController,
                          hint: 'Full Name',
                        )
                      : const SizedBox.shrink(),
                  _isRegisterMode
                      ? _field(
                          controller: _phoneController,
                          hint: 'Phone Number',
                          keyboardType: TextInputType.phone,
                        )
                      : const SizedBox.shrink(),
                  _field(
                    controller: _emailController,
                    hint: 'Email Address',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  if (_isRegisterMode && useSplitPasswordFields)
                    Row(
                      children: [
                        Expanded(
                          child: _field(
                            controller: _passwordController,
                            hint: 'Password',
                            obscureText: _obscurePassword,
                            onToggleObscure: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _field(
                            controller: _confirmPasswordController,
                            hint: 'Confirm Password',
                            obscureText: _obscureConfirmPassword,
                            onToggleObscure: () {
                              setState(() {
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword;
                              });
                            },
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _field(
                      controller: _passwordController,
                      hint: 'Password',
                      obscureText: _obscurePassword,
                      onToggleObscure: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    if (_isRegisterMode)
                      _field(
                        controller: _confirmPasswordController,
                        hint: 'Confirm Password',
                        obscureText: _obscureConfirmPassword,
                        onToggleObscure: () {
                          setState(() {
                            _obscureConfirmPassword = !_obscureConfirmPassword;
                          });
                        },
                      ),
                  ],
                  if (_isRegisterMode) _patientTypeField(),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: actionColor,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              _isRegisterMode ? 'SIGN UP' : 'LOGIN',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      Text(
                        _isRegisterMode
                            ? 'You have an account already? '
                            : 'No account yet? ',
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF4D4D58),
                        ),
                      ),
                      GestureDetector(
                        onTap: _toggleAuthMode,
                        child: Text(
                          _isRegisterMode ? 'Login.' : 'Register.',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: actionColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!_isRegisterMode)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Test account: reya@medshuttle.app / medshuttle123',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
