import 'package:flutter/material.dart';

import 'account_keeper.interface.dart';
import 'name_dialog.dart';
import 'sign_in_outcome.dart';
import 'sign_in_problem.dart';
import 'signed_in_welcome.dart';

/// The top bar's account icon: signs in by email link, or shows who is
/// signed in and signs out.
class AccountButton extends StatelessWidget {
  const AccountButton(this._keeper, {super.key});

  final IAccountKeeper _keeper;

  Future<void> _signIn(BuildContext context) async {
    final signedIn = await showDialog<bool>(
      context: context,
      builder: (_) => _SignInDialog(_keeper),
    );
    if (signedIn == true && context.mounted) showSignedIn(context, _keeper);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: _keeper.email,
    builder: (context, email, _) => email == null
        ? IconButton(
            key: const Key('sign-in'),
            tooltip: 'Sign in',
            icon: const Icon(Icons.person_outline),
            onPressed: () => _signIn(context),
          )
        : PopupMenuButton<_Choice>(
            key: const Key('account'),
            tooltip: email,
            icon: const Icon(Icons.account_circle),
            onSelected: (choice) => switch (choice) {
              _Choice.rename => showNameDialog(context, _keeper),
              _Choice.signOut => _keeper.signOut(),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(_keeper.name.value ?? email),
              ),
              const PopupMenuItem(
                value: _Choice.rename,
                child: Text('Change name'),
              ),
              const PopupMenuItem(
                value: _Choice.signOut,
                child: Text('Sign out'),
              ),
            ],
          ),
  );
}

enum _Choice { rename, signOut }

class _SignInDialog extends StatefulWidget {
  const _SignInDialog(this._keeper);

  final IAccountKeeper _keeper;

  @override
  State<_SignInDialog> createState() => _SignInDialogState();
}

class _SignInDialogState extends State<_SignInDialog> {
  final _email = TextEditingController();
  var _isSending = false;
  String? _sentTo;
  var _failed = false;

  /// A link is pasted when the email opens in another browser than this one,
  /// as it always does for the app on an iPhone's home screen.
  final _link = TextEditingController();
  var _isPasting = false;
  String? _linkProblem;

  @override
  void dispose() {
    _email.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _isSending = true);
    final email = _email.text.trim();
    final sent = await widget._keeper.requestLink(email);
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _failed = !sent;
      _sentTo = sent ? email : null;
    });
  }

  Future<void> _follow() async {
    setState(() => _isSending = true);
    final outcome = await widget._keeper.follow(_link.text);
    if (!mounted) return;
    if (outcome == SignInOutcome.signedIn) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isSending = false;
      _linkProblem = signInProblem(outcome);
    });
  }

  Widget _pasteLink(String? sentTo) => AlertDialog(
    scrollable: true,
    title: Text(sentTo == null ? 'Paste your link' : 'Check your email'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          sentTo == null
              ? 'Copy the sign-in link from the email and paste it here.'
              : 'We sent a sign-in link to $sentTo. It works once, for 15 '
                    'minutes. Tap it, or copy it and paste it here.',
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('pasted-link'),
          controller: _link,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Sign-in link',
            errorText: _linkProblem,
            errorMaxLines: 3,
          ),
          onSubmitted: (_) => _isSending ? null : _follow(),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
      FilledButton(
        onPressed: _isSending ? null : _follow,
        child: const Text('Sign in'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    if (sentTo != null || _isPasting) return _pasteLink(sentTo);
    return AlertDialog(
      scrollable: true,
      title: const Text('Sign in'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('We\'ll email you a link. No password needed.'),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              labelText: 'Email',
              errorText: _failed
                  ? 'Couldn\'t send a link. Check the address and try again.'
                  : null,
              errorMaxLines: 2,
            ),
            onSubmitted: (_) => _isSending ? null : _send(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => setState(() => _isPasting = true),
          child: const Text('I have a link'),
        ),
        FilledButton(
          onPressed: _isSending ? null : _send,
          child: const Text('Email me a link'),
        ),
      ],
    );
  }
}
