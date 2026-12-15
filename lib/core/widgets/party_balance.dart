import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../models/models.dart';
import '../utils/money.dart';

/// Which way a party's money runs, read from the shop's side, as khata apps
/// draw it (owner, 2026-12-14): red with an "in" arrow when the shop is to
/// get it (a customer's due, a supplier paid ahead), green with an "out"
/// arrow when the party is (a customer's advance, a supplier to be paid).
/// The word under it says which of those it is, so colour is never the only
/// cue.
///
/// [inline] puts it on one line for a subtitle ("↙ ৳180 পাবেন"); otherwise
/// the amount sits over the word, right-aligned, for a list row's trailing.
/// Someone the shop both sells to and buys from ([Party.bothWays]) is never
/// "in advance": what is below zero may be goods taken on credit, so it says
/// who is to pay.
///
/// A settled party shows "হিসাব মিটেছে" only when [showSettled].
class PartyBalance extends StatelessWidget {
  const PartyBalance(this.party, {super.key, this.inline = false, this.showSettled = false});

  final Party party;
  final bool inline;
  final bool showSettled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!party.hasDue && !party.inAdvance) {
      if (!showSettled) return const SizedBox.shrink();
      return Text(l10n.settled, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: context.palette.subtle));
    }
    final toShop = party.balance > 0;
    final color = toShop ? context.status.danger : context.status.success;
    final label = party.hasDue || party.bothWays ? (party.paysShop ? l10n.toCollect : l10n.toPay) : l10n.advance;
    final amount = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(toShop ? AppIcons.moneyIn : AppIcons.moneyOut, size: inline ? 13 : 14, color: color),
      const SizedBox(width: 3),
      Flexible(
        child: Text(
          formatMoney(party.due.abs()),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: moneyStyle(inline ? context.text.bodyMedium : context.text.titleSmall, weight: FontWeight.w800).copyWith(color: color),
        ),
      ),
    ]);
    final word = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (inline ? context.text.bodySmall : context.text.labelSmall)?.copyWith(color: color, fontWeight: FontWeight.w600),
    );
    return Semantics(
      label: '$label ${formatMoney(party.due.abs())}',
      excludeSemantics: true,
      child: inline
          ? Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: amount), const SizedBox(width: 4), word])
          : Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [amount, word]),
    );
  }
}
