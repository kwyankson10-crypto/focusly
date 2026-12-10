import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const FocuslyApp());

const _tomato = Color(0xFFFF5A4E);
const _bg = Color(0xFF15121F);
const _surface = Color(0xFF221D30);

class FocuslyApp extends StatelessWidget {
  const FocuslyApp({super.key, this.skipSplash = false});
  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Focusly',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
            seedColor: _tomato, brightness: Brightness.dark, surface: _bg),
        scaffoldBackgroundColor: _bg,
      ),
      home: skipSplash ? const HomeShell() : const SplashScreen(),
    );
  }
}

// ---------------------------------------------------------------- Splash

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500))
    ..forward();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, a, _) =>
            FadeTransition(opacity: a, child: const HomeShell()),
      ));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            final v = Curves.easeOutCubic.transform(_c.value);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: CustomPaint(
                    painter: RingPainter(progress: v, color: _tomato),
                    child: Center(
                      child: Icon(Icons.bolt_rounded,
                          size: 54, color: _tomato.withValues(alpha: v)),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Opacity(
                  opacity: v,
                  child: const Text('Focusly',
                      style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w300,
                          letterSpacing: 6)),
                ),
                const SizedBox(height: 6),
                Opacity(
                  opacity: v,
                  child: const Text('Deep work, one tomato at a time',
                      style: TextStyle(color: Colors.white54)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class RingPainter extends CustomPainter {
  RingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.06;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(
        r,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = Colors.white.withValues(alpha: 0.07));
    canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: math.pi * 1.5,
            colors: [color.withValues(alpha: 0.6), color],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect));
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.progress != progress || old.color != color;
}

// ---------------------------------------------------------------- Model

enum Mode { focus, shortBreak, longBreak }

extension ModeX on Mode {
  String get label => const ['Focus', 'Short break', 'Long break'][index];
  Color get color => const [
        _tomato,
        Color(0xFF38BDF8),
        Color(0xFFA78BFA)
      ][index];
}

class Settings {
  Settings({this.focus = 25, this.shortBreak = 5, this.longBreak = 15});
  int focus, shortBreak, longBreak;

  int minutesFor(Mode m) => [focus, shortBreak, longBreak][m.index];

  Map<String, dynamic> toJson() =>
      {'focus': focus, 'short': shortBreak, 'long': longBreak};
  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
      focus: j['focus'] as int,
      shortBreak: j['short'] as int,
      longBreak: j['long'] as int);
}

class Session {
  Session(this.completedAt, this.minutes);
  final DateTime completedAt;
  final int minutes;
  Map<String, dynamic> toJson() =>
      {'at': completedAt.toIso8601String(), 'min': minutes};
  factory Session.fromJson(Map<String, dynamic> j) =>
      Session(DateTime.parse(j['at'] as String), j['min'] as int);
}

class Store {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  static Future<Settings> settings() async {
    final raw = (await _p).getString('focusly.settings');
    return raw == null
        ? Settings()
        : Settings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveSettings(Settings s) async =>
      (await _p).setString('focusly.settings', jsonEncode(s.toJson()));

  static Future<List<Session>> sessions() async {
    final raw = (await _p).getString('focusly.sessions');
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Session.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveSessions(List<Session> s) async => (await _p)
      .setString('focusly.sessions', jsonEncode(s.map((e) => e.toJson()).toList()));
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

// ---------------------------------------------------------------- Shell

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  Settings _settings = Settings();
  List<Session> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.wait([Store.settings(), Store.sessions()]).then((r) {
      if (!mounted) return;
      setState(() {
        _settings = r[0] as Settings;
        _sessions = r[1] as List<Session>;
        _loading = false;
      });
    });
  }

  void _onFocusComplete(int minutes) {
    setState(() => _sessions.add(Session(DateTime.now(), minutes)));
    Store.saveSessions(_sessions);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            TimerPage(
              settings: _settings,
              todayCount: _sessions
                  .where((s) => dayOf(s.completedAt) == dayOf(DateTime.now()))
                  .length,
              onFocusComplete: _onFocusComplete,
              onSettingsChanged: (s) {
                setState(() => _settings = s);
                Store.saveSettings(s);
              },
            ),
            StatsPage(
              sessions: _sessions,
              onClear: () {
                setState(() => _sessions = []);
                Store.saveSessions(_sessions);
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: _surface,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              selectedIcon: Icon(Icons.timer),
              label: 'Timer'),
          NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Stats'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Timer

class TimerPage extends StatefulWidget {
  const TimerPage({
    super.key,
    required this.settings,
    required this.todayCount,
    required this.onFocusComplete,
    required this.onSettingsChanged,
  });
  final Settings settings;
  final int todayCount;
  final ValueChanged<int> onFocusComplete;
  final ValueChanged<Settings> onSettingsChanged;

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> {
  Mode _mode = Mode.focus;
  late Duration _remaining = _total;
  DateTime? _endsAt;
  Timer? _ticker;
  int _focusStreak = 0; // focus sessions since last long break

  Duration get _total => Duration(minutes: widget.settings.minutesFor(_mode));
  bool get _running => _endsAt != null;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    _endsAt = DateTime.now().add(_remaining);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    setState(() {});
  }

  void _tick() {
    final left = _endsAt!.difference(DateTime.now());
    if (left <= Duration.zero) {
      _complete();
    } else {
      setState(() => _remaining = left);
    }
  }

  void _pause() {
    _ticker?.cancel();
    setState(() => _endsAt = null);
  }

  void _reset() {
    _ticker?.cancel();
    setState(() {
      _endsAt = null;
      _remaining = _total;
    });
  }

  void _switchMode(Mode m) {
    _ticker?.cancel();
    setState(() {
      _mode = m;
      _endsAt = null;
      _remaining = _total;
    });
  }

  void _complete({bool skipped = false}) {
    _ticker?.cancel();
    _endsAt = null;
    if (!skipped) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    }
    final finished = _mode;
    Mode next;
    if (finished == Mode.focus) {
      if (!skipped) widget.onFocusComplete(widget.settings.focus);
      _focusStreak++;
      next = _focusStreak % 4 == 0 ? Mode.longBreak : Mode.shortBreak;
    } else {
      next = Mode.focus;
    }
    setState(() {
      _mode = next;
      _remaining = _total;
    });
    if (!skipped && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(finished == Mode.focus
            ? 'Focus session complete! Time for a ${next.label.toLowerCase()}.'
            : 'Break over — ready to focus?'),
      ));
    }
  }

  Future<void> _openSettings() async {
    final s = Settings(
        focus: widget.settings.focus,
        shortBreak: widget.settings.shortBreak,
        longBreak: widget.settings.longBreak);
    final saved = await showModalBottomSheet<Settings>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (_) => _SettingsSheet(initial: s),
    );
    if (saved == null) return;
    widget.onSettingsChanged(saved);
    if (!_running) {
      setState(() => _remaining = Duration(minutes: saved.minutesFor(_mode)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _mode.color;
    final progress =
        1 - _remaining.inMilliseconds / math.max(1, _total.inMilliseconds);
    final mm = _remaining.inMinutes.toString().padLeft(2, '0');
    final ss = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return LayoutBuilder(builder: (context, c) {
      final ring = math.min(c.maxWidth * 0.75, c.maxHeight * 0.45);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
            child: Row(children: [
              const Text('Focusly',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 3)),
              const Spacer(),
              Chip(
                avatar: const Icon(Icons.local_fire_department,
                    size: 18, color: _tomato),
                label: Text('${widget.todayCount} today'),
                side: BorderSide.none,
                backgroundColor: _surface,
              ),
              IconButton(
                  tooltip: 'Timer settings',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.tune_rounded)),
            ]),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<Mode>(
              showSelectedIcon: false,
              segments: Mode.values
                  .map((m) => ButtonSegment(value: m, label: Text(m.label)))
                  .toList(),
              selected: {_mode},
              onSelectionChanged: (s) => _switchMode(s.first),
            ),
          ),
          Expanded(
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                width: ring,
                height: ring,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: color.withValues(alpha: _running ? 0.35 : 0.12),
                        blurRadius: 60,
                        spreadRadius: 4),
                  ],
                ),
                child: CustomPaint(
                  painter: RingPainter(progress: progress, color: color),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$mm:$ss',
                            style: TextStyle(
                                fontSize: ring * 0.22,
                                fontWeight: FontWeight.w200,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ])),
                        Text(_mode.label.toUpperCase(),
                            style: TextStyle(
                                color: color,
                                letterSpacing: 3,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 32),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Reset',
                  iconSize: 28,
                  onPressed: _reset,
                  icon: const Icon(Icons.replay_rounded),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: 84,
                  height: 84,
                  child: Tooltip(
                   message: _running ? 'Pause' : 'Start',
                   child: FilledButton(
                    key: const Key('playPause'),
                    style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(), backgroundColor: color),
                    onPressed: _running ? _pause : _start,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        _running
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        key: ValueKey(_running),
                        size: 42,
                        color: Colors.white,
                      ),
                    ),
                   ),
                  ),
                ),
                const SizedBox(width: 24),
                IconButton.filledTonal(
                  tooltip: 'Skip',
                  iconSize: 28,
                  onPressed: () => _complete(skipped: true),
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.initial});
  final Settings initial;
  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late final Settings s = widget.initial;

  Widget _slider(String label, int value, int min, int max, Color color,
      ValueChanged<int> onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const Spacer(),
        Text('$value min', style: TextStyle(color: color)),
      ]),
      Slider(
        value: value.toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: max - min,
        activeColor: color,
        onChanged: (v) => setState(() => onChanged(v.round())),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Timer lengths',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        _slider('Focus', s.focus, 5, 90, Mode.focus.color, (v) => s.focus = v),
        _slider('Short break', s.shortBreak, 1, 30, Mode.shortBreak.color,
            (v) => s.shortBreak = v),
        _slider('Long break', s.longBreak, 5, 60, Mode.longBreak.color,
            (v) => s.longBreak = v),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
              onPressed: () => Navigator.pop(context, s),
              child: const Text('Save')),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Stats

class StatsPage extends StatelessWidget {
  const StatsPage({super.key, required this.sessions, required this.onClear});
  final List<Session> sessions;
  final VoidCallback onClear;

  int _streak() {
    final days = sessions.map((s) => dayOf(s.completedAt)).toSet();
    var d = dayOf(DateTime.now());
    if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final today = dayOf(DateTime.now());
    final todaySessions =
        sessions.where((s) => dayOf(s.completedAt) == today).toList();
    final todayMin = todaySessions.fold(0, (a, s) => a + s.minutes);
    final totalMin = sessions.fold(0, (a, s) => a + s.minutes);
    final week = List.generate(7, (i) {
      final d = DateTime(today.year, today.month, today.day - 6 + i);
      return (
        d,
        sessions
            .where((s) => dayOf(s.completedAt) == d)
            .fold(0, (a, s) => a + s.minutes)
      );
    });
    final maxMin = week.map((e) => e.$2).fold(0, math.max);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(children: [
          const Text('Your stats',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const Spacer(),
          if (sessions.isNotEmpty)
            TextButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Clear all history?'),
                    content: const Text(
                        'This permanently removes every recorded session.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Clear')),
                    ],
                  ),
                );
                if (ok == true) onClear();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Clear'),
            ),
        ]),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.5,
          children: [
            _StatCard('Today', '${todaySessions.length}', 'sessions',
                Icons.today_rounded, _tomato),
            _StatCard('Focus today', '$todayMin', 'minutes',
                Icons.timer_rounded, const Color(0xFF38BDF8)),
            _StatCard('Day streak', '${_streak()}', 'days',
                Icons.local_fire_department_rounded, const Color(0xFFFBBF24)),
            _StatCard('All time', (totalMin / 60).toStringAsFixed(1), 'hours',
                Icons.emoji_events_rounded, const Color(0xFFA78BFA)),
          ],
        ),
        const SizedBox(height: 24),
        const Text('Last 7 days',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Container(
          height: 200,
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
          decoration: BoxDecoration(
              color: _surface, borderRadius: BorderRadius.circular(20)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: week.map((e) {
              final frac = maxMin == 0 ? 0.0 : e.$2 / maxMin;
              const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(e.$2 == 0 ? '' : '${e.$2}',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white60)),
                      const SizedBox(height: 4),
                      Flexible(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: frac),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => FractionallySizedBox(
                            heightFactor: math.max(v, 0.02),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: const LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [Color(0xFFB91C1C), _tomato],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(days[e.$1.weekday - 1],
                          style: TextStyle(
                              color: e.$1 == today
                                  ? _tomato
                                  : Colors.white54,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),
        const Text('Recent sessions',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(children: [
              Icon(Icons.hourglass_empty_rounded,
                  size: 56, color: Colors.white.withValues(alpha: 0.25)),
              const SizedBox(height: 10),
              const Text('No sessions yet',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const Text('Complete a focus timer to see it here.',
                  style: TextStyle(color: Colors.white54)),
            ]),
          )
        else
          ...sessions.reversed.take(15).map((s) {
            final t = s.completedAt;
            final hh = t.hour.toString().padLeft(2, '0');
            final mm = t.minute.toString().padLeft(2, '0');
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                  backgroundColor: _surface,
                  child: Icon(Icons.check_rounded, color: _tomato)),
              title: Text('${s.minutes}-minute focus'),
              subtitle: Text('${t.day}/${t.month}/${t.year} at $hh:$mm'),
            );
          }),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.label, this.value, this.unit, this.icon, this.color);
  final String label, value, unit;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: _surface, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70))),
          ]),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: value,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w700)),
              TextSpan(
                  text: ' $unit',
                  style: const TextStyle(color: Colors.white54)),
            ])),
          ),
        ],
      ),
    );
  }
}
