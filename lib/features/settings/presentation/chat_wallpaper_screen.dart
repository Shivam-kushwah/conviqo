import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/chat_prefs_controller.dart';

class ChatWallpaperScreen extends StatefulWidget {
  const ChatWallpaperScreen({super.key});

  @override
  State<ChatWallpaperScreen> createState() => _ChatWallpaperScreenState();
}

class _ChatWallpaperScreenState extends State<ChatWallpaperScreen> {
  bool _busy = false;

  Future<void> _choose() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final prefs = context.read<ChatPrefsController>();
    try {
      final saved = await _persist(picked.path);
      await _deleteFile(prefs.wallpaperPath, keep: saved);
      await prefs.setWallpaper(saved);
      messenger.showSnackBar(
        const SnackBar(content: Text('Wallpaper updated')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not set wallpaper')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final prefs = context.read<ChatPrefsController>();
    await _deleteFile(prefs.wallpaperPath);
    await prefs.setWallpaper(null);
  }

  Future<String> _persist(String sourcePath) async {
    final dir = await getDatabasesPath();
    final ext = p.extension(sourcePath);
    final dest = p.join(
      dir,
      'chat_wallpaper_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<void> _deleteFile(String? path, {String? keep}) async {
    if (path == null || path == keep) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final path = context.watch<ChatPrefsController>().wallpaperPath;
    final hasWallpaper = path != null && File(path).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Chat Wallpaper',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                image: hasWallpaper
                    ? DecorationImage(
                        image: FileImage(File(path)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: hasWallpaper
                  ? null
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.wallpaper_outlined,
                          size: 56,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No wallpaper set',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Stored on this device only',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _busy ? null : _choose,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.photo_library_outlined),
                    label: const Text('Choose from gallery'),
                  ),
                ),
                if (hasWallpaper) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _remove,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      label: const Text(
                        'Remove wallpaper',
                        style: TextStyle(color: AppColors.danger),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
