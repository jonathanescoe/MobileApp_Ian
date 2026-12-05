import 'package:flutter/material.dart';

import 'photos/screens/photos_screen.dart';

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: PhotosScreen(userId: 'photo-preview', username: 'testmyapp'),
    ),
  );
}
