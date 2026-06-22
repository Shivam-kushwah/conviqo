import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/db/local_store.dart';
import 'core/network/dio_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/chat_prefs_controller.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/state/auth_provider.dart';
import 'features/call/data/call_repository.dart';
import 'features/call/data/callkit_service.dart';
import 'features/call/state/call_provider.dart';
import 'features/chat/data/message_repository.dart';
import 'features/chat/data/outbox_service.dart';
import 'features/conversations/data/conversation_repository.dart';
import 'features/conversations/state/conversations_provider.dart';
import 'features/files/data/file_repository.dart';
import 'features/notifications/data/device_repository.dart';
import 'features/notifications/fcm_service.dart';
import 'features/people/data/user_repository.dart';
import 'features/people/state/people_provider.dart';
import 'realtime/realtime_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = TokenStorage();
  final dioClient = DioClient(tokenStorage);
  final authRepository = AuthRepository(dioClient, tokenStorage);
  final authProvider = AuthProvider(authRepository);

  final conversationRepository = ConversationRepository(dioClient);
  final messageRepository = MessageRepository(dioClient);
  final userRepository = UserRepository(dioClient);
  final fileRepository = FileRepository(dioClient);
  final realtime = RealtimeClient(tokenStorage);
  final localStore = LocalStore();
  final callRepository = CallRepository(dioClient);
  final callProvider = CallProvider(
    realtime,
    localStore,
    callRepository,
    () => authProvider.user?.id,
  );
  CallKitService(
    callProvider,
    localStore,
    callRepository,
    () => authProvider.user?.id,
  ).init();
  OutboxService(
    localStore,
    messageRepository,
    realtime,
    () => authProvider.user?.id,
  ).start();
  final fcmService = FcmService(DeviceRepository(dioClient));

  final themeController = ThemeController();
  await themeController.load();

  final chatPrefs = ChatPrefsController();
  await chatPrefs.load();

  dioClient.onRefresh = authRepository.refresh;
  dioClient.onSessionExpired = authProvider.onSessionExpired;

  await fcmService.init();

  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStorage>.value(value: tokenStorage),
        Provider<DioClient>.value(value: dioClient),
        Provider<AuthRepository>.value(value: authRepository),
        Provider<ConversationRepository>.value(value: conversationRepository),
        Provider<MessageRepository>.value(value: messageRepository),
        Provider<UserRepository>.value(value: userRepository),
        Provider<FileRepository>.value(value: fileRepository),
        Provider<FcmService>.value(value: fcmService),
        Provider<LocalStore>.value(value: localStore),
        ChangeNotifierProvider<RealtimeClient>.value(value: realtime),
        ChangeNotifierProvider<CallProvider>.value(value: callProvider),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProvider<ChatPrefsController>.value(value: chatPrefs),
        ChangeNotifierProvider<ConversationsProvider>(
          create: (_) => ConversationsProvider(
            conversationRepository,
            realtime,
            localStore,
          ),
        ),
        ChangeNotifierProvider<PeopleProvider>(
          create: (_) => PeopleProvider(userRepository, conversationRepository),
        ),
      ],
      child: const ConviqoApp(),
    ),
  );
}
