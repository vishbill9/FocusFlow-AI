import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/token_store.dart';
import '../../core/constants/app_constants.dart';
import '../settings/presentation/settings_controller.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: AppConstants.apiBaseUrl,
    tokens: ref.watch(tokenStoreProvider),
  ),
);

/// Who is signed in to the FocusFlow backend, if anyone.
class AuthState {
  const AuthState({this.user, this.busy = false, this.error});

  final ApiUser? user;
  final bool busy;
  final String? error;

  bool get signedIn => user != null;
}

final authProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref),
);

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._ref) : super(const AuthState()) {
    restore();
  }

  final Ref _ref;
  ApiClient get _api => _ref.read(apiClientProvider);

  /// Loads the account if a token is stored (quietly stays signed out offline).
  Future<void> restore() async {
    if (!await _api.isSignedIn) return;
    try {
      final user = await _api.me();
      if (mounted) state = AuthState(user: user);
    } on ApiException catch (e) {
      if (e.status == 401 && mounted) state = const AuthState();
    }
  }

  Future<bool> signIn(String email, String password) =>
      _run(() => _api.login(email.trim(), password));

  Future<bool> register(String email, String password, String name) =>
      _run(() => _api.register(email.trim(), password, name.trim()));

  Future<void> signOut() async {
    await _api.logout();
    state = const AuthState();
  }

  /// Turns cloud sync of session summaries on or off (server-side switch + consent).
  Future<void> setCloudSync(bool enabled) async {
    if (!state.signedIn) return;
    try {
      await _api.recordConsent(
          'cloud_sync', AppConstants.serverConsentVersion, enabled);
      final user = await _api.setCloudSync(enabled);
      state = AuthState(user: user);
    } on ApiException catch (e) {
      state = AuthState(user: state.user, error: friendlyError(e));
    }
  }

  /// Sends the AI-coach consent to the server (needed for AI calls).
  Future<void> syncAiConsent(bool granted) async {
    if (!state.signedIn) return;
    try {
      await _api.recordConsent(
          'ai_coach', AppConstants.serverConsentVersion, granted);
    } on ApiException {
      // Retried on the next sign-in or toggle.
    }
  }

  Future<void> deleteAccount() async {
    try {
      await _api.deleteAccount();
      state = const AuthState();
    } on ApiException catch (e) {
      state = AuthState(user: state.user, error: friendlyError(e));
    }
  }

  Future<bool> _run(Future<ApiUser> Function() call) async {
    state = const AuthState(busy: true);
    try {
      final user = await call();
      state = AuthState(user: user);
      final settings = _ref.read(settingsProvider);
      await syncAiConsent(settings.aiDataSharingEnabled);
      await _api.recordConsent('camera_processing',
          AppConstants.serverConsentVersion, settings.biometricConsentGranted);
      return true;
    } on ApiException catch (e) {
      state = AuthState(error: friendlyError(e));
      return false;
    }
  }
}

/// Plain words for API error codes.
String friendlyError(ApiException e) {
  switch (e.code) {
    case 'invalid_credentials':
      return 'That email and password don\'t match.';
    case 'email_taken':
      return 'An account with this email already exists. Try signing in.';
    case 'rate_limited':
      return 'Too many tries. Please wait a few minutes.';
    case 'invalid_request':
      return 'Check the email, and use a password of at least 12 characters.';
    case 'network_error':
      return 'Can\'t reach the FocusFlow server. Check your connection.';
    case 'demo_account':
      return 'This is the shared judge account, so it can\'t be deleted.';
    default:
      return 'Something went wrong (${e.code}).';
  }
}
