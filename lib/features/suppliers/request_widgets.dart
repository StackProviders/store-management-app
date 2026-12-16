import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import 'supplier_models.dart';

/// What both sides of a request for goods draw the same (NEXT_TASKS ২০).

/// The request's state in words, from where the reader stands.
class RequestChip extends StatelessWidget {
  const RequestChip(this.status, {super.key, this.forSupplier = false});
  final RequestStatus status;
  final bool forSupplier;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (label, tone) = switch (status) {
      RequestStatus.sent => (forSupplier ? l10n.newGoodsRequests : l10n.requestSent, Tone.warning),
      RequestStatus.accepted => (forSupplier ? l10n.youWillSend : l10n.requestAccepted, Tone.success),
      RequestStatus.partial => (forSupplier ? l10n.youWillSendPart : l10n.requestPartial, Tone.info),
      RequestStatus.declined => (forSupplier ? l10n.youCannotSend : l10n.requestDeclined, Tone.danger),
      RequestStatus.received => (forSupplier ? l10n.shopGotGoods : l10n.requestReceived, Tone.neutral),
      RequestStatus.cancelled => (forSupplier ? l10n.shopCalledOff : l10n.statusCancelled, Tone.neutral),
    };
    return StatusChip(status.name, label: label, tone: tone, dense: true);
  }
}

/// A request in a list: who, what (the first products) and how it stands.
class RequestRow extends StatelessWidget {
  const RequestRow({super.key, required this.request, required this.onTap, this.forSupplier = false, this.showStatus = true});
  final SupplierRequest request;
  final VoidCallback onTap;
  final bool forSupplier;

  /// False where the list's own title already says it.
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lines = request.lines;
    return ListRowCard(
      child: AppListRow(
        onTap: onTap,
        leading: AppAvatar(imageUrl: request.otherImage, label: request.otherName, square: forSupplier),
        title: Text(request.otherName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            [
              for (final line in lines.take(2)) '${line.name} ${line.amount(line.quantity)}',
              if (lines.length > 2) '+${formatNumber(lines.length - 2)}',
            ].join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text('${formatDateTime(request.createdAt)} · ${l10n.requestProducts(formatNumber(lines.length))}', maxLines: 1, overflow: TextOverflow.ellipsis),
          if (showStatus) ...[const SizedBox(height: 6), RequestChip(request.status, forSupplier: forSupplier)],
        ]),
        trailing: Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
      ),
    );
  }
}

/// Loads a page of requests older than [before], or the newest.
typedef LoadRequests = Future<({List<SupplierRequest> requests, bool hasMore})> Function({required bool open, DateTime? before});

/// Requests going on, and finished ones, newest first. [revision] changes when
/// something may have moved them, and the list is read again.
class RequestList extends ConsumerStatefulWidget {
  const RequestList({super.key, required this.load, required this.onOpen, required this.empty, this.revision, this.forSupplier = false});

  final LoadRequests load;
  /// Ends when the reader is back: the request may have moved on.
  final Future<void> Function(SupplierRequest request) onOpen;
  final Widget empty;
  final Object? revision;
  final bool forSupplier;

  @override
  ConsumerState<RequestList> createState() => _RequestListState();
}

class _RequestListState extends ConsumerState<RequestList> {
  bool _open = true;
  List<SupplierRequest>? _rows;
  bool _hasMore = false;
  Object? _error;

  /// Which read is the current one: an answer to an older one is dropped.
  int _read = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RequestList old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  Future<void> _load({DateTime? before}) async {
    final read = ++_read;
    try {
      final page = await widget.load(open: _open, before: before);
      if (!mounted || read != _read) return;
      setState(() {
        _rows = [if (before != null) ...?_rows, ...page.requests];
        _hasMore = page.hasMore;
        _error = null;
      });
    } catch (error) {
      if (!mounted || read != _read) return;
      // What is on screen stays; only an empty page has the error to show.
      if (_rows == null) {
        setState(() => _error = error);
      } else {
        showError(context, error);
      }
    }
  }

  Future<void> _openRequest(SupplierRequest request) async {
    await widget.onOpen(request);
    if (mounted) await _load();
  }

  void _show(bool open) {
    if (open == _open) return;
    setState(() {
      _open = open;
      _rows = null;
      _error = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = _rows;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
        child: PillSegments<bool>(expand: true, segments: [(true, l10n.requestsOpen), (false, l10n.requestsDone)], selected: _open, onChanged: _show),
      ),
      Expanded(
        child: rows == null
            ? (_error == null ? const SkeletonList() : ErrorView(error: _error!, onRetry: _load))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: Insets.xxl),
                  children: [
                    if (rows.isEmpty) widget.empty,
                    for (final request in rows)
                      RequestRow(key: ValueKey(request.id), request: request, forSupplier: widget.forSupplier, onTap: () => _openRequest(request)),
                    if (_hasMore)
                      Center(child: TextButton(onPressed: () => _load(before: rows.last.createdAt), child: Text(l10n.showOlder))),
                  ],
                ),
              ),
      ),
    ]);
  }
}

/// The note one side wrote, under who wrote it.
class RequestNote extends StatelessWidget {
  const RequestNote({super.key, required this.from, required this.text});
  final String from;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Insets.md),
        child: AppCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(AppIcons.note, size: 20, color: context.palette.muted),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(from, style: context.text.labelMedium?.copyWith(color: context.palette.muted)),
                Text(text, style: context.text.bodyLarge),
              ]),
            ),
          ]),
        ),
      );
}

/// How much of a product there is: the number, and "low" or "out" in words.
class StockAmount extends StatelessWidget {
  const StockAmount(this.item, {super.key});
  final SupplierItem item;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(
          [formatQuantity(item.stock), ?item.unit].join(' '),
          textAlign: TextAlign.end,
          style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (item.runningOut) ...[const SizedBox(height: 3), StatusChip(item.state, dense: true)],
      ]);
}

/// "Will send 30 pc" beside what was asked: green for all of it, red for none.
class AnswerAmount extends StatelessWidget {
  const AnswerAmount({super.key, required this.line, required this.answer});
  final RequestLine line;
  final Qty answer;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(context.l10n.requestWillSend, style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
        Text(
          line.amount(answer),
          style: context.text.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: answer <= 0 ? context.status.danger : (answer >= line.quantity ? context.status.success : context.status.warning),
          ),
        ),
      ]);
}
