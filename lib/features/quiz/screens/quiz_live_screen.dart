import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/quiz_provider.dart';
import '../../../core/constants/app_constants.dart';
import 'quiz_history_screen.dart';

class LiveQuizScreen extends StatefulWidget {
  const LiveQuizScreen({
    super.key,
    this.onBack,
  });

  final VoidCallback? onBack;

  @override
  State<LiveQuizScreen> createState() => _LiveQuizScreenState();
}

class _LiveQuizScreenState extends State<LiveQuizScreen> {
  final DatabaseReference _quizRef = FirebaseDatabase.instance.ref(AppConstants.quizPath);
  final DatabaseReference _answersRef = FirebaseDatabase.instance.ref(AppConstants.quizAnswersPath);

  Map<String, dynamic>? _currentQuestion;
  int? _selectedIndex;
  int? _openTimeMs;
  bool _submitted = false;
  bool _hasSeenQuestion = false; // Track if any question has been shown
  bool? _isCorrect; // Track if the submitted answer is correct
  Map<String, dynamic>? _userAnswer; // Store user's submitted answer
  bool _showExpiredResult = false; // Show result for 2 seconds after expiration

  @override
  void initState() {
    super.initState();
    _quizRef.child('currentQuestion').onValue.listen((event) async {
      final val = event.snapshot.value;
      
      // Check if live quiz is active
      final isLiveSnapshot = await _quizRef.child('isLive').get();
      final isLive = isLiveSnapshot.exists && isLiveSnapshot.value == true;
      
      if (val is Map) {
        final map = Map<String, dynamic>.from(val);
        final questionId = map['questionId'] as String?;
        
        // Get user from provider (will be accessed in build method)
        
        // Check if quiz has expired
        final durationSeconds = (map['durationSeconds'] as num?)?.toInt() ?? 60;
        final startTime = (map['startTime'] as num?)?.toInt();
        bool isExpired = false;
        
        if (startTime != null) {
          final now = DateTime.now().millisecondsSinceEpoch;
          final elapsed = (now - startTime) / 1000.0;
          isExpired = elapsed >= durationSeconds;
        }
        
        // Don't show question if live quiz is not started or question is expired
        if (!isLive || isExpired) {
          // If expired and user has answered, show result for 2 seconds
          // Note: User check will be done in build method
          if (isExpired) {
            bool hasSubmitted = false;
            Map<String, dynamic>? existingAnswer;
            if (questionId != null) {
              try {
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                final userId = authProvider.currentUser?.uid;
                if (userId == null) return;
                final answerSnapshot = await _answersRef.child(questionId).child(userId).get();
                if (answerSnapshot.exists && answerSnapshot.value is Map) {
                  existingAnswer = Map<String, dynamic>.from(answerSnapshot.value as Map);
                  hasSubmitted = true;
                }
              } catch (e) {
                // Ignore errors
              }
            }
            
            if (hasSubmitted && existingAnswer != null && mounted) {
              setState(() {
                _showExpiredResult = true;
                _isCorrect = existingAnswer?['isCorrect'] == true;
                _userAnswer = existingAnswer;
              });
              
              // Hide after 2 seconds
              Future.delayed(const Duration(seconds: 2), () {
                if (mounted) {
                  setState(() {
                    _showExpiredResult = false;
                    _currentQuestion = null;
                    _selectedIndex = null;
                    _submitted = false;
                    _isCorrect = null;
                    _userAnswer = null;
                    _openTimeMs = null;
                  });
                }
              });
              return;
            }
          }
          
          // Don't show old/expired questions
          if (mounted) {
            setState(() {
              _currentQuestion = null;
              _selectedIndex = null;
              _submitted = false;
              _isCorrect = null;
              _userAnswer = null;
              _openTimeMs = null;
              _showExpiredResult = false;
            });
          }
          return;
        }
        
        // Check if user has already submitted an answer for this question
        bool hasSubmitted = false;
        Map<String, dynamic>? existingAnswer;
        if (questionId != null) {
          try {
            final authProvider = Provider.of<AuthProvider>(context, listen: false);
            final user = authProvider.currentUser;
            if (user == null || user.isAdmin) {
              // Admin doesn't submit answers
              if (mounted) {
                setState(() {
                  _currentQuestion = map;
                  _quizExpired = isExpired;
                  _selectedIndex = null;
                  _submitted = false;
                  _isCorrect = null;
                  _userAnswer = null;
                  if (startTime != null) {
                    _openTimeMs = startTime;
                  } else {
                    _openTimeMs = DateTime.now().millisecondsSinceEpoch;
                  }
                  _hasSeenQuestion = true;
                });
              }
              return;
            }
            final answerSnapshot = await _answersRef.child(questionId).child(user.uid).get();
            if (answerSnapshot.exists && answerSnapshot.value is Map) {
              existingAnswer = Map<String, dynamic>.from(answerSnapshot.value as Map);
              hasSubmitted = true;
            }
          } catch (e) {
            // Ignore errors
          }
        }
        
        if (mounted) {
        setState(() {
          _currentQuestion = map;
            _quizExpired = isExpired;
            _showExpiredResult = false;
            if (hasSubmitted && existingAnswer != null) {
              _selectedIndex = (existingAnswer['selectedOption'] as num?)?.toInt();
              _submitted = true;
              _isCorrect = existingAnswer['isCorrect'] == true;
              _userAnswer = existingAnswer;
            } else {
          _selectedIndex = null;
          _submitted = false;
              _isCorrect = null;
              _userAnswer = null;
            }
            // Use startTime from question if available, otherwise use current time
            if (startTime != null) {
              _openTimeMs = startTime;
            } else {
          _openTimeMs = DateTime.now().millisecondsSinceEpoch;
            }
          _hasSeenQuestion = true; // Mark that we've seen at least one question
        });
        }
      } else {
        if (mounted) {
        setState(() {
          _currentQuestion = null;
          _selectedIndex = null;
          _submitted = false;
            _isCorrect = null;
            _userAnswer = null;
          _openTimeMs = null;
            _showExpiredResult = false;
        });
        }
      }
    });
  }


  // Admin form
  final TextEditingController _qTextController = TextEditingController();
  final List<TextEditingController> _optionsControllers =
      List.generate(4, (_) => TextEditingController());
  int _correctIndex = 0;
  int _timerDurationSeconds = 60; // Default 60 seconds
  bool _quizExpired = false;
  
  // Timer duration options
  static final List<Map<String, dynamic>> _timerOptions = [
    {'label': '15 seconds', 'value': 15},
    {'label': '30 seconds', 'value': 30},
    {'label': '1 minute', 'value': 60},
    {'label': '2 minutes', 'value': 120},
    {'label': '3 minutes', 'value': 180},
    {'label': '5 minutes', 'value': 300},
  ];

  // Static presets to quickly post (styling ref only, minimal content)
  static final List<Map<String, Object>> _presets = [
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
      'text': 'Which data structure uses FIFO?',
      'options': ['Stack', 'Queue', 'Tree', 'Graph'],
      'correct': 1,
    },
    {
      'text': 'Boiling point of water at sea level?',
      'options': ['90°C', '95°C', '100°C', '105°C'],
      'correct': 2,
    },
  ];


  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final quizProvider = Provider.of<QuizProvider>(context);
    final user = authProvider.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final isAdmin = user.isAdmin;

    return Container(
      color: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(user),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isAdmin) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.admin_panel_settings, color: Colors.orange.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Admin Mode',
                              style: TextStyle(
                                color: Colors.orange.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildLiveQuizControl(),
                      const SizedBox(height: 12),
                      StreamBuilder<DatabaseEvent>(
                        stream: _quizRef.child('isLive').onValue,
                        builder: (context, snapshot) {
                          final isLive = snapshot.hasData && 
                              snapshot.data!.snapshot.value == true;
                          if (isLive) {
                            return Column(
                              children: [
                      _buildAdminCard(),
                      const SizedBox(height: 12),
                              ],
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    _buildHistoryNavigationButton(user),
                    const SizedBox(height: 12),
                    // Combined leaderboard always visible if there are any quizzes
                    _buildCombinedLeaderboard(),
                    const SizedBox(height: 12),
                    // Show final leaderboard for the quiz that just ended
                    _buildFinalLeaderboard(),
                    const SizedBox(height: 12),
                    if (_quizExpired && !user.isAdmin) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.orange.shade700),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Quiz time has ended. Results will be shown shortly.',
                                style: TextStyle(
                                  color: Colors.orange.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _buildCurrentQuestionCard(),
                    const SizedBox(height: 12),
                    if (_submitted && _isCorrect != null) _buildUserResultCard(),
                    const SizedBox(height: 12),
                    _buildWinnerCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(UserModel user) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          if (widget.onBack != null)
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: widget.onBack,
            ),
          const Expanded(
            child: Text(
              'Live Quiz',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          // Show user name in header
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.deepPurple.shade100,
            child: Text(
              user.userName.isNotEmpty ? user.userName[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.deepPurple, fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveQuizControl() {
    return StreamBuilder<DatabaseEvent>(
      stream: _quizRef.child('isLive').onValue,
      builder: (context, snapshot) {
        final isLive = snapshot.hasData && snapshot.data!.snapshot.value == true;
        
        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
            decoration: BoxDecoration(
              color: isLive ? Colors.green.shade50 : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isLive ? Colors.green : Colors.grey.shade300,
                width: 2,
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      isLive ? Icons.flash_on : Icons.flash_off,
                      color: isLive ? Colors.green.shade700 : Colors.grey.shade700,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isLive ? 'Live Quiz Active' : 'Live Quiz Inactive',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isLive ? Colors.green.shade700 : Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isLive 
                                ? 'Users can see the live quiz indicator'
                                : 'Start a live quiz session for users',
                            style: TextStyle(
                              fontSize: 14,
                              color: isLive ? Colors.green.shade600 : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final authProvider = Provider.of<AuthProvider>(context, listen: false);
                      final currentUser = authProvider.currentUser;
                      if (currentUser != null) {
                        _toggleLiveQuiz(!isLive, currentUser);
                      }
                    },
                    icon: Icon(isLive ? Icons.stop : Icons.play_arrow),
                    label: Text(isLive ? 'Stop Live Quiz' : 'Start Live Quiz'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isLive ? Colors.red : Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _toggleLiveQuiz(bool isLive, UserModel user) async {
    if (!user.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only admin can control live quiz'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (isLive) {
      // Start live quiz
      await _quizRef.child('isLive').set(true);
    } else {
      // Stop live quiz - move current question to history before removing
      final currentQuestionSnapshot = await _quizRef.child('currentQuestion').get();
      if (currentQuestionSnapshot.exists && currentQuestionSnapshot.value is Map) {
        final currentQuestionData = Map<String, dynamic>.from(currentQuestionSnapshot.value as Map);
        final questionId = currentQuestionData['questionId'] as String?;
        if (questionId != null) {
          // Move current question to history
          await _quizRef.child('history').child(questionId).set(currentQuestionData);
        }
      }
      await _quizRef.child('isLive').set(false);
      await _quizRef.child('currentQuestion').remove();
    }
  }

  Widget _buildAdminCard() {
    return Card(
      elevation: 0,
      color: Colors.deepPurple.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Post a Question', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemBuilder: (c, i) {
                  final p = _presets[i];
                  return ActionChip(
                    label: Text('Preset ${i + 1}'),
                    onPressed: () => _postPreset(p),
                  );
                },
                separatorBuilder: (c, i) => const SizedBox(width: 8),
                itemCount: _presets.length,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _qTextController,
              decoration: const InputDecoration(labelText: 'Question text', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            for (int i = 0; i < _optionsControllers.length; i++) ...[
              TextField(
                controller: _optionsControllers[i],
                decoration: InputDecoration(labelText: 'Option ${i + 1}', border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                const Text('Correct option: '),
                DropdownButton<int>(
                  value: _correctIndex,
                  onChanged: (v) => setState(() => _correctIndex = v ?? 0),
                  items: List.generate(4, (i) => DropdownMenuItem(value: i, child: Text('Option ${i + 1}'))),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Timer duration: '),
                DropdownButton<int>(
                  value: _timerDurationSeconds,
                  onChanged: (v) => setState(() => _timerDurationSeconds = v ?? 60),
                  items: _timerOptions.map((option) => DropdownMenuItem(
                    value: option['value'] as int,
                    child: Text(option['label'] as String),
                  )).toList(),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _postQuestion,
                  icon: const Icon(Icons.send),
                  label: const Text('Post'),
                )
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentQuestionCard() {
    // Check if live quiz is active
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    if (user == null) return const SizedBox.shrink();
    
    return StreamBuilder<DatabaseEvent>(
      stream: _quizRef.child('isLive').onValue,
      builder: (context, liveSnapshot) {
        final isLive = liveSnapshot.hasData && liveSnapshot.data!.snapshot.value == true;
        
        // Don't show question if live quiz is not started
        if (!isLive) {
          return const SizedBox.shrink();
        }
        
        // Show expired result for 2 seconds if applicable
        if (_showExpiredResult && _isCorrect != null && _userAnswer != null) {
          return _buildExpiredResultCard();
        }
        
    if (_currentQuestion == null) {
          // Show waiting message if live quiz is active
          if (isLive) {
            if (user.isAdmin) {
              // Admin view - show message to post a question
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.orange, width: 2),
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.flash_on, size: 48, color: Colors.orange.shade700),
                        const SizedBox(height: 16),
                        Text(
                          'Live Quiz is Active!',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Post a question above to start the quiz',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.orange.shade600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            } else {
              // Regular user view - show waiting message
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.flash_on,
                            size: 48,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Live Quiz Active!',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Waiting for the next question...',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
          }
          
      // Only show waiting message if we've seen at least one question before
      if (!_hasSeenQuestion) {
        return const SizedBox.shrink(); // Show nothing if no questions have been shown yet
      }
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.hourglass_empty, size: 48, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                Text(
                  'Waiting for the next question...',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ),
      );
    }
        
        // Question exists - show it
        return _buildQuestionContent(user);
      },
    );
  }

  Widget _buildQuestionContent(UserModel user) {
    if (_currentQuestion == null) return const SizedBox.shrink();

    final questionText = (_currentQuestion!['questionText'] as String?) ?? '';
    final options = List<String>.from(_currentQuestion!['options'] as List);
    final correctIndex = (_currentQuestion!['correctAnswerIndex'] as num?)?.toInt();

    // Admin cannot answer - show read-only view
    if (user.isAdmin) {
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  questionText,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Admin view only - You cannot answer this question',
                        style: TextStyle(
                          color: Colors.orange.shade700,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ...List.generate(options.length, (index) {
                final letters = ['A', 'B', 'C', 'D'];
                final isCorrectOption = correctIndex != null && index == correctIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                    decoration: BoxDecoration(
                      color: isCorrectOption ? Colors.green.shade50 : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCorrectOption ? Colors.green : Colors.grey.shade300,
                        width: isCorrectOption ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: isCorrectOption ? Colors.green : Colors.deepPurple.shade100,
                          child: Text(
                            letters[index],
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            options[index],
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                        if (isCorrectOption) const Icon(Icons.check_circle, color: Colors.green, size: 24),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );
    }

    // Regular user view - can answer
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                questionText,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
              ),
            ),
            const SizedBox(height: 16),
            _buildTimerBar(user),
            const SizedBox(height: 16),
            ...List.generate(options.length, (index) {
              final letters = ['A', 'B', 'C', 'D'];
              final selected = _selectedIndex == index;
              final isCorrectOption = _submitted && correctIndex != null && index == correctIndex;
              final isWrongSelected = _submitted && selected && correctIndex != null && index != correctIndex;
              
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: (_submitted || user.isAdmin || _quizExpired) ? null : () => setState(() => _selectedIndex = index),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                    decoration: BoxDecoration(
                      color: isCorrectOption
                          ? Colors.green.shade50
                          : isWrongSelected
                              ? Colors.red.shade50
                              : selected
                                  ? Colors.blue.shade50
                                  : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCorrectOption
                            ? Colors.green
                            : isWrongSelected
                                ? Colors.red
                                : selected
                                    ? Colors.blue
                                    : Colors.grey.shade300,
                        width: (isCorrectOption || isWrongSelected || selected) ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: isCorrectOption
                              ? Colors.green
                              : isWrongSelected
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
                        Expanded(
                          child: Text(
                            options[index],
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                        if (isCorrectOption) const Icon(Icons.check_circle, color: Colors.green, size: 24),
                        if (isWrongSelected) const Icon(Icons.cancel, color: Colors.red, size: 24),
                        if (selected && !_submitted) const Icon(Icons.check_circle, color: Colors.blue, size: 24),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            if (_quizExpired) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red),
                ),
                child: Row(
                  children: [
                    Icon(Icons.timer_off, color: Colors.red.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Time\'s up! Submissions are closed.',
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_submitted || user.isAdmin || _selectedIndex == null || _quizExpired) ? null : () => _submitAnswer(user),
                child: Text(_submitted ? 'Answer Submitted' : (_quizExpired ? 'Time\'s Up' : 'Submit Answer')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerBar(UserModel user) {
    if (_currentQuestion == null) {
      return const SizedBox.shrink();
    }

    final durationSeconds = (_currentQuestion!['durationSeconds'] as num?)?.toInt() ?? 60;
    final startTime = (_currentQuestion!['startTime'] as num?)?.toInt();
    
    // Use startTime from question if available, otherwise use local _openTimeMs
    final start = startTime ?? _openTimeMs ?? DateTime.now().millisecondsSinceEpoch;
    
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: DateTime.now().millisecondsSinceEpoch.toDouble()),
      duration: const Duration(milliseconds: 100),
      builder: (context, value, _) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final elapsed = max(0, now - start) / 1000.0;
        final remaining = max(0, durationSeconds - elapsed);
        final progress = remaining / durationSeconds;
        final isExpired = remaining <= 0;
        
        // Update expired state and show result for 2 seconds
        if (isExpired && !_quizExpired && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (mounted) {
              setState(() {
                _quizExpired = true;
              });
              
              // If user has submitted, show result for 2 seconds
              if (!user.isAdmin && _submitted && _isCorrect != null) {
                setState(() {
                  _showExpiredResult = true;
                });
                
                // Hide question and result after 2 seconds
                await Future.delayed(const Duration(seconds: 2));
                if (mounted) {
                  setState(() {
                    _showExpiredResult = false;
                    _currentQuestion = null;
                    _selectedIndex = null;
                    _submitted = false;
                    _isCorrect = null;
                    _userAnswer = null;
                    _openTimeMs = null;
                  });
                }
              } else if (!user.isAdmin) {
                // If not submitted, just hide after 2 seconds
                await Future.delayed(const Duration(seconds: 2));
                if (mounted) {
                  setState(() {
                    _currentQuestion = null;
                    _selectedIndex = null;
                    _submitted = false;
                    _isCorrect = null;
                    _userAnswer = null;
                    _openTimeMs = null;
                  });
                }
              }
            }
          });
        }
        
        return Column(
          children: [
            Row(
              children: [
                Icon(
                  isExpired ? Icons.timer_off : Icons.timer,
                  color: isExpired ? Colors.red : Colors.orange,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  isExpired ? 'Time\'s Up!' : 'Time Remaining: ',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isExpired ? Colors.red : Colors.orange,
                  ),
                ),
                const Spacer(),
                Text(
                  isExpired ? '0s' : '${remaining.toInt()}s',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: isExpired ? Colors.red : Colors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(
                isExpired ? Colors.red : (progress < 0.2 ? Colors.red : Colors.orange),
              ),
                borderRadius: BorderRadius.circular(4),
              ),
          ],
        );
      },
      onEnd: () {
        if (mounted && !_submitted && !_quizExpired) {
          setState(() {});
        }
      },
    );
  }

  Widget _buildExpiredResultCard() {
    if (_isCorrect == null || _userAnswer == null) return const SizedBox.shrink();
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          color: _isCorrect! ? Colors.green.shade50 : Colors.red.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isCorrect! ? Colors.green : Colors.red,
            width: 3,
          ),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isCorrect! ? Icons.check_circle : Icons.cancel,
              color: _isCorrect! ? Colors.green : Colors.red,
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              _isCorrect! ? 'Correct Answer!' : 'Wrong Answer',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: _isCorrect! ? Colors.green.shade700 : Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Time taken: ${(_userAnswer!['timeTaken'] as num).toDouble().toStringAsFixed(2)}s',
              style: TextStyle(
                fontSize: 16,
                color: _isCorrect! ? Colors.green.shade600 : Colors.red.shade600,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Question time has ended',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserResultCard() {
    if (_isCorrect == null || _userAnswer == null) return const SizedBox.shrink();
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          color: _isCorrect! ? Colors.green.shade50 : Colors.red.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isCorrect! ? Colors.green : Colors.red,
            width: 2,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              _isCorrect! ? Icons.check_circle : Icons.cancel,
              color: _isCorrect! ? Colors.green : Colors.red,
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
            Text(
                    _isCorrect! ? 'Correct Answer!' : 'Wrong Answer',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _isCorrect! ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Time taken: ${(_userAnswer!['timeTaken'] as num).toDouble().toStringAsFixed(2)}s',
                    style: TextStyle(
                      fontSize: 14,
                      color: _isCorrect! ? Colors.green.shade600 : Colors.red.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildHistoryNavigationButton(UserModel user) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => QuizHistoryScreen(
                  userId: user.uid,
                  userName: user.userName,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.deepPurple.shade200),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.history,
                    color: Colors.deepPurple.shade700,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'View Quiz History',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'See all your answered quizzes',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.grey.shade400,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }


  Widget _buildCombinedLeaderboard() {
    return StreamBuilder<DatabaseEvent>(
      stream: _answersRef.onValue,
      builder: (context, answersSnapshot) {
        if (!answersSnapshot.hasData || answersSnapshot.data!.snapshot.value == null) {
          return const SizedBox.shrink();
        }

        final allAnswers = answersSnapshot.data!.snapshot.value as Map;
        final userStats = <String, Map<String, dynamic>>{};

        // Calculate stats for each user across ALL quizzes
        allAnswers.forEach((questionId, questionAnswers) {
          if (questionAnswers is Map) {
            questionAnswers.forEach((userId, answerData) {
              if (answerData is Map) {
                var userName = answerData['userName'] as String?;
                final isCorrect = answerData['isCorrect'] == true;
                final timeTaken = (answerData['timeTaken'] as num?)?.toDouble() ?? 0.0;
                
                if (!userStats.containsKey(userId)) {
                  userStats[userId] = {
                    'userId': userId,
                    'userName': userName ?? 'Unknown',
                    'totalAnswered': 0,
                    'totalCorrect': 0,
                    'totalWrong': 0,
                    'totalTimeForCorrect': 0.0, // Sum of time for correct answers
                    'correctAnswerCount': 0, // Count of correct answers (for average)
                  };
                }
                
                final stats = userStats[userId]!;
                // Update userName if we find a non-null one (prefer latest)
                if (userName != null && userName.isNotEmpty) {
                  stats['userName'] = userName;
                }
                stats['totalAnswered'] = (stats['totalAnswered'] as int) + 1;
                if (isCorrect) {
                  stats['totalCorrect'] = (stats['totalCorrect'] as int) + 1;
                  stats['totalTimeForCorrect'] = (stats['totalTimeForCorrect'] as double) + timeTaken;
                  stats['correctAnswerCount'] = (stats['correctAnswerCount'] as int) + 1;
                } else {
                  stats['totalWrong'] = (stats['totalWrong'] as int) + 1;
                }
              }
            });
          }
        });

        // Get unique user IDs that need names
        final userIdsNeedingNames = userStats.entries
            .where((entry) => entry.value['userName'] == 'Unknown' || 
                             (entry.value['userName'] as String).isEmpty)
            .map((entry) => entry.key)
            .toSet();

        // If we have users without names, fetch them from users collection
        if (userIdsNeedingNames.isNotEmpty) {
          return StreamBuilder<DatabaseEvent>(
            stream: FirebaseDatabase.instance.ref('users').onValue,
            builder: (context, usersSnapshot) {
              // Create a copy of userStats to update
              final updatedUserStats = Map<String, Map<String, dynamic>>.from(userStats);
              
              // Update user names from users collection
              if (usersSnapshot.hasData && usersSnapshot.data!.snapshot.value is Map) {
                final usersData = usersSnapshot.data!.snapshot.value as Map;
                for (final userId in userIdsNeedingNames) {
                  final userData = usersData[userId];
                  if (userData is Map) {
                    final name = userData['name'] as String?;
                    if (name != null && name.isNotEmpty && updatedUserStats.containsKey(userId)) {
                      updatedUserStats[userId] = Map<String, dynamic>.from(updatedUserStats[userId]!);
                      updatedUserStats[userId]!['userName'] = name;
                    }
                  }
                }
              }
              
              return _buildLeaderboardContent(updatedUserStats);
            },
          );
        }
        
        return _buildLeaderboardContent(userStats);
      },
    );
  }

  Widget _buildLeaderboardContent(Map<String, Map<String, dynamic>> userStats) {
    if (userStats.isEmpty) {
      return const SizedBox.shrink();
    }

    // Convert to list and sort by: correct answers (descending), then fastest average time (ascending)
    final leaderboard = userStats.values.toList();
    leaderboard.sort((a, b) {
      final aCorrect = a['totalCorrect'] as int;
      final bCorrect = b['totalCorrect'] as int;
      
      // Primary: Sort by number of correct answers (descending)
      if (aCorrect != bCorrect) {
        return bCorrect.compareTo(aCorrect);
      }
      
      // Secondary: If same number of correct answers, sort by fastest average time
      final aCorrectCount = a['correctAnswerCount'] as int;
      final bCorrectCount = b['correctAnswerCount'] as int;
      
      // Calculate average time for correct answers
      final aAvgTime = aCorrectCount > 0 
          ? (a['totalTimeForCorrect'] as double) / aCorrectCount 
          : double.infinity;
      final bAvgTime = bCorrectCount > 0 
          ? (b['totalTimeForCorrect'] as double) / bCorrectCount 
          : double.infinity;
      
      // Sort by average time (ascending - fastest first)
      return aAvgTime.compareTo(bAvgTime);
    });

    return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.leaderboard,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Leaderboard',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Show top 5 only during live quiz
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      ...leaderboard.take(5).toList().asMap().entries.map((entry) {
                        final index = entry.key;
                        final user = entry.value;
                        final rank = index + 1;
                        final totalCorrect = user['totalCorrect'] as int;
                        final totalAnswered = user['totalAnswered'] as int;
                        final correctCount = user['correctAnswerCount'] as int;
                        final totalTimeForCorrect = user['totalTimeForCorrect'] as double;
                        final avgTime = correctCount > 0 
                            ? (totalTimeForCorrect / correctCount).toStringAsFixed(2)
                            : 'N/A';
                        final accuracy = totalAnswered > 0 
                            ? (totalCorrect / totalAnswered * 100).toStringAsFixed(1)
                            : '0.0';
                        final userName = user['userName'] as String? ?? 'Unknown';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: rank <= 3 ? Colors.amber.shade50 : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: rank <= 3 ? Colors.amber.shade200 : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: rank <= 3 ? Colors.amber : Colors.deepPurple.shade100,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    '$rank',
                                    style: TextStyle(
                                      color: rank <= 3 ? Colors.white : Colors.deepPurple,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  userName,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$totalCorrect/$totalAnswered',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  if (totalCorrect > 0) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Avg: ${avgTime}s',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$accuracy%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.deepPurple.shade700,
                                ),
                              ),
                            ],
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

  Widget _buildFinalLeaderboard() {
    return StreamBuilder<DatabaseEvent>(
      stream: _quizRef.child('isLive').onValue,
      builder: (context, liveSnapshot) {
        final isLive = liveSnapshot.hasData && liveSnapshot.data!.snapshot.value == true;
        
        // Only show leaderboard when quiz is not live (ended) and there's no current question
        if (isLive || _currentQuestion != null) {
          return const SizedBox.shrink();
        }

        // Get the last quiz from history to show its leaderboard
        return StreamBuilder<DatabaseEvent>(
          stream: _quizRef.child('history').onValue,
          builder: (context, historySnapshot) {
            if (!historySnapshot.hasData || historySnapshot.data!.snapshot.value == null) {
              return const SizedBox.shrink();
            }

            final historyData = historySnapshot.data!.snapshot.value as Map;
            if (historyData.isEmpty) {
              return const SizedBox.shrink();
            }

            // Get the most recent quiz (last one that ended)
            final historyList = <Map<String, dynamic>>[];
            historyData.forEach((questionId, questionData) {
              if (questionData is Map) {
                historyList.add({
                  'questionId': questionId,
                  ...Map<String, dynamic>.from(questionData),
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
              return const SizedBox.shrink();
            }

            // Get the most recent quiz
            final lastQuiz = historyList[0];
            final lastQuestionId = lastQuiz['questionId'] as String?;
            if (lastQuestionId == null) {
              return const SizedBox.shrink();
            }

            // Show leaderboard for this specific quiz only
            return StreamBuilder<DatabaseEvent>(
              stream: _answersRef.child(lastQuestionId).onValue,
              builder: (context, answersSnapshot) {
                if (!answersSnapshot.hasData || answersSnapshot.data!.snapshot.value == null) {
                  return const SizedBox.shrink();
                }

                final questionAnswers = answersSnapshot.data!.snapshot.value as Map;
                final leaderboard = <Map<String, dynamic>>[];

                // Build leaderboard for this specific quiz
                questionAnswers.forEach((userId, answerData) {
                  if (answerData is Map) {
                    final userName = answerData['userName'] as String? ?? 'Unknown';
                    final isCorrect = answerData['isCorrect'] == true;
                    final timeTaken = (answerData['timeTaken'] as num?)?.toDouble() ?? 0.0;
                    
                    leaderboard.add({
                      'userId': userId,
                      'userName': userName,
                      'isCorrect': isCorrect,
                      'timeTaken': timeTaken,
                    });
                  }
                });

                if (leaderboard.isEmpty) {
                  return const SizedBox.shrink();
                }

                // Sort: correct first (by time), then wrong
                leaderboard.sort((a, b) {
                  final aCorrect = a['isCorrect'] as bool;
                  final bCorrect = b['isCorrect'] as bool;
                  if (aCorrect && !bCorrect) return -1;
                  if (!aCorrect && bCorrect) return 1;
                  if (aCorrect && bCorrect) {
                    final aTime = a['timeTaken'] as double;
                    final bTime = b['timeTaken'] as double;
                    return aTime.compareTo(bTime);
                  }
                  return 0;
                });

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C4DFF), Color(0xFFB388FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.emoji_events,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Current Quiz Leaderboard',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Show all participants for this quiz
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Quiz Results',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...leaderboard.asMap().entries.map((entry) {
                                final index = entry.key;
                                final user = entry.value;
                                final rank = index + 1;
                                final userName = user['userName'] as String? ?? 'Unknown';
                                final isCorrect = user['isCorrect'] as bool;
                                final timeTaken = user['timeTaken'] as double;
                                final isTopThree = rank <= 3 && isCorrect;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isCorrect 
                                        ? (isTopThree ? Colors.amber.shade50 : Colors.green.shade50)
                                        : Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isCorrect 
                                          ? (isTopThree ? Colors.amber.shade200 : Colors.green.shade200)
                                          : Colors.red.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      // Rank
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: isCorrect 
                                              ? (isTopThree ? Colors.amber : Colors.green.shade300)
                                              : Colors.red.shade300,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Text(
                                            '$rank',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // User name
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              userName,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Icon(
                                                  isCorrect ? Icons.check_circle : Icons.cancel,
                                                  color: isCorrect ? Colors.green : Colors.red,
                                                  size: 16,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isCorrect ? 'Correct' : 'Wrong',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: isCorrect ? Colors.green.shade700 : Colors.red.shade700,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                if (isCorrect) ...[
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    '${timeTaken.toStringAsFixed(2)}s',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.grey.shade600,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Trophy for top 3 correct answers
                                      if (isTopThree)
                                        Icon(
                                          Icons.emoji_events,
                                          color: Colors.amber.shade700,
                                          size: 24,
                                        ),
                                    ],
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
              },
            );
          },
        );
      },
    );
  }

  Widget _buildWinnerCard() {
    return StreamBuilder<DatabaseEvent>(
      stream: _quizRef.child('winner').onValue,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
          return const SizedBox.shrink();
        }
        final winner = Map<String, dynamic>.from(snapshot.data!.snapshot.value as Map);
        final currentId = _currentQuestion != null ? _currentQuestion!['questionId'] as String : null;
        if (winner['questionId'] != currentId) {
          return const SizedBox.shrink();
        }
        return Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.emoji_events, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Winner: ${winner['name']} • Time: ${(winner['timeTaken'] as num).toDouble().toStringAsFixed(2)}s'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _postQuestion() async {
    // Verify admin status before posting
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    if (user == null || !user.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only admin can create quizzes'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final text = _qTextController.text.trim();
    final opts = _optionsControllers.map((c) => c.text.trim()).where((e) => e.isNotEmpty).toList();
    if (text.isEmpty || opts.length < 2) return;

    // Get old question before setting new one
    final oldQuestionSnapshot = await _quizRef.child('currentQuestion').get();
    String? oldQuestionId;
    Map<String, dynamic>? oldQuestionData;
    if (oldQuestionSnapshot.exists && oldQuestionSnapshot.value is Map) {
      oldQuestionData = Map<String, dynamic>.from(oldQuestionSnapshot.value as Map);
      oldQuestionId = oldQuestionData['questionId'] as String?;
    }

    final questionId = 'q${DateTime.now().millisecondsSinceEpoch}';
    final questionData = {
      'questionId': questionId,
      'questionText': text,
      'options': opts,
      'correctAnswerIndex': _correctIndex,
      'durationSeconds': _timerDurationSeconds,
      'startTime': ServerValue.timestamp,
      'createdBy': user.email,
    };
    
    await _quizRef.child('currentQuestion').set(questionData);
    
    // Move old question to history if it exists and is different
    if (oldQuestionId != null && oldQuestionData != null && oldQuestionId != questionId) {
      await _quizRef.child('history').child(oldQuestionId).set(oldQuestionData);
    }

    await _quizRef.child('winner').remove();

    _qTextController.clear();
    for (final c in _optionsControllers) {
      c.clear();
    }
    setState(() {
      _correctIndex = 0;
    });
  }

  Future<void> _postPreset(Map<String, Object> p) async {
    // Verify admin status before posting
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    if (user == null || !user.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only admin can create quizzes'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Get old question before setting new one
    final oldQuestionSnapshot = await _quizRef.child('currentQuestion').get();
    String? oldQuestionId;
    Map<String, dynamic>? oldQuestionData;
    if (oldQuestionSnapshot.exists && oldQuestionSnapshot.value is Map) {
      oldQuestionData = Map<String, dynamic>.from(oldQuestionSnapshot.value as Map);
      oldQuestionId = oldQuestionData['questionId'] as String?;
    }

    final questionId = 'q${DateTime.now().millisecondsSinceEpoch}';
    final questionData = {
      'questionId': questionId,
      'questionText': p['text'],
      'options': p['options'],
      'correctAnswerIndex': p['correct'],
      'durationSeconds': _timerDurationSeconds,
      'startTime': ServerValue.timestamp,
      'createdBy': user.email,
    };
    
    await _quizRef.child('currentQuestion').set(questionData);
    
    // Move old question to history if it exists and is different
    if (oldQuestionId != null && oldQuestionData != null && oldQuestionId != questionId) {
      await _quizRef.child('history').child(oldQuestionId).set(oldQuestionData);
    }
    
    await _quizRef.child('winner').remove();
  }

  Future<void> _submitAnswer(UserModel user) async {
    if (_currentQuestion == null || _selectedIndex == null || _openTimeMs == null || user.isAdmin || _quizExpired) return;
    final q = _currentQuestion!;
    final questionId = q['questionId'] as String;
    final correctIndex = (q['correctAnswerIndex'] as num).toInt();
    
    // Calculate time taken using question's start time for consistency
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final questionStartTime = (q['startTime'] as num?)?.toInt();
    final startTime = questionStartTime ?? _openTimeMs ?? nowMs;
    final timeTakenSeconds = max(0, nowMs - startTime) / 1000.0;
    final isCorrect = _selectedIndex == correctIndex;

    final ansRef = _answersRef.child(questionId).child(user.uid);
    final answerData = {
      'selectedOption': _selectedIndex,
      'timeTaken': timeTakenSeconds,
      'isCorrect': isCorrect,
      'userName': user.userName,
      'submittedAt': ServerValue.timestamp,
    };
    await ansRef.set(answerData);

    setState(() {
      _submitted = true;
      _isCorrect = isCorrect;
      _userAnswer = answerData;
    });

    // Only update winner if answer is correct
    // Winner is determined by fastest time among correct answers
    if (isCorrect) {
      await _maybeUpdateWinner(questionId: questionId, timeTaken: timeTakenSeconds, user: user);
    }
  }

  Future<void> _maybeUpdateWinner({required String questionId, required double timeTaken, required UserModel user}) async {
    // Only correct answers can be winners, and winner is determined by fastest time
    final winnerRef = _quizRef.child('winner');
    await winnerRef.runTransaction((mutable) {
      // If no winner exists yet, set this user as winner (they have correct answer)
      if (mutable == null) {
        return Transaction.success({
          'questionId': questionId,
          'userId': user.uid,
          'name': user.userName,
          'timeTaken': timeTaken,
        });
      }
      
      final current = Map<String, dynamic>.from(mutable as Map);
      
      // If winner is for a different question, replace it with this one
      if (current['questionId'] != questionId) {
        return Transaction.success({
          'questionId': questionId,
          'userId': user.uid,
          'name': user.userName,
          'timeTaken': timeTaken,
        });
      }
      
      // For the same question, only update if this answer is faster
      // (Both must be correct answers, which is guaranteed since this function
      // is only called for correct answers)
      final currentTime = (current['timeTaken'] as num).toDouble();
      if (timeTaken < currentTime) {
        // This user answered correctly faster than current winner
        current['userId'] = user.uid;
        current['name'] = user.userName;
        current['timeTaken'] = timeTaken;
        return Transaction.success(current);
      }
      
      // Current winner is faster, keep them
      return Transaction.abort();
    });
  }
}


