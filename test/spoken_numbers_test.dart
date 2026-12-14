// NEXT_TASKS ৩: numbers said to the voice search arrive as digits.
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/utils/spoken_numbers.dart';

void main() {
  test('Bangla number words', () {
    expect(spokenNumbersToDigits('ওসাকা পাঁচ ওয়াট'), 'ওসাকা 5 ওয়াট');
    expect(spokenNumbersToDigits('ওসাকা পনেরো ওয়াট'), 'ওসাকা 15 ওয়াট');
    expect(spokenNumbersToDigits('নাপা পাঁচশো'), 'নাপা 500');
    expect(spokenNumbersToDigits('দুই শো গ্রাম'), '200 গ্রাম');
    expect(spokenNumbersToDigits('এক হাজার পাঁচশো'), '1500');
    expect(spokenNumbersToDigits('একশো পঞ্চাশ'), '150');
    expect(spokenNumbersToDigits('নিরানব্বই'), '99');
    expect(spokenNumbersToDigits('পাঁচ পাঁচ'), '5 5');
  });

  test('both spellings of য় are read', () {
    expect(spokenNumbersToDigits('ছয় কেজি'), '6 কেজি');
    expect(spokenNumbersToDigits('ছয় কেজি'), '6 কেজি');
    expect(spokenNumbersToDigits('নয়'), '9');
  });

  test('English number words', () {
    expect(spokenNumbersToDigits('Osaka fifteen watt'), 'Osaka 15 watt');
    expect(spokenNumbersToDigits('osaka five watt'), 'osaka 5 watt');
    expect(spokenNumbersToDigits('twenty five'), '25');
    expect(spokenNumbersToDigits('twenty-five kg'), '25 kg');
    expect(spokenNumbersToDigits('one hundred twenty'), '120');
    expect(spokenNumbersToDigits('two thousand'), '2000');
  });

  test('Bangla digits become ASCII, other words stay', () {
    expect(spokenNumbersToDigits('ওসাকা ১৫ ওয়াট'), 'ওসাকা 15 ওয়াট');
    expect(spokenNumbersToDigits('Walton Fan'), 'Walton Fan');
    expect(spokenNumbersToDigits('বিশাল'), 'বিশাল');
    expect(spokenNumbersToDigits('  '), '');
  });
}
