import 'package:flutter/material.dart';

import 'maps/screens/reminder_map_screen.dart';

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ReminderMapScreen(
        username: 'testmyapp',
        address: '1600 Pennsylvania Avenue NW, Washington, DC',
      ),
    ),
  );
}
