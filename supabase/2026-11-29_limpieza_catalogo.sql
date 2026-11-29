-- 29/11/2026 · Limpieza del catálogo
-- REGISTRO HISTÓRICO: ya está aplicado. NO volver a ejecutar.
-- Situación previa: 887 filas para unos 230 productos reales. Las subidas de tickets de octubre
-- habían creado duplicados (una de ellas, repetida tres veces) y tiendas con distintas grafías.
-- Resultado: 228 productos, 0 duplicados, tiendas válidas, todos en estado «Hay».
-- La lista concreta de productos (ids y nombres) se aplicó con una tabla temporal y no se publica aquí.

-- PASO 1 · Copia de seguridad completa (887 filas), invisible para la app
create table public.productos_backup_20261129 as select * from public.productos;
alter table public.productos_backup_20261129 enable row level security;

-- PASO 2 · En una sola transacción, con comprobaciones antes y después:
--   · update de las 223 filas que se conservan (nombre, categoría, tienda y nota definitivos;
--     estado «Comprado» → «Hay»)
--   · delete de las 664 filas sobrantes (duplicados y líneas genéricas)
--   · insert de 5 productos nuevos
--   · cambios de estructura:
alter table public.productos alter column estado set default 'Hay';  -- antes: 'disponible', que la app no reconocía
create unique index productos_nombre_unico on public.productos (lower(btrim(nombre)));  -- impide duplicados

-- MARCHA ATRÁS (solo si hiciera falta, mientras exista la copia):
--   drop index if exists public.productos_nombre_unico;
--   delete from public.productos;
--   insert into public.productos select * from public.productos_backup_20261129;
--   alter table public.productos alter column estado set default 'disponible';
