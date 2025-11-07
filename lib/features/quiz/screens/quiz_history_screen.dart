import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

class QuizHistoryScreen extends StatefulWidget {
  const QuizHistoryScreen({
    super.key,
    required this.userId,
    required this.userName,
    this.onBack,
  });

  final String userId;
  final String userName;
  final VoidCallback? onBack;

  @override
  State<QuizHistoryScreen> createState() => _QuizHistoryScreenState();
}

class _QuizHistoryScreenState extends State<QuizHistoryScreen> {
  final DatabaseReference _quizRef = FirebaseDatabase.instance.ref('quiz');
  final DatabaseReference _answersRef = FirebaseDatabase.instance.ref('quizAnswers');
  String? _selectedQuizId; // Track which quiz result is expanded

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        textSelectionTheme: const TextSelectionThemeData(
          selectionColor: Colors.transparent,
          selectionHandleColor: Colors.transparent,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.black87),
            onPressed: widget.onBack ?? () => Navigator.of(context).pop(),
          ),
          title: const Text(
            'Quiz History',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: Colors.deepPurple.shade100,
                child: Text(
                  widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.deepPurple, fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
        body: _buildHistoryList(),
      ),
    );
  }

  Widget _buildHistoryList() {
    return StreamBuilder<DatabaseEvent>(
      stream: _quizRef.child('history').onValue,
      builder: (context, historySnapshot) {
        if (!historySnapshot.hasData || historySnapshot.data!.snapshot.value == null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'No quiz history yet',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Complete some quizzes to see your history here',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        final historyData = historySnapshot.data!.snapshot.value as Map;
        final historyList = <Map<String, dynamic>>[];

        historyData.forEach((key, questionData) {
          if (questionData is Map) {
            final data = Map<String, dynamic>.from(questionData);
            // Use the questionId from data if available, otherwise use the key
            final questionId = data['questionId'] as String? ?? key as String;
            historyList.add({
              'questionId': questionId,
              ...data,
            });
          }
        });

        // Sort by timestamp (newest first)
        historyList.sort((a, b) {
          final aTime = (a['startTime'] as num?)?.toInt() ?? 0;
          final bTime = (b['startTime'] as num?)?.toInt() ?? 0;
          return bTime.compareTo(aTime);
        });

        if (historyList.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'No quiz history yet',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          );
        }

        // For each quiz in history, check if user has answered it
        return StreamBuilder<DatabaseEvent>(
          stream: _answersRef.onValue,
          builder: (context, answersSnapshot) {
            // Filter to only show quizzes the user has answered
            final answeredQuizzes = <Map<String, dynamic>>[];
            
            for (final quiz in historyList) {
              final questionId = quiz['questionId'] as String?;
              if (questionId == null || questionId.isEmpty) continue;
              
              // Check if user has an answer for this question
              if (answersSnapshot.hasData && answersSnapshot.data!.snapshot.value != null) {
                final allAnswers = answersSnapshot.data!.snapshot.value;
                if (allAnswers is Map) {
                  final questionAnswers = allAnswers[questionId];
                  if (questionAnswers is Map) {
                    final userAnswer = questionAnswers[widget.userId];
                    if (userAnswer is Map) {
                      // User has answered this quiz
                      answeredQuizzes.add({
                        ...quiz,
                        'userAnswer': Map<String, dynamic>.from(userAnswer),
                      });
                    }
                  }
                }
              }
            }

            if (answeredQuizzes.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history, size: 64, color: Colors.grey.shade400),
                    const SizedBox(height: 16),
                    Text(
                      'No answered quizzes yet',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Answer some quizzes to see your history here',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Header card
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.history,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Quiz History',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${answeredQuizzes.length} quiz${answeredQuizzes.length != 1 ? 'zes' : ''} completed',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.white.withOpacity(0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Quiz Results List (showing stats only, not questions)
                ...answeredQuizzes.map((quiz) {
                  final questionId = quiz['questionId'] as String? ?? '';
                  final startTime = (quiz['startTime'] as num?)?.toInt();
                  final userAnswer = quiz['userAnswer'] as Map<String, dynamic>?;
                  final isCorrect = userAnswer?['isCorrect'] == true;
                  
                  String timeStr = 'Unknown time';
                  if (startTime != null) {
                    final date = DateTime.fromMillisecondsSinceEpoch(startTime);
                    timeStr = '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
                  }

                  final isExpanded = _selectedQuizId == questionId;

                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedQuizId = isExpanded ? null : questionId;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isCorrect ? Colors.green.shade50 : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isCorrect ? Colors.green.shade300 : Colors.red.shade300,
                            width: 2,
                          ),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isCorrect ? Colors.green : Colors.red,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    isCorrect ? Icons.check_circle : Icons.cancel,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: isCorrect ? Colors.green.shade100 : Colors.red.shade100,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              isCorrect ? 'Correct Answer' : 'Wrong Answer',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: isCorrect ? Colors.green.shade700 : Colors.red.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        timeStr,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  isExpanded ? Icons.expand_less : Icons.expand_more,
                                  color: Colors.grey.shade600,
                                ),
                              ],
                            ),
                            if (isExpanded) ...[
                              const SizedBox(height: 16),
                              _buildQuizResultDetails(quiz),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildQuizResultDetails(Map<String, dynamic> quiz) {
    final questionId = quiz['questionId'] as String? ?? '';
    final questionText = quiz['questionText'] as String? ?? 'Unknown Question';
    final userAnswer = quiz['userAnswer'] as Map<String, dynamic>?;
    final isCorrect = userAnswer?['isCorrect'] == true;
    final selectedOption = (userAnswer?['selectedOption'] as num?)?.toInt();
    final options = List<String>.from(quiz['options'] as List? ?? []);
    final correctIndex = (quiz['correctAnswerIndex'] as num?)?.toInt();
    final letters = ['A', 'B', 'C', 'D'];
    
    String answerText = 'N/A';
    if (selectedOption != null && selectedOption < options.length) {
      answerText = '${letters[selectedOption]}: ${options[selectedOption]}';
    }

    String correctAnswerText = 'N/A';
    if (correctIndex != null && correctIndex < options.length) {
      correctAnswerText = '${letters[correctIndex]}: ${options[correctIndex]}';
    }

    return StreamBuilder<DatabaseEvent>(
      stream: _answersRef.child(questionId).onValue,
      builder: (context, snapshot) {
        int totalAnswers = 0;
        int correctAnswers = 0;
        Map<String, dynamic>? allAnswersData;

        if (snapshot.hasData && snapshot.data!.snapshot.value is Map) {
          allAnswersData = Map<String, dynamic>.from(snapshot.data!.snapshot.value as Map);
          totalAnswers = allAnswersData.length;
          correctAnswers = allAnswersData.values.where((a) => a is Map && a['isCorrect'] == true).length;
        }

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Question (only shown in details)
              Text(
                questionText,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 16),
              // Stats summary
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text(
                          '$totalAnswers',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                          ),
                        ),
                        Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.blue.shade600,
                          ),
                        ),
                      ],
                    ),
                    Container(width: 1, height: 30, color: Colors.blue.shade200),
                    Column(
                      children: [
                        Text(
                          '$correctAnswers',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade700,
                          ),
                        ),
                        Text(
                          'Correct',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green.shade600,
                          ),
                        ),
                      ],
                    ),
                    Container(width: 1, height: 30, color: Colors.blue.shade200),
                    Column(
                      children: [
                        Text(
                          '${totalAnswers - correctAnswers}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade700,
                          ),
                        ),
                        Text(
                          'Wrong',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.red.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Your answer details
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Answer',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          answerText,
                          style: TextStyle(
                            fontSize: 14,
                            color: isCorrect ? Colors.green.shade700 : Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isCorrect) ...[
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Correct Answer',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            correctAnswerText,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              if (allAnswersData != null && allAnswersData.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  'Leaderboard',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...(() {
                  // Sort answers: correct first (by time), then wrong
                  final sortedAnswers = allAnswersData!.entries.toList();
                  sortedAnswers.sort((a, b) {
                    final aValue = a.value;
                    final bValue = b.value;
                    if (aValue is! Map || bValue is! Map) return 0;
                    final aAnswer = Map<String, dynamic>.from(aValue);
                    final bAnswer = Map<String, dynamic>.from(bValue);
                    final aCorrect = aAnswer['isCorrect'] == true;
                    final bCorrect = bAnswer['isCorrect'] == true;
                    if (aCorrect && !bCorrect) return -1;
                    if (!aCorrect && bCorrect) return 1;
                    if (aCorrect && bCorrect) {
                      final aTime = (aAnswer['timeTaken'] as num?)?.toDouble() ?? double.infinity;
                      final bTime = (bAnswer['timeTaken'] as num?)?.toDouble() ?? double.infinity;
                      return aTime.compareTo(bTime);
                    }
                    return 0;
                  });
                  return sortedAnswers;
                })().asMap().entries.map((entry) {
                  final index = entry.key;
                  final userId = entry.value.key;
                  final answerValue = entry.value.value;
                  final answer = answerValue is Map 
                      ? Map<String, dynamic>.from(answerValue) 
                      : <String, dynamic>{};
                  final userName = answer['userName'] as String? ?? 'Unknown';
                  final isUserCorrect = answer['isCorrect'] == true;
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isUserCorrect ? Colors.green.shade50 : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isUserCorrect ? Colors.green.shade200 : Colors.red.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: isUserCorrect
                                ? (index < 3 ? Colors.amber : Colors.green)
                                : Colors.red.shade300,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            userName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Icon(
                          isUserCorrect ? Icons.check_circle : Icons.cancel,
                          color: isUserCorrect ? Colors.green : Colors.red,
                          size: 18,
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }
}

