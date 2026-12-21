import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/data/services/audio_service.dart';
import 'package:neta_khel/data/services/score_service.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class QuizQuestion {
  final String question;
  final List<String> options;
  final int answer; // index into options
  final String explanation;
  const QuizQuestion(this.question, this.options, this.answer, this.explanation);
}

/// Factual, non-partisan bank: civics, geography, sports, festivals, science.
const List<QuizQuestion> kQuizBank = [
  QuizQuestion('When did the Constitution of India come into force?',
      ['15 August 1947', '26 January 1950', '26 November 1949', '2 October 1950'], 1,
      'Adopted on 26 Nov 1949, it came into force on 26 Jan 1950 — Republic Day.'),
  QuizQuestion('The Preamble begins with which words?',
      ['We, the Government', 'We, the People of India', 'We, the Citizens', 'We, the Parliament'], 1,
      '"We, the People of India" — power ultimately comes from the people.'),
  QuizQuestion('Fundamental Rights are in which Part of the Constitution?',
      ['Part II', 'Part III', 'Part IV', 'Part V'], 1,
      'Part III (Articles 12–35) lists the Fundamental Rights.'),
  QuizQuestion('Who is the constitutional head of India?',
      ['Prime Minister', 'Chief Justice', 'President', 'Speaker'], 2,
      'The President is head of state; the PM heads the government.'),
  QuizQuestion('What is the minimum voting age in India?',
      ['16 years', '18 years', '21 years', '25 years'], 1,
      'It was lowered from 21 to 18 by the 61st Amendment (1988).'),
  QuizQuestion('Which body conducts elections in India?',
      ['Supreme Court', 'Election Commission', 'Parliament', 'NITI Aayog'], 1,
      'The Election Commission of India, under Article 324.'),
  QuizQuestion('Panchayati Raj was given constitutional status by which amendment?',
      ['52nd', '61st', '73rd', '86th'], 2,
      'The 73rd Amendment (1992) empowered village panchayats.'),
  QuizQuestion('How many states does India have?',
      ['26', '27', '28', '29'], 2,
      'India has 28 states and 8 Union Territories.'),
  QuizQuestion('Which is the largest state of India by area?',
      ['Madhya Pradesh', 'Maharashtra', 'Uttar Pradesh', 'Rajasthan'], 3,
      'Rajasthan is the largest; Goa is the smallest state.'),
  QuizQuestion('Which river is the longest in India?',
      ['Yamuna', 'Ganga', 'Godavari', 'Brahmaputra'], 1,
      'The Ganga flows about 2,525 km through India.'),
  QuizQuestion('Which is the highest mountain peak in India?',
      ['Nanda Devi', 'Kamet', 'Kanchenjunga', 'Trishul'], 2,
      'Kanchenjunga (8,586 m) in Sikkim is India\'s highest peak.'),
  QuizQuestion('The Thar Desert is mostly in which state?',
      ['Gujarat', 'Rajasthan', 'Haryana', 'Punjab'], 1,
      'The Thar covers much of western Rajasthan.'),
  QuizQuestion('India\'s main rainy season is brought by which winds?',
      ['North-east monsoon', 'South-west monsoon', 'Western disturbances', 'Trade winds'], 1,
      'The south-west monsoon brings most rain from June to September.'),
  QuizQuestion('Which line of latitude passes through the middle of India?',
      ['Equator', 'Tropic of Capricorn', 'Tropic of Cancer', 'Arctic Circle'], 2,
      'The Tropic of Cancer passes through 8 Indian states.'),
  QuizQuestion('In which year did India win its first Cricket World Cup?',
      ['1975', '1983', '1996', '2011'], 1,
      '1983 — the famous Lord\'s final. India won again in 2011.'),
  QuizQuestion('Hockey is associated with which of these Indian legends?',
      ['Major Dhyan Chand', 'Milkha Singh', 'P. T. Usha', 'Vishwanathan Anand'], 0,
      'Dhyan Chand, the "Hockey Wizard", won 3 Olympic golds.'),
  QuizQuestion('Chess is believed to have originated in India as which game?',
      ['Pachisi', 'Chaturanga', 'Kabaddi', 'Kho-kho'], 1,
      'Chaturanga, played around the 6th century, became chess.'),
  QuizQuestion('Pongal is a harvest festival mainly celebrated in which state?',
      ['Kerala', 'Assam', 'Tamil Nadu', 'Punjab'], 2,
      'Pongal thanks the Sun and cattle, celebrated in Tamil Nadu.'),
  QuizQuestion('Onam is the famous festival of which state?',
      ['Kerala', 'Karnataka', 'Odisha', 'Goa'], 0,
      'Onam in Kerala features boat races and flower carpets (pookalam).'),
  QuizQuestion('Bihu is celebrated in which state?',
      ['West Bengal', 'Assam', 'Bihar', 'Jharkhand'], 1,
      'Bihu marks the Assamese New Year and sowing season.'),
  QuizQuestion('Diwali celebrates the return of Lord Rama to which city?',
      ['Mathura', 'Ayodhya', 'Varanasi', 'Dwarka'], 1,
      'Ayodhya welcomed Rama home with rows of diyas.'),
  QuizQuestion('Who wrote India\'s national anthem "Jana Gana Mana"?',
      ['Bankim Chandra', 'Rabindranath Tagore', 'Sarojini Naidu', 'Subramania Bharati'], 1,
      'Rabindranath Tagore — who also wrote Bangladesh\'s anthem.'),
  QuizQuestion('Chandrayaan-3 landed near which part of the Moon in 2023?',
      ['North pole', 'Equator', 'South polar region', 'Far side centre'], 2,
      'India became the first to land near the lunar south pole.'),
  QuizQuestion('ISRO\'s Mars mission Mangalyaan reached Mars in which year?',
      ['2010', '2014', '2018', '2021'], 1,
      '2014 — India succeeded on its very first Mars attempt.'),
  QuizQuestion('What is India\'s national animal?',
      ['Asiatic lion', 'Bengal tiger', 'Indian elephant', 'Leopard'], 1,
      'The Bengal tiger; the peacock is the national bird.'),
  QuizQuestion('The rupee symbol ₹ was adopted in which year?',
      ['2000', '2005', '2010', '2016'], 2,
      'Adopted in 2010, blending Devanagari "र" and Roman "R".'),
  QuizQuestion('Which is the southernmost point of mainland India?',
      ['Kanyakumari', 'Rameswaram', 'Thiruvananthapuram', 'Kochi'], 0,
      'Kanyakumari, where three seas meet.'),
  QuizQuestion('Article 21 of the Constitution protects which right?',
      ['Freedom of speech', 'Right to life and personal liberty', 'Right to property', 'Right to vote'], 1,
      'Article 21: no person shall be deprived of life or personal liberty except by law.'),
];

/// Pure scoring: 100 + time bonus (up to 75) + streak bonus.
int quizPoints({required bool correct, required double secondsLeft, required int streak}) {
  if (!correct) return 0;
  final timeBonus = (secondsLeft.clamp(0, 15) * 5).round();
  final streakBonus = streak >= 3 ? min(75, (streak - 2) * 25) : 0;
  return 100 + timeBonus + streakBonus;
}

String quizGrade(int correct, int total) {
  final pct = total == 0 ? 0 : correct / total;
  if (pct >= 0.9) return '🏆 Janata Champion!';
  if (pct >= 0.7) return '🌟 Sansad Star!';
  if (pct >= 0.5) return '👍 Jagruk Nagrik!';
  if (pct >= 0.3) return '📚 Seekhne Wala!';
  return '🌱 Naya Khiladi — phir try karo!';
}

class JanataQuizView extends StatefulWidget {
  const JanataQuizView({super.key});
  @override
  State<JanataQuizView> createState() => _JanataQuizViewState();
}

class _JanataQuizViewState extends State<JanataQuizView> {
  final _rng = Random();
  final _focus = FocusNode();
  late List<QuizQuestion> _questions;
  late List<List<String>> _shuffledOptions;
  late List<int> _correctIndex;
  int _index = 0, _score = 0, _streak = 0, _correct = 0;
  int? _picked;
  bool _revealed = false, _lifelineUsed = false, _finished = false, _submitted = false, _paused = false;
  Set<int> _hidden = {};
  double _timeLeft = 15;
  Timer? _timer;
  NetaCharacter _host = kCharacters[6];

  static const int _total = 10;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _sfx(String n) {
    try {
      Get.find<AudioService>().playSfx(n);
    } catch (_) {}
  }

  void _restart() {
    _timer?.cancel();
    final bank = [...kQuizBank]..shuffle(_rng);
    _questions = bank.take(_total).toList();
    _shuffledOptions = [];
    _correctIndex = [];
    for (final q in _questions) {
      final order = List.generate(q.options.length, (i) => i)..shuffle(_rng);
      _shuffledOptions.add([for (final i in order) q.options[i]]);
      _correctIndex.add(order.indexOf(q.answer));
    }
    _index = 0;
    _score = 0;
    _streak = 0;
    _correct = 0;
    _picked = null;
    _revealed = false;
    _lifelineUsed = false;
    _finished = false;
    _submitted = false;
    _paused = false;
    _hidden = {};
    _host = kCharacters[_rng.nextInt(kCharacters.length)];
    _startQuestionTimer();
    if (mounted) setState(() {});
  }

  void _startQuestionTimer() {
    _timeLeft = 15;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _paused || _revealed || _finished) return;
      setState(() => _timeLeft -= 0.1);
      if (_timeLeft <= 0) {
        _timeLeft = 0;
        _answer(null); // timeout
      }
    });
  }

  void _answer(int? pick) {
    if (_revealed || _finished || _paused) return;
    final isCorrect = pick != null && pick == _correctIndex[_index];
    setState(() {
      _picked = pick;
      _revealed = true;
      if (isCorrect) {
        _streak++;
        _correct++;
        _score += quizPoints(correct: true, secondsLeft: _timeLeft, streak: _streak);
      } else {
        _streak = 0;
      }
    });
    _sfx(isCorrect ? 'correct' : 'wrong');
    if (isCorrect && _streak >= 3) _sfx('cheer');
  }

  void _next() {
    if (!_revealed) return;
    _sfx('click');
    if (_index + 1 >= _total) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _picked = null;
      _revealed = false;
      _hidden = {};
    });
    _startQuestionTimer();
  }

  void _lifeline() {
    if (_lifelineUsed || _revealed || _finished) return;
    final wrong = [0, 1, 2, 3].where((i) => i != _correctIndex[_index]).toList()..shuffle(_rng);
    setState(() {
      _lifelineUsed = true;
      _hidden = wrong.take(2).toSet();
    });
    _sfx('select');
  }

  void _finish() {
    _finished = true;
    _timer?.cancel();
    _sfx(_correct >= 7 ? 'win' : 'gameover');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('janata_quiz', _score);
      } catch (_) {}
    }
    setState(() {});
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['janata_quiz'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    const keys = [
      LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4,
    ];
    const letters = [
      LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyB,
      LogicalKeyboardKey.keyC, LogicalKeyboardKey.keyD,
    ];
    for (var i = 0; i < 4; i++) {
      if ((k == keys[i] || k == letters[i]) && !_hidden.contains(i)) {
        _answer(i);
        return KeyEventResult.handled;
      }
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      _next();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyL) {
      _lifeline();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape) {
      setState(() => _paused = !_paused);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final q = _questions[_index];
    return GameShell(
      title: 'Janata Quiz',
      hud: [
        _chip(Icons.star, '$_score'),
        _chip(Icons.local_fire_department, 'x$_streak'),
        _chip(Icons.quiz, '${_index + 1}/$_total'),
      ],
      onPause: () => setState(() => _paused = !_paused),
      onRestart: _restart,
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Timer bar
                      Row(children: [
                        Icon(Icons.timer,
                            color: _timeLeft <= 5 && !_revealed ? AppColors.danger : AppColors.secondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: (_timeLeft / 15).clamp(0, 1),
                              minHeight: 12,
                              backgroundColor: AppColors.ink.withValues(alpha: 0.12),
                              color: _timeLeft <= 5 ? AppColors.danger : AppColors.secondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${_timeLeft.ceil()}s', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                      const SizedBox(height: 14),
                      // Host + question
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: 0.12), blurRadius: 12)],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NetaAvatar(character: _host, size: 56, pose: NetaPose.idle),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${_host.name} poochhte hain:',
                                    style: const TextStyle(
                                        color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 13)),
                                const SizedBox(height: 4),
                                Text(q.question,
                                    style: const TextStyle(
                                        fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink, height: 1.25)),
                              ]),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < 4; i++) ...[
                        _optionButton(i),
                        const SizedBox(height: 10),
                      ],
                      if (_revealed) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: (_picked == _correctIndex[_index]
                                    ? AppColors.secondary
                                    : AppColors.danger)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(children: [
                            Icon(
                              _picked == _correctIndex[_index] ? Icons.check_circle : Icons.cancel,
                              color: _picked == _correctIndex[_index] ? AppColors.secondary : AppColors.danger,
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(q.explanation, style: const TextStyle(fontWeight: FontWeight.w600))),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _next,
                          icon: Icon(_index + 1 >= _total ? Icons.emoji_events : Icons.arrow_forward),
                          label: Text(_index + 1 >= _total ? 'Result Dekho' : 'Agla Sawaal'),
                        ),
                      ] else
                        OutlinedButton.icon(
                          onPressed: _lifelineUsed ? null : _lifeline,
                          icon: const Icon(Icons.content_cut),
                          label: Text(_lifelineUsed ? '50:50 use ho gaya' : '50:50 Lifeline (L)'),
                        ),
                      const SizedBox(height: 8),
                      const Text('Keys 1–4 / A–D answer · Enter next · faster = more points',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: AppColors.secondary, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
            if (_paused && !_finished)
              Positioned.fill(
                child: Container(
                  color: AppColors.ink.withValues(alpha: 0.72),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Paused', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 14),
                      ElevatedButton(
                          onPressed: () => setState(() => _paused = false), child: const Text('Resume')),
                    ]),
                  ),
                ),
              ),
            if (_finished)
              Center(
                child: GameOverPanel(
                  title: quizGrade(_correct, _total),
                  score: _score,
                  best: _best,
                  subtitle: '$_correct/$_total sahi jawab',
                  onRestart: _restart,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _optionButton(int i) {
    if (_hidden.contains(i)) {
      return Container(
        height: 54,
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(child: Text('— 50:50 —', style: TextStyle(color: Colors.grey))),
      );
    }
    final isCorrect = i == _correctIndex[_index];
    final isPicked = i == _picked;
    Color bg = Colors.white;
    Color fg = AppColors.ink;
    if (_revealed && isCorrect) {
      bg = AppColors.secondary;
      fg = Colors.white;
    } else if (_revealed && isPicked) {
      bg = AppColors.danger;
      fg = Colors.white;
    }
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      elevation: 1.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _revealed ? null : () => _answer(i),
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.ink.withValues(alpha: 0.14), width: 1.5),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: fg == Colors.white ? Colors.white.withValues(alpha: 0.25) : AppColors.accent,
              child: Text('ABCD'[i],
                  style: TextStyle(color: fg == Colors.white ? Colors.white : AppColors.ink, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(_shuffledOptions[_index][i],
                  style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            if (_revealed && isCorrect) const Icon(Icons.check_circle, color: Colors.white),
            if (_revealed && isPicked && !isCorrect) const Icon(Icons.cancel, color: Colors.white),
          ]),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: AppColors.accent),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      );
}
