import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme/app_theme.dart';
import '../../data/characters.dart';
import '../../data/services/audio_service.dart';
import '../../games/shared/character_sprite.dart';
import '../../shared/widgets/disclaimer_text.dart';

/// Gallery of the 9 fictional netas. Tap a card for the interactive
/// true-3D model viewer, sprite art, stats and play shortcuts.
class CharactersView extends StatelessWidget {
  const CharactersView({super.key});

  void _playVoice(String id) {
    try {
      if (Get.isRegistered<AudioService>()) {
        Get.find<AudioService>().playCharacterVoice(id);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text('Meet the Netas in 3D'),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final columns = width >= 1000
                      ? 5
                      : width >= 640
                          ? 3
                          : 2;
                  return GridView.builder(
                    padding: const EdgeInsets.all(20),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: kCharacters.length,
                    itemBuilder: (context, index) {
                      final character = kCharacters[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            _playVoice(character.id);
                            Get.toNamed('/characters/${character.id}');
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  character.primary.withValues(alpha: 0.20),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                            padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: <Widget>[
                                Expanded(
                                  child: CharacterSprite(
                                    character: character,
                                    height: 170,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  character.name,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  character.title,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: character.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Icon(
                                      Icons.view_in_ar,
                                      size: 14,
                                      color: character.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'View in 3D',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: character.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: DisclaimerText(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
