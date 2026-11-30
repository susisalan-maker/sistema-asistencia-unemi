-- 0023: «Requiere atención» muestra cuáles son los casos que ya pasaron el plazo, no solo cuántos.
--
--   atencion_hoy(ahora)  igual que en 0017, y `revision.vencidos_casos`: los 4 casos en revisión más atrasados,
--                        [{caso: 'A-n', nombre, horas}] con las horas que llevan de atraso sobre el plazo (el más atrasado primero).
--
-- SOLO LECTURA, security invoker y solo para el administrador.

create or replace function atencion_hoy(p_ahora timestamptz default now())
returns jsonb
language plpgsql stable security invoker set search_path = public as $$
declare
  v_plazo integer;
  v_res   jsonb;
begin
  if not es_administrador() then
    raise exception 'Solo un administrador puede ver lo que requiere atención';
  end if;
  select plazo_revision_h into v_plazo from configuracion where id = 1;
  v_plazo := coalesce(v_plazo, 48);

  with en_rev as (
    select a.id, a.numero, a.usuario_id,
           coalesce(
             (select max(mc.created_at) from mensajes_chat mc where mc.justificacion_id = j.id),
             j.created_at
           ) + make_interval(hours => v_plazo) as limite,
           j.clasificacion_ia
      from anomalias a
      left join justificaciones j on j.anomalia_id = a.id
     where a.estado = 'en_revision'
  )
  select jsonb_build_object(
    'plazo_revision_h', v_plazo,
    'revision', jsonb_build_object(
      'total',      (select count(*) from en_rev),
      'vencidos',   (select count(*) from en_rev where limite <= p_ahora),
      'por_vencer', (select count(*) from en_rev where limite > p_ahora and limite <= p_ahora + interval '6 hours'),
      'por_vencer_casos', coalesce((
        select jsonb_agg('A-' || t.numero order by t.limite, t.numero)
          from (select numero, limite from en_rev where limite > p_ahora and limite <= p_ahora + interval '6 hours'
                 order by limite, numero limit 5) t
      ), '[]'::jsonb),
      'vencidos_casos', coalesce((
        select jsonb_agg(
                 jsonb_build_object('caso', 'A-' || t.numero, 'nombre', t.nombre, 'horas', t.horas)
                 order by t.limite, t.numero)
          from (
            select e.numero, e.limite,
                   btrim(coalesce(u.nombres, '') || ' ' || coalesce(u.apellidos, '')) as nombre,
                   floor(extract(epoch from (p_ahora - e.limite)) / 3600)::integer as horas
              from en_rev e
              left join usuarios u on u.id = e.usuario_id
             where e.limite <= p_ahora
             order by e.limite, e.numero
             limit 4
          ) t
      ), '[]'::jsonb)
    ),
    'sin_justificar', (select count(*) from anomalias where estado = 'sin_justificar'),
    'sospechosas',    (select count(*) from en_rev where clasificacion_ia = 'sospechosa'),
    'rostro', coalesce((
      select jsonb_agg(jsonb_build_object('usuario_id', t.usuario_id, 'nombre', t.nombre, 'intentos', t.n) order by t.n desc, t.nombre)
        from (
          select a.usuario_id, btrim(u.nombres || ' ' || u.apellidos) as nombre, count(*) as n
            from anomalias a join usuarios u on u.id = a.usuario_id
           where a.tipo = 'verificacion_fallida' and a.created_at >= p_ahora - interval '7 days' and a.created_at <= p_ahora
           group by a.usuario_id, u.nombres, u.apellidos
          having count(*) >= 3
           order by count(*) desc, 2
           limit 5
        ) t
    ), '[]'::jsonb),
    'sin_celular', (
      select count(*) from usuarios u
       where u.rol = 'usuario' and u.activo and u.sede_id is not null and u.dispositivo_id is null
    )
  ) into v_res;

  return v_res;
end $$;

revoke execute on function atencion_hoy(timestamptz) from public, anon;
grant execute on function atencion_hoy(timestamptz) to authenticated;
