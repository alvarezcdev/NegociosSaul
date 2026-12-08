/// Utilidades deterministas para manejar pesos colombianos (COP) sin punto flotante.
///
/// Todos los montos se representan en enteros (`int`) para garantizar precisión
/// contable exacta en caja, catálogo y cuentas por cobrar.
class MoneyCop {
  const MoneyCop._();

  /// Formatea un monto entero en pesos colombianos, por ejemplo `15000` -> `\$ 15.000`.
  static String format(int amountCop) {
    final bool isNegative = amountCop < 0;
    final String formattedDigits = formatPlain(amountCop.abs());
    return isNegative ? '-\$ $formattedDigits' : '\$ $formattedDigits';
  }

  /// Formatea un monto sin el símbolo de moneda, por ejemplo `1250000` -> `1.250.000`.
  static String formatPlain(int amountCop) {
    final String digits = amountCop.abs().toString();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final int remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return amountCop < 0 ? '-${buffer.toString()}' : buffer.toString();
  }

  /// Convierte un texto ingresado por el usuario (ej. `\$ 15.000`, `15.000`, `15000`)
  /// a un entero positivo o cero en COP. Retorna `null` si el texto es inválido o negativo.
  static int? tryParse(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final String cleaned = trimmed
        .replaceAll('\$', '')
        .replaceAll('.', '')
        .replaceAll(',', '')
        .replaceAll(' ', '');

    if (cleaned.isEmpty || !RegExp(r'^\d+$').hasMatch(cleaned)) {
      return null;
    }
    return int.tryParse(cleaned);
  }
}
