// lib/main.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:confetti/confetti.dart';

void main() => runApp(DopamineHuntApp());

class DopamineHuntApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DOPAMINE HUNT',
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: HomePage(),
    );
  }
}

class Level {
  final int minutes;
  final int repetitions;
  int done;
  Level({required this.minutes, required this.repetitions, this.done = 0});
}

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late List<Level> levels;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    levels = List.generate(10, (i) => Level(minutes: i + 1, repetitions: i + 1));
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 0; i < levels.length; i++) {
      levels[i].done = prefs.getInt('level_$i') ?? 0;
      if (levels[i].done > levels[i].repetitions) {
        levels[i].done = levels[i].repetitions;
      }
    }
    setState(() => _loading = false);
  }

  Future<void> _saveProgress(int index, int done) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('level_$index', done);
    setState(() => levels[index].done = done);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: Text('DOPAMINE HUNT')),
      body: ListView.builder(
        itemCount: levels.length,
        itemBuilder: (ctx, idx) {
          final lvl = levels[idx];
          final isComplete = lvl.done >= lvl.repetitions;
          return Card(
            margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              title: Text('Level ${idx + 1}: ${lvl.minutes} min × ${lvl.repetitions}'),
              subtitle: Text('Progress: ${lvl.done}/${lvl.repetitions}'),
              trailing: isComplete
                  ? Icon(Icons.emoji_events, color: Colors.amber)
                  : ElevatedButton(
                      child: Text('Open'),
                      onPressed: () async {
                        final updated = await Navigator.push<int>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LevelPage(index: idx, level: lvl),
                          ),
                        );
                        if (updated != null) _saveProgress(idx, updated);
                      },
                    ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        label: Text('Reset All'),
        icon: Icon(Icons.refresh),
        onPressed: () async {
          final prefs = await SharedPreferences.getInstance();
          for (int i = 0; i < levels.length; i++) {
            await prefs.remove('level_$i');
            levels[i].done = 0;
          }
          setState(() {});
        },
      ),
    );
  }
}

class LevelPage extends StatefulWidget {
  final int index;
  final Level level;
  LevelPage({required this.index, required this.level});
  @override
  _LevelPageState createState() => _LevelPageState();
}

class _LevelPageState extends State<LevelPage> {
  Timer? _timer;
  int _remainingSeconds = 0;
  bool _isRunning = false;
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: Duration(seconds: 1));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _confettiController.dispose();
    super.dispose();
  }

  void _startSession() {
    if (_isRunning) return;
    setState(() {
      _isRunning = true;
      _remainingSeconds = widget.level.minutes * 60;
    });
    _timer = Timer.periodic(Duration(seconds: 1), (t) {
      setState(() {
        _remainingSeconds--;
        if (_remainingSeconds <= 0) {
          t.cancel();
          _isRunning = false;
          _onRoundComplete();
        }
      });
    });
  }

  void _stopSession() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
    });
  }

  Future<void> _onRoundComplete() async {
    // give small celebration
    _confettiController.play();
    // increment progress
    final prefs = await SharedPreferences.getInstance();
    final key = 'level_${widget.index}';
    int current = prefs.getInt(key) ?? widget.level.done;
    current++;
    if (current > widget.level.repetitions) current = widget.level.repetitions;
    await prefs.setInt(key, current);
    setState(() {
      widget.level.done = current;
    });

    // show dialog
    if (current >= widget.level.repetitions) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('Level complete 🎉'),
          content: Text('You finished Level ${widget.index + 1} — mission accomplished!'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text('Nice')),
          ],
        ),
      );
      Navigator.pop(context, current); // send updated progress back
    } else {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('Round complete ✅'),
          content: Text('Round ${current}/${widget.level.repetitions} completed.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text('Next')),
          ],
        ),
      );
      // user can start next round manually
    }
  }

  String _formatTime(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final lvl = widget.level;
    return Scaffold(
      appBar: AppBar(title: Text('Level ${widget.index + 1}')),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                Text('Goal: ${lvl.minutes} min × ${lvl.repetitions}', style: TextStyle(fontSize: 20)),
                SizedBox(height: 12),
                Text('Completed: ${lvl.done}/${lvl.repetitions}', style: TextStyle(fontSize: 16)),
                SizedBox(height: 24),
                CircleAvatar(
                  radius: 80,
                  child: Text(
                    _isRunning ? _formatTime(_remainingSeconds) : '${lvl.minutes}:00',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: _isRunning ? _stopSession : _startSession,
                      child: Text(_isRunning ? 'Stop' : 'Start'),
                    ),
                    SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () async {
                        // quick mark complete for testing
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt('level_${widget.index}', lvl.repetitions);
                        setState(() => lvl.done = lvl.repetitions);
                        Navigator.pop(context, lvl.repetitions);
                      },
                      child: Text('Mark Level Complete'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    ),
                  ],
                ),
                SizedBox(height: 20),
                Text('Tip: use a red pen for the session (per your method) — small wins stack up.', textAlign: TextAlign.center),
              ],
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              emissionFrequency: 0.05,
              numberOfParticles: 20,
              maxBlastForce: 20,
              child: Container(),
            ),
          ),
        ],
      ),
    );
  }
}
