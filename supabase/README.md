# SQL aplicado en Supabase

Registro de los cambios hechos a mano en la base de datos (SQL Editor de Supabase), en orden de fecha.
Cada archivo es lo que se ejecutó, para poder saber en cualquier momento cómo se llegó al estado actual.

| Fecha | Archivo | Qué hizo |
|---|---|---|
| 18/11/2026 | `2026-11-18_seguridad_rls.sql` | Quitó la lectura pública (anónima) de `productos`. Solo usuarios con sesión |
| 29/11/2026 | `2026-11-29_limpieza_catalogo.sql` | Copia de seguridad, limpieza del catálogo (887 → 228 productos), estado por defecto «Hay» e índice que impide nombres duplicados |

**Regla:** nada de claves en estos archivos. La lista de productos concreta de la limpieza no se publica aquí.
