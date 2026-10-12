import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../models/models.dart';
import 'common.dart';

typedef PageFetcher<T> = Future<PageResult<T>> Function(int offset, int limit);

/// Infinite, pull-to-refresh list over a paginated endpoint. Each row sits on
/// its own rounded card (docs/UI_UX.md §5.3).
///
/// * Changing [reloadKey] (filters, search) reloads from the first page.
/// * Changing [liveKey] (a change signal: live sync, a save elsewhere)
///   refreshes in place: the rows already loaded are re-fetched in one call,
///   so the list keeps its length and scroll position.
/// Use [header] for summary strips that scroll with the list.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    this.reloadKey,
    this.liveKey,
    this.pageSize = 20,
    this.header,
    this.empty,
    this.separator = true,
    this.cards = true,
    this.padding = const EdgeInsets.only(bottom: 120),
    this.onLoaded,
  });

  final PageFetcher<T> fetch;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final Object? reloadKey;
  final Object? liveKey;
  final int pageSize;
  final Widget? header;
  final Widget? empty;

  /// Dividers between rows when [cards] is off.
  final bool separator;

  /// Rows as separate rounded cards (default) or one flat list.
  final bool cards;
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

  /// Rows that animate in: only the first page of a fresh load.
  int _animateBelow = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadKey != widget.reloadKey) {
      _load(reset: true);
    } else if (oldWidget.liveKey != widget.liveKey) {
      _refreshInPlace();
    }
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
        if (reset) {
          _items.clear();
          _animateBelow = page.items.length;
        }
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

  /// Re-reads the rows on screen without a skeleton or a scroll jump.
  Future<void> _refreshInPlace() async {
    if (!_initialLoaded || _items.isEmpty) return _load(reset: true);
    final generation = ++_generation;
    final limit = _items.length.clamp(widget.pageSize, 100);
    try {
      final page = await widget.fetch(0, limit);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _hasMore = page.hasMore && page.items.isNotEmpty;
        _animateBelow = 0;
        _loading = false;
        _error = null;
      });
      widget.onLoaded?.call(page.total);
    } catch (_) {
      // Keep showing what we have; the next change or pull-to-refresh retries.
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showSkeleton = !_initialLoaded || (_loading && _items.isEmpty && _error == null);
    return RefreshIndicator(
      onRefresh: _refresh,
      color: context.colors.primary,
      backgroundColor: context.palette.card,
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
              child: widget.empty ?? EmptyState(icon: AppIcons.inbox, title: context.l10n.nothingHereYet),
            )
          else
            SliverPadding(
              padding: widget.cards ? widget.padding + const EdgeInsets.only(top: Insets.xs) : widget.padding,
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
                  Widget tile = widget.itemBuilder(context, _items[index], index);
                  if (widget.cards) {
                    tile = ListRowCard(child: tile);
                  } else if (widget.separator && index != _items.length - 1) {
                    tile = Column(mainAxisSize: MainAxisSize.min, children: [tile, const Divider(indent: 72, height: 1)]);
                  }
                  if (index < _animateBelow && index < 12) tile = FadeSlideIn(index: index, child: tile);
                  return tile;
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// A list row's card: rounded, hairline-bordered, ink clipped to the shape.
class ListRowCard extends StatelessWidget {
  const ListRowCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(Radii.lg - 2),
          border: Border.all(color: context.palette.hairline.withValues(alpha: 0.7)),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(Radii.lg - 2),
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: child),
        ),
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
        prefixIcon: const Icon(AppIcons.search, size: 20),
        isDense: true,
        fillColor: context.palette.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.md + 2), borderSide: BorderSide(color: context.palette.hairline)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.md + 2), borderSide: BorderSide(color: context.colors.primary, width: 1.6)),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_controller.text.isNotEmpty)
              IconButton(
                tooltip: context.l10n.clear,
                icon: const Icon(AppIcons.close),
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
