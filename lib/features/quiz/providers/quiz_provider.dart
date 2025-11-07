import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../../core/constants/app_constants.dart';
import '../models/quiz_model.dart';
import '../services/quiz_service.dart';

class QuizProvider with ChangeNotifier {
  final QuizService _quizService = QuizService();

  bool _isLive = false;
  QuizModel? _currentQuestion;
  Map<String, QuizAnswerModel> _currentQuestionAnswers = {};
  Map<String, QuizModel> _history = {};

  bool get isLive => _isLive;
  QuizModel? get currentQuestion => _currentQuestion;
  Map<String, QuizAnswerModel> get currentQuestionAnswers => _currentQuestionAnswers;
  Map<String, QuizModel> get history => _history;

  QuizProvider() {
    _init();
  }

  void _init() {
    // Listen to live status
    _quizService.quizRef.child('isLive').onValue.listen((event) {
      _isLive = event.snapshot.value == true;
      notifyListeners();
    });

    // Listen to current question
    _quizService.quizRef.child('currentQuestion').onValue.listen((event) {
      final val = event.snapshot.value;
      if (val is Map) {
        final map = Map<String, dynamic>.from(val as Map);
        final questionId = map['questionId'] as String? ?? '';
        _currentQuestion = QuizModel.fromMap(map, questionId);
      } else {
        _currentQuestion = null;
      }
      notifyListeners();
    });

    // Listen to history
    _quizService.quizRef.child('history').onValue.listen((event) {
      final val = event.snapshot.value;
      if (val is Map) {
        _history = {};
        val.forEach((key, value) {
          if (value is Map) {
            final map = Map<String, dynamic>.from(value);
            final questionId = map['questionId'] as String? ?? key as String;
            _history[questionId] = QuizModel.fromMap(map, questionId);
          }
        });
      } else {
        _history = {};
      }
      notifyListeners();
    });
  }

  Future<void> toggleLiveStatus(bool isLive) async {
    await _quizService.setLiveStatus(isLive);
  }

  Future<void> postQuestion(QuizModel quiz) async {
    await _quizService.postQuestion(quiz);
  }

  Future<void> submitAnswer({
    required String questionId,
    required String userId,
    required String userName,
    required int selectedOption,
    required double timeTaken,
    required bool isCorrect,
  }) async {
    await _quizService.submitAnswer(
      questionId: questionId,
      userId: userId,
      userName: userName,
      selectedOption: selectedOption,
      timeTaken: timeTaken,
      isCorrect: isCorrect,
    );

    if (isCorrect) {
      await _quizService.updateWinner(
        questionId: questionId,
        userId: userId,
        userName: userName,
        timeTaken: timeTaken,
      );
    }
  }

  Stream<DatabaseEvent> getAnswersStream(String questionId) {
    return _quizService.answersRef.child(questionId).onValue;
  }

  Stream<DatabaseEvent> getAllAnswersStream() {
    return _quizService.answersRef.onValue;
  }
}

