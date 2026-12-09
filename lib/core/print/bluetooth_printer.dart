import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../app_platform.dart';
import '../pdf/invoice_pdf.dart';
import '../providers.dart';
import 'escpos.dart';

/// The two roll widths a Bluetooth receipt printer takes.
enum PrinterPaper { mm58, mm80 }

extension PrinterPaperX on PrinterPaper {
  InvoiceFormat get format => this == PrinterPaper.mm58 ? InvoiceFormat.roll58 : InvoiceFormat.roll80;
  int get dots => this == PrinterPaper.mm58 ? PrinterDots.roll58 : PrinterDots.roll80;
}

/// This phone's Bluetooth receipt printer (plan answer 4ঘ: chosen per phone
/// in App settings → Printer, from the devices paired with the phone).
class PrinterSettings {
  const PrinterSettings({this.address, this.name, this.paper = PrinterPaper.mm58, this.autoPrint = false});

  /// The printer's Bluetooth address; null when none is chosen.
  final String? address;
  final String? name;
  final PrinterPaper paper;

  /// Print one copy of every memo as soon as the sale is saved. Off at first.
  final bool autoPrint;

  bool get isSet => address != null;
}

class PrinterSettingsController extends Notifier<PrinterSettings> {
  static const _kAddress = 'printer.address';
  static const _kName = 'printer.name';
  static const _kPaper = 'printer.paper';
  static const _kAutoPrint = 'printer.autoPrint';

  @override
  PrinterSettings build() {
    final prefs = ref.read(preferencesProvider);
    return PrinterSettings(
      address: prefs.getString(_kAddress),
      name: prefs.getString(_kName),
      paper: prefs.getString(_kPaper) == 'mm80' ? PrinterPaper.mm80 : PrinterPaper.mm58,
      autoPrint: prefs.getBool(_kAutoPrint) ?? false,
    );
  }

  Future<void> choose(PairedPrinter device) async {
    state = PrinterSettings(address: device.address, name: device.name, paper: state.paper, autoPrint: state.autoPrint);
    final prefs = ref.read(preferencesProvider);
    await prefs.setString(_kAddress, device.address);
    await prefs.setString(_kName, device.name);
  }

  /// Back to the phone's print menu for every print.
  Future<void> forget() async {
    state = PrinterSettings(paper: state.paper);
    final prefs = ref.read(preferencesProvider);
    await prefs.remove(_kAddress);
    await prefs.remove(_kName);
    await prefs.remove(_kAutoPrint);
  }

  Future<void> setPaper(PrinterPaper paper) async {
    state = PrinterSettings(address: state.address, name: state.name, paper: paper, autoPrint: state.autoPrint);
    await ref.read(preferencesProvider).setString(_kPaper, paper.name);
  }

  Future<void> setAutoPrint(bool on) async {
    state = PrinterSettings(address: state.address, name: state.name, paper: state.paper, autoPrint: on);
    await ref.read(preferencesProvider).setBool(_kAutoPrint, on);
  }
}

final printerSettingsProvider = NotifierProvider<PrinterSettingsController, PrinterSettings>(PrinterSettingsController.new);

/// Printing straight to a Bluetooth printer is built for Android only (plan
/// answer 4ঘ); elsewhere Print opens the system's print menu as before.
final bluetoothPrintingSupportedProvider = Provider<bool>((_) => AppPlatform.isAndroid);

/// Print goes straight to this phone's Bluetooth printer.
final bluetoothPrintReadyProvider = Provider<bool>(
  (ref) => ref.watch(bluetoothPrintingSupportedProvider) && ref.watch(printerSettingsProvider).isSet,
);

/// A device paired with the phone in its Bluetooth settings. [isPrinter] is
/// what the device says it is; many cheap printers say nothing, so every
/// paired device is offered, printers first.
class PairedPrinter {
  const PairedPrinter({required this.name, required this.address, this.isPrinter = false});

  factory PairedPrinter.fromMap(Map<Object?, Object?> map) => PairedPrinter(
        name: (map['name'] as String?)?.trim().isNotEmpty ?? false ? (map['name'] as String).trim() : (map['address'] as String),
        address: map['address'] as String,
        isPrinter: map['isPrinter'] == true,
      );

  final String name;
  final String address;
  final bool isPrinter;
}

/// Whether the phone can print over Bluetooth right now.
class BluetoothStatus {
  const BluetoothStatus({required this.available, required this.enabled, required this.permitted});

  factory BluetoothStatus.fromMap(Map<Object?, Object?> map) => BluetoothStatus(
        available: map['available'] == true,
        enabled: map['enabled'] == true,
        permitted: map['permitted'] == true,
      );

  /// The phone has Bluetooth at all.
  final bool available;
  final bool enabled;

  /// Android 12+ asks for "Nearby devices" before the app may talk to a printer.
  final bool permitted;
}

/// Why a print did not happen; [code] picks the message.
class PrinterException implements Exception {
  const PrinterException(this.code, [this.detail]);

  /// NO_BLUETOOTH, BT_OFF, NO_PERMISSION, NO_PRINTER, CONNECT_FAILED,
  /// WRITE_FAILED or RENDER_FAILED.
  final String code;
  final String? detail;

  @override
  String toString() => 'PrinterException($code${detail == null ? '' : ': $detail'})';
}

/// The Android side (android/.../ReceiptPrinter.kt), behind an interface so
/// tests can stand in for the phone.
abstract class PrinterChannel {
  Future<BluetoothStatus> status();

  /// Asks for "Nearby devices"; true once granted.
  Future<bool> requestPermission();

  Future<List<PairedPrinter>> paired();

  /// Connects, writes [bytes] and lets go of the printer.
  Future<void> send(String address, Uint8List bytes);

  Future<void> openBluetoothSettings();
}

class MethodChannelPrinter implements PrinterChannel {
  static const _channel = MethodChannel('mystore/printer');

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw PrinterException(error.code, error.message);
    } on MissingPluginException {
      throw const PrinterException('NO_BLUETOOTH');
    }
  }

  @override
  Future<BluetoothStatus> status() async =>
      BluetoothStatus.fromMap(await _call<Map<Object?, Object?>>('status') ?? const {});

  @override
  Future<bool> requestPermission() async => await _call<bool>('requestPermission') ?? false;

  @override
  Future<List<PairedPrinter>> paired() async {
    final list = await _call<List<Object?>>('paired') ?? const [];
    final devices = [for (final item in list) PairedPrinter.fromMap(item! as Map<Object?, Object?>)];
    // Printers first, then by name.
    return devices..sort((a, b) => a.isPrinter == b.isPrinter ? a.name.compareTo(b.name) : (a.isPrinter ? -1 : 1));
  }

  @override
  Future<void> send(String address, Uint8List bytes) => _call<void>('print', {'address': address, 'bytes': bytes});

  @override
  Future<void> openBluetoothSettings() => _call<void>('openSettings');
}

final printerChannelProvider = Provider<PrinterChannel>((_) => MethodChannelPrinter());

/// One page of a PDF as pixels, 4 bytes (RGBA) each.
class RasterImage {
  const RasterImage(this.rgba, this.width, this.height);
  final Uint8List rgba;
  final int width;
  final int height;
}

typedef PdfRasterizer = Future<RasterImage> Function(Uint8List pdf, double dpi);

/// The printing plugin draws the page natively; tests, which have no
/// native side, put a picture of their own here.
final pdfRasterizerProvider = Provider<PdfRasterizer>((_) => (pdf, dpi) async {
      final page = await Printing.raster(pdf, pages: const [0], dpi: dpi).first;
      return RasterImage(page.pixels, page.width, page.height);
    });

/// Prints a receipt on this phone's Bluetooth printer: the same roll layout
/// as the PDF (58 or 80 mm, from the printer's settings), drawn to the
/// printer's width and sent as ESC/POS.
class ReceiptPrinter {
  ReceiptPrinter(this._ref);
  final Ref _ref;

  /// [build] makes the PDF for the roll size it is given.
  Future<void> print(Future<Uint8List> Function(InvoiceFormat format) build) async {
    final settings = _ref.read(printerSettingsProvider);
    final address = settings.address;
    if (address == null) throw const PrinterException('NO_PRINTER');
    final channel = _ref.read(printerChannelProvider);

    final status = await channel.status();
    if (!status.available) throw const PrinterException('NO_BLUETOOTH');
    if (!status.permitted && !await channel.requestPermission()) throw const PrinterException('NO_PERMISSION');
    if (!status.enabled) throw const PrinterException('BT_OFF');

    final Uint8List bytes;
    try {
      final format = settings.paper.format;
      final pdf = await build(format);
      // Drawn at the resolution that makes the page exactly as wide as the
      // printer's head, so no line of text is squeezed.
      final dpi = settings.paper.dots * 72 / format.page.width;
      final image = await _ref.read(pdfRasterizerProvider)(pdf, dpi);
      bytes = escPosImage(image.rgba, image.width, image.height, dots: settings.paper.dots);
    } catch (error) {
      throw PrinterException('RENDER_FAILED', '$error');
    }
    await channel.send(address, bytes);
  }
}

final receiptPrinterProvider = Provider<ReceiptPrinter>(ReceiptPrinter.new);
