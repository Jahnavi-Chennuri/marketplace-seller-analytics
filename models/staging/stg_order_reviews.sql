-- One review per order. The raw data has a few orders with more than one
-- review, so we keep the most recently answered one.
select
    review_id,
    order_id,
    review_score,
    review_comment_message is not null         as has_comment,
    cast(review_creation_date as timestamp)    as review_created_at,
    cast(review_answer_timestamp as timestamp) as review_answered_at
from {{ source('olist', 'order_reviews') }}
qualify row_number() over (
    partition by order_id
    order by review_answer_timestamp desc, review_creation_date desc, review_id
) = 1
