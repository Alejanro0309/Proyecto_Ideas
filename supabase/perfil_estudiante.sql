-- =====================================================================
-- Perfil del estudiante y "Completa tu perfil"
-- Origen: perfil_estudiante_sql.md
-- Ejecutar cada bloque por separado en el SQL Editor de Supabase.
-- =====================================================================

-- ── 0. Comprobación previa ─────────────────────────────────────────────
select column_name, data_type
from information_schema.columns
where table_schema = 'public' and table_name = 'perfiles'
order by ordinal_position;
-- Confirmado: existe `nombre` (no `nombres`), `apellidos`, `telefono`,
-- `cedula`, `verificado`, `fecha_nacimiento`, `tipo_cuenta` y `rol`.

-- ── 1. Columnas nuevas y reglas ────────────────────────────────────────
alter table public.perfiles
  add column if not exists trimestre smallint,
  add column if not exists carrera text,
  add column if not exists ciudad text,
  add column if not exists disponibilidad text,
  add column if not exists bio text,
  add column if not exists linkedin_url text,
  add column if not exists portafolio_url text,
  add column if not exists onboarding_completado_en timestamptz;

alter table public.perfiles drop constraint if exists perfiles_trimestre_rango;
alter table public.perfiles
  add constraint perfiles_trimestre_rango
  check (trimestre is null or trimestre between 0 and 14);

alter table public.perfiles drop constraint if exists perfiles_disponibilidad_valida;
alter table public.perfiles
  add constraint perfiles_disponibilidad_valida
  check (disponibilidad is null
         or disponibilidad in ('menos_5', '5_10', '10_20', 'mas_20'));

alter table public.perfiles drop constraint if exists perfiles_ciudad_largo;
alter table public.perfiles
  add constraint perfiles_ciudad_largo
  check (ciudad is null or length(ciudad) between 2 and 60);

alter table public.perfiles drop constraint if exists perfiles_bio_largo;
alter table public.perfiles
  add constraint perfiles_bio_largo
  check (bio is null or length(bio) <= 300);

-- ── 2. Catálogo de carreras de la Unimet ────────────────────────────────
create table if not exists public.carreras (
  id smallint generated always as identity primary key,
  nombre text not null unique,
  orden smallint not null default 0,
  activa boolean not null default true
);

alter table public.carreras enable row level security;
revoke all on public.carreras from anon, authenticated;
grant select on public.carreras to anon, authenticated;

drop policy if exists "carreras_lectura" on public.carreras;
create policy "carreras_lectura" on public.carreras
  for select to anon, authenticated
  using (activa);

-- Solo estas 6 están confirmadas (Facultad de Ingeniería, marzo 2026).
insert into public.carreras (nombre, orden) values
  ('Ingeniería Civil', 1),
  ('Ingeniería Eléctrica', 2),
  ('Ingeniería Mecánica', 3),
  ('Ingeniería de Producción', 4),
  ('Ingeniería Química', 5),
  ('Ingeniería de Sistemas', 6)
on conflict (nombre) do nothing;

-- ── 3. Habilidades del estudiante ──────────────────────────────────────
create table if not exists public.perfil_habilidades (
  perfil_id uuid not null references public.perfiles(id) on delete cascade,
  habilidad_id integer not null references public.habilidades(id) on delete cascade,
  primary key (perfil_id, habilidad_id)
);

create index if not exists perfil_habilidades_hab_idx
  on public.perfil_habilidades (habilidad_id);

alter table public.perfil_habilidades enable row level security;
revoke all on public.perfil_habilidades from anon, authenticated;
grant select on public.perfil_habilidades to authenticated;

drop policy if exists "perfil_habilidades_propias" on public.perfil_habilidades;
create policy "perfil_habilidades_propias" on public.perfil_habilidades
  for select to authenticated
  using (perfil_id = (select auth.uid()) or public.es_admin());

-- ── 4.1 Porcentaje de perfil (interna) ──────────────────────────────────
create or replace function public.perfil_progreso(p_id uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select round(100.0 * (
      (case when length(trim(coalesce(to_jsonb(p)->>'nombres',
                                      to_jsonb(p)->>'nombre', ''))) >= 3 then 1 else 0 end)
    + (case when p.carrera is not null then 1 else 0 end)
    + (case when p.trimestre is not null then 1 else 0 end)
    + (case when p.ciudad is not null then 1 else 0 end)
    + (case when p.telefono is not null then 1 else 0 end)
    + (case when exists (select 1 from public.perfil_habilidades h
                         where h.perfil_id = p.id) then 1 else 0 end)
    + (case when p.disponibilidad is not null then 1 else 0 end)
    + (case when length(trim(coalesce(p.bio, ''))) >= 20 then 1 else 0 end)
    + (case when p.fecha_nacimiento is not null then 1 else 0 end)
  ) / 9.0)::integer
  from public.perfiles p
  where p.id = p_id;
$$;

revoke all on function public.perfil_progreso(uuid) from public, anon, authenticated;

-- ── 4.2 Leer mi perfil ─────────────────────────────────────────────────
create or replace function public.mi_perfil_estudiante()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_p public.perfiles%rowtype;
  v_j jsonb;
  v_nombre text;
  v_ap text;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;

  select * into v_p
  from public.perfiles p
  where p.id = v_uid and coalesce(p.tipo_cuenta, p.rol) in ('estudiante', 'admin');
  if not found then raise exception 'SOLO_ESTUDIANTES'; end if;

  v_j := to_jsonb(v_p);
  v_nombre := trim(coalesce(v_j->>'nombres', v_j->>'nombre', ''));
  v_ap := trim(coalesce(v_j->>'apellidos', v_j->>'apellido', ''));
  -- El escáner del carnet guarda el nombre completo en "nombre". Solo se añade el
  -- apellido si no está ya incluido.
  if v_ap <> '' and position(lower(v_ap) in lower(v_nombre)) = 0 then
    v_nombre := trim(v_nombre || ' ' || v_ap);
  end if;

  return jsonb_build_object(
    'correo', v_p.correo,
    'nombre', v_nombre,
    'universidad', 'Universidad Metropolitana',
    'telefono', v_j->>'telefono',
    'carrera', v_j->>'carrera',
    'trimestre', v_j->'trimestre',
    'ciudad', v_j->>'ciudad',
    'disponibilidad', v_j->>'disponibilidad',
    'bio', v_j->>'bio',
    'linkedin_url', v_j->>'linkedin_url',
    'portafolio_url', v_j->>'portafolio_url',
    'fecha_nacimiento', v_j->>'fecha_nacimiento',
    'carnet_registrado', (v_j->>'cedula') is not null,
    'verificado', coalesce((v_j->>'verificado')::boolean, false),
    'onboarding_completado', (v_j->>'onboarding_completado_en') is not null,
    'progreso', public.perfil_progreso(v_uid),
    'habilidades', coalesce((
      select jsonb_agg(jsonb_build_object('id', h.id, 'nombre', h.nombre)
                       order by h.nombre)
      from public.perfil_habilidades ph
      join public.habilidades h on h.id = ph.habilidad_id
      where ph.perfil_id = v_uid), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.mi_perfil_estudiante() from public, anon;
grant execute on function public.mi_perfil_estudiante() to authenticated;

-- ── 4.3 Guardar la página "Completa tu perfil" (6 preguntas) ────────────
create or replace function public.guardar_onboarding(
  p_telefono text,
  p_trimestre integer,
  p_carrera text,
  p_ciudad text,
  p_habilidades integer[],
  p_disponibilidad text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_tel text := trim(coalesce(p_telefono, ''));
  v_ciudad text := trim(coalesce(p_ciudad, ''));
  v_n integer;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;
  if not exists (select 1 from public.perfiles p
                 where p.id = v_uid
                   and coalesce(p.tipo_cuenta, p.rol) in ('estudiante', 'admin')) then
    raise exception 'SOLO_ESTUDIANTES';
  end if;

  if v_tel !~ '^\+?[0-9 ()-]{7,20}$' then raise exception 'TELEFONO_INVALIDO'; end if;
  if p_trimestre is null or p_trimestre not between 0 and 14 then
    raise exception 'TRIMESTRE_INVALIDO';
  end if;
  if not (p_carrera = 'Otra' or exists (
        select 1 from public.carreras c where c.nombre = p_carrera and c.activa)) then
    raise exception 'CARRERA_INVALIDA';
  end if;
  if length(v_ciudad) < 2 or length(v_ciudad) > 60 then
    raise exception 'CIUDAD_INVALIDA';
  end if;
  if p_disponibilidad is null
     or p_disponibilidad not in ('menos_5', '5_10', '10_20', 'mas_20') then
    raise exception 'DISPONIBILIDAD_INVALIDA';
  end if;
  if p_habilidades is null or cardinality(p_habilidades) not between 1 and 5 then
    raise exception 'HABILIDADES_INVALIDAS';
  end if;
  select count(*) into v_n from public.habilidades h where h.id = any (p_habilidades);
  if v_n <> (select count(distinct x) from unnest(p_habilidades) as x) then
    raise exception 'HABILIDADES_INVALIDAS';
  end if;

  update public.perfiles
  set telefono = v_tel,
      trimestre = p_trimestre,
      carrera = p_carrera,
      ciudad = v_ciudad,
      disponibilidad = p_disponibilidad,
      onboarding_completado_en = coalesce(onboarding_completado_en, now())
  where id = v_uid;

  delete from public.perfil_habilidades where perfil_id = v_uid;
  insert into public.perfil_habilidades (perfil_id, habilidad_id)
  select distinct v_uid, x from unnest(p_habilidades) as x;
end;
$$;

revoke all on function public.guardar_onboarding(text, integer, text, text, integer[], text) from public, anon;
grant execute on function public.guardar_onboarding(text, integer, text, text, integer[], text) to authenticated;

-- ── 4.4 Editar mi perfil (pestaña "Mi perfil") ──────────────────────────
create or replace function public.actualizar_mi_perfil(p_datos jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_verificado boolean;
  v_txt text;
  v_int integer;
  v_fecha date;
  v_hab integer[];
  v_n integer;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;

  select coalesce(p.verificado, false) into v_verificado
  from public.perfiles p
  where p.id = v_uid and coalesce(p.tipo_cuenta, p.rol) in ('estudiante', 'admin');
  if not found then raise exception 'SOLO_ESTUDIANTES'; end if;

  if p_datos ? 'nombre' then
    v_txt := trim(coalesce(p_datos->>'nombre', ''));
    if v_verificado then raise exception 'NOMBRE_BLOQUEADO'; end if;
    if length(v_txt) < 3 or length(v_txt) > 100 then raise exception 'NOMBRE_INVALIDO'; end if;
    update public.perfiles set nombre = v_txt where id = v_uid;
  end if;

  if p_datos ? 'telefono' then
    v_txt := trim(coalesce(p_datos->>'telefono', ''));
    if v_txt !~ '^\+?[0-9 ()-]{7,20}$' then raise exception 'TELEFONO_INVALIDO'; end if;
    update public.perfiles set telefono = v_txt where id = v_uid;
  end if;

  if p_datos ? 'trimestre' then
    v_int := (p_datos->>'trimestre')::integer;
    if v_int is null or v_int not between 0 and 14 then raise exception 'TRIMESTRE_INVALIDO'; end if;
    update public.perfiles set trimestre = v_int where id = v_uid;
  end if;

  if p_datos ? 'carrera' then
    v_txt := trim(coalesce(p_datos->>'carrera', ''));
    if not (v_txt = 'Otra' or exists (
          select 1 from public.carreras c where c.nombre = v_txt and c.activa)) then
      raise exception 'CARRERA_INVALIDA';
    end if;
    update public.perfiles set carrera = v_txt where id = v_uid;
  end if;

  if p_datos ? 'ciudad' then
    v_txt := trim(coalesce(p_datos->>'ciudad', ''));
    if length(v_txt) < 2 or length(v_txt) > 60 then raise exception 'CIUDAD_INVALIDA'; end if;
    update public.perfiles set ciudad = v_txt where id = v_uid;
  end if;

  if p_datos ? 'disponibilidad' then
    v_txt := trim(coalesce(p_datos->>'disponibilidad', ''));
    if v_txt not in ('menos_5', '5_10', '10_20', 'mas_20') then
      raise exception 'DISPONIBILIDAD_INVALIDA';
    end if;
    update public.perfiles set disponibilidad = v_txt where id = v_uid;
  end if;

  if p_datos ? 'bio' then
    v_txt := trim(coalesce(p_datos->>'bio', ''));
    if length(v_txt) > 300 then raise exception 'BIO_INVALIDA'; end if;
    update public.perfiles set bio = nullif(v_txt, '') where id = v_uid;
  end if;

  if p_datos ? 'linkedin_url' then
    v_txt := trim(coalesce(p_datos->>'linkedin_url', ''));
    if v_txt <> '' and v_txt !~* '^https://([a-z0-9-]+\.)?linkedin\.com/[^\s]{1,150}$' then
      raise exception 'LINKEDIN_INVALIDO';
    end if;
    update public.perfiles set linkedin_url = nullif(v_txt, '') where id = v_uid;
  end if;

  if p_datos ? 'portafolio_url' then
    v_txt := trim(coalesce(p_datos->>'portafolio_url', ''));
    if v_txt <> '' and v_txt !~* '^https://[^\s]{4,190}$' then
      raise exception 'PORTAFOLIO_INVALIDO';
    end if;
    update public.perfiles set portafolio_url = nullif(v_txt, '') where id = v_uid;
  end if;

  if p_datos ? 'fecha_nacimiento' then
    v_txt := trim(coalesce(p_datos->>'fecha_nacimiento', ''));
    if v_txt = '' then
      v_fecha := null;
    else
      v_fecha := v_txt::date;
      if v_fecha < date '1940-01-01' or v_fecha > current_date then
        raise exception 'FECHA_INVALIDA';
      end if;
    end if;
    update public.perfiles set fecha_nacimiento = v_fecha where id = v_uid;
  end if;

  if p_datos ? 'habilidades' then
    select coalesce(array_agg(distinct x::integer), '{}')
      into v_hab
    from jsonb_array_elements_text(p_datos->'habilidades') as x;
    if cardinality(v_hab) > 10 then raise exception 'HABILIDADES_INVALIDAS'; end if;
    select count(*) into v_n from public.habilidades h where h.id = any (v_hab);
    if v_n <> cardinality(v_hab) then raise exception 'HABILIDADES_INVALIDAS'; end if;
    delete from public.perfil_habilidades where perfil_id = v_uid;
    insert into public.perfil_habilidades (perfil_id, habilidad_id)
    select v_uid, h from unnest(v_hab) as h;
  end if;
exception
  when invalid_text_representation
    or invalid_datetime_format
    or datetime_field_overflow then
    raise exception 'DATOS_INVALIDOS';
end;
$$;

revoke all on function public.actualizar_mi_perfil(jsonb) from public, anon;
grant execute on function public.actualizar_mi_perfil(jsonb) to authenticated;

-- ── 5. Comprobar ───────────────────────────────────────────────────────
select column_name from information_schema.columns
where table_schema = 'public' and table_name = 'perfiles'
  and column_name in ('trimestre','carrera','ciudad','disponibilidad','bio',
                      'linkedin_url','portafolio_url','onboarding_completado_en')
order by 1;                                   -- deben salir 8

select nombre from public.carreras order by orden;          -- 6 (más las que agregues)

select proname from pg_proc
where pronamespace = 'public'::regnamespace
  and proname in ('mi_perfil_estudiante','guardar_onboarding',
                  'actualizar_mi_perfil','perfil_progreso');  -- 4

-- ── 7. OPCIONAL: no pedir el onboarding a quien ya lo tenga todo ───────
-- update public.perfiles
-- set onboarding_completado_en = now()
-- where onboarding_completado_en is null
--   and telefono is not null and carrera is not null
--   and trimestre is not null and ciudad is not null;

-- ── 8. Deshacer ────────────────────────────────────────────────────────
-- drop function if exists public.actualizar_mi_perfil(jsonb);
-- drop function if exists public.guardar_onboarding(text, integer, text, text, integer[], text);
-- drop function if exists public.mi_perfil_estudiante();
-- drop function if exists public.perfil_progreso(uuid);
-- drop table if exists public.perfil_habilidades;
-- drop table if exists public.carreras;
-- Las columnas nuevas de perfiles pueden quedarse (están vacías).
