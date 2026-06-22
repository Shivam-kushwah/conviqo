import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../chat/domain/message.dart';
import 'file_repository.dart';

Future<void> openAttachment(BuildContext context, Attachment attachment) async {
  final messenger = ScaffoldMessenger.of(context);
  final repo = context.read<FileRepository>();

  messenger.showSnackBar(
    const SnackBar(content: Text('Opening…'), duration: Duration(seconds: 1)),
  );

  try {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${attachment.id}_${attachment.name}'));
    if (!await file.exists() || await file.length() == 0) {
      final bytes = await repo.bytes(attachment.id);
      await file.writeAsBytes(bytes, flush: true);
    }

    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result.type == ResultType.noAppToOpen
                ? 'No app available to open this file'
                : 'Could not open file',
          ),
        ),
      );
    }
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open file')),
    );
  }
}
