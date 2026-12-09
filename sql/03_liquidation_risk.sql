WITH markets AS (
    SELECT 
        id AS market_id,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.loanToken'), '0x', '')) AS loan_token,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.collateralToken'), '0x', '')) AS collateral_token
    FROM morpho_blue_multichain.morphoblue_evt_createmarket
    WHERE chain = 'ethereum'
),
liq_monthly AS (
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        id AS market_id,
        COUNT(*) AS liquidation_count,
        SUM(CAST(seizedAssets AS DOUBLE)) AS raw_seized_collateral
    FROM morpho_blue_multichain.morphoblue_evt_liquidate
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1, 2
),
collateral_monthly AS (
    SELECT 
        l.month,
        m.collateral_token,
        SUM(l.liquidation_count) AS liq_events,
        SUM(l.raw_seized_collateral) AS total_raw_seized
    FROM liq_monthly l
    INNER JOIN markets m ON l.market_id = m.market_id
    GROUP BY 1, 2
),
monthly_prices AS (
    SELECT 
        date_trunc('month', minute) AS month,
        contract_address,
        AVG(price) AS avg_price
    FROM prices.usd
    WHERE blockchain = 'ethereum'
      AND minute >= TIMESTAMP '2024-01-01'
      AND contract_address IN (SELECT DISTINCT collateral_token FROM markets)
    GROUP BY 1, 2
)
SELECT 
    cm.month,
    SUM(cm.liq_events) AS total_liquidations,
    ROUND(SUM((cm.total_raw_seized / POWER(10, COALESCE(t.decimals, 18))) * p.avg_price) / 1e6, 2) AS seized_collateral_millions_usd
FROM collateral_monthly cm
LEFT JOIN tokens.erc20 t 
    ON cm.collateral_token = t.contract_address
    AND t.blockchain = 'ethereum'
LEFT JOIN monthly_prices p 
    ON cm.collateral_token = p.contract_address
    AND cm.month = p.month
GROUP BY 1
ORDER BY 1 ASC
