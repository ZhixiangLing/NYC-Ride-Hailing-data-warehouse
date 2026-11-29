-- ADS：业务问题 2（服务体验）—— 区域 × 时段的等待时长及当日排名
CREATE TABLE IF NOT EXISTS tlc.ads_wait_time_1d (
    pu_location_id    INT      COMMENT '上车区域 ID',
    zone_name         STRING   COMMENT '上车区域名称',
    borough           STRING   COMMENT '所属行政区',
    zone_category     STRING   COMMENT '区域类别',
    slot_name         STRING   COMMENT '时段名称',
    is_peak           BOOLEAN  COMMENT '是否高峰',
    wait_valid_cnt    BIGINT   COMMENT '等待时长有效的行程数（样本量）',
    wait_p50_minutes  DOUBLE   COMMENT '等待时长中位数（分钟）',
    wait_p90_minutes  DOUBLE   COMMENT '等待时长 90 分位数（分钟）',
    is_rankable       BOOLEAN  COMMENT '样本量 >= 30 才参与排名',
    wait_rank         INT      COMMENT '当日等待排名（按中位数，1 为等待最久）；样本不足为空',
    dt                DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'ADS: 业务问题 2 服务体验';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.ads_wait_time_1d PARTITION (dt)
SELECT
    pu_location_id,
    zone_name,
    borough,
    zone_category,
    slot_name,
    is_peak,
    wait_valid_cnt,
    ROUND(wait_p50_seconds / 60.0, 1)  AS wait_p50_minutes,
    ROUND(wait_p90_seconds / 60.0, 1)  AS wait_p90_minutes,
    wait_valid_cnt >= 30               AS is_rankable,
    CASE WHEN wait_valid_cnt >= 30 THEN
        RANK() OVER (PARTITION BY dt, wait_valid_cnt >= 30 ORDER BY wait_p50_seconds DESC)
    END                                AS wait_rank,
    dt
FROM tlc.dws_trip_zone_slot_1d
WHERE dt >= to_date('${month}-01')
  AND dt <  add_months(to_date('${month}-01'), 1)
DISTRIBUTE BY dt;