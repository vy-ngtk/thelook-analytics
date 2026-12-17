-- Singular test: net revenue can never exceed gross revenue in any category-month.
select *
from {{ ref('mart_pricing__category_monthly') }}
where net_revenue > gross_revenue
