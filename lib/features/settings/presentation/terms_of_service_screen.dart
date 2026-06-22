import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  static const List<(String, String)> _sections = [
    (
      '1. Free & open source',
      'Conviqo is a free, open-source project created and maintained by Shivam '
          'Kushwah. You may use, study, modify, and share it under the terms of '
          'its open-source license, at no cost.',
    ),
    (
      '2. Educational purpose',
      'Conviqo is built and shared for educational and personal use — to learn '
          'and demonstrate how a real-time chat application works. It is not a '
          'commercial product and comes with no service guarantees.',
    ),
    (
      '3. Acceptable use',
      'Use Conviqo ethically and lawfully. You agree not to use it to harass, '
          'spam, impersonate, or harm others, to share unlawful content, or to '
          'infringe anyone\'s rights. The project does not endorse or promote any '
          'security exploits, hacking, or other malpractice.',
    ),
    (
      '4. Your content',
      'You are solely responsible for the messages, media, and other content you '
          'send through the app. You retain ownership of your content; you are '
          'responsible for having the right to share it.',
    ),
    (
      '5. Privacy & local data',
      'Your chat wallpaper, font choice, and notification settings are stored '
          'only on your device and are removed when you uninstall the app — they '
          'are never uploaded. Messages are delivered through the server you '
          'connect to; review that operator\'s policy for how your data is '
          'handled in transit and at rest.',
    ),
    (
      '6. No warranty & liability',
      'The software is provided "AS IS", without warranty of any kind — express '
          'or implied — including merchantability or fitness for a particular '
          'purpose. To the fullest extent permitted by law, the author is not '
          'liable for any damages arising from its use. You use it at your own '
          'risk.',
    ),
    (
      '7. Changes to these terms',
      'These terms may be updated as the project evolves. Continued use after a '
          'change means you accept the updated terms.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Terms of Service',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'By using Conviqo you agree to the following terms.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          for (final (title, body) in _sections) ...[
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }
}
