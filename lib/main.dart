import 'package:flutter/material.dart';

import 'data/sqlite_ledger_store.dart';
import 'services/ledger_service.dart';
import 'ui/screens/cash_flow_screen.dart';
import 'ui/screens/debtors_screen.dart';
import 'ui/screens/products_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final LedgerService service = LedgerService(SqliteLedgerStore());
  runApp(CajaNegocioApp(service: service));
}

/// Aplicación principal offline-first optimizada para uso diario en mostrador.
class CajaNegocioApp extends StatelessWidget {
  const CajaNegocioApp({super.key, required this.service});

  final LedgerService service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Caja Negocio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF006D5B),
          brightness: Brightness.light,
        ),
      ),
      home: _HomeShell(service: service),
    );
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.service});

  final LedgerService service;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _selectedTab = 0;
  int _refreshTick = 0;

  void _notifyDataChanged() {
    setState(() {
      _refreshTick++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = <Widget>[
      CashFlowScreen(
        service: widget.service,
        refreshTick: _refreshTick,
        onDataChanged: _notifyDataChanged,
      ),
      DebtorsScreen(
        service: widget.service,
        refreshTick: _refreshTick,
        onDataChanged: _notifyDataChanged,
      ),
      ProductsScreen(
        service: widget.service,
        refreshTick: _refreshTick,
        onDataChanged: _notifyDataChanged,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedTab,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (int index) {
          setState(() => _selectedTab = index);
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'Caja',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Deudores',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Productos',
          ),
        ],
      ),
    );
  }
}
