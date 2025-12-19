import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:frontend1/main.dart';
import 'package:video_player/video_player.dart';
import '../models/category_model.dart';
import '../models/video_model.dart';
import '../firebase_options.dart';

class CategoryChip extends StatelessWidget {
  final String label;
  final String? imageUrl;
  final bool selected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color.fromARGB(255, 52, 1, 255)
                      : const Color.fromARGB(108, 189, 189, 189),
                  width: 1,
                ),
              ),
              child: CircleAvatar(
                radius: 25,
                backgroundImage: imageUrl != null && imageUrl!.isNotEmpty
                    ? NetworkImage(imageUrl!)
                    : const AssetImage('lib/assets/images/all_categories.png')
                        as ImageProvider,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? Colors.deepPurple : Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VideoPlayerDialog extends StatefulWidget {
  final VideoModel video;
  final Duration initTimeout;

  const VideoPlayerDialog({
    super.key,
    required this.video,
    this.initTimeout = const Duration(seconds: 12),
  });

  @override
  State<VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<VideoPlayerDialog> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isError = false;
  bool _isDisposed = false;
  // ignore: unused_field
  late Future<void> _initFuture;
  Timer? _progressTimer;
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    _initFuture = _initializeControllerWithTimeout();
    _startProgressIndicator();
  }

  Future<void> _initializeControllerWithTimeout() async {
    final url = widget.video.file;
    _isError = false;

    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      _controller = controller;

      await controller.initialize().timeout(widget.initTimeout);

      if (_isDisposed) {
        await controller.dispose();
        return;
      }

      controller.setLooping(true);
      await controller.play();

      if (!mounted) return;

      setState(() {
        _isInitialized = true;
        _isError = false;
      });
    } on TimeoutException {
      debugPrint('Video initialization timed out for ${widget.video.id}');
      await _controller?.dispose();
      _controller = null;
      if (!mounted) return;
      setState(() {
        _isError = true;
      });
    } catch (e, st) {
      debugPrint('Video initialization failed: $e\n$st');
      await _controller?.dispose();
      _controller = null;
      if (!mounted) return;
      setState(() {
        _isError = true;
      });
    } finally {
      _stopProgressIndicator();
    }
  }

  void _startProgressIndicator() {
    _progress = 0.0;
    _progressTimer = Timer.periodic(const Duration(milliseconds: 300), (t) {
      if (!mounted) return;
      setState(() {
        _progress += 0.07;
        if (_progress > 0.95) _progress = 0.95;
      });
    });
  }

  void _stopProgressIndicator() {
    _progressTimer?.cancel();
    _progressTimer = null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopProgressIndicator();
    _controller?.pause();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thumbnail = widget.video.thumbnail;
    final dialogWidth = MediaQuery.of(context).size.width * 0.95;
    final dialogHeight = MediaQuery.of(context).size.height * 0.5;

    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: const Color.fromARGB(0, 0, 0, 0),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              // Video or thumbnail
              if (_isInitialized && _controller != null)
                AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio,
                  child: VideoPlayer(_controller!),
                )
              else if (thumbnail.isNotEmpty)
                Image.network(
                  thumbnail,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  loadingBuilder: (c, child, progress) {
                    if (progress == null) return child;
                    return Container(color: Colors.black12);
                  },
                  errorBuilder: (c, e, st) => Container(color: Colors.black12),
                )
              else
                Container(color: Colors.black12),

              // Loading, error, or controls overlay
              if (_isError)
                Center(child: _buildErrorOverlay())
              else if (!_isInitialized)
                Center(child: _buildLoadingOverlay())
              else
                Positioned(
                  bottom: 8,
                  left: 8,
                  right: 8,
                  child: _buildControlsOverlay(),
                ),

              // Close button at top-right
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(color: Colors.white),
        const SizedBox(height: 12),
        SizedBox(
          width: 200,
          child: LinearProgressIndicator(
            value: null,
            backgroundColor: Colors.white10,
            color: Colors.blueAccent,
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'loading... (${(_progress * 100).toInt()}%)',
          style: const TextStyle(color: Colors.white),
        ),
      ],
    );
  }

  Widget _buildErrorOverlay() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.black45,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 34),
          const SizedBox(height: 8),
          const Text(
            'Unable to load video',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Please check your connection or try again.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _isError = false;
                _isInitialized = false;
                _initFuture = _initializeControllerWithTimeout();
                _startProgressIndicator();
              });
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsOverlay() {
    final controller = _controller!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VideoProgressIndicator(
          controller,
          allowScrubbing: true,
          colors: const VideoProgressColors(
            playedColor: Colors.blueAccent,
            bufferedColor: Colors.white30,
            backgroundColor: Color.fromARGB(52, 254, 11, 11),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: const Color.fromARGB(176, 0, 0, 0), // background color
                shape: BoxShape.circle, // makes it circular
              ),
              child: IconButton(
                icon: Icon(
                  controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                ),
                onPressed: () {
                  setState(() {
                    if (controller.value.isPlaying) {
                      controller.pause();
                    } else {
                      controller.play();
                    }
                  });
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class DictionaryPage extends StatefulWidget {
  final String? selectedCategoryId;
  const DictionaryPage({super.key, this.selectedCategoryId});

  @override
  State<DictionaryPage> createState() => _DictionaryPageState();
}

class _DictionaryPageState extends State<DictionaryPage> {
  late FirebaseFirestore _firestore;
  List<CategoryModel> categories = [];
  List<VideoModel> allVideos = [];
  String? selectedCategoryId;
  final TextEditingController searchController = TextEditingController();
  List<VideoModel> filteredVideos = [];
  bool isSearching = false;
  Timer? _debounce;

  List<VideoModel> get videosToDisplay =>
      isSearching ? filteredVideos : allVideos;

  @override
  void initState() {
    super.initState();
    selectedCategoryId = widget.selectedCategoryId;
    _initializeFirebase();
  }

  Future<void> _initializeFirebase() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    _firestore = FirebaseFirestore.instance;
    fetchCategories().then((_) {
      // Auto tap "All" category
      onCategoryTap(null);
    });
  }

  Future<void> fetchCategories() async {
    try {
      final snapshot = await _firestore.collection('categories').get();
      setState(() {
        categories = snapshot.docs
            .map((doc) => CategoryModel.fromMap(doc.data(), doc.id))
            .toList();
      });
    } catch (e) {
      debugPrint("Error fetching categories: $e");
    }
  }

  Future<void> fetchVideos() async {
    try {
      Query query = _firestore.collection('videos');
      if (selectedCategoryId != null) {
        query = query.where('category.id', isEqualTo: selectedCategoryId);
      }

      final snapshot = await query.get();
      final videoList = snapshot.docs
          .map((doc) =>
              VideoModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();

      // Sort Numbers category (1-10) and Alphabet category (A-Z)
      if (selectedCategoryId != null) {
        final selectedCategory = categories.firstWhere(
          (cat) => cat.id == selectedCategoryId,
          orElse: () => CategoryModel(id: '', title: '', image: ''),
        );

        if (selectedCategory.title.toLowerCase().contains('number')) {
          videoList.sort((a, b) {
            // Extract numeric values from titles
            final aNum =
                int.tryParse(a.title.replaceAll(RegExp(r'[^0-9]'), ''));
            final bNum =
                int.tryParse(b.title.replaceAll(RegExp(r'[^0-9]'), ''));

            if (aNum != null && bNum != null) {
              return aNum.compareTo(bNum);
            }
            // Fallback to alphabetical if not numeric
            return a.title.compareTo(b.title);
          });
        } else if (selectedCategory.title.toLowerCase().contains('alphabet')) {
          // Remove duplicates based on title
          final seen = <String>{};
          videoList.removeWhere(
              (video) => !seen.add(video.title.trim().toUpperCase()));

          // Sort alphabetically A-Z
          videoList.sort((a, b) {
            return a.title.compareTo(b.title);
          });
        }
      }

      setState(() {
        allVideos = videoList;
        isSearching = false;
        searchController.clear();
      });
    } catch (e) {
      debugPrint("Error fetching videos: $e");
    }
  }

  void onCategoryTap(String? categoryId) {
    setState(() {
      selectedCategoryId = categoryId;
      isSearching = false;
      searchController.clear();
    });
    fetchVideos();
  }

  void onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (query.isEmpty) {
        setState(() {
          isSearching = false;
          filteredVideos.clear();
        });
      } else {
        setState(() {
          filteredVideos = allVideos
              .where((video) =>
                  video.title.toLowerCase().contains(query.toLowerCase()))
              .toList();
          isSearching = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFF1E1C60),
      body: Stack(
        children: [
          // === MAIN SCROLLABLE CONTENT ===
          SingleChildScrollView(
            child: Container(
              height: screenHeight,
              color: const Color(0xFFF8EDF8),
              padding: const EdgeInsets.only(top: 100), // space for overlay nav
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Categories Section ---
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      'Categories',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),

                  SizedBox(
                    height: 100,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return CategoryChip(
                            label: 'All',
                            imageUrl: null,
                            selected: selectedCategoryId == null,
                            onTap: () => onCategoryTap(null),
                          );
                        }
                        final category = categories[index - 1];
                        return CategoryChip(
                          label: category.title,
                          imageUrl: category.image,
                          selected: selectedCategoryId == category.id,
                          onTap: () => onCategoryTap(category.id),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 10),

                  // --- Learn with Video Section ---
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      'Learn with Video',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Divider(height: 1),
                  ),

                  // --- Video Grid ---
                  // Use Expanded inside Column (inside container with fixed height)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: videosToDisplay.isEmpty
                          ? const Center(child: Text('loading videos...'))
                          : GridView.builder(
                              itemCount: videosToDisplay.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 0.75,
                              ),
                              itemBuilder: (context, index) {
                                final video = videosToDisplay[index];
                                return GestureDetector(
                                  onTap: () {
                                    // Open dialog immediately (thumbnail shows while initializing)
                                    showDialog(
                                      context: context,
                                      builder: (_) =>
                                          VideoPlayerDialog(video: video),
                                    );
                                  },
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: SizedBox(
                                          height: 120,
                                          width: double.infinity,
                                          child: Image.network(
                                            video.thumbnail,
                                            fit: BoxFit.cover,
                                            loadingBuilder: (context, child,
                                                loadingProgress) {
                                              if (loadingProgress == null) {
                                                return child;
                                              }
                                              return const Center(
                                                  child:
                                                      CircularProgressIndicator());
                                            },
                                            errorBuilder: (context, error,
                                                    stackTrace) =>
                                                const Center(
                                                    child: Icon(Icons
                                                        .image_not_supported)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        video.title,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        softWrap: false,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // === OVERLAY NAVIGATION BAR ===
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.arrow_back, color: Colors.black),
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const FSLApp()),
                          (route) => false,
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 45,
                        child: TextField(
                          controller: searchController,
                          onChanged: onSearchChanged,
                          decoration: InputDecoration(
                            hintText: 'Search videos...',
                            prefixIcon: const Icon(Icons.search),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 10),
                            filled: true,
                            fillColor: const Color.fromARGB(0, 4, 3, 79),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: const BorderSide(
                                  color: Colors.black, width: 1.0),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: const BorderSide(
                                  color: Color.fromARGB(255, 55, 101, 217),
                                  width: 1.0),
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
        ],
      ),
    );
  }
}
