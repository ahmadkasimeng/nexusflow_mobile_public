import 'package:flutter/material.dart';

/// A wrapper around [RefreshIndicator] that ensures the pull-to-refresh
/// gesture is always detectable — even when the child content is shorter
/// than the viewport.
///
/// Place it inside a parent that provides bounded height (e.g. [Expanded]).
class RefreshableItemList extends StatelessWidget {
  /// Called when the user triggers a pull-to-refresh.
  final Future<void> Function() onRefresh;

  /// The scrollable child.  If the child is NOT inherently scrollable
  /// (e.g. a lone [Text] or [Column]), wrap it in a [SingleChildScrollView]
  /// before passing it here.
  final Widget child;

  const RefreshableItemList({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: child,
            ),
          );
        },
      ),
    );
  }
}
