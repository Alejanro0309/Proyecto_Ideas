-- =====================================================================
-- Preguntas de retos: 3 tipos, respuesta correcta opcional y banco de
-- sugeridas. Adaptado de rumbo_ui/preguntas_retos_sql.md al esquema real
-- (perfiles es una VIEW sobre usuarios/estudiantes/empresas_nueva).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 2. Tabla de preguntas: tipos nuevos y respuesta correcta
-- ---------------------------------------------------------------------
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'public.reto_preguntas'::regclass and contype = 'c'
  loop
    execute format('alter table public.reto_preguntas drop constraint %I', c.conname);
  end loop;
end $$;

update public.reto_preguntas set tipo = 'seleccion_simple' where tipo = 'opcion';
update public.reto_preguntas set tipo = 'desarrollo' where tipo = 'texto';

alter table public.reto_preguntas add column if not exists correcta text;

alter table public.reto_preguntas drop constraint if exists reto_preguntas_orden_ck;
alter table public.reto_preguntas drop constraint if exists reto_preguntas_tipo_ck;
alter table public.reto_preguntas drop constraint if exists reto_preguntas_enunciado_ck;
alter table public.reto_preguntas drop constraint if exists reto_preguntas_opciones_ck;
alter table public.reto_preguntas drop constraint if exists reto_preguntas_correcta_ck;

alter table public.reto_preguntas
  add constraint reto_preguntas_orden_ck check (orden between 1 and 3);

alter table public.reto_preguntas
  add constraint reto_preguntas_tipo_ck
  check (tipo in ('seleccion_simple', 'verdadero_falso', 'desarrollo'));

alter table public.reto_preguntas
  add constraint reto_preguntas_enunciado_ck
  check (length(trim(enunciado)) between 5 and 250);

alter table public.reto_preguntas
  add constraint reto_preguntas_opciones_ck
  check ((tipo = 'seleccion_simple' and opciones is not null
          and cardinality(opciones) between 2 and 6)
      or (tipo <> 'seleccion_simple' and opciones is null));

alter table public.reto_preguntas
  add constraint reto_preguntas_correcta_ck
  check (correcta is null
      or (tipo = 'seleccion_simple' and correcta = any (opciones))
      or (tipo = 'verdadero_falso' and correcta in ('Verdadero', 'Falso')));

-- ---------------------------------------------------------------------
-- 3. Banco de preguntas sugeridas (solo empresa/admin)
-- ---------------------------------------------------------------------
create or replace function public.es_empresa_o_admin()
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

revoke all on function public.es_empresa_o_admin() from public, anon;
grant execute on function public.es_empresa_o_admin() to authenticated;

create table if not exists public.preguntas_sugeridas (
  id smallint generated always as identity primary key,
  tipo text not null
    check (tipo in ('seleccion_simple', 'verdadero_falso', 'desarrollo')),
  enunciado text not null unique check (length(enunciado) between 5 and 250),
  opciones text[]
    check (opciones is null or cardinality(opciones) between 2 and 6),
  correcta text,
  categoria text not null,
  area_slug text,                       -- null = sirve para cualquier área
  orden smallint not null default 0,
  activa boolean not null default true
);

alter table public.preguntas_sugeridas enable row level security;
revoke all on public.preguntas_sugeridas from anon, authenticated;
grant select on public.preguntas_sugeridas to authenticated;

drop policy if exists "sugeridas_lectura" on public.preguntas_sugeridas;
create policy "sugeridas_lectura" on public.preguntas_sugeridas
  for select to authenticated
  using (activa and public.es_empresa_o_admin());

insert into public.preguntas_sugeridas
  (tipo, enunciado, opciones, correcta, categoria, area_slug, orden)
values
  ('desarrollo', 'En pocas palabras, ¿cómo abordarías este reto?',
    null, null, 'General', null, 1),
  ('seleccion_simple', '¿Cuánta experiencia tienes con las herramientas de este reto?',
    array['Ninguna, quiero aprender', 'Básica', 'Intermedia', 'Avanzada'],
    null, 'General', null, 2),
  ('seleccion_simple', '¿Cuántas horas por día puedes dedicarle?',
    array['Menos de 1 hora', '1 a 2 horas', '3 a 4 horas', 'Más de 4 horas'],
    null, 'General', null, 3),
  ('seleccion_simple', '¿Has hecho antes un trabajo similar?',
    array['Nunca', 'Solo en clases', 'En un proyecto personal', 'En un trabajo o pasantía'],
    null, 'General', null, 4),
  ('desarrollo', 'Cuéntanos de un proyecto o trabajo parecido que hayas hecho.',
    null, null, 'General', null, 5),
  ('desarrollo', '¿Qué información adicional necesitarías de la empresa para empezar?',
    null, null, 'General', null, 6),
  ('desarrollo', '¿Por qué te interesa este reto?',
    null, null, 'General', null, 7),
  ('verdadero_falso', 'Puedo entregar el reto dentro del plazo indicado.',
    null, 'Verdadero', 'General', null, 8),
  ('verdadero_falso', 'Estoy disponible para resolver dudas con la empresa durante el reto.',
    null, 'Verdadero', 'General', null, 9),
  ('seleccion_simple', '¿Cómo prefieres comunicarte durante el reto?',
    array['Correo', 'WhatsApp', 'Videollamada', 'Me da igual'],
    null, 'General', null, 10),
  ('seleccion_simple', '¿Con cuál de estas herramientas te sientes más cómodo?',
    array['Excel', 'Power BI', 'SQL', 'Python'],
    null, 'Datos', 'datos', 11),
  ('verdadero_falso', 'Una tabla dinámica de Excel permite resumir datos sin modificar los datos originales.',
    null, 'Verdadero', 'Datos', 'datos', 12),
  ('seleccion_simple', '¿Qué lenguaje se usa para dar estilo a una página web?',
    array['HTML', 'CSS', 'SQL', 'Python'],
    'CSS', 'Desarrollo', 'desarrollo', 13),
  ('verdadero_falso', 'Un diseño "responsive" se adapta al tamaño de la pantalla.',
    null, 'Verdadero', 'Desarrollo', 'desarrollo', 14),
  ('desarrollo', 'Comparte un enlace a tu portafolio o describe un diseño del que te sientas orgulloso.',
    null, null, 'Diseño', 'diseno', 15),
  ('desarrollo', '¿Qué métrica usarías para saber si una publicación en redes funcionó, y por qué?',
    null, null, 'Marketing', 'marketing', 16),
  ('desarrollo', 'Escribe en tres líneas cómo presentarías un producto nuevo.',
    null, null, 'Redacción', 'contenido', 17),
  ('verdadero_falso', 'En un modelo financiero, ingresos menos gastos da como resultado la utilidad.',
    null, 'Verdadero', 'Finanzas', 'finanzas', 18)
on conflict (enunciado) do nothing;

-- ---------------------------------------------------------------------
-- 4. guardar_reto ( fusión: fallback de rol que ya existía + validación e
--    inserción de preguntas con tipo y correcta )
-- ---------------------------------------------------------------------
create or replace function public.guardar_reto(p_reto_id uuid, p_datos jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_rol text;
  v_nombre text;
  v_correo text;
  v_tel text;
  v_reto public.retos%rowtype;
  v_bloqueado boolean := false;
  v_publicar boolean := coalesce((p_datos->>'publicar')::boolean, false);
  v_titulo text := trim(coalesce(p_datos->>'titulo', ''));
  v_desc text := coalesce(p_datos->>'descripcion', '');
  v_area smallint;
  v_duracion integer := coalesce((p_datos->>'duracion_dias')::integer, 3);
  v_pago integer := coalesce((p_datos->>'presupuesto_usd')::integer, 1);
  v_cupos integer := coalesce((p_datos->>'cupos')::integer, 1);
  v_fecha date := coalesce((p_datos->>'fecha_limite')::date, current_date + 14);
  v_entregables text[];
  v_n_preg integer := jsonb_array_length(coalesce(p_datos->'preguntas', '[]'::jsonb));
  v_q record;
  v_tipo text;
  v_enun text;
  v_correcta text;
  v_ops text[];
  v_i integer;
  v_id uuid;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;

  select p.rol, p.nombre, p.correo, p.telefono
    into v_rol, v_nombre, v_correo, v_tel
    from public.perfiles p where p.id = v_uid;
  if v_rol is null then
    -- Usuario nuevo: el trigger de alta escribe en usuarios + empresas_nueva.
    select 'empresa', e.nombre, u.correo, nullif(u.telefono, '')
      into v_rol, v_nombre, v_correo, v_tel
      from public.empresas_nueva e
      join public.usuarios u on u.id = e.id
      where e.id = v_uid;
  end if;

  if v_rol is null or v_rol not in ('empresa', 'admin') then
    raise exception 'SIN_PERMISO';
  end if;

  if p_reto_id is not null then
    select * into v_reto from public.retos r where r.id = p_reto_id;
    if not found then raise exception 'RETO_NO_ENCONTRADO'; end if;
    if not (v_rol = 'admin' or coalesce(v_reto.empresa_id = v_uid, false)) then
      raise exception 'SIN_PERMISO';
    end if;
    if v_reto.estado in ('cerrado', 'completado') then
      raise exception 'RETO_CERRADO';
    end if;
    v_bloqueado := exists (
      select 1 from public.reto_aceptaciones x where x.reto_id = p_reto_id
    );
  end if;

  if v_cupos not between 1 and 10 then raise exception 'CUPOS_INVALIDOS'; end if;

  if not v_bloqueado then
    select a.id into v_area from public.areas a where a.slug = p_datos->>'area_slug';

    select coalesce(array_agg(trim(e)) filter (where trim(e) <> ''), '{}')
      into v_entregables
    from jsonb_array_elements_text(coalesce(p_datos->'entregables', '[]'::jsonb)) as t(e);

    if length(v_titulo) < 5 or length(v_titulo) > 120 then raise exception 'TITULO_INVALIDO'; end if;
    if length(v_desc) > 2000 then raise exception 'DESCRIPCION_INVALIDA'; end if;
    if v_area is null then raise exception 'AREA_INVALIDA'; end if;
    if v_duracion not between 1 and 7 then raise exception 'DURACION_INVALIDA'; end if;
    if v_pago < 1 or v_pago > 100000 then raise exception 'PAGO_INVALIDO'; end if;
    if cardinality(v_entregables) > 8
       or exists (select 1 from unnest(v_entregables) u where length(u) > 140) then
      raise exception 'ENTREGABLES_INVALIDOS';
    end if;
    if v_n_preg > 3 then raise exception 'PREGUNTAS_INVALIDAS'; end if;

    -- Validar cada pregunta (acepta los nombres viejos: opcion, texto)
    for v_q in
      select e.elem
      from jsonb_array_elements(coalesce(p_datos->'preguntas', '[]'::jsonb))
           with ordinality as e(elem, ord)
      order by e.ord
    loop
      v_enun := trim(coalesce(v_q.elem->>'enunciado', ''));
      if v_enun = '' and not v_publicar then continue; end if;

      v_tipo := case v_q.elem->>'tipo'
                  when 'opcion' then 'seleccion_simple'
                  when 'texto' then 'desarrollo'
                  else v_q.elem->>'tipo'
                end;
      v_correcta := nullif(trim(coalesce(v_q.elem->>'correcta', '')), '');

      if v_tipo is null or v_tipo not in ('seleccion_simple', 'verdadero_falso', 'desarrollo') then
        raise exception 'PREGUNTA_TIPO_INVALIDO';
      end if;
      if length(v_enun) < 5 or length(v_enun) > 250 then
        raise exception 'PREGUNTAS_INVALIDAS';
      end if;

      if v_tipo = 'seleccion_simple' then
        select coalesce(array_agg(trim(o)) filter (where trim(o) <> ''), '{}')
          into v_ops
        from jsonb_array_elements_text(coalesce(v_q.elem->'opciones', '[]'::jsonb)) as t(o);
        if cardinality(v_ops) not between 2 and 6
           or (select count(distinct lower(x)) from unnest(v_ops) as x) <> cardinality(v_ops)
           or exists (select 1 from unnest(v_ops) as x where length(x) > 80) then
          raise exception 'PREGUNTA_OPCIONES_INVALIDAS';
        end if;
        if v_correcta is not null and not (v_correcta = any (v_ops)) then
          raise exception 'PREGUNTA_CORRECTA_INVALIDA';
        end if;
      elsif v_tipo = 'verdadero_falso' then
        if v_correcta is not null and v_correcta not in ('Verdadero', 'Falso') then
          raise exception 'PREGUNTA_CORRECTA_INVALIDA';
        end if;
      else
        if v_correcta is not null then raise exception 'PREGUNTA_CORRECTA_INVALIDA'; end if;
      end if;
    end loop;

    if v_publicar then
      if v_fecha < current_date then raise exception 'FECHA_INVALIDA'; end if;
      if cardinality(v_entregables) < 1 then raise exception 'ENTREGABLES_INVALIDOS'; end if;
      if v_n_preg <> 3 then raise exception 'PREGUNTAS_INVALIDAS'; end if;
    end if;
  end if;

  if p_reto_id is null then
    insert into public.retos
      (empresa_id, empresa_nombre, titulo, descripcion, entregables, area_id,
       duracion_dias, presupuesto_usd, fecha_limite, estado, cupos)
    values
      (v_uid, coalesce(v_nombre, 'Empresa'), v_titulo, v_desc, v_entregables, v_area,
       v_duracion, v_pago, v_fecha,
       case when v_publicar then 'publicado' else 'borrador' end, v_cupos)
    returning id into v_id;
  else
    v_id := p_reto_id;
    if v_bloqueado then
      v_cupos := coalesce((p_datos->>'cupos')::integer, v_reto.cupos);
      if v_cupos < (select count(*) from public.reto_aceptaciones x
                    where x.reto_id = v_id and x.estado <> 'cancelado') then
        raise exception 'CUPOS_INVALIDOS';
      end if;
      update public.retos
      set descripcion = coalesce(p_datos->>'descripcion', v_reto.descripcion),
          fecha_limite = coalesce((p_datos->>'fecha_limite')::date, v_reto.fecha_limite),
          cupos = v_cupos
      where id = v_id;
    else
      update public.retos
      set titulo = v_titulo, descripcion = v_desc, entregables = v_entregables,
          area_id = v_area, duracion_dias = v_duracion, presupuesto_usd = v_pago,
          fecha_limite = v_fecha, cupos = v_cupos,
          estado = case when v_publicar and estado = 'borrador'
                        then 'publicado' else estado end
      where id = v_id;
    end if;
  end if;

  if not v_bloqueado then
    delete from public.reto_habilidades where reto_id = v_id;
    insert into public.reto_habilidades (reto_id, habilidad_id)
    select v_id, h.id
    from public.habilidades h
    where h.slug in (
      select jsonb_array_elements_text(coalesce(p_datos->'habilidades', '[]'::jsonb))
    )
    limit 8;

    delete from public.reto_preguntas where reto_id = v_id;
    v_i := 0;
    for v_q in
      select e.elem
      from jsonb_array_elements(coalesce(p_datos->'preguntas', '[]'::jsonb))
           with ordinality as e(elem, ord)
      order by e.ord
    loop
      v_enun := trim(coalesce(v_q.elem->>'enunciado', ''));
      if v_enun = '' then continue; end if;
      v_tipo := case v_q.elem->>'tipo'
                  when 'opcion' then 'seleccion_simple'
                  when 'texto' then 'desarrollo'
                  else v_q.elem->>'tipo'
                end;
      v_i := v_i + 1;
      insert into public.reto_preguntas (reto_id, orden, tipo, enunciado, opciones, correcta)
      values (
        v_id, v_i, v_tipo, v_enun,
        case when v_tipo = 'seleccion_simple' then (
               select array_agg(trim(o))
               from jsonb_array_elements_text(v_q.elem->'opciones') as t(o)
               where trim(o) <> '') end,
        nullif(trim(coalesce(v_q.elem->>'correcta', '')), '')
      );
    end loop;

    insert into public.reto_contactos (reto_id, correo, telefono)
    values (v_id, v_correo, v_tel)
    on conflict (reto_id) do update
      set correo = excluded.correo, telefono = excluded.telefono;
  end if;

  return v_id;
exception
  when invalid_text_representation
    or invalid_datetime_format
    or datetime_field_overflow then
    raise exception 'DATOS_INVALIDOS';
end;
$$;

revoke all on function public.guardar_reto(uuid, jsonb) from public, anon;
grant execute on function public.guardar_reto(uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------
-- 5. postularse (tipos nuevos, 10-1000 en desarrollo)
-- ---------------------------------------------------------------------
create or replace function public.postularse(p_reto_id uuid, p_respuestas jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_rol text;
  v_cupos smallint;
  v_ocupados integer;
  v_q record;
  v_resp text;
  v_id uuid;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;

  select coalesce(p.tipo_cuenta, p.rol) into v_rol
  from public.perfiles p where p.id = v_uid;
  if v_rol = 'empresa' then raise exception 'SOLO_ESTUDIANTES'; end if;

  select r.cupos into v_cupos
  from public.retos r
  where r.id = p_reto_id and r.estado = 'publicado' and r.fecha_limite >= current_date;
  if not found then raise exception 'RETO_NO_DISPONIBLE'; end if;

  select count(*) into v_ocupados
  from public.reto_aceptaciones x
  where x.reto_id = p_reto_id and x.estado <> 'cancelado';
  if v_ocupados >= v_cupos then raise exception 'CUPOS_COMPLETOS'; end if;

  for v_q in
    select q.orden, q.tipo, q.opciones
    from public.reto_preguntas q
    where q.reto_id = p_reto_id
    order by q.orden
  loop
    select trim(coalesce(t.e->>'respuesta', '')) into v_resp
    from jsonb_array_elements(coalesce(p_respuestas, '[]'::jsonb)) as t(e)
    where (t.e->>'orden')::integer = v_q.orden
    limit 1;

    if coalesce(v_resp, '') = '' then raise exception 'RESPUESTA_FALTANTE'; end if;

    if v_q.tipo = 'seleccion_simple' then
      if not (v_resp = any (v_q.opciones)) then raise exception 'RESPUESTA_INVALIDA'; end if;
    elsif v_q.tipo = 'verdadero_falso' then
      if v_resp not in ('Verdadero', 'Falso') then raise exception 'RESPUESTA_INVALIDA'; end if;
    else
      if length(v_resp) < 10 or length(v_resp) > 1000 then
        raise exception 'RESPUESTA_INVALIDA';
      end if;
    end if;
  end loop;

  insert into public.reto_postulaciones (reto_id, estudiante_id, respuestas)
  select p_reto_id, v_uid,
         coalesce(jsonb_agg(jsonb_build_object(
           'orden', q.orden,
           'tipo', q.tipo,
           'pregunta', q.enunciado,
           'respuesta', trim(a.e->>'respuesta'))
           order by q.orden), '[]'::jsonb)
  from public.reto_preguntas q
  join lateral (
    select t.e
    from jsonb_array_elements(coalesce(p_respuestas, '[]'::jsonb)) as t(e)
    where (t.e->>'orden')::integer = q.orden
    limit 1
  ) a on true
  where q.reto_id = p_reto_id
  on conflict (reto_id, estudiante_id) do update
    set estado = 'pendiente', respuestas = excluded.respuestas,
        creado_en = now(), decidido_en = null
    where public.reto_postulaciones.estado = 'retirada'
  returning id into v_id;

  if v_id is null then raise exception 'YA_POSTULADO'; end if;
  return v_id;
end;
$$;

revoke all on function public.postularse(uuid, jsonb) from public, anon;
grant execute on function public.postularse(uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------
-- 6. candidatos_reto (acierto por respuesta + totales)
-- ---------------------------------------------------------------------
drop function if exists public.candidatos_reto(uuid);

create or replace function public.candidatos_reto(p_reto_id uuid)
returns table (
  postulacion_id uuid,
  estudiante_nombre text,
  estudiante_apellido text,
  carnet_registrado boolean,
  retos_completados bigint,
  calificacion_promedio numeric,
  estado text,
  respuestas jsonb,
  creado_en timestamptz,
  preguntas_con_clave integer,
  aciertos integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    p.id,
    coalesce(to_jsonb(pf)->>'nombres', to_jsonb(pf)->>'nombre'),
    coalesce(to_jsonb(pf)->>'apellidos', to_jsonb(pf)->>'apellido'),
    (to_jsonb(pf)->>'cedula') is not null,
    (select count(*) from public.reto_aceptaciones x
      where x.estudiante_id = p.estudiante_id and x.estado = 'completado'),
    (select round(avg(x.calificacion), 1) from public.reto_aceptaciones x
      where x.estudiante_id = p.estudiante_id and x.calificacion is not null),
    p.estado,
    coalesce((
      select jsonb_agg(
               case when q.correcta is not null
                    then a.elem || jsonb_build_object('acierto', (a.elem->>'respuesta') = q.correcta)
                    else a.elem end
               order by (a.elem->>'orden')::integer)
      from jsonb_array_elements(p.respuestas) as a(elem)
      left join public.reto_preguntas q
        on q.reto_id = p.reto_id and q.orden = (a.elem->>'orden')::integer
    ), '[]'::jsonb),
    p.creado_en,
    (select count(*) from jsonb_array_elements(p.respuestas) as a(elem)
       join public.reto_preguntas q
         on q.reto_id = p.reto_id and q.orden = (a.elem->>'orden')::integer
      where q.correcta is not null)::integer,
    (select count(*) from jsonb_array_elements(p.respuestas) as a(elem)
       join public.reto_preguntas q
         on q.reto_id = p.reto_id and q.orden = (a.elem->>'orden')::integer
      where q.correcta is not null and (a.elem->>'respuesta') = q.correcta)::integer
  from public.reto_postulaciones p
  join public.perfiles pf on pf.id = p.estudiante_id
  where p.reto_id = p_reto_id
    and p.estado <> 'retirada'
    and public.es_dueno_reto(p_reto_id)
  order by case p.estado when 'pendiente' then 0 when 'seleccionada' then 1 else 2 end,
           p.creado_en;
$$;

revoke all on function public.candidatos_reto(uuid) from public, anon;
grant execute on function public.candidatos_reto(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 7. preguntas_reto_empresa (con la clave; solo el dueño)
-- ---------------------------------------------------------------------
create or replace function public.preguntas_reto_empresa(p_reto_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'NO_AUTENTICADO'; end if;
  if not public.es_dueno_reto(p_reto_id) then raise exception 'SIN_PERMISO'; end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'orden', q.orden, 'tipo', q.tipo, 'enunciado', q.enunciado,
             'opciones', to_jsonb(q.opciones), 'correcta', q.correcta)
           order by q.orden)
    from public.reto_preguntas q
    where q.reto_id = p_reto_id), '[]'::jsonb);
end;
$$;

revoke all on function public.preguntas_reto_empresa(uuid) from public, anon;
grant execute on function public.preguntas_reto_empresa(uuid) to authenticated;
