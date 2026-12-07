-- Políticas RLS para las tablas de registros que la app escribe directamente
-- por REST (/rest/v1/<tabla>) usando la anon key.
--
-- La app NO usa Supabase Auth: todas las peticiones llegan con el rol "anon".
-- Si la tabla tiene RLS activado y no existe una política para "anon",
-- Postgres rechaza el INSERT con:
--   42501 new row violates row-level security policy for table "..."
--
-- Ejecutar completo en el SQL Editor del proyecto de Supabase.
-- Es idempotente: se puede volver a ejecutar sin problema.

-- ─────────────────────────────────────────────
-- ASEGURAMIENTO DE PLAGUICIDAS (módulo Almacén)
-- Usos en la app:
--   * INSERT  -> formulario_almacen_page.dart / offline_sync_service.dart
--   * SELECT  -> historial_aseguramiento_page.dart, respaldo (data_cleanup_service.dart)
--   * INSERT  -> restaurar respaldo (data_cleanup_service.dart)
-- ─────────────────────────────────────────────
alter table public.aseguramiento_plaguicidas enable row level security;

grant select, insert on public.aseguramiento_plaguicidas to anon, authenticated;

drop policy if exists "Aseguramiento lectura app" on public.aseguramiento_plaguicidas;
create policy "Aseguramiento lectura app"
  on public.aseguramiento_plaguicidas
  for select
  to anon, authenticated
  using (true);

drop policy if exists "Aseguramiento insercion app" on public.aseguramiento_plaguicidas;
create policy "Aseguramiento insercion app"
  on public.aseguramiento_plaguicidas  
  for insert
  to anon, authenticated
  with check (true);

-- ─────────────────────────────────────────────
-- ASPERSIONES (módulo MIPE) - mismo flujo de guardado offline/online
-- Usos en la app:
--   * INSERT  -> formulario_page.dart / offline_sync_service.dart
--   * SELECT  -> consulta_page.dart, historial_bloque_page.dart, respaldo
-- ─────────────────────────────────────────────
alter table public.aspersiones enable row level security;

grant select, insert on public.aspersiones to anon, authenticated;

drop policy if exists "Aspersiones lectura app" on public.aspersiones;
create policy "Aspersiones lectura app"
  on public.aspersiones
  for select
  to anon, authenticated
  using (true);

drop policy if exists "Aspersiones insercion app" on public.aspersiones;
create policy "Aspersiones insercion app"
  on public.aspersiones
  for insert
  to anon, authenticated
  with check (true);

-- Columnas id autoincrementales (serial/bigserial) necesitan permiso sobre
-- su secuencia para poder insertar.
grant usage, select on all sequences in schema public to anon, authenticated;

-- ─────────────────────────────────────────────
-- Verificación: debe listar 2 políticas por tabla.
-- ─────────────────────────────────────────────
select tablename, policyname, roles, cmd
from pg_policies
where schemaname = 'public'
  and tablename in ('aseguramiento_plaguicidas', 'aspersiones')
order by tablename, cmd;
