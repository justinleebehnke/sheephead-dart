import 'package:flutter/material.dart';

/// Opened from its home screen, an iPhone fades and blurs the top of the app
/// just under the status bar, which smudged the title. There, everything
/// starts a little lower, as it would below a notch.
class BelowStatusFade extends StatelessWidget {
  const BelowStatusFade({
    super.key,
    required this.isFaded,
    required this.child,
  });

  /// Whether the phone fades the top of the app.
  final bool isFaded;
  final Widget child;

  /// How far down the fade reaches.
  static const depth = 20.0;

  @override
  Widget build(BuildContext context) {
    if (!isFaded) return child;
    final media = MediaQuery.of(context);
    const below = EdgeInsets.only(top: depth);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding + below,
        viewPadding: media.viewPadding + below,
      ),
      child: child,
    );
  }
}
