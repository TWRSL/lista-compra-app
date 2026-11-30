# Especificación funcional — Lista de la Compra Familiar

*Actualizado: 01/12/2026. Describe la app tal como funciona hoy (Bloque 3B: «Otra tienda», Deshacer y arreglos) y los datos tras la limpieza del 29/11/2026.*

## Pantallas

1. **Login:** email y contraseña. No hay registro: las cuentas las crea el administrador en Supabase.
2. **Lista activa:** pestañas **Todos · Mercadona · Ahorramás · ALDI · Otras**, cada una con su contador. «Otras» agrupa las tiendas secundarias. Los productos sin tienda solo aparecen en «Todos». Dentro, los productos pendientes agrupados por estado.
3. **Catálogo (botón +):** hoja inferior con buscador y chips **Todos · Mercadona · Ahorramás · ALDI · Otras**. Muestra todos los productos que no están en la lista (sin límite).
4. **Selector de tienda:** hoja inferior con las 3 tiendas principales en grande y, debajo, «Otra tienda» con las secundarias. Se abre al tocar la tienda de una tarjeta y con el botón 🏪.
5. **Asignar todos (botón 🏪):** abre el selector y asigna la tienda elegida a todos los productos en «Falta» (incluidos los de otras tiendas).

## Ciclo de vida de un producto

Todos los productos viven en una sola tabla (`productos`). La lista activa y el catálogo son vistas de esa tabla según el `estado`.

| Estado | Dónde se ve | Cómo se llega |
|---|---|---|
| **Hay** | Catálogo | Estado normal. Al marcar ✓ (comprado), el producto vuelve aquí y se guarda la fecha en `comprado_en` |
| **Falta** | Lista activa | Al tocarlo en el catálogo |
| **Asignado** | Lista activa | Al tocar la tarjeta (alterna Falta ↔ Asignado) o con 🏪 |

- **Tienda:** cada tarjeta muestra un botón con la tienda («Mercadona ▾») o «Elegir tienda ▾» si no tiene. Al tocarlo se abre el selector; se guarda el nombre real de la tienda (p. ej. «DIA»). La pantalla cambia al momento y, si falla la conexión, vuelve a como estaba.
- **Comprado (✓):** se guarda al momento. Durante 5 s el aviso ofrece **Deshacer**, que devuelve el producto a la lista con su estado y su fecha de compra anteriores.
- **Volver a la app:** al volver desde segundo plano, la lista se refresca sola y se reconecta el tiempo real.

## Tiendas

Definidas en una sola lista (`SUPERS`, en `index.html`), escritas exactamente así:

| Tipo | Tiendas | Dónde aparecen |
|---|---|---|
| Principales | Mercadona, Ahorramás, ALDI | Pestaña y chip propios, botones grandes del selector |
| Secundarias | DIA, Alcampo, Supercor, Hipercor, Carrefour | Pestaña y chip «Otras», bloque «Otra tienda» del selector |

Para añadir o cambiar una tienda basta con editar `SUPERS`.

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

- No se pueden crear productos nuevos ni editar cantidad o notas desde la app.
- No hay historial de compras (solo la última fecha).
- No se distingue entre productos específicos de una tienda e intercambiables: «Asignar todos» puede mandar a otra tienda un producto que solo se compra en una.
- Tocar el nombre de una tarjeta cambia Falta ↔ Asignado; es fácil hacerlo sin querer.
