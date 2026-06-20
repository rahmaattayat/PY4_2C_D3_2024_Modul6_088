import 'dart:async';
import 'package:flutter/material.dart';
import 'package:logbook_app_088/features/auth/login_controller.dart';
import 'package:logbook_app_088/features/logbook/log_view.dart';
import 'package:logbook_app_088/theme/app_colors.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final LoginController _controller = LoginController();
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  bool _obscurePassword = true;
  String? _errorMessage;
  Timer? _countdownTimer;

  // colors pulled from shared palette
  static const Color _primaryColor = kPink;
  static const Color _darkColor = kPinkDark;

  @override
  void initState() {
    super.initState();
    _controller.reset(); 
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  void _startCountdownRefresh() {
    _countdownTimer?.cancel();
    if (_controller.isBlocked) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {}); 
        if (!_controller.isBlocked) {
          timer.cancel();
        }
      });
    }
  }

  void _handleLogin() {
    setState(() {
      _errorMessage = null;
    });

    final resultMap = _controller.login(
      _userController.text,
      _passController.text,
    );

    final result = resultMap['result'] as LoginResult;
    final message = resultMap['message'] as String?;

    setState(() {
      _errorMessage = message;
    });

    if (result == LoginResult.success) {
      final username = resultMap['username'] as String;
      final role = resultMap['role'] as String;

      if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => LogView(
          username: username,
          role: role,           
          teamId: 'team_088',
        ),
      ),
    );
    } else if (result == LoginResult.blocked) {
      _startCountdownRefresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errorMessage ?? "Terlalu banyak percobaan. Tunggu ${_controller.remainingBlockTime?.inSeconds ?? 0} detik."),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errorMessage ?? "Login Gagal!"),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Widget _buildBlob(double size, Color color, {double opacity = 0.08}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: opacity),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isBlocked = _controller.isBlocked;
    final remainingSeconds = _controller.remainingBlockTime?.inSeconds ?? 0;

    return Scaffold(
      backgroundColor: kBackgroundLight,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              kBlueLight,
              kPink.withValues(alpha: 0.05),
              kBackgroundLight,
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                right: -60,
                top: -40,
                child: _buildBlob(200, _primaryColor, opacity: 0.09),
              ),
              Positioned(
                left: -80,
                top: 100,
                child: _buildBlob(150, kPink, opacity: 0.07),
              ),
              Positioned(
                right: -40,
                bottom: -50,
                child: _buildBlob(180, _primaryColor, opacity: 0.08),
              ),
              Positioned(
                left: 20,
                bottom: 150,
                child: _buildBlob(80, kPink, opacity: 0.06),
              ),

              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: _primaryColor,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: _primaryColor.withValues(alpha: 0.35),
                              blurRadius: 30,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.book_rounded,
                          color: Colors.white,
                          size: 44,
                        ),
                      ),

                      const SizedBox(height: 28),

                      const Text(
                        'Logbook App',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: _darkColor,
                          letterSpacing: -0.5,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Masuk untuk melanjutkan',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.2,
                        ),
                      ),

                      const SizedBox(height: 48),

                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(
                            color: _primaryColor.withValues(alpha: 0.12),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _primaryColor.withValues(alpha: 0.1),
                              blurRadius: 40,
                              offset: const Offset(0, 20),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Username',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _darkColor,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _userController,
                              enabled: !isBlocked,
                              style: const TextStyle(
                                fontSize: 15,
                                color: _darkColor,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Masukkan username',
                                hintStyle: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                ),
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  color: _primaryColor,
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFFAF8FE),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: _primaryColor,
                                    width: 2,
                                  ),
                                ),
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),

                            const SizedBox(height: 24),

                            const Text(
                              'Password',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _darkColor,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _passController,
                              obscureText: _obscurePassword,
                              enabled: !isBlocked,
                              style: const TextStyle(
                                fontSize: 15,
                                color: _darkColor,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Masukkan password',
                                hintStyle: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                ),
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                  color: _primaryColor,
                                  size: 20,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: _primaryColor.withValues(alpha: 0.7),
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                                filled: true,
                                fillColor: const Color(0xFFFAF8FE),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: _primaryColor,
                                    width: 2,
                                  ),
                                ),
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),

                            if (_errorMessage != null) ...[
                              const SizedBox(height: 16),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFFECACA),
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      color: Color(0xFFEF4444),
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          color: Color(0xFFDC2626),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 32),

                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed: isBlocked ? null : _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isBlocked
                                      ? Colors.grey.shade300
                                      : _primaryColor,
                                  foregroundColor: Colors.white,
                                  elevation: isBlocked ? 0 : 8,
                                  shadowColor: _primaryColor.withValues(
                                    alpha: 0.4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  disabledBackgroundColor: Colors.grey.shade300,
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: isBlocked
                                      ? Row(
                                          key: const ValueKey('blocked'),
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.lock_clock_outlined,
                                              size: 18,
                                              color: Colors.grey.shade600,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              "Tunggu $remainingSeconds s",
                                              style: TextStyle(
                                                fontSize: 15,
                                                color: Colors.grey.shade600,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                          ],
                                        )
                                      : const Text(
                                          key: ValueKey('active'),
                                          "Masuk",
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                ),
                              ),
                            ),



                          ],
                        ),
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}