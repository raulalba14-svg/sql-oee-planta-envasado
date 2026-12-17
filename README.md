# SQL del OEE de una planta de envasado

> **In short:** data model and SQL behind a [live Grafana demo](https://narrowgladiolus364.grafana.net/public-dashboards/a340de4b791641b281b719a4c64baa8b). Five types of packaging machine, each logging in its own format, unified in one PostgreSQL model to calculate OEE and see where time is lost. Includes one week of sample data, so you can run it yourself. All data is fictional.

El modelo de datos y las consultas SQL que hay detrás de la [demo pública en Grafana](https://narrowgladiolus364.grafana.net/public-dashboards/a340de4b791641b281b719a4c64baa8b): tres líneas de envasado en blíster, cinco máquinas por línea y un solo panel para ver dónde se pierde el tiempo.

![SCADA de la demo: disponibilidad de cada máquina y OEE de cada línea](scada-demo.png)

> **Datos ficticios.** La planta, las máquinas y los datos son sintéticos y están creados para esta demo. No tienen relación con ninguna planta real.

## El problema

En una planta real, cada máquina registra a su manera. La blisteadora cuenta blísters cada 5 minutos; la estuchadora, estuches; el control de peso, cada 15 minutos; la serialización escribe en inglés y en hora UTC; y cada fabricante tiene sus propios códigos de alarma.

Con los datos así no se puede calcular un OEE ni comparar líneas. Primero hay que ponerlos en un idioma común.

## Cómo está montado

Dos capas en PostgreSQL:

- **`origen`**: los datos tal como los da cada máquina, sin tocar.
- **`planta`**: un modelo único con maestros (líneas, productos, equipos), catálogos que traducen los códigos de cada máquina y hechos unificados (órdenes, paradas, rechazos, velocidad). Es la capa que leen los paneles.

```mermaid
erDiagram
    lineas ||--o{ equipos : tiene
    lineas ||--o{ ordenes : fabrica
    productos ||--o{ ordenes : es
    lineas ||--o{ formatos : admite
    productos ||--o{ formatos : "velocidad nominal"
    ordenes ||--o{ paradas : sufre
    equipos ||--o{ paradas : causa
    ordenes ||--o{ rechazos : tiene
    equipos ||--o{ rechazos : detecta
    lineas ||--o{ velocidad : registra
```

## Cómo se calcula el OEE

**OEE = Disponibilidad × Rendimiento × Calidad**

| Factor | Cálculo |
|---|---|
| Disponibilidad | (tiempo planificado − paradas) / tiempo planificado |
| Rendimiento | unidades fabricadas / (tiempo en marcha × velocidad nominal del producto) |
| Calidad | unidades buenas / unidades fabricadas |

Dos decisiones que cambian el resultado:

- **Las microparadas (menos de 5 minutos) no restan disponibilidad.** Se notan en el rendimiento, igual que en planta, donde casi nunca se apuntan.
- **El OEE diario se calcula sumando minutos y unidades, no promediando porcentajes.** Un lote corto no pesa lo mismo que uno de un turno entero.

## Archivos

| Archivo | Qué contiene |
|---|---|
| [`sql/01_modelo_origen.sql`](sql/01_modelo_origen.sql) | Tablas de origen: cada máquina con su formato |
| [`sql/02_modelo_planta.sql`](sql/02_modelo_planta.sql) | Modelo unificado: maestros, catálogos y hechos |
| [`sql/03_unificacion.sql`](sql/03_unificacion.sql) | Paso de alarmas a paradas y normalización de la serialización |
| [`sql/04_vistas_oee.sql`](sql/04_vistas_oee.sql) | Vistas de OEE por orden y por día |
| [`sql/05_consultas_grafana.sql`](sql/05_consultas_grafana.sql) | Las consultas reales de cada panel de la demo |
| [`sql/06_datos_ejemplo.sql`](sql/06_datos_ejemplo.sql) | Una semana de datos ficticios: 32 lotes y 1.533 paradas |

La consulta de unificación de alarmas está comprobada contra la tabla de paradas: reproduce los 18.521 registros.

## Pruébalo

Necesitas PostgreSQL y `psql`. En una base de datos vacía:

```bash
createdb demo_oee
psql -d demo_oee -f sql/01_modelo_origen.sql
psql -d demo_oee -f sql/02_modelo_planta.sql
psql -d demo_oee -f sql/04_vistas_oee.sql
psql -d demo_oee -f sql/06_datos_ejemplo.sql
```

Y el OEE de cada línea en esa semana (del 9 al 15 de noviembre):

```sql
select linea,
       round(100 * sum(uds_buenas / estuches_min_nominal) / sum(min_planificados), 1) as oee
from planta.v_oee_orden
group by 1
order by 1;
```

| linea | oee |
|---|---|
| Línea 1 | 68.9 |
| Línea 2 | 52.7 |
| Línea 3 | 59.6 |

Las consultas de `05_consultas_grafana.sql` usan macros de Grafana (`$__timeFilter`). Para lanzarlas desde `psql`, cambia la macro por un filtro de fechas normal.

## Tres historias escondidas en los datos

La demo está pensada para que el panel lleve a conclusiones, no solo a números:

1. **La parada de un minuto que nadie apunta.** Una estuchadora con microparadas que empeoran semana a semana.
2. **Los cambios de formato de la Línea 3.** Una línea que pierde mucho más tiempo en cada cambio que las demás.
3. **No era la máquina, era el aluminio.** Un lote de aluminio que dispara los rechazos de sellado con la temperatura de sellado normal.

## Herramientas

PostgreSQL (Supabase) · Grafana Cloud · Estados de máquina inspirados en PackML (ISA-TR88.00.02)

---

Raúl Alba Cabello · [LinkedIn](https://www.linkedin.com/in/ra%C3%BAl-alba-cabello-17784575/) · [Malt](https://www.malt.com/profile/raulalbacabello)
