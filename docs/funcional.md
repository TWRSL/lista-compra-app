# Especificación funcional — Lista de la Compra Familiar

*Actualizado: 30/11/2026. Describe la app tal como funciona hoy (código del 27/09/2026) y los datos tras la limpieza del 29/11/2026.*

## Pantallas

1. **Login:** email y contraseña. No hay registro: las cuentas las crea el administrador en Supabase.
2. **Lista activa:** pestañas **Todos · Mercadona · Ahorramás · ALDI**, cada una con su contador. Dentro, los productos pendientes agrupados por estado.
3. **Catálogo (botón +):** hoja inferior con buscador y filtro por tienda. Muestra los productos que no están en la lista.
4. **Asignar todos (botón 🏪):** elige una tienda y asigna a ella todos los productos en «Falta».

## Ciclo de vida de un producto

Todos los productos viven en una sola tabla (`productos`). La lista activa y el catálogo son vistas de esa tabla según el `estado`.

| Estado | Dónde se ve | Cómo se llega |
|---|---|---|
| **Hay** | Catálogo | Estado normal. Al marcar ✓ (comprado), el producto vuelve aquí y se guarda la fecha en `comprado_en` |
| **Falta** | Lista activa | Al tocarlo en el catálogo |
| **Asignado** | Lista activa | Al tocar la tarjeta (alterna Falta ↔ Asignado) o con 🏪 |

Tocar el nombre de la tienda en una tarjeta la cambia en ciclo: Mercadona → Ahorramás → ALDI.

## Datos (tabla `productos` en Supabase)

| Columna | Uso |
|---|---|
| `nombre` | Nombre del producto. **Único** (sin distinguir mayúsculas): la base de datos rechaza duplicados |
| `categoria` | Fruta, Verdura, Carnicería, Embutidos, Pollería, Pescado, Lácteos y huevos, Panadería, Despensa, Bebidas, Snacks y dulces, Limpieza, Higiene, Congelados, Otros |
| `supermercado` | Tienda habitual o la elegida esta semana. Vacío = sin asignar |
| `estado` | Hay / Falta / Asignado (por defecto: Hay) |
| `cantidad`, `notas` | Texto libre (p. ej. marca o formato) |
| `comprado_en` | Fecha de la última compra |

Reglas del catálogo (29/11/2026): un producto = una fila aunque se compre en varias tiendas; la marca va en `notas`, no como producto aparte.

## Usuarios y sincronización

- Supabase Auth con email y contraseña; registro público desactivado.
- Seguridad RLS: solo usuarios con sesión iniciada pueden leer y modificar `productos`.
- Supabase Realtime: los cambios aparecen en los demás dispositivos en segundos, sin recargar.

## Limitaciones conocidas (próximas mejoras)

- Las tiendas secundarias (DIA, Alcampo, Supercor, Hipercor, Carrefour) aún no se pueden elegir: llegará «Otra tienda».
- El buscador del catálogo carga como máximo 300 productos.
- No se pueden crear productos nuevos ni editar cantidad o notas desde la app.
- No hay «Deshacer» al marcar comprado ni historial de compras (solo la última fecha).
