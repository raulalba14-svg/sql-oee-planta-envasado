-- =====================================================================
-- 01 · Capa de origen: cada máquina registra a su manera
-- ---------------------------------------------------------------------
-- Así llegan los datos en una planta real: cada fabricante usa su
-- frecuencia, sus nombres de columna y hasta su idioma y zona horaria.
-- Esta capa se guarda tal cual, sin tocar.
-- =====================================================================

create schema if not exists origen;

-- Blisteadora: un registro cada 5 minutos, contadores en blísters
create table origen.blisteadora (
  fecha_hora          timestamptz not null,
  maquina             text not null,
  lote                text,
  estado              smallint,        -- estado PackML
  ciclos_min          numeric(5,1),
  temp_formado_c      numeric(5,1),
  temp_sellado_c      numeric(5,1),
  presion_sellado_bar numeric(4,2),
  blisters_total      integer,
  rech_alveolo_vacio  integer,
  rech_sellado        integer,
  constraint blisteadora_pkey primary key (maquina, fecha_hora)
);

-- Estuchadora: cada 5 minutos, contadores en estuches
create table origen.estuchadora (
  fecha_hora     timestamptz not null,
  maquina        text not null,
  lote           text,
  estado         smallint,
  estuches_min   numeric(6,1),
  estuches_total integer,
  sin_prospecto  integer,
  constraint estuchadora_pkey primary key (maquina, fecha_hora)
);

-- Serialización y visión: en inglés y con la hora en UTC
create table origen.serializacion (
  ts_utc       timestamp not null,
  device       text not null,
  batch        text,
  state        smallint,
  codes_read   integer,
  codes_failed integer,
  retries      integer,
  constraint serializacion_pkey primary key (device, ts_utc)
);

-- Control de peso: cada 15 minutos
create table origen.control_peso (
  fecha_hora     timestamptz not null,
  maquina        text not null,
  lote           text,
  peso_nominal_g numeric(6,2),
  peso_medio_g   numeric(6,2),
  desviacion_g   numeric(5,3),
  pesados        integer,
  rechazados     integer,
  constraint control_peso_pkey primary key (maquina, fecha_hora)
);

-- Encajadora: cada 5 minutos, en cajas
create table origen.encajadora (
  fecha_hora        timestamptz not null,
  maquina           text not null,
  lote              text,
  estado            smallint,
  cajas             numeric(7,2),
  estuches_por_caja integer,
  constraint encajadora_pkey primary key (maquina, fecha_hora)
);

-- Alarmas: cada máquina con su propio código, sin traducir
create table origen.alarmas (
  id      integer not null,
  maquina text,
  lote    text,
  codigo  text,
  inicio  timestamptz,
  fin     timestamptz,
  constraint alarmas_pkey primary key (id)
);
