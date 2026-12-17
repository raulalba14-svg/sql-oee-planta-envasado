-- =====================================================================
-- 04 · Vistas de OEE
-- ---------------------------------------------------------------------
-- OEE = Disponibilidad × Rendimiento × Calidad
--   Disponibilidad = (tiempo planificado − paradas) / tiempo planificado
--   Rendimiento    = unidades fabricadas / (tiempo en marcha × velocidad nominal)
--   Calidad        = unidades buenas / unidades fabricadas
-- Las microparadas no restan disponibilidad: se notan en el rendimiento,
-- igual que en planta, donde casi nunca se apuntan.
-- =====================================================================

-- OEE por orden de fabricación (un lote)
create or replace view planta.v_oee_orden as
select o.id   as orden_id,
       o.lote,
       o.linea_id,
       l.nombre as linea,
       p.nombre as producto,
       o.inicio,
       o.fin,
       o.proveedor_aluminio,
       o.lote_aluminio,
       o.min_planificados,
       coalesce(s.may, 0) as min_parada,
       coalesce(s.mic, 0) as min_microparada,
       f.estuches_min_nominal,
       o.uds_buenas,
       o.uds_rechazadas,
       round((o.min_planificados - coalesce(s.may, 0)) / o.min_planificados, 4) as disponibilidad,
       round((o.uds_buenas + o.uds_rechazadas)::numeric
             / nullif((o.min_planificados - coalesce(s.may, 0)) * f.estuches_min_nominal, 0), 4) as rendimiento,
       round(o.uds_buenas::numeric / nullif(o.uds_buenas + o.uds_rechazadas, 0), 4) as calidad
from planta.ordenes o
join planta.lineas l    on l.id = o.linea_id
join planta.productos p on p.id = o.producto_id
join planta.formatos f  on f.linea_id = o.linea_id and f.producto_id = o.producto_id
left join (
  select orden_id,
         round(sum(extract(epoch from fin - inicio)) filter (where tipo <> 'Microparada') / 60, 1) as may,
         round(sum(extract(epoch from fin - inicio)) filter (where tipo =  'Microparada') / 60, 1) as mic
  from planta.paradas
  group by orden_id
) s on s.orden_id = o.id;


-- OEE por día y línea (agregando sumas, no promediando porcentajes)
create or replace view planta.v_oee_dia as
select date_trunc('day', inicio at time zone 'Europe/Madrid') as dia,
       linea_id,
       linea,
       round(sum(min_planificados - min_parada) / sum(min_planificados), 4) as disponibilidad,
       round(sum(uds_buenas + uds_rechazadas)::numeric
             / nullif(sum((min_planificados - min_parada) * estuches_min_nominal), 0), 4) as rendimiento,
       round(sum(uds_buenas)::numeric / nullif(sum(uds_buenas + uds_rechazadas), 0), 4) as calidad
from planta.v_oee_orden
group by 1, 2, 3;
