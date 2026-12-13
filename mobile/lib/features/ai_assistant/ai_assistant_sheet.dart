import 'package:flutter/material.dart';

import '../companion/presentation/kibo_chat_screen.dart';

/// Compatibility entry point forwarding AI Assistant calls to [KiboChatScreen].
class AiAssistantSheet extends StatelessWidget {
  const AiAssistantSheet({super.key});

  static Future<void> show(BuildContext context) {
    return KiboChatScreen.open(context);
  }

  @override
  Widget build(BuildContext context) {
    return const KiboChatScreen();
  }
}
