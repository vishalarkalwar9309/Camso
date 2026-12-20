import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'services/push_notification_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(camsoFirebaseBackgroundHandler);
  } catch (e) {
    debugPrint('[Firebase] Skipping native init (config missing): $e');
  }
  runApp(ChangeNotifierProvider(create: (_) => AppState(), child: const CamsoApp()));
}
