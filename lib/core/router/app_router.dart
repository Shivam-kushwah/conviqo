import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../db/local_store.dart';
import '../models/user.dart';

import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/auth/state/auth_provider.dart';
import '../../features/call/presentation/call_log_screen.dart';
import '../../features/call/presentation/call_screen.dart';
import '../../features/chat/data/message_repository.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/chat/state/chat_provider.dart';
import '../../features/conversations/data/conversation_repository.dart';
import '../../features/conversations/domain/conversation.dart';
import '../../features/conversations/presentation/conversations_screen.dart';
import '../../features/files/data/file_repository.dart';
import '../../features/groups/presentation/group_info_screen.dart';
import '../../features/groups/presentation/new_group_screen.dart';
import '../../features/groups/state/group_info_provider.dart';
import '../../features/people/presentation/blocked_users_screen.dart';
import '../../features/people/presentation/contact_details_screen.dart';
import '../../features/people/presentation/people_screen.dart';
import '../../features/preview/presentation/states_preview_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/settings/presentation/chat_wallpaper_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/terms_of_service_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../realtime/realtime_client.dart';
import '../widgets/home_shell.dart';

class AppRouter {
  AppRouter._();

  static GoRouter create(AuthProvider auth) {
    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: auth,
      redirect: (context, state) {
        final loc = state.matchedLocation;
        switch (auth.status) {
          case AuthStatus.unknown:
            return loc == '/splash' ? null : '/splash';
          case AuthStatus.unauthenticated:
            const authRoutes = {
              '/login',
              '/register',
              '/forgot-password',
              '/reset-password',
              '/verify-email',
            };
            return authRoutes.contains(loc) ? null : '/login';
          case AuthStatus.authenticated:
            final verified = auth.user?.emailVerified ?? true;
            if (!verified) {
              return loc == '/verify-email' ? null : '/verify-email';
            }
            if (loc == '/login' || loc == '/splash' || loc == '/verify-email') {
              return '/chats';
            }
            return null;
        }
      },
      routes: [
        GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
        GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: '/reset-password',
          builder: (_, state) =>
              ResetPasswordScreen(token: state.uri.queryParameters['token']),
        ),
        GoRoute(
          path: '/verify-email',
          builder: (_, state) =>
              VerifyEmailScreen(token: state.uri.queryParameters['token']),
        ),
        GoRoute(
          path: '/states-preview',
          builder: (_, __) => const StatesPreviewScreen(),
        ),
        GoRoute(
          path: '/profile/edit',
          builder: (_, __) => const EditProfileScreen(),
        ),
        GoRoute(
          path: '/settings/blocked',
          builder: (_, __) => const BlockedUsersScreen(),
        ),
        GoRoute(
          path: '/contact',
          builder: (context, state) {
            final user = state.extra is User ? state.extra as User : null;
            return ContactDetailsScreen(user: user);
          },
        ),
        GoRoute(
          path: '/settings/wallpaper',
          builder: (_, __) => const ChatWallpaperScreen(),
        ),
        GoRoute(
          path: '/settings/terms',
          builder: (_, __) => const TermsOfServiceScreen(),
        ),
        GoRoute(
          path: '/settings/about',
          builder: (_, __) => const AboutScreen(),
        ),
        GoRoute(path: '/call', builder: (_, __) => const CallScreen()),
        GoRoute(
          path: '/groups/new',
          builder: (_, __) => const NewGroupScreen(),
        ),
        GoRoute(
          path: '/groups/:id/info',
          builder: (context, state) {
            final id = int.parse(state.pathParameters['id']!);
            final conv = state.extra is Conversation
                ? state.extra as Conversation
                : null;
            final currentUserId = context.read<AuthProvider>().user?.id ?? -1;
            return ChangeNotifierProvider<GroupInfoProvider>(
              create: (ctx) => GroupInfoProvider(
                repository: ctx.read<ConversationRepository>(),
                realtime: ctx.read<RealtimeClient>(),
                conversationId: id,
                currentUserId: currentUserId,
              ),
              child: GroupInfoScreen(conversation: conv),
            );
          },
        ),
        GoRoute(
          path: '/chat/:id',
          builder: (context, state) {
            final id = int.parse(state.pathParameters['id']!);
            final conv = state.extra is Conversation
                ? state.extra as Conversation
                : null;
            final currentUserId = context.read<AuthProvider>().user?.id ?? -1;
            return ChangeNotifierProvider<ChatProvider>(
              create: (ctx) => ChatProvider(
                messageRepository: ctx.read<MessageRepository>(),
                conversationRepository: ctx.read<ConversationRepository>(),
                fileRepository: ctx.read<FileRepository>(),
                realtime: ctx.read<RealtimeClient>(),
                localStore: ctx.read<LocalStore>(),
                conversationId: id,
                currentUserId: currentUserId,
              ),
              child: ChatScreen(conversation: conv),
            );
          },
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navShell) => HomeShell(
            currentIndex: navShell.currentIndex,
            onTap: (i) => navShell.goBranch(
              i,
              initialLocation: i == navShell.currentIndex,
            ),
            child: navShell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/chats',
                  builder: (_, __) => const ConversationsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/people',
                  builder: (_, __) => const PeopleScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/calls',
                  builder: (_, __) => const CallLogScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  builder: (_, __) => const SettingsScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
