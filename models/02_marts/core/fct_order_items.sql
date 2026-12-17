{{
    config(
        materialized = 'incremental',
        unique_key = 'order_item_id',
        incremental_strategy = 'merge',
        partition_by = {'field': 'order_date', 'data_type': 'date', 'granularity': 'month'},
        cluster_by = ['product_id', 'user_id'],
        on_schema_change = 'append_new_columns'
    )
}}

-- Grain: one row per order item.
-- Incremental with a 16-day lookback so late status changes (returns, cancellations) are picked up.

select *
from {{ ref('int_order_items__enriched') }}

{% if is_incremental() %}
where order_date >= (
    select date_sub(max(order_date), interval {{ var('lookback_days', 16) }} day)
    from {{ this }}
)
{% endif %}
