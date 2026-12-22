import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
// Android's implementation only, through its shared API: the umbrella
// google_sign_in package would also load Google's sign-in script on every web
// page load, which web (Firebase's popup) never uses.
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import '../../domain/models/user_profile.dart';

/// Gets a Google ID token on Android. Tests pass a fake.
typedef GoogleIdToken = Future<String?> Function();

/// Firebase's default minimum; the app checks it at sign-up.
const minPasswordLength = 6;

/// What went wrong, as far as the user is told. Never the raw Firebase code.
enum AuthFailure {
  invalidCredentials,
  emailInUse,
  weakPassword,
  invalidEmail,
  tooManyRequests,
  network,
  accountExists,
  cancelled,
  unknown,
}

class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthException(${failure.name})';
}

/// Maps a Firebase Auth error code. A wrong password and an unknown email give
/// the same failure, so sign-in never reveals whether an account exists.
AuthFailure failureFor(String code) => switch (code) {
  'invalid-credential' ||
  'invalid-login-credentials' ||
  'wrong-password' ||
  'user-not-found' => AuthFailure.invalidCredentials,
  'email-already-in-use' => AuthFailure.emailInUse,
  'weak-password' => AuthFailure.weakPassword,
  'invalid-email' => AuthFailure.invalidEmail,
  'too-many-requests' => AuthFailure.tooManyRequests,
  'network-request-failed' => AuthFailure.network,
  'account-exists-with-different-credential' => AuthFailure.accountExists,
  'popup-closed-by-user' ||
  'cancelled-popup-request' ||
  'web-context-canceled' ||
  'web-context-cancelled' => AuthFailure.cancelled,
  _ => AuthFailure.unknown,
};

/// Sign-up, sign-in and sign-out through Firebase Auth.
class AuthRepository {
  AuthRepository(this._auth, {GoogleIdToken? googleIdToken})
    : _googleIdToken = googleIdToken ?? _pickGoogleAccount;

  final FirebaseAuth _auth;
  final GoogleIdToken _googleIdToken;

  /// The signed-in account, or null. Also emits when its profile changes,
  /// such as the display name set right after sign-up.
  Stream<AppUser?> watchAuthUser() => _auth.userChanges().map(
    (user) => user == null
        ? null
        : AppUser(
            uid: user.uid,
            email: user.email,
            displayName: user.displayName,
          ),
  );

  Future<void> signUpWithEmail(
    String email,
    String password, {
    String? displayName,
  }) => _guard(() async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final name = displayName?.trim() ?? '';
    if (name.isNotEmpty) await credential.user?.updateDisplayName(name);
  });

  Future<void> signInWithEmail(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  /// Google (AC-ID-3): a popup on web. On Android, the system account picker,
  /// whose ID token signs in to Firebase, with no browser in between.
  Future<void> signInWithGoogle() => _guard(() async {
    if (kIsWeb) {
      // Ask every time, so a shared device isn't stuck on the last account.
      final google = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      await _auth.signInWithPopup(google);
      return;
    }
    final idToken = await _googleIdToken();
    if (idToken == null) throw const AuthException(AuthFailure.unknown);
    await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
  });

  /// Sends a reset link (AC-ID-8). An unknown email counts as sent, so the
  /// reply never reveals whether an account exists.
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
  });

  Future<void> signOut() => _auth.signOut();

  /// Rethrows Firebase and Google errors as [AuthException], logging only the
  /// code.
  Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on FirebaseAuthException catch (e) {
      debugPrint('Auth failed: ${e.code}');
      throw AuthException(failureFor(e.code));
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in failed: ${e.code.name}');
      throw AuthException(switch (e.code) {
        GoogleSignInExceptionCode.canceled ||
        GoogleSignInExceptionCode.interrupted => AuthFailure.cancelled,
        _ => AuthFailure.unknown,
      });
    }
  }
}

/// Android's account picker (Credential Manager). It shows every time, so a
/// shared device isn't stuck on the last account. The web client ID it needs
/// comes from `google-services.json`.
Future<String?> _pickGoogleAccount() async {
  final google = GoogleSignInPlatform.instance;
  // Every time: Android's init only reads that ID, and a failed one must not stick.
  await google.init(const InitParameters());
  final result = await google.authenticate(const AuthenticateParameters());
  return result.authenticationTokens.idToken;
}
