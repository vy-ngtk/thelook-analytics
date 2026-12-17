-- Grain: one row per category per month.
-- Answers: how are volume, realised price, discount depth and margin moving by category?
with items as (
    select * from {{ ref('fct_order_items') }}
    where not is_cancelled
),

products as (
    select product_id, category, department from {{ ref('dim_products') }}
)

select
    date_trunc(items.order_date, month)                          as order_month,
    products.department,
    products.category,

    count(*)                                                     as units_sold,
    countif(items.is_returned)                                   as units_returned,
    safe_divide(countif(items.is_returned), count(*))            as return_rate,

    sum(items.sale_price)                                        as gross_revenue,
    sum(if(items.is_returned, 0, items.sale_price))              as net_revenue,
    sum(if(items.is_returned, 0, items.gross_margin))            as net_gross_margin,
    safe_divide(sum(if(items.is_returned, 0, items.gross_margin)),
                sum(if(items.is_returned, 0, items.sale_price))) as net_margin_pct,

    safe_divide(sum(items.sale_price), count(*))                 as avg_realised_price,
    safe_divide(sum(items.discount_amount),
                sum(items.retail_price))                         as avg_discount_depth

from items
left join products using (product_id)
group by 1, 2, 3
