-- =====================================================================
-- 05 · Consultas de los paneles de Grafana
-- ---------------------------------------------------------------------
-- Son las consultas reales de la demo publicada. $__timeFilter y
-- $__timeGroup son macros de Grafana: aplican el rango de fechas que
-- elige quien mira el panel.
-- =====================================================================


-- ---------------------------------------------------------------------
-- SCADA · % del tiempo planificado sin paradas propias, por máquina,
-- y OEE de cada línea. Una fila con una columna por máquina, que el
-- panel Canvas pinta en verde, ámbar o rojo.
-- ---------------------------------------------------------------------
with plan as (
  select linea_id, sum(min_planificados) as minutos
  from planta.ordenes
  where $__timeFilter(inicio)
  group by 1
), maq as (
  select e.codigo,
         100 * (1 - coalesce(sum(extract(epoch from p.fin - p.inicio)) / 60, 0) / max(plan.minutos)) as pct
  from planta.equipos e
  join plan on plan.linea_id = e.linea_id
  left join planta.paradas p on p.equipo_id = e.id and $__timeFilter(p.inicio)
  group by 1
), oee as (
  select linea_id, 100 * sum(uds_buenas / estuches_min_nominal) / sum(min_planificados) as pct
  from planta.v_oee_orden
  where $__timeFilter(inicio)
  group by 1
)
select
  max(pct) filter (where codigo = 'BLI-01') as "BLI-01",
  max(pct) filter (where codigo = 'EST-01') as "EST-01",
  max(pct) filter (where codigo = 'SER-01') as "SER-01",
  max(pct) filter (where codigo = 'PES-01') as "PES-01",
  max(pct) filter (where codigo = 'ENC-01') as "ENC-01",
  max(pct) filter (where codigo = 'BLI-02') as "BLI-02",
  max(pct) filter (where codigo = 'EST-02') as "EST-02",
  max(pct) filter (where codigo = 'SER-02') as "SER-02",
  max(pct) filter (where codigo = 'PES-02') as "PES-02",
  max(pct) filter (where codigo = 'ENC-02') as "ENC-02",
  max(pct) filter (where codigo = 'BLI-03') as "BLI-03",
  max(pct) filter (where codigo = 'EST-03') as "EST-03",
  max(pct) filter (where codigo = 'SER-03') as "SER-03",
  max(pct) filter (where codigo = 'PES-03') as "PES-03",
  max(pct) filter (where codigo = 'ENC-03') as "ENC-03",
  (select pct from oee where linea_id = 1) as "OEE L1",
  (select pct from oee where linea_id = 2) as "OEE L2",
  (select pct from oee where linea_id = 3) as "OEE L3"
from maq;


-- ---------------------------------------------------------------------
-- OEE por línea: estuches buenos a velocidad nominal / tiempo planificado
-- ---------------------------------------------------------------------
select linea,
       100 * sum(uds_buenas / estuches_min_nominal) / sum(min_planificados) as oee
from planta.v_oee_orden
where $__timeFilter(inicio)
group by 1
order by 1;


-- ---------------------------------------------------------------------
-- De dónde sale el OEE: disponibilidad, rendimiento y calidad por línea
-- ---------------------------------------------------------------------
select linea as "Línea",
       100 * sum(min_planificados - min_parada) / sum(min_planificados) as "Disponibilidad",
       100 * sum((uds_buenas + uds_rechazadas) / estuches_min_nominal)
           / sum(min_planificados - min_parada) as "Rendimiento",
       100 * sum(uds_buenas / estuches_min_nominal)
           / sum((uds_buenas + uds_rechazadas) / estuches_min_nominal) as "Calidad",
       count(*) as "Lotes"
from planta.v_oee_orden
where $__timeFilter(inicio)
group by 1
order by 1;


-- ---------------------------------------------------------------------
-- En qué se va el tiempo: las 10 mayores pérdidas
-- ---------------------------------------------------------------------
select 'L' || p.linea_id || ' · ' || p.causa as causa,
       sum(extract(epoch from p.fin - p.inicio)) / 3600 as "Horas"
from planta.paradas p
where $__timeFilter(p.inicio)
group by 1
order by 2 desc
limit 10;


-- ---------------------------------------------------------------------
-- OEE semana a semana
-- ---------------------------------------------------------------------
select date_trunc('week', inicio) as time,
       linea as metric,
       100 * sum(uds_buenas / estuches_min_nominal) / sum(min_planificados) as oee
from planta.v_oee_orden
where $__timeFilter(inicio)
group by 1, 2
order by 1;


-- ---------------------------------------------------------------------
-- Historia 1 · La parada de un minuto que nadie apunta
-- Paradas por estuche mal formado en la Línea 2, semana a semana
-- ---------------------------------------------------------------------
select date_trunc('week', inicio) as time,
       count(*) as "Paradas"
from planta.paradas
where linea_id = 2
  and causa = 'Estuche mal formado'
  and $__timeFilter(inicio)
group by 1
order by 1;


-- ---------------------------------------------------------------------
-- Historia 2 · Los cambios de formato de la Línea 3
-- Minutos medios por cambio de formato y por cambio de lote
-- ---------------------------------------------------------------------
select 'Línea ' || linea_id as linea,
       avg(extract(epoch from fin - inicio) / 60) filter (where tipo = 'Cambio de formato') as "Cambio de formato",
       avg(extract(epoch from fin - inicio) / 60) filter (where tipo = 'Cambio de lote')    as "Cambio de lote"
from planta.paradas
where $__timeFilter(inicio)
group by 1
order by 1;


-- ---------------------------------------------------------------------
-- Historia 3 · No era la máquina, era el aluminio
-- Rechazo por sellado según el lote de aluminio, con la temperatura de
-- sellado de la blisteadora al lado: si la temperatura es normal y el
-- rechazo se dispara con un lote concreto, el problema es el material.
-- ---------------------------------------------------------------------
with r as (
  select orden_id, sum(unidades) as mal
  from planta.rechazos
  where motivo = 'Sellado defectuoso'
  group by 1
), t as (
  select lote, avg(temp_sellado_c) as temp
  from origen.blisteadora
  where estado = 6          -- produciendo
  group by 1
)
select o.lote_aluminio as "Aluminio",
       100.0 * sum(r.mal) / sum(o.uds_buenas + o.uds_rechazadas) as "Rechazo",
       avg(t.temp) as "Temp."
from planta.ordenes o
join r on r.orden_id = o.id
join t on t.lote = o.lote
where $__timeFilter(o.inicio)
group by 1
order by 2 desc;


-- ---------------------------------------------------------------------
-- Velocidad real frente a la nominal del producto que se fabrica
-- ---------------------------------------------------------------------
select $__timeGroup(v.ts, $__interval, NULL) as time,
       l.nombre as metric,
       100 * avg(v.estuches_min / f.estuches_min_nominal) as pct
from planta.velocidad v
join planta.lineas l   on l.id = v.linea_id
join planta.ordenes o  on o.linea_id = v.linea_id and v.ts >= o.inicio and v.ts < o.fin
join planta.formatos f on f.linea_id = o.linea_id and f.producto_id = o.producto_id
where $__timeFilter(v.ts)
group by 1, 2
order by 1;
