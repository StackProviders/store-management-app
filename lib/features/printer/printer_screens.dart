import 'dart:async';

import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/pdf/documents_pdf.dart' show buildTestPrintPdf;
import '../../core/pdf/invoice_pdf.dart';
import '../../core/print/bluetooth_printer.dart';
import '../../core/providers.dart';
import '../../core/share/whatsapp.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';

/// Bluetooth receipt printing and WhatsApp memos (plan step 4ঘ).
///
/// A phone with a Bluetooth printer chosen in App settings → Printer prints
/// there with one tap: the memo's own 58/80 mm roll layout, Bangla and all,
/// sent as a picture. Anything that goes wrong says why and offers to try
/// again or to print another way (the phone's print menu, any paper). The
/// memo is saved either way: printing is only ever about paper.

/// What went wrong, for the person at the counter.
String printerErrorMessage(AppLocalizations l10n, String code) => switch (code) {
      'BT_OFF' => l10n.printErrBtOff,
      'NO_PERMISSION' => l10n.printErrPermission,
      'NO_BLUETOOTH' => l10n.printerNoBluetooth,
      'NO_PRINTER' => l10n.printErrNoPrinter,
      'WRITE_FAILED' => l10n.printErrWrite,
      'RENDER_FAILED' => l10n.printErrRender,
      _ => l10n.printErrConnect,
    };

/// Prints on this phone's Bluetooth printer with a progress spinner. On a
/// failure it says why and offers to try again, to print [otherWay] (when
/// given), or to open the Bluetooth settings when Bluetooth is off.
///
/// [build] makes the PDF for the roll size the printer is set to. True once
/// the receipt went to the printer.
Future<bool> printOnBluetooth(
  BuildContext context,
  WidgetRef ref,
  Future<Uint8List> Function(InvoiceFormat format) build, {
  Future<void> Function()? otherWay,
}) async {
  while (true) {
    if (!context.mounted) return false;
    String? failed;
    var finished = false;
    await runWithProgress<void>(context, () async {
      try {
        await ref.read(receiptPrinterProvider).print(build);
        finished = true;
      } on PrinterException catch (error) {
        failed = error.code;
      }
    });
    if (!context.mounted) return false;
    if (finished) {
      showSuccess(context, context.l10n.printSent);
      return true;
    }
    // Neither printed nor a printer's refusal: runWithProgress said why.
    if (failed == null) return false;
    final choice = await _showPrintFailed(context, failed!, canPrintOtherWay: otherWay != null);
    if (!context.mounted) return false;
    switch (choice) {
      case _PrintChoice.retry:
        continue;
      case _PrintChoice.otherWay:
        await otherWay?.call();
      case _PrintChoice.bluetoothSettings:
        await ref.read(printerChannelProvider).openBluetoothSettings();
      case null:
        break;
    }
    return false;
  }
}

/// Prints without asking anything, for the copy printed on its own after a
/// sale: null when it printed, else the reason's code. [printer] is read
/// before the sale's screen can go away.
Future<String?> printQuietly(ReceiptPrinter printer, Future<Uint8List> Function(InvoiceFormat format) build) async {
  try {
    await printer.print(build);
    return null;
  } on PrinterException catch (error) {
    return error.code;
  } catch (_) {
    return 'RENDER_FAILED';
  }
}

enum _PrintChoice { retry, otherWay, bluetoothSettings }

Future<_PrintChoice?> _showPrintFailed(BuildContext context, String code, {required bool canPrintOtherWay}) {
  final l10n = context.l10n;
  return showAppModal<_PrintChoice>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(alignment: Alignment.centerLeft, child: IconTile(AppIcons.print, color: sheetContext.status.warning, size: 52)),
            const SizedBox(height: Insets.lg),
            Text(l10n.printFailedTitle, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: Insets.sm),
            Text(printerErrorMessage(l10n, code), style: sheetContext.text.bodyMedium?.copyWith(color: sheetContext.palette.muted)),
            const SizedBox(height: Insets.xl),
            FilledButton.icon(
              onPressed: () => Navigator.pop(sheetContext, _PrintChoice.retry),
              icon: const Icon(AppIcons.refresh, size: 18),
              label: Text(l10n.retry),
            ),
            if (code == 'BT_OFF') ...[
              const SizedBox(height: Insets.sm),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(sheetContext, _PrintChoice.bluetoothSettings),
                icon: const Icon(AppIcons.bluetooth, size: 18),
                label: Text(l10n.printerOpenBluetooth),
              ),
            ],
            if (canPrintOtherWay) ...[
              const SizedBox(height: Insets.sm),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(sheetContext, _PrintChoice.otherWay),
                icon: const Icon(AppIcons.document, size: 18),
                label: Text(l10n.printOtherWay),
              ),
            ],
            const SizedBox(height: Insets.xs),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.pop(sheetContext),
              child: Text(l10n.close),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The copy printed on its own after a sale, as one line in the sale's
/// sheet: printing, printed, or why not (the sheet's Print button tries again).
class AutoPrintStatus extends StatelessWidget {
  const AutoPrintStatus({super.key, required this.job});

  /// Null when it printed, else the reason's code.
  final Future<String?> job;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<String?>(
      future: job,
      builder: (context, snapshot) {
        final done = snapshot.connectionState == ConnectionState.done;
        final failed = done && snapshot.data != null;
        final tone = !done ? context.palette.muted : (failed ? context.status.warning : context.status.success);
        return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (!done)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          else
            Icon(failed ? AppIcons.warning : AppIcons.checkCircle, size: 18, color: tone),
          const SizedBox(width: Insets.sm),
          Flexible(
            child: Text(
              !done ? l10n.printing : (failed ? l10n.printNotDone : l10n.printDone),
              style: context.text.bodyMedium?.copyWith(color: tone, fontWeight: FontWeight.w600),
            ),
          ),
        ]);
      },
    );
  }
}

/// Opens the customer's chat in WhatsApp with the PDF attached (plan answer
/// 4ঘ), so the seller only taps Send. With both WhatsApps on the phone it
/// asks which; with none, or off Android, it opens the phone's share menu
/// as "Share invoice" always did.
Future<void> sendPdfOnWhatsApp(
  BuildContext context,
  WidgetRef ref, {
  required Future<Uint8List> Function() build,
  required String filename,
  String? phone,
}) async {
  final channel = ref.read(whatsAppChannelProvider);
  final apps = ref.read(whatsAppDirectSupportedProvider) ? await channel.apps() : const <WhatsAppApp>[];
  if (!context.mounted) return;
  final bytes = await runWithProgress(context, build);
  if (bytes == null || !context.mounted) return;
  if (apps.isEmpty) {
    await Printing.sharePdf(bytes: bytes, filename: filename);
    return;
  }
  final app = apps.length == 1
      ? apps.single
      : await pickOption<WhatsAppApp>(
          context,
          title: context.l10n.whatsAppPick,
          options: apps,
          label: (app) => app == WhatsAppApp.business ? context.l10n.whatsAppBusiness : context.l10n.whatsApp,
          icon: (_) => AppIcons.whatsapp,
        );
  if (app == null || !context.mounted) return;
  final opened = await channel.sendPdf(bytes, filename: filename, app: app, number: whatsAppNumber(phone));
  if (!opened && context.mounted) showInfo(context, context.l10n.whatsAppNotOpened);
}

// ── App settings → Printer ─────────────────────────────────────────────────

/// What the phone's Bluetooth says, and the devices paired with it.
final _bluetoothProvider = FutureProvider.autoDispose<(BluetoothStatus, List<PairedPrinter>)>((ref) async {
  final channel = ref.read(printerChannelProvider);
  final status = await channel.status();
  // Without "Nearby devices" Android does not say what is paired.
  final paired = status.available && status.permitted ? await channel.paired() : const <PairedPrinter>[];
  return (status, paired);
});

/// This phone's Bluetooth printer (plan answer 4ঘ): paired in the phone's
/// own Bluetooth settings, then chosen here from the paired list, with the
/// paper width, the copy after each sale, and a test print.
class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the phone's Bluetooth settings, the paired list may have grown.
    _lifecycle = AppLifecycleListener(onResume: () => ref.invalidate(_bluetoothProvider));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _testPrint(PrinterSettings settings) async {
    final store = ref.read(storeProvider);
    await printOnBluetooth(
      context,
      ref,
      (format) => buildTestPrintPdf(storeName: store?.name ?? 'My Store', printerName: settings.name ?? settings.address ?? '', format: format),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = ref.watch(printerSettingsProvider);
    final bluetooth = ref.watch(_bluetoothProvider);
    final controller = ref.read(printerSettingsProvider.notifier);
    final channel = ref.read(printerChannelProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bluetoothPrinter)),
      body: AsyncValueView<(BluetoothStatus, List<PairedPrinter>)>(
        value: bluetooth,
        onRetry: () => ref.invalidate(_bluetoothProvider),
        data: (data) {
          final (status, paired) = data;
          return RefreshIndicator(
            onRefresh: () => ref.refresh(_bluetoothProvider.future),
            child: ListView(
              padding: const EdgeInsets.only(bottom: Insets.xxl),
              children: [
                if (!status.available)
                  _Notice(text: l10n.printerNoBluetooth)
                else if (!status.permitted)
                  _Notice(
                    text: l10n.printerPermissionNeeded,
                    action: l10n.printerAllow,
                    onAction: () async {
                      await channel.requestPermission();
                      ref.invalidate(_bluetoothProvider);
                    },
                  )
                else if (!status.enabled)
                  _Notice(text: l10n.printerBluetoothOff, action: l10n.printerOpenBluetooth, onAction: channel.openBluetoothSettings),
                SettingsSection(
                  title: l10n.printerPaired,
                  children: [
                    if (paired.isEmpty && status.permitted)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.sm),
                        child: Text(l10n.printerNonePaired, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                      ),
                    if (paired.isNotEmpty)
                      RadioGroup<String>(
                        groupValue: settings.address,
                        onChanged: (address) {
                          final device = paired.firstWhere((d) => d.address == address);
                          unawaited(controller.choose(device));
                        },
                        child: Column(children: [
                          for (final device in paired)
                            RadioListTile<String>(
                              value: device.address,
                              title: Text(device.name),
                              subtitle: Text(device.address),
                              secondary: Icon(device.isPrinter ? AppIcons.print : AppIcons.bluetooth),
                            ),
                        ]),
                      ),
                    if (status.available)
                      SettingsRow(
                        icon: AppIcons.bluetooth,
                        title: l10n.printerPairNew,
                        subtitle: l10n.printerPairHint,
                        onTap: channel.openBluetoothSettings,
                      ),
                  ],
                ),
                SettingsSection(
                  title: l10n.printerPaper,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.md),
                      child: PillSegments<PrinterPaper>(
                        expand: true,
                        segments: [(PrinterPaper.mm58, l10n.paper58), (PrinterPaper.mm80, l10n.paper80)],
                        selected: settings.paper,
                        onChanged: controller.setPaper,
                      ),
                    ),
                  ],
                ),
                SettingsSection(
                  children: [
                    SettingsSwitchRow(
                      icon: AppIcons.print,
                      title: l10n.printerAutoPrint,
                      subtitle: l10n.printerAutoPrintHint,
                      value: settings.isSet && settings.autoPrint,
                      onChanged: settings.isSet ? controller.setAutoPrint : null,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    FilledButton.icon(
                      onPressed: settings.isSet ? () => _testPrint(settings) : null,
                      icon: const Icon(AppIcons.print, size: 18),
                      label: Text(l10n.printerTest),
                    ),
                    if (settings.isSet) ...[
                      const SizedBox(height: Insets.sm),
                      TextButton(
                        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          controller.forget();
                        },
                        child: Text(l10n.printerForget),
                      ),
                    ],
                  ]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Why printing can't work yet, and the one thing that fixes it.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tone = context.status.warning;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
      child: Container(
        padding: const EdgeInsets.all(Insets.md),
        decoration: BoxDecoration(color: tone.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(Radii.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(AppIcons.bluetooth, color: tone, size: 22),
            const SizedBox(width: Insets.md),
            Expanded(child: Text(text, style: context.text.bodyMedium)),
          ]),
          // Under the text, so a long label never squeezes it on a narrow phone.
          if (action != null) ...[
            const SizedBox(height: Insets.sm),
            Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton.tonal(onPressed: onAction, child: Text(action!))),
          ],
        ]),
      ),
    );
  }
}
