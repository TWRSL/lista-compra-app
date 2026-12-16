-- ============================================================================
-- 2026-12-16 · CATEGORÍAS PARA LOS BOTONES (Bloque 5A, P-33)
-- Decidido con Jorge: 6 botones en la app (Huerta · Lácteos · Proteínas ·
-- Despensa · Bebidas · Droguería). La agrupación vive en la app; aquí solo se
-- recolocan 11 productos y se renombran 2 categorías:
--   Edamame, Guisantes                    Congelados       -> Verdura
--   Pizza                                 Congelados       -> Básicos
--   Hielo                                 Congelados       -> Bebidas
--   Helado (chocolate), Helado (vainilla) Snacks y dulces  -> Lácteos
--   Huevos                                Lácteos y huevos -> Huevos (nueva)
--   Creatina, Colágeno en polvo           Otros            -> Básicos
--   Sal de frutas, Venda elástica         Otros            -> Higiene
--   Categoría «Lácteos y huevos» -> Lácteos · Categoría «Despensa» -> Básicos
-- Resultado: Congelados y Otros quedan vacías y desaparecen.
-- Solo cambia la columna categoria: se conservan id, nombre, estado, tienda,
-- cantidad, notas e historial. No se crea ni se borra ningún producto.
--
-- CÓMO SE USA: Supabase -> SQL Editor -> New query -> pegar TODO -> Run.
-- Si alguna comprobación falla, sale un error y NO se cambia nada.
-- Si dice que la copia «already exists», es que ya se ejecutó: NO repetir, avisar a Claude.
-- ============================================================================

-- PASO 1 · Copia de seguridad completa dentro de Supabase (invisible para la app)
create table public.productos_backup_20261216 as select * from public.productos;
alter table public.productos_backup_20261216 enable row level security;

-- PASO 2 · Cambios, todos o ninguno
begin;

create temp table movidos (nombre text primary key, antes text not null, despues text not null) on commit drop;
insert into movidos (nombre, antes, despues) values
  ('Edamame',            'Congelados',       'Verdura'),
  ('Guisantes',          'Congelados',       'Verdura'),
  ('Pizza',              'Congelados',       'Básicos'),
  ('Hielo',              'Congelados',       'Bebidas'),
  ('Helado (chocolate)', 'Snacks y dulces',  'Lácteos'),
  ('Helado (vainilla)',  'Snacks y dulces',  'Lácteos'),
  ('Huevos',             'Lácteos y huevos', 'Huevos'),
  ('Creatina',           'Otros',            'Básicos'),
  ('Colágeno en polvo',  'Otros',            'Básicos'),
  ('Sal de frutas',      'Otros',            'Higiene'),
  ('Venda elástica',     'Otros',            'Higiene');

do $$
declare
  total_antes int;
begin
  select count(*) into total_antes from public.productos;

  -- Cada producto existe una vez y está en la categoría esperada
  if exists (select 1 from movidos m
             where (select count(*) from public.productos p
                    where p.nombre = m.nombre and p.categoria = m.antes) <> 1) then
    raise exception 'Algún producto no está tal como se esperaba. No se ha cambiado nada.';
  end if;
  -- Las categorías de destino nuevas no existen todavía
  if exists (select 1 from public.productos where categoria in ('Lácteos', 'Básicos', 'Huevos')) then
    raise exception 'Ya existe alguna de las categorías nuevas. No se ha cambiado nada.';
  end if;
  if (select count(*) from public.productos_backup_20261216) <> total_antes then
    raise exception 'La copia de seguridad no está completa. No se ha cambiado nada.';
  end if;

  -- 1) Recolocar los 11 productos
  update public.productos p set categoria = m.despues
  from movidos m where p.nombre = m.nombre and p.categoria = m.antes;

  -- 2) Renombrar las dos categorías
  update public.productos set categoria = 'Lácteos' where categoria = 'Lácteos y huevos';
  update public.productos set categoria = 'Básicos' where categoria = 'Despensa';

  -- Comprobaciones finales
  if (select count(*) from public.productos) <> total_antes then
    raise exception 'El total ha cambiado. Se cancela todo.';
  end if;
  if exists (select 1 from public.productos
             where categoria in ('Congelados', 'Otros', 'Lácteos y huevos', 'Despensa')) then
    raise exception 'Queda alguna categoría antigua. Se cancela todo.';
  end if;
  if (select count(*) from public.productos p join movidos m
      on p.nombre = m.nombre and p.categoria = m.despues) <> 11 then
    raise exception 'No están los 11 productos en su sitio nuevo. Se cancela todo.';
  end if;
end $$;

commit;

-- PASO 3 · Comprobación (solo lectura): una fila por categoría y el total
select categoria, productos from (
  select 0 as orden, coalesce(categoria, '(sin categoría)') as categoria, count(*)::text as productos
  from public.productos group by categoria
  union all
  select 1, 'TOTAL (debe ser igual que la copia: ' ||
            (select count(*) from public.productos_backup_20261216) || ')', count(*)::text
  from public.productos
) c order by orden, categoria;

-- ============================================================================
-- MARCHA ATRÁS (solo si algo va mal, justo después y tras hablarlo con Claude):
-- begin;
-- update public.productos p set categoria = b.categoria
--   from public.productos_backup_20261216 b where p.id = b.id;
-- commit;
-- ============================================================================
