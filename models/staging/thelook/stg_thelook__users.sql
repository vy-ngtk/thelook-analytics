with source as (
    select * from {{ source('thelook', 'users') }}
)

-- PII (names, email, street address) deliberately dropped at the staging layer.
select
    id                 as user_id,
    age,
    gender,
    country,
    state,
    city,
    traffic_source,
    created_at         as signed_up_at
from source
