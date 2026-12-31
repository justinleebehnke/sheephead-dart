import 'sign_in_outcome.dart';

/// What to tell a player whose link did not sign them in; null if it did.
String? signInProblem(SignInOutcome outcome) => switch (outcome) {
  SignInOutcome.signedIn => null,
  SignInOutcome.refused =>
    'That sign-in link has expired or was used. Ask for a new one.',
  SignInOutcome.unreachable => 'Couldn\'t reach the server. Try again.',
  SignInOutcome.notALink =>
    'That isn\'t a sign-in link. Copy the whole link from the email.',
};
