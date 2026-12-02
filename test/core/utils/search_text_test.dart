import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SearchText.normalize', () {
    test('Turkish dotted and dotless i', () {
      expect(SearchText.normalize('İstanbul'), 'istanbul');
      expect(SearchText.normalize('ISPARTA'), 'isparta');
      expect(SearchText.normalize('ılık'), 'ilik');
      expect(SearchText.normalize('IĞDIR'), 'igdir');
    });

    test('folds Turkish letters and common accents', () {
      expect(
        SearchText.normalize('Şeker Çiçeği Ölçü Ünlü'),
        'seker cicegi olcu unlu',
      );
      expect(SearchText.normalize('Kâğıt Mîmar'), 'kagit mimar');
      expect(SearchText.normalize('Café Señor'), 'cafe senor');
    });

    test('drops a stray combining dot', () {
      expect(SearchText.normalize('i̇stanbul'), 'istanbul');
    });

    test('collapses whitespace and trims', () {
      expect(SearchText.normalize('  süt \n\t ekmek  '), 'sut ekmek');
      expect(SearchText.normalize('   '), '');
    });
  });

  test('of joins non-blank fields', () {
    expect(SearchText.of(['Başlık', null, '  ', 'Gövde']), 'baslik govde');
  });

  test('terms splits a normalized query', () {
    expect(SearchText.terms(' Süt  EKMEK '), ['sut', 'ekmek']);
    expect(SearchText.terms('   '), isEmpty);
  });

  test('likePattern escapes LIKE wildcards', () {
    expect(SearchText.likePattern('50%'), r'%50\%%');
    expect(SearchText.likePattern('a_b'), r'%a\_b%');
    expect(SearchText.likePattern(r'c\d'), r'%c\\d%');
  });
}
