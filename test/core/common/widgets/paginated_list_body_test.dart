import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/common/widgets/paginated_list_body.dart';

void main() {
  Widget buildHarness({
    required bool hasMore,
    required bool isLoadingMore,
    String? loadMoreError,
    required VoidCallback onLoadMore,
    VoidCallback? onRetryLoadMore,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 500,
          child: PaginatedListBody(
            onRefresh: () async {},
            itemCount: 30,
            itemBuilder: (context, index) =>
                SizedBox(height: 56, child: Text('Item $index')),
            onLoadMore: onLoadMore,
            hasMore: hasMore,
            isLoadingMore: isLoadingMore,
            loadMoreError: loadMoreError,
            onRetryLoadMore: onRetryLoadMore,
          ),
        ),
      ),
    );
  }

  testWidgets('triggers onLoadMore when scrolled near the bottom', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      buildHarness(
        hasMore: true,
        isLoadingMore: false,
        onLoadMore: () => calls++,
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();

    expect(calls, greaterThan(0));
  });

  testWidgets('shows bottom loader while loading more', (tester) async {
    await tester.pumpWidget(
      buildHarness(hasMore: true, isLoadingMore: true, onLoadMore: () {}),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows retry button on load-more error', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      buildHarness(
        hasMore: true,
        isLoadingMore: false,
        loadMoreError: 'Failed to load more',
        onLoadMore: () {},
        onRetryLoadMore: () => retried = true,
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();

    expect(find.text('Failed to load more'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(retried, true);
  });
}
