import 'package:flutter/material.dart';

class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({super.key, this.onPressed, this.style, this.child});

  final VoidCallback? onPressed; // Nullable to make it disabled
  final ButtonStyle? style;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    // Here is the key! We apply the theme styling ONCE.
    // We don't have to repeat this on every page.
    return ElevatedButton(
      style: style,
      onPressed: onPressed, // Disable if loading
      child: child,
    );
  }
}
