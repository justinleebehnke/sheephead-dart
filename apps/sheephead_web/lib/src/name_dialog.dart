import 'package:flutter/material.dart';

import 'account_keeper.interface.dart';

/// Asks what the table should call the player: any name they like, 2 to 20
/// characters. [isFirst] after their first sign-in, to welcome them.
Future<void> showNameDialog(
  BuildContext context,
  IAccountKeeper keeper, {
  bool isFirst = false,
}) => showDialog<void>(
  context: context,
  builder: (_) => _NameDialog(keeper, isFirst: isFirst),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog(this._keeper, {required this.isFirst});

  final IAccountKeeper _keeper;
  final bool isFirst;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(
    text: widget._keeper.name.value ?? '',
  );
  var _isSaving = false;
  var _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final taken = await widget._keeper.chooseName(_name.text);
    if (!mounted) return;
    if (taken) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _isSaving = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.isFirst ? 'Welcome!' : 'Your name'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('What should we call you at the table?'),
        TextField(
          key: const Key('name-field'),
          controller: _name,
          autofocus: true,
          maxLength: 20,
          decoration: InputDecoration(
            hintText: 'e.g. Justin B.',
            errorText: _failed ? 'A name is 2 to 20 characters.' : null,
          ),
          onSubmitted: (_) => _save(),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.isFirst ? 'Later' : 'Cancel'),
      ),
      FilledButton(
        onPressed: _isSaving ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}
