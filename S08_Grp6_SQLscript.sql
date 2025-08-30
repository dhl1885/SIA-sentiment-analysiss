#Cleaning
-- Cleaning --
CREATE TEMPORARY TABLE CleanedCustomerSupport AS
SELECT *,
    CASE
        WHEN category = UPPER(category)
             AND LENGTH(category) <= 20
             AND NOT category LIKE '% %'
             AND category NOT LIKE '%,%'
             AND category NOT LIKE '%\%%'
             AND category NOT LIKE '%.%'
        THEN category
        ELSE NULL
    END AS cleaned_category
FROM customer_support;

##########QN1 (Elsen)
SELECT COUNT(DISTINCT cleaned_category) AS unique_category_count
FROM CleanedCustomerSupport
WHERE cleaned_category IS NOT NULL;

##########QN2 (Long)
SELECT
    cleaned_category AS category,
    SUM(CASE WHEN flags LIKE '%Q%' THEN 1 ELSE 0 END) AS colloquial_count,
    SUM(CASE WHEN flags LIKE '%W%' THEN 1 ELSE 0 END) AS offensive_count
FROM CleanedCustomerSupport
WHERE cleaned_category IS NOT NULL
GROUP BY cleaned_category;

##########QN3 (Keith)
SELECT
    f.Airline,
    SUM(CASE WHEN f.Cancelled = 1 THEN 1 ELSE 0 END) AS Cancelled,
    COUNT(CASE WHEN f.LateAircraftDelay > 0 THEN 1 ELSE NULL END) AS Delays
FROM
    flight_delay f
GROUP BY
    f.Airline;


##########QN4 (Changyu)
SELECT
    MIN(STR_TO_DATE(Date, '%d-%m-%Y')) AS FirstDate,
    MAX(STR_TO_DATE(Date, '%d-%m-%Y')) AS LastDate
FROM flight_delay;
-- Convert the date format explicitly and find the most delayed route per month
WITH MonthlyDelays AS (
    SELECT
        DATE_FORMAT(STR_TO_DATE(Date, '%d-%m-%Y'), '%Y-%m') AS Month,  -- Convert Date string to proper date format
        CONCAT(Origin, ' - ', Dest) AS Route,                           -- Define route as Origin-Destination
        COUNT(*) AS DelayCount
    FROM flight_delay
    WHERE ArrDelay > 0 OR DepDelay > 0                                 -- Only consider delayed flights
    GROUP BY Month, Route
)
-- Select the top route by delay count for each month
SELECT Month, Route, DelayCount AS MaxDelayCount
FROM MonthlyDelays AS md
WHERE DelayCount = (
    SELECT MAX(DelayCount)
    FROM MonthlyDelays
    WHERE Month = md.Month
)
ORDER BY Month;

##########QN5 (Isabelle)
WITH QuarterlyData AS (
    SELECT
        QUARTER(STR_TO_DATE(StockDate, '%m/%d/%Y')) AS Quarter,
        MAX(High) AS MaxHigh,               -- Maximum high price for each quarter
        MIN(Low) AS MinLow,                 -- Minimum low price for each quarter
        AVG(Price) AS AvgPrice              -- Average closing price for each quarter
    FROM sia_stock
    WHERE YEAR(STR_TO_DATE(StockDate, '%m/%d/%Y')) = 2023
    GROUP BY QUARTER(STR_TO_DATE(StockDate, '%m/%d/%Y'))
),

QuarterlyChanges AS (
    SELECT
        Quarter,
        MaxHigh,
        MinLow,
        AvgPrice,
        -- Calculate quarter-on-quarter percentage changes only for high and low prices
        100 * (MaxHigh - LAG(MaxHigh) OVER (ORDER BY Quarter)) / NULLIF(LAG(MaxHigh) OVER (ORDER BY Quarter), 0) AS QoQChangeHigh,
        100 * (MinLow - LAG(MinLow) OVER (ORDER BY Quarter)) / NULLIF(LAG(MinLow) OVER (ORDER BY Quarter), 0) AS QoQChangeLow
    FROM QuarterlyData
)

-- Final output with quarter-on-quarter changes for high and low prices, and the quarterly average price
SELECT
    Quarter,
    MaxHigh,
    MinLow,
    ROUND(AvgPrice, 2) AS AvgPrice,
    ROUND(QoQChangeHigh, 2) AS QoQChangeHigh,     -- Rounded to two decimal places for readability
    ROUND(QoQChangeLow, 2) AS QoQChangeLow
FROM QuarterlyChanges;

##########Qn6 (Isabelle)
## PART1
SELECT
    sales_channel,
    route,
    AVG(length_of_stay) / NULLIF(AVG(flight_hour), 0) AS avg_length_of_stay_per_flight_hour,
    AVG(wants_extra_baggage) / NULLIF(AVG(flight_hour), 0) AS avg_extra_baggage_per_flight_hour,
    AVG(wants_preferred_seat) / NULLIF(AVG(flight_hour), 0) AS avg_preferred_seat_per_flight_hour,
    AVG(wants_in_flight_meals) / NULLIF(AVG(flight_hour), 0) AS avg_in_flight_meals_per_flight_hour
FROM customer_booking
GROUP BY sales_channel, route;

## PART 2
##APROACH 1 (Analyzing detailed trends for each sales channel and route)
-- Approach 1: Aggregating and Filtering for Meaningful Trends
WITH DetailedMetrics AS (
    SELECT
        sales_channel,
        route,
        AVG(length_of_stay) AS avg_length_of_stay,
        AVG(wants_extra_baggage) AS avg_wants_extra_baggage,
        AVG(wants_preferred_seat) AS avg_wants_preferred_seat,
        AVG(wants_in_flight_meals) AS avg_wants_in_flight_meals,
        AVG(flight_hour) AS avg_flight_hour
    FROM customer_booking
    GROUP BY sales_channel, route
),
Ratios AS (
    SELECT
        sales_channel,
        route,
        avg_length_of_stay / NULLIF(avg_flight_hour, 0) AS avg_length_of_stay_per_flight_hour,
        avg_wants_extra_baggage / NULLIF(avg_flight_hour, 0) AS avg_extra_baggage_per_flight_hour,
        avg_wants_preferred_seat / NULLIF(avg_flight_hour, 0) AS avg_preferred_seat_per_flight_hour,
        avg_wants_in_flight_meals / NULLIF(avg_flight_hour, 0) AS avg_in_flight_meals_per_flight_hour
    FROM DetailedMetrics
)
-- Analyze and Filter for Key Insights
SELECT
    sales_channel,
    route,
    avg_length_of_stay_per_flight_hour,
    avg_extra_baggage_per_flight_hour,
    avg_preferred_seat_per_flight_hour,
    avg_in_flight_meals_per_flight_hour
FROM Ratios
-- Filter for top trends (e.g., routes with significant preferences or flight hour variations)
WHERE avg_length_of_stay_per_flight_hour > 10
   OR avg_extra_baggage_per_flight_hour > 0.5
   OR avg_preferred_seat_per_flight_hour > 0.3
   OR avg_in_flight_meals_per_flight_hour > 0.3
ORDER BY avg_length_of_stay_per_flight_hour DESC;

#APPROACH 2 (Analyse by category)
SELECT
    CASE
        WHEN flight_hour <= 2 THEN 'Short'
        WHEN flight_hour BETWEEN 2 AND 5 THEN 'Medium'
        ELSE 'Long'
    END AS flight_length_category,
    AVG(length_of_stay) / AVG(flight_hour) AS avg_length_of_stay_per_flight_hour,
    AVG(wants_extra_baggage) / AVG(flight_hour) AS avg_extra_baggage_per_flight_hour,
    AVG(wants_preferred_seat) / AVG(flight_hour) AS avg_preferred_seat_per_flight_hour,
    AVG(wants_in_flight_meals) / AVG(flight_hour) AS avg_in_flight_meals_per_flight_hour
FROM customer_booking
GROUP BY flight_length_category;


##########QN7 (Changyu)
SELECT
    Airline,
    Class,
    CASE
        WHEN MONTH(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) BETWEEN 6 AND 9
        THEN 'Seasonal'
        ELSE 'Non-Seasonal'
    END AS Period,
    AVG(SeatComfort) AS avg_seat_comfort,
    AVG(FoodnBeverages) AS avg_food_beverages,
    AVG(InflightEntertainment) AS avg_inflight_entertainment,
    AVG(ValueForMoney) AS avg_value_for_money,
    AVG(OverallRating) AS avg_overall_rating
FROM airlines_reviews
GROUP BY Airline, Class, Period
ORDER BY Airline, Class, Period;

##########QN8 (Long)
-- Filter Negative and "Not Recommended" Reviews --
WITH NegativeNotRecommendedReviews AS (
    SELECT
        Airline,
        TypeofTraveller,
        Reviews
    FROM
        airlines_reviews
    WHERE
        (Reviews LIKE '%bad%' OR Reviews LIKE '%poor%' OR Reviews LIKE '%uncomfortable%'
        OR Reviews LIKE '%delayed%' OR Reviews LIKE '%rude%' OR Reviews LIKE '%cancel%'
        OR Reviews LIKE '%baggage%' OR Reviews LIKE '%luggage%' OR Reviews LIKE '%boarding%'
        OR Reviews LIKE '%clean%' OR Reviews LIKE '%check-in%' OR Reviews LIKE '%entertainment%'
        OR Reviews LIKE '%communication%' OR Reviews LIKE '%dirty%'
        OR Reviews LIKE '%discomfort%' OR Reviews LIKE '%reclined%' OR Reviews LIKE '%space%'
        OR Reviews LIKE '%refund%' OR Reviews LIKE '%handling%' OR Reviews LIKE '%horrible%'
        OR Reviews LIKE '%crew%' OR Reviews LIKE '%service%' OR Reviews LIKE '%menu%'
        OR Reviews LIKE '%welcome%' OR Reviews LIKE '%knee%' OR Reviews LIKE '%credits%'
        OR Reviews LIKE '%over%' OR Reviews LIKE '%lost%'
        OR SeatComfort <= 3 OR StaffService <= 3 OR ValueForMoney <= 3)
        AND Recommended = 'no'
),
TokenizedReviews AS (
    SELECT
        Airline,
        TypeofTraveller,
        LOWER(CONCAT(
            SUBSTRING_INDEX(SUBSTRING_INDEX(Reviews, ' ', numbers.n), ' ', -1), ' ',
            SUBSTRING_INDEX(SUBSTRING_INDEX(Reviews, ' ', numbers.n + 1), ' ', -1), ' ',
            SUBSTRING_INDEX(SUBSTRING_INDEX(Reviews, ' ', numbers.n + 2), ' ', -1)
        )) AS tri_gram
    FROM
        NegativeNotRecommendedReviews
    JOIN (
        SELECT 1 AS n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5
        UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL SELECT 10
    ) numbers
    ON LENGTH(Reviews) - LENGTH(REPLACE(Reviews, ' ', '')) >= numbers.n + 2
),
FilteredTriGrams AS (
    SELECT
        Airline,
        TypeofTraveller,
        tri_gram
    FROM
        TokenizedReviews
    WHERE
        -- Exclude irrelevant or generic terms
        tri_gram NOT REGEXP '[0-9]' -- Exclude numbers (e.g., "2022", "October 2022")
        AND tri_gram NOT LIKE '% the%' AND tri_gram NOT LIKE '% and%'
        AND tri_gram NOT LIKE '% a%' AND tri_gram NOT LIKE '% is%'
        AND tri_gram NOT LIKE '% i%' AND tri_gram NOT LIKE '% flight%'
        AND tri_gram NOT REGEXP 'from|to|at|on|by|seat|connection|ticket'
),
TriGramCounts AS (
    SELECT
        Airline,
        TypeofTraveller,
        tri_gram AS Issue,
        COUNT(*) AS frequency
    FROM
        FilteredTriGrams
    GROUP BY
        Airline, TypeofTraveller, tri_gram
),
-- Categorize Issues --
CategorizedIssues AS (
    SELECT
        Airline,
        TypeofTraveller,
        CASE
            WHEN Issue LIKE '%delayed%' THEN 'flight delayed'
            WHEN Issue LIKE '%canceled%' THEN 'flight canceled'
            WHEN Issue LIKE '%baggage%' OR Issue LIKE '%luggage%' THEN 'baggage issues'
            WHEN Issue LIKE '%rude%' OR Issue LIKE '%staff%' THEN 'staff behavior'
            WHEN Issue LIKE '%food%' OR Issue LIKE '%meal%' OR Issue LIKE '%no kids menu%' THEN 'dining and amenities'
            WHEN Issue LIKE '%discomfort%' OR Issue LIKE '%no space%' OR Issue LIKE '%knee%' THEN 'seating and comfort'
            WHEN Issue LIKE '%crew%' OR Issue LIKE '%service%' OR Issue LIKE '%horrible%' THEN 'crew and service quality'
            WHEN Issue LIKE '%refund%' OR Issue LIKE '%reimbursed%' OR Issue LIKE '%credits%' THEN 'refunds and compensation'
            WHEN Issue LIKE '%handling%' OR Issue LIKE '%let down%' THEN 'handling and support'
            WHEN Issue LIKE '%welcome%' THEN 'hospitality and welcome'
            WHEN Issue LIKE '%entertainment%' THEN 'inflight entertainment'
            WHEN Issue LIKE '%clean%' OR Issue LIKE '%dirty%' THEN 'cleanliness issues'
            WHEN Issue LIKE '%check-in%' THEN 'check-in experience'
            WHEN Issue LIKE '%communication%' THEN 'delayed communication'
            ELSE 'other'
        END AS CategorizedIssue,
        Issue AS OriginalIssue,
        frequency
    FROM
        TriGramCounts
),
-- Summarize and Rank Issues --
RankedIssues AS (
    SELECT
        Airline,
        TypeofTraveller,
        CategorizedIssue,
        SUM(frequency) AS frequency,
        ROW_NUMBER() OVER (PARTITION BY Airline, TypeofTraveller ORDER BY SUM(frequency) DESC) AS row_rank
    FROM
        CategorizedIssues
    WHERE
        CategorizedIssue != 'other' -- Exclude "other" from ranking
    GROUP BY
        Airline, TypeofTraveller, CategorizedIssue
)
-- Filter Top 5 Issues Per Group --
SELECT
    Airline,
    TypeofTraveller,
    CategorizedIssue AS Issue,
    frequency
FROM
    RankedIssues
WHERE
    row_rank <= 5
ORDER BY
    Airline, TypeofTraveller, row_rank;
    
##########QN10 (Elsen)
-- SQL: Show all tables in the database
SHOW TABLES;

-- SQL: Describe the schema of the airlines_reviews table
DESCRIBE airlines_reviews;

-- SQL: Select the top 10 reviews from the airlines_reviews table
SELECT * FROM airlines_reviews LIMIT 10;

-- SQL: Sentiment analysis based on OverallRating
SELECT
  CASE
    WHEN OverallRating >= 7 THEN 'Positive'
    WHEN OverallRating BETWEEN 4 AND 6 THEN 'Neutral'
    ELSE 'Negative'
  END AS sentiment,
  COUNT(*) AS sentiment_count,
  ROUND((COUNT(*) / (SELECT COUNT(*) FROM airlines_reviews)) * 100, 2) AS percentage
FROM airlines_reviews
GROUP BY sentiment
ORDER BY sentiment_count DESC;

-- SQL: Frequent keywords in reviews
SELECT SUBSTRING_INDEX(SUBSTRING_INDEX(ar.Reviews, ' ', numbers.n), ' ', -1) AS keyword,
       COUNT(*) AS frequency
FROM airlines_reviews ar
CROSS JOIN (SELECT 1 AS n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5) numbers
WHERE ar.Reviews IS NOT NULL
GROUP BY keyword
ORDER BY frequency DESC
LIMIT 10;


-- SQL: Analyze average flight delay grouped by airline
SELECT Airline, AVG(DepDelay) AS avg_delay
FROM flight_delay
GROUP BY Airline
ORDER BY avg_delay DESC;

-- SQL: Analyze average OverallRating grouped by travel class
SELECT Class, AVG(OverallRating) AS avg_rating
FROM airlines_reviews
GROUP BY Class
HAVING COUNT(*) > 10
ORDER BY avg_rating DESC;

-- SQL: Find reviews mentioning the word 'turbulence'
SELECT * FROM airlines_reviews WHERE Reviews LIKE '%turbulence%';


#--------------------------------------------- Please select, uncomment and run the section from line 368 onwards for Question 9. Thank you prof! ----------------------------- 

##########QN9 (Keith)
-- The first case in Singapore was confirmed on 23 January 2020. Early cases were primarily imported until local transmission began to develop in February and March.
-- Non-vaccinated travellers can enter Singapore without proof of a negative Pre-Departure Test from 13 February 2023

-- Definition
-- Pre-COVID19: 23 Jan 2020, Post-COVID19: 13 Feb 2023

-- SELECT * FROM airlines_reviews;

-- -- Data Count (702 Respondents over the years)

-- SELECT * FROM airlines_reviews
-- WHERE trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- ;
-- -- Using TypeofTraveller, Class, SeatComfort, StaffService, FoodnBeverages, InflightEntertainment, ValueForMoney, OverallRating, Recommended
-- SELECT *
-- #MonthFlown, TypeofTraveller, Class, SeatComfort, StaffService, FoodnBeverages, InflightEntertainment, ValueForMoney, OverallRating, Recommended
-- FROM airlines_reviews
-- WHERE trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- AND OverallRating <5
-- # >5
-- AND trim(Recommended) = 'yes'
-- # 'no'
-- ;

-- -- Highest overall rating of 7 without recommendation, Lowest rating of 1 with recommendation
-- -- Determining Metrics for evaluation
-- SELECT
-- MonthFlown, TypeofTraveller, Class, SeatComfort, StaffService, FoodnBeverages, InflightEntertainment, ValueForMoney, OverallRating, Recommended
-- FROM airlines_reviews
-- WHERE trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- ;
-- SELECT
-- 		Distinct(TypeofTraveller),
--         Class,
--         (SUM(SeatComfort)/ COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
-- 		(SUM(StaffService)/ COUNT(StaffService)) AS 'Average Staff Service rating',
--         (SUM(FoodnBeverages)/ COUNT(FoodnBeverages)) AS 'Average Seat Comfort rating',
-- 		(SUM(InflightEntertainment)/ COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--         (SUM(ValueForMoney)/ COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--         (SUM(OverallRating)/ COUNT(OverallRating)) AS 'Average Overall rating',
--         (COUNT(CASE WHEN trim(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage'

-- FROM airlines_reviews
-- WHERE TRIM(Verified) = 'TRUE'
-- AND TRIM(Airline) = 'Singapore Airlines'
-- GROUP BY TypeofTraveller, Class

-- UNION ALL

-- SELECT
--         (SUM(SeatComfort)/ COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
-- 		(SUM(StaffService)/ COUNT(StaffService)) AS 'Average Staff Service rating',
--         (SUM(FoodnBeverages)/ COUNT(FoodnBeverages)) AS 'Average Seat Comfort rating',
-- 		(SUM(InflightEntertainment)/ COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--         (SUM(ValueForMoney)/ COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--         (SUM(OverallRating)/ COUNT(OverallRating)) AS 'Average Overall rating',
--         (COUNT(CASE WHEN trim(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage'

-- FROM airlines_reviews
-- WHERE TRIM(Verified) = 'TRUE'
-- AND TRIM(Airline) = 'Singapore Airlines'
-- ;
-- SELECT
--     'All Travellers' AS TypeofTraveller,
--     'All Classes' AS Class,
--     (SUM(SeatComfort) / COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
--     (SUM(StaffService) / COUNT(StaffService)) AS 'Average Staff Service rating',
--     (SUM(FoodnBeverages) / COUNT(FoodnBeverages)) AS 'Average Food and Beverages rating',
--     (SUM(InflightEntertainment) / COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--     (SUM(ValueForMoney) / COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--     (SUM(OverallRating) / COUNT(OverallRating)) AS 'Average Overall rating',
--     (COUNT(CASE WHEN TRIM(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage'
-- FROM airlines_reviews
-- WHERE TRIM(Verified) = 'TRUE'
-- AND TRIM(Airline) = 'Singapore Airlines'

-- UNION ALL

-- SELECT
--     DISTINCT(TypeofTraveller),
--     Class,
--     (SUM(SeatComfort) / COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
--     (SUM(StaffService) / COUNT(StaffService)) AS 'Average Staff Service rating',
--     (SUM(FoodnBeverages) / COUNT(FoodnBeverages)) AS 'Average Food and Beverages rating',
--     (SUM(InflightEntertainment) / COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--     (SUM(ValueForMoney) / COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--     (SUM(OverallRating) / COUNT(OverallRating)) AS 'Average Overall rating',
--     (COUNT(CASE WHEN TRIM(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage'
-- FROM airlines_reviews
-- WHERE TRIM(Verified) = 'TRUE'
-- AND TRIM(Airline) = 'Singapore Airlines'
-- GROUP BY TypeofTraveller, Class
-- ORDER BY TypeofTraveller



-- -- PUTTING METRICS INTO DATA
-- ;
-- -- Before Jan 2020 454 Respondents
-- SELECT MonthFlown
-- FROM airlines_reviews
-- WHERE YEAR(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) < 2020
-- AND trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- ;
-- -- Question 9 Metrics for Respondents Before Jan 2020 (454 Respondents)
-- SELECT
--     'All Travellers' AS TypeofTraveller,
--     'All Classes' AS Class,
--     (SUM(SeatComfort) / COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
--     (SUM(StaffService) / COUNT(StaffService)) AS 'Average Staff Service rating',
--     (SUM(FoodnBeverages) / COUNT(FoodnBeverages)) AS 'Average Food and Beverages rating',
--     (SUM(InflightEntertainment) / COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--     (SUM(ValueForMoney) / COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--     (SUM(OverallRating) / COUNT(OverallRating)) AS 'Average Overall rating',
--     (COUNT(CASE WHEN TRIM(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage',
--     COUNT(*) AS 'Total Respondents'
-- FROM airlines_reviews
-- WHERE YEAR(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) < 2020
-- AND trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'

-- UNION ALL

-- SELECT
--     DISTINCT(TypeofTraveller),
--     Class,
--     (SUM(SeatComfort) / COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
--     (SUM(StaffService) / COUNT(StaffService)) AS 'Average Staff Service rating',
--     (SUM(FoodnBeverages) / COUNT(FoodnBeverages)) AS 'Average Food and Beverages rating',
--     (SUM(InflightEntertainment) / COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--     (SUM(ValueForMoney) / COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--     (SUM(OverallRating) / COUNT(OverallRating)) AS 'Average Overall rating',
--     (COUNT(CASE WHEN TRIM(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage',
--     COUNT(*) AS 'Total Respondents'
-- FROM airlines_reviews
-- WHERE YEAR(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) < 2020
-- AND trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- GROUP BY TypeofTraveller, Class
-- ORDER BY TypeofTraveller

-- ;
-- -- After Jan 2023 94 Respondents
-- SELECT MonthFlown
-- FROM airlines_reviews
-- WHERE YEAR(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) >= 2023
-- AND MonthFlown NOT IN ('Jan-23')
-- AND trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- ;
-- -- Question 9 Metrics for Respondents Before Jan 2023 (94 Respondents)
-- SELECT
--     'All Travellers' AS TypeofTraveller,
--     'All Classes' AS Class,
--     (SUM(SeatComfort) / COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
--     (SUM(StaffService) / COUNT(StaffService)) AS 'Average Staff Service rating',
--     (SUM(FoodnBeverages) / COUNT(FoodnBeverages)) AS 'Average Food and Beverages rating',
--     (SUM(InflightEntertainment) / COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--     (SUM(ValueForMoney) / COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--     (SUM(OverallRating) / COUNT(OverallRating)) AS 'Average Overall rating',
--     (COUNT(CASE WHEN TRIM(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage',
--     COUNT(*) AS 'Total Respondents'
-- FROM airlines_reviews
-- WHERE YEAR(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) >= 2023
-- AND MonthFlown NOT IN ('Jan-23')
-- AND trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'

-- UNION ALL

-- SELECT
--     DISTINCT(TypeofTraveller),
--     Class,
--     (SUM(SeatComfort) / COUNT(SeatComfort)) AS 'Average Seat Comfort rating',
--     (SUM(StaffService) / COUNT(StaffService)) AS 'Average Staff Service rating',
--     (SUM(FoodnBeverages) / COUNT(FoodnBeverages)) AS 'Average Food and Beverages rating',
--     (SUM(InflightEntertainment) / COUNT(InflightEntertainment)) AS 'Average Inflight Entertainment rating',
--     (SUM(ValueForMoney) / COUNT(ValueForMoney)) AS 'Average Value for Money rating',
--     (SUM(OverallRating) / COUNT(OverallRating)) AS 'Average Overall rating',
--     (COUNT(CASE WHEN TRIM(Recommended) = 'yes' THEN 1 ELSE NULL END) / COUNT(*) * 100) AS 'Recommendation Percentage',
--     COUNT(*) AS 'Total Respondents'
-- FROM airlines_reviews
-- WHERE YEAR(STR_TO_DATE(CONCAT('01-', SUBSTRING(MonthFlown, 1, 3), '-20', SUBSTRING(MonthFlown, 5, 2)), '%d-%b-%Y')) >= 2023
-- AND MonthFlown NOT IN ('Jan-23')
-- AND trim(Verified) = 'TRUE'
-- AND trim(Airline) = 'Singapore Airlines'
-- GROUP BY TypeofTraveller, Class
-- ORDER BY TypeofTraveller