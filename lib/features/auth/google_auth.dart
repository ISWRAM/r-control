import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Web client ID registrado en google-services.json del proyecto inpos-628e9.
/// Es el serverClientId necesario para obtener el idToken de Firebase.
const googleServerClientId =
    '338645160775-6pfm2kop46mnirdd6u4ecgtqjmepj3bv.apps.googleusercontent.com';

/// Flujo completo Google Sign-In -> credencial Firebase.
/// Devuelve el User al autenticar; lanza excepción con mensaje legible si falla.
Future<User> signInWithGoogle() async {
  final signIn = GoogleSignIn.instance;
  await signIn.initialize(serverClientId: googleServerClientId);
  final account = await signIn.authenticate();
  final idToken = account.authentication.idToken;
  if (idToken == null) throw StateError('Sin idToken de Google');
  final credential = GoogleAuthProvider.credential(idToken: idToken);
  final result = await FirebaseAuth.instance.signInWithCredential(credential);
  final user = result.user;
  if (user == null) throw StateError('Firebase no devolvió usuario');
  return user;
}
