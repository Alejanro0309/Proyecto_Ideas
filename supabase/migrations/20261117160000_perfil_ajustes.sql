-- =====================================================================
-- Ajustes de perfil del estudiante, adaptados al esquema real
-- (estudiantes / usuarios / estudiante_habilidades; perfiles es VIEW).
-- =====================================================================

-- ── 1. Trimestre de 1 a 14 ────────────────────────────────────────────
update public.estudiantes set trimestre = null where trimestre = 0;

alter table public.estudiantes drop constraint if exists estudiantes_trimestre_rango;
alter table public.estudiantes
  add constraint estudiantes_trimestre_rango
  check (trimestre is null or trimestre between 1 and 14);

-- ── 2. Carreras: primero las 6 ingenierías (1-6), después las 14 nuevas ──
insert into public.carreras (nombre, orden) values
  ('Ciencias Administrativas, mención Banca y Finanzas', 7),
  ('Ciencias Administrativas, mención Gerencia',         8),
  ('Comunicación Social y Empresarial',                  9),
  ('Contaduría Pública',                                 10),
  ('Derecho',                                            11),
  ('Economía Empresarial',                               12),
  ('Educación, mención Educación Inicial',               13),
  ('Educación, mención Educación Integral',              14),
  ('Educación, mención Gerencia',                        15),
  ('Estudios Internacionales, mención Derecho Internacional', 16),
  ('Estudios Liberales',                                 17),
  ('Idiomas Modernos',                                   18),
  ('Matemáticas Industriales',                           19),
  ('Psicología',                                         20)
on conflict (nombre) do nothing;

-- ── 3. guardar_onboarding: 7 parámetros (se agrega p_fecha_nacimiento) ──
drop function if exists public.guardar_onboarding(text, integer, text, text, integer[], text);

create or replace function public.guardar_onboarding(
  p_telefono text,
  p_fecha_nacimiento date,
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

  -- Edad de 16 a 27 años: ya cumplió 16 y todavía no cumplió 28
  if p_fecha_nacimiento is null
     or p_fecha_nacimiento > (current_date - interval '16 years')::date
     or p_fecha_nacimiento <= (current_date - interval '28 years')::date then
    raise exception 'FECHA_INVALIDA';
  end if;

  if p_trimestre is null or p_trimestre not between 1 and 14 then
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
  set fecha_nacimiento = p_fecha_nacimiento,
      trimestre = p_trimestre,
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

revoke all on function public.guardar_onboarding(text, date, integer, text, text, integer[], text) from public, anon;
grant execute on function public.guardar_onboarding(text, date, integer, text, text, integer[], text) to authenticated;

-- ── 4. actualizar_mi_perfil: trimestre 1-14 y edad 16-27 ────────────────
do $$
declare
  v_def text;
  v_nuevo text;
begin
  select pg_get_functiondef('public.actualizar_mi_perfil(jsonb)'::regprocedure)
    into v_def;

  v_nuevo := replace(v_def,
    'v_int not between 0 and 14',
    'v_int not between 1 and 14');

  v_nuevo := replace(v_nuevo,
    'if v_fecha < date ''1940-01-01'' or v_fecha > current_date then',
    'if v_fecha > (current_date - interval ''16 years'')::date or v_fecha <= (current_date - interval ''28 years'')::date then');

  if v_nuevo = v_def then
    raise exception 'No se encontro el texto a cambiar en actualizar_mi_perfil.';
  end if;

  execute v_nuevo;
end $$;
