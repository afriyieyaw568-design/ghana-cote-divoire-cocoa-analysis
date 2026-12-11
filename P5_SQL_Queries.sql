-- =====================================================================
-- Project 5: Ghana vs Cote d'Ivoire cocoa (FAOSTAT) - SQL practice
-- Tool: DB Browser for SQLite. Database: P5_Cocoa.db
-- Tables (imported from CSV files you exported from Excel):
--   cocoa_long  (384 rows)  Area_Code, Country, Element, Year, Unit, Value, Flag
--   cocoa_wide  (128 rows)  Area_Code, Country, Year, Area_ha, Production_t, FAO_Yield_kg_ha, Yield_kg_ha
--   prices      (46 rows)   Area_Code, Country, Year, Price_USD_t
-- Area_Code: 288 = Ghana, 384 = Cote d'Ivoire.
-- Run ONE query at a time: click inside it, then press Cmd + Return
-- (or Shift + F5, "Execute current line").
-- =====================================================================

-- Q1. Look at the first 10 rows (always look before you count).
SELECT *
FROM cocoa_wide
LIMIT 10;

-- Q2. How many rows does each table have?  Expect 128 and 46.
SELECT
  (SELECT COUNT(*) FROM cocoa_wide) AS wide_rows,
  (SELECT COUNT(*) FROM prices)     AS price_rows;

-- Q3. One row per country: years, total production, both kinds of yield.
--     Expect Cote d'Ivoire 64 | 60078798.56 | 519.4 | 542.7
--            Ghana         64 | 30861960.4  | 353.8 | 360.3
SELECT
  Country,
  COUNT(*)                                          AS years,
  ROUND(SUM(Production_t), 2)                       AS total_production_t,
  ROUND(AVG(Yield_kg_ha), 1)                        AS avg_of_yearly_yields,
  ROUND(SUM(Production_t) * 1000.0 / SUM(Area_ha), 1) AS overall_yield_kg_ha
FROM cocoa_wide
GROUP BY Country
ORDER BY Country;

-- Q4. The latest year for both countries.  Note the two quotes in d''Ivoire.
--     Expect Cote d'Ivoire 1890442 t, 495.5 ; Ghana 530000 t, 576.2
SELECT Country, Year, Area_ha, Production_t, Yield_kg_ha
FROM cocoa_wide
WHERE Year = 2024
  AND Country IN ('Ghana', 'Côte d''Ivoire');

-- Q5. INNER JOIN: only years that have BOTH production and a price.  Expect 46 rows.
SELECT w.Country, w.Year, w.Production_t, p.Price_USD_t
FROM cocoa_wide AS w
INNER JOIN prices AS p
  ON  w.Area_Code = p.Area_Code
  AND w.Year      = p.Year
ORDER BY w.Country, w.Year;

-- Q5b. Count them.  Expect 46.
SELECT COUNT(*) AS inner_join_rows
FROM cocoa_wide AS w
INNER JOIN prices AS p
  ON w.Area_Code = p.Area_Code AND w.Year = p.Year;

-- Q6. LEFT JOIN: keep EVERY production row; price is NULL when none matches.
--     Expect 128 rows in total, 46 with a price.
SELECT
  COUNT(*)             AS all_rows,
  COUNT(p.Price_USD_t) AS rows_with_price
FROM cocoa_wide AS w
LEFT JOIN prices AS p
  ON w.Area_Code = p.Area_Code AND w.Year = p.Year;

-- Q7. The unmatched rows: LEFT JOIN, then keep rows where the price side is empty.
--     Expect Cote d'Ivoire 39 (1961-1990 and 2012-2020), Ghana 43 (1961-1990 and 2012-2024). Total 82.
SELECT w.Country, COUNT(*) AS years_without_price,
       MIN(w.Year) AS first_year, MAX(w.Year) AS last_year
FROM cocoa_wide AS w
LEFT JOIN prices AS p
  ON w.Area_Code = p.Area_Code AND w.Year = p.Year
WHERE p.Year IS NULL
GROUP BY w.Country
ORDER BY w.Country;

-- Q8. Average producer price per country (only years with a price).
--     Expect Cote d'Ivoire 1001.13 (25 years), Ghana 844.06 (21 years).
SELECT w.Country,
       COUNT(*)                     AS years_with_price,
       ROUND(AVG(p.Price_USD_t), 2) AS avg_price_usd_t
FROM cocoa_wide AS w
INNER JOIN prices AS p
  ON w.Area_Code = p.Area_Code AND w.Year = p.Year
GROUP BY w.Country
ORDER BY w.Country;

-- Q9. Production, land and overall yield by decade.  Expect 14 rows (7 decades x 2 countries).
SELECT
  Country,
  CAST(Year AS INTEGER) / 10 * 10                     AS decade,
  COUNT(*)                                            AS years,
  ROUND(SUM(Production_t), 2)                         AS production_t,
  ROUND(SUM(Production_t) * 1000.0 / SUM(Area_ha), 1) AS overall_yield_kg_ha
FROM cocoa_wide
GROUP BY Country, decade
ORDER BY Country, decade;

-- Q10. HAVING: keep only the decades where overall yield is above 500 kg/ha.
--      Expect 7 rows: Cote d'Ivoire 1980, 1990, 2000, 2010, 2020; Ghana 2010, 2020.
SELECT
  Country,
  CAST(Year AS INTEGER) / 10 * 10                     AS decade,
  ROUND(SUM(Production_t) * 1000.0 / SUM(Area_ha), 1) AS overall_yield_kg_ha
FROM cocoa_wide
GROUP BY Country, decade
HAVING SUM(Production_t) * 1000.0 / SUM(Area_ha) > 500
ORDER BY Country, decade;

-- Q11. Peak year per country (a subquery).  CAST makes SQLite compare numbers, not text.
--      Expect Cote d'Ivoire 2022, 2358991 ; Ghana 2021, 1047385
SELECT w.Country, w.Year, w.Production_t
FROM cocoa_wide AS w
WHERE CAST(w.Production_t AS REAL) = (
        SELECT MAX(CAST(w2.Production_t AS REAL))
        FROM cocoa_wide AS w2
        WHERE w2.Country = w.Country
      )
ORDER BY w.Country;

-- Q12. Rebuild the wide table from the long table with CASE (the SQL version of Pivot).
--      Expect 128 rows; first row Cote d'Ivoire 1961: 260000 ha, 85000 t, 326.9.
SELECT
  Area_Code, Country, Year,
  SUM(CASE WHEN Element = 'Area harvested' THEN Value END) AS Area_ha,
  SUM(CASE WHEN Element = 'Production'     THEN Value END) AS Production_t,
  SUM(CASE WHEN Element = 'Yield'          THEN Value END) AS FAO_Yield_kg_ha
FROM cocoa_long
GROUP BY Area_Code, Country, Year
ORDER BY Country, Year;

-- Q13. Checks in one result (UNION ALL stacks results, like Append).  Every "difference" should be 0.
SELECT 'long rows - 384' AS check_name, COUNT(*) - 384 AS difference FROM cocoa_long
UNION ALL
SELECT 'wide rows - long rows / 3', (SELECT COUNT(*) FROM cocoa_wide) - (SELECT COUNT(*) FROM cocoa_long) / 3
UNION ALL
SELECT 'inner + unmatched - wide rows',
       (SELECT COUNT(*) FROM cocoa_wide w JOIN prices p ON w.Area_Code = p.Area_Code AND w.Year = p.Year)
     + (SELECT COUNT(*) FROM cocoa_wide w LEFT JOIN prices p ON w.Area_Code = p.Area_Code AND w.Year = p.Year WHERE p.Year IS NULL)
     - (SELECT COUNT(*) FROM cocoa_wide)
UNION ALL
SELECT 'production long - wide',
       ROUND((SELECT SUM(Value) FROM cocoa_long WHERE Element = 'Production')
           - (SELECT SUM(Production_t) FROM cocoa_wide), 2);
