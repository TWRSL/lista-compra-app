# 🛒 Lista de la Compra Familiar

App web para gestionar la lista de la compra de la familia, compartida en tiempo real y pensada para usarse desde el móvil.
Sustituye a las listas que se pasaban por WhatsApp: todos ven y editan la misma lista, y cada producto se marca con un toque.

**App publicada:** https://twrsl.github.io/lista-compra-app/ (acceso solo con cuenta creada por el administrador)

## Cómo se usa

1. **Añadir a la lista:** botón **+** → buscar en el catálogo → tocar el producto.
2. **Elegir tienda:** tocar el nombre de la tienda en la tarjeta, o usar 🏪 para asignar todos los pendientes a una tienda.
3. **Comprar:** botón **✓**. El producto sale de la lista y vuelve al catálogo, guardando la fecha de compra. Durante 5 s se puede **Deshacer**.

Los cambios de un miembro de la familia aparecen al instante en el móvil de los demás.

## Supermercados

- **Principales:** Mercadona, Ahorramás, ALDI
- **Secundarios** (agrupados bajo «Otra tienda» y en la pestaña «Otras»): DIA, Alcampo, Supercor, Hipercor, Carrefour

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
| `pipeline/` | Scripts de Windows (PowerShell) que leen los tickets de la compra y añaden al catálogo los productos nuevos, sin duplicados. Instrucciones en `pipeline/README.md`. Los datos privados (tickets, sinónimos, clave) **no** están en el repositorio |

## Seguridad

- La clave que aparece en `index.html` es la clave **publicable** de Supabase (`sb_publishable_…`): está pensada para ir en la web. Los datos están protegidos por RLS: solo usuarios con sesión iniciada pueden leer o modificar.
- El registro público está desactivado: las cuentas las crea el administrador.
- **Nunca** se sube a este repositorio la clave secreta (`sb_secret_…`, solo la usa el pipeline en local) ni ningún archivo `.env`. `.gitignore` bloquea además los datos privados del pipeline.

## Estado

En uso. Próximas mejoras: búsqueda más cómoda (tolerante a errores, por categorías), cantidades y notas, quitar de la lista sin comprar e historial de compras.
