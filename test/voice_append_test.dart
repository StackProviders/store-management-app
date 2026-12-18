// NEXT_TASKS ৫৩: saying a name into a box that already has words keeps them
// and adds the spoken ones after.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/widgets/voice_search.dart';

void main() {
  test('spoken words go after what was typed, with one space', () {
    final box = TextEditingController(text: 'ইলেকট্রনিক গ্যাজেট');
    appendSpoken(box, 'রাউটার');
    expect(box.text, 'ইলেকট্রনিক গ্যাজেট রাউটার');
    expect(box.selection, const TextSelection.collapsed(offset: 'ইলেকট্রনিক গ্যাজেট রাউটার'.length));

    // A box that already ends in a space gets no second one.
    appendSpoken(box..text = 'Walton ', 'fan 16');
    expect(box.text, 'Walton fan 16');
  });

  test('an empty box takes the words as they are; nothing heard changes nothing', () {
    final box = TextEditingController();
    appendSpoken(box, ' ওসাকা 5 ওয়াট ');
    expect(box.text, 'ওসাকা 5 ওয়াট');

    appendSpoken(box, '   ');
    expect(box.text, 'ওসাকা 5 ওয়াট');

    appendSpoken(box..text = '   ', 'নাপা');
    expect(box.text, 'নাপা');
  });
}
