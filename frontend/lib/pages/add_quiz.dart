import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class AddQuizPage extends StatefulWidget {
  const AddQuizPage({super.key});

  @override
  State<AddQuizPage> createState() => _AddQuizPageState();
}

class _AddQuizPageState extends State<AddQuizPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers =
      List.generate(4, (_) => TextEditingController());
  final TextEditingController _correctAnswerController =
      TextEditingController();
  File? _selectedVideo;
  bool _isUploading = false;
  String? _uploadedVideoUrl;

  /// Pick a video from gallery
  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final picked = await picker.pickVideo(source: ImageSource.gallery);

    if (picked != null) {
      setState(() {
        _selectedVideo = File(picked.path);
      });
    }
  }

  /// Upload video to Cloudinary and get URL
  Future<String?> _uploadVideoToCloudinary(File videoFile) async {
    const cloudName = "deyrmzn1x";
    const uploadPreset = "thesis-project";

    final url =
        Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/video/upload");

    final request = http.MultipartRequest('POST', url)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', videoFile.path));

    final response = await request.send();

    if (response.statusCode == 200) {
      final resStr = await response.stream.bytesToString();
      final data = json.decode(resStr);
      return data['secure_url'];
    } else {
      debugPrint("Cloudinary upload failed: ${response.statusCode}");
      return null;
    }
  }

  /// Save quiz data to Firestore
  Future<void> _saveQuiz() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVideo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select a video")),
      );
      return;
    }

    setState(() => _isUploading = true);

    final videoUrl = await _uploadVideoToCloudinary(_selectedVideo!);
    if (!mounted) return;

    if (videoUrl == null) {
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Video upload failed. Try again.")),
      );
      return;
    }

    final quizData = {
      'question': _questionController.text.trim(),
      'videoUrl': videoUrl,
      'options': _optionControllers.map((e) => e.text.trim()).toList(),
      'correctAnswer': _correctAnswerController.text.trim(),
    };

    await FirebaseFirestore.instance.collection('quizzes').add(quizData);
    if (!mounted) return;

    setState(() {
      _isUploading = false;
      _selectedVideo = null;
      _uploadedVideoUrl = videoUrl;
      _questionController.clear();
      for (var c in _optionControllers) {
        c.clear();
      }
      _correctAnswerController.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Quiz added successfully!")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Add Quiz"),
        backgroundColor: Colors.deepPurple,
      ),
      backgroundColor: Colors.black,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // 🧠 Question Field
              TextFormField(
                controller: _questionController,
                decoration: const InputDecoration(
                  labelText: "Question",
                  labelStyle: TextStyle(color: Colors.white),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: Colors.white),
                validator: (val) =>
                    val == null || val.isEmpty ? "Enter a question" : null,
              ),
              const SizedBox(height: 20),

              // 🎥 Video Picker
              ElevatedButton.icon(
                onPressed: _pickVideo,
                icon: const Icon(Icons.video_call),
                label: Text(_selectedVideo == null
                    ? "Select Video"
                    : "Video Selected: ${_selectedVideo!.path.split('/').last}"),
              ),

              if (_uploadedVideoUrl != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    "Uploaded: $_uploadedVideoUrl",
                    style: const TextStyle(
                        color: Colors.greenAccent, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),

              const SizedBox(height: 20),

              // 📝 Options
              for (int i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: TextFormField(
                    controller: _optionControllers[i],
                    decoration: InputDecoration(
                      labelText: "Option ${i + 1}",
                      labelStyle: const TextStyle(color: Colors.white),
                      border: const OutlineInputBorder(),
                    ),
                    style: const TextStyle(color: Colors.white),
                    validator: (val) => val == null || val.isEmpty
                        ? "Enter option ${i + 1}"
                        : null,
                  ),
                ),

              const SizedBox(height: 10),

              // ✅ Correct Answer Field (manual input)
              TextFormField(
                controller: _correctAnswerController,
                decoration: const InputDecoration(
                  labelText: "Correct Answer",
                  labelStyle: TextStyle(color: Colors.white),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: Colors.white),
                validator: (val) => val == null || val.isEmpty
                    ? "Enter the correct answer"
                    : null,
              ),

              const SizedBox(height: 25),

              // 🔘 Save Button
              _isUploading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : ElevatedButton.icon(
                      onPressed: _saveQuiz,
                      icon: const Icon(Icons.save),
                      label: const Text("Save Quiz"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 50, vertical: 16),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
