import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../models/models.dart';
import 'common.dart';

typedef PageFetcher<T> = Future<PageResult<T>> Function(int offset, int limit);

/// Infinite, pull-to-refresh list over a paginated endpoint.
///
/// Changing [reloadKey] (filters, search, or a change signal) reloads from the
/// first page. Use [header] for summary strips that scroll with the list.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    this.reloadKey,
    this.pageSize = 20,
    this.header,
    this.empty,
    this.separator = true,
    this.padding = const EdgeInsets.only(bottom: 96),
    this.onLoaded,
  });

  final PageFetcher<T> fetch;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final Object? reloadKey;
  final int pageSize;
  final Widget? header;
  final Widget? empty;
  final bool separator;
  final EdgeInsets padding;
  final void Function(int total)? onLoaded;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final _items = <T>[];
  final _scroll = ScrollController();
  Object? _error;
  bool _loading = false;
  bool _hasMore = true;
  bool _initialLoaded = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadKey != widget.reloadKey) _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    if (!reset && !_hasMore) return;
    final generation = reset ? ++_generation : _generation;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _hasMore = true;
    });
    try {
      final page = await widget.fetch(reset ? 0 : _items.length, widget.pageSize);
      if (!mounted || generation != _generation) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(page.items);
        _hasMore = page.hasMore && page.items.isNotEmpty;
        _loading = false;
        _initialLoaded = true;
      });
      widget.onLoaded?.call(page.total);
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
        _initialLoaded = true;
      });
    }
  }

  Future<void> _refresh() => _load(reset: true);

  @override
  Widget build(BuildContext context) {
    final showSkeleton = !_initialLoaded || (_loading && _items.isEmpty && _error == null);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.header != null) SliverToBoxAdapter(child: widget.header),
          if (showSkeleton)
            const SliverFillRemaining(hasScrollBody: false, child: SkeletonList())
          else if (_error != null && _items.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: ErrorView(error: _error!, onRetry: _refresh))
          else if (_items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: widget.empty ?? EmptyState(icon: Icons.inbox_outlined, title: context.l10n.nothingHereYet),
            )
          else
            SliverPadding(
              padding: widget.padding,
              sliver: SliverList.builder(
                itemCount: _items.length + 1,
                itemBuilder: (context, index) {
                  if (index == _items.length) {
                    if (_error != null) return ErrorView(error: _error!, onRetry: _load, compact: true);
                    if (_hasMore) {
                      return const Padding(
                        padding: EdgeInsets.all(Insets.lg),
                        child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
                      );
                    }
                    return const SizedBox(height: Insets.lg);
                  }
                  final tile = widget.itemBuilder(context, _items[index], index);
                  if (!widget.separator || index == _items.length - 1) return tile;
                  return Column(mainAxisSize: MainAxisSize.min, children: [tile, const Divider(indent: 72, height: 1)]);
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Debounced search box for list headers.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.onChanged,
    this.hint,
    this.initial = '',
    this.autofocus = false,
    this.trailing,
    this.controller,
  });

  final ValueChanged<String> onChanged;
  final String? hint;
  final String initial;
  final bool autofocus;
  final Widget? trailing;
  final TextEditingController? controller;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController(text: widget.initial);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => widget.onChanged(value.trim()));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      autofocus: widget.autofocus,
      onChanged: _changed,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint ?? context.l10n.search,
        prefixIcon: const Icon(Icons.search_rounded),
        isDense: true,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_controller.text.isNotEmpty)
              IconButton(
                tooltip: context.l10n.clear,
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _controller.clear();
                  _changed('');
                },
              ),
            ?widget.trailing,
          ],
        ),
      ),
    );
  }
}
