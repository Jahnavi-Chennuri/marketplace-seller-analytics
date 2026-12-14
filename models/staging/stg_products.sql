-- Products with English category names. Two categories have no translation
-- in the source, so we fall back to the Portuguese name.
select
    p.product_id,
    coalesce(t.product_category_name_english, p.product_category_name, 'unknown') as category,
    p.product_name_lenght        as name_length,         -- source column is misspelled
    p.product_description_lenght as description_length,  -- source column is misspelled
    p.product_photos_qty         as photos_qty,
    p.product_weight_g           as weight_g,
    p.product_length_cm          as length_cm,
    p.product_height_cm          as height_cm,
    p.product_width_cm           as width_cm
from {{ source('olist', 'products') }} as p
left join {{ source('olist', 'category_translation') }} as t
    on p.product_category_name = t.product_category_name
