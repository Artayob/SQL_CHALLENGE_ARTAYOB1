-- ===========================================
-- PHASE 1: DATA COLLECTION
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB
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