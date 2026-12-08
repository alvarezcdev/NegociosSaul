# Estándares de Calidad — Caja Negocio (Colombia / COP)

Este documento define los estándares técnicos, contables y de experiencia de usuario que rigen la aplicación para garantizar confiabilidad en el uso diario de mostrador en un **Samsung Galaxy A15** (y futuros dispositivos Android/iOS).

---

## 1. Integridad Financiera y Contable
1. **Aritmética exacta en COP (sin punto flotante):**
   - Todos los montos se almacenan como enteros (`int`, pesos colombianos sin decimales) para evitar errores de redondeo.
   - Nunca usar `double` o `float` para saldos, abonos, costos ni arqueos.
2. **Inmutabilidad y trazabilidad ("tachar" sin destruir historial):**
   - Marcar a un deudor como pagado (`paidAt != null`) lo **tacha visualmente** y lo saca de la lista de deuda activa, pero conserva su registro y el historial de abonos.
   - Se permite **deshacer / reabrir** una deuda marcada por error.
3. **Consistencia atómica entre Deudores y Caja:**
   - Todo abono o pago total de una deuda se ejecuta dentro de una **transacción SQLite** (`db.transaction`): registra el abono, actualiza `paidAt` si el saldo llega a 0 e inserta automáticamente el ingreso correspondiente en `cash_movements`.
4. **Cálculo de mora determinista:**
   - `alDia`: pendiente y faltan más de 2 días para la fecha límite (o sin fecha límite).
   - `porVencer`: pendiente y vence hoy, mañana o pasado mañana (0 a 2 días).
   - `moroso`: pendiente y la fecha límite ya pasó (`daysOverdue > 0`).
   - `pagado`: saldo restante en 0 o marcado manualmente como pagado.

---

## 2. Confiabilidad Offline-First y Protección de Datos
1. **100% funcional sin conexión a internet:**
   - Toda operación de lectura y escritura usa SQLite local en el dispositivo.
2. **Respaldo y portabilidad:**
   - Separación clara de tablas (`products`, `cash_movements`, `debtors`, `debt_payments`) preparada para exportación a JSON/CSV.
3. **Sin bloqueos silenciosos:**
   - Validación explícita de montos positivos, nombres no vacíos y abonos que no superen el saldo pendiente (o liquidación automática si cubre el total).

---

## 3. Usabilidad (UX) en Samsung Galaxy A15 (Pantalla 6.5")
1. **Regla de los 2–3 toques:**
   - Registrar una venta desde el catálogo o monto libre, anotar un gasto o abonar a una deuda desde acciones primarias visibles.
2. **Ergonomía y lectura rápida:**
   - Botones de altura mínima `>= 48dp`, tipografía legible (`>= 15sp` en listas), alto contraste y formato colombiano (`$ 15.000`).
   - Teclado numérico automático en campos de dinero.
3. **Prioridad visual de morosos:**
   - Ordenamiento automático: **Morosos** primero (con días de atraso en rojo), luego **Por vencer**, **Al día** y al final **Pagados (tachados)**.

---

## 4. Arquitectura y Calidad de Código
1. **Separación de responsabilidades:**
   - `lib/core/`: utilidades puras (formato y parseo de COP).
   - `lib/models/`: entidades inmutables con reglas de estado puras.
   - `lib/data/`: persistencia SQLite e interfaz abstracta `LedgerStore`.
   - `lib/services/`: casos de uso y validaciones contables (`LedgerService`).
   - `lib/ui/`: pantallas Material 3 en español desacopladas de SQLite.
2. **Cobertura de pruebas obligatoria:**
   - Pruebas unitarias sobre formato/parseo COP, arqueo de caja, abonos parciales, detección de morosos y tachado/reapertura de deudores.
3. **Análisis estático:**
   - Reglas de `flutter_lints` activas en `analysis_options.yaml`.
