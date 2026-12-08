-- ============================================================================
-- 2026-12-08 · RENOMBRADOS DEL CATÁLOGO (Bloque 3C, paso 4.7)
-- Decididos con Jorge al repasar los sinónimos:
--   Semillas de chía         -> Chía
--   Cocktail (frutos secos)  -> Cocktail (snacks)
--   Limpiador de baño        -> Gel limpiador de baños
--   Plátano                  -> Plátanos
--   Judía verde              -> Judías verdes
--   Todos los «(snack)» pasan a «(snacks)»: Lentils, Patatas fritas, Balls, Chaskis, Cheetos
-- Solo cambia el nombre: se conservan id, estado, tienda, categoría e historial.
-- No se crea ni se borra ningún producto (el total no cambia).
--
-- CÓMO SE USA: Supabase -> SQL Editor -> New query -> pegar TODO -> Run.
-- Si alguna comprobación falla, sale un error y NO se cambia nada.
-- Si dice que la copia «already exists», es que ya se ejecutó: NO repetir, avisar a Claude.
-- ============================================================================

-- PASO 1 · Copia de seguridad completa dentro de Supabase (invisible para la app)
create table public.productos_backup_20261208 as select * from public.productos;
alter table public.productos_backup_20261208 enable row level security;

-- PASO 2 · Renombrados, todos o ninguno
begin;

create temp table renombres (antes text primary key, despues text not null) on commit drop;
insert into renombres (antes, despues) values
  ('Semillas de chía',        'Chía'),
  ('Cocktail (frutos secos)', 'Cocktail (snacks)'),
  ('Limpiador de baño',       'Gel limpiador de baños'),
  ('Plátano',                 'Plátanos'),
  ('Judía verde',             'Judías verdes'),
  ('Lentils (snack)',         'Lentils (snacks)'),
  ('Patatas fritas (snack)',  'Patatas fritas (snacks)'),
  ('Balls (snack)',           'Balls (snacks)'),
  ('Chaskis (snack)',         'Chaskis (snacks)'),
  ('Cheetos (snack)',         'Cheetos (snacks)');

do $$
declare
  total_antes int;
begin
  select count(*) into total_antes from public.productos;

  -- Cada nombre antiguo existe exactamente una vez
  if exists (select 1 from renombres r
             where (select count(*) from public.productos p where p.nombre = r.antes) <> 1) then
    raise exception 'Algún producto a renombrar no está tal como se esperaba. No se ha cambiado nada.';
  end if;
  -- Ningún nombre nuevo existe ya
  if exists (select 1 from renombres r join public.productos p
             on lower(btrim(p.nombre)) = lower(btrim(r.despues))) then
    raise exception 'Algún nombre nuevo ya existe. No se ha cambiado nada.';
  end if;
  if (select count(*) from public.productos_backup_20261208) <> total_antes then
    raise exception 'La copia de seguridad no está completa. No se ha cambiado nada.';
  end if;

  update public.productos p set nombre = r.despues
  from renombres r where p.nombre = r.antes;

  -- Comprobaciones finales
  if (select count(*) from public.productos) <> total_antes then
    raise exception 'El total ha cambiado. Se cancela todo.';
  end if;
  if (select count(*) from public.productos p join renombres r on p.nombre = r.despues) <> 10 then
    raise exception 'No están los 10 nombres nuevos. Se cancela todo.';
  end if;
  if exists (select 1 from public.productos where nombre like '%(snack)') then
    raise exception 'Queda algún «(snack)» en singular. Se cancela todo.';
  end if;
end $$;

commit;

-- PASO 3 · Comprobación (solo lectura)
select 1 as n, 'Total productos (igual que la copia)' as comprobacion,
       (select count(*) from public.productos)::text || ' / ' ||
       (select count(*) from public.productos_backup_20261208)::text as resultado
union all select 2, 'Nombres nuevos (debe ser 10)', count(*)::text from public.productos
  where nombre in ('Chía','Cocktail (snacks)','Gel limpiador de baños','Plátanos','Judías verdes',
                   'Lentils (snacks)','Patatas fritas (snacks)','Balls (snacks)','Chaskis (snacks)','Cheetos (snacks)')
union all select 3, 'Nombres antiguos que siguen (debe ser 0)', count(*)::text from public.productos
  where nombre in ('Semillas de chía','Cocktail (frutos secos)','Limpiador de baño','Plátano','Judía verde')
     or nombre like '%(snack)'
union all select 4, 'Nombres repetidos (debe ser 0)', count(*)::text from
  (select lower(btrim(nombre)) from public.productos group by 1 having count(*) > 1) d
order by 1;

-- ============================================================================
-- MARCHA ATRÁS (solo si algo va mal, justo después y tras hablarlo con Claude):
-- begin;
-- delete from public.productos;
-- insert into public.productos select * from public.productos_backup_20261208;
-- commit;
-- ============================================================================
