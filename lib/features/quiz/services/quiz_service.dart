import 'package:firebase_database/firebase_database.dart';
import '../../../core/constants/app_constants.dart';
import '../models/quiz_model.dart';

class QuizService {
  final DatabaseReference _quizRef = FirebaseDatabase.instance.ref(AppConstants.quizPath);
  final DatabaseReference _answersRef = FirebaseDatabase.instance.ref(AppConstants.quizAnswersPath);

  DatabaseReference get quizRef => _quizRef;
  DatabaseReference get answersRef => _answersRef;

  // Quiz control
  Future<void> setLiveStatus(bool isLive) async {
    await _quizRef.child('isLive').set(isLive);
    if (!isLive) {
      // Move current question to history before removing
      final currentQuestionSnapshot = await _quizRef.child('currentQuestion').get();
      if (currentQuestionSnapshot.exists && currentQuestionSnapshot.value is Map) {
        final currentQuestionData = Map<String, dynamic>.from(currentQuestionSnapshot.value as Map);
        final questionId = currentQuestionData['questionId'] as String?;
        if (questionId != null) {
          await _quizRef.child('history').child(questionId).set(currentQuestionData);
        }
      }
      await _quizRef.child('currentQuestion').remove();
    }
  }

  // Question management
  Future<void> postQuestion(QuizModel quiz) async {
    // Get old question before setting new one
    final oldQuestionSnapshot = await _quizRef.child('currentQuestion').get();
    String? oldQuestionId;
    Map<String, dynamic>? oldQuestionData;
    if (oldQuestionSnapshot.exists && oldQuestionSnapshot.value is Map) {
      oldQuestionData = Map<String, dynamic>.from(oldQuestionSnapshot.value as Map);
      oldQuestionId = oldQuestionData['questionId'] as String?;
    }

    final questionData = quiz.toMap();
    questionData['startTime'] = ServerValue.timestamp;
    await _quizRef.child('currentQuestion').set(questionData);

    // Move old question to history if it exists and is different
    if (oldQuestionId != null && oldQuestionData != null && oldQuestionId != quiz.questionId) {
      await _quizRef.child('history').child(oldQuestionId).set(oldQuestionData);
    }

    await _quizRef.child('winner').remove();
  }

  // Answer submission
  Future<void> submitAnswer({
    required String questionId,
    required String userId,
    required String userName,
    required int selectedOption,
    required double timeTaken,
    required bool isCorrect,
  }) async {
    final ansRef = _answersRef.child(questionId).child(userId);
    final answerData = {
      'selectedOption': selectedOption,
      'timeTaken': timeTaken,
      'isCorrect': isCorrect,
      'userName': userName,
      'submittedAt': ServerValue.timestamp,
    };
    await ansRef.set(answerData);
  }

  // Winner management
  Future<void> updateWinner({
    required String questionId,
    required String userId,
    required String userName,
    required double timeTaken,
  }) async {
    final winnerRef = _quizRef.child('winner');
    await winnerRef.runTransaction((mutable) {
      if (mutable == null) {
        return Transaction.success({
          'questionId': questionId,
          'userId': userId,
          'name': userName,
          'timeTaken': timeTaken,
        });
      }

      final current = Map<String, dynamic>.from(mutable as Map);

      if (current['questionId'] != questionId) {
        return Transaction.success({
          'questionId': questionId,
          'userId': userId,
          'name': userName,
          'timeTaken': timeTaken,
        });
      }

      final currentTime = (current['timeTaken'] as num).toDouble();
      if (timeTaken < currentTime) {
        current['userId'] = userId;
        current['name'] = userName;
        current['timeTaken'] = timeTaken;
        return Transaction.success(current);
      }

      return Transaction.abort();
    });
  }
}

