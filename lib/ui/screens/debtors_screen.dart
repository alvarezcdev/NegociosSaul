import 'package:flutter/material.dart';

import '../../core/money_cop.dart';
import '../../models/debtor.dart';
import '../../models/product.dart';
import '../../services/ledger_service.dart';
import '../widgets/money_field.dart';

enum _DebtorFilter { todos, morosos, pendientes, pagados }

/// Pantalla de control de deudores, morosos, abonos parciales y tachado de pagados.
class DebtorsScreen extends StatefulWidget {
  const DebtorsScreen({
    super.key,
    required this.service,
    required this.refreshTick,
    required this.onDataChanged,
  });

  final LedgerService service;
  final int refreshTick;
  final VoidCallback onDataChanged;

  @override
  State<DebtorsScreen> createState() => _DebtorsScreenState();
}

class _DebtorsScreenState extends State<DebtorsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Debtor> _debtors = <Debtor>[];
  List<Product> _activeProducts = <Product>[];
  _DebtorFilter _filter = _DebtorFilter.todos;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant DebtorsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final List<Debtor> debtors = await widget.service.listSortedDebtors();
    final List<Product> products =
        await widget.service.listProducts(includeInactive: false);
    if (!mounted) return;
    setState(() {
      _debtors = debtors;
      _activeProducts = products;
      _loading = false;
    });
  }

  Future<void> _showNewDebtorDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController phoneCtrl = TextEditingController();
    final TextEditingController conceptCtrl = TextEditingController();
    final TextEditingController amountCtrl = TextEditingController();
    Product? selectedProduct;
    DateTime? dueDate = DateTime.now().add(const Duration(days: 8));

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) {
          return AlertDialog(
            title: const Text('Anotar nuevo fiado / deudor'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del cliente',
                      hintText: 'Ej: Doña Marta',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Celular / WhatsApp (opcional)',
                      hintText: 'Ej: 3001234567',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_activeProducts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<Product?>(
                      value: selectedProduct,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Producto fiado (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      items: <DropdownMenuItem<Product?>>[
                        const DropdownMenuItem<Product?>(
                          value: null,
                          child: Text('Otro / Monto manual'),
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
                            conceptCtrl.text = p.name;
                            amountCtrl.text = p.salePriceCop.toString();
                          }
                        });
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: conceptCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Qué se llevó / detalle',
                      hintText: 'Ej: Mercado o arroz + aceite',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  CopAmountField(
                    controller: amountCtrl,
                    label: 'Valor fiado',
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Fecha límite de pago'),
                    subtitle: Text(
                      dueDate != null ? formatDateOnly(dueDate!) : 'Sin fecha límite',
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final DateTime now = DateTime.now();
                        final DateTime? picked = await showDatePicker(
                          context: ctx,
                          initialDate: dueDate ?? now,
                          firstDate: now.subtract(const Duration(days: 365)),
                          lastDate: now.add(const Duration(days: 365 * 2)),
                        );
                        if (picked != null) {
                          setDialogState(() => dueDate = picked);
                        }
                      },
                      child: const Text('Cambiar'),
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
                  if (nameCtrl.text.trim().isEmpty) {
                    showAppMessage(ctx, 'Escribe el nombre del cliente.', isError: true);
                    return;
                  }
                  final int? amount = parseCopOrNotify(
                    ctx,
                    amountCtrl.text,
                    fieldName: 'Valor fiado',
                  );
                  if (amount == null || amount <= 0) {
                    if (amount == 0) {
                      showAppMessage(ctx, 'El monto fiado debe ser mayor a \$ 0.', isError: true);
                    }
                    return;
                  }
                  await widget.service.addDebtor(
                    customerName: nameCtrl.text,
                    phone: phoneCtrl.text,
                    concept: conceptCtrl.text,
                    amountCop: amount,
                    dueDate: dueDate,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Guardar fiado'),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true && mounted) {
      showAppMessage(context, 'Deudor anotado correctamente.');
      widget.onDataChanged();
    }
  }

  Future<void> _showPartialPaymentDialog(Debtor debtor) async {
    final TextEditingController amountCtrl = TextEditingController();
    final TextEditingController noteCtrl = TextEditingController();

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Abono de ${debtor.customerName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Saldo pendiente: ${MoneyCop.format(debtor.remainingCop)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            CopAmountField(
              controller: amountCtrl,
              label: 'Valor del abono',
              autofocus: true,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Nota (opcional)',
                hintText: 'Ej: Pagó por Nequi o efectivo',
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
            onPressed: () async {
              final int? amount = parseCopOrNotify(
                ctx,
                amountCtrl.text,
                fieldName: 'Valor del abono',
              );
              if (amount == null || amount <= 0) return;
              if (amount > debtor.remainingCop) {
                showAppMessage(
                  ctx,
                  'El abono supera el saldo (${MoneyCop.format(debtor.remainingCop)}).',
                  isError: true,
                );
                return;
              }
              await widget.service.recordDebtPayment(
                debtorId: debtor.id!,
                amountCop: amount,
                note: noteCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Registrar abono'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      showAppMessage(context, 'Abono guardado e ingresado a caja.');
      widget.onDataChanged();
    }
  }

  Future<void> _markAsPaid(Debtor debtor) async {
    await widget.service.markDebtorAsPaid(debtorId: debtor.id!);
    if (!mounted) return;
    showAppMessage(
      context,
      '${debtor.customerName} tachado como pagado (${MoneyCop.format(debtor.remainingCop)} sumados a caja).',
    );
    widget.onDataChanged();
  }

  Future<void> _undoPaid(Debtor debtor) async {
    await widget.service.undoLastPayment(debtor.id!);
    if (!mounted) return;
    showAppMessage(context, 'Se reabrió la cuenta de ${debtor.customerName}.');
    widget.onDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final String query = _searchCtrl.text.trim().toLowerCase();

    final int totalPendingCop = _debtors.fold<int>(
      0,
      (int sum, Debtor d) => sum + d.remainingCop,
    );
    final int overdueCount = _debtors
        .where((Debtor d) => d.status(now) == DebtorStatus.moroso)
        .length;

    final List<Debtor> filtered = _debtors.where((Debtor d) {
      if (query.isNotEmpty &&
          !d.customerName.toLowerCase().contains(query) &&
          !d.concept.toLowerCase().contains(query)) {
        return false;
      }
      final DebtorStatus st = d.status(now);
      switch (_filter) {
        case _DebtorFilter.todos:
          return true;
        case _DebtorFilter.morosos:
          return st == DebtorStatus.moroso;
        case _DebtorFilter.pendientes:
          return !d.isPaid;
        case _DebtorFilter.pagados:
          return d.isPaid;
      }
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Deudores y Morosos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showNewDebtorDialog,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Anotar fiado'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
              children: <Widget>[
                Card(
                  color: overdueCount > 0
                      ? Colors.red.shade50
                      : Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text('Total por cobrar'),
                              Text(
                                MoneyCop.format(totalPendingCop),
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        Chip(
                          avatar: Icon(
                            overdueCount > 0 ? Icons.warning_amber : Icons.check_circle,
                            color: overdueCount > 0 ? Colors.red.shade800 : Colors.teal.shade800,
                          ),
                          label: Text(
                            '$overdueCount ${overdueCount == 1 ? 'moroso' : 'morosos'}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Buscar cliente o producto fiado...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _DebtorFilter.values.map((_DebtorFilter f) {
                      final String label = switch (f) {
                        _DebtorFilter.todos => 'Todos',
                        _DebtorFilter.morosos => 'Morosos',
                        _DebtorFilter.pendientes => 'Por cobrar',
                        _DebtorFilter.pagados => 'Pagados (Tachados)',
                      };
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _filter == f,
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                if (filtered.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No hay clientes en esta vista. Usa "Anotar fiado" para agregar uno.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ...filtered.map((Debtor d) => _buildDebtorCard(d, now)),
              ],
            ),
    );
  }

  Widget _buildDebtorCard(Debtor d, DateTime now) {
    final DebtorStatus st = d.status(now);
    final int overdueDays = d.daysOverdue(now);

    final Color badgeColor = switch (st) {
      DebtorStatus.moroso => Colors.red.shade700,
      DebtorStatus.porVencer => Colors.orange.shade800,
      DebtorStatus.alDia => Colors.teal.shade700,
      DebtorStatus.pagado => Colors.grey.shade600,
    };

    final String statusText = st == DebtorStatus.moroso
        ? 'Moroso • $overdueDays ${overdueDays == 1 ? 'día' : 'días'} de atraso'
        : st.label;

    final TextDecoration? strike = d.isPaid ? TextDecoration.lineThrough : null;

    return Card(
      color: d.isPaid ? Colors.grey.shade100 : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    d.customerName,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      decoration: strike,
                      color: d.isPaid ? Colors.grey.shade700 : null,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: badgeColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              d.concept,
              style: TextStyle(decoration: strike),
            ),
            if (d.phone.isNotEmpty)
              Text(
                'Tel: ${d.phone}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  d.isPaid
                      ? 'Pagado (${MoneyCop.format(d.originalAmountCop)})'
                      : 'Saldo: ${MoneyCop.format(d.remainingCop)}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    decoration: strike,
                    color: d.isPaid ? Colors.grey.shade700 : badgeColor,
                  ),
                ),
                if (d.dueDate != null && !d.isPaid)
                  Text(
                    'Vence: ${formatDateOnly(d.dueDate!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
            if (d.paidAmountCop > 0 && !d.isPaid)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Abonado: ${MoneyCop.format(d.paidAmountCop)} de ${MoneyCop.format(d.originalAmountCop)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 10),
            if (d.isPaid)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _undoPaid(d),
                  icon: const Icon(Icons.undo),
                  label: const Text('Deshacer tachado'),
                ),
              )
            else
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                      onPressed: () => _showPartialPaymentDialog(d),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Abonar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                      onPressed: () => _markAsPaid(d),
                      icon: const Icon(Icons.check),
                      label: const Text('Tachar pagado'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
