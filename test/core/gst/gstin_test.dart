import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/gst/gstin.dart';

void main() {
  test('accepts valid GSTINs', () {
    expect(Gstin.validate('27AAPFU0939F1ZV'), isNull);
    expect(Gstin.validate('33AAACH7409R1Z8'), isNull);
  });

  test('tolerates spaces and lower case', () {
    expect(Gstin.validate(' 27aapfu0939f1zv '), isNull);
    expect(Gstin.normalize('27 aapfu 0939f1zv'), '27AAPFU0939F1ZV');
  });

  test('rejects a typo through the check character', () {
    expect(Gstin.validate('27AAPFU0939F1ZW'), contains('typos'));
  });

  test('rejects bad length, format and state code', () {
    expect(Gstin.validate('27AAPFU0939F1Z'), contains('15 characters'));
    expect(Gstin.validate('27AAPFU0939F1XV'), contains('format'));
    expect(Gstin.validate('99AAPFU0939F1ZV'), contains('state code'));
  });

  test('extracts the state code and PAN', () {
    expect(Gstin.stateCodeOf('27AAPFU0939F1ZV'), '27');
    expect(Gstin.panOf('27AAPFU0939F1ZV'), 'AAPFU0939F');
  });
}
