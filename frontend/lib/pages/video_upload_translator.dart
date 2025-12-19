// upload_translator_page.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;

// ignore: constant_identifier_names
const String BACKEND_URL = "http://10.10.10.8:8000/translator/predict/";

class UploadTranslatorPage extends StatefulWidget {
  const UploadTranslatorPage({super.key});

  @override
  State createState() => _UploadTranslatorPageState();
}

class _UploadTranslatorPageState extends State<UploadTranslatorPage> {
  File? _videoFile;
  bool _uploading = false;
  Map<String, dynamic>? topResult;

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
      setState(() {
        _videoFile = File(r.files.single.path!);
        topResult = null;
      });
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
      } else {
        setState(() {
          topResult = {'label': 'Error', 'prob': 0};
        });
      }
    } catch (e) {
      setState(() {
        topResult = {'label': 'Error', 'prob': 0.0};
      });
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
              if (_uploading)
                CircularProgressIndicator()
              else
                Center(child: _showResult()),
            ],
          ),
        ),
      ));
}
