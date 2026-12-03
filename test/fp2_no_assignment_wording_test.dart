import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FP-2 W11 Guard Test: Customer App Assignment Wording', () {
    test('customer/lib contains no internal assignment wording', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue, reason: 'lib directory must exist in customer app');

      final forbiddenPhrases = [
        'قيد التعيين',
        'تعيين المركبة',
        'تم التعيين',
      ];

      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList();

      expect(dartFiles.isNotEmpty, isTrue, reason: 'Should scan dart source files in lib');

      final violations = <String>[];

      for (final file in dartFiles) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          for (final phrase in forbiddenPhrases) {
            if (line.contains(phrase)) {
              violations.add('${file.path}:${i + 1} contains "$phrase" -> ${line.trim()}');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Internal assignment wording must not appear in customer/lib: \n${violations.join('\n')}',
      );
    });
  });
}
