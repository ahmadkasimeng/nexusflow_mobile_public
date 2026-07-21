import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/common/widgets/ink_body.dart';
import 'package:nexusflow_mobile/core/common/widgets/primary_button.dart';

class AuthButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? text;
  final bool isLoading;
  const AuthButton({
    super.key,
    this.onPressed,
    this.text,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AppPrimaryButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
      ),
      child: InkBody(
        text: text,
        child: isLoading
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  color: colorScheme.onPrimary,
                  strokeWidth: 2,
                ),
              )
            : null,
      ),
    );
  }
}
