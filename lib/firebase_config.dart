import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
Future<FirebaseApp>initializeFirebase () => Firebase.initializeApp(
  options: kIsWeb ? const FirebaseOptions(
      apiKey: "AIzaSyADu_f83vKugX0d0yRarwbuwsMLKBS9aoI",
      authDomain: "ai-student-assistant-1079b.firebaseapp.com",
      projectId: "ai-student-assistant-1079b",
      storageBucket: "ai-student-assistant-1079b.firebasestorage.app",
      messagingSenderId: "424167186517",
      appId: "1:424167186517:web:5ea11c16d46e1e3aceb4dc"):null,


);