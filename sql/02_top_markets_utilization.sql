WITH markets AS (
    SELECT 
        id AS market_id,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.loanToken'), '0x', '')) AS loan_token,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.collateralToken'), '0x', '')) AS collateral_token,
        CAST(json_extract_scalar(marketParams, '$.lltv') AS DOUBLE) / 1e18 * 100 AS lltv_pct
    FROM morpho_blue_multichain.morphoblue_evt_createmarket
    WHERE chain = 'ethereum'
),
supply_by_market AS (
    SELECT 
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_supply
    FROM morpho_blue_multichain.morphoblue_evt_supply
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1
),
borrow_by_market AS (
    SELECT 
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_borrow
    FROM morpho_blue_multichain.morphoblue_evt_borrow
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1
),
latest_prices AS (
    SELECT 
        contract_address,
        AVG(price) AS recent_price
    FROM prices.usd
    WHERE blockchain = 'ethereum'
      AND minute >= NOW() - INTERVAL '7' DAY
      AND contract_address IN (SELECT DISTINCT loan_token FROM markets)
    GROUP BY 1
)
SELECT 
    COALESCE(lt.symbol, 'Unknown') || ' / ' || COALESCE(ct.symbol, 'No Collateral') AS market_pair,
    ROUND(m.lltv_pct, 1) AS max_ltv_pct,
    ROUND((s.raw_supply / POWER(10, COALESCE(lt.decimals, 18))) * p.recent_price / 1e9, 2) AS total_supply_billions_usd,
    ROUND((COALESCE(b.raw_borrow, 0) / POWER(10, COALESCE(lt.decimals, 18))) * p.recent_price / 1e9, 2) AS total_borrow_billions_usd,
    ROUND(COALESCE(b.raw_borrow, 0) * 100.0 / NULLIF(s.raw_supply, 0), 1) AS borrow_to_supply_ratio_pct
FROM markets m
INNER JOIN supply_by_market s ON m.market_id = s.market_id
LEFT JOIN borrow_by_market b ON m.market_id = b.market_id
LEFT JOIN tokens.erc20 lt 
    ON m.loan_token = lt.contract_address AND lt.blockchain = 'ethereum'
LEFT JOIN tokens.erc20 ct 
    ON m.collateral_token = ct.contract_address AND ct.blockchain = 'ethereum'
LEFT JOIN latest_prices p 
    ON m.loan_token = p.contract_address
WHERE (s.raw_supply / POWER(10, COALESCE(lt.decimals, 18))) * p.recent_price > 100000000
ORDER BY total_supply_billions_usd DESC
LIMIT 15
