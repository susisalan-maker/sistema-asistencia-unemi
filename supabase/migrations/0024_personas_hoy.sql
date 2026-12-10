-- Dashboard «Hoy en vivo»: quiénes están en cada estado, para mostrar sus nombres al pasar el puntero por los contadores.
--
--   personas_hoy(sede, ahora)   una fila por persona que debe marcar hoy (o que ya marcó), con su estado.
--
-- Usa EXACTAMENTE el mismo criterio que `estado_hoy` (0016): los estados y quiénes cuentan son los mismos, así los nombres
-- siempre coinciden con los números. Es una función aparte para no tocar `estado_hoy`: si esta falla, los contadores siguen
-- funcionando y solo faltan los nombres.
-- Es SOLO LECTURA, security invoker y solo para el administrador (las políticas RLS siguen valiendo). No muestra ubicación.
-- `p_ahora` existe para poder probar la función en otro momento; el panel no lo envía.

create or replace function personas_hoy(
  p_sede  uuid default null,
  p_ahora timestamptz default now()
) returns jsonb
language plpgsql stable security invoker set search_path = public as $$
declare
  v_zona    constant text := 'America/Guayaquil';
  v_hoy     date        := (p_ahora at time zone v_zona)::date;
  v_ini     timestamptz := v_hoy::timestamp at time zone v_zona;
  v_fin     timestamptz := (v_hoy + 1)::timestamp at time zone v_zona;
  v_dow     smallint    := extract(isodow from v_hoy)::smallint;
  v_tol     integer;
  v_feriado text;
  v_res     jsonb;
begin
  if not es_administrador() then
    raise exception 'Solo un administrador puede ver las personas de hoy';
  end if;

  select tolerancia_min into v_tol from configuracion where id = 1;
  v_tol := coalesce(v_tol, 10);
  select nombre into v_feriado from feriados where activo and v_hoy between fecha_inicio and fecha_fin limit 1;

  with marcas as (
    select m.usuario_id,
           count(*) as n,
           bool_or(m.tipo = 'salida') as salio,
           (array_agg(m.tipo order by m.fecha_hora desc, m.created_at desc))[1] as ultimo_tipo,
           max(m.fecha_hora) as ultima_hora
      from marcaciones m
     where m.fecha_hora >= v_ini and m.fecha_hora < v_fin
     group by m.usuario_id
  ),
  estados as (
    select u.id, u.nombres, u.apellidos, u.sede_id, u.jornada_inicio, ma.ultima_hora,
           case
             when ma.salio then 'salio'
             when ma.n is not null and ma.ultimo_tipo = 'salida_almuerzo' then 'en_almuerzo'
             when ma.n is not null then 'en_jornada'
             when p_ahora >= (v_hoy + u.jornada_inicio)::timestamp at time zone v_zona + make_interval(mins => v_tol) then 'sin_ingreso'
             else 'por_llegar'
           end as estado
      from usuarios u
      left join marcas ma on ma.usuario_id = u.id
     where u.rol = 'usuario' and u.activo and u.sede_id is not null
       and (p_sede is null or u.sede_id = p_sede)
       and (ma.n is not null or (v_feriado is null and v_dow = any (u.dias_laborables)))
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'estado', e.estado,
           'nombre', btrim(e.nombres || ' ' || e.apellidos),
           'sede', s.nombre,
           'jornada_inicio', to_char(e.jornada_inicio, 'HH24:MI'),
           'ultima_hora', e.ultima_hora
         ) order by e.estado, e.jornada_inicio, e.nombres, e.apellidos), '[]'::jsonb)
    into v_res
    from estados e
    left join sedes s on s.id = e.sede_id;

  return v_res;
end $$;

revoke execute on function personas_hoy(uuid, timestamptz) from public, anon;
grant execute on function personas_hoy(uuid, timestamptz) to authenticated;
