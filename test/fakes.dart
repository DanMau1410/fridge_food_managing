import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fridge_food_managing/data/repositories/auth_repository.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// Android's account picker, where the user picks an account.
Future<String?> pickedGoogleAccount() async => 'google-id-token';

/// Android's account picker, failing with [code].
GoogleIdToken googlePickerFails(GoogleSignInExceptionCode code) =>
    () async => throw GoogleSignInException(code: code);

/// A [MockFirebaseAuth] whose sign-up, sign-in (email and Google) and
/// password reset fail with [code].
class ThrowingAuth extends MockFirebaseAuth {
  ThrowingAuth(this.code);

  final String code;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async => throw FirebaseAuthException(code: code);

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async => throw FirebaseAuthException(code: code);

  @override
  Future<UserCredential> signInWithCredential(
    AuthCredential? credential,
  ) async => throw FirebaseAuthException(code: code);

  @override
  Future<UserCredential> signInWithPopup(AuthProvider provider) async =>
      throw FirebaseAuthException(code: code);

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async => throw FirebaseAuthException(code: code);
}
