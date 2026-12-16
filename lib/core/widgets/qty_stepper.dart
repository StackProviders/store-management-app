import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../utils/digit_input.dart';
import '../utils/money.dart';
import 'premium.dart';

/// − quantity + on a line of the New sale and New purchase bills.
///
/// The buttons move it by one whole unit and tapping the number types any
/// amount, a fraction included (1.5 kg).
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.value, required this.onChanged, this.min = 1});

  final Qty value;
  final ValueChanged<Qty> onChanged;

  /// Where − stops. 0 where nothing is an answer too.
  final Qty min;

  Future<void> _type(BuildContext context) async {
    final controller = TextEditingController(text: quantityFieldText(value));
    final result = await showDialog<Qty>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.quantity),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [DigitsInputFormatter.quantity],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, parseQuantity(controller.text)), child: Text(dialogContext.l10n.ok)),
        ],
      ),
    );
    if (result != null && (result > 0 || result >= min)) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    Widget round(IconData icon, VoidCallback? onTap, {bool primary = false}) => Pressable(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          scale: 0.9,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: onTap == null ? 0.35 : 1,
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary ? context.colors.primary : context.palette.card,
                shape: BoxShape.circle,
                boxShadow: primary || context.isDark ? null : const [BoxShadow(color: Color(0x12000000), blurRadius: 4, offset: Offset(0, 1))],
              ),
              child: Icon(icon, size: 16, color: primary ? context.colors.onPrimary : context.colors.onSurface),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: context.palette.field, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          round(AppIcons.remove, value > min ? () => onChanged(value < 1 ? 0 : roundQty(value - 1)) : null),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _type(context),
            child: ConstrainedBox(
              // Wide enough for one or two digits; a fraction (1.125) widens
              // it rather than wrapping.
              constraints: const BoxConstraints(minWidth: 34),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: isWholeQty(value) ? 0 : 4),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                  child: Text(formatQuantity(value), key: ValueKey(value), textAlign: TextAlign.center, style: moneyStyle(context.text.titleMedium, weight: FontWeight.w800)),
                ),
              ),
            ),
          ),
          round(AppIcons.add, () => onChanged(roundQty(value + 1)), primary: true),
        ],
      ),
    );
  }
}
