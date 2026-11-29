-- ADS：业务问题 3（平台经济）—— 各平台全天及分时段的抽成率
CREATE TABLE IF NOT EXISTS tlc.ads_platform_take_rate_1d (
    platform_name     STRING   COMMENT '平台名称',
    slot_name         STRING   COMMENT '时段名称；"全天"表示当日合计',
    trip_cnt          BIGINT   COMMENT '完单量',
    fare_valid_cnt    BIGINT   COMMENT '车费有效的行程数',
    base_fare_sum     DOUBLE   COMMENT '基础车费总额（车费有效的行程）',
    driver_pay_sum    DOUBLE   COMMENT '司机收入总额（车费有效的行程）',
    platform_revenue  DOUBLE   COMMENT '平台收入 = 基础车费总额 - 司机收入总额',
    take_rate_pct     DOUBLE   COMMENT '抽成率（%）= 平台收入 / 基础车费总额',
    dt                DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'ADS: 业务问题 3 平台经济';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.ads_platform_take_rate_1d PARTITION (dt)
SELECT
    platform_name,
    CASE WHEN grouping(slot_name) = 1 THEN '全天' ELSE slot_name END       AS slot_name,
    SUM(trip_cnt)                                                          AS trip_cnt,
    SUM(fare_valid_cnt)                                                    AS fare_valid_cnt,
    ROUND(SUM(base_fare_sum), 2)                                           AS base_fare_sum,
    ROUND(SUM(driver_pay_sum), 2)                                          AS driver_pay_sum,
    ROUND(SUM(base_fare_sum) - SUM(driver_pay_sum), 2)                     AS platform_revenue,
    ROUND((SUM(base_fare_sum) - SUM(driver_pay_sum)) * 100 / SUM(base_fare_sum), 2) AS take_rate_pct,
    dt
FROM tlc.dws_trip_platform_1d
WHERE dt >= to_date('${month}-01')
  AND dt <  add_months(to_date('${month}-01'), 1)
GROUP BY GROUPING SETS (
    (dt, platform_name),
    (dt, platform_name, slot_name)
)
DISTRIBUTE BY dt;