-- =====================================================================
-- Perfil del estudiante y "Completa tu perfil"  (adaptado al esquema real)
-- Base: perfil_estudiante_sql.md + modelo_usuarios.md (Fase B pausada)
--
-- `public.perfiles` es una VISTAMIENTO de solo lectura sobre
-- usuarios / estudiantes / empresas_nueva. Por eso:
--   · los datos nuevos se guardan en `estudiantes` y `usuarios`;
--   · la vista `perfiles` se amplía (se añaden columnas al final);
--   · las funciones escriben en las tablas reales, no en la vista.
--
-- Sin `linkedin_url` (pedido). Edad calculada, nunca guardada.
-- =====================================================================

-- ── 1. Columnas nuevas en la tabla real del estudiante ─────────────────
-- (trimestre y carrera YA existen en estudiantes)
alter table public.estudiantes
  add column if not exists ciudad text,
  add column if not exists disponibilidad text,
  add column if not exists bio text,
  add column if not exists portafolio_url text,
  add column if not exists onboarding_completado_en timestamptz;

alter table public.estudiantes drop constraint if exists estudiantes_trimestre_rango;
alter table public.estudiantes
  add constraint estudiantes_trimestre_rango
  check (trimestre is null or trimestre between 0 and 14);

alter table public.estudiantes drop constraint if exists estudiantes_disponibilidad_valida;
alter table public.estudiantes
  add constraint estudiantes_disponibilidad_valida
  check (disponibilidad is null
         or disponibilidad in ('menos_5', '5_10', '10_20', 'mas_20'));

alter table public.estudiantes drop constraint if exists estudiantes_ciudad_largo;
alter table public.estudiantes
  add constraint estudiantes_ciudad_largo
  check (ciudad is null or length(ciudad) between 2 and 60);

alter table public.estudiantes drop constraint if exists estudiantes_bio_largo;
alter table public.estudiantes
  add constraint estudiantes_bio_largo
  check (bio is null or length(bio) <= 300);

-- Permisos de edición de las columnas nuevas (coherente con lo que ya hay).
grant update (ciudad, disponibilidad, bio, portafolio_url, onboarding_completado_en)
  on public.estudiantes to authenticated;

-- ── 2. Edad calculada (la vista de modelo_usuarios.md; no se guarda) ───
create or replace view public.estudiantes_con_edad
with (security_invoker = true) as
select
  e.*,
  case
    when e.fecha_nacimiento is null then null
    else date_part('year', age(current_date, e.fecha_nacimiento))::integer
  end as edad
from public.estudiantes e;

grant select on public.estudiantes_con_edad to authenticated;

-- ── 3. La vista de compatibilidad `perfiles` expone las columnas nuevas ──
-- Se añaden al FINAL: `create or replace view` lo permite.
create or replace view public.perfiles as
 SELECT u.id,
    u.correo,
    COALESCE(e.nombres, em.nombre) AS nombre,
    e.apellidos,
    e.carnet AS carnet_codigo,
    COALESCE(e.verificado, false) AS verificado,
    u.creado_en,
    u.tipo_cuenta AS rol,
    e.cedula,
    e.fecha_nacimiento,
    u.tipo_cuenta,
    em.tipo_empresa,
    u.telefono,
    em.tipo_empresa AS empresa_tipo,
    e.trimestre,
    e.carrera,
    e.ciudad,
    e.disponibilidad,
    e.bio,
    e.portafolio_url,
    e.onboarding_completado_en
   FROM usuarios u
     LEFT JOIN estudiantes e ON e.id = u.id
     LEFT JOIN empresas_nueva em ON em.id = u.id;

-- ── 4. Catálogo de carreras de la Unimet ────────────────────────────────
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

insert into public.carreras (nombre, orden) values
  ('Ingeniería Civil', 1),
  ('Ingeniería Eléctrica', 2),
  ('Ingeniería Mecánica', 3),
  ('Ingeniería de Producción', 4),
  ('Ingeniería Química', 5),
  ('Ingeniería de Sistemas', 6)
on conflict (nombre) do nothing;

-- ── 5. Habilidades: se usa la tabla de la Fase A (estudiante_habilidades) ──
-- (no se crea ninguna tabla nueva)

-- ── 6.1 Porcentaje de perfil (interna) ──────────────────────────────────
create or replace function public.perfil_progreso(p_id uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select round(100.0 * (
      (case when length(trim(coalesce(e.nombres, ''))) >= 3 then 1 else 0 end)
    + (case when e.carrera is not null then 1 else 0 end)
    + (case when e.trimestre is not null then 1 else 0 end)
    + (case when e.ciudad is not null then 1 else 0 end)
    + (case when u.telefono is not null then 1 else 0 end)
    + (case when exists (select 1 from public.estudiante_habilidades h
                         where h.estudiante_id = e.id) then 1 else 0 end)
    + (case when e.disponibilidad is not null then 1 else 0 end)
    + (case when length(trim(coalesce(e.bio, ''))) >= 20 then 1 else 0 end)
    + (case when e.fecha_nacimiento is not null then 1 else 0 end)
  ) / 9.0)::integer
  from public.estudiantes e
  join public.usuarios u on u.id = e.id
  where e.id = p_id;
$$;

revoke all on function public.perfil_progreso(uuid) from public, anon, authenticated;

-- ── 6.2 Leer mi perfil ─────────────────────────────────────────────────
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
  v_edad integer;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;

  select * into v_p
  from public.perfiles p
  where p.id = v_uid and coalesce(p.tipo_cuenta, p.rol) in ('estudiante', 'admin');
  if not found then raise exception 'SOLO_ESTUDIANTES'; end if;

  v_j := to_jsonb(v_p);
  v_nombre := trim(coalesce(v_j->>'nombres', v_j->>'nombre', ''));
  v_ap := trim(coalesce(v_j->>'apellidos', v_j->>'apellido', ''));
  -- El escáner del carnet guarda el nombre completo en "nombre". Solo se añade
  -- el apellido si no está ya incluido.
  if v_ap <> '' and position(lower(v_ap) in lower(v_nombre)) = 0 then
    v_nombre := trim(v_nombre || ' ' || v_ap);
  end if;

  -- Edad calculada en la consulta, nunca guardada.
  v_edad := case when v_p.fecha_nacimiento is null then null
                 else date_part('year', age(current_date, v_p.fecha_nacimiento))::integer
            end;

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
    'portafolio_url', v_j->>'portafolio_url',
    'fecha_nacimiento', v_j->>'fecha_nacimiento',
    'edad', v_edad,
    'carnet_registrado', (v_j->>'cedula') is not null,
    'verificado', coalesce((v_j->>'verificado')::boolean, false),
    'onboarding_completado', (v_j->>'onboarding_completado_en') is not null,
    'progreso', public.perfil_progreso(v_uid),
    'habilidades', coalesce((
      select jsonb_agg(jsonb_build_object('id', h.id, 'nombre', h.nombre)
                       order by h.nombre)
      from public.estudiante_habilidades ph
      join public.habilidades h on h.id = ph.habilidad_id
      where ph.estudiante_id = v_uid), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.mi_perfil_estudiante() from public, anon;
grant execute on function public.mi_perfil_estudiante() to authenticated;

-- ── 6.3 Guardar la página "Completa tu perfil" (6 preguntas) ────────────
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

  -- teléfono vive en usuarios; el resto, en estudiantes
  update public.usuarios set telefono = v_tel where id = v_uid;

  update public.estudiantes
  set trimestre = p_trimestre,
      carrera = p_carrera,
      ciudad = v_ciudad,
      disponibilidad = p_disponibilidad,
      onboarding_completado_en = coalesce(onboarding_completado_en, now())
  where id = v_uid;

  delete from public.estudiante_habilidades where estudiante_id = v_uid;
  insert into public.estudiante_habilidades (estudiante_id, habilidad_id)
  select distinct v_uid, x from unnest(p_habilidades) as x;
end;
$$;

revoke all on function public.guardar_onboarding(text, integer, text, text, integer[], text) from public, anon;
grant execute on function public.guardar_onboarding(text, integer, text, text, integer[], text) to authenticated;

-- ── 6.4 Editar mi perfil (pestaña "Mi perfil") ──────────────────────────
-- Claves: nombre, telefono, trimestre, carrera, ciudad, disponibilidad,
-- bio, portafolio_url, fecha_nacimiento, habilidades (máx. 10).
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
    update public.estudiantes set nombres = v_txt where id = v_uid;
  end if;

  if p_datos ? 'telefono' then
    v_txt := trim(coalesce(p_datos->>'telefono', ''));
    if v_txt !~ '^\+?[0-9 ()-]{7,20}$' then raise exception 'TELEFONO_INVALIDO'; end if;
    update public.usuarios set telefono = v_txt where id = v_uid;
  end if;

  if p_datos ? 'trimestre' then
    v_int := (p_datos->>'trimestre')::integer;
    if v_int is null or v_int not between 0 and 14 then raise exception 'TRIMESTRE_INVALIDO'; end if;
    update public.estudiantes set trimestre = v_int where id = v_uid;
  end if;

  if p_datos ? 'carrera' then
    v_txt := trim(coalesce(p_datos->>'carrera', ''));
    if not (v_txt = 'Otra' or exists (
          select 1 from public.carreras c where c.nombre = v_txt and c.activa)) then
      raise exception 'CARRERA_INVALIDA';
    end if;
    update public.estudiantes set carrera = v_txt where id = v_uid;
  end if;

  if p_datos ? 'ciudad' then
    v_txt := trim(coalesce(p_datos->>'ciudad', ''));
    if length(v_txt) < 2 or length(v_txt) > 60 then raise exception 'CIUDAD_INVALIDA'; end if;
    update public.estudiantes set ciudad = v_txt where id = v_uid;
  end if;

  if p_datos ? 'disponibilidad' then
    v_txt := trim(coalesce(p_datos->>'disponibilidad', ''));
    if v_txt not in ('menos_5', '5_10', '10_20', 'mas_20') then
      raise exception 'DISPONIBILIDAD_INVALIDA';
    end if;
    update public.estudiantes set disponibilidad = v_txt where id = v_uid;
  end if;

  if p_datos ? 'bio' then
    v_txt := trim(coalesce(p_datos->>'bio', ''));
    if length(v_txt) > 300 then raise exception 'BIO_INVALIDA'; end if;
    update public.estudiantes set bio = nullif(v_txt, '') where id = v_uid;
  end if;

  if p_datos ? 'portafolio_url' then
    v_txt := trim(coalesce(p_datos->>'portafolio_url', ''));
    if v_txt <> '' and v_txt !~* '^https://[^\s]{4,190}$' then
      raise exception 'PORTAFOLIO_INVALIDO';
    end if;
    update public.estudiantes set portafolio_url = nullif(v_txt, '') where id = v_uid;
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
    update public.estudiantes set fecha_nacimiento = v_fecha where id = v_uid;
  end if;

  if p_datos ? 'habilidades' then
    select coalesce(array_agg(distinct x::integer), '{}')
      into v_hab
    from jsonb_array_elements_text(p_datos->'habilidades') as x;
    if cardinality(v_hab) > 10 then raise exception 'HABILIDADES_INVALIDAS'; end if;
    select count(*) into v_n from public.habilidades h where h.id = any (v_hab);
    if v_n <> cardinality(v_hab) then raise exception 'HABILIDADES_INVALIDAS'; end if;
    delete from public.estudiante_habilidades where estudiante_id = v_uid;
    insert into public.estudiante_habilidades (estudiante_id, habilidad_id)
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

-- ── 7. Comprobar ───────────────────────────────────────────────────────
select column_name from information_schema.columns
where table_schema = 'public' and table_name = 'estudiantes'
  and column_name in ('trimestre','carrera','ciudad','disponibilidad','bio',
                      'portafolio_url','onboarding_completado_en')
order by 1;                                   -- deben salir 7

select nombre from public.carreras order by orden;          -- 6 (más las que agregues)

select proname from pg_proc
where pronamespace = 'public'::regnamespace
  and proname in ('mi_perfil_estudiante','guardar_onboarding',
                  'actualizar_mi_perfil','perfil_progreso');  -- 4

-- La edad, calculada (nunca guardada)
select column_name from information_schema.columns
where table_schema = 'public' and table_name = 'estudiantes_con_edad'
  and column_name = 'edad';

-- ── 8. Deshacer ────────────────────────────────────────────────────────
-- drop function if exists public.actualizar_mi_perfil(jsonb);
-- drop function if exists public.guardar_onboarding(text, integer, text, text, integer[], text);
-- drop function if exists public.mi_perfil_estudiante();
-- drop function if exists public.perfil_progreso(uuid);
-- drop view if exists public.estudiantes_con_edad;
-- drop table if exists public.carreras;
-- update public.estudiantes set ciudad = null, disponibilidad = null, bio = null,
--   portafolio_url = null, onboarding_completado_en = null;
-- Y volver a crear la vista `perfiles` con sus 14 columnas originales.
