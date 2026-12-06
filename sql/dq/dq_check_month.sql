-- 数据质量检查：核对一个月的数据在各层是否完整、一致
-- 执行方式：spark-sql --hivevar month=2024-12 -f /sql/dq/dq_check_month.sql
SELECT assert_true( COUNT(*) > 0, '[DWD]${month}未检查到数据') 
FROM tlc.dwd_trip_detail
WHERE dt >= to_date('${month}-01') 
    AND dt < add_months(to_date('${month}-01'), 1);


SELECT assert_true(
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1))
    =
    (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM tlc.ods_hvfhv_trip WHERE month = '${month}') t),
    '[DWD] ${month} 行数与ODS不一致');


SELECT assert_true(
    (SELECT SUM(trip_cnt) FROM tlc.dws_trip_zone_slot_1d WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1))
    =
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)),
    '[DWS] ${month} zone_slot 完单量与DWD不一致');
    
SELECT assert_true(
    (SELECT SUM(trip_cnt) FROM tlc.dws_trip_platform_1d WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1))
    =
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)),
    '[DWS] ${month} platform 完单量与DWD不一致');
    

SELECT assert_true(
    (SELECT SUM(trip_cnt) FROM tlc.dws_trip_airport_1d WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1))
    =
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)),
    '[DWS] ${month} airport 完单量与DWD不一致');
    
SELECT assert_true(
    (SELECT SUM(trip_cnt) FROM tlc.ads_supply_demand_1d WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1))
    =
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)),
    '[ADS] ${month} supply_demand 完单量与DWD不一致');
    
SELECT assert_true(
    (SELECT SUM(trip_cnt) FROM tlc.ads_platform_take_rate_1d WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)
    AND slot_name = '全天')
    =
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)),
    '[ADS] ${month} take_rate 完单量与DWD不一致');
    
SELECT assert_true(
    (SELECT SUM(trip_cnt) FROM tlc.ads_airport_vs_city_1d WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1))
    =
    (SELECT COUNT(*) FROM tlc.dwd_trip_detail WHERE dt >= to_date('${month}-01')
    AND dt < add_months(to_date('${month}-01'), 1)),
    '[ADS] ${month} airport_vs_city 完单量与DWD不一致');
    
