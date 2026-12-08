import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/money_cop.dart';
import '../../models/cash_movement.dart';
import '../../models/product.dart';
import '../../services/ledger_service.dart';
import '../widgets/money_field.dart';

/// Pantalla principal de Flujo de Caja: arqueo del día, ventas rápidas y gastos.
class CashFlowScreen extends StatefulWidget {
  const CashFlowScreen({
    super.key,
    required this.service,
    required this.refreshTick,
    required this.onDataChanged,
  });

  final LedgerService service;
  final int refreshTick;
  final VoidCallback onDataChanged;

  @override
  State<CashFlowScreen> createState() => _CashFlowScreenState();
}

class _CashFlowScreenState extends State<CashFlowScreen> {
  List<CashMovement> _movements = <CashMovement>[];
  List<Product> _activeProducts = <Product>[];
  bool _onlyToday = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant CashFlowScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final List<CashMovement> movements = await widget.service.listMovements();
    final List<Product> products =
        await widget.service.listProducts(includeInactive: false);
    if (!mounted) return;
    setState(() {
      _movements = movements;
      _activeProducts = products;
      _loading = false;
    });
  }

  Future<void> _showOpeningDialog() async {
    final TextEditingController amountCtrl = TextEditingController();
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Base inicial de caja'),
        content: CopAmountField(
          controller: amountCtrl,
          label: 'Efectivo inicial hoy',
          helperText: 'Ej: 50000 para \$ 50.000',
          autofocus: true,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final int? amount = parseCopOrNotify(
                ctx,
                amountCtrl.text,
                fieldName: 'Efectivo inicial',
              );
              if (amount == null) return;
              await widget.service.recordCashOpening(amountCop: amount);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Guardar base'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      showAppMessage(context, 'Base inicial registrada en caja.');
      widget.onDataChanged();
    }
  }

  Future<void> _showQuickSaleDialog() async {
    final TextEditingController amountCtrl = TextEditingController();
    final TextEditingController descCtrl = TextEditingController();
    Product? selectedProduct;
    int quantity = 1;

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) {
          return AlertDialog(
            title: const Text('Registrar venta'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_activeProducts.isNotEmpty) ...<Widget>[
                    DropdownButtonFormField<Product?>(
                      value: selectedProduct,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Producto del catálogo (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      items: <DropdownMenuItem<Product?>>[
                        const DropdownMenuItem<Product?>(
                          value: null,
                          child: Text('Monto libre / Sin catálogo'),
                        ),
                        ..._activeProducts.map(
                          (Product p) => DropdownMenuItem<Product?>(
                            value: p,
                            child: Text(
                              '${p.name} (${MoneyCop.format(p.salePriceCop)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (Product? p) {
                        setDialogState(() {
                          selectedProduct = p;
                          if (p != null) {
                            descCtrl.text = p.name;
                            amountCtrl.text = (p.salePriceCop * quantity).toString();
                          }
                        });
                      },
                    ),
                    if (selectedProduct != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          const Text('Cantidad:', style: TextStyle(fontSize: 16)),
                          const Spacer(),
                          IconButton.outlined(
                            onPressed: quantity > 1
                                ? () {
                                    setDialogState(() {
                                      quantity--;
                                      amountCtrl.text =
                                          (selectedProduct!.salePriceCop * quantity).toString();
                                    });
                                  }
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              '$quantity',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton.outlined(
                            onPressed: () {
                              setDialogState(() {
                                quantity++;
                                amountCtrl.text =
                                    (selectedProduct!.salePriceCop * quantity).toString();
                              });
                            },
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                  CopAmountField(
                    controller: amountCtrl,
                    label: 'Valor de la venta',
                    autofocus: _activeProducts.isEmpty,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Detalle (opcional)',
                      hintText: 'Ej: Pan y leche',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () async {
                  if (selectedProduct != null) {
                    await widget.service.recordProductSale(
                      product: selectedProduct!,
                      quantity: quantity,
                    );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                    return;
                  }
                  final int? amount = parseCopOrNotify(
                    ctx,
                    amountCtrl.text,
                    fieldName: 'Valor de la venta',
                  );
                  if (amount == null || amount <= 0) {
                    if (amount == 0) {
                      showAppMessage(ctx, 'La venta debe ser mayor a \$ 0.', isError: true);
                    }
                    return;
                  }
                  await widget.service.recordSale(
                    amountCop: amount,
                    description: descCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Guardar venta'),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true && mounted) {
      showAppMessage(context, 'Venta sumada a caja.');
      widget.onDataChanged();
    }
  }

  Future<void> _showExpenseDialog() async {
    final TextEditingController amountCtrl = TextEditingController();
    final TextEditingController descCtrl = TextEditingController();

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Registrar gasto / salida'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CopAmountField(
              controller: amountCtrl,
              label: 'Valor del gasto',
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Concepto del gasto',
                hintText: 'Ej: Pago proveedor, bolsas, domicilio',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.deepOrange.shade700),
            onPressed: () async {
              final int? amount = parseCopOrNotify(
                ctx,
                amountCtrl.text,
                fieldName: 'Valor del gasto',
              );
              if (amount == null || amount <= 0) {
                if (amount == 0) {
                  showAppMessage(ctx, 'El gasto debe ser mayor a \$ 0.', isError: true);
                }
                return;
              }
              if (descCtrl.text.trim().isEmpty) {
                showAppMessage(ctx, 'Escribe el concepto del gasto.', isError: true);
                return;
              }
              await widget.service.recordExpense(
                amountCop: amount,
                description: descCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Guardar gasto'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      showAppMessage(context, 'Gasto descontado de caja.');
      widget.onDataChanged();
    }
  }

  Future<void> _copyBackupToClipboard() async {
    final String jsonBackup = await widget.service.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonBackup));
    if (mounted) {
      showAppMessage(
        context,
        'Respaldo JSON copiado al portapapeles. Guárdalo en Notas o Drive.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final CashFlowSummary summary = widget.service.computeSummary(
      _movements,
      forDay: _onlyToday ? now : null,
    );
    final List<CashMovement> visibleMovements = _onlyToday
        ? _movements
            .where(
              (CashMovement m) =>
                  m.occurredAt.year == now.year &&
                  m.occurredAt.month == now.month &&
                  m.occurredAt.day == now.day,
            )
            .toList()
        : _movements;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caja del Negocio'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Copiar respaldo JSON',
            onPressed: _copyBackupToClipboard,
            icon: const Icon(Icons.backup_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                _onlyToday ? 'Efectivo en caja hoy' : 'Balance total acumulado',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              SegmentedButton<bool>(
                                segments: const <ButtonSegment<bool>>[
                                  ButtonSegment<bool>(value: true, label: Text('Hoy')),
                                  ButtonSegment<bool>(value: false, label: Text('Todo')),
                                ],
                                selected: <bool>{_onlyToday},
                                onSelectionChanged: (Set<bool> selection) {
                                  setState(() => _onlyToday = selection.first);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            MoneyCop.format(summary.netBalanceCop),
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            children: <Widget>[
                              _MetricText('Base', MoneyCop.format(summary.openingCop)),
                              _MetricText('Ventas', MoneyCop.format(summary.salesCop)),
                              _MetricText('Cobros', MoneyCop.format(summary.debtCollectionsCop)),
                              _MetricText('Gastos', MoneyCop.format(summary.expensesCop)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: _showQuickSaleDialog,
                          icon: const Icon(Icons.add_shopping_cart),
                          label: const Text('Venta rápida'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: _showExpenseDialog,
                          icon: const Icon(Icons.remove_circle_outline),
                          label: const Text('Gasto'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: _showOpeningDialog,
                    icon: const Icon(Icons.savings_outlined),
                    label: const Text('Anotar base inicial de caja'),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _onlyToday ? 'Movimientos de hoy' : 'Historial completo',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  if (visibleMovements.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Todavía no hay movimientos registrados. Usa "Venta rápida" o "Gasto" para comenzar.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    ...visibleMovements.map((CashMovement m) {
                      final bool isIncome = m.type.isIncome;
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isIncome
                                ? Colors.teal.withValues(alpha: 0.14)
                                : Colors.deepOrange.withValues(alpha: 0.14),
                            child: Icon(
                              isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                              color: isIncome ? Colors.teal.shade800 : Colors.deepOrange.shade800,
                            ),
                          ),
                          title: Text(
                            m.description,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${m.type.label} • ${formatDateTimeShort(m.occurredAt)}',
                          ),
                          trailing: Text(
                            '${isIncome ? '+' : '-'}${MoneyCop.format(m.amountCop)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isIncome ? Colors.teal.shade800 : Colors.deepOrange.shade800,
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _MetricText extends StatelessWidget {
  const _MetricText(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ],
    );
  }
}
