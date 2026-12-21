import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../../app/config/api_config.dart';
import '../../app/theme/app_theme.dart';
import '../../data/games_catalog.dart';
import '../../data/services/audio_service.dart';
import '../../data/services/score_service.dart';
import '../../shared/widgets/disclaimer_text.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late final TextEditingController _apiController;
  bool _testing = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    _apiController = TextEditingController(text: ApiConfig.baseUrl);
  }

  @override
  void dispose() {
    _apiController.dispose();
    super.dispose();
  }

  AudioService get _audio => Get.find<AudioService>();
  ScoreService get _scores => Get.find<ScoreService>();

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

  Future<void> _saveApiUrl() async {
    final url = _apiController.text.trim();
    if (url.isEmpty ||
        !(url.startsWith('http://') || url.startsWith('https://'))) {
      _snack('Invalid URL', 'API URL must start with http:// or https://',
          error: true);
      return;
    }
    await ApiConfig.setBaseUrl(url);
    _audio.playSfx('correct');
    _snack('Saved', 'API base URL updated to ${ApiConfig.baseUrl}');
  }

  Future<void> _testConnection() async {
    if (_testing) return;
    // Test what is typed, even before saving.
    final base = _apiController.text.trim().replaceAll(RegExp(r'/$'), '');
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final response = await http
          .get(Uri.parse('$base/api/health'))
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        var detail = '';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['status'] != null) {
            detail = ' (${decoded['status']})';
          }
        } catch (_) {}
        setState(() {
          _testOk = true;
          _testResult = 'Connected! Server is healthy$detail.';
        });
        _audio.playSfx('correct');
      } else {
        setState(() {
          _testOk = false;
          _testResult =
              'Server replied with HTTP ${response.statusCode}. Check the URL.';
        });
        _audio.playSfx('wrong');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _testResult =
            'Cannot reach server at $base. Is the backend running? '
            'Guest demo still works offline.';
      });
      _audio.playSfx('wrong');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  void _confirmResetBests() {
    Get.dialog<void>(
      AlertDialog(
        title: const Text('Reset local best scores?'),
        content: const Text(
          'This clears every best score saved on this device. '
          'Scores already synced to your account are not affected.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Get.back<void>(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () async {
              await _scores.resetLocalBests();
              Get.back<void>();
              _audio.playSfx('pop');
              _snack('Done', 'Local best scores cleared.');
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text('Settings'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SectionCard(
                    title: 'Sound',
                    icon: Icons.volume_up_outlined,
                    child: Obx(
                      () => Column(
                        children: <Widget>[
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Mute all sound'),
                            value: _audio.muted.value,
                            onChanged: (_) => _audio.toggleMute(),
                          ),
                          _VolumeSlider(
                            label: 'Music volume',
                            icon: Icons.music_note_outlined,
                            value: _audio.musicVolume.value,
                            enabled: !_audio.muted.value,
                            onChanged: _audio.setMusicVolume,
                          ),
                          _VolumeSlider(
                            label: 'Effects volume',
                            icon: Icons.graphic_eq_outlined,
                            value: _audio.sfxVolume.value,
                            enabled: !_audio.muted.value,
                            onChanged: (value) {
                              _audio.setSfxVolume(value);
                            },
                            onChangeEnd: (_) => _audio.playSfx('click'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Server (optional)',
                    icon: Icons.dns_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'Only needed for accounts and the online '
                          'leaderboard. Guest demo works without a server.',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _apiController,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'API base URL',
                            hintText: 'http://localhost:4000',
                            prefixIcon: Icon(Icons.link_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _saveApiUrl,
                                icon: const Icon(Icons.save_outlined),
                                label: const Text('Save URL'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _testing ? null : _testConnection,
                                icon: _testing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.wifi_tethering),
                                label: const Text('Test connection'),
                              ),
                            ),
                          ],
                        ),
                        if (_testResult != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (_testOk
                                      ? AppColors.secondary
                                      : AppColors.danger)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  _testOk
                                      ? Icons.check_circle_outline
                                      : Icons.error_outline,
                                  color: _testOk
                                      ? AppColors.secondary
                                      : AppColors.danger,
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(_testResult!)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Data',
                    icon: Icons.storage_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Obx(
                          () => Text(
                            'Total of local bests: ${_scores.totalBest} '
                            'across ${_scores.playedGames.length} of '
                            '${kGames.length} games.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _confirmResetBests,
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.danger,
                          ),
                          label: const Text(
                            'Reset local best scores',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Controls help',
                    icon: Icons.sports_esports_outlined,
                    child: Column(
                      children: <Widget>[
                        for (final game in kGames)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(game.icon, size: 18, color: game.color),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: RichText(
                                    text: TextSpan(
                                      style: DefaultTextStyle.of(context).style,
                                      children: <TextSpan>[
                                        TextSpan(
                                          text: '${game.title}: ',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        TextSpan(text: game.controls),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 6),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'General: P or Esc pauses most games. '
                            'Touch controls are shown inside each game.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'About',
                    icon: Icons.info_outline,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Text(
                          'NETA KHEL v1.0.0 — 13 fictional satire mini-games.',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        const DisclaimerText(textAlign: TextAlign.left),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _VolumeSlider extends StatelessWidget {
  final String label;
  final IconData icon;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  const _VolumeSlider({
    required this.label,
    required this.icon,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 20),
        const SizedBox(width: 8),
        SizedBox(width: 110, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(0.0, 1.0),
            onChanged: enabled ? onChanged : null,
            onChangeEnd: enabled ? onChangeEnd : null,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
