import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'src/auth_provider.dart';
import 'src/auth_repository.dart';
import 'src/login_screen.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: ChangeNotifierProvider(create: (_) => AuthProvider(AuthRepositoryImpl()), child: const LoginScreen()),
    );
  }
}
