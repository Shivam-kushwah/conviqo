import 'package:flutter/material.dart';

import '../../../core/widgets/authed_image.dart';

class MediaViewerScreen extends StatelessWidget {
  final int attachmentId;
  final String title;

  const MediaViewerScreen({
    super.key,
    required this.attachmentId,
    this.title = '',
  });

  void _todo(BuildContext context, String what) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text('$what — coming soon')));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(title, style: const TextStyle(fontSize: 16)),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: AuthedImage(attachmentId: attachmentId, fit: BoxFit.contain),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _action(context, Icons.download_outlined, 'Save'),
              _action(context, Icons.share_outlined, 'Share'),
              _action(context, Icons.favorite_border, 'Like'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(BuildContext context, IconData icon, String label) {
    return TextButton.icon(
      onPressed: () => _todo(context, label),
      icon: Icon(icon, color: Colors.white),
      label: Text(label, style: const TextStyle(color: Colors.white)),
    );
  }
}
