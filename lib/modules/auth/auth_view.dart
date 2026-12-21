import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../data/services/audio_service.dart';
import '../../data/services/auth_service.dart';
import '../../shared/validators.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key});

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Login
  final GlobalKey<FormState> _loginFormKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _loginPasswordController =
      TextEditingController();

  // Register
  final GlobalKey<FormState> _registerFormKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _loading = false;
  bool _showLoginPassword = false;
  bool _showRegisterPassword = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _identifierController.dispose();
    _loginPasswordController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  AuthService get _auth => Get.find<AuthService>();

  void _sfx(String name) {
    try {
      if (Get.isRegistered<AudioService>()) {
        Get.find<AudioService>().playSfx(name);
      }
    } catch (_) {}
  }

  void _showError(String message) {
    setState(() => _error = message);
    Get.snackbar(
      'Oops!',
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.danger.withValues(alpha: 0.92),
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
    );
  }

  Future<void> _submitLogin() async {
    if (_loading) return;
    if (!(_loginFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final error = await _auth.login(
      identifier: _identifierController.text.trim(),
      password: _loginPasswordController.text,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      _sfx('wrong');
      _showError(error);
      return;
    }
    _sfx('win');
    Get.offAllNamed(AppRoutes.hub);
  }

  Future<void> _submitRegister() async {
    if (_loading) return;
    if (!(_registerFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final error = await _auth.register(
      name: _nameController.text.trim(),
      age: int.parse(_ageController.text.trim()),
      mobile: normalizeIndianMobile(_mobileController.text),
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      _sfx('wrong');
      _showError(error);
      return;
    }
    _sfx('win');
    Get.offAllNamed(AppRoutes.hub);
  }

  void _continueAsGuest() {
    _sfx('select');
    Get.offAllNamed(AppRoutes.hub);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text('Welcome to NETA KHEL'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(Icons.info_outline, color: AppColors.secondary),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'An account is optional. Guest demo works fully '
                            'offline — login only to sync scores to the '
                            'online leaderboard.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TabBar(
                    controller: _tabController,
                    onTap: (_) {
                      _sfx('click');
                      setState(() => _error = null);
                    },
                    tabs: const <Tab>[
                      Tab(text: 'Login'),
                      Tab(text: 'Sign Up'),
                    ],
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) => _tabController.index == 0
                        ? _buildLoginForm()
                        : _buildRegisterForm(),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _loading ? null : _continueAsGuest,
                    child: const Text('Continue as Guest'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextFormField(
            controller: _identifierController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Mobile number or email',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (value) {
              final v = (value ?? '').trim();
              if (v.isEmpty) return 'Enter your mobile number or email';
              if (!isValidEmail(v) && !isValidIndianMobile(v)) {
                return 'Enter a valid mobile number or email';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _loginPasswordController,
            obscureText: !_showLoginPassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitLogin(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _showLoginPassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
                onPressed: () =>
                    setState(() => _showLoginPassword = !_showLoginPassword),
              ),
            ),
            validator: (value) =>
                (value ?? '').isEmpty ? 'Enter your password' : null,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _submitLogin,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Login'),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextFormField(
            controller: _nameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: (value) => isValidName(value ?? '')
                ? null
                : 'Name must be 2-60 characters',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: const InputDecoration(
              labelText: 'Age',
              prefixIcon: Icon(Icons.cake_outlined),
            ),
            validator: (value) =>
                isValidAge(value) ? null : 'Age must be between 5 and 120',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _mobileController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
              LengthLimitingTextInputFormatter(15),
            ],
            decoration: const InputDecoration(
              labelText: 'Mobile number',
              prefixText: '+91 ',
              prefixIcon: Icon(Icons.phone_outlined),
              hintText: '98765 43210',
            ),
            validator: (value) => isValidIndianMobile(value ?? '')
                ? null
                : 'Enter a valid 10-digit Indian mobile number',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) => isValidEmail(value ?? '')
                ? null
                : 'Enter a valid email address',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _passwordController,
            obscureText: !_showRegisterPassword,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Password (min 8 characters)',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _showRegisterPassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
                onPressed: () => setState(
                  () => _showRegisterPassword = !_showRegisterPassword,
                ),
              ),
            ),
            validator: (value) => passwordOk(value ?? '')
                ? null
                : 'Password must be at least 8 characters',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmController,
            obscureText: !_showRegisterPassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitRegister(),
            decoration: const InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (value) => value == _passwordController.text
                ? null
                : 'Passwords do not match',
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _submitRegister,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Create account'),
          ),
        ],
      ),
    );
  }
}
