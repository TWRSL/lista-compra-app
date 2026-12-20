# Especificación funcional — Lista de la Compra Familiar

*Actualizado: 18/12/2026. Describe la app tal como funciona hoy (Bloque 3B: «Otra tienda», Deshacer y arreglos; Bloque 5A: secciones en el + y en la lista) y los datos tras los cambios de categorías del 16/12/2026.*

## Pantallas

1. **Login:** email y contraseña. No hay registro: las cuentas las crea el administrador en Supabase.
2. **Lista activa:** pestañas **Todos · Mercadona · Ahorramás · ALDI · Otras**, cada una con su contador. «Otras» agrupa las tiendas secundarias. Los productos sin tienda solo aparecen en «Todos». Dentro, los productos pendientes **agrupados por sección** (Huerta · Proteínas · Lácteos · Despensa · Bebidas · Droguería), en el orden del recorrido del súper; el estado de cada uno se ve en su etiqueta (⚠️ Falta / 🟡 Asig.). La app abre en «Todos».
3. **Catálogo (botón +):** hoja inferior con buscador y 6 botones de **sección**: 🥬 Huerta · 🥩 Proteínas · 🥛 Lácteos · 🥫 Despensa · 🥤 Bebidas · 🧴 Droguería. Muestra todos los productos que no están en la lista (sin límite).
   - **Sin botón pulsado:** todo el catálogo, agrupado por sección (un subtítulo por sección).
   - **Con un botón pulsado:** solo esa sección, con un subtítulo por categoría (p. ej. Panadería · Básicos · Snacks y dulces) que se queda fijo arriba al desplazarse, y atajos encima de la lista para saltar a cada categoría. Volver a pulsar el botón lo quita. Al pulsar un botón se borra la búsqueda.
   - **Al escribir:** busca en todo el catálogo (nombre, categoría o sección) y desmarca el botón pulsado. Da igual escribir con o sin tildes y mayúsculas. Si se escribe con algún error, los productos parecidos salen al final, en un bloque «🔎 Parecidos»: con 4 a 6 letras se admite una letra que falta, sobra o está cambiada («ygur», «yohu» → Yogur…); con 7 o más, dos; con 3 o menos, ninguna.
   - Al tocar un producto se añade a la lista y la hoja sigue abierta para añadir más. Si venía de una búsqueda, el buscador se vacía solo (y el teclado sigue abierto si se estaba escribiendo). La ✕ grande del buscador lo borra de una vez.
   - La hoja ya no tiene filtro por tienda: la tienda se elige después, en la tarjeta o con 🏪.
   - **Crear producto nuevo:** con 3 letras o más escritas, al final de los resultados aparece «➕ Crear producto nuevo…». Abre una hoja con el nombre (lo escrito, seleccionado para sustituirlo), la **categoría** (obligatoria, agrupada por sección) y la tienda (opcional). Antes de crear, si ya existe algo parecido (sin contar espacios, guiones ni tildes y con hasta 2 letras de diferencia) pregunta «¿No será…?» y permite usar el existente. El nombre se guarda con mayúscula solo al principio (si se escribió todo en minúsculas o mayúsculas). El producto se crea ya en la lista («Falta»).
4. **Selector de tienda:** hoja inferior con las 3 tiendas principales en grande y, debajo, «Otra tienda» con las secundarias. Se abre al tocar la tienda de una tarjeta y con el botón 🏪.
5. **Asignar todos (botón 🏪):** abre el selector y asigna la tienda elegida a todos los productos en «Falta» (incluidos los de otras tiendas).

## Ciclo de vida de un producto

Todos los productos viven en una sola tabla (`productos`). La lista activa y el catálogo son vistas de esa tabla según el `estado`.

| Estado | Dónde se ve | Cómo se llega |
|---|---|---|
| **Hay** | Catálogo | Estado normal. Al marcar ✓ (comprado), el producto vuelve aquí y se guarda la fecha en `comprado_en`; con «Quitar» vuelve sin guardar fecha |
| **Falta** | Lista activa | Al tocarlo en el catálogo |
| **Asignado** | Lista activa | Al tocar la tarjeta (alterna Falta ↔ Asignado) o con 🏪 |

- **Tienda:** cada tarjeta muestra un botón con la tienda («Mercadona ▾») o, si no tiene, «Elegir tienda ▾» destacado en ámbar. Al tocarlo se abre el selector; se guarda el nombre real de la tienda (p. ej. «DIA»). La pantalla cambia al momento y, si falla la conexión, vuelve a como estaba.
- **Quitar:** enlace «Quitar» en la línea de la tienda de cada tarjeta. Saca el producto de la lista **sin** contarlo como comprado (vuelve a «Hay» y no toca `comprado_en`). Durante 5 s el aviso ofrece **Deshacer**.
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
| `categoria` | 14 categorías, agrupadas en la app en 6 secciones (`SECCIONES`, en `index.html`): **Huerta** (Fruta, Verdura) · **Proteínas** (Carnicería, Pollería, Pescado, Embutidos, Huevos) · **Lácteos** (Lácteos) · **Despensa** (Panadería, Básicos, Snacks y dulces) · **Bebidas** (Bebidas) · **Droguería** (Limpieza, Higiene). Un producto con otra categoría o sin ella aparece en Despensa. Los congelados van en la categoría que tendrían sin congelar |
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

- No se pueden editar ni borrar productos, ni editar cantidad o notas desde la app.
- No hay historial de compras (solo la última fecha).
- No se distingue entre productos específicos de una tienda e intercambiables: «Asignar todos» puede mandar a otra tienda un producto que solo se compra en una.
- Tocar el nombre de una tarjeta cambia Falta ↔ Asignado; es fácil hacerlo sin querer.
