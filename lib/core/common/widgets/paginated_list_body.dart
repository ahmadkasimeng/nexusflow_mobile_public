import 'package:flutter/material.dart';

class PaginatedListBody extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final VoidCallback onLoadMore;
  final bool hasMore;
  final bool isLoadingMore;
  final String? loadMoreError;
  final VoidCallback? onRetryLoadMore;
  final Widget? header;
  final Widget? emptyState;
  final EdgeInsetsGeometry? padding;
  final double loadMoreThreshold;

  const PaginatedListBody({
    super.key,
    required this.onRefresh,
    required this.itemCount,
    required this.itemBuilder,
    required this.onLoadMore,
    required this.hasMore,
    required this.isLoadingMore,
    this.loadMoreError,
    this.onRetryLoadMore,
    this.header,
    this.emptyState,
    this.padding,
    this.loadMoreThreshold = 200,
  });

  @override
  State<PaginatedListBody> createState() => _PaginatedListBodyState();
}

class _PaginatedListBodyState extends State<PaginatedListBody> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final shouldLoadMore =
        widget.hasMore &&
        !widget.isLoadingMore &&
        widget.loadMoreError == null &&
        position.pixels >= position.maxScrollExtent - widget.loadMoreThreshold;

    if (shouldLoadMore) {
      widget.onLoadMore();
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasHeader = widget.header != null;
    final hasItems = widget.itemCount > 0;
    final showEmpty = !hasItems && widget.emptyState != null;
    final totalCount =
        (hasHeader ? 1 : 0) + (showEmpty ? 1 : widget.itemCount) + 1;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding ?? const EdgeInsets.only(bottom: 16),
        itemCount: totalCount,
        itemBuilder: (context, index) {
          if (hasHeader && index == 0) {
            return widget.header!;
          }

          final contentStart = hasHeader ? 1 : 0;
          final footerIndex = totalCount - 1;

          if (index == footerIndex) {
            return _buildFooter(context);
          }

          if (showEmpty) {
            return widget.emptyState!;
          }

          final itemIndex = index - contentStart;
          return widget.itemBuilder(context, itemIndex);
        },
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    if (widget.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (widget.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          children: [
            Text(
              widget.loadMoreError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: widget.onRetryLoadMore ?? widget.onLoadMore,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (widget.hasMore) {
      return const SizedBox(height: 48);
    }

    return const SizedBox(height: 12);
  }
}
