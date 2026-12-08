# Caja Negocio — Control de Caja, Productos y Deudores (COP)

Aplicación multiplataforma (**Flutter / Dart**) diseñada como proyecto **offline-first** para comercios en Colombia (moneda **COP**) y optimizada para uso diario en teléfonos como el **Samsung Galaxy A15**.

## Funcionalidades implementadas
- **Flujo de Caja diario:** apertura de caja, registro rápido de ingresos (ventas por producto o monto libre) y egresos/gastos, arqueo del día e historial de movimientos.
- **Deudores y Morosos:** registro de fiados (opcionalmente vinculados a productos del catálogo), fecha límite de pago, alerta visual de **Moroso / Por vencer / Al día**, abonos parciales que suman automáticamente a caja y botón para **tachar a quien ya pagó** (con opción de deshacer).
- **Catálogo de Productos:** módulo para que registres y actualices los productos (nombre, categoría, precio de venta y costo en COP) y tu madre pueda vender o fiar tocando el producto.

## Estructura del proyecto
- `lib/core/money_cop.dart` — Formateo y parseo seguro de pesos colombianos (`COP`).
- `lib/models/` — Modelos `Product`, `CashMovement`, `Debtor` y `DebtPayment`.
- `lib/data/` — Interfaz `LedgerStore` e implementación SQLite offline (`SqliteLedgerStore`).
- `lib/services/ledger_service.dart` — Reglas de negocio de caja, productos y deudores.
- `lib/ui/screens/` — Pantallas Material 3 (`CashFlowScreen`, `DebtorsScreen`, `ProductsScreen`).
- `test/` — Pruebas unitarias de lógica financiera y utilidades COP.
- `QUALITY_STANDARDS.md` — Estándares de calidad contable, UX y arquitectura.

## Cómo compilar y probar (en tu equipo con Flutter SDK)
1. Instala [Flutter SDK](https://docs.flutter.dev/get-started/install) y Android Studio / SDK de Android.
2. Verifica la instalación:
   ```bash
   flutter doctor
   ```
3. Descarga dependencias y ejecuta las pruebas unitarias:
   ```bash
   flutter pub get
   flutter test
   ```
4. Conecta el **Samsung A15** por USB (con depuración USB activa) o genera el APK instalable:
   ```bash
   flutter run
   # o para generar APK de instalación directa:
   flutter build apk --release
   ```
