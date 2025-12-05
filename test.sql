#1) Count of purchases per month (exclude refunded purchases)

-- Purchases that were never refunded
SELECT
  DATE_TRUNC('month', purchase_time) AS month,
  COUNT(*)                          AS purchase_cnt
FROM transactions
WHERE refund_time IS NULL
GROUP BY 1
ORDER BY 1;

#2) How many stores received ≥5 orders in October 2020?

-- Count orders per store in Oct-2020, then count qualifying stores
WITH oct_store_orders AS (
  SELECT store_id, COUNT(*) AS orders_in_oct
  FROM transactions
  WHERE purchase_time >= DATE '2020-10-01'
    AND purchase_time <  DATE '2020-11-01'
  GROUP BY store_id
)
SELECT COUNT(*) AS stores_with_5_or_more
FROM oct_store_orders
WHERE orders_in_oct >= 5;

#3) For each store, the shortest interval (minutes) from purchase to refund

-- Only refunded rows; get difference and take per-store minimum
SELECT
  store_id,
  MIN(EXTRACT(EPOCH FROM (refund_time - purchase_time)) / 60.0) AS shortest_minutes_to_refund
FROM transactions
WHERE refund_time IS NOT NULL
GROUP BY store_id
ORDER BY store_id;

#4) gross_transaction_value of every store’s first order

-- First order = earliest purchase_time in that store
WITH ranked AS (
  SELECT
    t.*,
    ROW_NUMBER() OVER (PARTITION BY store_id ORDER BY purchase_time) AS rn
  FROM transactions t
)
SELECT store_id, gross_transaction_value
FROM ranked
WHERE rn = 1
ORDER BY store_id;

#5) Most popular item name that buyers order on their first purchase

-- Find each buyer’s first purchase, then tally item_name
WITH first_buy AS (
  SELECT
    t.buyer_id, t.store_id, t.item_id,
    ROW_NUMBER() OVER (PARTITION BY buyer_id ORDER BY purchase_time) AS rn
  FROM transactions t
),
first_only AS (
  SELECT buyer_id, store_id, item_id
  FROM first_buy
  WHERE rn = 1
)
SELECT
  i.item_name,
  COUNT(*) AS times_ordered_on_first_purchase
FROM first_only f
JOIN items i
  ON i.store_id = f.store_id
 AND i.item_id  = f.item_id
GROUP BY i.item_name
ORDER BY times_ordered_on_first_purchase DESC, i.item_name
LIMIT 1;   

#6) Flag whether the refund can be processed (refund within 72 hours of purchase)
Expectation in prompt: only 1 of the 3 refunds qualifies.

-- 1 = refundable (≤72 hours), 0 = not refundable or not refunded
SELECT
  t.*,
  CASE
    WHEN refund_time IS NOT NULL
     AND refund_time <= purchase_time + INTERVAL '72 hours'
      THEN 1
    ELSE 0
  END AS refund_processable
FROM transactions t;

#7) Rank purchases by buyer and return only the second purchase per buyer (ignore refunds)

-- “Ignore refunds” = just use purchase order; no filtering on refund_time
WITH ranked AS (
  SELECT
    t.*,
    ROW_NUMBER() OVER (PARTITION BY buyer_id ORDER BY purchase_time) AS purchase_rank
  FROM transactions t
)
SELECT *
FROM ranked
WHERE purchase_rank = 2
ORDER BY buyer_id, purchase_time;

#8) Find the second transaction time per buyer (don’t use MIN/MAX)

-- Same windowing idea; select only the timestamp 
WITH ranked AS (
  SELECT
    buyer_id,
    purchase_time,
    ROW_NUMBER() OVER (PARTITION BY buyer_id ORDER BY purchase_time) AS rn
  FROM transactions
)
SELECT buyer_id, purchase_time AS second_transaction_time
FROM ranked
WHERE rn = 2
ORDER BY buyer_id;
