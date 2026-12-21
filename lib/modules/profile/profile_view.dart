import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../data/games_catalog.dart';
import '../../data/services/audio_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/score_service.dart';
import '../../shared/validators.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final GlobalKey<FormState> _editFormKey = GlobalKey<FormState>();
  bool _saving = false;
  bool _prefilled = false;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  AuthService get _auth => Get.find<AuthService>();
  ScoreService get _scores => Get.find<ScoreService>();

  void _sfx(String name) {
    try {
      if (Get.isRegistered<AudioService>()) {
        Get.find<AudioService>().playSfx(name);
      }
    } catch (_) {}
  }

  void _snack(String title, String message, {bool error = false}) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: error
          ? AppColors.danger.withValues(alpha: 0.92)
          : AppColors.secondary.withValues(alpha: 0.92),
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
    );
  }

  Future<void> _saveProfile() async {
    if (_saving) return;
    if (!(_editFormKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final error = await _auth.updateProfile(
      name: _nameController.text.trim(),
      age: int.parse(_ageController.text.trim()),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) {
      _sfx('wrong');
      _snack('Oops!', error, error: true);
    } else {
      _sfx('correct');
      _snack('Saved', 'Your profile has been updated.');
    }
  }

  Future<void> _logout() async {
    _sfx('click');
    await _auth.logout();
    if (!mounted) return;
    setState(() => _prefilled = false);
    Get.offAllNamed(AppRoutes.title);
  }

  void _showChangePassword() {
    _sfx('click');
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var busy = false;

    Get.dialog<void>(
      StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Change password'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextFormField(
                  controller: currentController,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Current password'),
                  validator: (v) =>
                      (v ?? '').isEmpty ? 'Enter current password' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New password (min 8 characters)',
                  ),
                  validator: (v) => passwordOk(v ?? '')
                      ? null
                      : 'Password must be at least 8 characters',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmController,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Confirm new password'),
                  validator: (v) => v == newController.text
                      ? null
                      : 'Passwords do not match',
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: busy ? null : () => Get.back<void>(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => busy = true);
                      final error = await _auth.changePassword(
                        currentPassword: currentController.text,
                        newPassword: newController.text,
                      );
                      if (error != null) {
                        setDialogState(() => busy = false);
                        _sfx('wrong');
                        _snack('Oops!', error, error: true);
                        return;
                      }
                      Get.back<void>();
                      _sfx('correct');
                      _snack('Done', 'Password changed successfully.');
                    },
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Change'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      currentController.dispose();
      newController.dispose();
      confirmController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text('Profile'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Obx(() {
                final user = _auth.user.value;
                final loggedIn = _auth.isLoggedIn.value && user != null;
                if (loggedIn && !_prefilled) {
                  _nameController.text = user.name;
                  _ageController.text = '${user.age}';
                  _prefilled = true;
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!loggedIn) ...<Widget>[
                      const Icon(
                        Icons.account_circle_outlined,
                        size: 72,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'You are playing as Guest',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Your best scores are saved on this device. '
                        'Create a free account to sync them to the '
                        'online leaderboard.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.ink.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () {
                          _sfx('click');
                          Get.toNamed(AppRoutes.auth);
                        },
                        icon: const Icon(Icons.login),
                        label: const Text('Login / Sign Up'),
                      ),
                    ] else ...<Widget>[
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          user.name.isEmpty
                              ? '?'
                              : user.name.characters.first.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        user.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '+91 ${user.mobile} · ${user.email}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.ink.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Form(
                            key: _editFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const Text(
                                  'Edit profile',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _nameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Name',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                  validator: (v) => isValidName(v ?? '')
                                      ? null
                                      : 'Name must be 2-60 characters',
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _ageController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: <TextInputFormatter>[
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(3),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Age',
                                    prefixIcon: Icon(Icons.cake_outlined),
                                  ),
                                  validator: (v) => isValidAge(v)
                                      ? null
                                      : 'Age must be between 5 and 120',
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton(
                                  onPressed: _saving ? null : _saveProfile,
                                  child: _saving
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text('Save changes'),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _showChangePassword,
                                  icon: const Icon(Icons.lock_outline),
                                  label: const Text('Change password'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: <Widget>[
                        const Text(
                          'My best scores',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Obx(
                          () => Chip(
                            avatar:
                                const Icon(Icons.emoji_events, size: 16),
                            label: Text('Total ${_scores.totalBest}'),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _BestsGrid(scores: _scores),
                    if (loggedIn) ...<Widget>[
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout, color: AppColors.danger),
                        label: const Text(
                          'Logout',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _BestsGrid extends StatelessWidget {
  final ScoreService scores;

  const _BestsGrid({required this.scores});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Touch the observable so the grid rebuilds when bests change.
      final bests = Map<String, int>.of(scores.localBests);
      if (bests.values.every((v) => v <= 0)) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'No scores yet — play any game from the hub to set your first best!',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.4,
        ),
        itemCount: kGames.length,
        itemBuilder: (context, index) {
          final game = kGames[index];
          final best = bests[game.id] ?? 0;
          return Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: <Widget>[
                  Icon(game.icon, color: game.color, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          game.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          best > 0 ? 'Best $best' : 'Not played yet',
                          style: TextStyle(
                            color: best > 0
                                ? AppColors.primary
                                : AppColors.ink.withValues(alpha: 0.5),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }
}
