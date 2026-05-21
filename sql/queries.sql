-- 数据概览
SELECT
    COUNT(*) AS 总客户数,
    ROUND(SUM("Purchase Amount (USD)"), 2) AS 总销售额,
    ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价,
    ROUND(AVG("Previous Purchases"), 1) AS 平均历史购买,
    ROUND(AVG("Review Rating"), 2) AS 平均评分
FROM customer_full;

-- 品类汇总
SELECT
    Category AS 品类,
    COUNT(*) AS 订单数,
    ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价,
    ROUND(SUM("Purchase Amount (USD)"), 2) AS 总销售额
FROM customer_full
GROUP BY Category
ORDER BY 总销售额 DESC;

-- 各维度分布
SELECT Season AS 季节, COUNT(*) AS 人数, ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价
FROM customer_full
GROUP BY Season
ORDER BY CASE Season WHEN 'Spring' THEN 1 WHEN 'Summer' THEN 2 WHEN 'Fall' THEN 3 WHEN 'Winter' THEN 4 END;

SELECT "Discount Applied" AS 使用折扣, COUNT(*) AS 人数 FROM customer_full GROUP BY "Discount Applied";
SELECT Gender AS 性别, COUNT(*) AS 人数 FROM customer_full GROUP BY Gender;
SELECT "Subscription Status" AS 订阅, COUNT(*) AS 人数 FROM customer_full GROUP BY "Subscription Status";


-- 客户分群：用CASE WHEN做M/F/L三维评分
WITH scored AS (
    SELECT *,
        CASE
            WHEN "Purchase Amount (USD)" >= 100 THEN 3
            WHEN "Purchase Amount (USD)" >= 50  THEN 2
            ELSE 1
        END AS M分,
        CASE
            WHEN "Frequency of Purchases" = 'Weekly' THEN 3
            WHEN "Frequency of Purchases" IN ('Bi-Weekly','Fortnightly','Monthly') THEN 2
            ELSE 1
        END AS F分,
        CASE
            WHEN "Subscription Status" = 'Yes' AND "Previous Purchases" >= 30 THEN 3
            WHEN "Subscription Status" = 'Yes' OR  "Previous Purchases" >= 30 THEN 2
            ELSE 1
        END AS L分,
        CASE
            WHEN "Discount Applied" = 'Yes' AND "Promo Code Used" = 'Yes' THEN 3
            WHEN "Discount Applied" = 'Yes' OR  "Promo Code Used" = 'Yes' THEN 2
            ELSE 1
        END AS 折扣敏感分
    FROM customer_full
),
scored2 AS (
    SELECT *, M分 + F分 + L分 AS 综合得分 FROM scored
),
segmented AS (
    SELECT *,
        CASE
            WHEN 综合得分 >= 7 THEN '高价值客户'
            WHEN 综合得分 >= 4 THEN '中价值客户'
            ELSE '低价值客户'
        END AS 客户分群
    FROM scored2
)
SELECT
    客户分群,
    COUNT(*) AS 人数,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) || '%' AS 占比,
    ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价,
    ROUND(AVG("Previous Purchases"), 1) AS 平均历史购买,
    ROUND(AVG("Review Rating"), 2) AS 平均评分
FROM segmented
GROUP BY 客户分群
ORDER BY AVG(综合得分) DESC;


-- 折扣效果：分群×折扣交叉
WITH scored AS (
    SELECT *,
        CASE WHEN "Purchase Amount (USD)" >= 100 THEN 3 WHEN "Purchase Amount (USD)" >= 50 THEN 2 ELSE 1 END AS M分,
        CASE WHEN "Frequency of Purchases" = 'Weekly' THEN 3 WHEN "Frequency of Purchases" IN ('Bi-Weekly','Fortnightly','Monthly') THEN 2 ELSE 1 END AS F分,
        CASE WHEN "Subscription Status" = 'Yes' AND "Previous Purchases" >= 30 THEN 3 WHEN "Subscription Status" = 'Yes' OR "Previous Purchases" >= 30 THEN 2 ELSE 1 END AS L分
    FROM customer_full
),
segmented AS (
    SELECT *, M分 + F分 + L分 AS 综合得分,
        CASE WHEN M分 + F分 + L分 >= 7 THEN '高价值客户' WHEN M分 + F分 + L分 >= 4 THEN '中价值客户' ELSE '低价值客户' END AS 客户分群
    FROM scored
)
SELECT 客户分群, "Discount Applied" AS 是否使用折扣, COUNT(*) AS 人数, ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价
FROM segmented
GROUP BY 客户分群, "Discount Applied"
ORDER BY 客户分群, "Discount Applied";


-- 品类×季节交叉
SELECT Season AS 季节, Category AS 品类,
    COUNT(*) AS 订单数,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(PARTITION BY Season), 2) || '%' AS 该季节占比
FROM customer_full
GROUP BY Season, Category
ORDER BY CASE Season WHEN 'Spring' THEN 1 WHEN 'Summer' THEN 2 WHEN 'Fall' THEN 3 WHEN 'Winter' THEN 4 END, Category;


-- 性别差异
SELECT Gender AS 性别, COUNT(*) AS 人数,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) || '%' AS 占比,
    ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价,
    ROUND(AVG("Previous Purchases"), 1) AS 平均历史购买,
    ROUND(AVG("Review Rating"), 2) AS 平均评分
FROM customer_full
GROUP BY Gender;

SELECT Gender AS 性别, Category AS 品类, COUNT(*) AS 人数,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(PARTITION BY Gender), 2) || '%' AS 该性别内占比
FROM customer_full
GROUP BY Gender, Category
ORDER BY Gender, COUNT(*) DESC;


-- 订阅价值
SELECT "Subscription Status" AS 订阅状态, COUNT(*) AS 人数,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) || '%' AS 占比,
    ROUND(AVG("Purchase Amount (USD)"), 2) AS 平均客单价,
    ROUND(AVG("Previous Purchases"), 1) AS 平均历史购买
FROM customer_full
GROUP BY "Subscription Status";

SELECT "Frequency of Purchases" AS 购买频率, COUNT(*) AS 总人数,
    SUM(CASE WHEN "Subscription Status" = 'Yes' THEN 1 ELSE 0 END) AS 订阅人数,
    ROUND(SUM(CASE WHEN "Subscription Status" = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) || '%' AS 订阅率
FROM customer_full
GROUP BY "Frequency of Purchases";


-- 分群×订阅、分群×品类
WITH scored AS (
    SELECT *,
        CASE WHEN "Purchase Amount (USD)" >= 100 THEN 3 WHEN "Purchase Amount (USD)" >= 50 THEN 2 ELSE 1 END AS M分,
        CASE WHEN "Frequency of Purchases" = 'Weekly' THEN 3 WHEN "Frequency of Purchases" IN ('Bi-Weekly','Fortnightly','Monthly') THEN 2 ELSE 1 END AS F分,
        CASE WHEN "Subscription Status" = 'Yes' AND "Previous Purchases" >= 30 THEN 3 WHEN "Subscription Status" = 'Yes' OR "Previous Purchases" >= 30 THEN 2 ELSE 1 END AS L分
    FROM customer_full
),
segmented AS (
    SELECT *, M分 + F分 + L分 AS 综合得分,
        CASE WHEN M分 + F分 + L分 >= 7 THEN '高价值客户' WHEN M分 + F分 + L分 >= 4 THEN '中价值客户' ELSE '低价值客户' END AS 客户分群
    FROM scored
)
SELECT 客户分群, "Subscription Status" AS 订阅状态, COUNT(*) AS 人数
FROM segmented
GROUP BY 客户分群, "Subscription Status"
ORDER BY 客户分群, "Subscription Status";

WITH scored AS (
    SELECT *,
        CASE WHEN "Purchase Amount (USD)" >= 100 THEN 3 WHEN "Purchase Amount (USD)" >= 50 THEN 2 ELSE 1 END AS M分,
        CASE WHEN "Frequency of Purchases" = 'Weekly' THEN 3 WHEN "Frequency of Purchases" IN ('Bi-Weekly','Fortnightly','Monthly') THEN 2 ELSE 1 END AS F分,
        CASE WHEN "Subscription Status" = 'Yes' AND "Previous Purchases" >= 30 THEN 3 WHEN "Subscription Status" = 'Yes' OR "Previous Purchases" >= 30 THEN 2 ELSE 1 END AS L分
    FROM customer_full
),
segmented AS (
    SELECT *, M分 + F分 + L分 AS 综合得分,
        CASE WHEN M分 + F分 + L分 >= 7 THEN '高价值客户' WHEN M分 + F分 + L分 >= 4 THEN '中价值客户' ELSE '低价值客户' END AS 客户分群
    FROM scored
)
SELECT 客户分群, Category AS 品类, COUNT(*) AS 人数
FROM segmented
GROUP BY 客户分群, Category
ORDER BY 客户分群, COUNT(*) DESC;


-- 地区TOP10
SELECT Location AS 地区, COUNT(*) AS 订单数, ROUND(SUM("Purchase Amount (USD)"), 2) AS 总销售额
FROM customer_full
GROUP BY Location
ORDER BY 总销售额 DESC
LIMIT 10;


-- 综合得分分布
WITH scored AS (
    SELECT *,
        CASE WHEN "Purchase Amount (USD)" >= 100 THEN 3 WHEN "Purchase Amount (USD)" >= 50 THEN 2 ELSE 1 END AS M分,
        CASE WHEN "Frequency of Purchases" = 'Weekly' THEN 3 WHEN "Frequency of Purchases" IN ('Bi-Weekly','Fortnightly','Monthly') THEN 2 ELSE 1 END AS F分,
        CASE WHEN "Subscription Status" = 'Yes' AND "Previous Purchases" >= 30 THEN 3 WHEN "Subscription Status" = 'Yes' OR "Previous Purchases" >= 30 THEN 2 ELSE 1 END AS L分
    FROM customer_full
)
SELECT M分 + F分 + L分 AS 综合得分, COUNT(*) AS 人数,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) || '%' AS 占比
FROM scored
GROUP BY 综合得分
ORDER BY 综合得分;
