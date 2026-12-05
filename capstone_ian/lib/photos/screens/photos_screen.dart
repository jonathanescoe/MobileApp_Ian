import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../users/screens/login_screen.dart';

class PhotosScreen extends StatefulWidget {
  const PhotosScreen({super.key, required this.userId, required this.username});

  final String userId;
  final String username;

  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends State<PhotosScreen> {
  final _picker = ImagePicker();
  late final Future<Directory> _folder;
  late Future<List<File>> _photos;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _folder = _openFolder();
    _photos = _listPhotos();
  }

  Future<Directory> _openFolder() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory(
      path.join(
        documents.path,
        'place_photos',
        Uri.encodeComponent(widget.userId),
      ),
    ).create(recursive: true);
  }

  Future<List<File>> _listPhotos() async {
    final folder = await _folder;
    final files = <File>[];

    await for (final entry in folder.list(followLinks: false)) {
      if (entry is File && !entry.path.endsWith('.part')) files.add(entry);
    }

    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<void> _takePhoto() async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final folder = await _folder;
      final capture = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        imageQuality: 88,
      );
      if (capture == null || !mounted) return;

      final extension = path.extension(capture.path);
      final filename = '${DateTime.now().microsecondsSinceEpoch}$extension';
      final destination = path.join(folder.path, filename);
      final partial = File('$destination.part');

      try {
        await capture.saveTo(partial.path);
        await partial.rename(destination);
      } finally {
        if (await partial.exists()) await partial.delete();
      }

      if (mounted) setState(() => _photos = _listPhotos());
    } catch (error) {
      debugPrint('Could not save photo: $error');
      if (mounted) _showMessage('Could not save the photo. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePhoto(File photo) async {
    if (_busy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this photo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      await photo.delete();
      if (mounted) setState(() => _photos = _listPhotos());
    } catch (error) {
      debugPrint('Could not delete photo: $error');
      if (mounted) _showMessage('Could not delete the photo. Try again.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _viewPhoto(File photo) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: InteractiveViewer(
          child: Image.file(
            photo,
            fit: BoxFit.contain,
            semanticLabel: 'Saved place photo',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFEDEDED);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        centerTitle: true,
        title: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: LoginScreen.blue, width: 5),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.check_box_outlined, color: Colors.black),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: SizedBox(
              width: 100,
              child: Text(
                widget.username,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Photos', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: LoginScreen.blue,
                ),
                onPressed: _busy ? null : _takePhoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Take Photo'),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: FutureBuilder<List<File>>(
                  future: _photos,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: TextButton(
                          onPressed: () =>
                              setState(() => _photos = _listPhotos()),
                          child: const Text('Could not load photos. Retry'),
                        ),
                      );
                    }

                    final photos = snapshot.data ?? [];
                    if (photos.isEmpty) {
                      return const Center(child: Text('No saved photos yet'));
                    }

                    return GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                          ),
                      itemCount: photos.length,
                      itemBuilder: (context, index) {
                        final photo = photos[index];

                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              InkWell(
                                onTap: () => _viewPhoto(photo),
                                child: Image.file(
                                  photo,
                                  fit: BoxFit.cover,
                                  cacheWidth: 480,
                                  semanticLabel: 'Open saved place photo',
                                ),
                              ),
                              Positioned(
                                right: 4,
                                top: 4,
                                child: IconButton.filled(
                                  tooltip: 'Delete photo',
                                  onPressed: _busy
                                      ? null
                                      : () => _deletePhoto(photo),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
