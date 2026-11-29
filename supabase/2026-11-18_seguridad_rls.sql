-- 18/11/2026 · Seguridad de la tabla productos
-- REGISTRO HISTÓRICO: ya está aplicado. NO volver a ejecutar.
-- Antes existía una política que permitía leer la lista sin iniciar sesión (rol anon).

-- 1. Comprobar que RLS está activado (debe salir true)
select relname, relrowsecurity from pg_class where relname = 'productos';

-- 2. Borrar la lectura pública
drop policy "Lectura anon" on public.productos;

-- Políticas que quedan (creadas antes, en el panel de Supabase):
--   "Familia puede leer"      SELECT  authenticated
--   "Familia puede modificar" ALL     authenticated
