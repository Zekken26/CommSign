// ignore_for_file: unused_field

import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:frontend1/main.dart';
import 'package:video_player/video_player.dart';
import '../firebase_options.dart';

class QuizPage extends StatefulWidget {
  const QuizPage({super.key});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> with TickerProviderStateMixin {
  List<Map<String, dynamic>> quizzes = [];
  List<Map<String, dynamic>> _quizSequence = [];

  final Map<String, VideoPlayerController> _preloadedControllers = {};
  VideoPlayerController? _controller;

  bool isLoading = true;
  int _currentSequenceIndex = 0;
  int score = 0;
  bool isAnswered = false;
  String? selectedAnswer;
  bool _isDisposing = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  late AnimationController _feedbackController;
  late Animation<double> _feedbackOpacity;

  String? feedbackText;
  Color feedbackColor = Colors.white;

  static const int totalQuestions = 5;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut);

    _feedbackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _feedbackOpacity =
        CurvedAnimation(parent: _feedbackController, curve: Curves.easeInOut);

    fetchQuizzes();
  }

  Future<void> _disposeAllControllers() async {
    for (var c in _preloadedControllers.values) {
      try {
        await c.pause();
        c.dispose();
      } catch (_) {}
    }
    _preloadedControllers.clear();

    if (_controller != null) {
      try {
        await _controller!.pause();
        _controller!.dispose();
      } catch (_) {}
      _controller = null;
    }
  }

  Future<void> fetchQuizzes() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    await _disposeAllControllers();
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('quizzes')
          .limit(10)
          .get(const GetOptions(source: Source.server));

      final data = snapshot.docs.map((e) {
        return {
          'id': e.id,
          'question': e['question'],
          'videoUrl': e['videoUrl'],
          'options': List<String>.from(e['options']),
          'correctAnswer': e['correctAnswer'],
        };
      }).toList();

      quizzes = data;
      _buildQuizSequence();

      await preloadExactlyFiveVideos();
      await loadQuizAtIndex(0);
    } catch (e) {
      debugPrint('Error fetching quizzes: $e');
      setState(() => isLoading = false);
    }
  }

  void _buildQuizSequence() {
    final rnd = Random();
    final needed = min(totalQuestions, quizzes.length);
    final selected = <int>{};
    while (selected.length < needed) {
      selected.add(rnd.nextInt(quizzes.length));
    }
    _quizSequence = selected.map((i) => quizzes[i]).toList();
    _currentSequenceIndex = 0;
    score = 0;
    selectedAnswer = null;
    isAnswered = false;
  }

  Future<void> preloadExactlyFiveVideos() async {
    final preloadCount = min(5, _quizSequence.length);

    // Dispose old controllers first
    await _disposeAllControllers();

    debugPrint("⏳ Starting parallel preload of $preloadCount videos...");

    // Use Future.wait to load all videos in parallel
    await Future.wait(
      _quizSequence.take(preloadCount).map((quiz) async {
        final id = quiz['id'];
        final videoUrl = quiz['videoUrl'];

        if (videoUrl == null || videoUrl.isEmpty) return;

        try {
          final controller =
              VideoPlayerController.networkUrl(Uri.parse(videoUrl));
          await controller.initialize();
          controller.setLooping(true);

          _preloadedControllers[id] = controller;
          debugPrint("✅ Preloaded video for quiz: $id");
        } catch (e) {
          debugPrint("❌ Failed to preload $id: $e");
        }
      }),
    );

    debugPrint(
        "🎉 Parallel preload finished. Total preloaded: ${_preloadedControllers.length}");
  }

  // Future<void> preloadExactlyFiveVideos() async {
  //   final preloadCount = min(5, _quizSequence.length);
  //   await _disposeAllControllers();

  //   for (int i = 0; i < preloadCount; i++) {
  //     final quiz = _quizSequence[i];
  //     final id = quiz['id'];
  //     final videoUrl = quiz['videoUrl'];
  //     if (videoUrl == null || videoUrl.isEmpty) continue;

  //     try {
  //       final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
  //       await controller.initialize();
  //       controller.setLooping(true);
  //       _preloadedControllers[id] = controller;
  //     } catch (e) {
  //       debugPrint('Preload failed for $id: $e');
  //     }
  //   }
  //   debugPrint("✅ Preloaded ${_preloadedControllers.length} videos.");
  // }

  Future<void> loadQuizAtIndex(int index) async {
    if (index < 0 || index >= _quizSequence.length) return;
    await _fadeController.reverse();

    setState(() {
      isLoading = true;
      isAnswered = false;
      selectedAnswer = null;
      feedbackText = null;
    });

    final quiz = _quizSequence[index];
    final id = quiz['id'];

    var controller = _preloadedControllers[id];

    if (controller == null) {
      try {
        controller =
            VideoPlayerController.networkUrl(Uri.parse(quiz['videoUrl']));
        await controller.initialize();
        controller.setLooping(true);
      } catch (e) {
        debugPrint('Fallback load failed for $id: $e');
      }
    }

    _controller?.dispose();
    _controller = controller;

    if (_controller != null) {
      await _controller!.play();
    }

    setState(() {
      isLoading = false;
    });
    _fadeController.forward();
  }

  void checkAnswer(String answer) async {
    if (isAnswered) return;
    final correct = _quizSequence[_currentSequenceIndex]['correctAnswer'];
    final isCorrect = answer == correct;

    setState(() {
      selectedAnswer = answer;
      isAnswered = true;
      feedbackText = isCorrect ? '✅ Correct!' : '❌ Wrong!';
      feedbackColor = isCorrect ? Colors.greenAccent : Colors.redAccent;
      if (isCorrect) score++;
    });

    // Start fade animation for feedback
    await _feedbackController.forward();
    await Future.delayed(const Duration(milliseconds: 1000));
    await _feedbackController.reverse();

    if (mounted) {
      nextQuestion();
    }
  }

  Future<void> nextQuestion() async {
    if (_currentSequenceIndex + 1 < _quizSequence.length) {
      _currentSequenceIndex++;
      await loadQuizAtIndex(_currentSequenceIndex);
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ResultScreen(score: score, total: _quizSequence.length),
      ));
    }
  }

  String _capitalizeFirst(String s) {
    return s.isNotEmpty ? s[0].toUpperCase() + s.substring(1) : s;
  }

  @override
  void dispose() {
    _isDisposing = true;
    _fadeController.dispose();
    _feedbackController.dispose();
    _disposeAllControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading || _controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    final quiz = _quizSequence[_currentSequenceIndex];
    final options = List<String>.from(quiz['options']);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue, Colors.white],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Question ${_currentSequenceIndex + 1} / ${_quizSequence.length}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                          ),
                          Row(
                            children: [
                              const Icon(Icons.star,
                                  color: Colors.amber, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                '$score',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 380,
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 0, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(0),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(0),
                        child: AspectRatio(
                          aspectRatio: _controller!.value.aspectRatio,
                          child: VideoPlayer(_controller!),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        _capitalizeFirst(quiz['question']),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 2.3,
                          ),
                          itemCount: options.length,
                          itemBuilder: (context, i) {
                            final opt = options[i];
                            final correct = quiz['correctAnswer'];
                            final selected = selectedAnswer == opt;
                            Color color;

                            if (isAnswered) {
                              if (opt == correct) {
                                color = Colors.green;
                              } else if (selected) {
                                color = Colors.red;
                              } else {
                                color = const Color(0xFF232E48);
                              }
                            } else {
                              color = const Color(0xFF232E48);
                            }

                            return ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: color,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed:
                                  isAnswered ? null : () => checkAnswer(opt),
                              child: Text(
                                opt,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),

                // ✅ Center Feedback Overlay
                if (feedbackText != null)
                  FadeTransition(
                    opacity: _feedbackOpacity,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          feedbackText!,
                          style: TextStyle(
                            color: feedbackColor,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ResultScreen extends StatefulWidget {
  final int score;
  final int total;
  const ResultScreen({super.key, required this.score, required this.total});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final percent =
        widget.total > 0 ? (widget.score / widget.total * 100).round() : 0;
    final bool isPerfect = percent == 100;
    final bool isGood = percent >= 60 && percent < 100;

    Color badgeColor = isPerfect
        ? Colors.amberAccent
        : (isGood ? Colors.greenAccent : Colors.redAccent);

    String message =
        isPerfect ? "🏆 Perfect!" : (isGood ? "🎉 Good Job!" : "😅 Try Again!");

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image:
                AssetImage('lib/assets/images/splash-screen-background2.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    style: const TextStyle(
                      fontSize: 26,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 🔵 Animated Circular Progress
                  TweenAnimationBuilder<double>(
                    tween:
                        Tween<double>(begin: 0, end: percent.toDouble() / 100),
                    duration: const Duration(milliseconds: 1000),
                    builder: (context, value, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 120,
                          height: 120,
                          child: CircularProgressIndicator(
                            value: value,
                            strokeWidth: 10,
                            backgroundColor: Colors.white12,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(badgeColor),
                          ),
                        ),
                        Text(
                          "${(value * 100).round()}%",
                          style: TextStyle(
                            fontSize: 22,
                            color: badgeColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  Text(
                    'Score: ${widget.score} / ${widget.total}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 35),

                  // 🔁 Retry & 🏠 Home Buttons (Side-by-side)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            // Re-open the main app and set initialIndex to 3 (Quiz tab)
                            Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const FSLApp(initialIndex: 3)),
                              (route) => false,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            backgroundColor:
                                Colors.greenAccent.withValues(alpha: 0.9),
                            shadowColor: Colors.black54,
                            elevation: 6,
                          ),
                          child: const Text(
                            "🔁 Retry",
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const FSLApp(initialIndex: 0)),
                              (route) => false,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            backgroundColor:
                                Colors.blueAccent.withValues(alpha: 0.9),
                            shadowColor: Colors.black54,
                            elevation: 6,
                          ),
                          child: const Text(
                            "🏠 Home",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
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
