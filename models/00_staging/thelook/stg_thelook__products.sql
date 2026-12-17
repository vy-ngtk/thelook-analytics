with source as (
    select * from {{ source('thelook', 'products') }}
)

select
    id                             as product_id,
    name                           as product_name,
    brand,
    category,
    department,
    sku,
    distribution_center_id,
    cast(cost as numeric)          as unit_cost,
    cast(retail_price as numeric)  as retail_price
from source
