import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // En Android, google-services.json + el plugin gradle configuran la app default.
  // iOS/web requieren firebase_options.dart generado con FlutterFire CLI.
  await Firebase.initializeApp();
  runApp(const ProviderScope(child: InPosApp()));
}
