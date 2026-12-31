import 'package:flutter/material.dart';

import 'account_keeper.interface.dart';
import 'name_dialog.dart';

/// Tells a player who just signed in who they are signed in as, and asks
/// their name if they have not chosen one.
void showSignedIn(BuildContext context, IAccountKeeper keeper) {
  final email = keeper.email.value;
  if (email != null && keeper.name.value == null) {
    showNameDialog(context, keeper, isFirst: true);
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(email == null ? 'Signed in' : 'Signed in as $email'),
    ),
  );
}
