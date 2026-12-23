WITH deal_latest AS (
    SELECT DISTINCT ON (s.hk_deal_h)
        s.hk_deal_h,
        s.store_id,
        s.sale_price,
        s.normal_price,
        s.savings
    FROM {{ ref('deal_s') }} s
    INNER JOIN {{ ref('deal_rts') }} r
        ON r.hk_deal_h = s.hk_deal_h
    WHERE r.ldts = (SELECT MAX(ldts) FROM {{ ref('deal_rts') }})
    ORDER BY s.hk_deal_h, s.ldts DESC
),

game_latest AS (
    SELECT DISTINCT ON (s.hk_game_h)
        s.hk_game_h,
        s.title,
        s.metacritic_score,
        s.steam_rating_percent,
        s.release_date
    FROM {{ ref('game_s') }} s
    ORDER BY s.hk_game_h, s.ldts DESC
),

link_latest AS (
    SELECT DISTINCT ON (hk_deal_h)
        hk_deal_h,
        hk_game_h
    FROM {{ ref('game_deal_l') }}
    ORDER BY hk_deal_h, ldts DESC
),

exchange_rate AS (
    SELECT currency,
        rate_date,
        rate
    FROM {{ ref('stg_ecb_exchange_rates') }}
    WHERE currency = 'USD'
    ORDER BY rate_date DESC
    LIMIT 1
)

SELECT
    g.title,
    st.store_name,
    d.sale_price,
    d.normal_price,
    ROUND(d.sale_price/e.rate, 2) AS sale_price_eur,
    ROUND(d.normal_price/e.rate, 2) AS normal_price_eur,
    d.savings,
    g.metacritic_score,
    g.steam_rating_percent,
    g.release_date,
    d.hk_deal_h,
    l.hk_game_h,
    d.store_id,
    e.rate_date
FROM deal_latest AS d
INNER JOIN link_latest AS l
    ON l.hk_deal_h = d.hk_deal_h
INNER JOIN game_latest AS g
    ON g.hk_game_h = l.hk_game_h
LEFT JOIN {{ ref('store_rt') }} st
    ON d.store_id = st.store_id
CROSS JOIN exchange_rate AS e