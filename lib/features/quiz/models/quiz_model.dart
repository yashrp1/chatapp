class QuizModel {
  final String questionId;
  final String questionText;
  final List<String> options;
  final int correctAnswerIndex;
  final int durationSeconds;
  final int? startTime;
  final String createdBy;

  QuizModel({
    required this.questionId,
    required this.questionText,
    required this.options,
    required this.correctAnswerIndex,
    required this.durationSeconds,
    this.startTime,
    required this.createdBy,
  });

  factory QuizModel.fromMap(Map<String, dynamic> map, String questionId) {
    return QuizModel(
      questionId: questionId,
      questionText: map['questionText'] as String? ?? '',
      options: List<String>.from(map['options'] as List? ?? []),
      correctAnswerIndex: (map['correctAnswerIndex'] as num?)?.toInt() ?? 0,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 60,
      startTime: (map['startTime'] as num?)?.toInt(),
      createdBy: map['createdBy'] as String? ?? 'admin',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'questionId': questionId,
      'questionText': questionText,
      'options': options,
      'correctAnswerIndex': correctAnswerIndex,
      'durationSeconds': durationSeconds,
      'startTime': startTime,
      'createdBy': createdBy,
    };
  }
}

class QuizAnswerModel {
  final String userId;
  final String userName;
  final int selectedOption;
  final double timeTaken;
  final bool isCorrect;
  final int? submittedAt;

  QuizAnswerModel({
    required this.userId,
    required this.userName,
    required this.selectedOption,
    required this.timeTaken,
    required this.isCorrect,
    this.submittedAt,
  });

  factory QuizAnswerModel.fromMap(Map<String, dynamic> map, String userId) {
    return QuizAnswerModel(
      userId: userId,
      userName: map['userName'] as String? ?? 'Unknown',
      selectedOption: (map['selectedOption'] as num?)?.toInt() ?? 0,
      timeTaken: (map['timeTaken'] as num?)?.toDouble() ?? 0.0,
      isCorrect: map['isCorrect'] == true,
      submittedAt: (map['submittedAt'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'selectedOption': selectedOption,
      'timeTaken': timeTaken,
      'isCorrect': isCorrect,
      'userName': userName,
      'submittedAt': submittedAt,
    };
  }
}

