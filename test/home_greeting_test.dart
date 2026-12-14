// NEXT_TASKS ১: the Home greeting follows the clock and greets by the
// name people use, not the title in front of it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

void main() {
  final bn = lookupAppLocalizations(const Locale('bn'));

  test('the part of the day follows the hour', () {
    String at(int hour) => greetingFor(DateTime(2026, 12, 14, hour), bn, null);
    expect(at(1), 'শুভ রাত্রি');
    expect(at(4), 'শুভ রাত্রি');
    expect(at(5), 'শুভ সকাল');
    expect(at(11), 'শুভ সকাল');
    expect(at(12), 'শুভ দুপুর');
    expect(at(15), 'শুভ বিকেল');
    expect(at(18), 'শুভ সন্ধ্যা');
    expect(at(20), 'শুভ রাত্রি');
    expect(at(23), 'শুভ রাত্রি');
  });

  test('a title before the name is skipped', () {
    expect(displayFirstName('MD Minhas'), 'Minhas');
    expect(displayFirstName('Md. Minhaj Uddin'), 'Minhaj');
    expect(displayFirstName('মোঃ করিম মিয়া'), 'করিম');
    expect(displayFirstName('Mohammad Ali'), 'Ali');
    expect(displayFirstName('  Rahim   Uddin '), 'Rahim');
    expect(displayFirstName('MD'), 'MD');
    expect(displayFirstName(null), '');
  });

  test('the name goes into the greeting', () {
    expect(greetingFor(DateTime(2026, 12, 14, 9), bn, 'MD Minhas'), contains('Minhas'));
    expect(greetingFor(DateTime(2026, 12, 14, 9), bn, 'MD Minhas'), isNot(contains('MD')));
  });
}
