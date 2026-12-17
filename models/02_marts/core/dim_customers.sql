-- Grain: one row per customer, with lifetime order behaviour.
with users as (
    select * from {{ ref('stg_thelook__users') }}
),

customer_orders as (
    select
        user_id,
        min(ordered_at)                                    as first_order_at,
        max(ordered_at)                                    as last_order_at,
        count(distinct order_id)                           as lifetime_orders,
        sum(case when not is_cancelled and not is_returned
                 then sale_price else 0 end)               as lifetime_net_revenue,
        sum(case when not is_cancelled and not is_returned
                 then gross_margin else 0 end)             as lifetime_gross_margin
    from {{ ref('fct_order_items') }}
    group by user_id
)

select
    users.*,
    customer_orders.first_order_at,
    customer_orders.last_order_at,
    coalesce(customer_orders.lifetime_orders, 0)           as lifetime_orders,
    coalesce(customer_orders.lifetime_net_revenue, 0)      as lifetime_net_revenue,
    coalesce(customer_orders.lifetime_gross_margin, 0)     as lifetime_gross_margin,
    case
        when customer_orders.lifetime_orders is null then 'never purchased'
        when customer_orders.lifetime_orders = 1     then 'one-time'
        else                                              'repeat'
    end                                                    as customer_lifestage
from users
left join customer_orders using (user_id)
