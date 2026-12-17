-- Grain: one row per order item, joined to its product and order context.
with items as (
    select * from {{ ref('stg_thelook__order_items') }}
),

products as (
    select * from {{ ref('stg_thelook__products') }}
),

orders as (
    select order_id, order_status from {{ ref('stg_thelook__orders') }}
)

select
    items.order_item_id,
    items.order_id,
    items.user_id,
    items.product_id,
    items.item_status,
    orders.order_status,
    items.ordered_at,
    date(items.ordered_at)                                   as order_date,
    items.returned_at,
    items.returned_at is not null                            as is_returned,
    items.item_status = 'cancelled'                          as is_cancelled,

    items.sale_price,
    products.retail_price,
    products.unit_cost,
    items.sale_price - products.unit_cost                    as gross_margin,
    safe_divide(items.sale_price - products.unit_cost,
                items.sale_price)                            as gross_margin_pct,
    products.retail_price - items.sale_price                 as discount_amount

from items
left join products using (product_id)
left join orders   using (order_id)
