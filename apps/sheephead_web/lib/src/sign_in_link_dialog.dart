import 'package:flutter/material.dart';

import 'account_keeper.interface.dart';
import 'sign_in_outcome.dart';
import 'sign_in_problem.dart';

/// Asks before following the sign-in [link] the page was opened from. A link
/// works once, so one opened by a preview, an email scanner or the wrong
/// browser must stay unused. True once the player is signed in.
Future<bool> showSignInLinkDialog(
  BuildContext context,
  IAccountKeeper keeper,
  String link,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _SignInLinkDialog(keeper, link),
    ) ??
    false;

class _SignInLinkDialog extends StatefulWidget {
  const _SignInLinkDialog(this._keeper, this._link);

  final IAccountKeeper _keeper;
  final String _link;

  @override
  State<_SignInLinkDialog> createState() => _SignInLinkDialogState();
}

class _SignInLinkDialogState extends State<_SignInLinkDialog> {
  var _isBusy = false;
  SignInOutcome? _outcome;

  Future<void> _signIn() async {
    setState(() => _isBusy = true);
    final outcome = await widget._keeper.follow(widget._link);
    if (!mounted) return;
    if (outcome == SignInOutcome.signedIn) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isBusy = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    final isOver = outcome == SignInOutcome.refused;
    return AlertDialog(
      title: const Text('Sign in here?'),
      content: Text(
        (outcome == null ? null : signInProblem(outcome)) ??
            'Your link works once. To sign in somewhere else, like the app on '
                'your home screen, copy the link from the email and paste it '
                'there.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(isOver ? 'OK' : 'Not here'),
        ),
        if (!isOver)
          FilledButton(
            onPressed: _isBusy ? null : _signIn,
            child: const Text('Sign in'),
          ),
      ],
    );
  }
}
