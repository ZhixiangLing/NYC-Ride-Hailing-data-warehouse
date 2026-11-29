-- ADS：业务问题 1（供需）—— 区域 × 时段的完单量、每小时完单量及当日繁忙排名
CREATE TABLE IF NOT EXISTS tlc.ads_supply_demand_1d (
    pu_location_id   INT      COMMENT '上车区域 ID',
    zone_name        STRING   COMMENT '上车区域名称',
    borough          STRING   COMMENT '所属行政区',
    zone_category    STRING   COMMENT '区域类别',
    slot_name        STRING   COMMENT '时段名称',
    is_peak          BOOLEAN  COMMENT '是否高峰',
    slot_hours       INT      COMMENT '该时段包含的小时数',
    trip_cnt         BIGINT   COMMENT '完单量',
    trips_per_hour   DOUBLE   COMMENT '每小时完单量 = 完单量 / 时段小时数',
    trip_share_pct   DOUBLE   COMMENT '占当日全部完单量的百分比',
    busy_rank        INT      COMMENT '当日繁忙排名（按每小时完单量，1 为最繁忙）',
    dt               DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'ADS: 业务问题 1 供需';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.ads_supply_demand_1d PARTITION (dt)
SELECT
    d.pu_location_id,
    d.zone_name,
    d.borough,
    d.zone_category,
    d.slot_name,
    d.is_peak,
    h.slot_hours,
    d.trip_cnt,
    ROUND(d.trip_cnt / h.slot_hours, 1)                                       AS trips_per_hour,
    ROUND(d.trip_cnt * 100.0 / SUM(d.trip_cnt) OVER (PARTITION BY d.dt), 4)   AS trip_share_pct,
    RANK() OVER (PARTITION BY d.dt ORDER BY d.trip_cnt / h.slot_hours DESC)   AS busy_rank,
    d.dt
FROM tlc.dws_trip_zone_slot_1d d
JOIN (
    SELECT slot_name, COUNT(*) AS slot_hours FROM tlc.dim_time_slot GROUP BY slot_name
) h ON d.slot_name = h.slot_name
WHERE d.dt >= to_date('${month}-01')
  AND d.dt <  add_months(to_date('${month}-01'), 1)
DISTRIBUTE BY dt;