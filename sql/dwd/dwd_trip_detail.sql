-- DWD 层：行程明细事实表
-- 粒度：一行 = 一次完成的网约车行程；按上车日期分区
-- 处理原则：行程真实发生就保留；字段不可用时用有效性标记标明，不删除行程
CREATE TABLE IF NOT EXISTS tlc.dwd_trip_detail (
    -- 主键和关联维度的字段
    trip_id               STRING         COMMENT '行程 ID（主键），由全部原始字段拼接后计算 SHA-256 生成',
    pickup_hour           INT            COMMENT '上车小时 0-23，关联 dim_time_slot.hour',
    pu_location_id        INT            COMMENT '上车区域 ID，关联 dim_zone.location_id',
    do_location_id        INT            COMMENT '下车区域 ID，关联 dim_zone.location_id',
    platform_code         STRING         COMMENT '平台牌照编号，关联 dim_platform.platform_code',

    -- 时间点（纽约当地时间）
    request_datetime      TIMESTAMP_NTZ  COMMENT '叫车时间（Uber 预约订单为预约上车时间）',
    on_scene_datetime     TIMESTAMP_NTZ  COMMENT '司机到达时间（Lyft 几乎不上报，不参与指标计算）',
    pickup_datetime       TIMESTAMP_NTZ  COMMENT '上车时间',
    dropoff_datetime      TIMESTAMP_NTZ  COMMENT '下车时间',

    -- 时长和里程
    wait_seconds          BIGINT         COMMENT '乘客等待时长（秒）= 上车时间 - 叫车时间',
    trip_seconds          BIGINT         COMMENT '行程时长（秒），来自 trip_time',
    trip_miles            DOUBLE         COMMENT '行程里程（英里）',

    -- 金额
    base_passenger_fare   DOUBLE         COMMENT '基础车费（由平台和司机分配）',
    tolls                 DOUBLE         COMMENT '过路费（代收代付）',
    bcf                   DOUBLE         COMMENT '黑车基金',
    sales_tax             DOUBLE         COMMENT '纽约州销售税',
    congestion_surcharge  DOUBLE         COMMENT '拥堵附加费',
    airport_fee           DOUBLE         COMMENT '机场费',
    cbd_congestion_fee    DOUBLE         COMMENT '中心商务区拥堵费（2025-01-05 起收取，此前按 0 处理）',
    tips                  DOUBLE         COMMENT '小费（全部归司机）',
    passenger_total_fare  DOUBLE         COMMENT '乘客支付总额 = 以上八项之和',
    driver_pay            DOUBLE         COMMENT '司机收入（不含过路费和小费，已扣除平台佣金）',

    -- 服务标记
    is_shared_request     BOOLEAN        COMMENT '乘客是否请求拼车',
    is_shared_match       BOOLEAN        COMMENT '是否拼车成功',
    is_wav_request        BOOLEAN        COMMENT '是否请求无障碍车辆',
    is_wav_match          BOOLEAN        COMMENT '是否由无障碍车辆完成',
    is_access_a_ride      BOOLEAN        COMMENT '是否为 Access-A-Ride 行程',

    -- 数据有效性标记（规则来自数据探查）
    is_wait_time_valid    BOOLEAN        COMMENT '等待时长是否有效：上车晚于叫车，且不是叫车时间秒数为 0 的 Uber 行程',
    is_fare_valid         BOOLEAN        COMMENT '车费是否有效：基础车费 > 0 且司机收入 > 0',
    is_trip_time_valid    BOOLEAN        COMMENT '行程时长是否有效：trip_time > 0 且与下车减上车相差不超过 60 秒',

    -- 分区字段
    dt                    DATE           COMMENT '上车日期（分区字段），关联 dim_date.date'
)
USING PARQUET
PARTITIONED BY (dt)
COMMENT 'DWD: 行程明细事实表';


-- ============================================================
-- ETL：从 ODS 加工一个月的数据，写入 DWD
-- 执行方式：spark-sql --hivevar month=2024-12 -f /sql/dwd/dwd_trip_detail.sql
-- ============================================================

-- 只覆盖本次写入涉及的分区，不影响其他日期已有的数据
SET spark.sql.sources.partitionOverwriteMode = dynamic;

INSERT OVERWRITE TABLE tlc.dwd_trip_detail PARTITION (dt)
SELECT
    -- 主键和关联维度的字段
    sha2(to_json(struct(o.*)), 256)                        AS trip_id,
    hour(pickup_datetime)                                  AS pickup_hour,
    PULocationID                                           AS pu_location_id,
    DOLocationID                                           AS do_location_id,
    hvfhs_license_num                                      AS platform_code,

    -- 时间点
    request_datetime,
    on_scene_datetime,
    pickup_datetime,
    dropoff_datetime,

    -- 时长和里程
    timestampdiff(SECOND, request_datetime, pickup_datetime) AS wait_seconds,
    trip_time                                              AS trip_seconds,
    trip_miles,

    -- 金额
    base_passenger_fare,
    tolls,
    bcf,
    sales_tax,
    congestion_surcharge,
    airport_fee,
    COALESCE(cbd_congestion_fee, 0)                        AS cbd_congestion_fee,
    tips,
    base_passenger_fare + tolls + bcf + sales_tax
      + congestion_surcharge + airport_fee
      + COALESCE(cbd_congestion_fee, 0) + tips             AS passenger_total_fare,
    driver_pay,

    -- 服务标记：原始的 Y / N 转成布尔值
    shared_request_flag = 'Y'                              AS is_shared_request,
    shared_match_flag   = 'Y'                              AS is_shared_match,
    wav_request_flag    = 'Y'                              AS is_wav_request,
    wav_match_flag      = 'Y'                              AS is_wav_match,
    access_a_ride_flag  = 'Y'                              AS is_access_a_ride,

    -- 数据有效性标记
    COALESCE(
        pickup_datetime > request_datetime
        AND NOT (hvfhs_license_num = 'HV0003' AND second(request_datetime) = 0),
        false)                                             AS is_wait_time_valid,
    COALESCE(
        base_passenger_fare > 0 AND driver_pay > 0,
        false)                                             AS is_fare_valid,
    COALESCE(
        trip_time > 0
        AND ABS(timestampdiff(SECOND, pickup_datetime, dropoff_datetime) - trip_time) <= 60,
        false)                                             AS is_trip_time_valid,

    -- 分区字段，必须放在最后
    to_date(pickup_datetime)                               AS dt
FROM (
    -- 读取 ODS 的一个月份，并对完全相同的行去重
    SELECT DISTINCT * FROM tlc.ods_hvfhv_trip WHERE month = '${month}'
) o
-- 让同一天的数据由同一个任务写出，避免产生大量小文件
DISTRIBUTE BY dt;