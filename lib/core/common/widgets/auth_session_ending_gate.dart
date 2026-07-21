import 'package:flutter/material.dart';

/// Covers and blocks the mounted application while a session is ending.
class AuthSessionEndingGate extends StatefulWidget {
  const AuthSessionEndingGate({
    required this.isSessionEnding,
    required this.child,
    super.key,
  });

  final bool isSessionEnding;
  final Widget child;

  @override
  State<AuthSessionEndingGate> createState() => _AuthSessionEndingGateState();
}

class _AuthSessionEndingGateState extends State<AuthSessionEndingGate> {
  final FocusNode _barrierFocusNode = FocusNode(
    debugLabel: 'AuthSessionEndingBarrier',
    skipTraversal: true,
  );

  @override
  void initState() {
    super.initState();
    if (widget.isSessionEnding) _focusBarrierAfterFrame();
  }

  @override
  void didUpdateWidget(AuthSessionEndingGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSessionEnding && !oldWidget.isSessionEnding) {
      _focusBarrierAfterFrame();
    }
  }

  @override
  void dispose() {
    _barrierFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isSessionEnding) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: ExcludeFocus(child: IgnorePointer(child: widget.child)),
        ),
        Positioned.fill(
          child: Focus(
            focusNode: _barrierFocusNode,
            descendantsAreFocusable: false,
            child: AbsorbPointer(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: Semantics(
                  label: 'Signing out',
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _focusBarrierAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isSessionEnding) {
        _barrierFocusNode.requestFocus();
      }
    });
  }
}
