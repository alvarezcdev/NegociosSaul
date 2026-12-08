import 'package:caja_negocio/core/money_cop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoneyCop.format', () {
    test('formatea montos positivos, cero y negativos en pesos colombianos', () {
      expect(MoneyCop.format(0), '\$ 0');
      expect(MoneyCop.format(500), '\$ 500');
      expect(MoneyCop.format(15000), '\$ 15.000');
      expect(MoneyCop.format(1250000), '\$ 1.250.000');
      expect(MoneyCop.format(-5000), '-\$ 5.000');
    });
  });

  group('MoneyCop.tryParse', () {
    test('acepta formatos comunes escritos por el usuario', () {
      expect(MoneyCop.tryParse('15000'), 15000);
      expect(MoneyCop.tryParse('15.000'), 15000);
      expect(MoneyCop.tryParse('\$ 1.250.000'), 1250000);
      expect(MoneyCop.tryParse('0'), 0);
    });

    test('rechaza textos vacíos, negativos o con letras', () {
      expect(MoneyCop.tryParse(''), isNull);
      expect(MoneyCop.tryParse('   '), isNull);
      expect(MoneyCop.tryParse('-5000'), isNull);
      expect(MoneyCop.tryParse('15mil'), isNull);
    });
  });
}
