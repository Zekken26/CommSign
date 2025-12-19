class Quiz {
  final String id;
  final String question;
  final String videoUrl; // NEW
  final List<String> options;
  final String correctAnswer;

  Quiz({
    required this.id,
    required this.question,
    required this.videoUrl,
    required this.options,
    required this.correctAnswer,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'question': question,
      'videoUrl': videoUrl,
      'options': options,
      'correctAnswer': correctAnswer,
    };
  }

  factory Quiz.fromMap(Map<String, dynamic> map, String documentId) {
    return Quiz(
      id: documentId,
      question: map['question'] ?? '',
      videoUrl: map['videoUrl'] ?? '', // NEW
      options: List<String>.from(map['options'] ?? []),
      correctAnswer: map['correctAnswer'] ?? '',
    );
  }
}
