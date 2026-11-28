-- SQL para que "Editar reto" funcione de verdad (lo ejecuta el dueño del proyecto)
-- Fuente: acciones_retos_empresa_sql.md (secciones 1, 2 y 3).
-- Se puede ejecutar completo, cada bloque por separado.

-- 1) Eliminar: solo lo impide un estudiante seleccionado
create or replace function public.eliminar_reto(p_reto_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'NO_AUTENTICADO'; end if;
  if not public.es_dueno_reto(p_reto_id) then raise exception 'SIN_PERMISO'; end if;

  if exists (select 1 from public.reto_aceptaciones x
             where x.reto_id = p_reto_id and x.estado <> 'cancelado') then
    raise exception 'RETO_CON_ACTIVIDAD';
  end if;

  delete from public.retos where id = p_reto_id;
  if not found then raise exception 'RETO_NO_ENCONTRADO'; end if;
end;
$$;

-- 2) Estado de edición (qué se puede tocar)
create or replace function public.estado_edicion_reto(p_reto_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_estado text;
  v_sel boolean;
  v_post boolean;
begin
  if (select auth.uid()) is null then raise exception 'NO_AUTENTICADO'; end if;
  if not public.es_dueno_reto(p_reto_id) then raise exception 'SIN_PERMISO'; end if;

  select r.estado into v_estado from public.retos r where r.id = p_reto_id;
  if not found then raise exception 'RETO_NO_ENCONTRADO'; end if;

  v_sel := exists (select 1 from public.reto_aceptaciones x
                   where x.reto_id = p_reto_id and x.estado <> 'cancelado');
  v_post := exists (select 1 from public.reto_postulaciones p
                    where p.reto_id = p_reto_id and p.estado <> 'retirada');

  return jsonb_build_object(
    'estado', v_estado,
    'seleccionados', (select count(*) from public.reto_aceptaciones x
                      where x.reto_id = p_reto_id and x.estado <> 'cancelado'),
    'en_curso', (select count(*) from public.reto_aceptaciones x
                 where x.reto_id = p_reto_id and x.estado in ('aceptado', 'entregado')),
    'completados', (select count(*) from public.reto_aceptaciones x
                    where x.reto_id = p_reto_id and x.estado = 'completado'),
    'postulaciones_pendientes', (select count(*) from public.reto_postulaciones p
                                 where p.reto_id = p_reto_id and p.estado = 'pendiente'),
    'postulaciones_total', (select count(*) from public.reto_postulaciones p
                            where p.reto_id = p_reto_id and p.estado <> 'retirada'),
    'puede_eliminar', not v_sel,
    'puede_cerrar', v_estado in ('borrador', 'publicado'),
    'puede_editar', v_estado in ('borrador', 'publicado'),
    'campos_basicos_bloqueados', v_estado <> 'borrador',
    'entregables_bloqueados', v_sel,
    'preguntas_bloqueadas', v_sel or v_post,
    'habilidades_bloqueadas', v_sel
  );
end;
$$;

revoke all on function public.estado_edicion_reto(uuid) from public, anon;
grant execute on function public.estado_edicion_reto(uuid) to authenticated;

-- 3) guardar_reto con las reglas de edición (reemplazo completo)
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
  v_editando boolean := p_reto_id is not null;
  v_borrador boolean := true;
  v_bloqueado boolean := false;
  v_con_post boolean := false;
  v_publicar boolean := coalesce((p_datos->>'publicar')::boolean, false);
  v_titulo text;
  v_desc text;
  v_area smallint;
  v_duracion integer;
  v_pago integer;
  v_cupos integer;
  v_fecha date;
  v_entregables text[];
  v_n_preg integer := jsonb_array_length(coalesce(p_datos->'preguntas', '[]'::jsonb));
  v_rehacer boolean := false;
  v_q record;
  v_tipo text;
  v_enun text;
  v_correcta text;
  v_ops text[];
  v_i integer;
  v_id uuid;
begin
  if v_uid is null then raise exception 'NO_AUTENTICADO'; end if;

  select coalesce(p.tipo_cuenta, p.rol), p.nombre, p.correo, p.telefono
    into v_rol, v_nombre, v_correo, v_tel
    from public.perfiles p where p.id = v_uid;
  if v_rol is null or v_rol not in ('empresa', 'admin') then
    raise exception 'SIN_PERMISO';
  end if;

  if v_editando then
    select * into v_reto from public.retos r where r.id = p_reto_id;
    if not found then raise exception 'RETO_NO_ENCONTRADO'; end if;
    if not (v_rol = 'admin' or coalesce(v_reto.empresa_id = v_uid, false)) then
      raise exception 'SIN_PERMISO';
    end if;
    if v_reto.estado in ('cerrado', 'completado') then raise exception 'RETO_CERRADO'; end if;
    v_borrador := (v_reto.estado = 'borrador');
    v_bloqueado := exists (select 1 from public.reto_aceptaciones x
                           where x.reto_id = p_reto_id and x.estado <> 'cancelado');
    v_con_post := exists (select 1 from public.reto_postulaciones p
                          where p.reto_id = p_reto_id and p.estado <> 'retirada');
    v_publicar := v_publicar and v_borrador;
  end if;

  -- Título, pago, área y duración: solo se cambian mientras es borrador
  if v_editando and not v_borrador then
    if (p_datos ? 'titulo' and trim(coalesce(p_datos->>'titulo', '')) <> v_reto.titulo)
       or (p_datos ? 'presupuesto_usd'
           and (p_datos->>'presupuesto_usd')::integer <> v_reto.presupuesto_usd)
       or (p_datos ? 'duracion_dias'
           and (p_datos->>'duracion_dias')::integer <> v_reto.duracion_dias)
       or (p_datos ? 'area_slug' and not exists (
             select 1 from public.areas a
             where a.id = v_reto.area_id and a.slug = p_datos->>'area_slug')) then
      raise exception 'CAMPOS_BLOQUEADOS';
    end if;
    v_titulo := v_reto.titulo;
    v_pago := v_reto.presupuesto_usd;
    v_duracion := v_reto.duracion_dias;
    v_area := v_reto.area_id;
  else
    v_titulo := trim(coalesce(p_datos->>'titulo', ''));
    v_pago := coalesce((p_datos->>'presupuesto_usd')::integer, 1);
    v_duracion := coalesce((p_datos->>'duracion_dias')::integer, 3);
    select a.id into v_area from public.areas a where a.slug = p_datos->>'area_slug';
    if length(v_titulo) < 5 or length(v_titulo) > 120 then raise exception 'TITULO_INVALIDO'; end if;
    if v_area is null then raise exception 'AREA_INVALIDA'; end if;
    if v_duracion not between 1 and 7 then raise exception 'DURACION_INVALIDA'; end if;
    if v_pago < 1 or v_pago > 100000 then raise exception 'PAGO_INVALIDO'; end if;
  end if;

  -- Descripción, fecha límite y cupos: editables siempre
  v_desc := case when v_editando then coalesce(p_datos->>'descripcion', v_reto.descripcion)
                 else coalesce(p_datos->>'descripcion', '') end;
  v_cupos := coalesce((p_datos->>'cupos')::integer,
                      case when v_editando then v_reto.cupos else 1 end);
  v_fecha := coalesce((p_datos->>'fecha_limite')::date,
                      case when v_editando then v_reto.fecha_limite else current_date + 14 end);

  if length(v_desc) > 2000 then raise exception 'DESCRIPCION_INVALIDA'; end if;
  if v_cupos not between 1 and 10 then raise exception 'CUPOS_INVALIDOS'; end if;
  if v_editando and v_cupos < (select count(*) from public.reto_aceptaciones x
                               where x.reto_id = p_reto_id and x.estado <> 'cancelado') then
    raise exception 'CUPOS_INVALIDOS';
  end if;
  if v_editando and not v_borrador and p_datos ? 'fecha_limite' and v_fecha < current_date then
    raise exception 'FECHA_INVALIDA';
  end if;

  -- Entregables: se cambian salvo con estudiante seleccionado
  if v_bloqueado or (v_editando and not (p_datos ? 'entregables')) then
    v_entregables := v_reto.entregables;
  else
    select coalesce(array_agg(trim(e)) filter (where trim(e) <> ''), '{}')
      into v_entregables
      from jsonb_array_elements_text(coalesce(p_datos->'entregables', '[]'::jsonb)) as t(e);
    if cardinality(v_entregables) > 8
       or exists (select 1 from unnest(v_entregables) u where length(u) > 140) then
      raise exception 'ENTREGABLES_INVALIDOS';
    end if;
  end if;

  -- Preguntas: se rehacen solo si nadie se ha postulado ni fue seleccionado
  v_rehacer := (not v_editando or p_datos ? 'preguntas') and not v_bloqueado and not v_con_post;

  if v_rehacer then
    if v_n_preg > 3 then raise exception 'PREGUNTAS_INVALIDAS'; end if;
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
                  else v_q.elem->>'tipo' end;
      v_correcta := nullif(trim(coalesce(v_q.elem->>'correcta', '')), '');
      if v_tipo is null or v_tipo not in ('seleccion_simple', 'verdadero_falso', 'desarrollo') then
        raise exception 'PREGUNTA_TIPO_INVALIDO';
      end if;
      if length(v_enun) < 5 or length(v_enun) > 250 then raise exception 'PREGUNTAS_INVALIDAS'; end if;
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
      elsif v_correcta is not null then
        raise exception 'PREGUNTA_CORRECTA_INVALIDA';
      end if;
    end loop;
  end if;

  if v_publicar then
    if v_fecha < current_date then raise exception 'FECHA_INVALIDA'; end if;
    if cardinality(v_entregables) < 1 then raise exception 'ENTREGABLES_INVALIDOS'; end if;
    if v_rehacer then
      if v_n_preg <> 3 then raise exception 'PREGUNTAS_INVALIDAS'; end if;
    elsif (select count(*) from public.reto_preguntas q where q.reto_id = p_reto_id) <> 3 then
      raise exception 'PREGUNTAS_INVALIDAS';
    end if;
  end if;

  if not v_editando then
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
      update public.retos
      set descripcion = v_desc, fecha_limite = v_fecha, cupos = v_cupos
      where id = v_id;
    else
      update public.retos
      set titulo = v_titulo, descripcion = v_desc, entregables = v_entregables,
          area_id = v_area, duracion_dias = v_duracion, presupuesto_usd = v_pago,
          fecha_limite = v_fecha, cupos = v_cupos,
          estado = case when v_publicar then 'publicado' else estado end
      where id = v_id;
    end if;
  end if;

  if not v_bloqueado and (not v_editando or p_datos ? 'habilidades') then
    delete from public.reto_habilidades where reto_id = v_id;
    insert into public.reto_habilidades (reto_id, habilidad_id)
    select v_id, h.id
    from public.habilidades h
    where h.slug in (
      select jsonb_array_elements_text(coalesce(p_datos->'habilidades', '[]'::jsonb)))
    limit 8;
  end if;

  if v_rehacer then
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
                  else v_q.elem->>'tipo' end;
      v_i := v_i + 1;
      insert into public.reto_preguntas (reto_id, orden, tipo, enunciado, opciones, correcta)
      values (
        v_id, v_i, v_tipo, v_enun,
        case when v_tipo = 'seleccion_simple' then (
               select array_agg(trim(o))
               from jsonb_array_elements_text(v_q.elem->'opciones') as t(o)
               where trim(o) <> '') end,
        nullif(trim(coalesce(v_q.elem->>'correcta', '')), ''));
    end loop;
  end if;

  if not v_bloqueado then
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

-- 4) Comprobar si el servidor ya tiene la versión nueva
--    "con_campo_bloqueado" debe salir true.
select proname,
       prosrc like '%CAMPOS_BLOQUEADOS%' as con_campo_bloqueado
from pg_proc
where pronamespace = 'public'::regnamespace
  and proname in ('eliminar_reto', 'estado_edicion_reto', 'guardar_reto');
