import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'pages/dictionary_page.dart';
import 'pages/translation_page.dart';
import 'pages/quiz_page.dart';
import 'pages/splash_screen.dart';
import 'pages/onboarding_screen.dart';
import 'pages/settings_page.dart';
import 'pages/home_page.dart';
import 'pages/video_upload_translator.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const RootApp());
}

// RootApp acts as the app entry and decides the initial screen
class RootApp extends StatelessWidget {
  const RootApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FSL Translator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      home: const SplashScreen(),
      routes: {
        '/onboarding': (context) => const OnboardingScreen(),
        '/home': (context) => const FSLApp(initialIndex: 0),
      },
    );
  }
}

// ---------------------- Main FSL Application ----------------------
class FSLApp extends StatefulWidget {
  final int initialIndex;
  const FSLApp({super.key, this.initialIndex = 0});

  @override
  State<FSLApp> createState() => _FSLAppState();
}

class _FSLAppState extends State<FSLApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme(bool isDark) {
    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FSL Translator',
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: _themeMode,
      // pass the initialIndex into NavigationController
      home: NavigationController(
        initialIndex: widget.initialIndex,
        onToggleTheme: _toggleTheme,
        isDarkMode: _themeMode == ThemeMode.dark,
      ),
      debugShowCheckedModeBanner: false,
    );
  }
}

class NavigationController extends StatefulWidget {
  final Function(bool) onToggleTheme;
  final bool isDarkMode;
  final int initialIndex;

  const NavigationController({
    super.key,
    required this.onToggleTheme,
    required this.isDarkMode,
    this.initialIndex = 0,
  });

  @override
  State<NavigationController> createState() => _NavigationControllerState();
}

class _NavigationControllerState extends State<NavigationController> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
  }

  void _onNavItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    // If you want to handle theme toggle, do it here for index 4 if needed
  }

  void _showTranslationSelectionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Select Translation Type'),
          content: const Text('Choose how you want to translate:'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const TranslationPage(),
                  ),
                );
              },
              child: const Text('Live Translation'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const UploadTranslatorPage(),
                  ),
                );
              },
              child: const Text('Video Upload'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      const DictionaryPage(selectedCategoryId: ''),
      const QuizPage(),
      const TranslationPage(),
      SettingsPage(),
    ];
    return Scaffold(
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: KeyedSubtree(
          key: ValueKey<int>(_selectedIndex),
          child: pages[_selectedIndex],
        ),
      ),
      floatingActionButton: _buildFloatingTranslateButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _buildCurvedBottomAppBar(),
    );
  }

  /// Floating Translate Button with Gradient Background
  Widget _buildFloatingTranslateButton() {
    return Container(
      height: 70,
      width: 70,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4facfe), Color(0xFF00f2fe)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4facfe).withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FloatingActionButton(
        onPressed: _showTranslationSelectionDialog,
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt_rounded, color: Colors.white, size: 24),
            Text(
              'Translate',
              style: TextStyle(
                color: Colors.white,
                fontSize: 8,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Curved Bottom App Bar with Navigation Items
  Widget _buildCurvedBottomAppBar() {
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      color: Colors.white,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      child: Container(
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Home
            _buildNavItem(icon: Icons.home_rounded, label: 'Home', index: 0),

            // Learn FSL
            _buildNavItem(
              icon: Icons.menu_book_rounded,
              label: 'Learn FSL',
              index: 1,
            ),

            // Spacer for floating button
            const SizedBox(width: 80),

            // Quiz
            _buildNavItem(
              icon: Icons.help_outline_rounded,
              label: 'Quiz',
              index: 2,
            ),

            // Settings
            _buildNavItem(
              icon: Icons.settings_rounded,
              label: 'Settings',
              index: 4,
            ),
          ],
        ),
      ),
    );
  }

  /// Individual Navigation Item
  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onNavItemTapped(index),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color:
                      isSelected ? Colors.blue.shade700 : Colors.grey.shade500,
                  size: 24,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? Colors.blue.shade700
                        : Colors.grey.shade600,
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
