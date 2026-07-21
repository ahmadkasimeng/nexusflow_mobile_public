import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/usecases/forget_password.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/domain/usecases/generate_otp.dart';
import 'package:nexusflow_mobile/core/domain/usecases/verify_otp.dart';

part 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  final GenerateOtp _generateOtp;
  final VerifyOtp _verifyOtp;
  final ForgotPassword _forgotPassword;

  SettingsCubit({
    required GenerateOtp generateOtp,
    required VerifyOtp verifyOtp,
    required ForgotPassword forgotPassword,
  }) : _generateOtp = generateOtp,
       _verifyOtp = verifyOtp,
       _forgotPassword = forgotPassword,
       super(SettingsInitial());

  int _sessionGeneration = 0;
  bool _hasAuthenticatedSession = false;
  String? _email;
  String? _username;
  bool _isEmailVerified = false;
  List<String> _roles = const [];
  String? _pendingVerificationEmail;

  String? get email => _email;
  String? get username => _username;
  bool get isEmailVerified => _isEmailVerified;
  List<String> get roles => _roles;
  bool get hasAdminAccess {
    final normalized = _roles.map((role) => role.toLowerCase()).toSet();
    return normalized.contains('admin') || normalized.contains('owner');
  }

  /// Binds settings data to the identity supplied by the auth lifecycle.
  ///
  /// Replacing the user invalidates every in-flight account action, so a late
  /// response from the previous account cannot repopulate this cubit.
  void setCurrentUser(User user) {
    _sessionGeneration++;
    _hasAuthenticatedSession = true;
    _pendingVerificationEmail = null;
    _cacheUser(user);
    emit(_loadedStateFromCache());
  }

  /// Clears all account-derived values and invalidates pending account work.
  void clearSession() {
    if (!_hasAuthenticatedSession &&
        _email == null &&
        _username == null &&
        _roles.isEmpty &&
        _pendingVerificationEmail == null &&
        state is SettingsInitial) {
      return;
    }
    _clearSessionCache();
    emit(SettingsInitial());
  }

  Future<void> loadCurrentUser() async {
    if (!_hasAuthenticatedSession || _email == null) {
      emit(SettingsInitial());
      return;
    }

    emit(_loadedStateFromCache());
  }

  Future<void> generateOtpForCurrentUser() async {
    final currentEmail = _activeEmailOrEmitFailure();
    if (currentEmail == null) {
      return;
    }

    final sessionGeneration = _sessionGeneration;
    if (_isEmailVerified) {
      emit(_loadedStateFromCache(email: currentEmail, isEmailVerified: true));
      return;
    }

    emit(SettingsLoading());
    final res = await _generateOtp(GenerateOtpParams(email: currentEmail));
    if (!_isCurrentSession(sessionGeneration, currentEmail)) {
      return;
    }

    res.fold(
      (failure) {
        AppLogger.e('OTP generation failed');
        emit(SettingsFailure(failure.message));
      },
      (_) {
        _pendingVerificationEmail = currentEmail;
        emit(SettingsGenerateOtpSuccess(currentEmail));
      },
    );
  }

  /// Binds an isolated verification cubit to the email supplied by a fresh
  /// sign-up or an unverified-login response.
  ///
  /// Account settings do not call this method: their target is established by
  /// [generateOtpForCurrentUser].
  void beginEmailVerification(String email) {
    final normalizedEmail = email.trim();
    _sessionGeneration++;
    _pendingVerificationEmail = normalizedEmail.isEmpty
        ? null
        : normalizedEmail;
  }

  Future<void> verifyOtp({required String otp}) async {
    final verificationEmail = _pendingVerificationEmail;
    if (verificationEmail == null || verificationEmail.isEmpty) {
      emit(SettingsFailure('Verification session is no longer active.'));
      return;
    }

    final sessionGeneration = _sessionGeneration;
    emit(SettingsLoading());
    final res = await _verifyOtp(
      VerifyOtpParams(email: verificationEmail, otp: otp),
    );
    if (sessionGeneration != _sessionGeneration ||
        !_sameEmail(_pendingVerificationEmail, verificationEmail)) {
      return;
    }

    res.fold(
      (failure) {
        AppLogger.e('OTP verification failed');
        emit(SettingsFailure(failure.message));
      },
      (_) {
        _pendingVerificationEmail = null;
        if (_hasAuthenticatedSession && _sameEmail(_email, verificationEmail)) {
          _isEmailVerified = true;
        }
        emit(SettingsVerifyOtpSuccess());
      },
    );
  }

  Future<void> generateOtpForResetPassword() async {
    final currentEmail = _activeEmailOrEmitFailure();
    if (currentEmail == null) {
      return;
    }

    final sessionGeneration = _sessionGeneration;
    AppLogger.i('Password-reset OTP generation requested');
    emit(SettingsResetPasswordLoading());
    final res = await _forgotPassword(
      ForgotPasswordParams(email: currentEmail),
    );
    if (!_isCurrentSession(sessionGeneration, currentEmail)) {
      return;
    }

    res.fold((failure) {
      AppLogger.e('Password-reset OTP request failed');
      emit(SettingsFailure(failure.message));
    }, (_) => emit(SettingsResetPasswordOtpSuccess(currentEmail)));
  }

  void _cacheUser(User user) {
    _email = user.email;
    _username = user.name;
    _isEmailVerified = user.isEmailVerified;
    _roles = List.unmodifiable(user.roles);
  }

  void _clearSessionCache() {
    _sessionGeneration++;
    _hasAuthenticatedSession = false;
    _email = null;
    _username = null;
    _isEmailVerified = false;
    _roles = const [];
    _pendingVerificationEmail = null;
  }

  String? _activeEmailOrEmitFailure() {
    final currentEmail = _email;
    if (!_hasAuthenticatedSession ||
        currentEmail == null ||
        currentEmail.isEmpty) {
      emit(SettingsFailure('No authenticated account is available.'));
      return null;
    }
    return currentEmail;
  }

  bool _isCurrentSession(int generation, String email) {
    return _hasAuthenticatedSession &&
        generation == _sessionGeneration &&
        _sameEmail(_email, email);
  }

  bool _sameEmail(String? left, String right) {
    return left?.trim().toLowerCase() == right.trim().toLowerCase();
  }

  SettingsLoaded _loadedStateFromCache({String? email, bool? isEmailVerified}) {
    return SettingsLoaded(
      email: email ?? _email ?? '',
      username: _username ?? '',
      isEmailVerified: isEmailVerified ?? _isEmailVerified,
      roles: _roles,
    );
  }
}
