import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/common/widgets/auth_session_ending_gate.dart';

void main() {
  testWidgets('blocks taps and covers content while session is ending', (
    tester,
  ) async {
    var tapCount = 0;
    final actionFocusNode = FocusNode();
    addTearDown(actionFocusNode.dispose);

    Future<void> pumpGate({required bool isSessionEnding}) {
      return tester.pumpWidget(
        MaterialApp(
          home: AuthSessionEndingGate(
            isSessionEnding: isSessionEnding,
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  focusNode: actionFocusNode,
                  onPressed: () => tapCount++,
                  child: const Text('Sensitive action'),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pumpGate(isSessionEnding: true);
    expect(find.byType(ColoredBox), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is IgnorePointer && widget.ignoring,
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ExcludeFocus && widget.excluding,
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ExcludeSemantics && widget.excluding,
      ),
      findsWidgets,
    );
    expect(find.bySemanticsLabel('Signing out'), findsOneWidget);
    expect(find.bySemanticsLabel('Sensitive action'), findsNothing);
    await tester.tap(find.text('Sensitive action'), warnIfMissed: false);
    await tester.pump();
    expect(tapCount, 0);

    await pumpGate(isSessionEnding: false);
    await tester.tap(find.text('Sensitive action'));
    await tester.pump();
    expect(tapCount, 1);
    actionFocusNode.requestFocus();
    await tester.pump();
    expect(actionFocusNode.hasFocus, isTrue);

    await pumpGate(isSessionEnding: true);
    await tester.pump();
    expect(actionFocusNode.hasFocus, isFalse);
  });
}
