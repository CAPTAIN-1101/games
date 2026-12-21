import 'package:flutter/material.dart';

enum Accessory { pagri, cap, sunglasses, scarf, jhaadu, specs, bun, starGlasses }

class NetaCharacter {
  final String id;
  final String name;
  final String title;
  final Color primary;
  final Color accent;
  final Color skin;
  final Accessory accessory;
  final String catchphrase;
  final int power; // 1-10
  final int speed; // 1-10
  final int health; // 1-10
  const NetaCharacter({
    required this.id,
    required this.name,
    required this.title,
    required this.primary,
    required this.accent,
    required this.skin,
    required this.accessory,
    required this.catchphrase,
    required this.power,
    required this.speed,
    required this.health,
  });

  /// 3D-render-style sprite artwork (transparent PNG).
  String get spriteAsset => 'assets/characters/$id.png';
  String get actionSpriteAsset => 'assets/characters/${id}_action.png';
  String get headSpriteAsset => 'assets/characters/${id}_head.png';

  /// True 3D model for the gallery viewer (glTF binary).
  String get modelAsset => 'assets/models/$id.glb';
}

/// Fictional satire archetypes. No real persons, parties or symbols.
const List<NetaCharacter> kCharacters = [
  NetaCharacter(id: 'jogi', name: 'Jogi Ji', title: 'The Early Riser', primary: Color(0xFFE4572E), accent: Color(0xFFF2B705), skin: Color(0xFFC68642), accessory: Accessory.pagri, catchphrase: 'Subah 4 baje, sab ready!', power: 8, speed: 6, health: 9),
  NetaCharacter(id: 'harul', name: 'Harul Bhaiya', title: 'The Yatra Walker', primary: Color(0xFF2E7FC2), accent: Color(0xFFFFFFFF), skin: Color(0xFFD9A066), accessory: Accessory.cap, catchphrase: 'Chalo, paidal chalo!', power: 6, speed: 9, health: 7),
  NetaCharacter(id: 'mota', name: 'Mota Bhai', title: 'The Master Planner', primary: Color(0xFF6C4AB0), accent: Color(0xFFF2B705), skin: Color(0xFFB87333), accessory: Accessory.specs, catchphrase: 'Plan ready hai, bas kursi ready karo!', power: 7, speed: 5, health: 8),
  NetaCharacter(id: 'didi', name: 'Didi Express', title: 'The Non-Stop Speaker', primary: Color(0xFF1B7A6B), accent: Color(0xFFFFFFFF), skin: Color(0xFFD9A066), accessory: Accessory.bun, catchphrase: 'Khela hobe... matlab khel hoga!', power: 7, speed: 8, health: 7),
  NetaCharacter(id: 'cyclewala', name: 'Cyclewala Bhaiya', title: 'The Village Tourer', primary: Color(0xFFD7263D), accent: Color(0xFF1B7A6B), skin: Color(0xFF8D5524), accessory: Accessory.scarf, catchphrase: 'Cycle chalao, gaon ghumao!', power: 6, speed: 8, health: 8),
  NetaCharacter(id: 'jhaadu', name: 'Jhaadu Lal', title: 'The Safai Champion', primary: Color(0xFF2FA84F), accent: Color(0xFFFFFFFF), skin: Color(0xFFC68642), accessory: Accessory.jhaadu, catchphrase: 'Safai pehle, kursi baad mein!', power: 6, speed: 7, health: 7),
  NetaCharacter(id: 'anna', name: 'Anna Ji', title: 'The Simple Elder', primary: Color(0xFF8A7B5C), accent: Color(0xFFFFFFFF), skin: Color(0xFFB87333), accessory: Accessory.specs, catchphrase: 'Seedha kaam, saaf kaam.', power: 5, speed: 5, health: 10),
  NetaCharacter(id: 'pradhan', name: 'Pradhan Ji', title: 'The Chai Statesman', primary: Color(0xFF7B1E2B), accent: Color(0xFFF3EAD8), skin: Color(0xFFD9A066), accessory: Accessory.specs, catchphrase: 'Chai piyo, vikas dekho!', power: 8, speed: 6, health: 9),
  NetaCharacter(id: 'thalaiva', name: 'Thalaiva Star', title: 'The Style Icon', primary: Color(0xFF22223B), accent: Color(0xFFF2B705), skin: Color(0xFF8D5524), accessory: Accessory.starGlasses, catchphrase: 'Style ke saath, smile ke saath!', power: 8, speed: 7, health: 8),
];

NetaCharacter characterById(String id) =>
    kCharacters.firstWhere((c) => c.id == id, orElse: () => kCharacters.first);
