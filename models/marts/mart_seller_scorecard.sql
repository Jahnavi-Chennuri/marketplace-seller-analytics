-- One row per seller: volume, delivery, review and cancellation metrics,
-- plus a 0-100 health score that ranks sellers against each other.
--
-- Health score weights (percentile ranks, so each part is 0 to 1):
--   35% low late-delivery rate
--   35% high average review
--   15% low share of 1-2 star reviews
--   15% low cancellation rate
-- Sellers with fewer than `min_orders_for_score` orders are not scored,
-- because a few orders aren't enough to judge them fairly.

{% set min_orders = var('min_orders_for_score', 10) %}

with seller_orders as (
    -- one row per seller per order (an order can contain several items
    -- from the same seller; we count the order once)
    select
        seller_id,
        seller_state,
        order_id,
        any_value(order_status)        as order_status,
        any_value(purchased_at)        as purchased_at,
        any_value(is_late)             as is_late,
        bool_or(shipped_after_limit)   as shipped_after_limit,
        any_value(review_score)        as review_score,
        sum(item_value)                as seller_order_value
    from {{ ref('fct_order_items') }}
    group by seller_id, seller_state, order_id
),

metrics as (
    select
        seller_id,
        seller_state,
        count(*)                                                       as orders,
        sum(seller_order_value)                                        as gmv,
        avg(case when is_late is not null then is_late::int end)       as late_rate,
        avg(case when shipped_after_limit is not null
                 then shipped_after_limit::int end)                    as late_handover_rate,
        avg(review_score)                                              as avg_review,
        avg(case when review_score is not null
                 then (review_score <= 2)::int end)                    as bad_review_rate,
        avg((order_status in ('canceled', 'unavailable'))::int)        as cancel_rate,
        min(purchased_at)                                              as first_sale_at,
        max(purchased_at)                                              as last_sale_at
    from seller_orders
    group by seller_id, seller_state
),

scored as (
    select
        *,
        round(100 * (
              0.35 * (1 - percent_rank() over (order by coalesce(late_rate, 0)))
            + 0.35 * percent_rank() over (order by coalesce(avg_review, 0))
            + 0.15 * (1 - percent_rank() over (order by coalesce(bad_review_rate, 0)))
            + 0.15 * (1 - percent_rank() over (order by cancel_rate))
        ), 1) as health_score
    from metrics
    where orders >= {{ min_orders }}
)

select
    m.*,
    s.health_score,
    case
        when s.health_score is null then 'Too new to score'
        when s.health_score >= 70  then 'Healthy'
        when s.health_score >= 40  then 'Watch'
        else 'At risk'
    end as health_tier
from metrics as m
left join scored as s using (seller_id)
