-- =====================================================================
-- 02 · Capa de planta: un solo modelo para todas las máquinas
-- ---------------------------------------------------------------------
-- Maestros (líneas, productos, equipos), catálogos para traducir los
-- códigos de cada máquina, y hechos unificados (órdenes, paradas,
-- rechazos, velocidad). Es la capa que leen los paneles de Grafana.
-- =====================================================================

create schema if not exists planta;

-- Maestros -------------------------------------------------------------

create table planta.lineas (
  id               smallint not null,
  nombre           text,
  anio_instalacion integer,
  turnos           text,
  max_blisters_min integer,
  max_estuches_min integer,
  constraint lineas_pkey primary key (id)
);

create table planta.productos (
  id                      smallint not null,
  nombre                  text,
  comprimidos_por_blister integer,
  blisters_por_estuche    integer,
  peso_estuche_g          numeric(6,2),
  constraint productos_pkey primary key (id)
);

-- Velocidad nominal de cada producto en cada línea (base del rendimiento)
create table planta.formatos (
  linea_id             smallint not null,
  producto_id          smallint not null,
  estuches_min_nominal numeric,
  blisters_min_nominal numeric,
  constraint formatos_pkey primary key (linea_id, producto_id),
  constraint formatos_linea_id_fkey foreign key (linea_id) references planta.lineas(id),
  constraint formatos_producto_id_fkey foreign key (producto_id) references planta.productos(id)
);

create table planta.equipos (
  id       integer not null,
  linea_id smallint,
  posicion smallint,   -- orden en la línea: blisteadora → encajadora
  codigo   text,       -- BLI-01, EST-01, SER-01, PES-01, ENC-01...
  tipo     text,
  nombre   text,
  constraint equipos_pkey primary key (id),
  constraint equipos_codigo_key unique (codigo),
  constraint equipos_linea_id_fkey foreign key (linea_id) references planta.lineas(id)
);

-- Catálogos --------------------------------------------------------------

-- Estados inspirados en PackML (ISA-TR88.00.02)
create table planta.estados_packml (
  estado        smallint not null,
  nombre_packml text,
  significado   text,
  constraint estados_packml_pkey primary key (estado)
);

-- Traduce el código de alarma de cada tipo de máquina a una causa común
create table planta.catalogo_alarmas (
  tipo_equipo text not null,
  codigo      text not null,
  familia     text,   -- Fallo, Falta de material, Cambio de lote, Cambio de formato
  causa       text,
  constraint catalogo_alarmas_pkey primary key (tipo_equipo, codigo)
);

-- Hechos -----------------------------------------------------------------

-- Un lote por orden de fabricación
create table planta.ordenes (
  id                 integer not null,
  lote               text,
  linea_id           smallint,
  producto_id        smallint,
  inicio             timestamptz,
  fin                timestamptz,
  min_planificados   numeric,
  uds_planificadas   integer,
  uds_buenas         integer,
  uds_rechazadas     integer,
  proveedor_aluminio text,
  lote_aluminio      text,
  constraint ordenes_pkey primary key (id),
  constraint ordenes_lote_key unique (lote),
  constraint ordenes_linea_id_fkey foreign key (linea_id) references planta.lineas(id),
  constraint ordenes_producto_id_fkey foreign key (producto_id) references planta.productos(id)
);

-- Paradas unificadas (se calculan desde origen.alarmas: ver 03)
create table planta.paradas (
  id        integer not null,
  linea_id  smallint,
  equipo_id integer,   -- null en los cambios de lote y formato: para la línea entera
  orden_id  integer,
  inicio    timestamptz,
  fin       timestamptz,
  tipo      text,      -- Avería · Microparada (< 5 min) · Falta de material · Cambio de lote · Cambio de formato
  causa     text,
  constraint paradas_pkey primary key (id),
  constraint paradas_linea_id_fkey foreign key (linea_id) references planta.lineas(id),
  constraint paradas_equipo_id_fkey foreign key (equipo_id) references planta.equipos(id),
  constraint paradas_orden_id_fkey foreign key (orden_id) references planta.ordenes(id)
);

-- Rechazos por orden, equipo y motivo, en estuches equivalentes
create table planta.rechazos (
  id        integer not null,
  orden_id  integer,
  equipo_id integer,
  motivo    text,
  unidades  integer,
  constraint rechazos_pkey primary key (id),
  constraint rechazos_orden_id_fkey foreign key (orden_id) references planta.ordenes(id),
  constraint rechazos_equipo_id_fkey foreign key (equipo_id) references planta.equipos(id)
);

-- Estuches/min de cada línea cada 5 minutos (0 = parada)
create table planta.velocidad (
  ts           timestamptz not null,
  linea_id     smallint not null,
  estuches_min numeric,
  constraint velocidad_pkey primary key (linea_id, ts),
  constraint velocidad_linea_id_fkey foreign key (linea_id) references planta.lineas(id)
);
