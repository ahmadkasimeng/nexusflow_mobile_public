import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/routes/app_router.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';

class MockAuthBloc extends Mock implements AuthBloc {}

void main() {
  group('session-ending redirect', () {
    test('holds the authenticated shell until logout completes', () {
      expect(
        resolveAuthRedirect(AuthSessionEnding(), AppRoutes.settings),
        isNull,
      );
      expect(resolveAuthRedirect(AuthSessionEnding(), AppRoutes.home), isNull);
    });

    test('cannot enter login or splash while logout is pending', () {
      expect(
        resolveAuthRedirect(AuthSessionEnding(), AppRoutes.login),
        AppRoutes.home,
      );
      expect(
        resolveAuthRedirect(AuthSessionEnding(), AppRoutes.resetPassword),
        AppRoutes.home,
      );
      expect(
        resolveAuthRedirect(AuthSessionEnding(), AppRoutes.splash),
        AppRoutes.home,
      );
    });

    test('final unauthenticated state can enter login', () {
      expect(
        resolveAuthRedirect(AuthInitial(), AppRoutes.settings),
        AppRoutes.login,
      );
      expect(resolveAuthRedirect(AuthInitial(), AppRoutes.login), isNull);
    });
  });

  test('builds route configuration with root-level detail pages', () {
    final authBloc = MockAuthBloc();
    when(
      () => authBloc.stream,
    ).thenAnswer((_) => const Stream<AuthState>.empty());
    when(() => authBloc.state).thenReturn(
      AuthSuccess(
        const User(
          id: 'user-1',
          email: 'user@example.com',
          name: 'User',
          isEmailVerified: true,
        ),
      ),
    );

    final appRouter = AppRouter(authBloc: authBloc);
    addTearDown(appRouter.router.dispose);

    expect(appRouter.router, isA<GoRouter>());
  });
}
