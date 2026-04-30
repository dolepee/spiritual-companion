import 'package:flutter_test/flutter_test.dart';
import 'package:spiritual_companion/services/quran_tajweed_service.dart';

void main() {
  tearDown(QuranTajweedService.clearCaches);

  test('parses tajweed tags into styled text segments', () {
    final segments = QuranTajweedService.parseTajweedSegments(
      'A <tajweed class=madda_normal>B</tajweed> C <span class=end>1</span>',
    );

    expect(segments.map((segment) => segment.text).join(), 'A B C ');
    expect(segments[0].ruleClass, isNull);
    expect(segments[1].text, 'B');
    expect(segments[1].ruleClass, 'madda_normal');
  });

  test('parses a tajweed API page by verse key', () {
    final page = QuranTajweedService.parseTajweedPage({
      'verses': [
        {
          'verse_key': '1:1',
          'text_uthmani_tajweed':
              '<tajweed class=ham_wasl>A</tajweed> B <span class=end>1</span>',
        },
      ],
    });

    expect(page.keys, contains('1:1'));
    expect(page['1:1']!.map((segment) => segment.text).join(), 'A B ');
    expect(page['1:1']!.first.ruleClass, 'ham_wasl');
  });
}
