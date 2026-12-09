WITH markets AS (
    SELECT 
        id AS market_id,
        FROM_HEX(REPLACE(json_extract_scalar(marketParams, '$.loanToken'), '0x', '')) AS loan_token
    FROM morpho_blue_multichain.morphoblue_evt_createmarket
    WHERE chain = 'ethereum'
),
supply_monthly AS (
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_supply,
        COUNT(*) AS supply_txs
    FROM morpho_blue_multichain.morphoblue_evt_supply
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1, 2
),
borrow_monthly AS (
    SELECT 
        date_trunc('month', evt_block_time) AS month,
        id AS market_id,
        SUM(CAST(assets AS DOUBLE)) AS raw_borrow,
        COUNT(*) AS borrow_txs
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
        COALESCE(b.raw_borrow, 0) AS raw_borrow,
        COALESCE(s.supply_txs, 0) + COALESCE(b.borrow_txs, 0) AS total_txs
    FROM supply_monthly s
    FULL OUTER JOIN borrow_monthly b 
        ON s.market_id = b.market_id 
        AND s.month = b.month
),
market_participants AS (
    SELECT 
        id AS market_id,
        COUNT(DISTINCT caller) AS supplier_positions
    FROM morpho_blue_multichain.morphoblue_evt_supply
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1
),
market_borrowers AS (
    SELECT 
        id AS market_id,
        COUNT(DISTINCT onBehalf) AS borrower_positions
    FROM morpho_blue_multichain.morphoblue_evt_borrow
    WHERE chain = 'ethereum'
      AND evt_block_time >= TIMESTAMP '2024-01-01'
    GROUP BY 1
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
usd_flows AS (
    SELECT 
        SUM((cm.raw_supply / POWER(10, COALESCE(lt.decimals, 18))) * p.avg_price) / 1e9 AS supply_b,
        SUM((cm.raw_borrow / POWER(10, COALESCE(lt.decimals, 18))) * p.avg_price) / 1e9 AS borrow_b,
        SUM(cm.total_txs) AS core_txs
    FROM markets m
    INNER JOIN combined_monthly cm ON m.market_id = cm.market_id
    LEFT JOIN tokens.erc20 lt ON m.loan_token = lt.contract_address AND lt.blockchain = 'ethereum'
    LEFT JOIN monthly_prices p ON m.loan_token = p.contract_address AND cm.month = p.month
)
SELECT 
    (SELECT COUNT(DISTINCT market_id) FROM market_participants) AS markets_with_supply_since_2024,
    ROUND(u.supply_b, 2) AS cumulative_supply_flow_billions_usd,
    ROUND(u.borrow_b, 2) AS cumulative_borrow_flow_billions_usd,
    u.core_txs AS total_core_transactions,
    (SELECT SUM(supplier_positions) FROM market_participants) AS total_supplier_market_positions,
    (SELECT SUM(borrower_positions) FROM market_borrowers) AS total_borrower_market_positions
FROM usd_flows u
