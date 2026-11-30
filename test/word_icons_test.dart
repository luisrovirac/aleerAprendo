import 'package:a_leer_aprendo/core/word_icons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('"mesa" encuentra la mesa de Material Icons', () {
    final r = searchWordIcons('mesa');
    expect(r.first, 'material:table_restaurant');
    expect(wordIcon(r.first), isNotNull);
  });

  test('busca en español e inglés y filtra por colección', () {
    expect(searchWordIcons('casa', library: 'iconsax'), contains('home'));
    expect(
      searchWordIcons('casa', library: 'material'),
      contains('material:house'),
    );
    expect(searchWordIcons('chair', library: 'iconsax'), isEmpty);
  });

  test('las claves guardadas se resuelven', () {
    expect(wordIcon('home'), isNotNull);
    expect(wordIcon('material:chair'), isNotNull);
    expect(wordIcon('no_existe'), isNull);
    expect(wordIconName('material:chair'), 'chair');
  });
}
