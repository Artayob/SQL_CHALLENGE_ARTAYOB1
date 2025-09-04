-- ===========================================
-- PHASE 4: STATISTICAL ANALYSIS
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB
-- 1. Descriptive Stats
SELECT 
    AVG(Booking_Value) AS MeanVal,
    STDEV(Booking_Value) AS StdDevVal
FROM bookings_dedup;

-- Median
WITH Ordered AS (
    SELECT Booking_Value,
           ROW_NUMBER() OVER(ORDER BY Booking_Value) AS rn,
           COUNT(*) OVER() AS total_rows
    FROM bookings_dedup
)
SELECT AVG(Booking_Value) AS MedianVal
FROM Ordered
WHERE rn IN (total_rows/2, total_rows/2 + 1);

-- 2. Outlier Detection (IQR)
WITH Quartiles AS (
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q3
    FROM bookings_dedup
)
SELECT TOP 20 Booking_ID, Route, Booking_Value
FROM bookings_dedup, Quartiles
WHERE Booking_Value > Q3 + 1.5 * (Q3 - Q1)
ORDER BY Booking_Value DESC;