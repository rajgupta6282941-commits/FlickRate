import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  Future<String?> _safeGet(String key) async {
    try {
      return await _prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeSet(String key, String value) async {
    try {
      await _prefs.setString(key, value);
    } catch (_) {}
  }

  @override
  AuthState build() {
    try {
      final user = FirebaseAuth.instance.currentUser;
      unawaited(_loadProfile(user));
      return AuthState(firebaseUser: user, isLoading: false);
    } catch (e) {
      return const AuthState(
        isLoading: false,
        errorMessage:
            'Firebase not configured. Please run flutterfire configure or check README for setup instructions.',
      );
    }
  }

  Future<void> _loadProfile(User? user) async {
    if (user == null) return;
    try {
      final raw = await _safeGet('flickrate.user_profile.${user.uid}');
      if (raw != null) {
        final profile =
            UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        state = state.copyWith(profile: profile);
      } else {
        final profile = UserProfile(
          name: user.displayName ?? 'Movie Enthusiast',
          username: user.email?.split('@').first ?? 'cinephile',
          email: user.email ?? '',
        );
        state = state.copyWith(profile: profile);
      }
    } catch (_) {}
  }

  Future<bool> signIn(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      UserProfile? profile;
      if (user != null) {
        final raw = await _safeGet('flickrate.user_profile.${user.uid}');
        if (raw != null) {
          profile =
              UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        } else {
          profile = UserProfile(
            name: user.displayName ?? 'Movie Enthusiast',
            username: user.email?.split('@').first ?? 'cinephile',
            email: user.email ?? '',
          );
        }
      }
      state = AuthState(firebaseUser: user, profile: profile, isLoading: false);
      return true;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
          isLoading: false, errorMessage: e.message ?? 'Login failed.');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(name);
        final profile = UserProfile(
          name: name.trim(),
          username: username.trim().replaceAll('@', ''),
          email: email.trim(),
        );
        await _safeSet(
            'flickrate.user_profile.${user.uid}', jsonEncode(profile.toJson()));
        state =
            AuthState(firebaseUser: user, profile: profile, isLoading: false);
        return true;
      }
      state = state.copyWith(
          isLoading: false, errorMessage: 'Registration failed.');
      return false;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
          isLoading: false, errorMessage: e.message ?? 'Registration failed.');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    state = const AuthState(isLoading: false);
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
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
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await user.updateDisplayName(name);
      final cleanUsername = username.trim().replaceAll('@', '');
      final updated = UserProfile(
        name: name.trim(),
        username: cleanUsername,
        email: user.email ?? '',
        bio: bio.trim(),
      );
      await _safeSet(
          'flickrate.user_profile.${user.uid}', jsonEncode(updated.toJson()));

      if (apiBaseUrl.isNotEmpty) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        final response = await dio.patch(
          '/api/v1/users/me',
          data: {
            'name': updated.name,
            'username': updated.username,
            'bio': updated.bio,
          },
          options: Options(headers: {'x-firebase-uid': user.uid}),
        );
        if (response.statusCode != 200) {
          final errData = response.data as Map<String, dynamic>?;
          final errMsg = errData?['error']?['message'] as String? ??
              'Failed to update profile on server.';
          state = state.copyWith(isLoading: false, errorMessage: errMsg);
          return false;
        }
      }

      state = state.copyWith(profile: updated, isLoading: false);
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
      state = state.copyWith(
          isLoading: false,
          errorMessage: msg ?? e.message ?? 'Profile update failed.');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
