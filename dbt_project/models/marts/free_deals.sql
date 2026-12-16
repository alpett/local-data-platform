SELECT
hk_deal_h,
hk_game_h,
store_name,
title,
sale_price,
normal_price,
metacritic_score,
steam_rating_percent,
release_date
FROM {{ ref('current_deals') }}
WHERE sale_price = 0