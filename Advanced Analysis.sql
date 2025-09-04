-- ===========================================
-- PHASE 5: ADVANCED ANALYSIS
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB;
GO

-- 1. Completion Rate by Vehicle Type
WITH StatusCount AS (
    SELECT Vehicle_Type,
           SUM(CASE WHEN Booking_Status='Completed' THEN 1 ELSE 0 END) AS Completed,
           SUM(CASE WHEN Booking_Status='Cancelled' THEN 1 ELSE 0 END) AS Cancelled,
           SUM(CASE WHEN Booking_Status='Incomplete' THEN 1 ELSE 0 END) AS Incomplete
    FROM bookings_dedup
    GROUP BY Vehicle_Type
)
SELECT Vehicle_Type,
       CAST(Completed AS FLOAT) / NULLIF((Completed+Cancelled+Incomplete),0) AS Completion_Rate
FROM StatusCount
ORDER BY Completion_Rate DESC;

-- 2. Top 10 Routes by Booking Value
SELECT TOP 10 
       Route,
       SUM(Booking_Value) AS TotalVal,
       AVG(Booking_Value) AS AvgVal,
       COUNT(*) AS RideCount
FROM bookings_dedup
GROUP BY Route
ORDER BY TotalVal DESC;

-- 3. Top 5 Cancel Reasons
WITH CancelCounts AS (
    SELECT COALESCE(NULLIF(Reason_for_cancelling_by_Customer,''),'Unspecified') AS Cancel_Reason,
           COUNT(*) AS Cancel_Count
    FROM bookings_dedup
    WHERE Booking_Status='Cancelled'
    GROUP BY COALESCE(NULLIF(Reason_for_cancelling_by_Customer,''),'Unspecified')
)
SELECT TOP 5 
       Cancel_Reason,
       Cancel_Count,
       100.0 * Cancel_Count / SUM(Cancel_Count) OVER() AS Percentage
FROM CancelCounts
ORDER BY Cancel_Count DESC;

-- 4. Service Levels by Hour of Day
SELECT TOP 4 
       Hour_Of_Day,
       COUNT(*) AS RideCount,
       AVG(Avg_VTAT) AS Avg_VTAT,
       AVG(Avg_CTAT) AS Avg_CTAT
FROM bookings_dedup
GROUP BY Hour_Of_Day
ORDER BY RideCount DESC;

-- 5. Customer Cohorts and Churn
WITH FirstBooking AS (
    SELECT Customer_ID,
           CONVERT(CHAR(7), MIN(pickup_ts), 120) AS CohortMonth
    FROM bookings_dedup
    GROUP BY Customer_ID
)
SELECT CohortMonth,
       COUNT(*) AS CohortSize
FROM FirstBooking
GROUP BY CohortMonth
ORDER BY CohortMonth;

-- Churned Customers (2023 only, not in 2024)
SELECT Customer_ID
FROM bookings_dedup
WHERE YEAR(pickup_ts) = 2023
EXCEPT
SELECT Customer_ID
FROM bookings_dedup
WHERE YEAR(pickup_ts) = 2024;
