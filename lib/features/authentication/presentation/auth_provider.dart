import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/auth_repository.dart';
import '../domain/user_model.dart';

enum AuthStatus {
  unknown,
  authenticated,
  unauthenticated,
  emailNotVerified,
  loading,
}

class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepository;

  AuthProvider(this._authRepository) {
    _init();
  }

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  String? _errorMessage;
  bool _isLoading = false;
  bool _authActionInProgress = false;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isEmailVerified =>
      _status == AuthStatus.authenticated ||
      (_authRepository.currentUser?.emailVerified ?? false);
  bool get isProfileComplete => _user?.profileCompleted ?? false;
  String? get pendingEmail =>
      _authRepository.currentUser?.email ?? _user?.email;

  Stream<User?> get authStateChanges => _authRepository.authStateChanges;

  /// Firebase ID token for the signed-in user, used to authenticate requests
  /// to the EOG server (`Authorization: Bearer <token>`) instead of sending a
  /// raw, spoofable uid string. Returns null if nobody is signed in or the
  /// token could not be fetched.
  Future<String?> getIdToken({bool forceRefresh = false}) async {
    try {
      return await _authRepository.currentUser?.getIdToken(forceRefresh);
    } catch (_) {
      return null;
    }
  }

  UserModel? _authUserFallback({String? uid}) {
    final authUser = _authRepository.currentUser;
    if (authUser == null) return null;
    if (uid != null && authUser.uid != uid) return null;

    return UserModel(
      uid: authUser.uid,
      email: authUser.email ?? '',
      displayName: authUser.displayName,
      createdAt: DateTime.now(),
    );
  }

  void _init() {
    _authRepository.authStateChanges.listen((user) {
      if (_authActionInProgress) return;

      if (user != null) {
        _loadUserProfile(user.uid);
      } else {
        _status = AuthStatus.unauthenticated;
        _user = null;
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      }
    });
  }

  Future<void> _loadUserProfile(String uid) async {
    try {
      _setLoading(true);
      final verified = await _authRepository.reloadEmailVerified();
      final remoteProfile = await _authRepository.getUserProfile(uid);
      final resolvedProfile =
          remoteProfile ?? _authUserFallback(uid: uid) ?? _user;

      // Never replace a completed profile with a stale/incomplete read.
      if (_user?.profileCompleted == true &&
          resolvedProfile?.profileCompleted != true) {
        _setLoading(false);
        return;
      }

      _user = resolvedProfile;
      _status = verified
          ? AuthStatus.authenticated
          : AuthStatus.emailNotVerified;
      _setLoading(false);
    } catch (e) {
      if (_user == null) {
        _user = _authUserFallback(uid: uid);
      }
      final isVerified = _authRepository.currentUser?.emailVerified ?? false;
      _status = isVerified
          ? AuthStatus.authenticated
          : AuthStatus.emailNotVerified;
      _setLoading(false);
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    _authActionInProgress = true;
    try {
      _setLoading(true);
      _clearError();

      final userModel = await _authRepository.register(
        email: email,
        password: password,
        displayName: displayName,
      );

      _user = userModel;
      _status = AuthStatus.emailNotVerified;
      _setLoading(false);
      return true;
    } on AuthException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Registration failed. Please try again.');
      _setLoading(false);
      return false;
    } finally {
      _authActionInProgress = false;
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _authActionInProgress = true;
    try {
      _setLoading(true);
      _clearError();

      final userModel = await _authRepository.login(
        email: email,
        password: password,
      );

      final verified = await _authRepository.reloadEmailVerified();
      _user = userModel;
      _status = verified
          ? AuthStatus.authenticated
          : AuthStatus.emailNotVerified;
      if (!verified) {
        _setError(
          'Please verify your email address. We sent a link to ${userModel.email}.',
        );
      }
      _setLoading(false);
      return verified;
    } on AuthException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Login failed. Please try again.');
      _setLoading(false);
      return false;
    } finally {
      _authActionInProgress = false;
    }
  }

  Future<bool> saveProfile({
    required String displayName,
    required int age,
    required String country,
    String? medicalConditions,
  }) async {
    final currentUser = _user ?? _authUserFallback();
    if (currentUser == null) {
      _setError('Please sign in again to continue.');
      return false;
    }

    _authActionInProgress = true;
    try {
      _setLoading(true);
      _clearError();

      final updatedProfile = await _authRepository.completeProfile(
        user: currentUser,
        displayName: displayName,
        age: age,
        country: country,
        medicalConditions: medicalConditions,
      );

      _user = updatedProfile;
      _status = AuthStatus.authenticated;
      _setLoading(false);
      return true;
    } on AuthException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (_) {
      _setError(
        'Could not save your profile to the cloud. '
        'Check your connection and try again.',
      );
      _setLoading(false);
      return false;
    } finally {
      _authActionInProgress = false;
    }
  }

  Future<bool> logout() async {
    _authActionInProgress = true;
    try {
      _setLoading(true);
      _clearError();

      await _authRepository.logout();

      _user = null;
      _status = AuthStatus.unauthenticated;
      _setLoading(false);
      return true;
    } on AuthException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Logout failed. Please try again.');
      _setLoading(false);
      return false;
    } finally {
      _authActionInProgress = false;
    }
  }

  Future<bool> resetPassword({required String email}) async {
    try {
      _setLoading(true);
      _clearError();

      await _authRepository.resetPassword(email: email);

      _setLoading(false);
      return true;
    } on AuthException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Password reset failed. Please try again.');
      _setLoading(false);
      return false;
    }
  }

  Future<bool> sendVerificationEmail() async {
    try {
      _setLoading(true);
      _clearError();
      await _authRepository.sendEmailVerification();
      _setLoading(false);
      return true;
    } on AuthException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (_) {
      _setError('Could not send verification email. Please try again.');
      _setLoading(false);
      return false;
    }
  }

  /// Re-checks whether the email is verified. When [silent] is true (the
  /// background poll) no loading spinner or error is shown unless verified.
  Future<bool> refreshEmailVerification({bool silent = false}) async {
    try {
      if (!silent) {
        _setLoading(true);
        _clearError();
      }
      final verified = await _authRepository.reloadEmailVerified();
      if (verified) {
        final uid = _authRepository.currentUser?.uid;
        if (uid != null) {
          final remoteProfile = await _authRepository.getUserProfile(uid);
          _user = remoteProfile ?? _authUserFallback(uid: uid) ?? _user;
        }
        _status = AuthStatus.authenticated;
        _setLoading(false);
        return true;
      }
      if (!silent) {
        _setError('Email not verified yet. Check your inbox and spam folder.');
        _setLoading(false);
      }
      return false;
    } on AuthException catch (e) {
      if (!silent) {
        _setError(e.message);
        _setLoading(false);
      }
      return false;
    } catch (_) {
      if (!silent) {
        _setError('Could not check verification status. Please try again.');
        _setLoading(false);
      }
      return false;
    }
  }

  void clearError() {
    _clearError();
    notifyListeners();
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String? error) {
    _errorMessage = error;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }
}
