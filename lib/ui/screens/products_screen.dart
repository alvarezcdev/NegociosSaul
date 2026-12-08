import 'package:flutter/material.dart';

import '../../core/money_cop.dart';
import '../../models/product.dart';
import '../../services/ledger_service.dart';
import '../widgets/money_field.dart';

/// Catálogo de productos administrable (para registrar productos y vender en 2 toques).
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({
    super.key,
    required this.service,
    required this.refreshTick,
    required this.onDataChanged,
  });

  final LedgerService service;
  final int refreshTick;
  final VoidCallback onDataChanged;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Product> _products = <Product>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant ProductsScreen oldWidget) {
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
    final List<Product> items = await widget.service.listProducts(includeInactive: true);
    if (!mounted) return;
    setState(() {
      _products = items;
      _loading = false;
    });
  }

  Future<void> _showProductForm({Product? existing}) async {
    final TextEditingController nameCtrl =
        TextEditingController(text: existing?.name ?? '');
    final TextEditingController categoryCtrl =
        TextEditingController(text: existing?.category ?? 'General');
    final TextEditingController salePriceCtrl = TextEditingController(
      text: existing != null ? existing.salePriceCop.toString() : '',
    );
    final TextEditingController costCtrl = TextEditingController(
      text: existing != null && existing.costCop > 0 ? existing.costCop.toString() : '',
    );

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(existing == null ? 'Nuevo producto' : 'Editar producto'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre del producto',
                  hintText: 'Ej: Arroz Diana 500g',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: categoryCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Categoría',
                  hintText: 'Ej: Abarrotes, Bebidas, Aseo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              CopAmountField(
                controller: salePriceCtrl,
                label: 'Precio de venta',
              ),
              const SizedBox(height: 10),
              CopAmountField(
                controller: costCtrl,
                label: 'Costo (opcional)',
                helperText: 'Para calcular ganancia estimada',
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
                showAppMessage(ctx, 'Escribe el nombre del producto.', isError: true);
                return;
              }
              final int? salePrice = parseCopOrNotify(
                ctx,
                salePriceCtrl.text,
                fieldName: 'Precio de venta',
              );
              if (salePrice == null || salePrice <= 0) {
                if (salePrice == 0) {
                  showAppMessage(ctx, 'El precio debe ser mayor a \$ 0.', isError: true);
                }
                return;
              }
              int costCop = 0;
              if (costCtrl.text.trim().isNotEmpty) {
                final int? parsedCost = parseCopOrNotify(
                  ctx,
                  costCtrl.text,
                  fieldName: 'Costo',
                );
                if (parsedCost == null) return;
                costCop = parsedCost;
              }

              if (existing == null) {
                await widget.service.addProduct(
                  name: nameCtrl.text,
                  category: categoryCtrl.text,
                  salePriceCop: salePrice,
                  costCop: costCop,
                );
              } else {
                await widget.service.updateProduct(
                  existing.copyWith(
                    name: nameCtrl.text.trim(),
                    category: categoryCtrl.text.trim().isEmpty
                        ? 'General'
                        : categoryCtrl.text.trim(),
                    salePriceCop: salePrice,
                    costCop: costCop,
                  ),
                );
              }
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      showAppMessage(
        context,
        existing == null ? 'Producto agregado al catálogo.' : 'Producto actualizado.',
      );
      widget.onDataChanged();
    }
  }

  Future<void> _sellOneProduct(Product product) async {
    await widget.service.recordProductSale(product: product, quantity: 1);
    if (!mounted) return;
    showAppMessage(
      context,
      'Venta registrada: ${product.name} (+${MoneyCop.format(product.salePriceCop)}).',
    );
    widget.onDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final String query = _searchCtrl.text.trim().toLowerCase();
    final List<Product> filtered = _products.where((Product p) {
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          p.category.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Catálogo de Productos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProductForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo producto'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
              children: <Widget>[
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Buscar producto o categoría...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Aún no has registrado productos. Toca "Nuevo producto" para cargar tu catálogo en COP.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ...filtered.map((Product p) {
                    return Card(
                      color: p.active ? null : Colors.grey.shade200,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    p.name,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      decoration:
                                          p.active ? null : TextDecoration.lineThrough,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.category} • Venta: ${MoneyCop.format(p.salePriceCop)}',
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  if (p.costCop > 0)
                                    Text(
                                      'Costo: ${MoneyCop.format(p.costCop)} • Ganancia: ${MoneyCop.format(p.unitProfitCop)}',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                ],
                              ),
                            ),
                            if (p.active)
                              FilledButton.tonal(
                                onPressed: () => _sellOneProduct(p),
                                child: const Text('Vender'),
                              ),
                            PopupMenuButton<String>(
                              onSelected: (String action) async {
                                if (action == 'edit') {
                                  await _showProductForm(existing: p);
                                } else if (action == 'toggle') {
                                  await widget.service.toggleProductActive(p);
                                  widget.onDataChanged();
                                }
                              },
                              itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                                const PopupMenuItem<String>(
                                  value: 'edit',
                                  child: Text('Editar'),
                                ),
                                PopupMenuItem<String>(
                                  value: 'toggle',
                                  child: Text(p.active ? 'Ocultar' : 'Activar'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
