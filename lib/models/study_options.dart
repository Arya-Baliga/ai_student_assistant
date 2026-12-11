/// Subjects a student can choose from.
enum Subject { general, mathematics, science, programming }

extension SubjectInfo on Subject {
  String get label {
    switch (this) {
      case Subject.general:
        return 'General';
      case Subject.mathematics:
        return 'Mathematics';
      case Subject.science:
        return 'Science';
      case Subject.programming:
        return 'Programming';
    }
  }

  /// Instruction sent to the AI for this subject.
  String get guidance {
    switch (this) {
      case Subject.general:
        return 'Help with any school or university subject.';
      case Subject.mathematics:
        return 'Focus on mathematics: show steps and reasoning clearly.';
      case Subject.science:
        return 'Focus on science: explain the underlying principles.';
      case Subject.programming:
        return 'Focus on programming: give short, correct code examples.';
    }
  }

  /// A large pool; the chat screen picks a random few each time, so students
  /// see different suggestions.
  List<String> get suggestions {
    switch (this) {
      case Subject.general:
        return const [
          'How can I study effectively for exams?',
          'Make a 5-day study plan for my finals.',
          'What is the best way to take notes in lectures?',
          'How can I stay focused while studying?',
          'Explain the Pomodoro technique and how to use it.',
          'How do I write a strong essay introduction?',
          'What is active recall and why does it work?',
          'How can I manage my time between several deadlines?',
          'Give me tips to remember what I read.',
          'How do I prepare for an oral presentation?',
          'What is spaced repetition?',
          'How can I reduce exam anxiety?',
        ];
      case Subject.mathematics:
        return const [
          'Explain the Pythagorean theorem with an example.',
          'How do I solve quadratic equations?',
          'What is a derivative in simple terms?',
          'Help me understand probability basics.',
          'What is the difference between mean, median and mode?',
          'How do I find the area under a curve?',
          'Explain what a matrix is and how to multiply two.',
          'What are prime numbers and how do I test for them?',
          'How do logarithms work?',
          'Explain permutations and combinations.',
          'What is the quadratic formula and where does it come from?',
          'How do I solve a system of two linear equations?',
        ];
      case Subject.science:
        return const [
          'How does photosynthesis work?',
          "Explain Newton's three laws of motion.",
          'What is the difference between DNA and RNA?',
          'Why is the sky blue?',
          'How do vaccines train the immune system?',
          'What is the periodic table and how is it organised?',
          'Explain the water cycle.',
          'What causes the seasons on Earth?',
          'How does natural selection work?',
          'What is the difference between an atom and a molecule?',
          'How do electric circuits work?',
          'Why do chemical reactions release or absorb heat?',
        ];
      case Subject.programming:
        return const [
          'What is the difference between a list and a map?',
          'Explain recursion with a simple example.',
          'How does object-oriented programming work?',
          'What is Big O notation?',
          'What is the difference between a stack and a queue?',
          'How does a hash table work?',
          'Explain what an API is.',
          'What are async and await used for?',
          'How do I debug my code step by step?',
          'What is the difference between == and === in programming?',
          'Explain how Git branches work.',
          'What is a database index and why use one?',
        ];
    }
  }
}

/// Ways the assistant can respond.
enum StudyMode { explain, quiz, summarize }

extension StudyModeInfo on StudyMode {
  String get label {
    switch (this) {
      case StudyMode.explain:
        return 'Explain';
      case StudyMode.quiz:
        return 'Quiz';
      case StudyMode.summarize:
        return 'Summarize';
    }
  }

  /// Instruction sent to the AI for this mode.
  String get instruction {
    switch (this) {
      case StudyMode.explain:
        return 'Explain the topic clearly, step by step, with examples.';
      case StudyMode.quiz:
        return 'Quiz mode. When the student asks about a topic, ask 3 '
            'numbered questions and do not reveal the answers yet. '
            'Only grade a reply if it clearly answers one of your quiz '
            'questions. Before saying an answer is correct, work out the '
            'correct answer yourself; if the student is wrong, say so '
            'kindly and explain. If the reply is vague, such as a single '
            'number, ask which question it answers instead of grading it. '
            'If the message is not an answer (a new topic or a normal '
            'question), do not grade it; start a new 3-question quiz on '
            'that topic.';
      case StudyMode.summarize:
        return 'Respond with a concise summary of the key points as a short '
            'bullet list.';
    }
  }
}