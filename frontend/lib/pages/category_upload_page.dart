import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import '../models/category_model.dart';

class CategoryUploadPage extends StatefulWidget {
  const CategoryUploadPage({super.key});

  @override
  State<CategoryUploadPage> createState() => _CategoryUploadPageState();
}

class _CategoryUploadPageState extends State<CategoryUploadPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _titleController = TextEditingController();
  File? _imageFile;
  bool _isUploading = false;

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
    );
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        _imageFile = File(result.files.single.path!);
      });
    }
  }

  Future<String?> _uploadToCloudinary(File file) async {
    const cloudName = 'deyrmzn1x';
    const uploadPreset = 'thesis-project';

    final uri =
        Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final response = await request.send();

    if (response.statusCode == 200) {
      final respStr = await response.stream.bytesToString();
      final url = RegExp(r'"secure_url":"(.*?)"').firstMatch(respStr)?.group(1);
      return url?.replaceAll(r'\u0026', '&');
    } else {
      debugPrint('Upload failed: ${response.statusCode}');
      return null;
    }
  }

  Future<void> _uploadCategory() async {
    if (_titleController.text.isEmpty || _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please fill all fields and select an image')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      final imageUrl = await _uploadToCloudinary(_imageFile!);
      if (!mounted) return;

      // Generate a new document reference (with ID)
      final docRef = _firestore.collection('categories').doc();
      final categoryId = docRef.id;

      final category = CategoryModel(
        id: categoryId,
        title: _titleController.text,
        image: imageUrl ?? '',
      );

      await docRef.set(category.toMap());
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Category uploaded successfully')),
      );

      _titleController.clear();
      setState(() => _imageFile = null);
    } catch (e) {
      debugPrint('Category upload error: $e');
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
      appBar: AppBar(title: const Text('Upload Category')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Category Title'),
            ),
            const SizedBox(height: 20),
            _imageFile != null
                ? Image.file(_imageFile!, height: 150)
                : ElevatedButton(
                    onPressed: _pickImage,
                    child: const Text('Select Category Image'),
                  ),
            const SizedBox(height: 20),
            _isUploading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _uploadCategory,
                    child: const Text('Upload Category'),
                  ),
          ],
        ),
      ),
    );
  }
}
