import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../app_platform.dart';
import '../shop_types.dart' show normalizeBdMobile;
import '../utils/money.dart';

/// The two WhatsApps a shop's phone may have.
enum WhatsAppApp { personal, business }

extension WhatsAppAppX on WhatsAppApp {
  String get package => this == WhatsAppApp.business ? 'com.whatsapp.w4b' : 'com.whatsapp';
}

/// A number as WhatsApp addresses it, the country code and the digits: a
/// Bangladeshi mobile however it was typed ("০১৭১১-২২৩৩৪৪" → "8801711223344"),
/// or a number from abroad written with its own code ("+44 7700 900123").
/// Null for anything else; WhatsApp then asks which chat.
String? whatsAppNumber(String? phone) {
  if (phone == null) return null;
  final bd = normalizeBdMobile(phone);
  if (bd != null) return '88$bd';
  final typed = toWesternDigits(phone).trim();
  if (!typed.startsWith('+') && !typed.startsWith('00')) return null;
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  return digits.length >= 8 && digits.length <= 15 ? digits : null;
}

/// The Android side (android/.../WhatsAppShare.kt), behind an interface so
/// tests can stand in for the phone.
abstract class WhatsAppChannel {
  /// The WhatsApps installed on this phone.
  Future<List<WhatsAppApp>> apps();

  /// Opens [number]'s chat in [app] with the PDF attached; without a number,
  /// WhatsApp asks which chat. False when WhatsApp could not be opened.
  Future<bool> sendPdf(Uint8List bytes, {required String filename, required WhatsAppApp app, String? number});
}

class MethodChannelWhatsApp implements WhatsAppChannel {
  static const _channel = MethodChannel('mystore/whatsapp');

  @override
  Future<List<WhatsAppApp>> apps() async {
    try {
      final names = await _channel.invokeListMethod<String>('apps') ?? const [];
      return [for (final app in WhatsAppApp.values) if (names.contains(app.package)) app];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<bool> sendPdf(Uint8List bytes, {required String filename, required WhatsAppApp app, String? number}) async {
    // In the cache folder the app shares through its file provider
    // (res/xml/update_paths.xml, "memos/").
    final dir = Directory('${(await getTemporaryDirectory()).path}/memos');
    await dir.create(recursive: true);
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    try {
      return await _channel.invokeMethod<bool>('sendFile', {'path': file.path, 'number': number, 'package': app.package}) ?? false;
    } on PlatformException {
      return false;
    }
  }
}

final whatsAppChannelProvider = Provider<WhatsAppChannel>((_) => MethodChannelWhatsApp());

/// Straight to the customer's chat is built for Android only (plan answer
/// 4ঘ); elsewhere the button stays "Share invoice".
final whatsAppDirectSupportedProvider = Provider<bool>((_) => AppPlatform.isAndroid);
