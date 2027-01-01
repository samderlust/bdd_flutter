import 'package:flutter/material.dart';

void main() => runApp(const App());

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  final TextEditingController _email = TextEditingController();
  String? _user;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: _user != null
            ? Text('Welcome, $_user!')
            : Column(
                children: [
                  TextField(key: const Key('email'), controller: _email),
                  ElevatedButton(
                    key: const Key('login'),
                    onPressed: () => setState(() => _user = _email.text),
                    child: const Text('Login'),
                  ),
                ],
              ),
      ),
    ),
  );
}
