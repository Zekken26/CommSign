// camera_view.dart
// Optimized camera capture with live FPS counters and ordered sending.
//
// Requirements: socket_service.dart with sendFrame(Uint8List) and sendCommand(String)

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as imglib;
import 'package:flutter/foundation.dart';
import 'socket_service.dart';

/// Capture settings
// ignore: constant_identifier_names
const int DEFAULT_SEND_FPS = 25; // target sending fps (10-15 recommended)
// ignore: constant_identifier_names
const int TARGET_SIZE = 160; // size sent to backend (matches your model)
// ignore: constant_identifier_names
const int JPEG_QUALITY = 85;

Future<Uint8List> convertYUV420ToJpegIsolate(
    Map<String, dynamic> params) async {
  // runs in isolate
  return compute(_convertFrame, params);
}

Uint8List _convertFrame(Map<String, dynamic> params) {
  try {
    final int width = params['width'] as int;
    final int height = params['height'] as int;
    final List<dynamic> planes = params['planes'] as List<dynamic>;
    final int quality = params['quality'] as int? ?? JPEG_QUALITY;
    final int targetSize = params['targetSize'] as int? ?? TARGET_SIZE;
    // rotationDegrees intentionally ignored to avoid slow rotation on device.
    // If you must rotate, prefer to rotate server-side or use native fast rotation.

    final yPlane = planes[0] as Map<String, dynamic>;
    final uPlane = planes[1] as Map<String, dynamic>;
    final vPlane = planes[2] as Map<String, dynamic>;

    final Uint8List yBytes = yPlane['bytes'] as Uint8List;
    final Uint8List uBytes = uPlane['bytes'] as Uint8List;
    final Uint8List vBytes = vPlane['bytes'] as Uint8List;

    final int yRowStride = yPlane['bytesPerRow'] as int;
    final int uRowStride = uPlane['bytesPerRow'] as int;
    final int vRowStride = vPlane['bytesPerRow'] as int;

    final int uPixelStride = uPlane['bytesPerPixel'] as int? ?? 1;
    final int vPixelStride = vPlane['bytesPerPixel'] as int? ?? 1;

    // Build a small RGB image by sampling the YUV and writing to imglib.Image.
    // Important: camera resolution is reduced (ResolutionPreset.medium) so this is affordable.
    final imglib.Image img = imglib.Image(width: width, height: height);

    for (int y = 0; y < height; y++) {
      final int uvRow = (y / 2).floor();
      final int yRow = y * yRowStride;
      for (int x = 0; x < width; x++) {
        final int uvCol = (x / 2).floor();

        final int yIndex = yRow + x;
        final int uIndex = uvRow * uRowStride + uvCol * uPixelStride;
        final int vIndex = uvRow * vRowStride + uvCol * vPixelStride;

        final int yp = yBytes[yIndex] & 0xff;
        final int up = uBytes[uIndex] & 0xff;
        final int vp = vBytes[vIndex] & 0xff;

        // YUV to RGB
        double r = yp + 1.402 * (vp - 128);
        double g = yp - 0.344136 * (up - 128) - 0.714136 * (vp - 128);
        double b = yp + 1.772 * (up - 128);

        img.setPixelRgb(
          x,
          y,
          r.clamp(0, 255).toInt(),
          g.clamp(0, 255).toInt(),
          b.clamp(0, 255).toInt(),
        );
      }
    }

// Rotate 90° clockwise to match portrait
    final imglib.Image rotated = imglib.copyRotate(img, angle: 90);

// Resize to square target
    final imglib.Image resized =
        imglib.copyResizeCropSquare(rotated, size: targetSize);

    final List<int> jpg = imglib.encodeJpg(resized, quality: quality);
    return Uint8List.fromList(jpg);
  } catch (e) {
    // isolate should return empty bytes to signal failure
    return Uint8List(0);
  }
}

class CameraView extends StatefulWidget {
  final SocketService socketService;
  final int sendFps;

  const CameraView(
      {super.key,
      required this.socketService,
      this.sendFps = DEFAULT_SEND_FPS});

  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> {
  CameraController? _controller;
  bool _isRecording = false;
  int _framesSent = 0;
  String _predictionText = "";
  bool _isProcessing = false; // Track if we're waiting for backend response
  int _framesCollected = 0; // Frames collected in backend buffer
  int _framesNeeded = 40; // Frames needed before first prediction

  // simple FPS counters
  int previewFramesReceived = 0;
  int previewFps = 0;
  int sentFramesCount = 0;
  int sentFps = 0;

  Timer? _previewFpsTimer;
  Timer? _sentFpsTimer;

  DateTime? _lastSentTime;
  final StreamController<Map<String, dynamic>> _encodeQueue =
      StreamController<Map<String, dynamic>>(sync: false);

  @override
  void initState() {
    super.initState();
    _initCamera();
    _startFpsTimers();
    _startEncodeWorker();
    _setupSocketHandlers();
  }

  void _setupSocketHandlers() {
    widget.socketService.onStatus = (s) {};
    widget.socketService.onPrediction = (pred) {
      setState(() {
        // Handle buffering progress
        if (pred["type"] == "buffering") {
          _framesCollected = pred["frames_collected"] as int? ?? 0;
          _framesNeeded = pred["frames_needed"] as int? ?? 40;
        }
        // Handle prediction result
        else if (pred["type"] == "prediction") {
          _isProcessing = false; // Clear processing state when result arrives
          _framesCollected = 40; // Buffer full after prediction
          
          // Check confidence threshold
          final confidence = pred["confidence"] as num? ?? 0;
          if (confidence < 0.6) {
            _predictionText = "Not Recognize";
          } else {
            _predictionText = pred["prediction"]?.toString() ?? "";
          }
        }
      });
    };
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      final back = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first);
      // Use medium to dramatically reduce per-frame work
      final ctrl = CameraController(back, ResolutionPreset.medium,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await ctrl.initialize();
      _controller = ctrl;

      // Start image stream
      await _controller!.startImageStream(_onImageAvailable);

      if (mounted) setState(() {});
    } catch (e) {
      debugPrint("Camera init error: $e");
    }
  }

  void _startFpsTimers() {
    // preview FPS: count preview frames per second
    _previewFpsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        previewFps = previewFramesReceived;
        previewFramesReceived = 0;
      });
    });
    // sent FPS: count frames sent per second
    _sentFpsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        sentFps = sentFramesCount;
        sentFramesCount = 0;
      });
    });
  }

  void _startEncodeWorker() {
    // Single worker ensures FIFO ordering of frames
    _encodeQueue.stream.listen((job) async {
      if (!_isRecording) return;
      final Map<String, dynamic> frameMap = job;
      try {
        final Uint8List jpeg = await convertYUV420ToJpegIsolate(frameMap);
        if (jpeg.isNotEmpty) {
          widget.socketService
              .sendFrame(jpeg); // your socket should queue/backpressure
          sentFramesCount++;
          _framesSent++;

          // Batch mode: stop at 40 frames
          if (_framesSent >= 40) {
            debugPrint("✅ Reached 40 frames - stopping capture");
            setState(() {
              _predictionText = "Processing";
              _isProcessing = true;
            });
            _stopRecordingAuto();
          }
        }
      } catch (e) {
        debugPrint("Encode/send error: $e");
      }
    }, onError: (e) {
      debugPrint("Encode queue error: $e");
    });
  }

  void _onImageAvailable(CameraImage image) {
    // This callback may be very frequent; keep it minimal.
    previewFramesReceived++;

    if (!_isRecording) return;

    final now = DateTime.now();
    final int msBetween = (1000 / widget.sendFps).round();
    if (_lastSentTime != null &&
        now.difference(_lastSentTime!).inMilliseconds < msBetween) {
      // throttle: do nothing (drop extra preview frames)
      return;
    }
    _lastSentTime = now;

    // Copy plane bytes once (cheap-ish) and push job into encoder queue.
    try {
      final planes = image.planes.map((p) {
        return {
          'bytes': Uint8List.fromList(p.bytes),
          'bytesPerRow': p.bytesPerRow,
          'bytesPerPixel': p.bytesPerPixel ?? 1,
        };
      }).toList();

      final job = {
        'width': image.width,
        'height': image.height,
        'planes': planes,
        'quality': JPEG_QUALITY,
        'targetSize': TARGET_SIZE,
      };

      if (!_encodeQueue.isClosed) _encodeQueue.add(job);
    } catch (e) {
      debugPrint("Frame copy error: $e");
    }
  }

  void _startRecording() {
    if (_isRecording) return;
    _framesSent = 0;
    _isRecording = true;
    widget.socketService.sendCommand("start");
    setState(() {});
  }

  void _stopRecordingAuto() {
    if (!_isRecording) return;
    _isRecording = false;
    widget.socketService.sendCommand("stop");
    setState(() {});
  }

  void _toggleRecording() {
    if (_isRecording) {
      _stopRecordingAuto();
    } else {
      _startRecording();
    }
  }

  @override
  void dispose() {
    _previewFpsTimer?.cancel();
    _sentFpsTimer?.cancel();
    _encodeQueue.close();
    _controller?.stopImageStream().catchError((_) {});
    _controller?.dispose();
    super.dispose();
  }

  Widget _buildOverlay() {
    return Positioned(
      bottom: 15,
      left: 0,
      right: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _infoChip("Frames sent", "$_framesSent"),
          const SizedBox(height: 6),
          if (_isRecording && _framesCollected < _framesNeeded)
            _infoChip("Buffering", "$_framesCollected/$_framesNeeded"),
          const SizedBox(height: 6),
          ElevatedButton.icon(
            icon: Icon(_isRecording ? Icons.stop : Icons.play_arrow),
            label: Text(_isRecording ? "Stop" : "Start live"),
            onPressed: _toggleRecording,
            style: ElevatedButton.styleFrom(
              backgroundColor: _isRecording ? Colors.red : Colors.green,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.black45, borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Text("$label: ",
            style: const TextStyle(color: Colors.white70, fontSize: 5)),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Camera Preview fills background
            Positioned.fill(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _controller!.value.previewSize!.height,
                  height: _controller!.value.previewSize!.width,
                  child: CameraPreview(_controller!),
                ),
              ),
            ),
            // Back button
            Positioned(
              top: 20,
              left: 20,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            // Prediction display
            if (_predictionText.isNotEmpty)
              Positioned(
                top: 50,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    _predictionText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

            // Overlay info + controls
            _buildOverlay(),
          ],
        ),
      ),
    );
  }
}
