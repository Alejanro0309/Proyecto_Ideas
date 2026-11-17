-- =====================================================================
-- Logos de empresa: bucket de Storage + políticas + funciones
-- Origen: logos_empresas_sql.md (secciones 2, 3 y 4)
-- =====================================================================

-- ── 2. El bucket ────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('logos-empresas', 'logos-empresas', true, 2097152,
        array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do update
  set public = true,
      file_size_limit = 2097152,
      allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp'];

-- ── 3. Quién puede subir y las políticas ────────────────────────────────
create or replace function public.puede_subir_logo()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.perfiles p
    where p.id = (select auth.uid())
      and coalesce(p.tipo_cuenta, p.rol) in ('empresa', 'admin')
  );
$$;

revoke all on function public.puede_subir_logo() from public, anon;
grant execute on function public.puede_subir_logo() to authenticated;

-- Solo existe UNA ruta válida por empresa: <su id>/logo
drop policy if exists "logos_empresas_ver_propio" on storage.objects;
create policy "logos_empresas_ver_propio" on storage.objects
  for select to authenticated
  using (bucket_id = 'logos-empresas'
         and name = (select auth.uid())::text || '/logo');

drop policy if exists "logos_empresas_subir" on storage.objects;
create policy "logos_empresas_subir" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'logos-empresas'
              and name = (select auth.uid())::text || '/logo'
              and public.puede_subir_logo());

drop policy if exists "logos_empresas_reemplazar" on storage.objects;
create policy "logos_empresas_reemplazar" on storage.objects
  for update to authenticated
  using (bucket_id = 'logos-empresas'
         and name = (select auth.uid())::text || '/logo')
  with check (bucket_id = 'logos-empresas'
              and name = (select auth.uid())::text || '/logo'
              and public.puede_subir_logo());

drop policy if exists "logos_empresas_borrar" on storage.objects;
create policy "logos_empresas_borrar" on storage.objects
  for delete to authenticated
  using (bucket_id = 'logos-empresas'
         and name = (select auth.uid())::text || '/logo');

-- ── 4. Funciones nuevas ─────────────────────────────────────────────────
-- Versión del logo de la empresa que tiene sesión (null si no tiene logo)
create or replace function public.mi_logo_version()
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select floor(extract(epoch from coalesce(o.updated_at, o.created_at)))::bigint
  from storage.objects o
  where o.bucket_id = 'logos-empresas'
    and o.name = (select auth.uid())::text || '/logo';
$$;

-- Dado un grupo de retos (máx. 100), devuelve el logo de su empresa si tiene.
create or replace function public.logos_de_retos(p_reto_ids uuid[])
returns table (reto_id uuid, empresa_id uuid, version bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select r.id,
         r.empresa_id,
         floor(extract(epoch from coalesce(o.updated_at, o.created_at)))::bigint
  from public.retos r
  join storage.objects o
    on o.bucket_id = 'logos-empresas'
   and o.name = r.empresa_id::text || '/logo'
  where r.id = any (p_reto_ids[1:100])
    and r.empresa_id is not null;
$$;

revoke all on function public.mi_logo_version() from public, anon;
grant execute on function public.mi_logo_version() to authenticated;

revoke all on function public.logos_de_retos(uuid[]) from public;
grant execute on function public.logos_de_retos(uuid[]) to anon, authenticated;
