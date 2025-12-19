class CategoryModel {
  final String id; // <--- ADDED: Stores the Firestore Document ID
  final String title;
  final String image; // Cloudinary URL for category image

  CategoryModel({
    required this.id, // <--- ADDED
    required this.title,
    required this.image,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'image': image,
    };
  }

  // Factory to convert Firestore Map to CategoryModel
  factory CategoryModel.fromMap(Map<String, dynamic> map, String documentId) {
    return CategoryModel(
      id: documentId, // Use the Firestore document ID
      title: map['title'] ?? '',
      image: map['image'] ?? 'https://via.placeholder.com/100',
    );
  }
}