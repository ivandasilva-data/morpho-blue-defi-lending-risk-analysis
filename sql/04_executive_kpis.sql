WITH markets AS (
    SELECT 
        id AS market_id,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.loanToken'), '0x', '')) AS loan_token
    FROM morpho_blue_multichain.morphoblue_evt_createmarket
    WHERE chain = 'ethereum'
),
supply_stats AS (
    SELECT 
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_supply,
        COUNT(*) AS supply_txs,
        COUNT(DISTINCT caller) AS unique_suppliers
    FROM morpho_blue_multichain.morphoblue_evt_supply
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1
),
borrow_stats AS (
    SELECT 
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_borrow,
        COUNT(*) AS borrow_txs,
        COUNT(DISTINCT onBehalf) AS unique_borrowers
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
    COUNT(DISTINCT m.market_id) AS active_markets,
    ROUND(SUM((s.raw_supply / POWER(10, COALESCE(lt.decimals, 18))) * p.recent_price) / 1e9, 2) AS cumulative_supply_billions_usd,
    ROUND(SUM((COALESCE(b.raw_borrow, 0) / POWER(10, COALESCE(lt.decimals, 18))) * p.recent_price) / 1e9, 2) AS cumulative_borrow_billions_usd,
    SUM(s.supply_txs) + SUM(COALESCE(b.borrow_txs, 0)) AS total_core_transactions,
    SUM(s.unique_suppliers) AS market_supplier_positions,
    SUM(COALESCE(b.unique_borrowers, 0)) AS market_borrower_positions
FROM markets m
INNER JOIN supply_stats s ON m.market_id = s.market_id
LEFT JOIN borrow_stats b ON m.market_id = b.market_id
LEFT JOIN tokens.erc20 lt 
    ON m.loan_token = lt.contract_address AND lt.blockchain = 'ethereum'
LEFT JOIN latest_prices p 
    ON m.loan_token = p.contract_address
