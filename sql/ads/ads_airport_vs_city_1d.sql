-- ADS：业务问题 4（机场订单）—— 各机场与市内订单的规模、收入、里程、等待对比
CREATE TABLE IF NOT EXISTS tlc.ads_airport_vs_city_1d (
    trip_type          STRING   COMMENT '订单类型：机场 / 市内',
    airport_name       STRING   COMMENT '机场名称；市内为 -',
    trip_cnt           BIGINT   COMMENT '完单量',
    trip_share_pct     DOUBLE   COMMENT '占当日全部完单量的百分比',
    revenue_sum        DOUBLE   COMMENT '乘客支付总额合计（车费有效的行程）',
    revenue_share_pct  DOUBLE   COMMENT '占当日全部收入的百分比',
    revenue_p50        DOUBLE   COMMENT '单均乘客支付总额中位数',
    miles_p50          DOUBLE   COMMENT '里程中位数（英里）',
    wait_p50_minutes   DOUBLE   COMMENT '等待时长中位数（分钟）',
    wait_p90_minutes   DOUBLE   COMMENT '等待时长 90 分位数（分钟）',
    dt                 DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'ADS: 业务问题 4 机场订单';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.ads_airport_vs_city_1d PARTITION (dt)
SELECT
    trip_type,
    COALESCE(airport_name, '-')                                                              AS airport_name,
    trip_cnt,
    ROUND(trip_cnt * 100.0 / SUM(trip_cnt) OVER (PARTITION BY dt), 2)                         AS trip_share_pct,
    ROUND(passenger_total_fare_sum, 2)                                                       AS revenue_sum,
    ROUND(passenger_total_fare_sum * 100 / SUM(passenger_total_fare_sum) OVER (PARTITION BY dt), 2) AS revenue_share_pct,
    ROUND(passenger_total_fare_p50, 2)                                                       AS revenue_p50,
    ROUND(miles_p50, 2)                                                                      AS miles_p50,
    ROUND(wait_p50_seconds / 60.0, 1)                                                        AS wait_p50_minutes,
    ROUND(wait_p90_seconds / 60.0, 1)                                                        AS wait_p90_minutes,
    dt
FROM tlc.dws_trip_airport_1d
WHERE dt >= to_date('${month}-01')
  AND dt <  add_months(to_date('${month}-01'), 1)
DISTRIBUTE BY dt;