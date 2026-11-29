-- DWS：按"日期 × 上车区域 × 时段"汇总的行程指标，服务业务问题 1（供需）和 2（服务体验）
CREATE TABLE IF NOT EXISTS tlc.dws_trip_zone_slot_1d (
    pu_location_id    INT      COMMENT '上车区域 ID',
    zone_name         STRING   COMMENT '上车区域名称',
    borough           STRING   COMMENT '所属行政区',
    zone_category     STRING   COMMENT '区域类别',
    slot_name         STRING   COMMENT '时段名称',
    is_peak           BOOLEAN  COMMENT '是否高峰',
    trip_cnt          BIGINT   COMMENT '完单量',
    wait_valid_cnt    BIGINT   COMMENT '等待时长有效的行程数',
    wait_p50_seconds  BIGINT   COMMENT '等待时长中位数（秒），仅有效行程',
    wait_p90_seconds  BIGINT   COMMENT '等待时长 90 分位数（秒），仅有效行程',
    dt                DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'DWS: 区域 × 时段 每日行程汇总';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.dws_trip_zone_slot_1d PARTITION (dt)
SELECT
    f.pu_location_id,
    z.zone_name,
    z.borough,
    z.zone_category,
    s.slot_name,
    s.is_peak,
    COUNT(*)                                                                       AS trip_cnt,
    SUM(CASE WHEN f.is_wait_time_valid THEN 1 ELSE 0 END)                          AS wait_valid_cnt,
    percentile_approx(CASE WHEN f.is_wait_time_valid THEN f.wait_seconds END, 0.5) AS wait_p50_seconds,
    percentile_approx(CASE WHEN f.is_wait_time_valid THEN f.wait_seconds END, 0.9) AS wait_p90_seconds,
    f.dt
FROM tlc.dwd_trip_detail f
JOIN tlc.dim_zone      z ON f.pu_location_id = z.location_id
JOIN tlc.dim_time_slot s ON f.pickup_hour    = s.hour
WHERE f.dt >= to_date('${month}-01')
  AND f.dt <  add_months(to_date('${month}-01'), 1)
GROUP BY f.dt, f.pu_location_id, z.zone_name, z.borough, z.zone_category, s.slot_name, s.is_peak
DISTRIBUTE BY dt;