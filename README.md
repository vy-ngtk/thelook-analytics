# thelook-analytics

An analytics engineering project on BigQuery and dbt. It turns raw e-commerce data into tested, documented models for commercial and pricing analysis.

Built on Google's public [`thelook_ecommerce`](https://console.cloud.google.com/marketplace/product/bigquery-public-data/thelook-ecommerce) dataset, a fictional clothing retailer with orders, products and customers.

## Why this project

Most of my day job is building the reporting layer that commercial teams run on. This repo shows that work end to end, in the open: layered models, tests, incremental loading, CI, and a pricing mart that answers real commercial questions.

## Architecture

```
bigquery-public-data.thelook_ecommerce
        │
        ▼
 staging      stg_thelook__*            1:1 with source · renamed, typed, PII dropped · views
        │
        ▼
 intermediate int_order_items__enriched  item + product + order context, margin and discount · ephemeral
        │
        ▼
 marts/core     fct_order_items          incremental (merge), partitioned by month, clustered
                dim_products             price band, list margin
                dim_customers            lifetime value, lifestage
        │
        ▼
 marts/pricing  mart_pricing__category_monthly        price, discount depth, returns and margin by month
                mart_pricing__price_band_performance  where in the price ladder margin is made or lost
```

## Modelling decisions

| Model | Grain | Why |
|---|---|---|
| `fct_order_items` | one row per order item | Lowest grain that carries price, so every margin metric rolls up from here without fan-out |
| `dim_products` | one row per product | Price band lives here so all marts band products the same way |
| `dim_customers` | one row per customer | Lifetime metrics computed once, not in every dashboard |
| `mart_pricing__*` | category × month, department × price band | Pre-aggregated for BI tools; returns netted out of revenue and margin |

**Trade-offs**
- **Incremental with a 3-day lookback.** Returns and cancellations arrive after the order, so a pure append would understate returns. The lookback (`var: lookback_days`) re-merges recent rows. A longer window is more accurate but costs more.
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

- An exposures file linking marts to a Looker or Looker Studio dashboard
- Source freshness checks on a real, regularly loaded source
- The dbt Semantic Layer (MetricFlow) for net revenue and margin metrics
