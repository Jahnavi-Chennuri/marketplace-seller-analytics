-- One row per item sold. This is the main table for seller and product
-- analysis, since one order can include items from several sellers.
select
    i.order_item_key,
    i.order_id,
    i.order_item_id,
    i.seller_id,
    i.product_id,
    p.category,
    o.customer_unique_id,
    o.customer_state,
    s.state                     as seller_state,
    o.order_status,
    o.purchased_at,
    o.order_month,
    i.shipping_limit_at,
    o.shipped_at,
    o.delivered_at,
    o.estimated_delivery_date,
    o.shipped_at > i.shipping_limit_at as shipped_after_limit,
    o.delivery_days,
    o.is_late,
    o.days_late,
    i.price,
    i.freight_value,
    i.price + i.freight_value   as item_value,
    o.review_score
from {{ ref('stg_order_items') }} as i
join {{ ref('fct_orders') }}       as o on i.order_id = o.order_id
left join {{ ref('dim_products') }} as p on i.product_id = p.product_id
left join {{ ref('dim_sellers') }}  as s on i.seller_id = s.seller_id
