-- Minutos de gracia del proceso de ausencias, editables desde el panel.
--
-- El proceso periódico (POST /procesos/ausencias) no da por terminado un día hasta que pasa el fin de la jornada de la
-- persona MÁS estos minutos: así quien se queda unos minutos más, o marca con retraso, o envía una marcación hecha sin
-- conexión, no recibe una anomalía «Sin ingreso» o «Sin salida» que no era real.
--
--   configuracion.ausencias_gracia_min   minutos que se esperan después de terminar la jornada.   Por omisión 120.
--                                        0 = se revisa en cuanto termina la jornada.
--
-- Antes vivía solo en la variable de entorno AUSENCIAS_GRACIA_MIN del servidor. Ahora el servidor lee este valor en cada
-- ejecución (se aplica de inmediato, sin reiniciar nada); la variable queda como respaldo si la fila no tiene valor.
-- Se edita en Configuración → Parámetros → Justificaciones y cada cambio queda en la bitácora (trigger configuracion_bitacora).
-- Es seguro correrla más de una vez.

alter table configuracion
  add column if not exists ausencias_gracia_min smallint not null default 120
    check (ausencias_gracia_min between 0 and 1440);

comment on column configuracion.ausencias_gracia_min is
  'Minutos que el proceso de ausencias espera después del fin de la jornada antes de dar el día por terminado (0 a 1440)';
