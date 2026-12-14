-- One row per order: what was bought, how it was paid, how delivery went,
-- and how the customer rated it.
with items as (
    select
        order_id,
        count(*)                  as item_count,
        count(distinct seller_id) as seller_count,
        sum(price)                as items_value,
        sum(freight_value)        as freight_value
    from {{ ref('stg_order_items') }}
    group by order_id
),

payments as (
    select
        order_id,
        sum(payment_value)                    as payment_value,
        arg_max(payment_type, payment_value)  as main_payment_type,
        max(payment_installments)             as max_installments
    from {{ ref('stg_order_payments') }}
    group by order_id
)

select
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.state                                   as customer_state,
    o.order_status,
    o.purchased_at,
    date_trunc('month', o.purchased_at)       as order_month,
    o.approved_at,
    o.shipped_at,
    o.delivered_at,
    o.estimated_delivery_date,

    -- delivery performance (only for orders that reached the customer)
    date_diff('day', o.purchased_at, o.delivered_at) as delivery_days,
    case when o.delivered_at is not null
         then cast(o.delivered_at as date) > o.estimated_delivery_date
    end                                       as is_late,
    case when o.delivered_at is not null
         then greatest(date_diff('day', o.estimated_delivery_date, cast(o.delivered_at as date)), 0)
    end                                       as days_late,

    -- basket
    coalesce(i.item_count, 0)                 as item_count,
    coalesce(i.seller_count, 0)               as seller_count,
    coalesce(i.items_value, 0)                as items_value,
    coalesce(i.freight_value, 0)              as freight_value,
    coalesce(i.items_value, 0) + coalesce(i.freight_value, 0) as order_value,

    -- payment
    p.payment_value,
    p.main_payment_type,
    p.max_installments,

    -- review
    r.review_score,
    r.has_comment                             as review_has_comment

from {{ ref('stg_orders') }} as o
left join {{ ref('stg_customers') }} as c on o.customer_id = c.customer_id
left join items    as i on o.order_id = i.order_id
left join payments as p on o.order_id = p.order_id
left join {{ ref('stg_order_reviews') }} as r on o.order_id = r.order_id
