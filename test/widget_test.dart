import 'package:flutter_test/flutter_test.dart';
import 'package:kasin/utils/format.dart';

void main() {
  test('format rupiah', () {
    expect(rp(0), 'Rp0');
    expect(rp(10000), 'Rp10.000');
    expect(rp(1500000), 'Rp1.500.000');
    expect(rp(-25000), '-Rp25.000');
  });

  test('parse rupiah', () {
    expect(parseRp('15.000'), 15000);
    expect(parseRp('Rp 3.000.000'), 3000000);
    expect(parseRp(''), 0);
  });

  test('inisial nama', () {
    expect(initials('Rina Lestari'), 'RL');
    expect(initials('andi'), 'A');
  });
}
