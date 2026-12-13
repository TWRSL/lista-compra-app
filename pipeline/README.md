# Pipeline de tickets

Scripts de Windows (PowerShell) que leen los tickets de la compra y mantienen al día el catálogo de productos de la app en Supabase, **sin crear duplicados**.

## Dónde está cada cosa

| Qué | Dónde | ¿En GitHub? |
|---|---|---|
| Scripts (`build_tickets.ps1`, `procesar_tickets.ps1`) | Esta carpeta (`pipeline/`) | Sí |
| Datos privados: tickets `.md`, `tickets.txt`, `sinonimos.csv`, `clave_supabase.txt`, `copias\`, `registros\` | Carpeta `ListaCompraDoc`, **fuera** del repositorio | **No, nunca** |

Los scripts encuentran `ListaCompraDoc` solos: la buscan subiendo desde esta carpeta (por ejemplo, en `Proyectos\ListaCompraDoc`). No hay rutas personales escritas en el código.

> `sinonimos.csv` no se sube porque el repositorio es público y revela hábitos de compra y datos de salud (productos sin gluten). Tiene copia automática en `copias\` cada vez que se ejecuta en modo real.

## Uso semanal

1. Guarda los tickets nuevos (`.md`) en `ListaCompraDoc`.
2. Clic derecho en **`build_tickets.ps1`** → *Ejecutar con PowerShell*. Junta los tickets nuevos en `tickets.txt` (salta los que ya estaban).
3. Clic derecho en **`procesar_tickets.ps1`** → *Ejecutar con PowerShell*:
   - **Enter = ENSAYO** (recomendado primero): hace todo pero no toca Supabase ni `sinonimos.csv`.
   - **R** y luego **SI** = REAL: crea productos y guarda sinónimos (antes hace copias en `copias\`).
4. Solo pregunta por lo nuevo:

| Tecla | Qué hace |
|---|---|
| Enter | Acepta la sugerencia (si «YA EXISTE», solo vincula; si «NUEVO», pide categoría y lo crea) |
| Escribir un nombre | Si existe, vincula; si no, lo crea (pide confirmación y categoría) |
| `n` | Ignorar siempre esta línea (no es un producto de la lista) |
| `s` | Saltar por ahora (vuelve la próxima vez) |
| `q` | Salir; lo contestado queda guardado |

**Recomendado:** ensayo → revisar → modo real. El modo real reutiliza las respuestas del último ensayo, así que no hay que contestar dos veces; y si se para a mitad, la siguiente vez sigue donde se quedó.

## Qué hace solo
- Salta totales, pagos e IVA, las líneas ya conocidas (`sinonimos.csv`) y los productos que ya están en el catálogo (aunque cambien mayúsculas o tildes).
- Reconoce solas las variantes de una línea conocida con otro peso o tamaño (p. ej. «PLATANO (0,762 kg)» y «PLATANO (1,104 kg)»), salvo que haya duda.
- Nunca crea un producto que ya existe y no modifica productos existentes.
- Tiendas: solo Mercadona, Ahorramás, ALDI, DIA, Alcampo, Supercor, Hipercor y Carrefour (si no la reconoce, el producto queda sin tienda y se elige en la app).

## Seguridad
- La clave secreta se lee de `ListaCompraDoc\clave_supabase.txt` y **nunca** se muestra ni se escribe en ningún registro.
- El script se niega a arrancar si `clave_supabase.txt` está dentro de un repositorio git.
- `.gitignore` bloquea por si acaso la clave, los tickets, los sinónimos, las copias y los registros.

## GitHub Desktop y web
Se pueden hacer commits desde GitHub Desktop (en el PC) o desde github.com (cualquier dispositivo). **Regla:** si has hecho un commit desde la web, al volver al PC pulsa primero *Fetch origin* y luego *Pull origin* en Desktop, antes de cambiar nada.

## Historial
- `procesar_tickets.ps1` sustituye a `update_catalog.ps1` + `upload_catalog.ps1` + la edición de `candidatos.csv` en OpenOffice (Bloque 3C, diciembre de 2026). Los scripts antiguos están retirados y no se suben.
