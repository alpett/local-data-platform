WITH deals_with_min AS (
    SELECT
        *,
        MIN(sale_price) OVER (PARTITION BY hk_game_h) AS min_price
    FROM {{ ref('current_deals') }}
),

cheapest_deals AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY hk_game_h, store_name
            ORDER BY hk_deal_h
        ) AS rn
    FROM deals_with_min
    WHERE sale_price = min_price
)

SELECT
    hk_deal_h,
    hk_game_h,
    title,
    store_name,
    sale_price,
    normal_price,
    sale_price_eur,
    normal_price_eur,
    savings,
    metacritic_score,
    steam_rating_percent,
    release_date
FROM cheapest_deals
WHERE rn = 1