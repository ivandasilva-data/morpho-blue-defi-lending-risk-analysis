# Morpho Blue (Ethereum) — DeFi Lending & Liquidation Risk Analysis

![Static Badge](https://img.shields.io/badge/SQL-DuneSQL-orange) ![Static Badge](https://img.shields.io/badge/Protocol-Morpho_Blue-blue) ![Static Badge](https://img.shields.io/badge/Network-Ethereum-purple)

**Live Interactive Dashboard:** [View on Dune Analytics](https://dune.com/ivan_data/morpho-blue-ethereum-defi-lending-and-liquidation-risk-analysis
)

## Executive Summary
On-chain analysis of **Morpho Blue** on Ethereum (2024–2026) using **DuneSQL** to evaluate protocol liquidity growth, market utilization, and liquidation risk across **1,579 active lending markets**:

* **Protocol Scale:** Cumulative deposits reached **$367.84B** against **$40.89B** in cumulative borrows across **1.58M+ core transactions** and **46,503 unique borrower positions**.
* **Collateral Concentration:** `USDC / cbBTC` leads cumulative supply (**$55.4B**, 6.4% borrow-to-supply ratio), followed by `USDC / WBTC` (**$21.23B**) and `USDC / wstETH` (**$15.29B**). Passive liquidity vaults (*Idle Markets* with 0% LLTV) account for **$28.46B** in unborrowed supply.
* **Stress-Test Resilience:** Liquidation tracking reveals sharp volume spikes during major market drawdowns—most notably **April 2024** (**165 liquidations**, **$28.99M** seized) and **August 2024** (**183 liquidations**, **$29.61M** seized).

---

## Key Findings

### 1. Liquidity Growth: Monthly Supply vs. Borrow
* **Query:** [`sql/01_supply_borrow_volume.sql`](sql/01_supply_borrow_volume.sql)
* Decoded `Supply` and `Borrow` contract events joined with `tokens.erc20` and `prices.usd` (monthly average pricing) show rapid institutional adoption since Q1 2024, scaling from $100M monthly supply in Jan 2024 to multi-billion monthly flows.

### 2. Top Markets & Utilization Ratios
* **Query:** [`sql/02_top_markets_utilization.sql`](sql/02_top_markets_utilization.sql)
* Parsed `marketParams` JSON structures from `CreateMarket` events to map loan/collateral pairs and maximum LLTV thresholds:

| Market Pair | Max LTV | Cumulative Supply | Cumulative Borrow | Borrow / Supply Ratio |
| :--- | :---: | :---: | :---: | :---: |
| **USDC / cbBTC** | 86.0% | **$55.40B** | **$3.56B** | 6.4% |
| **USDC / ETH (Idle)** | 0.0% | $28.46B | $0.00B | 0.0% |
| **USDC / WBTC** | 86.0% | $21.23B | $1.40B | 6.6% |
| **USDC / RLP** | 86.0% | $17.86B | $0.72B | 4.0% |
| **USDC / wstETH** | 86.0% | $15.29B | $1.20B | **7.9%** |

### 3. Liquidation Risk & Collateral Seizures
* **Query:** [`sql/03_liquidation_risk.sql`](sql/03_liquidation_risk.sql)
* Evaluated `Liquidate` events (`seizedAssets`) priced against historical collateral valuations, identifying peak stress events during the April 2024 correction ($28.99M seized) and August 2024 volatility ($29.61M seized).

### 4. Protocol KPIs & Participant Structure
* **Query:** [`sql/04_executive_kpis.sql`](sql/04_executive_kpis.sql)
* Aggregated protocol-wide activity showing **46,503 unique borrower positions** compared to **11,207 supplier positions**, reflecting concentrated vault curation on the supply side and broad retail/institutional demand on the borrow side.

---

## Tech Stack & Methodology
* **Query Engine:** DuneSQL (Trino) over decoded `morpho_blue_multichain` tables (`CreateMarket`, `Supply`, `Borrow`, `Liquidate`).
* **Optimization:** Pre-aggregated raw event volumes by month and market before joining with `tokens.erc20` and `prices.usd` via binary `VARBINARY` (`FROM_HEX`) keys to minimize scan overhead.
* **Limitations:** Cumulative supply/borrow metrics represent gross flow volume rather than point-in-time net TVL; markets with `0% LLTV` represent non-borrowable idle liquidity vaults.
