import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:video_thumbnail/video_thumbnail.dart';

import '../models/video_model.dart';
import '../models/category_model.dart';

class VideoUploadPage extends StatefulWidget {
  const VideoUploadPage({super.key});

  @override
  State<VideoUploadPage> createState() => _VideoUploadPageState();
}

class _VideoUploadPageState extends State<VideoUploadPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _titleController = TextEditingController();

  CategoryModel? _selectedCategory; // Store selected category
  List<CategoryModel> _categories = [];

  File? _videoFile;
  Uint8List? _thumbnailBytes;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final snapshot = await _firestore.collection('categories').get();
      setState(() {
        _categories = snapshot.docs.map((doc) {
          return CategoryModel(
            id: doc.id, // Use Firestore doc ID
            title: doc['title'] ?? '',
            image: doc['image'] ?? 'https://via.placeholder.com/100',
          );
        }).toList();
      });
    } catch (e) {
      debugPrint('Error fetching categories: $e');
    }
  }

  Future<void> _pickVideo() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        _videoFile = File(result.files.single.path!);
      });

      // Generate thumbnail automatically
      final thumb = await VideoThumbnail.thumbnailData(
        video: _videoFile!.path,
        imageFormat: ImageFormat.PNG,
        maxHeight: 200,
        quality: 75,
      );

      setState(() {
        _thumbnailBytes = thumb;
      });
    }
  }

  Future<String?> _uploadToCloudinary(File file, {bool isImage = false}) async {
    const cloudName = 'deyrmzn1x';
    const uploadPreset = 'thesis-project';

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/${isImage ? "image" : "video"}/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final response = await request.send();

    if (response.statusCode == 200) {
      final respStr = await response.stream.bytesToString();
      final url = RegExp(r'"secure_url":"(.*?)"').firstMatch(respStr)?.group(1);
      return url?.replaceAll(r'\u0026', '&');
    } else {
      debugPrint('Cloudinary upload failed: ${response.statusCode}');
      return null;
    }
  }

  Future<String?> _uploadThumbnail(Uint8List bytes) async {
    const cloudName = 'deyrmzn1x';
    const uploadPreset = 'thesis-project';

    final uri =
        Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: 'thumb.png'));

    final response = await request.send();

    if (response.statusCode == 200) {
      final respStr = await response.stream.bytesToString();
      final url = RegExp(r'"secure_url":"(.*?)"').firstMatch(respStr)?.group(1);
      return url?.replaceAll(r'\u0026', '&');
    } else {
      debugPrint('Thumbnail upload failed: ${response.statusCode}');
      return null;
    }
  }

  Future<void> _uploadVideo() async {
    if (_videoFile == null ||
        _titleController.text.isEmpty ||
        _selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Please fill all fields and select video & category')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      final videoUrl = await _uploadToCloudinary(_videoFile!);
      final thumbUrl = _thumbnailBytes != null
          ? await _uploadThumbnail(_thumbnailBytes!)
          : null;
      if (!mounted) return;

      final videoData = VideoModel(
        id: '', // Firestore will generate ID
        title: _titleController.text,
        file: videoUrl ?? '',
        thumbnail: thumbUrl ?? '',
        categoryId: _selectedCategory!.id,
        category: _selectedCategory,
      );

      await _firestore.collection('videos').add(videoData.toMap());
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video uploaded successfully')),
      );

      _titleController.clear();
      setState(() {
        _videoFile = null;
        _thumbnailBytes = null;
        _selectedCategory = null;
      });
    } catch (e) {
      debugPrint('Upload failed: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload failed')),
      );
    } finally {
      setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload Video')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Video Title'),
              ),
              const SizedBox(height: 10),
              DropdownButton<CategoryModel>(
                hint: const Text('Select Category'),
                value: _selectedCategory,
                onChanged: (val) => setState(() => _selectedCategory = val),
                items: _categories.map((cat) {
                  return DropdownMenuItem<CategoryModel>(
                    value: cat,
                    child: Text(cat.title),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              _videoFile != null
                  ? Column(
                      children: [
                        Text(
                            'Video selected: ${_videoFile!.path.split('/').last}'),
                        if (_thumbnailBytes != null)
                          Image.memory(_thumbnailBytes!, height: 150),
                      ],
                    )
                  : ElevatedButton(
                      onPressed: _pickVideo,
                      child: const Text('Select Video'),
                    ),
              const SizedBox(height: 20),
              _isUploading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _uploadVideo,
                      child: const Text('Upload Video'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
