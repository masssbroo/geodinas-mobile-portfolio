import 'package:flutter/material.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(const GeoDinasApp());
}

class GeoDinasApp extends StatelessWidget {
  const GeoDinasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GEODINAS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        fontFamily: 'Roboto',
      ),
      home: const LoginScreen(),
    );
  }
}
