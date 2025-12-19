import 'package:frontend1/models/category_model.dart';

class VideoModel {
  final String id;
  final String title;
  final String file;
  final String thumbnail;
  final String categoryId;
  final CategoryModel? category; // optional, can be null

  VideoModel({
    required this.id,
    required this.title,
    required this.file,
    required this.thumbnail,
    required this.categoryId,
    this.category,
  });

  factory VideoModel.fromMap(Map<String, dynamic> map, String documentId) {
    return VideoModel(
      id: documentId,
      title: map['title'] ?? '',
      file: map['file'] ?? '',
      thumbnail: map['thumbnail'] ?? '',
      categoryId: map['categoryId'] ?? '',
      category: map['category'] != null
          ? CategoryModel.fromMap(
              Map<String, dynamic>.from(map['category']),
              map['category']['id'] ?? '',
            )
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'file': file,
      'thumbnail': thumbnail,
      'categoryId': categoryId,
      'category': category?.toMap(), // null-safe
    };
  }
}
