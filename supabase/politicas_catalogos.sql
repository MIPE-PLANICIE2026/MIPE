-- Lectura de catálogos creados directamente en Supabase (Table Editor) que
-- los formularios consultan por REST con la anon key.
--
-- Si la tabla tiene RLS activado y no hay política de SELECT para "anon",
-- Supabase NO devuelve error: responde una lista vacía y el desplegable del
-- formulario aparece sin opciones.
--
-- Usos en la app (formulario_page.dart):
--   * blancos_biologicos -> desplegable "Blanco Biológico" de cada producto
--   * equipos            -> desplegable "Equipo"
--
-- Ejecutar completo en el SQL Editor. Es idempotente.

alter table public.blancos_biologicos enable row level security;
grant select on public.blancos_biologicos to anon, authenticated;

drop policy if exists "Blancos biologicos visibles" on public.blancos_biologicos;
create policy "Blancos biologicos visibles"
  on public.blancos_biologicos
  for select
  to anon, authenticated
  using (true);

alter table public.equipos enable row level security;
grant select on public.equipos to anon, authenticated;

drop policy if exists "Equipos visibles" on public.equipos;
create policy "Equipos visibles"
  on public.equipos
  for select
  to anon, authenticated
  using (true);

-- Verificación: debe mostrar los blancos biológicos registrados.
select id, nombre from public.blancos_biologicos order by id;
