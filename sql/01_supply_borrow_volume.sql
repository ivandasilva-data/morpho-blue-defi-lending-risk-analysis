WITH markets AS (
    SELECT 
        id AS market_id,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.loanToken'), '0x', '')) AS loan_token
    FROM morpho_blue_multichain.morphoblue_evt_createmarket
    WHERE chain = 'ethereum'
),
raw_monthly AS (
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        'Supply' AS action,
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS total_raw_amount
    FROM morpho_blue_multichain.morphoblue_evt_supply
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1, 2, 3
    
    UNION ALL
    
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        'Borrow' AS action,
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS total_raw_amount
    FROM morpho_blue_multichain.morphoblue_evt_borrow
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1, 2, 3
),
token_monthly AS (
    SELECT 
        r.month,
        r.action,
        m.loan_token,
        SUM(r.total_raw_amount) AS raw_amount
    FROM raw_monthly r
    INNER JOIN markets m ON r.market_id = m.market_id
    GROUP BY 1, 2, 3
),
monthly_prices AS (
    SELECT 
        date_trunc('month', minute) AS month,
        contract_address,
        AVG(price) AS avg_price
    FROM prices.usd
    WHERE blockchain = 'ethereum'
      AND minute >= TIMESTAMP '2024-01-01'
      AND contract_address IN (SELECT DISTINCT loan_token FROM markets)
    GROUP BY 1, 2
)
SELECT 
    tm.month,
    tm.action,
    ROUND(SUM((tm.raw_amount / POWER(10, COALESCE(t.decimals, 18))) * p.avg_price) / 1e9, 2) AS volume_billions_usd
FROM token_monthly tm
LEFT JOIN tokens.erc20 t 
    ON tm.loan_token = t.contract_address
    AND t.blockchain = 'ethereum'
LEFT JOIN monthly_prices p 
    ON tm.loan_token = p.contract_address
    AND tm.month = p.month
GROUP BY 1, 2
ORDER BY 1 ASC, 2 DESC
