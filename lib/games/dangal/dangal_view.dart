import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/dangal/tekken_fighter_painter.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class KursiDangalView extends StatefulWidget {
  const KursiDangalView({super.key});
  @override
  State<KursiDangalView> createState() => _State();
}

enum _Move {
  none,
  jab,
  hook,
  uppercut,
  lowKick,
  roundhouse,
  flyingKick,
  special,
}

class _MoveSpec {
  final String name;
  final double duration;
  final double hitStart;
  final double hitEnd;
  final double range;
  final double damage;
  final double knockX;
  final double launchY;
  final bool isLow;
  final Color color;
  const _MoveSpec({
    required this.name,
    required this.duration,
    required this.hitStart,
    required this.hitEnd,
    required this.range,
    required this.damage,
    required this.knockX,
    required this.launchY,
    required this.color,
    this.isLow = false,
  });
}

const Map<_Move, _MoveSpec> _kMoves = {
  _Move.jab: _MoveSpec(
    name: 'JAB',
    duration: 0.24,
    hitStart: 0.06,
    hitEnd: 0.16,
    range: 0.16,
    damage: 7,
    knockX: 0.025,
    launchY: 0,
    color: Color(0xFFFFE066),
  ),
  _Move.hook: _MoveSpec(
    name: 'CROSS HOOK',
    duration: 0.30,
    hitStart: 0.08,
    hitEnd: 0.20,
    range: 0.175,
    damage: 10,
    knockX: 0.04,
    launchY: 0.08,
    color: Color(0xFFFF9F1C),
  ),
  _Move.uppercut: _MoveSpec(
    name: 'DRAGON UPPERCUT!',
    duration: 0.42,
    hitStart: 0.09,
    hitEnd: 0.24,
    range: 0.185,
    damage: 15,
    knockX: 0.065,
    launchY: 1.05,
    color: Color(0xFFFF4D6D),
  ),
  _Move.lowKick: _MoveSpec(
    name: 'LOW SWEEP',
    duration: 0.32,
    hitStart: 0.08,
    hitEnd: 0.20,
    range: 0.19,
    damage: 9,
    knockX: 0.032,
    launchY: 0.12,
    isLow: true,
    color: Color(0xFF4CC9F0),
  ),
  _Move.roundhouse: _MoveSpec(
    name: 'SPIN KICK!',
    duration: 0.44,
    hitStart: 0.10,
    hitEnd: 0.26,
    range: 0.21,
    damage: 16,
    knockX: 0.095,
    launchY: 0.55,
    color: Color(0xFF2EC4B6),
  ),
  _Move.flyingKick: _MoveSpec(
    name: 'FLYING KICK!',
    duration: 0.42,
    hitStart: 0.07,
    hitEnd: 0.30,
    range: 0.20,
    damage: 14,
    knockX: 0.08,
    launchY: 0.45,
    color: Color(0xFFFFBF69),
  ),
  _Move.special: _MoveSpec(
    name: 'RAGE ART!',
    duration: 0.48,
    hitStart: 0.18,
    hitEnd: 0.28,
    range: 0.0,
    damage: 18,
    knockX: 0.10,
    launchY: 0.72,
    color: Color(0xFFFFD166),
  ),
};

class _Fighter {
  NetaCharacter ch;
  double x, y = 0, vx = 0, vy = 0, hp, trailHp, maxHp;
  double rage = 0; // 0..100
  NetaPose pose = NetaPose.idle;
  _Move move = _Move.none;
  double moveElapsed = 0;
  bool moveHitDone = false;
  int jabStep = 0;
  int kickStep = 0;
  double comboWindow = 0;
  double stunT = 0, flash = 0, blockT = 0, specCd = 0;
  bool blocking = false, moving = false;
  int hitCombo = 0;
  double hitComboT = 0;
  String lastMoveText = '';
  double lastMoveT = 0;

  _Fighter(this.ch, this.x)
      : maxHp = 110 + ch.health * 7.0,
        hp = 110 + ch.health * 7.0,
        trailHp = 110 + ch.health * 7.0;

  bool get inRage => hp / maxHp <= 0.35;
  double get moveProgress {
    if (move == _Move.none) return 0;
    return (moveElapsed / _kMoves[move]!.duration).clamp(0.0, 1.0);
  }

  void reset(double nx) {
    x = nx;
    y = 0;
    vx = 0;
    vy = 0;
    hp = maxHp;
    trailHp = maxHp;
    pose = NetaPose.idle;
    move = _Move.none;
    moveElapsed = 0;
    moveHitDone = false;
    jabStep = 0;
    kickStep = 0;
    comboWindow = 0;
    stunT = 0;
    flash = 0;
    blockT = 0;
    specCd = 0;
    blocking = false;
    moving = false;
    hitCombo = 0;
    hitComboT = 0;
    lastMoveText = '';
    lastMoveT = 0;
  }
}

class _Orb {
  double x, y;
  final int dir;
  final bool fromPlayer;
  final bool superArt;
  final Color color;
  _Orb(this.x, this.y, this.dir, this.fromPlayer, this.color, {this.superArt = false});
}

class _HitPop {
  double x, y, age = 0;
  final String text;
  final Color color;
  final double size;
  _HitPop(this.x, this.y, this.text, this.color, {this.size = 21});
}

class _Spark {
  double x, y, vx, vy, age = 0;
  final double life;
  final Color color;
  final double size;
  _Spark(this.x, this.y, this.vx, this.vy, this.life, this.color, this.size);
}

enum _Phase { select, intro, fight, roundEnd, over }

class _State extends State<KursiDangalView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _last;
  final _focus = FocusNode();
  final _rnd = math.Random();
  int _sel = 0;
  late _Fighter _p, _c;
  _Phase _phase = _Phase.select;
  bool _paused = false, _submitted = false;
  double _t = 0, _timer = 60, _phaseT = 0, _shake = 0, _aiT = 0, _aiMove = 0;
  double _hitStop = 0, _superFlash = 0, _koSlow = 0, _voiceCd = 0;
  int _round = 1, _pWins = 0, _cWins = 0, _score = 0, _best = 0;
  String _banner = '';
  final List<_Orb> _orbs = [];
  final List<_HitPop> _pops = [];
  final List<_Spark> _sparks = [];
  final Set<LogicalKeyboardKey> _held = {};
  bool _touchLeft = false, _touchRight = false, _touchBlock = false;
  double? _dragTargetX;
  double _dragStartY = 0;

  @override
  void initState() {
    super.initState();
    _best = bestFor('kursi_dangal');
    _p = _Fighter(kCharacters[0], 0.25);
    _c = _Fighter(kCharacters[3], 0.75);
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setPaused(bool v) {
    if (_phase == _Phase.over) return;
    setState(() => _paused = v);
    if (v) {
      _ticker.stop();
    } else {
      _last = null;
      if (!_ticker.isActive) _ticker.start();
      _focus.requestFocus();
    }
  }

  void _startMatch() {
    // Prefer Didi vs Jogi (full 5-pose Pixar-3D martial-arts frames) as rival when possible.
    var opp = _sel == 0 ? 3 : (_sel == 3 ? 0 : _rnd.nextInt(kCharacters.length));
    if (opp == _sel) opp = (opp + 1) % kCharacters.length;
    _p = _Fighter(kCharacters[_sel], 0.25);
    _c = _Fighter(kCharacters[opp], 0.75);
    _round = 1;
    _pWins = 0;
    _cWins = 0;
    _score = 0;
    _submitted = false;
    playCharacterSound(_p.ch.id);
    _startRound();
  }

  void _startRound() {
    _p.reset(0.28);
    _c.reset(0.72);
    _orbs.clear();
    _pops.clear();
    _sparks.clear();
    _hitStop = 0;
    _superFlash = 0;
    _koSlow = 0;
    _timer = 60;
    _phase = _Phase.intro;
    _phaseT = 1.45;
    _banner = 'ROUND $_round';
    playSfx('whistle');
    setState(() {});
  }

  void _spawnSparks(double x, double y, Color col, int count, {double power = 1.0}) {
    for (var i = 0; i < count; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final spd = (0.28 + _rnd.nextDouble() * 0.62) * power;
      _sparks.add(_Spark(
        x,
        y,
        math.cos(a) * spd,
        math.sin(a) * spd + 0.18,
        0.26 + _rnd.nextDouble() * 0.28,
        i % 3 == 0 ? Colors.white : col,
        (3.0 + _rnd.nextDouble() * 4.5) * power,
      ));
    }
  }

  void _tick(Duration elapsed) {
    final rawDt = _last == null
        ? 0.016
        : math.min(0.05, (elapsed - _last!).inMicroseconds / 1e6);
    _last = elapsed;
    if (!mounted || _paused) return;

    // Dramatic K.O. slow-motion!
    final dt = _koSlow > 0 ? rawDt * 0.35 : rawDt;
    if (_koSlow > 0) _koSlow = math.max(0, _koSlow - rawDt);
    _t += dt;
    _shake = math.max(0, _shake - rawDt * 2.8);
    _superFlash = math.max(0, _superFlash - rawDt * 1.9);
    _voiceCd = math.max(0, _voiceCd - rawDt);

    for (final p in _pops) {
      p.age += rawDt;
      p.y += 0.16 * rawDt;
    }
    _pops.removeWhere((p) => p.age > 0.85);
    for (final s in _sparks) {
      s.age += dt;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.vy -= 1.5 * dt;
    }
    _sparks.removeWhere((s) => s.age >= s.life);

    // Smooth white damage trail drain (Tekken 7 style!)
    for (final f in [_p, _c]) {
      if (f.trailHp > f.hp) {
        f.trailHp = math.max(f.hp, f.trailHp - rawDt * 34);
      } else {
        f.trailHp = f.hp;
      }
      f.lastMoveT = math.max(0, f.lastMoveT - rawDt);
      if (f.hitComboT > 0) {
        f.hitComboT -= rawDt;
        if (f.hitComboT <= 0) f.hitCombo = 0;
      }
    }

    if (_hitStop > 0) {
      _hitStop -= rawDt;
      setState(() {});
      return;
    }

    if (_phase == _Phase.intro || _phase == _Phase.roundEnd) {
      _phaseT -= rawDt;
      if (_phase == _Phase.intro && _phaseT < 0.55 && _banner != 'FIGHT!') {
        _banner = 'FIGHT!';
        playSfx('whistle');
      }
      if (_phaseT <= 0) {
        if (_phase == _Phase.intro) {
          _phase = _Phase.fight;
          _banner = '';
        } else {
          _nextAfterRound();
        }
      }
    } else if (_phase == _Phase.fight) {
      _stepFight(dt);
    }
    if (mounted) setState(() {});
  }

  void _nextAfterRound() {
    if (_pWins >= 2 || _cWins >= 2) {
      _phase = _Phase.over;
      _banner = '';
      if (_pWins >= 2) {
        _score += 1000;
        _p.pose = NetaPose.win;
        playCharacterSound(_p.ch.id, kind: 'win');
        playSfx('win');
      } else {
        playCharacterSound(_c.ch.id, kind: 'win');
        playSfx('gameover');
      }
      if (!_submitted) {
        _submitted = true;
        submitGameScore('kursi_dangal', _score);
        _best = math.max(_best, _score);
      }
    } else {
      _round++;
      _startRound();
    }
  }

  void _endRound(bool playerWon, String text) {
    if (playerWon) {
      _pWins++;
      _score += 500;
      _p.pose = NetaPose.win;
      _c.pose = NetaPose.hit;
      _c.stunT = 2.0;
    } else {
      _cWins++;
      _c.pose = NetaPose.win;
      _p.pose = NetaPose.hit;
      _p.stunT = 2.0;
    }
    _banner = text;
    _koSlow = text == 'K.O.!' ? 1.1 : 0;
    _phase = _Phase.roundEnd;
    _phaseT = 2.2;
    playSfx('cheer');
  }

  // ---------- Tekken-style combat moves & combos ----------
  void _triggerAttack(_Fighter a, _Fighter d, bool isPlayer, String button) {
    if (_phase != _Phase.fight || a.stunT > 0) return;

    // Allow cancelling into next combo hit during late active/recovery frames
    if (a.move != _Move.none && a.moveProgress < 0.62) return;

    final dir = d.x >= a.x ? 1 : -1;
    _Move nextMove;

    if (button == 'special') {
      final hasRageArt = a.rage >= 100 || a.inRage;
      if (a.specCd > 0 && !hasRageArt) return;
      nextMove = _Move.special;
      a.specCd = 2.4;
      _superFlash = 0.65;
      _hitStop = 0.08;
      if (a.rage >= 100) a.rage = 0;
      a.lastMoveText = a.inRage ? 'RAGE ART!' : 'SPECIAL WAVE!';
      a.lastMoveT = 1.1;
      playCharacterSound(a.ch.id, kind: 'special');
      _voiceCd = 1.8;
    } else if (a.y > 0.08) {
      nextMove = _Move.flyingKick;
      a.vx = dir * 0.42;
      a.lastMoveText = 'FLYING KICK!';
      a.lastMoveT = 0.9;
      if (_voiceCd <= 0 && isPlayer) {
        playCharacterSound(a.ch.id, kind: 'attack');
        _voiceCd = 1.4;
      }
    } else if (button == 'kick') {
      if (a.comboWindow > 0 && a.kickStep == 1) {
        nextMove = _Move.roundhouse;
        a.kickStep = 0;
        a.vx = dir * 0.25;
        if (_voiceCd <= 0 && isPlayer) {
          playCharacterSound(a.ch.id, kind: 'attack');
          _voiceCd = 1.4;
        }
      } else {
        nextMove = _Move.lowKick;
        a.kickStep = 1;
        a.jabStep = 0;
      }
      a.lastMoveText = _kMoves[nextMove]!.name;
      a.lastMoveT = 0.85;
    } else {
      // Punch 3-hit Tekken string: JAB -> CROSS HOOK -> DRAGON UPPERCUT (Launcher!)
      if (a.comboWindow > 0 && a.jabStep == 1) {
        nextMove = _Move.hook;
        a.jabStep = 2;
      } else if (a.comboWindow > 0 && a.jabStep == 2) {
        nextMove = _Move.uppercut;
        a.jabStep = 0;
        a.vx = dir * 0.22;
        if (_voiceCd <= 0 && isPlayer) {
          playCharacterSound(a.ch.id, kind: 'attack');
          _voiceCd = 1.4;
        }
      } else {
        nextMove = _Move.jab;
        a.jabStep = 1;
        a.kickStep = 0;
      }
      a.lastMoveText = _kMoves[nextMove]!.name;
      a.lastMoveT = 0.85;
    }

    a.move = nextMove;
    a.moveElapsed = 0;
    a.moveHitDone = false;
    a.comboWindow = 0.65;
    a.blocking = false;
    a.pose = (nextMove == _Move.lowKick || nextMove == _Move.roundhouse || nextMove == _Move.flyingKick)
        ? NetaPose.kick
        : NetaPose.punch;
    playSfx(nextMove == _Move.special
        ? 'whoosh'
        : (a.pose == NetaPose.kick ? 'kick' : 'punch'));
  }

  void _checkMoveHit(_Fighter a, _Fighter d, bool isPlayer) {
    final m = a.move;
    if (m == _Move.none || a.moveHitDone) return;
    final spec = _kMoves[m]!;
    if (a.moveElapsed < spec.hitStart || a.moveElapsed > spec.hitEnd) return;
    final dir = d.x >= a.x ? 1 : -1;

    if (m == _Move.special) {
      a.moveHitDone = true;
      _orbs.add(_Orb(
        a.x + dir * 0.08,
        a.y + 0.16,
        dir,
        isPlayer,
        a.inRage ? const Color(0xFFFF4D6D) : (a.ch.accent == Colors.white ? a.ch.primary : a.ch.accent),
        superArt: a.inRage,
      ));
      playSfx('whoosh');
      return;
    }

    final dist = (d.x - a.x).abs();
    final heightOk = (d.y - a.y).abs() < 0.28;
    if (dist <= spec.range && heightOk) {
      a.moveHitDone = true;
      final isCounter = d.move != _Move.none && !d.moveHitDone;
      final rageMult = a.inRage ? 1.35 : 1.0;
      final counterMult = isCounter ? 1.25 : 1.0;
      final dmg = (spec.damage + a.ch.power * 0.65) * rageMult * counterMult;
      _damage(a, d, isPlayer, dmg, dir,
          knockX: spec.knockX,
          launchY: spec.launchY,
          isLow: spec.isLow,
          isCounter: isCounter,
          fxColor: spec.color);
    }
  }

  void _damage(
    _Fighter a,
    _Fighter d,
    bool fromPlayer,
    double base,
    int dir, {
    double knockX = 0.04,
    double launchY = 0,
    bool isLow = false,
    bool isCounter = false,
    Color fxColor = AppColors.accent,
  }) {
    var dmg = base;
    // Low sweeps break standing high guard!
    final guarded = d.blocking && d.y == 0 && !isLow;
    if (guarded) {
      dmg *= 0.16;
      d.pose = NetaPose.block;
      d.stunT = 0.16;
      d.vx = dir * knockX * 1.4;
      playSfx('block');
      _pops.add(_HitPop(d.x, d.y + 0.34, 'GUARD!', const Color(0xFF4CC9F0)));
      _spawnSparks((a.x + d.x) / 2, d.y + 0.20, const Color(0xFF4CC9F0), 10);
    } else {
      d.pose = NetaPose.hit;
      d.move = _Move.none;
      d.stunT = launchY > 0.4 ? 0.52 : 0.28;
      d.vx = dir * knockX * 2.8;
      if (launchY > 0) {
        d.vy = math.max(d.vy, launchY);
      }
      a.hitCombo++;
      a.hitComboT = 1.6;
      playSfx('hit');
      _hitStop = (launchY > 0.4 || isCounter) ? 0.085 : 0.048;
      final label = isCounter
          ? 'COUNTER! -${dmg.round()}'
          : (launchY > 0.7 ? 'LAUNCH! -${dmg.round()}' : '-${dmg.round()}');
      _pops.add(_HitPop(
        d.x + ((_rnd.nextDouble() - 0.5) * 0.08) + dir * 0.04,
        d.y + 0.34 + (a.hitCombo % 3) * 0.06,
        label,
        isCounter ? const Color(0xFFFF4D6D) : fxColor,
        size: (launchY > 0.4 || isCounter) ? 25 : 21,
      ));
      _spawnSparks((a.x + d.x) / 2, d.y + 0.22, fxColor,
          launchY > 0.4 ? 22 : 14, power: launchY > 0.4 ? 1.35 : 1.0);
    }

    a.rage = math.min(100, a.rage + (guarded ? 4 : 10));
    d.rage = math.min(100, d.rage + (guarded ? 3 : 14));
    d.hp = math.max(0, d.hp - dmg);
    d.flash = 0.24;
    _shake = math.min(1.0, _shake + (launchY > 0.4 ? 0.9 : 0.52));
    if (fromPlayer) _score += (dmg * 12).round() + a.hitCombo * 25;

    if (d.hp <= 0 && _phase == _Phase.fight) {
      _spawnSparks(d.x, d.y + 0.24, AppColors.accent, 34, power: 1.6);
      _endRound(fromPlayer, 'K.O.!');
    }
  }

  void _jump(_Fighter f) {
    if (_phase != _Phase.fight || f.y > 0 || f.stunT > 0) return;
    f.vy = 1.24;
    f.move = _Move.none;
    f.pose = NetaPose.jump;
    playSfx('jump');
  }

  void _stepFight(double dt) {
    _timer -= dt;
    if (_timer <= 0) {
      _timer = 0;
      _endRound(_p.hp >= _c.hp, 'TIME UP!');
      return;
    }

    // Player input (keyboard, buttons, OR direct drag on arena)
    var left = _touchLeft || _held.contains(LogicalKeyboardKey.keyA) || _held.contains(LogicalKeyboardKey.arrowLeft);
    var right = _touchRight || _held.contains(LogicalKeyboardKey.keyD) || _held.contains(LogicalKeyboardKey.arrowRight);
    if (_dragTargetX != null && !left && !right) {
      if (_dragTargetX! < _p.x - 0.03) left = true;
      if (_dragTargetX! > _p.x + 0.03) right = true;
    }
    final back = _c.x > _p.x ? left : right;
    _p.blocking = _touchBlock || _held.contains(LogicalKeyboardKey.keyS) || (back && _p.move == _Move.none && _c.move != _Move.none);

    final speed = 0.36 + _p.ch.speed * 0.013;
    _p.moving = false;
    if (!_p.blocking && _p.move == _Move.none && _p.stunT <= 0) {
      if (left) {
        _p.x -= speed * dt;
        _p.moving = true;
      }
      if (right) {
        _p.x += speed * dt;
        _p.moving = true;
      }
    }

    // CPU AI — uses real combos, guards, sweeps, and Rage Art!
    _aiT -= dt;
    final diff = 0.72 + _round * 0.25;
    if (_aiT <= 0) {
      _aiT = math.max(0.14, 0.34 / diff);
      final dist = (_p.x - _c.x).abs();
      final r = _rnd.nextDouble();
      _c.blocking = false;
      _aiMove = 0;
      if (_p.move != _Move.none && dist < 0.22 && r < 0.28 * diff) {
        _c.blocking = true;
        _c.blockT = 0.36;
      } else if (dist > 0.19) {
        _aiMove = _p.x > _c.x ? 1 : -1;
        if (dist > 0.38 && r < 0.18 * diff && (_c.specCd <= 0 || _c.inRage)) {
          _triggerAttack(_c, _p, false, 'special');
        }
        if (r > 0.90) _jump(_c);
      } else if (r < 0.65 * diff) {
        _triggerAttack(_c, _p, false, _rnd.nextBool() ? 'punch' : 'kick');
      } else if (r < 0.80) {
        _aiMove = _p.x > _c.x ? -1 : 1;
      } else {
        _c.blocking = true;
        _c.blockT = 0.38;
      }
    }
    if (_c.blockT > 0) {
      _c.blockT -= dt;
      _c.blocking = true;
    }
    _c.moving = false;
    if (!_c.blocking && _c.move == _Move.none && _c.stunT <= 0 && _aiMove != 0) {
      _c.x += _aiMove * (0.31 + _c.ch.speed * 0.011) * dt;
      _c.moving = true;
    }

    // Step moves, physics, combos, and active hitboxes
    for (final f in [_p, _c]) {
      f.x += f.vx * dt;
      f.vx *= math.max(0, 1 - dt * 8.5);
      if (f.y > 0 || f.vy > 0) {
        f.y += f.vy * dt;
        f.vy -= 3.1 * dt;
        if (f.y <= 0) {
          f.y = 0;
          f.vy = 0;
          if (f.stunT > 0.1) _spawnSparks(f.x, 0.02, Colors.white, 7, power: 0.7);
        }
      }
      f.stunT = math.max(0, f.stunT - dt);
      f.comboWindow = math.max(0, f.comboWindow - dt);
      if (f.comboWindow <= 0) {
        f.jabStep = 0;
        f.kickStep = 0;
      }
      f.specCd = math.max(0, f.specCd - dt);
      f.flash = math.max(0, f.flash - dt);
      f.x = f.x.clamp(0.08, 0.92);

      if (f.move != _Move.none) {
        f.moveElapsed += dt;
        if (f.moveElapsed >= _kMoves[f.move]!.duration) {
          f.move = _Move.none;
          f.moveElapsed = 0;
        }
      }

      if (f.stunT <= 0 && f.move == _Move.none) {
        f.pose = f.blocking
            ? NetaPose.block
            : f.y > 0
                ? NetaPose.jump
                : f.moving
                    ? NetaPose.run
                    : NetaPose.idle;
      }
    }

    _checkMoveHit(_p, _c, true);
    _checkMoveHit(_c, _p, false);

    // Keep fighters from overlapping
    if ((_p.x - _c.x).abs() < 0.095 && (_p.y - _c.y).abs() < 0.22) {
      final push = (0.095 - (_p.x - _c.x).abs()) / 2 * (_p.x < _c.x ? -1 : 1);
      _p.x = (_p.x + push).clamp(0.08, 0.92);
      _c.x = (_c.x - push).clamp(0.08, 0.92);
    }

    // Projectiles (Special Wave / Rage Art)
    for (final o in List.of(_orbs)) {
      o.x += o.dir * (o.superArt ? 1.15 : 0.88) * dt;
      final target = o.fromPlayer ? _c : _p;
      final attacker = o.fromPlayer ? _p : _c;
      if ((o.x - target.x).abs() < 0.06 && (o.y - (target.y + 0.16)).abs() < 0.24) {
        _damage(
          attacker,
          target,
          o.fromPlayer,
          (o.superArt ? 24 : 14) + attacker.ch.power * 0.8,
          o.dir,
          knockX: o.superArt ? 0.12 : 0.06,
          launchY: o.superArt ? 0.92 : 0.35,
          fxColor: o.color,
        );
        _orbs.remove(o);
      } else if (o.x < -0.06 || o.x > 1.06) {
        _orbs.remove(o);
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (e is KeyDownEvent) {
      _held.add(k);
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        _setPaused(!_paused);
      } else if (_phase == _Phase.fight && !_paused) {
        if (k == LogicalKeyboardKey.keyW || k == LogicalKeyboardKey.arrowUp) _jump(_p);
        if (k == LogicalKeyboardKey.keyJ) _triggerAttack(_p, _c, true, 'punch');
        if (k == LogicalKeyboardKey.keyK) _triggerAttack(_p, _c, true, 'kick');
        if (k == LogicalKeyboardKey.keyL) _triggerAttack(_p, _c, true, 'special');
      } else if (_phase == _Phase.select && (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space)) {
        _startMatch();
      }
    } else if (e is KeyUpEvent) {
      _held.remove(k);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Kursi Dangal',
      onPause: _phase == _Phase.select ? null : () => _setPaused(true),
      onRestart: _phase == _Phase.select ? null : _startMatch,
      hud: [
        HudChip(icon: Icons.star, label: '$_score'),
        HudChip(icon: Icons.emoji_events, label: 'Best $_best', color: Colors.white),
      ],
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Column(
          children: [
            _tekkenHud(),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRect(
                      child: LayoutBuilder(
                        builder: (context, cons) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (d) {
                            if (_phase != _Phase.fight || _paused) return;
                            _dragTargetX = (d.localPosition.dx / cons.maxWidth).clamp(0.08, 0.92);
                            _dragStartY = d.localPosition.dy;
                          },
                          onPanUpdate: (d) {
                            if (_phase != _Phase.fight || _paused) return;
                            _dragTargetX = (d.localPosition.dx / cons.maxWidth).clamp(0.08, 0.92);
                            if (_dragStartY - d.localPosition.dy > 48) {
                              _jump(_p);
                              _dragStartY = d.localPosition.dy;
                            }
                          },
                          onPanEnd: (_) => _dragTargetX = null,
                          onPanCancel: () => _dragTargetX = null,
                          onTapDown: (_) {
                            if (_phase != _Phase.fight || _paused) return;
                            _triggerAttack(_p, _c, true, 'punch');
                          },
                          child: CustomPaint(
                            painter: _ArenaPainter(
                              p: _p,
                              c: _c,
                              orbs: _orbs,
                              pops: _pops,
                              sparks: _sparks,
                              t: _t,
                              shake: _shake,
                              superFlash: _superFlash,
                              fighting: _phase == _Phase.fight || _phase == _Phase.roundEnd,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Tekken-style combo callouts (left = player, right = CPU)
                  if (_p.hitCombo >= 2)
                    Positioned(
                      left: 16,
                      top: 22,
                      child: _comboBadge('${_p.hitCombo} HIT COMBO!', AppColors.accent),
                    ),
                  if (_c.hitCombo >= 2)
                    Positioned(
                      right: 16,
                      top: 22,
                      child: _comboBadge('${_c.hitCombo} HIT COMBO!', const Color(0xFFFF4D6D)),
                    ),
                  if (_p.lastMoveT > 0 && _phase == _Phase.fight)
                    Positioned(
                      left: 16,
                      top: _p.hitCombo >= 2 ? 64 : 22,
                      child: _moveBadge(_p.lastMoveText, _p.inRage ? const Color(0xFFFF4D6D) : AppColors.primary),
                    ),
                  if (_c.lastMoveT > 0 && _phase == _Phase.fight)
                    Positioned(
                      right: 16,
                      top: _c.hitCombo >= 2 ? 64 : 22,
                      child: _moveBadge(_c.lastMoveText, AppColors.ink),
                    ),
                  if (_banner.isNotEmpty)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.accent, width: 2.5),
                        ),
                        child: Text(
                          _banner,
                          style: const TextStyle(
                            fontSize: 50,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: AppColors.accent,
                            shadows: [Shadow(color: AppColors.ink, offset: Offset(3, 3))],
                          ),
                        ),
                      ),
                    ),
                  if (_phase == _Phase.select) _selectOverlay(),
                  if (_paused)
                    PauseOverlay(
                      onResume: () => _setPaused(false),
                      onRestart: () {
                        _setPaused(false);
                        _startMatch();
                      },
                    ),
                  if (_phase == _Phase.over)
                    GameOverPanel(
                      title: _pWins >= 2 ? 'Kursi Jeet Gaye! 🏆' : 'Kursi Gayi Haath Se!',
                      score: _score,
                      best: _best,
                      subtitle: '${_p.ch.name} $_pWins — $_cWins ${_c.ch.name}',
                      onRestart: () => setState(() => _phase = _Phase.select),
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 3),
              child: Text(
                'COMBOS:  J → J → J (Uppercut Launch)  ·  K → K (Spin Kick)  ·  Jump + K (Flying Kick)  ·  L (Rage Art!)',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
            ),
            _touchBar(),
          ],
        ),
      ),
    );
  }

  Widget _comboBadge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color, width: 2),
        ),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 15)),
      );

  Widget _moveBadge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11.5, letterSpacing: 0.5)),
      );

  Widget _tekkenHud() {
    Widget side(_Fighter f, bool flip) {
      final frac = (f.hp / f.maxHp).clamp(0.0, 1.0);
      final trailFrac = (f.trailHp / f.maxHp).clamp(0.0, 1.0);
      final wins = flip ? _cWins : _pWins;
      final hpColor = f.inRage ? const Color(0xFFFF2A54) : (flip ? const Color(0xFFE63946) : const Color(0xFF00B894));
      final avatar = NetaAvatar(character: f.ch, size: 38);
      final bars = Expanded(
        child: Column(
          crossAxisAlignment: flip ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: flip ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: [
                if (!flip) ...[
                  Text(f.ch.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5)),
                  const SizedBox(width: 6),
                ],
                for (var i = 0; i < 2; i++)
                  Icon(
                    Icons.diamond,
                    size: 14,
                    color: i < wins ? AppColors.accent : Colors.black26,
                  ),
                if (flip) ...[
                  const SizedBox(width: 6),
                  Text(f.ch.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5)),
                ],
              ],
            ),
            const SizedBox(height: 2),
            // Tekken 7-style HP bar with delayed white damage trail!
            Container(
              height: 18,
              decoration: BoxDecoration(
                color: const Color(0xFF1F1633),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: f.inRage ? const Color(0xFFFF4D6D) : AppColors.accent, width: 1.8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Align(
                    alignment: flip ? Alignment.centerRight : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: trailFrac,
                      child: Container(color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ),
                  Align(
                    alignment: flip ? Alignment.centerRight : Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: f.inRage
                                ? const [Color(0xFFFF0044), Color(0xFFFF8800)]
                                : [hpColor, Color.lerp(hpColor, Colors.white, 0.25)!],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            // Rage meter
            Container(
              height: 5,
              width: 120,
              decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(3)),
              alignment: flip ? Alignment.centerRight : Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (f.rage / 100).clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: f.inRage ? const Color(0xFFFF2A54) : AppColors.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      return Expanded(
        child: Row(
          children: flip ? [bars, const SizedBox(width: 6), avatar] : [avatar, const SizedBox(width: 6), bars],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 6),
      color: const Color(0xFFF3E7D3),
      child: Row(
        children: [
          side(_p, false),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2B1B4D), Color(0xFF140D26)]),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.accent, width: 2),
            ),
            child: Text(
              '${_timer.ceil()}',
              style: const TextStyle(color: AppColors.accent, fontSize: 21, fontWeight: FontWeight.w900),
            ),
          ),
          side(_c, true),
        ],
      ),
    );
  }

  Widget _selectOverlay() {
    final ch = kCharacters[_sel];
    return Positioned.fill(
      child: Container(
        color: AppColors.ink.withValues(alpha: 0.45),
        child: Center(
          child: SingleChildScrollView(
            child: Card(
              margin: const EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Apna Fighter Chuno!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        for (var i = 0; i < kCharacters.length; i++)
                          GestureDetector(
                            onTap: () {
                              playCharacterSound(kCharacters[i].id);
                              setState(() {
                                _sel = i;
                                _p = _Fighter(kCharacters[i], 0.28);
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: i == _sel ? AppColors.primary : Colors.transparent, width: 3),
                              ),
                              child: NetaAvatar(character: kCharacters[i], size: 58),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('${ch.name} — ${ch.title}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    Text('“${ch.catchphrase}”', style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.black54)),
                    Text('Power ${ch.power} · Speed ${ch.speed} · Health ${ch.health}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text(
                      'J→J→J Jab, Cross Hook, Dragon Uppercut (Launch!)\nK→K Low Sweep, Spinning Roundhouse Kick · W+K Flying Kick\nL Special Wave / RAGE ART! · S Block',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54, fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _startMatch,
                      icon: const Icon(Icons.sports_martial_arts),
                      label: const Text('FIGHT!'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _touchBar() {
    Widget btn(IconData icon, String label,
        {VoidCallback? onTap, void Function(bool)? onHold, Color? color, bool glow = false}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: GestureDetector(
            onTapDown: (_) {
              onHold?.call(true);
              onTap?.call();
            },
            onTapUp: (_) => onHold?.call(false),
            onTapCancel: () => onHold?.call(false),
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                color: (color ?? AppColors.ink).withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(14),
                border: glow ? Border.all(color: AppColors.accent, width: 2.5) : null,
                boxShadow: glow
                    ? [BoxShadow(color: const Color(0xFFFF4D6D).withValues(alpha: 0.65), blurRadius: 10)]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 20),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(label,
                          maxLines: 1,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final fighting = _phase == _Phase.fight && !_paused;
    final rageReady = _p.inRage || _p.rage >= 100;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
      child: Row(
        children: [
          btn(Icons.arrow_left, 'LEFT', onHold: (v) => _touchLeft = v),
          btn(Icons.arrow_right, 'RIGHT', onHold: (v) => _touchRight = v),
          btn(Icons.arrow_upward, 'JUMP', onTap: fighting ? () => _jump(_p) : null),
          btn(Icons.sports_martial_arts, 'PUNCH (J)',
              color: AppColors.primary,
              onTap: fighting ? () => _triggerAttack(_p, _c, true, 'punch') : null),
          btn(Icons.directions_run, 'KICK (K)',
              color: AppColors.secondary,
              onTap: fighting ? () => _triggerAttack(_p, _c, true, 'kick') : null),
          btn(Icons.shield, 'GUARD (S)', onHold: (v) => _touchBlock = v),
          btn(Icons.local_fire_department, rageReady ? 'RAGE ART!' : 'SPECIAL',
              color: rageReady ? const Color(0xFFD7263D) : const Color(0xFFB8860B),
              glow: rageReady,
              onTap: fighting ? () => _triggerAttack(_p, _c, true, 'special') : null),
        ],
      ),
    );
  }
}

class _ArenaPainter extends CustomPainter {
  final _Fighter p, c;
  final List<_Orb> orbs;
  final List<_HitPop> pops;
  final List<_Spark> sparks;
  final double t, shake, superFlash;
  final bool fighting;
  const _ArenaPainter({
    required this.p,
    required this.c,
    required this.orbs,
    required this.pops,
    required this.sparks,
    required this.t,
    required this.shake,
    required this.superFlash,
    required this.fighting,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();

    // Dynamic Tekken 7 camera zoom & tracking midpoint!
    final dist = (p.x - c.x).abs();
    final zoom = fighting ? (1.16 - dist * 0.24).clamp(1.0, 1.15) : 1.0;
    final camMidX = fighting ? ((p.x + c.x) / 2).clamp(0.32, 0.68) : 0.5;
    canvas.translate(w / 2, h * 0.62);
    canvas.scale(zoom, zoom);
    canvas.translate(-w * camMidX, -h * 0.62);

    if (shake > 0) {
      canvas.translate(math.sin(t * 72) * shake * 9, math.cos(t * 64) * shake * 5);
    }

    // Dramatic dusk arena sky
    canvas.drawRect(
      Rect.fromLTWH(-w * 0.2, -h * 0.2, w * 1.4, h * 1.4),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF140B29), Color(0xFF561D4C), Color(0xFFCC4525)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    // Gently sweeping stadium spotlights
    for (var si = 0; si < 2; si++) {
      final fx = si == 0 ? 0.16 : 0.84;
      final sway = math.sin(t * 1.1 + si * 2.1) * 0.09;
      final path = Path()
        ..moveTo(w * fx, 0)
        ..lineTo(w * (fx + sway - 0.19), h * 0.86)
        ..lineTo(w * (fx + sway + 0.19), h * 0.86)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            colors: [const Color(0xFFFFF0C2).withValues(alpha: 0.24), Colors.transparent],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Rect.fromLTWH(0, 0, w, h * 0.86)),
      );
    }

    // Tiered stadium crowd silhouettes with cheering light sticks (Tekken 7 tournament vibe!)
    const cols = [AppColors.primary, AppColors.accent, AppColors.secondary, Color(0xFF2E7FC2)];
    final groundY = h * 0.86;
    canvas.drawRect(
      Rect.fromLTWH(-w * 0.2, h * 0.52, w * 1.4, groundY - h * 0.52),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1A0D2E), Color(0xFF2A143F)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, h * 0.52, w, groundY - h * 0.52)),
    );
    final rnd = math.Random(7);
    for (var row = 0; row < 4; row++) {
      final rowY = h * (0.58 + row * 0.068);
      final silCol = Color.lerp(const Color(0xFF140924), const Color(0xFF3A1D52), row / 4.0)!;
      for (var i = 0; i < 38; i++) {
        final sx = -w * 0.1 + i * (w * 1.2 / 37) + rnd.nextDouble() * 8;
        final bob = math.sin(t * 6.5 + i * 1.3 + row).abs() * (3.0 + row * 1.0);
        // head + shoulders silhouette
        canvas.drawCircle(Offset(sx, rowY - bob), 7.5 + row * 1.2, Paint()..color = silCol);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(sx, rowY + 13 - bob), width: 22 + row * 3, height: 18),
          Paint()..color = silCol,
        );
        // occasional cheering light glow
        if ((i + row * 3) % 7 == 0) {
          canvas.drawCircle(
            Offset(sx + 6, rowY - 11 - bob),
            3.2,
            Paint()..color = cols[(i + row) % cols.length].withValues(alpha: 0.72),
          );
        }
      }
    }

    // Ornate royal golden kursi (throne) centre-back
    final cx = w / 2;
    final chairW = math.min(w * 0.18, 170.0);
    final chairH = h * 0.44;
    canvas.drawCircle(
      Offset(cx, groundY - chairH * 0.52),
      chairW * 0.95,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.accent.withValues(alpha: 0.28 + 0.06 * math.sin(t * 2.6)), Colors.transparent],
        ).createShader(Rect.fromCircle(center: Offset(cx, groundY - chairH * 0.52), radius: chairW * 0.95)),
    );
    final backRect = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(cx, groundY - chairH * 0.56), width: chairW, height: chairH * 0.82),
      topLeft: Radius.circular(chairW * 0.45),
      topRight: Radius.circular(chairW * 0.45),
      bottomLeft: const Radius.circular(10),
      bottomRight: const Radius.circular(10),
    );
    canvas.drawRRect(
      backRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFE57F), Color(0xFFD99A00), Color(0xFF9C6600)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(backRect.outerRect),
    );
    final cushionRect = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(cx, groundY - chairH * 0.56), width: chairW * 0.78, height: chairH * 0.68),
      topLeft: Radius.circular(chairW * 0.35),
      topRight: Radius.circular(chairW * 0.35),
      bottomLeft: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
    );
    canvas.drawRRect(
      cushionRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB71C1C), Color(0xFF6A0F1A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(cushionRect.outerRect),
    );
    final seatRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, groundY - h * 0.11), width: chairW * 1.18, height: h * 0.065),
      const Radius.circular(10),
    );
    canvas.drawRRect(seatRect, Paint()..color = const Color(0xFF8E1B1B));
    canvas.drawRRect(seatRect, Paint()..color = const Color(0xFFFFD54F)..style = PaintingStyle.stroke..strokeWidth = 4);
    for (final side in [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + side * chairW * 0.56, groundY - h * 0.20), width: 14, height: h * 0.16),
          const Radius.circular(7),
        ),
        Paint()..color = const Color(0xFFD99A00),
      );
      canvas.drawRect(Rect.fromLTWH(cx + side * chairW * 0.44 - 7, groundY - h * 0.08, 14, h * 0.08),
          Paint()..color = const Color(0xFFB37B00));
    }
    final crownY = backRect.top - 4;
    final crown = Path()
      ..moveTo(cx - 20, crownY + 4)
      ..lineTo(cx - 24, crownY - 14)
      ..lineTo(cx - 9, crownY - 4)
      ..lineTo(cx, crownY - 22)
      ..lineTo(cx + 9, crownY - 4)
      ..lineTo(cx + 24, crownY - 14)
      ..lineTo(cx + 20, crownY + 4)
      ..close();
    canvas.drawPath(crown, Paint()..color = const Color(0xFFFFD54F));

    // Swaying rally bunting
    for (var i = 0; i < 18; i++) {
      final x = w * i / 17;
      final sag = math.sin(i / 17 * math.pi) * 16 + math.sin(t * 2.2 + i * 0.5) * 2.5;
      final tri = Path()
        ..moveTo(x - 13, 8 + sag)
        ..lineTo(x + 13, 8 + sag)
        ..lineTo(x, 32 + sag)
        ..close();
      canvas.drawPath(tri, Paint()..color = cols[i % cols.length]);
    }

    // Polished wooden tournament stage floor
    canvas.drawRect(
      Rect.fromLTWH(-w * 0.2, groundY, w * 1.4, h * 0.4),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6B3E26), Color(0xFF341C0F)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, groundY, w, h - groundY)),
    );
    canvas.drawRect(Rect.fromLTWH(-w * 0.2, groundY, w * 1.4, 7), Paint()..color = AppColors.accent);
    for (var i = 0; i < 11; i++) {
      canvas.drawLine(Offset(w * i / 10, groundY + 7), Offset(w * i / 10 - 28, h),
          Paint()..color = Colors.black.withValues(alpha: 0.25)..strokeWidth = 2.5);
    }

    // Rage Art cinematic vignette darkening behind fighters
    if (superFlash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-w * 0.2, -h * 0.2, w * 1.4, h * 1.4),
        Paint()..color = Colors.black.withValues(alpha: superFlash * 0.58),
      );
    }

    // Draw both fighters with full Tekken-style move articulation & strike arcs!
    _drawTekkenFighter(canvas, c, c.x > p.x ? false : true, w, h, groundY);
    _drawTekkenFighter(canvas, p, p.x <= c.x, w, h, groundY);

    // Special energy orbs / Rage Art Chakra waves
    for (final o in orbs) {
      final ctr = Offset(o.x * w, groundY - o.y * h * 0.55 - h * 0.18);
      final rad = o.superArt ? 26.0 : 16.0;
      for (var ti = 1; ti <= 5; ti++) {
        canvas.drawCircle(
          ctr - Offset(o.dir * ti * 13.0, 0),
          (rad - ti * 2.5).clamp(2.0, rad),
          Paint()..color = o.color.withValues(alpha: 0.36 - ti * 0.06),
        );
      }
      canvas.drawCircle(ctr, rad * 1.45, Paint()..color = o.color.withValues(alpha: 0.34));
      canvas.drawCircle(ctr, rad, Paint()..color = o.color);
      canvas.drawCircle(ctr, rad * 0.45, Paint()..color = Colors.white);
    }

    // Impact sparks
    for (final s in sparks) {
      final a = (1 - s.age / s.life).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(s.x * w, groundY - s.y * h * 0.55 - h * 0.06),
        s.size * a,
        Paint()..color = s.color.withValues(alpha: a),
      );
    }

    // Floating damage & counter popups
    for (final pop in pops) {
      final a = (1 - pop.age / 0.85).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: pop.text,
          style: TextStyle(
            fontSize: pop.size,
            fontWeight: FontWeight.w900,
            color: pop.color.withValues(alpha: a),
            shadows: [Shadow(color: Colors.black.withValues(alpha: a), offset: const Offset(2.5, 2.5))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pop.x * w - tp.width / 2, groundY - pop.y * h * 0.55 - h * 0.22));
    }

    canvas.restore();
  }

  void _drawTekkenFighter(
      Canvas canvas, _Fighter f, bool facingRight, double w, double h, double groundY) {
    final fh = math.min(h * 0.54, 240.0);
    final fw = fh * 0.74;
    final dir = facingRight ? 1.0 : -1.0;
    final baseY = groundY - f.y * h * 0.55;
    final centerX = f.x * w;

    // Ground shadow scales with air height
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, groundY + 8),
        width: fw * 0.88 * (1 - f.y * 0.48).clamp(0.35, 1.0),
        height: 13,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.38),
    );

    // Pulsing Rage Mode aura when HP <= 35%
    if (f.inRage) {
      final pulse = 0.26 + 0.14 * math.sin(t * 14).abs();
      canvas.drawOval(
        Rect.fromCenter(center: Offset(centerX, baseY - fh * 0.48), width: fw * 1.25, height: fh * 1.06),
        Paint()
          ..shader = RadialGradient(
            colors: [const Color(0xFFFF2A54).withValues(alpha: pulse), Colors.transparent],
          ).createShader(Rect.fromCenter(center: Offset(centerX, baseY - fh * 0.48), width: fw * 1.25, height: fh * 1.06)),
      );
    }

    // Draw fully articulated human fighter — ZERO whole-body rolling/cartwheeling!
    final dangalMove = switch (f.move) {
      _Move.jab => DangalMove.jab,
      _Move.hook => DangalMove.hook,
      _Move.uppercut => DangalMove.uppercut,
      _Move.lowKick => DangalMove.lowKick,
      _Move.roundhouse => DangalMove.roundhouse,
      _Move.flyingKick => DangalMove.flyingKick,
      _Move.special => DangalMove.special,
      _Move.none => DangalMove.none,
    };
    final mp = f.moveProgress;
    paintTekkenHumanFighter(
      canvas: canvas,
      ch: f.ch,
      footCenter: Offset(centerX, baseY),
      height: fh * 1.05,
      facingRight: facingRight,
      t: t,
      move: dangalMove,
      moveProgress: mp,
      moving: f.moving,
      blocking: f.blocking,
      airborne: f.y > 0.04,
      hurt: f.pose == NetaPose.hit && f.stunT > 0,
      won: f.pose == NetaPose.win,
    );

    // Keep real Pixar-3D fighting sprites clean — only a crisp tiny flash on active frames
    if (f.move != _Move.none && mp >= 0.24 && mp <= 0.56) {
      final spec = _kMoves[f.move]!;
      final alpha = ((1.0 - (mp - 0.24) / 0.32) * 0.48).clamp(0.0, 0.48);
      final arcColor = spec.color.withValues(alpha: alpha);
      final u = fh * 1.05 / 100.0;
      if (f.move == _Move.special) {
        canvas.drawCircle(
          Offset(centerX + dir * 48 * u, baseY - 62 * u),
          22 + mp * 26,
          Paint()..color = arcColor..style = PaintingStyle.stroke..strokeWidth = 5,
        );
      } else if (f.move == _Move.uppercut) {
        final path = Path()
          ..moveTo(centerX + dir * 24 * u, baseY - 38 * u)
          ..quadraticBezierTo(centerX + dir * 44 * u, baseY - 72 * u, centerX + dir * 28 * u, baseY - 114 * u);
        canvas.drawPath(path,
            Paint()..color = arcColor..style = PaintingStyle.stroke..strokeWidth = 5..strokeCap = StrokeCap.round);
      }
    }

    // Crisp Tekken 7 electric impact flash instead of covering the whole fighter in a milky blob
    if (f.flash > 0) {
      final impactX = centerX - dir * fw * 0.14;
      final impactY = baseY - fh * 0.58;
      final fAlpha = (f.flash * 3.8).clamp(0.0, 1.0);
      final ray = Paint()
        ..color = const Color(0xFFFFE066).withValues(alpha: fAlpha)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + t * 5;
        final len = i.isEven ? 34.0 : 20.0;
        canvas.drawLine(
          Offset(impactX + math.cos(a) * 8, impactY + math.sin(a) * 8),
          Offset(impactX + math.cos(a) * len, impactY + math.sin(a) * len),
          ray,
        );
      }
      canvas.drawCircle(
        Offset(impactX, impactY),
        9,
        Paint()..color = Colors.white.withValues(alpha: fAlpha),
      );
    }

    // Special cooldown pip above fighter
    if (f.specCd > 0 && !f.inRage) {
      const bw = 50.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(centerX - bw / 2, baseY - fh - 16, bw, 6), const Radius.circular(3)),
        Paint()..color = Colors.black45,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(centerX - bw / 2, baseY - fh - 16, bw * (1 - f.specCd / 2.4), 6), const Radius.circular(3)),
        Paint()..color = AppColors.accent,
      );
    }
  }

  @override
  bool shouldRepaint(_ArenaPainter old) => true;
}
