import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/files/data/file_repository.dart';
import '../theme/app_colors.dart';

class AuthedImage extends StatefulWidget {
  final int attachmentId;
  final double? width;
  final double? height;
  final BoxFit fit;

  const AuthedImage({
    super.key,
    required this.attachmentId,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  State<AuthedImage> createState() => _AuthedImageState();
}

class _AuthedImageState extends State<AuthedImage> {
  static final Map<int, Uint8List> _cache = {};
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Uint8List> _load() async {
    final cached = _cache[widget.attachmentId];
    if (cached != null) return cached;
    final bytes = await context.read<FileRepository>().bytes(
      widget.attachmentId,
    );
    _cache[widget.attachmentId] = bytes;
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _box(
            const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        if (snap.hasError || snap.data == null || snap.data!.isEmpty) {
          return _box(
            Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
          );
        }
        return Image.memory(
          snap.data!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
        );
      },
    );
  }

  Widget _box(Widget child) => Container(
    width: widget.width,
    height: widget.height,
    color: const Color(0xFFEDF1F7),
    child: child,
  );
}
