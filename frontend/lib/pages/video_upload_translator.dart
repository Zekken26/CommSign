// upload_translator_page.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:video_player/video_player.dart';

// ignore: constant_identifier_names
const String BACKEND_URL = "http://10.10.11.210:8000/translator/predict/";

class UploadTranslatorPage extends StatefulWidget {
  const UploadTranslatorPage({super.key});

  @override
  State createState() => _UploadTranslatorPageState();
}

class _UploadTranslatorPageState extends State<UploadTranslatorPage> {
  File? _videoFile;
  bool _uploading = false;
  Map<String, dynamic>? topResult;
  VideoPlayerController? _videoController;

  String _getShortFileName() {
    if (_videoFile == null) return "Pick video";
    String name = path.basename(_videoFile!.path);
    if (name.length > 20) {
      return '${name.substring(0, 17)}...';
    }
    return name;
  }

  Future<void> pickVideo() async {
    FilePickerResult? r =
        await FilePicker.platform.pickFiles(type: FileType.video);
    if (r != null && r.files.single.path != null) {
      // Dispose previous controller if exists
      await _videoController?.dispose();
      
      setState(() {
        _videoFile = File(r.files.single.path!);
        topResult = null;
      });
      
      // Initialize and play video
      _initializeAndPlayVideo();
    }
  }

  Future<void> _initializeAndPlayVideo() async {
    if (_videoFile == null) return;
    
    final controller = VideoPlayerController.file(_videoFile!);
    
    try {
      await controller.initialize();
      setState(() {
        _videoController = controller;
      });
      
      // Auto-play and loop
      controller.setLooping(true);
      controller.play();
    } catch (e) {
      debugPrint("Error initializing video: $e");
    }
  }

  Future<void> uploadVideo() async {
    if (_videoFile == null) return;
    setState(() => _uploading = true);

    var request = http.MultipartRequest('POST', Uri.parse(BACKEND_URL));
    request.files
        .add(await http.MultipartFile.fromPath('video', _videoFile!.path));

    try {
      var streamedResp = await request.send();
      var resp = await http.Response.fromStream(streamedResp);
      if (resp.statusCode == 200) {
        var jsonResp = json.decode(resp.body);
        setState(() {
          topResult = jsonResp['top'];
        });
        // Stop video when prediction is displayed
        _videoController?.setLooping(false);
        _videoController?.pause();
      } else {
        setState(() {
          topResult = {'label': 'Error', 'prob': 0};
        });
        _videoController?.setLooping(false);
        _videoController?.pause();
      }
    } catch (e) {
      setState(() {
        topResult = {'label': 'Error', 'prob': 0.0};
      });
      _videoController?.setLooping(false);
      _videoController?.pause();
    } finally {
      setState(() => _uploading = false);
    }
  }

  Widget _showResult() {
    if (topResult == null) return SizedBox.shrink();

    String topClass = topResult!['label'] ?? "Unknown";
    double topProb = ((topResult!['prob'] as num?) ?? 0.0).toDouble() * 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(height: 120),
        Text(
          "Predicted Sign:",
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        Text(
          topClass,
          style: TextStyle(
              fontSize: 28, fontWeight: FontWeight.bold, color: Colors.green),
        ),
        SizedBox(height: 250),
        Text(
          "Confidence: ${topProb.toStringAsFixed(2)}%",
          style: TextStyle(fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildVideoPlayer() {
    if (_videoController == null || !_videoController!.value.isInitialized) {
      return SizedBox.shrink();
    }

    return Container(
      margin: EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
      ),
      child: AspectRatio(
        aspectRatio: _videoController!.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(_videoController!),
            if (!_videoController!.value.isPlaying)
              Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 50,
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
        title: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(
            "Video translator",
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
        ),
      ),
      body: Padding(
        padding: EdgeInsets.all(40),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _uploading ? null : pickVideo,
                      icon: Icon(Icons.video_library),
                      label: Text(_getShortFileName()),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _videoFile != null && !_uploading
                          ? uploadVideo
                          : null,
                      icon: Icon(Icons.cloud_upload),
                      label:
                          _uploading ? Text("Processing...") : Text("Upload"),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 30),
              // Display video player if video is selected
              if (_videoFile != null && topResult == null)
                _buildVideoPlayer(),
              if (_uploading)
                CircularProgressIndicator()
              else
                Center(child: _showResult()),
            ],
          ),
        ),
      ));
}
