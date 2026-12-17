# thelook-analytics

An analytics engineering project on BigQuery and dbt. It turns raw e-commerce data into tested, documented models for commercial and pricing analysis.

Built on Google's public [`thelook_ecommerce`](https://console.cloud.google.com/marketplace/product/bigquery-public-data/thelook-ecommerce) dataset, a fictional clothing retailer with orders, products and customers.

## Why this project

Most of my day job is building the reporting layer that commercial teams run on. This repo shows that work end to end, in the open: layered models, tests, incremental loading, CI, and a pricing mart that answers real commercial questions.

## Architecture

| Folder | Materialised as | Job |
|---|---|---|
| `models/00_staging` | views | 1:1 with each source table: renamed, typed, PII dropped |
| `models/01_intermediate` | ephemeral | Order items joined to product and order context; margin and discount worked out once |
| `models/02_marts/core` | tables (fact is incremental) | `fct_order_items`, `dim_products`, `dim_customers` |
| `models/02_marts/pricing` | tables | Category × month, and department × price band |

## How the code runs

dbt doesn't run files in folder order. It reads every `ref()` in the SQL, builds a dependency graph (DAG) and runs each model once everything upstream has finished. Independent models run in parallel.

```mermaid
flowchart TD
    subgraph SRC["bigquery-public-data.thelook_ecommerce"]
        s_users[("users")]
        s_orders[("orders")]
        s_items[("order_items")]
        s_products[("products")]
    end

    subgraph STG["00_staging · views"]
        stg_users["stg_thelook__<br>users"]
        stg_orders["stg_thelook__<br>orders"]
        stg_items["stg_thelook__<br>order_items"]
        stg_products["stg_thelook__<br>products"]
    end

    subgraph INT["01_intermediate · ephemeral"]
        int_enriched["int_order_items__<br>enriched"]
    end

    subgraph CORE["02_marts/core"]
        fct["fct_order_items<br>(incremental)"]
        dim_products["dim_products"]
        dim_customers["dim_customers"]
    end

    subgraph PRICING["02_marts/pricing"]
        mart_cat["mart_pricing__<br>category_monthly"]
        mart_band["mart_pricing__<br>price_band_performance"]
    end

    snap["snap_products<br>(snapshot)"]

    s_users --> stg_users
    s_orders --> stg_orders
    s_items --> stg_items
    s_products --> stg_products

    stg_orders --> int_enriched
    stg_items --> int_enriched
    stg_products --> int_enriched
    int_enriched --> fct

    stg_products --> dim_products
    stg_products --> snap
    stg_users --> dim_customers
    fct --> dim_customers

    fct --> mart_cat
    fct --> mart_band
    dim_products --> mart_cat
    dim_products --> mart_band
```

In a `dbt build`, that works out as:

1. **Staging views** build in parallel, each followed by its tests. A failing test skips everything downstream.
2. **`int_order_items__enriched`** never becomes a table. It's ephemeral, so dbt compiles it into `fct_order_items` as a CTE.
3. **`dim_products` and `snap_products`** only need products staging, so they run alongside the fact table.
4. **`fct_order_items`** waits for orders, order items and products staging.
5. **`dim_customers`** waits for users staging and the fact table, because it sums lifetime revenue from it.
6. **The fact table's relationship tests** wait until both dimensions exist.
7. **The pricing marts** build last, followed by the singular revenue test.

To see the graph yourself: `dbt docs generate && dbt docs serve` opens it as a clickable lineage view, and `dbt ls -s +mart_pricing__category_monthly` lists a model and everything upstream of it.

## Modelling decisions

| Model | Grain | Why |
|---|---|---|
| `fct_order_items` | one row per order item | Lowest grain that carries price, so every margin metric rolls up from here without fan-out |
| `dim_products` | one row per product | Price band lives here so all marts band products the same way |
| `dim_customers` | one row per customer | Lifetime metrics computed once, not in every dashboard |
| `mart_pricing__*` | category × month, department × price band | Pre-aggregated for BI tools; returns netted out of revenue and margin |

**Trade-offs**
- **Incremental with a 16-day lookback.** Returns and cancellations can arrive up to about two weeks after the order, so a pure append would understate returns. The lookback (`var: lookback_days`) re-merges recent rows. A longer window is more accurate but costs more.
- **Partition by month, not day.** At this data volume, daily partitions would be tiny. Google advises against partitions much under about 1 GB, and monthly still prunes well for the date ranges the marts use.
- **Ephemeral intermediate layer.** It's only used by one fact model, so there's no reason to store it.
- **PII is dropped at staging**, so it can never leak into a mart.

## Testing

- Generic tests: primary keys (`unique`, `not_null`), foreign keys (`relationships`) and accepted values on statuses and lifestages
- `dbt_utils` tests: value ranges on prices and rates, and unique column combinations on mart grains
- Singular test: net revenue never exceeds gross revenue

## CI

Every pull request runs `dbt build` against an isolated BigQuery dataset (`dbt_ci_<run_id>`) via GitHub Actions, then drops it. See `.github/workflows/dbt_ci.yml`.

## Run it yourself

```bash
pip install "dbt-core~=1.11.0" "dbt-bigquery~=1.11.0"
gcloud auth application-default login
cp profiles.yml.example ~/.dbt/profiles.yml   # set your GCP project
dbt deps
dbt build
dbt docs generate && dbt docs serve
```

A BigQuery sandbox (free, no billing) is enough for this project. Sandbox tables expire after 60 days.

## What I'd add next

- **A Looker semantic layer on the marts.** LookML views for `fct_order_items`, `dim_products` and `dim_customers`, joined in one explore, with net revenue, gross margin, margin % and return rate defined once as measures. dbt would own the tables, and Looker the business definitions.
- **Choose where the gold layer sits.** The pricing summaries could stay as dbt marts in the warehouse, or move into Looker as aggregate tables, using aggregate awareness over the fact table. Warehouse marts can be reused by any tool and are tested in CI. Looker aggregates keep one tool in charge of definitions and let ad-hoc questions fall back to the fact table. The right answer depends on how the team defines its gold layer and who consumes it, so I'd build both and compare them on cost, freshness and ownership.
- **Source freshness checks** on a real, regularly loaded source.
