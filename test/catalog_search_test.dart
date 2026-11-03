// On-device item search across Bangla and English (core/utils/search_text.dart):
// an item named in one script is found by a query typed in the other, and
// a typo or a missing space still finds it.
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/search_text.dart';

Item _item(String id, String name, {String? code}) => Item(id: id, name: name, itemCode: code, salePrice: 100);

void main() {
  group('a word sounds the same in either script', () {
    void same(String bangla, String english) {
      final a = skeletonOf(romanize(normalizeSearch(bangla)));
      final b = skeletonOf(romanize(normalizeSearch(english)));
      expect(a, b, reason: '$bangla and $english');
    }

    test('for the words shops sell by', () {
      same('ফ্যান', 'fan');
      same('চার্জার', 'charger');
      same('স্যামসাং', 'samsung');
      same('ক্যাবল', 'cable');
      same('ব্যাটারি', 'battery');
      same('হেডফোন', 'headphone');
      same('মোবাইল', 'mobile');
      same('এলইডি', 'led');
      same('বাল্ব', 'bulb');
      same('গ্যালাক্সি', 'galaxy');
      same('পাওয়ার', 'power');
      same('ব্যাংক', 'bank');
      same('স্পিকার', 'speaker');
      same('সুইচ', 'switch');
      same('টেলিভিশন', 'television');
      same('লাইটনিং', 'lightning');
      same('অ্যাঙ্কার', 'anker');
      same('হাব', 'hub');
      same('বাস', 'bus');
      same('টিউব', 'tube');
    });

    test('whichever keyboard spelled the letters', () {
      // ড + nukta and ে + া are what some keyboards send for ড় and ো.
      expect(normalizeSearch('বড়'), 'বড়');
      expect(normalizeSearch('মো'), 'মো');
      expect(romanize(normalizeSearch('বড়')), romanize(normalizeSearch('বড়')));
      expect(normalizeSearch('ক‍ষ'), 'কষ');
      expect(normalizeSearch('৩৩W'), '33w');
    });
  });

  group('prefix distance', () {
    test('counts edits to the nearest start of the word', () {
      expect(prefixDistance('charg', 'charger', 1), 0);
      expect(prefixDistance('chargr', 'charger', 1), 1);
      expect(prefixDistance('chagrer', 'charger', 1), 1, reason: 'two letters swapped');
      expect(prefixDistance('xyzw', 'charger', 1), 2, reason: 'capped at max + 1');
    });
  });

  group('catalog search', () {
    final state = CatalogState(
      loaded: true,
      items: [
        _item('fan', 'Fan'),
        _item('phone', 'Hand Phone'),
        _item('charger', 'Anker 33W Charger', code: 'ANK-33W'),
        _item('samsung', 'স্যামসাং গ্যালাক্সি A35'),
        _item('bulb', 'LED Bulb'),
        _item('bank', 'Baseus 20000mAh Power Bank'),
        _item('cable', 'Type-C to Lightning cable'),
        _item('glass', 'টেম্পারড গ্লাস'),
      ],
    );
    List<String> ids(String query) => state.search(query).map((i) => i.id).toList();

    test('finds an English name typed in Bangla', () {
      expect(ids('ফ্যান').first, 'fan');
      expect(ids('চার্জার'), ['charger']);
      expect(ids('এলইডি বাল্ব'), ['bulb']);
      expect(ids('পাওয়ার ব্যাংক'), ['bank']);
    });

    test('finds a Bangla name typed in English', () {
      expect(ids('samsung'), ['samsung']);
      expect(ids('samsung galaxy'), ['samsung']);
      expect(ids('glass'), ['glass']);
    });

    test('leaves out what only shares consonants once a closer match exists', () {
      // "Fan" and "Phone" share f-n; the vowels tell them apart.
      expect(ids('ফ্যান'), ['fan']);
      expect(ids('ফোন'), ['phone']);
    });

    test('forgives typos, missing spaces and Bangla digits', () {
      expect(ids('chargr'), ['charger']);
      expect(ids('powerbank'), ['bank']);
      expect(ids('typec'), ['cable']);
      expect(ids('৩৩w'), ['charger']);
    });

    test('still puts an exact code first and matches part of a word', () {
      expect(ids('ank-33w').first, 'charger');
      expect(ids('light'), ['cable']);
    });

    test('does not stretch a single letter into a match', () {
      expect(ids('ফ'), isEmpty, reason: 'one consonant would match half the catalog');
      expect(ids('xyzw'), isEmpty);
    });
  });

  group('suggestions for a typed name', () {
    // Names from a real shop's catalog that "tep" used to suggest.
    final state = CatalogState(
      loaded: true,
      items: [
        _item('cable', 'ABA Type-B Charging Cable'),
        _item('fan', 'Cartoon Mini Handheld Fan (Cute Portable Fan)'),
        _item('light', 'Osaka 7W (White) Panel Light Sport Light'),
        _item('led', 'LED Bulb 12W'),
        _item('usb', 'USB Hub'),
        _item('mouse', 'AMC Tech Optical Mouse'),
        _item('speaker', 'H9 Music Speaker'),
        _item('marcel', 'MARCEL B81'),
        _item('tplink', 'TP-Link 9V-1A Router Charger'),
        _item('classic', 'GDL Classic (grameen)'),
        _item('plus', 'GDL G Plus'),
        _item('typec', 'ABA Type-C Charging Cable'),
      ],
    );
    List<String> close(String query) => state.search(query, closeOnly: true).map((i) => i.id).toList();
    List<String> ids(String query) => state.search(query).map((i) => i.id).toList();

    test('are only close matches', () {
      expect(close('tep'), isEmpty, reason: '"Type" only shares t-p, "cute Portable" and "white Panel" are two words');
      expect(close('ফ্যান'), ['fan']);
      expect(close('panel light'), ['light']);
    });

    test('run words together only from the start of one', () {
      expect(ids('tepor'), isEmpty, reason: 'the end of "cute" and the start of "Portable"');
      expect(ids('cuteport'), ['fan']);
    });

    test('read capitals spelled out in Bangla', () {
      expect(acronymSpelling('LED'), romanize(normalizeSearch('এলইডি')));
      expect(acronymSpelling('USB'), romanize(normalizeSearch('ইউএসবি')));
      expect(acronymSpelling('TV'), romanize(normalizeSearch('টিভি')));
      expect(close('এলইডি'), ['led']);
      expect(close('ইউএসবি হাব'), ['usb']);
    });

    test('keep a last-resort match out of suggestions but in search', () {
      expect(ids('tep'), containsAll(['cable', 'typec']), reason: 'nothing closer, so search still offers "Type"');
      // "tep" spelled out as the letters T-E-P is not "TP" spelled out, so
      // TP-Link is no closer than Type.
      expect(close('tep'), isEmpty);
    });

    test('let vowels differ but not consonants', () {
      // মাউস is "maus": Mouse, not MARCEL (r for u) or the start of Music.
      expect(close('মাউস'), ['mouse']);
      // গ্লাস is "glas": not Classic (k for g) or Plus (p for g).
      expect(close('গ্লাস'), isEmpty);
    });

    test('rank a name run together above a one-letter typo', () {
      expect(ids('typec').first, 'typec');
    });

    test('take no typo on the first letter', () {
      expect(close('glass'), isEmpty, reason: 'g for c would make it "classic"');
      expect(close('clasic'), ['classic']);
    });

    test('let a long word differ in two vowels', () {
      final routers = CatalogState(loaded: true, items: [_item('router', 'Tenda F6 4 in 1 Router')]);
      expect(routers.search('রাউটার', closeOnly: true).single.id, 'router');
    });
  });
}
