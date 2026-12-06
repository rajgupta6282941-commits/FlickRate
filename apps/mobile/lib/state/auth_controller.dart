import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog_repository.dart';

class UserProfile {
  const UserProfile({
    required this.name,
    required this.username,
    required this.email,
    this.bio = '',
  });

  final String name;
  final String username;
  final String email;
  final String bio;

  Map<String, dynamic> toJson() => {
        'name': name,
        'username': username,
        'email': email,
        'bio': bio,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        name: json['name'] as String? ?? 'Movie Enthusiast',
        username: json['username'] as String? ?? 'cinephile',
        email: json['email'] as String? ?? '',
        bio: json['bio'] as String? ?? '',
      );
}

class AuthState {
  const AuthState({
    this.firebaseUser,
    this.profile,
    this.isLoading = false,
    this.errorMessage,
  });

  final User? firebaseUser;
  final UserProfile? profile;
  final bool isLoading;
  final String? errorMessage;

  bool get isLoggedIn => firebaseUser != null;

  AuthState copyWith({
    User? firebaseUser,
    UserProfile? profile,
    bool? isLoading,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
  }) =>
      AuthState(
        firebaseUser: clearUser ? null : (firebaseUser ?? this.firebaseUser),
        profile: clearUser ? null : (profile ?? this.profile),
        isLoading: isLoading ?? this.isLoading,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<User?>? _authSubscription;
  int _authEventVersion = 0;

  FirebaseAuth get _auth => ref.read(firebaseAuthProvider);
  SharedPreferencesAsync get _prefs => ref.read(sharedPreferencesAsyncProvider);

  Future<String?> _safeGet(String key) async {
    return _prefs.getString(key);
  }

  Future<void> _safeSet(String key, String value) async {
    await _prefs.setString(key, value);
  }

  @override
  AuthState build() {
    try {
      final user = _auth.currentUser;
      _authSubscription = _auth.authStateChanges().listen(
        (changedUser) => unawaited(_handleAuthChange(changedUser)),
        onError: (Object error, StackTrace stackTrace) {
          state = state.copyWith(
            isLoading: false,
            errorMessage: 'Authentication state could not be refreshed.',
          );
        },
      );
      ref.onDispose(() => _authSubscription?.cancel());
      return AuthState(firebaseUser: user, isLoading: user != null);
    } catch (e) {
      return const AuthState(
        isLoading: false,
        errorMessage:
            'Firebase not configured. Please run flutterfire configure or check README for setup instructions.',
      );
    }
  }

  Future<void> _handleAuthChange(User? user) async {
    if (user?.uid != _auth.currentUser?.uid) return;
    final eventVersion = ++_authEventVersion;
    state = AuthState(firebaseUser: user, isLoading: user != null);
    if (user == null) return;

    try {
      final raw = await _safeGet('flickrate.user_profile.${user.uid}');
      final profile = raw == null
          ? UserProfile(
              name: user.displayName ?? 'Movie Enthusiast',
              username: 'cinephile',
              email: user.email ?? '',
            )
          : UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (eventVersion == _authEventVersion &&
          _auth.currentUser?.uid == user.uid) {
        state = AuthState(
          firebaseUser: user,
          profile: profile,
          isLoading: false,
        );
      }
    } catch (error) {
      if (eventVersion == _authEventVersion &&
          _auth.currentUser?.uid == user.uid) {
        state = AuthState(
          firebaseUser: user,
          isLoading: false,
          errorMessage: 'Could not restore this account profile.',
        );
      }
    }
  }

  Future<bool> signIn(String email, String password) async {
    final previousState = state;
    state = const AuthState(isLoading: true);
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        state = const AuthState(
          isLoading: false,
          errorMessage: 'Login did not return an authenticated user.',
        );
        return false;
      }
      await _handleAuthChange(user);
      return true;
    } on FirebaseAuthException catch (e) {
      _restorePreviousAuthState(previousState, e.message ?? 'Login failed.');
      return false;
    } catch (e) {
      _restorePreviousAuthState(previousState, e.toString());
      return false;
    }
  }

  void _restorePreviousAuthState(AuthState previousState, String error) {
    final currentUser = _auth.currentUser;
    final sameAccount = currentUser?.uid == previousState.firebaseUser?.uid;
    state = AuthState(
      firebaseUser: currentUser,
      profile: sameAccount ? previousState.profile : null,
      isLoading: false,
      errorMessage: error,
    );
  }

  Future<bool> register({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    final previousState = state;
    state = const AuthState(isLoading: true);
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        _authEventVersion++;
        await user.updateDisplayName(name);
        final profile = UserProfile(
          name: name.trim(),
          username: username.trim().replaceAll('@', ''),
          email: email.trim(),
        );
        await _safeSet(
            'flickrate.user_profile.${user.uid}', jsonEncode(profile.toJson()));
        if (_auth.currentUser?.uid == user.uid) {
          state =
              AuthState(firebaseUser: user, profile: profile, isLoading: false);
        }
        return true;
      }
      state = state.copyWith(
          isLoading: false, errorMessage: 'Registration failed.');
      return false;
    } on FirebaseAuthException catch (e) {
      _restorePreviousAuthState(
        previousState,
        e.message ?? 'Registration failed.',
      );
      return false;
    } catch (e) {
      _restorePreviousAuthState(previousState, e.toString());
      return false;
    }
  }

  Future<bool> signOut() async {
    final previousState = state;
    state = const AuthState(isLoading: true);
    try {
      await _auth.signOut();
      state = const AuthState(isLoading: false);
      return true;
    } catch (error) {
      debugPrint('Firebase sign-out failed (${error.runtimeType}).');
      final user = _auth.currentUser;
      state = AuthState(
        firebaseUser: user,
        profile: user?.uid == previousState.firebaseUser?.uid
            ? previousState.profile
            : null,
        isLoading: false,
        errorMessage: 'Could not sign out. Please try again.',
      );
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      state = state.copyWith(isLoading: false);
      return true;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
          isLoading: false,
          errorMessage: e.message ?? 'Failed to send reset email.');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String username,
    required String bio,
  }) async {
    final user = state.firebaseUser;
    if (user == null) return false;
    final uid = user.uid;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final cleanUsername = username.trim().replaceAll('@', '');
      final updated = UserProfile(
        name: name.trim(),
        username: cleanUsername,
        email: user.email ?? '',
        bio: bio.trim(),
      );

      if (apiBaseUrl.isNotEmpty) {
        final dio = createAuthenticatedDio(
          tokenProvider: ({required forceRefresh}) async {
            final currentUser = _auth.currentUser;
            if (currentUser?.uid != uid) return null;
            return currentUser!.getIdToken(forceRefresh);
          },
        );
        await dio.patch(
          '/api/v1/users/me',
          data: {
            'name': updated.name,
            'username': updated.username,
            'bio': updated.bio,
          },
          options: Options(extra: const {'requiresFirebaseAuth': true}),
        );
      }

      String? profileSyncError;
      try {
        await user.updateDisplayName(updated.name);
      } catch (error) {
        debugPrint('Firebase display-name sync failed (${error.runtimeType}).');
        profileSyncError =
            'Profile saved, but Firebase display name sync failed.';
      }

      try {
        await _safeSet(
            'flickrate.user_profile.$uid', jsonEncode(updated.toJson()));
      } catch (error) {
        debugPrint(
          'Profile preference write failed (${error.runtimeType}).',
        );
        if (_auth.currentUser?.uid == uid) {
          state = AuthState(
            firebaseUser: user,
            profile: updated,
            isLoading: false,
            errorMessage:
                'Profile saved remotely but could not be cached on this device.',
          );
        }
        return true;
      }

      if (_auth.currentUser?.uid == uid && state.firebaseUser?.uid == uid) {
        state = AuthState(
          firebaseUser: user,
          profile: updated,
          isLoading: false,
          errorMessage: profileSyncError,
        );
      }
      return true;
    } on DioException catch (e) {
      final resData = e.response?.data;
      String? msg;
      if (resData is Map) {
        final errObj = resData['error'];
        if (errObj is Map) {
          msg = errObj['message'] as String?;
        }
      }
      if (_auth.currentUser?.uid == uid && state.firebaseUser?.uid == uid) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: msg ?? e.message ?? 'Profile update failed.',
        );
      }
      return false;
    } catch (e) {
      debugPrint('Profile update failed (${e.runtimeType}).');
      if (_auth.currentUser?.uid == uid && state.firebaseUser?.uid == uid) {
        state = state.copyWith(isLoading: false, errorMessage: e.toString());
      }
      return false;
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

final firebaseAuthProvider =
    Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

final sharedPreferencesAsyncProvider = Provider<SharedPreferencesAsync>(
  (ref) => SharedPreferencesAsync(),
);

final activeAccountUidProvider = Provider<String?>(
  (ref) => ref.watch(
    authControllerProvider.select((state) => state.firebaseUser?.uid),
  ),
);
