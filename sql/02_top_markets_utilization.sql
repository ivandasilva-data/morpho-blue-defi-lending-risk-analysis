WITH markets AS (
    SELECT 
        id AS market_id,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.loanToken'), '0x', '')) AS loan_token,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.collateralToken'), '0x', '')) AS collateral_token,
        CAST(json_extract_scalar(marketParams, '$.lltv') AS DOUBLE) / 1e18 * 100 AS lltv_pct
    FROM morpho_blue_multichain.morphoblue_evt_createmarket
    WHERE chain = 'ethereum'
),
supply_monthly AS (
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_supply
    FROM morpho_blue_multichain.morphoblue_evt_supply
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1, 2
),
borrow_monthly AS (
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_borrow
    FROM morpho_blue_multichain.morphoblue_evt_borrow
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1, 2
),
combined_monthly AS (
    SELECT 
        COALESCE(s.month, b.month) AS month,
        COALESCE(s.market_id, b.market_id) AS market_id,
        COALESCE(s.raw_supply, 0) AS raw_supply,
        COALESCE(b.raw_borrow, 0) AS raw_borrow
    FROM supply_monthly s
    FULL OUTER JOIN borrow_monthly b 
        ON s.market_id = b.market_id 
        AND s.month = b.month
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
),
market_totals AS (
    SELECT 
        m.market_id,
        m.loan_token,
        m.collateral_token,
        m.lltv_pct,
        SUM((cm.raw_supply / POWER(10, COALESCE(lt.decimals, 18))) * p.avg_price) AS supply_usd,
        SUM((cm.raw_borrow / POWER(10, COALESCE(lt.decimals, 18))) * p.avg_price) AS borrow_usd,
        SUM(cm.raw_supply) AS total_raw_supply,
        SUM(cm.raw_borrow) AS total_raw_borrow
    FROM markets m
    INNER JOIN combined_monthly cm ON m.market_id = cm.market_id
    LEFT JOIN tokens.erc20 lt ON m.loan_token = lt.contract_address AND lt.blockchain = 'ethereum'
    LEFT JOIN monthly_prices p ON m.loan_token = p.contract_address AND cm.month = p.month
    GROUP BY 1, 2, 3, 4
)
SELECT 
    COALESCE(lt.symbol, 'Unknown') || ' / ' || COALESCE(ct.symbol, 'No Collateral') AS market_pair,
    ROUND(mt.lltv_pct, 1) AS max_ltv_pct,
    ROUND(mt.supply_usd / 1e9, 2) AS cumulative_supply_billions_usd,
    ROUND(mt.borrow_usd / 1e9, 2) AS cumulative_borrow_billions_usd,
    ROUND(mt.total_raw_borrow * 100.0 / NULLIF(mt.total_raw_supply, 0), 1) AS cumulative_borrow_to_supply_flow_ratio_pct
FROM market_totals mt
LEFT JOIN tokens.erc20 lt ON mt.loan_token = lt.contract_address AND lt.blockchain = 'ethereum'
LEFT JOIN tokens.erc20 ct ON mt.collateral_token = ct.contract_address AND ct.blockchain = 'ethereum'
WHERE mt.supply_usd > 100000000
ORDER BY cumulative_supply_billions_usd DESC
LIMIT 15
