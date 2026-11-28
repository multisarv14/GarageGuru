import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/auth_service.dart';
import '../../i18n/strings.dart';
import '../widgets/common.dart';
import '../widgets/language_dialog.dart';
import '../widgets/logo.dart';

/// Login and garage registration, on the dark brand gradient.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onLoggedIn});

  final VoidCallback onLoggedIn;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _signUp = false;
  bool _busy = false;
  bool _showPassword = false;
  String _signUpError = '';

  final _loginPhone = TextEditingController();
  final _loginPassword = TextEditingController();
  final _garage = TextEditingController();
  final _owner = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  static final _emailPattern = RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$');

  @override
  void dispose() {
    for (final c in [_loginPhone, _loginPassword, _garage, _owner, _city, _phone, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (_loginPhone.text.trim().isEmpty || _loginPassword.text.isEmpty) {
      showToast(context, tl('Please enter mobile number and password', 'कृपया मोबाइल नंबर और पासवर्ड दर्ज करें',
          'कृपया मोबाईल नंबर आणि पासवर्ड टाका'));
      return;
    }
    setState(() => _busy = true);
    final result = await AuthService.signIn(_loginPhone.text.trim(), _loginPassword.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.ok) {
      showToast(context, tl('Logged in successfully!', 'लॉग इन सफल रहा!', 'लॉग इन यशस्वी झाले!'));
      widget.onLoggedIn();
    } else {
      showToast(context, result.message.isEmpty ? 'Log in failed' : result.message, long: true);
    }
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final emailOk = email.isEmpty || _emailPattern.hasMatch(email);
    String error = '';
    if (_garage.text.trim().isEmpty || _owner.text.trim().isEmpty || _phone.text.trim().isEmpty || _password.text.isEmpty) {
      error = tl('Please fill all details to create garage', 'कृपया गैराज बनाने के लिए सभी जानकारी भरें',
          'कृपया गॅरेज तयार करण्यासाठी सर्व माहिती भरा');
    } else if (digitsOnly(_phone.text).length < 10) {
      error = tl('Enter a valid 10-digit mobile number', 'कृपया 10 अंकों का मोबाइल नंबर दर्ज करें', 'कृपया 10 अंकी मोबाईल नंबर टाका');
    } else if (!emailOk) {
      error = tl('Please enter a valid email id', 'कृपया वैध ईमेल दर्ज करें', 'कृपया वैध ईमेल टाका');
    } else if (_password.text.length < 6) {
      error = tl('Password must be at least 6 characters', 'पासवर्ड कम से कम 6 अक्षर का हो', 'पासवर्ड किमान 6 अक्षरांचा हवा');
    } else if (_password.text != _confirm.text) {
      error = tl('Passwords do not match', 'पासवर्ड मेल नहीं खाते', 'पासवर्ड जुळत नाहीत');
    }
    if (error.isNotEmpty) {
      setState(() => _signUpError = error);
      return;
    }
    setState(() {
      _busy = true;
      _signUpError = '';
    });
    final result = await AuthService.signUp(
      garageName: _garage.text.trim(),
      ownerName: _owner.text.trim(),
      phone: _phone.text.trim(),
      password: _password.text,
      city: _city.text.trim(),
      contactEmail: email,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.ok) {
      showToast(context, tl('Garage Account Registered!', 'गैराज खाता पंजीकृत हो गया!', 'गॅरेज खाते नोंदणीकृत झाले!'));
      widget.onLoggedIn();
    } else {
      setState(() => _signUpError = result.message);
    }
  }

  Future<void> _forgotPassword() async {
    final phone = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      builder: (_) => ForgotPasswordSheet(initialPhone: digitsOnly(_loginPhone.text)),
    );
    if (phone != null && mounted) {
      setState(() {
        _loginPhone.text = phone;
        _loginPassword.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: Container(
          decoration: const BoxDecoration(gradient: AppColors.authGradient),
          child: Stack(children: [
            // Soft glow blobs behind the card.
            Positioned(top: -80, right: -60, child: _glow(220, const Color(0xFF6366F1))),
            Positioned(bottom: -100, left: -80, child: _glow(260, const Color(0xFF10B981))),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(children: [
                      const Align(alignment: Alignment.centerRight, child: LanguagePill(dark: true)),
                      const SizedBox(height: 6),
                      const MechanicalGLogo(size: 96),
                      const SizedBox(height: 10),
                      const Text('Garage Guru',
                          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5)),
                      const SizedBox(height: 4),
                      Text(
                        tl('Smart workshop management', 'स्मार्ट वर्कशॉप प्रबंधन', 'स्मार्ट वर्कशॉप व्यवस्थापन'),
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
                      ),
                      const SizedBox(height: 22),
                      _card(),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _glow(double size, Color color) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)]),
          ),
        ),
      );

  Widget _card() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 40, offset: Offset(0, 18))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          _signUp
              ? tl('Register Your Garage', 'अपना गैराज पंजीकृत करें', 'तुमचे गॅरेज नोंदवा')
              : tl('Welcome Back', 'वापस स्वागत है', 'पुन्हा स्वागत आहे'),
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: AppColors.ink),
        ),
        const SizedBox(height: 14),
        _tabs(),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _signUp ? _registerForm() : _loginForm(),
        ),
      ]),
    );
  }

  Widget _tabs() {
    Widget tab(String label, bool signUp) {
      final active = _signUp == signUp;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() {
            _signUp = signUp;
            _signUpError = '';
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: active ? AppColors.indigo : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(label,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: active ? Colors.white : AppColors.muted)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.lineSoft, borderRadius: BorderRadius.circular(15)),
      child: Row(children: [
        tab(tl('Login', 'लॉगिन', 'लॉगिन'), false),
        tab(tl('Register Garage', 'गैराज पंजीकरण', 'गॅरेज नोंदणी'), true),
      ]),
    );
  }

  Widget _passwordToggle() => IconButton(
        icon: Icon(_showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20, color: AppColors.muted),
        onPressed: () => setState(() => _showPassword = !_showPassword),
      );

  Widget _loginForm() {
    return Column(key: const ValueKey('login'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppTextField(
        controller: _loginPhone,
        label: tl('Mobile Number', 'मोबाइल नंबर', 'मोबाईल नंबर'),
        icon: Icons.phone_iphone_rounded,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: 12),
      AppTextField(
        controller: _loginPassword,
        label: tl('Password', 'पासवर्ड', 'पासवर्ड'),
        icon: Icons.lock_rounded,
        obscure: !_showPassword,
        suffix: _passwordToggle(),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _login(),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _busy ? null : _forgotPassword,
          child: Text(tl('Forgot Password?', 'पासवर्ड भूल गए?', 'पासवर्ड विसरलात?')),
        ),
      ),
      const SizedBox(height: 4),
      SizedBox(
        height: 50,
        child: BusyButton(
          label: tl('LOG IN', 'लॉग इन करें', 'लॉग इन करा'),
          icon: Icons.login_rounded,
          busy: _busy,
          onPressed: _login,
        ),
      ),
    ]);
  }

  Widget _registerForm() {
    final mismatch = _confirm.text.isNotEmpty && _confirm.text != _password.text;
    return Column(key: const ValueKey('register'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppTextField(
        controller: _garage,
        label: tl('Garage / Workshop Name', 'गैराज / वर्कशॉप का नाम', 'गॅरेज / वर्कशॉपचे नाव'),
        icon: Icons.storefront_rounded,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() => _signUpError = ''),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: AppTextField(
            controller: _owner,
            label: tl('Owner Name', 'मालिक का नाम', 'मालकाचे नाव'),
            icon: Icons.person_rounded,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() => _signUpError = ''),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AppTextField(
            controller: _city,
            label: tl('City', 'शहर', 'शहर'),
            icon: Icons.location_city_rounded,
            textCapitalization: TextCapitalization.words,
          ),
        ),
      ]),
      const SizedBox(height: 12),
      AppTextField(
        controller: _phone,
        label: tl('Mobile Number', 'मोबाइल नंबर', 'मोबाईल नंबर'),
        icon: Icons.phone_iphone_rounded,
        keyboardType: TextInputType.phone,
        digitsOnly: true,
        maxLength: 10,
        onChanged: (_) => setState(() => _signUpError = ''),
      ),
      const SizedBox(height: 12),
      AppTextField(
        controller: _email,
        label: tl('Email ID', 'ईमेल आईडी', 'ईमेल आयडी'),
        icon: Icons.alternate_email_rounded,
        keyboardType: TextInputType.emailAddress,
        onChanged: (_) => setState(() => _signUpError = ''),
      ),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: AppTextField(
            controller: _password,
            label: tl('Password', 'पासवर्ड', 'पासवर्ड'),
            icon: Icons.lock_rounded,
            obscure: !_showPassword,
            onChanged: (_) => setState(() => _signUpError = ''),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AppTextField(
            controller: _confirm,
            label: tl('Confirm', 'पुष्टि करें', 'खात्री करा'),
            obscure: !_showPassword,
            suffix: _passwordToggle(),
            errorText: mismatch ? tl('Passwords do not match', 'पासवर्ड मेल नहीं खाते', 'पासवर्ड जुळत नाहीत') : null,
            onChanged: (_) => setState(() => _signUpError = ''),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      FormError(_signUpError),
      if (_signUpError.isNotEmpty) const SizedBox(height: 10),
      SizedBox(
        height: 50,
        child: BusyButton(
          label: tl('Create Garage Account', 'गैराज खाता बनाएं', 'गॅरेज खाते तयार करा'),
          icon: Icons.how_to_reg_rounded,
          busy: _busy,
          color: AppColors.emerald,
          onPressed: _register,
        ),
      ),
    ]);
  }
}

/// Forgot password. The default is a reset link emailed to the garage's registered address via
/// Multisarv core; the SMS OTP route (verify the code, then set a new password) stays as a
/// fallback. Pops with the phone number once a link is sent or the password has been changed.
class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key, this.initialPhone = ''});

  final String initialPhone;

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _reset = PasswordReset();
  late final _phone = TextEditingController(text: widget.initialPhone);
  final _otp = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();

  int _stage = 1;
  bool _busy = false;
  String _error = '';
  String _info = '';

  /// Android can read the SMS itself; when it does, the typed-code stage is skipped.
  PhoneAuthCredential? _autoCredential;

  @override
  void dispose() {
    _reset.reset();
    for (final c in [_phone, _otp, _newPassword, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendEmail() async {
    setState(() {
      _busy = true;
      _error = '';
      _info = '';
    });
    final result = await AuthService.sendResetEmail(_phone.text);
    if (!mounted) return;
    if (result.ok) {
      showToast(context, result.message, long: true);
      Navigator.pop(context, digitsOnly(_phone.text));
    } else {
      setState(() {
        _busy = false;
        _error = result.message;
      });
    }
  }

  bool _validPhone() {
    if (digitsOnly(_phone.text).length >= 10) return true;
    setState(() => _error = 'Enter a valid 10-digit mobile number.');
    return false;
  }

  Future<void> _sendOtp() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    final registration = await AuthService.isRegistered(_phone.text);
    if (!mounted) return;
    // Only a definite "no" stops the reset; an unreachable lookup lets Firebase decide.
    if (registration == Registration.notRegistered) {
      setState(() {
        _busy = false;
        _error = 'No garage is registered against this mobile number.';
      });
      return;
    }
    await _reset.sendOtp(
      _phone.text,
      onCodeSent: () {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _stage = 2;
          _info = 'OTP sent to ${_phone.text.trim()}';
        });
      },
      onVerified: (credential) {
        if (!mounted) return;
        setState(() {
          _autoCredential = credential;
          _busy = false;
          _stage = 3;
          _info = 'Mobile number verified automatically.';
        });
      },
      onError: (message) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = message;
        });
      },
    );
  }

  Future<void> _finish() async {
    if (_newPassword.text.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    if (_newPassword.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    final credential = _autoCredential;
    final result = credential != null
        ? await _reset.finishWithCredential(credential, _newPassword.text)
        : await _reset.completeReset(_otp.text.trim(), _newPassword.text);
    if (!mounted) return;
    if (result.ok) {
      showToast(context, result.message, long: true);
      Navigator.pop(context, digitsOnly(_phone.text));
    } else {
      setState(() {
        _busy = false;
        _error = result.message;
        // A wrong or expired code sends the owner back to re-enter it rather than retyping passwords.
        if (result.message.toLowerCase().contains('otp')) _stage = 2;
      });
    }
  }

  void _primary() {
    FocusScope.of(context).unfocus();
    switch (_stage) {
      case 1:
        if (_validPhone()) _sendEmail();
      case 2:
        if (_otp.text.trim().length < 6) {
          setState(() => _error = 'Enter the 6-digit OTP.');
          return;
        }
        setState(() {
          _error = '';
          _info = '';
          _stage = 3;
        });
      default:
        _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mismatch = _confirm.text.isNotEmpty && _confirm.text != _newPassword.text;
    return SheetScaffold(
      title: 'Reset Password',
      subtitle: switch (_stage) {
        1 => 'Enter your registered mobile number',
        2 => 'Step 2 of 3 • Enter the OTP sent to your phone',
        _ => 'Step 3 of 3 • Choose a new password',
      },
      actions: Row(children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: BusyButton(
            busy: _busy,
            label: switch (_stage) { 1 => 'Email Reset Link', 2 => 'Verify OTP', _ => 'Set New Password' },
            onPressed: _primary,
          ),
        ),
      ]),
      children: [
        if (_stage > 1) _StepDots(stage: _stage),
        if (_stage == 1) ...[
          AppTextField(
            controller: _phone,
            label: 'Registered Mobile Number',
            icon: Icons.phone_iphone_rounded,
            keyboardType: TextInputType.phone,
            digitsOnly: true,
            maxLength: 10,
            onChanged: (_) => setState(() => _error = ''),
          ),
          const Text("We'll email a password reset link to the address registered with this garage.",
              style: TextStyle(fontSize: 12, color: AppColors.muted)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      FocusScope.of(context).unfocus();
                      if (_validPhone()) _sendOtp();
                    },
              icon: const Icon(Icons.sms_rounded, size: 18),
              label: const Text('Use SMS OTP instead'),
            ),
          ),
        ] else if (_stage == 2) ...[
          AppTextField(
            controller: _otp,
            label: '6-digit OTP',
            icon: Icons.sms_rounded,
            digitsOnly: true,
            maxLength: 6,
            autofocus: true,
            onChanged: (_) => setState(() => _error = ''),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _sendOtp,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Resend OTP'),
            ),
          ),
        ] else ...[
          AppTextField(
            controller: _newPassword,
            label: 'New Password',
            icon: Icons.lock_rounded,
            obscure: true,
            onChanged: (_) => setState(() => _error = ''),
          ),
          AppTextField(
            controller: _confirm,
            label: 'Confirm New Password',
            icon: Icons.lock_outline_rounded,
            obscure: true,
            errorText: mismatch ? 'Passwords do not match' : null,
            onChanged: (_) => setState(() => _error = ''),
          ),
        ],
        if (_info.isNotEmpty && _error.isEmpty)
          NoticeBanner(_info, icon: Icons.check_circle_outline_rounded, color: AppColors.emeraldDark, background: AppColors.emeraldSoft),
        FormError(_error),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.stage});

  final int stage;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 1; i <= 3; i++) ...[
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 5,
            decoration: BoxDecoration(
              color: i <= stage ? AppColors.indigo : AppColors.line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        if (i < 3) const SizedBox(width: 6),
      ],
    ]);
  }
}
