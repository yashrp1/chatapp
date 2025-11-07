import 'dart:math';
import 'package:flutter/material.dart';

class QuizStaticScreen extends StatefulWidget {
  const QuizStaticScreen({
    super.key,
    required this.userId,
    required this.userName,
    required this.onBack,
  });

  final String userId;
  final String userName;
  final VoidCallback onBack;

  @override
  State<QuizStaticScreen> createState() => _QuizStaticScreenState();
}

class _QuizStaticScreenState extends State<QuizStaticScreen> {
  static final List<Map<String, dynamic>> _predefinedQuizzes = [
    {
      'title': 'General Knowledge',
      'questions': [
        {
          'text': 'What is the capital of France?',
          'options': ['Paris', 'London', 'Berlin', 'Rome'],
          'correct': 0,
        },
        {
          'text': 'Which planet is known as the Red Planet?',
          'options': ['Earth', 'Mars', 'Jupiter', 'Venus'],
          'correct': 1,
        },
        {
          'text': 'Who wrote Hamlet?',
          'options': ['Charles Dickens', 'William Shakespeare', 'Mark Twain', 'Leo Tolstoy'],
          'correct': 1,
        },
        {
          'text': 'What is H2O commonly known as?',
          'options': ['Salt', 'Hydrogen', 'Water', 'Oxygen'],
          'correct': 2,
        },
        {
          'text': 'How many continents are there?',
          'options': ['5', '6', '7', '8'],
          'correct': 2,
        },
      ],
    },
    {
      'title': 'Science & Technology',
      'questions': [
        {
          'text': 'Which language runs in a web browser?',
          'options': ['Java', 'C', 'Python', 'JavaScript'],
          'correct': 3,
        },
        {
          'text': 'What does CPU stand for?',
          'options': [
            'Central Process Unit',
            'Central Processing Unit',
            'Computer Personal Unit',
            'Central Processor Utility'
          ],
          'correct': 1,
        },
        {
          'text': 'What is the boiling point of water at sea level?',
          'options': ['90°C', '95°C', '100°C', '105°C'],
          'correct': 2,
        },
        {
          'text': 'Which data structure uses FIFO?',
          'options': ['Stack', 'Queue', 'Tree', 'Graph'],
          'correct': 1,
        },
        {
          'text': 'What is the speed of light?',
          'options': ['300,000 km/s', '150,000 km/s', '450,000 km/s', '600,000 km/s'],
          'correct': 0,
        },
      ],
    },
    {
      'title': 'Geography',
      'questions': [
        {
          'text': 'Which ocean is the largest?',
          'options': ['Atlantic', 'Indian', 'Pacific', 'Arctic'],
          'correct': 2,
        },
        {
          'text': 'What is the longest river in the world?',
          'options': ['Amazon', 'Nile', 'Mississippi', 'Yangtze'],
          'correct': 1,
        },
        {
          'text': 'Which country has the most population?',
          'options': ['India', 'USA', 'China', 'Russia'],
          'correct': 2,
        },
        {
          'text': 'What is the smallest country in the world?',
          'options': ['Monaco', 'Vatican City', 'San Marino', 'Liechtenstein'],
          'correct': 1,
        },
      ],
    },
    {
      'title': 'Sports',
      'questions': [
        {
          'text': 'Which soccer team won the FIFA World Cup for the first time?',
          'options': ['Uruguay', 'Brazil', 'Italy', 'Germany'],
          'correct': 0,
        },
        {
          'text': 'How many players are on a basketball team on the court?',
          'options': ['4', '5', '6', '7'],
          'correct': 1,
        },
        {
          'text': 'What is the duration of a standard football match?',
          'options': ['80 minutes', '90 minutes', '100 minutes', '120 minutes'],
          'correct': 1,
        },
        {
          'text': 'Which sport is played at Wimbledon?',
          'options': ['Football', 'Tennis', 'Cricket', 'Golf'],
          'correct': 1,
        },
      ],
    },
  ];

  int? _selectedQuizIndex;
  int _currentQuestionIndex = 0;
  int? _selectedAnswerIndex;
  bool _submitted = false;
  bool _finished = false;
  int _questionStartMs = 0;
  final List<double> _questionTimes = [];
  int _correctAnswers = 0;

  @override
  void initState() {
    super.initState();
  }

  void _startQuiz(int index) {
    setState(() {
      _selectedQuizIndex = index;
      _currentQuestionIndex = 0;
      _selectedAnswerIndex = null;
      _submitted = false;
      _finished = false;
      _questionTimes.clear();
      _correctAnswers = 0;
      _questionStartMs = DateTime.now().millisecondsSinceEpoch;
    });
  }

  void _selectAnswer(int index) {
    if (!_submitted) {
      setState(() => _selectedAnswerIndex = index);
    }
  }

  void _submitAnswer() {
    if (_selectedAnswerIndex == null || _selectedQuizIndex == null) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final timeTaken = (now - _questionStartMs) / 1000.0;
    _questionTimes.add(timeTaken);

    final quiz = _predefinedQuizzes[_selectedQuizIndex!];
    final question = quiz['questions'][_currentQuestionIndex];
    final isCorrect = _selectedAnswerIndex == question['correct'];

    if (isCorrect) _correctAnswers++;

    setState(() => _submitted = true);

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      if (_currentQuestionIndex + 1 < (quiz['questions'] as List).length) {
        setState(() {
          _currentQuestionIndex++;
          _selectedAnswerIndex = null;
          _submitted = false;
          _questionStartMs = DateTime.now().millisecondsSinceEpoch;
        });
      } else {
        setState(() => _finished = true);
      }
    });
  }

  void _resetQuiz() {
    setState(() {
      _selectedQuizIndex = null;
      _currentQuestionIndex = 0;
      _selectedAnswerIndex = null;
      _submitted = false;
      _finished = false;
      _questionTimes.clear();
      _correctAnswers = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedQuizIndex == null) {
      return Container(
        color: Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Static Quizzes',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),
                    ...List.generate(_predefinedQuizzes.length, (index) {
                      final quiz = _predefinedQuizzes[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: InkWell(
                            onTap: () => _startQuiz(index),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.deepPurple.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.quiz, color: Colors.deepPurple, size: 32),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          quiz['title'],
                                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${(quiz['questions'] as List).length} Questions',
                                          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_ios, color: Colors.grey.shade400, size: 20),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_finished) {
      final totalTime = _questionTimes.fold<double>(0, (a, b) => a + b);
      final quiz = _predefinedQuizzes[_selectedQuizIndex!];
      final totalQuestions = (quiz['questions'] as List).length;

      return Container(
        color: Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.emoji_events, size: 80, color: Colors.amber),
                      const SizedBox(height: 20),
                      const Text(
                        'Quiz Complete!',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Correct Answers: $_correctAnswers / $totalQuestions',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Total Time: ${totalTime.toStringAsFixed(2)}s',
                        style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 40),
                      ElevatedButton(
                        onPressed: _resetQuiz,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                        ),
                        child: const Text('Back to Quizzes'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final quiz = _predefinedQuizzes[_selectedQuizIndex!];
    final questions = quiz['questions'] as List;
    final question = questions[_currentQuestionIndex];
    final questionText = question['text'] as String;
    final options = question['options'] as List<String>;
    final totalQuestions = questions.length;

    return Container(
      color: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Question ${_currentQuestionIndex + 1} / $totalQuestions',
                      style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        questionText,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildTimerBar(),
                    const SizedBox(height: 20),
                    ...List.generate(options.length, (index) {
                      final letters = ['A', 'B', 'C', 'D'];
                      final selected = _selectedAnswerIndex == index;
                      final isCorrect = !_submitted ? false : index == question['correct'];
                      final showCorrect = _submitted && isCorrect;
                      final showWrong = _submitted && selected && !isCorrect;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () => _selectAnswer(index),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                            decoration: BoxDecoration(
                              color: showCorrect
                                  ? Colors.green.shade50
                                  : showWrong
                                      ? Colors.red.shade50
                                      : selected
                                          ? Colors.blue.shade50
                                          : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: showCorrect
                                    ? Colors.green
                                    : showWrong
                                        ? Colors.red
                                        : selected
                                            ? Colors.blue
                                            : Colors.grey.shade300,
                                width: 2,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: showCorrect
                                      ? Colors.green
                                      : showWrong
                                          ? Colors.red
                                          : selected
                                              ? Colors.blue
                                              : Colors.deepPurple.shade100,
                                  child: Text(
                                    letters[index],
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(options[index], style: const TextStyle(fontSize: 16))),
                                if (showCorrect) const Icon(Icons.check_circle, color: Colors.green),
                                if (showWrong) const Icon(Icons.cancel, color: Colors.red),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _submitted ? null : (_selectedAnswerIndex != null ? _submitAnswer : null),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: Text(_submitted ? 'Next Question' : 'Submit Answer'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _finished ? null : (_selectedQuizIndex == null ? widget.onBack : _resetQuiz),
          ),
          Expanded(
            child: Text(
              _selectedQuizIndex == null
                  ? 'Static Quizzes'
                  : _finished
                      ? 'Results'
                      : _predefinedQuizzes[_selectedQuizIndex!]['title'],
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.deepPurple.shade100,
            child: Text(
              widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.deepPurple, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerBar() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: DateTime.now().millisecondsSinceEpoch.toDouble()),
      duration: const Duration(milliseconds: 300),
      builder: (context, value, _) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final elapsed = max(0, now - _questionStartMs) / 1000.0;
        return Row(
          children: [
            const Text('Time: ', style: TextStyle(fontWeight: FontWeight.bold)),
            Expanded(
              child: LinearProgressIndicator(
                value: (elapsed % 30) / 30,
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.orange),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${elapsed.toStringAsFixed(1)}s',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
            ),
          ],
        );
      },
      onEnd: () {
        if (mounted && !_submitted && !_finished) {
          setState(() {});
        }
      },
    );
  }
}

