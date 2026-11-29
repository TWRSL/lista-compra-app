# 🛒 Lista de la Compra Familiar

App web para gestionar la lista de la compra de la familia, compartida en tiempo real y pensada para usarse desde el móvil.
Sustituye a las listas que se pasaban por WhatsApp: todos ven y editan la misma lista, y cada producto se marca con un toque.

**App publicada:** https://twrsl.github.io/lista-compra-app/ (acceso solo con cuenta creada por el administrador)

## Cómo se usa

1. **Añadir a la lista:** botón **+** → buscar en el catálogo → tocar el producto.
2. **Elegir tienda:** tocar el nombre de la tienda en la tarjeta, o usar 🏪 para asignar todos los pendientes a una tienda.
3. **Comprar:** botón **✓**. El producto sale de la lista y vuelve al catálogo, guardando la fecha de compra.

Los cambios de un miembro de la familia aparecen al instante en el móvil de los demás.

## Supermercados

- **Principales:** Mercadona, Ahorramás, ALDI
- **Secundarios** (próximamente, agrupados bajo «Otra tienda»): DIA, Alcampo, Supercor, Hipercor, Carrefour

## Tecnología

| Parte | Herramienta |
|---|---|
| App | HTML + CSS + JavaScript en un solo archivo (`index.html`) |
| Base de datos, usuarios y tiempo real | Supabase (plan gratuito) |
| Código | GitHub + GitHub Desktop |
| Publicación | GitHub Pages |

## Estructura del repositorio

| Ruta | Contenido |
|---|---|
| `index.html` | La app completa |
| `docs/funcional.md` | Cómo funciona la app: pantallas, estados, datos |
| `supabase/` | SQL aplicado en Supabase, con fecha (historial de cambios de la base de datos) |

## Seguridad

- La clave que aparece en `index.html` es la clave **pública** (`anon`) de Supabase: está pensada para ir en la web. Los datos están protegidos por RLS: solo usuarios con sesión iniciada pueden leer o modificar.
- El registro público está desactivado: las cuentas las crea el administrador.
- **Nunca** se sube a este repositorio la clave secreta (`service_role`) ni ningún archivo `.env`.

## Estado

En uso por la familia. Próximas mejoras: «Otra tienda», búsqueda sin límite en el catálogo, deshacer al marcar comprado e historial de compras.
