import 'package:dio/dio.dart';

import '../../l10n/l10n.dart';
import '../utils/money.dart';

/// Every failure the UI can see. Built from the server's
/// `{ error: { code, message, details } }` envelope or from transport errors.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.status,
    this.fieldErrors = const {},
    this.retryAfter,
    this.requestId,
    this.details = const {},
  });

  final String code;
  final String message;
  final int? status;
  final Map<String, List<String>> fieldErrors;
  final Duration? retryAfter;
  final String? requestId;

  /// The envelope's `error.details` (e.g. `reason` on ACCOUNT_BANNED,
  /// `minSupportedVersion` on UPGRADE_REQUIRED).
  final Map<String, dynamic> details;

  bool get isNetwork => code == 'NETWORK' || code == 'TIMEOUT';

  /// Errors that block the whole app until the user updates or the server is back.
  bool get isBlocking => code == 'UPGRADE_REQUIRED' || code == 'MAINTENANCE';
  bool get isUnauthenticated => status == 401;
  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;
  bool get isValidation => status == 422;

  /// The first error for a form field (`name`, `items.0.quantity`, …).
  String? fieldError(String field) {
    final errors = fieldErrors[field];
    return (errors == null || errors.isEmpty) ? null : errors.first;
  }

  @override
  String toString() => message;

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      if (error.error is ApiException) return error.error as ApiException;
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
          return ApiException(code: 'TIMEOUT', message: currentL10n.errTimeout);
        case DioExceptionType.connectionError:
          return ApiException(code: 'NETWORK', message: currentL10n.errOffline);
        case DioExceptionType.cancel:
          return ApiException(code: 'CANCELLED', message: currentL10n.errCancelled);
        case DioExceptionType.badResponse:
          return fromResponse(error.response);
        case DioExceptionType.badCertificate:
          return ApiException(code: 'NETWORK', message: currentL10n.errSecureConnection);
        case DioExceptionType.unknown:
          return ApiException(code: 'NETWORK', message: currentL10n.errOffline);
      }
    }
    return ApiException(code: 'UNKNOWN', message: error.toString());
  }

  static ApiException fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final data = response?.data;
    if (data is Map && data['error'] is Map) {
      final err = Map<String, dynamic>.from(data['error'] as Map);
      final details = err['details'];
      final fieldErrors = <String, List<String>>{};
      if (details is Map && details['fieldErrors'] is Map) {
        (details['fieldErrors'] as Map).forEach((key, value) {
          if (value is List) fieldErrors[key.toString()] = value.map((e) => e.toString()).toList();
        });
      }
      final retryHeader = response?.headers.value('retry-after');
      final code = (err['code'] ?? 'ERROR').toString();
      return ApiException(
        code: code,
        message: _memoRuleMessage(code, details) ?? (err['message'] ?? currentL10n.errorGeneric).toString(),
        status: status,
        fieldErrors: fieldErrors,
        retryAfter: retryHeader == null ? null : Duration(seconds: int.tryParse(retryHeader) ?? 0),
        requestId: err['requestId']?.toString(),
        details: details is Map ? Map<String, dynamic>.from(details) : const {},
      );
    }
    return ApiException(
      code: status != null && status >= 500 ? 'SERVER' : 'ERROR',
      message: status != null && status >= 500 ? currentL10n.errServer : currentL10n.errorGeneric,
      status: status,
    );
  }
}

/// The memo rules the server keeps (plan step 4ক), in the app's language
/// rather than the server's English.
String? _memoRuleMessage(String code, Object? details) => switch (code) {
      'CREDIT_NEEDS_CUSTOMER' => currentL10n.creditCustomerHelp,
      'BELOW_COST' => currentL10n.errBelowCost(details is Map ? (details['items'] ?? '').toString() : ''),
      'SALE_CANCELLED' => currentL10n.errSaleCancelled,
      // A memo made offline sold a unit another memo has sold since (4খ).
      'SERIAL_SOLD' => currentL10n.errSerialSold(details is Map ? (details['serials'] ?? '').toString() : ''),
      // A unit sent to another shop on a challan, still on the way (5খ).
      'SERIAL_ON_THE_WAY' => currentL10n.errSerialOnTheWay(details is Map ? (details['serials'] ?? '').toString() : ''),
      // A closed branch (5ঘ, ট৭).
      'STORE_CLOSED' => currentL10n.errStoreClosed,
      // Credit with another branch's customer or supplier, not allowed for this role (ত৩).
      'SHARED_PARTY_CREDIT' => currentL10n.errSharedPartyCredit,
      // Reports to the developer not set up on the server (round থ).
      'FEEDBACK_OFF' => currentL10n.errFeedbackOff,
      // Cancelling and cash close (4গ).
      'NO_ACCOUNT_FOR_ADVANCE' => currentL10n.errNoAccountForAdvance,
      // A bill paid from the customer's advance for more than it holds now (NEXT_TASKS ০খ).
      'NOT_ENOUGH_ADVANCE' => currentL10n.errNotEnoughAdvance(formatMoney(details is Map ? (details['usable'] as num? ?? 0) : 0)),
      'KEPT_MORE_THAN_COUNTED' => currentL10n.cashKeptTooMuch,
      'NOTES_DO_NOT_ADD_UP' => currentL10n.errNotesDoNotAddUp,
      'OPENING_NEEDED' => currentL10n.errOpeningNeeded,
      // Goods between shops, and godowns (5খ). The send form marks each
      // short line with what is in stock.
      'NOT_ENOUGH_STOCK' => currentL10n.errTransferStock,
      'GODOWN_NO_SALES' => currentL10n.errGodownNoSales,
      'NOT_CANCELLABLE' => currentL10n.errTransferNotCancellable,
      'NOT_ON_THE_WAY' || 'NOT_SHORT' => currentL10n.errTransferNotOnTheWay,
      'ITEM_GONE' => currentL10n.errTransferItemGone,
      'MORE_THAN_SENT' => currentL10n.errMoreThanSent,
      'SERIAL_NOT_ON_TRANSFER' => currentL10n.errSerialsNotOnTheWay(_serials(details)),
      'SERIAL_NOT_IN_STOCK' => currentL10n.errSerialsNotInStock(_serials(details)),
      _ => null,
    };

/// The serial numbers a refusal names (`details.fieldErrors.serials`).
String _serials(Object? details) {
  final fields = details is Map ? details['fieldErrors'] : null;
  final serials = fields is Map ? fields['serials'] : null;
  return serials is List ? serials.join(', ') : '';
}

/// Short, friendly text for any thrown error.
String errorMessage(Object error) => ApiException.from(error).message;
