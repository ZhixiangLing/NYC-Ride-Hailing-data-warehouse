-- DWS：按"日期 × 平台 × 上车区域 × 时段"汇总的车费指标，服务业务问题 3（平台经济）
-- 只存可加的总和，抽成率在 ADS 层由总和计算，保证可以按任意维度合并
CREATE TABLE IF NOT EXISTS tlc.dws_trip_platform_1d (
    platform_code     STRING   COMMENT '平台牌照编号',
    platform_name     STRING   COMMENT '平台名称',
    pu_location_id    INT      COMMENT '上车区域 ID',
    zone_name         STRING   COMMENT '上车区域名称',
    borough           STRING   COMMENT '所属行政区',
    slot_name         STRING   COMMENT '时段名称',
    is_peak           BOOLEAN  COMMENT '是否高峰',
    trip_cnt          BIGINT   COMMENT '完单量',
    fare_valid_cnt    BIGINT   COMMENT '车费有效的行程数',
    base_fare_sum     DOUBLE   COMMENT '基础车费总额，仅车费有效的行程',
    driver_pay_sum    DOUBLE   COMMENT '司机收入总额，仅车费有效的行程',
    dt                DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'DWS: 平台 × 区域 × 时段 每日车费汇总';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.dws_trip_platform_1d PARTITION (dt)
SELECT
    f.platform_code,
    p.platform_name,
    f.pu_location_id,
    z.zone_name,
    z.borough,
    s.slot_name,
    s.is_peak,
    COUNT(*)                                                           AS trip_cnt,
    SUM(CASE WHEN f.is_fare_valid THEN 1 ELSE 0 END)                   AS fare_valid_cnt,
    SUM(CASE WHEN f.is_fare_valid THEN f.base_passenger_fare ELSE 0 END) AS base_fare_sum,
    SUM(CASE WHEN f.is_fare_valid THEN f.driver_pay ELSE 0 END)        AS driver_pay_sum,
    f.dt
FROM tlc.dwd_trip_detail f
JOIN tlc.dim_platform  p ON f.platform_code  = p.platform_code
JOIN tlc.dim_zone      z ON f.pu_location_id = z.location_id
JOIN tlc.dim_time_slot s ON f.pickup_hour    = s.hour
WHERE f.dt >= to_date('${month}-01')
  AND f.dt <  add_months(to_date('${month}-01'), 1)
GROUP BY f.dt, f.platform_code, p.platform_name, f.pu_location_id, z.zone_name, z.borough, s.slot_name, s.is_peak
DISTRIBUTE BY dt;