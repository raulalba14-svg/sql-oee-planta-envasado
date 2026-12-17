-- =====================================================================
-- 03 · Unificación: de los registros de cada máquina al modelo común
-- =====================================================================

-- ---------------------------------------------------------------------
-- 3.1 · Alarmas → paradas
-- Cada máquina avisa con su propio código. El catálogo lo traduce a una
-- causa común, y la duración decide si un fallo es avería o microparada.
-- Comprobado contra planta.paradas: reproduce los 18.521 registros.
-- ---------------------------------------------------------------------
with base as (
  select a.id,
         e.linea_id,
         e.id      as equipo_id,
         o.id      as orden_id,
         a.inicio,
         a.fin,
         c.familia,
         c.causa
  from origen.alarmas a
  join planta.equipos e
    on e.codigo = a.maquina
  left join planta.catalogo_alarmas c
    on c.tipo_equipo = e.tipo and c.codigo = a.codigo
  left join planta.ordenes o
    on o.lote = a.lote
)
select id,
       linea_id,
       -- un cambio de lote o de formato para la línea entera, no una máquina
       case when familia like 'Cambio%' then null else equipo_id end as equipo_id,
       orden_id,
       inicio,
       fin,
       case
         when familia = 'Fallo' and fin - inicio < interval '5 minutes' then 'Microparada'
         when familia = 'Fallo' then 'Avería'
         else familia
       end as tipo,
       causa
from base;


-- ---------------------------------------------------------------------
-- 3.2 · Serialización: misma información, otro idioma y otra hora
-- La máquina de serialización registra en inglés y en UTC. Aquí se pasa
-- a hora de Madrid y a los nombres del resto de la planta.
-- ---------------------------------------------------------------------
select (ts_utc at time zone 'UTC') at time zone 'Europe/Madrid' as fecha_hora_local,
       device       as maquina,
       batch        as lote,
       state        as estado,
       codes_read   as codigos_leidos,
       codes_failed as codigos_fallidos,
       retries      as reintentos
from origen.serializacion;
