-- DWS：按"日期 × 订单类型 × 机场"汇总，服务业务问题 4（机场订单）
-- 机场订单定义：上车区域或下车区域任一端为机场
CREATE TABLE IF NOT EXISTS tlc.dws_trip_airport_1d (
    trip_type                  STRING   COMMENT '订单类型：机场 / 市内',
    airport_name               STRING   COMMENT '机场名称；市内订单为空',
    trip_cnt                   BIGINT   COMMENT '完单量',
    miles_p50                  DOUBLE   COMMENT '里程中位数（英里）',
    fare_valid_cnt             BIGINT   COMMENT '车费有效的行程数',
    passenger_total_fare_sum   DOUBLE   COMMENT '乘客支付总额合计，仅车费有效的行程',
    passenger_total_fare_p50   DOUBLE   COMMENT '单均乘客支付总额中位数，仅车费有效的行程',
    wait_valid_cnt             BIGINT   COMMENT '等待时长有效的行程数',
    wait_p50_seconds           BIGINT   COMMENT '等待时长中位数（秒），仅有效行程',
    wait_p90_seconds           BIGINT   COMMENT '等待时长 90 分位数（秒），仅有效行程',
    dt                         DATE     COMMENT '上车日期（分区字段）'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'DWS: 机场 / 市内订单 每日汇总';

SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.dws_trip_airport_1d PARTITION (dt)
SELECT
    trip_type,
    airport_name,
    COUNT(*)                                                                               AS trip_cnt,
    percentile_approx(trip_miles, 0.5)                                                     AS miles_p50,
    SUM(CASE WHEN is_fare_valid THEN 1 ELSE 0 END)                                         AS fare_valid_cnt,
    SUM(CASE WHEN is_fare_valid THEN passenger_total_fare ELSE 0 END)                      AS passenger_total_fare_sum,
    percentile_approx(CASE WHEN is_fare_valid THEN passenger_total_fare END, 0.5)          AS passenger_total_fare_p50,
    SUM(CASE WHEN is_wait_time_valid THEN 1 ELSE 0 END)                                    AS wait_valid_cnt,
    percentile_approx(CASE WHEN is_wait_time_valid THEN wait_seconds END, 0.5)             AS wait_p50_seconds,
    percentile_approx(CASE WHEN is_wait_time_valid THEN wait_seconds END, 0.9)             AS wait_p90_seconds,
    dt
FROM (
    SELECT
        f.*,
        CASE WHEN pz.is_airport OR dz.is_airport THEN '机场' ELSE '市内' END        AS trip_type,
        CASE WHEN pz.is_airport THEN pz.zone_name
             WHEN dz.is_airport THEN dz.zone_name END                              AS airport_name
    FROM tlc.dwd_trip_detail f
    JOIN tlc.dim_zone pz ON f.pu_location_id = pz.location_id   -- 作为"上车区域"
    JOIN tlc.dim_zone dz ON f.do_location_id = dz.location_id   -- 作为"下车区域"
    WHERE f.dt >= to_date('${month}-01')
      AND f.dt <  add_months(to_date('${month}-01'), 1)
) t
GROUP BY dt, trip_type, airport_name
DISTRIBUTE BY dt;