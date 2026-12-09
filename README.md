# Morpho Blue (Ethereum) — DeFi Lending & Historical Liquidation Analysis

![Static Badge](https://img.shields.io/badge/SQL-DuneSQL-orange) ![Static Badge](https://img.shields.io/badge/Protocol-Morpho_Blue-blue) ![Static Badge](https://img.shields.io/badge/Network-Ethereum-purple)

**Live Interactive Dashboard:** [View on Dune Analytics](https://dune.com/ivan_data/morpho-blue-ethereum-defi-lending-and-liquidation-risk-analysis)

## Executive Summary
On-chain analysis of **Morpho Blue** on Ethereum (2024–2026) using **DuneSQL** to evaluate cumulative deposit/borrow flows, market flow ratios, and historical liquidation activity across **1,579 markets with recorded supply activity since 2024**:

* **Protocol Scale:** Cumulative deposit flows reached **$382.71B** against **$43.61B** in cumulative borrow flows across **1.58M+ core transactions** and **46,504 borrower-market positions**.
* **Market Concentration & High-LTV Pairs:** `USDC / cbBTC` leads cumulative supply flow (**$55.39B**, 6.4% cumulative borrow-to-supply flow ratio), followed by `USDC / WBTC` (**$21.23B**) and `USDC / wstETH` (**$15.29B**). Correlated pairs like `WETH / wstETH` (96.5% Max LTV) show a **26.8%** cumulative borrow-to-supply flow ratio, while passive liquidity vaults (*Idle Markets* with 0% LLTV) account for **$28.45B in cumulative supply flows across 0% LLTV markets**.
* **Historical Liquidation Episodes:** Liquidation tracking reveals sharp volume spikes during major market drawdowns—most notably **April 2024** (**165 liquidations**, **$28.99M** seized) and **August 2024** (**183 liquidations**, **$29.61M** seized).

---

## Key Findings

### 1. Liquidity Growth: Monthly Supply vs. Borrow Flows
* **Query:** [`sql/01_supply_borrow_volume.sql`](sql/01_supply_borrow_volume.sql)
* Decoded `Supply` and `Borrow` contract events joined with `tokens.erc20` and `prices.usd` (monthly average pricing) show rapid growth in supply and borrow activity since Q1 2024, scaling from $100M monthly supply in Jan 2024 to multi-billion monthly flows.

### 2. Top Markets & Cumulative Flow Ratios
* **Query:** [`sql/02_top_markets_utilization.sql`](sql/02_top_markets_utilization.sql)
* Parsed `marketParams` JSON structures from `CreateMarket` events and valued historical flows using monthly average token prices:

| Market Pair | Max LTV | Cumulative Supply Flow | Cumulative Borrow Flow | Cumulative Borrow-to-Supply Flow Ratio |
| :--- | :---: | :---: | :---: | :---: |
| **USDC / cbBTC** | 86.0% | **$55.39B** | **$3.56B** | 6.4% |
| **USDC / ETH (Idle)** | 0.0% | $28.45B | $0.00B | 0.0% |
| **USDC / WBTC** | 86.0% | $21.23B | $1.40B | 6.6% |
| **USDC / RLP** | 86.0% | $17.86B | $0.72B | 4.0% |
| **USDC / wstETH** | 86.0% | $15.29B | $1.20B | 7.9% |
| **WETH / wstETH** | **96.5%** | $11.00B | $2.79B | **26.8%** |

### 3. Historical Liquidation Activity & Collateral Seizures
* **Query:** [`sql/03_liquidation_risk.sql`](sql/03_liquidation_risk.sql)
* Evaluated `Liquidate` events (`seizedAssets`) priced against monthly average collateral valuations, identifying peak stress episodes during the April 2024 correction ($28.99M seized) and August 2024 volatility ($29.61M seized).

### 4. Protocol KPIs & Participant Structure
* **Query:** [`sql/04_executive_kpis.sql`](sql/04_executive_kpis.sql)
* Aggregated protocol-wide activity showing **46,504 borrower-market positions** compared to **11,207 supplier-market positions**, representing **4.15x more borrower-market positions** than supplier-market positions across isolated markets.

---

## Tech Stack & Methodological Limitations
* **Query Engine:** DuneSQL (Trino) over decoded `morpho_blue_multichain` tables (`CreateMarket`, `Supply`, `Borrow`, `Liquidate`).
* **Optimization:** Pre-aggregated raw event volumes by month and market before joining with `tokens.erc20` and `prices.usd` via binary `VARBINARY` (`FROM_HEX`) keys to minimize scan overhead.
* **Cumulative Flow Ratio vs. Point-in-Time Utilization:** Cumulative supply/borrow metrics and their ratio measure gross historical flow volume (excluding `Withdraw` and `Repay` state reconstruction) rather than point-in-time net TVL or active market utilization.
* **Market-Level Participant Counts:** Supplier and borrower position counts reflect distinct addresses per market (`COUNT(DISTINCT ...)` summed across markets) rather than deduplicated protocol-wide individuals.
* **Historical Monthly Pricing & Decimals:** USD valuations use monthly average token prices (`prices.usd`) as an approximation rather than block-by-block pricing, and unmapped ERC-20 tokens default to 18 decimals (**99.7% of Ethereum Morpho Blue markets have verified ERC-20 metadata**).
