USE SQL_CHALLENGE_ARTAYOB;

-- ===========================================
-- PHASE 1: DATA COLLECTION
-- ===========================================

-- 1. Create Staging Table (all text)
IF OBJECT_ID('bookings_stage', 'U') IS NOT NULL DROP TABLE bookings_stage;
CREATE TABLE bookings_stage (
    [Date] VARCHAR(20),
    [Time] VARCHAR(20),
    Booking_ID VARCHAR(50),
    Booking_Status VARCHAR(50),
    Customer_ID VARCHAR(50),
    Vehicle_Type VARCHAR(50),
    Pickup_Location VARCHAR(100),
    Drop_Location VARCHAR(100),
    Avg_VTAT VARCHAR(50),
    Avg_CTAT VARCHAR(50),
    Cancelled_Rides_by_Customer VARCHAR(50),
    Reason_for_cancelling_by_Customer VARCHAR(255),
    Cancelled_Rides_by_Driver VARCHAR(50),
    Driver_Cancellation_Reason VARCHAR(255),
    Incomplete_Rides VARCHAR(50),
    Incomplete_Rides_Reason VARCHAR(255),
    Booking_Value VARCHAR(50),
    Ride_Distance VARCHAR(50),
    Driver_Ratings VARCHAR(50),
    Customer_Rating VARCHAR(50),
    Payment_Method VARCHAR(50)
);

-- 2. Load CSV into Staging Table
BULK INSERT bookings_stage
FROM 'C:\Users\sakit\Desktop\Sql Assignment Artayob\NCR_Ride_bookings.csv'
WITH (
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    TABLOCK
);

-- 3. Create Final Typed Table with Safe CAST
IF OBJECT_ID('bookings_raw', 'U') IS NOT NULL DROP TABLE bookings_raw;
SELECT
    TRY_CAST([Date] AS DATE) AS [Date],
    TRY_CAST([Time] AS TIME) AS [Time],
    Booking_ID,
    Booking_Status,
    Customer_ID,
    Vehicle_Type,
    Pickup_Location,
    Drop_Location,
    TRY_CAST(Avg_VTAT AS FLOAT) AS Avg_VTAT,
    TRY_CAST(Avg_CTAT AS FLOAT) AS Avg_CTAT,
    TRY_CAST(Cancelled_Rides_by_Customer AS INT) AS Cancelled_Rides_by_Customer,
    Reason_for_cancelling_by_Customer,
    TRY_CAST(Cancelled_Rides_by_Driver AS INT) AS Cancelled_Rides_by_Driver,
    Driver_Cancellation_Reason,
    TRY_CAST(Incomplete_Rides AS INT) AS Incomplete_Rides,
    Incomplete_Rides_Reason,
    TRY_CAST(Booking_Value AS FLOAT) AS Booking_Value,
    TRY_CAST(Ride_Distance AS FLOAT) AS Ride_Distance,
    TRY_CAST(Driver_Ratings AS FLOAT) AS Driver_Ratings,
    TRY_CAST(Customer_Rating AS FLOAT) AS Customer_Rating,
    Payment_Method
INTO bookings_raw
FROM bookings_stage;

-- 4. Missing Value Percentage per Column (Dynamic SQL)
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql = @sql + '
SELECT ''' + COLUMN_NAME + ''' AS ColumnName,
       100.0 * SUM(CASE WHEN [' + COLUMN_NAME + '] IS NULL THEN 1 ELSE 0 END) / COUNT(*) AS Missing_Percent
FROM bookings_raw
UNION ALL'
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'bookings_raw';

SET @sql = LEFT(@sql, LEN(@sql) - 10); -- Remove last UNION ALL
EXEC sp_executesql @sql;

-- 5. Create Cleaned Table
IF OBJECT_ID('bookings_clean', 'U') IS NOT NULL DROP TABLE bookings_clean;
SELECT *
INTO bookings_clean
FROM bookings_raw
WHERE Booking_ID IS NOT NULL
  AND Booking_Status IS NOT NULL
  AND Booking_Value IS NOT NULL;

-- Count Before and After Cleaning
SELECT COUNT(*) AS RowCount_Before FROM bookings_raw;
SELECT COUNT(*) AS RowCount_After FROM bookings_clean;

-- ===========================================
-- PHASE 2: DATA PREPARATION
-- ===========================================

-- 1. Remove Duplicates (Keep Earliest)
IF OBJECT_ID('bookings_dedup', 'U') IS NOT NULL DROP TABLE bookings_dedup;
WITH Ranked AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY Booking_ID
            ORDER BY [Date], [Time]
        ) AS rn
    FROM bookings_clean
)
SELECT *
INTO bookings_dedup
FROM Ranked
WHERE rn = 1;

-- 2. Feature Engineering
-- Ensure the columns exist first
ALTER TABLE bookings_dedup
ADD pickup_ts DATETIME,
    Day_Of_Week VARCHAR(20),
    Hour_Of_Day INT,
    Route VARCHAR(255),
    Payment_Method_Norm VARCHAR(50);

-- Then populate them
UPDATE bookings_dedup
SET pickup_ts = CAST([Date] AS DATETIME) + CAST([Time] AS DATETIME),
    Day_Of_Week = DATENAME(WEEKDAY, [Date]),
    Hour_Of_Day = DATEPART(HOUR, [Time]),
    Route = Pickup_Location + ' -> ' + Drop_Location,
    Payment_Method_Norm = UPPER(LTRIM(RTRIM(Payment_Method)));

-- ===========================================
-- PHASE 3: DATA EXPLORATION
-- ===========================================

-- 1. Fare Distribution
SELECT
    CASE 
        WHEN Booking_Value < 100 THEN '<100'
        WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
        WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
        ELSE '>=300'
    END AS Fare_Bucket,
    COUNT(*) AS Ride_Count,
    100.0 * COUNT(*) / (SELECT COUNT(*) FROM bookings_dedup) AS Percentage
FROM bookings_dedup
GROUP BY
    CASE 
        WHEN Booking_Value < 100 THEN '<100'
        WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
        WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
        ELSE '>=300'
    END;

-- 2. Vehicle Type × Booking Status
SELECT TOP 10
    Vehicle_Type,
    Booking_Status,
    COUNT(*) AS Count_Rides,
    100.0 * COUNT(*) / SUM(COUNT(*)) OVER(PARTITION BY Vehicle_Type) AS Row_Percent,
    100.0 * COUNT(*) / SUM(COUNT(*)) OVER(PARTITION BY Booking_Status) AS Col_Percent
FROM bookings_dedup
GROUP BY Vehicle_Type, Booking_Status
ORDER BY Count_Rides DESC;

-- 3. Correlation Components
SELECT 
    COUNT(*) AS n,
    SUM(Ride_Distance) AS sum_x,
    SUM(Booking_Value) AS sum_y,
    SUM(Ride_Distance * Booking_Value) AS sum_xy,
    SUM(Ride_Distance * Ride_Distance) AS sum_x2,
    SUM(Booking_Value * Booking_Value) AS sum_y2
FROM bookings_dedup;

-- 4. Booking Value by Payment Method (Quantiles)
WITH Val AS (
    SELECT Payment_Method_Norm, Booking_Value,
           NTILE(4) OVER(PARTITION BY Payment_Method_Norm ORDER BY Booking_Value) AS Quartile
    FROM bookings_dedup
)
SELECT Payment_Method_Norm,
       MIN(Booking_Value) AS MinVal,
       MAX(Booking_Value) AS MaxVal,
       AVG(CASE WHEN Quartile = 1 THEN Booking_Value END) AS Q1,
       AVG(CASE WHEN Quartile = 2 THEN Booking_Value END) AS Median,
       AVG(CASE WHEN Quartile = 3 THEN Booking_Value END) AS Q3
FROM Val
GROUP BY Payment_Method_Norm;

-- ===========================================
-- PHASE 4: STATISTICAL ANALYSIS
-- ===========================================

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

-- ===========================================
-- PHASE 5: ADVANCED ANALYSIS
-- ===========================================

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
       CAST(Completed AS FLOAT) / (Completed+Cancelled+Incomplete) AS Completion_Rate
FROM StatusCount
ORDER BY Completion_Rate DESC;

-- 2. Top 10 Routes by Booking Value
SELECT TOP 10 Route,
       SUM(Booking_Value) AS TotalVal,
       AVG(Booking_Value) AS AvgVal,
       COUNT(*) AS RideCount
FROM bookings_dedup
GROUP BY Route
ORDER BY TotalVal DESC;

-- 3. Top 5 Cancel Reasons
SELECT TOP 5 COALESCE(NULLIF(Reason_for_cancelling_by_Customer,''),'Unspecified') AS Cancel_Reason,
       COUNT(*) AS Cancel_Count,
       100.0*COUNT(*)/SUM(COUNT(*)) OVER() AS Percentage
FROM bookings_dedup
WHERE Booking_Status='Cancelled'
GROUP BY COALESCE(NULLIF(Reason_for_cancelling_by_Customer,''),'Unspecified')
ORDER BY Cancel_Count DESC;

-- 4. Service Levels by Hour of Day
SELECT TOP 3 Hour_Of_Day,
       COUNT(*) AS RideCount,
       AVG(Avg_VTAT) AS Avg_VTAT,
       AVG(Avg_CTAT) AS Avg_CTAT
FROM bookings_dedup
GROUP BY Hour_Of_Day
ORDER BY RideCount DESC;

-- 5. Customer Cohorts and Churn
WITH FirstBooking AS (
    SELECT Customer_ID,
           FORMAT(MIN(pickup_ts),'yyyy-MM') AS CohortMonth
    FROM bookings_dedup
    GROUP BY Customer_ID
)
SELECT CohortMonth,
       COUNT(*) AS CohortSize
FROM FirstBooking
GROUP BY CohortMonth;

-- Churned Customers
SELECT Customer_ID
FROM bookings_dedup
WHERE YEAR(pickup_ts) = 2023
EXCEPT
SELECT Customer_ID
FROM bookings_dedup
WHERE YEAR(pickup_ts) = 2024;
