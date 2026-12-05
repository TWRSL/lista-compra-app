-- ============================================================================
-- 2026-12-04 · AJUSTES DE CATÁLOGO ANTES DE LA PRIMERA SUBIDA DEL PIPELINE (Bloque 3C)
-- Decididos con Jorge al revisar el ensayo de procesar_tickets.ps1:
--   1. «Chocolate para fundir»     -> se renombra «Chocolate gotas»
--   2. «Quitamanchas»              -> se renombra «Quitamanchas (ropa)»
--   3. «Quitagrasas»               -> se renombra «Quitagrasas (cocina)»
--   4. «Bicarbonato blanqueador»   -> se elimina (es la pasta de dientes: queda «Pasta de dientes adultos»).
--                                     Si estaba en Falta/Asignado, ese estado pasa a la pasta de dientes.
--   5. «Carcasa de pollo»          -> se elimina (queda «Carcasa y espinazo», que crea el pipeline)
-- Renombrar conserva el id, el estado y el historial (comprado_en) de cada producto.
--
-- CÓMO SE USA: Supabase -> SQL Editor -> New query -> pegar TODO -> Run.
-- Si alguna comprobación falla, sale un error y NO se cambia nada.
-- ============================================================================

-- PASO 1 · Copia de seguridad completa dentro de Supabase (invisible para la app)
create table public.productos_backup_20261204 as select * from public.productos;
alter table public.productos_backup_20261204 enable row level security;

-- PASO 2 · Cambios, todos o ninguno
begin;

do $$
declare
  total_antes int;
  estado_bicarb text;
begin
  select count(*) into total_antes from public.productos;

  -- Comprobaciones previas: cada producto existe exactamente una vez
  if (select count(*) from public.productos where nombre = 'Chocolate para fundir') <> 1
  or (select count(*) from public.productos where nombre = 'Quitamanchas') <> 1
  or (select count(*) from public.productos where nombre = 'Quitagrasas') <> 1
  or (select count(*) from public.productos where nombre = 'Bicarbonato blanqueador') <> 1
  or (select count(*) from public.productos where nombre = 'Carcasa de pollo') <> 1
  or (select count(*) from public.productos where nombre = 'Pasta de dientes adultos') <> 1 then
    raise exception 'Algún producto no está tal como se esperaba. No se ha cambiado nada.';
  end if;
  -- Los nombres nuevos no pueden existir ya
  if exists (select 1 from public.productos
             where lower(btrim(nombre)) in ('chocolate gotas','quitamanchas (ropa)','quitagrasas (cocina)')) then
    raise exception 'Algún nombre nuevo ya existe. No se ha cambiado nada.';
  end if;
  if (select count(*) from public.productos_backup_20261204) <> total_antes then
    raise exception 'La copia de seguridad no está completa. No se ha cambiado nada.';
  end if;

  -- 4 (antes de borrar): si el bicarbonato estaba pendiente, la pasta de dientes hereda ese estado
  select estado into estado_bicarb from public.productos where nombre = 'Bicarbonato blanqueador';
  if estado_bicarb in ('Falta','Asignado') then
    update public.productos set estado = estado_bicarb
    where nombre = 'Pasta de dientes adultos' and estado = 'Hay';
  end if;

  -- 1, 2, 3 · Renombrar
  update public.productos set nombre = 'Chocolate gotas'      where nombre = 'Chocolate para fundir';
  update public.productos set nombre = 'Quitamanchas (ropa)'  where nombre = 'Quitamanchas';
  update public.productos set nombre = 'Quitagrasas (cocina)' where nombre = 'Quitagrasas';

  -- 4, 5 · Eliminar
  delete from public.productos where nombre in ('Bicarbonato blanqueador', 'Carcasa de pollo');

  -- Comprobaciones finales
  if (select count(*) from public.productos) <> total_antes - 2 then
    raise exception 'El total no cuadra (debía bajar 2). Se cancela todo.';
  end if;
  if (select count(*) from public.productos
      where nombre in ('Chocolate gotas','Quitamanchas (ropa)','Quitagrasas (cocina)')) <> 3 then
    raise exception 'Falta algún renombrado. Se cancela todo.';
  end if;
end $$;

commit;

-- PASO 3 · Comprobación (solo lectura)
select 1 as n, 'Total productos (debe ser 2 menos que la copia)' as comprobacion,
       (select count(*) from public.productos)::text || ' (copia: ' ||
       (select count(*) from public.productos_backup_20261204)::text || ')' as resultado
union all select 2, 'Renombrados (debe ser 3)', count(*)::text from public.productos
  where nombre in ('Chocolate gotas','Quitamanchas (ropa)','Quitagrasas (cocina)')
union all select 3, 'Eliminados que siguen (debe ser 0)', count(*)::text from public.productos
  where nombre in ('Bicarbonato blanqueador','Carcasa de pollo','Chocolate para fundir','Quitamanchas','Quitagrasas')
union all select 4, 'Estado de Pasta de dientes adultos', estado from public.productos
  where nombre = 'Pasta de dientes adultos'
order by 1;

-- ============================================================================
-- MARCHA ATRÁS (solo si algo va mal y tras hablarlo): devuelve productos a como estaba
-- antes de ESTE script. OJO: también desharía cualquier cambio posterior (incluida la subida
-- del pipeline), por eso solo se usa justo después de ejecutar este archivo.
--
-- begin;
-- delete from public.productos;
-- insert into public.productos select * from public.productos_backup_20261204;
-- commit;
-- ============================================================================
