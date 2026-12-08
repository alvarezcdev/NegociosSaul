import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/money_cop.dart';

/// Campo numérico optimizado para ingresar montos en pesos colombianos (COP).
class CopAmountField extends StatelessWidget {
  const CopAmountField({
    super.key,
    required this.controller,
    required this.label,
    this.helperText,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String? helperText;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
      ],
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        prefixText: '\$ ',
        suffixText: 'COP',
        helperText: helperText,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

/// Formatea fecha y hora de forma corta y legible para Colombia.
String formatDateTimeShort(DateTime dt) {
  final String day = dt.day.toString().padLeft(2, '0');
  final String month = dt.month.toString().padLeft(2, '0');
  final String hour = dt.hour.toString().padLeft(2, '0');
  final String minute = dt.minute.toString().padLeft(2, '0');
  return '$day/$month/${dt.year} $hour:$minute';
}

/// Formatea únicamente la fecha (DD/MM/AAAA).
String formatDateOnly(DateTime dt) {
  final String day = dt.day.toString().padLeft(2, '0');
  final String month = dt.month.toString().padLeft(2, '0');
  return '$day/$month/${dt.year}';
}

/// Muestra un mensaje de confirmación o error sin saturar la pantalla.
void showAppMessage(BuildContext context, String message, {bool isError = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 15)),
        backgroundColor: isError ? Colors.red.shade700 : Colors.teal.shade800,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Lee un entero válido desde un controlador de texto COP o muestra error.
int? parseCopOrNotify(BuildContext context, String raw, {required String fieldName}) {
  final int? parsed = MoneyCop.tryParse(raw);
  if (parsed == null) {
    showAppMessage(
      context,
      'Ingresa un valor válido en pesos COP para "$fieldName".',
      isError: true,
    );
    return null;
  }
  return parsed;
}
