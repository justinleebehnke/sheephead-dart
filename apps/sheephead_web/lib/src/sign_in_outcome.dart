/// What came of following a sign-in link.
enum SignInOutcome {
  signedIn,

  /// The link has expired, was used, or was never sent.
  refused,

  /// The server could not be asked: the link may still work.
  unreachable,

  /// There was no sign-in link in the text.
  notALink,
}
