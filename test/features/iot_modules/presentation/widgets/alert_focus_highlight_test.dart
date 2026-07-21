import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/alert_focus_highlight.dart';

void main() {
  testWidgets('shows a persistent critical alert source cue', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AlertFocusHighlight(
            active: true,
            notificationId: 'notification-1',
            severity: PushNotificationSeverity.critical,
            moduleName: 'Kitchen gas sensor',
            child: Card(child: SizedBox(height: 120, width: 320)),
          ),
        ),
      ),
    );

    expect(find.text('Critical alert source'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label ==
                'Critical alert source: Kitchen gas sensor',
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Critical alert source'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not decorate an inactive module', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AlertFocusHighlight(
            active: false,
            notificationId: 'notification-1',
            severity: PushNotificationSeverity.warning,
            moduleName: 'Rain sensor',
            child: Text('Normal module'),
          ),
        ),
      ),
    );

    expect(find.text('Normal module'), findsOneWidget);
    expect(find.text('Warning source'), findsNothing);
  });
}
