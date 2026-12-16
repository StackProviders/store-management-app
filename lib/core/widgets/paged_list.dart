import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../models/models.dart';
import 'common.dart';
import 'desktop_table.dart';
import 'voice_search.dart';

typedef PageFetcher<T> = Future<PageResult<T>> Function(int offset, int limit);

/// Infinite, pull-to-refresh list over a paginated endpoint. Each row sits on
/// its own rounded card (docs/UI_UX.md §5.3).
///
/// * Changing [reloadKey] (filters, search) reloads from the first page.
/// * Changing [liveKey] (a change signal: live sync, a save elsewhere)
///   refreshes in place: the rows already loaded are re-fetched in one call,
///   so the list keeps its length and scroll position.
/// Use [header] for summary strips that scroll with the list.
///
/// The next page is requested well before the end (about one and a half
/// screens ahead), and a first page too short to scroll pulls the next one
/// at once, so scrolling never waits at a spinner on a fast connection.
/// Give [sectionOf] to group rows under headers (e.g. one per day); rows must
/// arrive sorted by it.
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
    this.sectionOf,
    this.sectionHeader,
    this.endLabel,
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

  /// Section key of a row; a header is shown where it changes.
  final Object? Function(T item)? sectionOf;

  /// Header above the first row of a section (defaults to nothing).
  final Widget Function(BuildContext context, T first)? sectionHeader;

  /// Footer once every row is loaded, given the total; null hides it.
  final String Function(int total)? endLabel;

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
  int _total = 0;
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
    final position = _scroll.position;
    if (position.extentAfter < position.viewportDimension * 1.5 + 200) _load();
  }

  /// A page that doesn't fill the screen can't be scrolled to load the next.
  void _fillViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_hasMore || _loading || _error != null || !_scroll.hasClients) return;
      final position = _scroll.position;
      if (position.extentAfter < position.viewportDimension) _load();
    });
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
        _total = page.total;
        _loading = false;
        _initialLoaded = true;
      });
      widget.onLoaded?.call(page.total);
      _fillViewport();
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
        _total = page.total;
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
            // Not SliverFillRemaining: the skeleton measures the space it is
            // given, and that sliver asks its child for intrinsics instead.
            const SliverToBoxAdapter(child: SkeletonList())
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
                    final end = widget.endLabel;
                    if (end == null || _items.length < widget.pageSize) return const SizedBox(height: Insets.lg);
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.sm),
                      child: Text(end(_total), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                    );
                  }
                  final item = _items[index];
                  Widget tile = widget.itemBuilder(context, item, index);
                  if (widget.cards) {
                    tile = ListRowCard(child: tile);
                  } else if (widget.separator && index != _items.length - 1) {
                    tile = Column(mainAxisSize: MainAxisSize.min, children: [tile, const Divider(indent: 72, height: 1)]);
                  }
                  final section = widget.sectionOf;
                  final header = widget.sectionHeader;
                  if (section != null && header != null && (index == 0 || section(_items[index - 1]) != section(item))) {
                    tile = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [header(context, item), tile],
                    );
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
          boxShadow: context.palette.cardShadow,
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
    this.focusNode,
    this.onSubmitted,
    this.voice = false,
  });

  final ValueChanged<String> onChanged;

  /// A mic for searching by voice (plan step 6, ড৩).
  final bool voice;
  final String? hint;
  final String initial;
  final bool autofocus;
  final Widget? trailing;
  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// Enter pressed (or a barcode reader's burst ended): the trimmed text, at
  /// once rather than after the debounce.
  final ValueChanged<String>? onSubmitted;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController(text: widget.initial);
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // The owner may fill the field itself (a scanned barcode): follow the
    // controller so the clear button appears for that text too.
    _controller.addListener(_textChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_textChanged);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _textChanged() {
    if (mounted) setState(() {});
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => widget.onChanged(value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final submitted = widget.onSubmitted;
    final field = TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onChanged: _changed,
      onSubmitted: submitted == null
          ? null
          : (value) {
              _debounce?.cancel();
              submitted(value.trim());
            },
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
            if (widget.voice && _controller.text.isEmpty)
              VoiceSearchButton(
                onText: (text) {
                  _controller.text = text;
                  _debounce?.cancel();
                  widget.onChanged(text);
                },
              ),
            ?widget.trailing,
          ],
        ),
      ),
    );
    if (!context.isExpanded) return field;
    // Down goes from the words into the list they found.
    return CallbackShortcuts(bindings: {const SingleActivator(LogicalKeyboardKey.arrowDown): TableLine.focusFirst}, child: field);
  }
}
