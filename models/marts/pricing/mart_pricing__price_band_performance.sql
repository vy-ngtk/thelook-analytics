-- Grain: one row per department x price band.
-- Answers: where in the price ladder do we make our margin, and where do returns erode it?
with items as (
    select * from {{ ref('fct_order_items') }}
    where not is_cancelled
),

products as (
    select product_id, department, price_band from {{ ref('dim_products') }}
)

select
    products.department,
    products.price_band,
    count(*)                                                     as units_sold,
    sum(if(items.is_returned, 0, items.sale_price))              as net_revenue,
    sum(if(items.is_returned, 0, items.gross_margin))            as net_gross_margin,
    safe_divide(sum(if(items.is_returned, 0, items.gross_margin)),
                sum(if(items.is_returned, 0, items.sale_price))) as net_margin_pct,
    safe_divide(countif(items.is_returned), count(*))            as return_rate,
    safe_divide(
        sum(if(items.is_returned, 0, items.gross_margin)),
        sum(sum(if(items.is_returned, 0, items.gross_margin)))
            over (partition by products.department)
    )                                                            as share_of_department_margin
from items
left join products using (product_id)
group by 1, 2
