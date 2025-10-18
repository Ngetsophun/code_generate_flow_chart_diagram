import 'package:flutter/material.dart';

import 'code_to_flow_chart_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Code to Flowchart',
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.blueAccent,
        scaffoldBackgroundColor: Color(0xFF1E1E1E),
      ),
      home: CodeToFlowChartScreen(),
    );
  }
}

