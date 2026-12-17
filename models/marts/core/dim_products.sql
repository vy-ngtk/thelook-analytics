-- Grain: one row per product.
select
    product_id,
    product_name,
    brand,
    category,
    department,
    unit_cost,
    retail_price,
    retail_price - unit_cost                               as list_margin,
    safe_divide(retail_price - unit_cost, retail_price)    as list_margin_pct,
    case
        when retail_price < 25  then '01. <£25'
        when retail_price < 50  then '02. £25-50'
        when retail_price < 100 then '03. £50-100'
        else                         '04. £100+'
    end                                                    as price_band
from {{ ref('stg_thelook__products') }}
