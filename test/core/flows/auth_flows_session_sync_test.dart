import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/di/auth_flows_session_sync.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';

class _MockFlowsCubit extends Mock implements FlowsCubit {}

void main() {
  const user = User(
    id: 'user-id',
    email: 'user@example.test',
    name: 'Test User',
    isEmailVerified: true,
  );

  late _MockFlowsCubit cubit;

  setUp(() {
    cubit = _MockFlowsCubit();
  });

  test('activates flow scope for an authenticated user', () {
    syncFlowsSessionFromAuthState(cubit, AuthSuccess(user));

    verify(() => cubit.activateUser(user.id)).called(1);
    verifyNever(cubit.clearSession);
  });

  test('activates flow scope for a user awaiting verification', () {
    syncFlowsSessionFromAuthState(cubit, AuthSuccessNeedsVerification(user));

    verify(() => cubit.activateUser(user.id)).called(1);
    verifyNever(cubit.clearSession);
  });

  test('clears flow scope as soon as logout begins', () {
    syncFlowsSessionFromAuthState(cubit, AuthSessionEnding());

    verify(cubit.clearSession).called(1);
    verifyNever(() => cubit.activateUser(any()));
  });

  test('keeps flow scope cleared after logout completes', () {
    syncFlowsSessionFromAuthState(cubit, AuthInitial());

    verify(cubit.clearSession).called(1);
    verifyNever(() => cubit.activateUser(any()));
  });
}
