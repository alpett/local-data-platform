WITH deal_ranked AS (
    SELECT 
    s.hk_deal_h, 
    s.store_id, 
    s.sale_price, 
    s.normal_price, 
    s.savings, 
    ROW_NUMBER() OVER (PARTITION BY s.hk_deal_h ORDER BY s.ldts DESC) AS rn 
    FROM {{ ref('deal_s')}} s 
    INNER JOIN {{ ref('deal_rts')}} r 
    ON r.hk_deal_h = s.hk_deal_h
    WHERE r.ldts = (SELECT MAX(ldts) FROM {{ ref('deal_rts')}} )
    ),

game_ranked AS (
    SELECT
    s.hk_game_h,
    s.title,
    s.metacritic_score,
    s.steam_rating_percent,
    s.release_date,
    ROW_NUMBER() OVER (PARTITION BY s.hk_game_h ORDER BY s.ldts DESC) AS rn 
    FROM {{ ref('game_s')}} s 
),

link_ranked AS (
    SELECT
        hk_deal_h,
        hk_game_h,
        ROW_NUMBER() OVER (PARTITION BY hk_deal_h ORDER BY ldts DESC) AS rn
    FROM {{ ref('game_deal_l') }}
)
    
SELECT 
g.title,
st.store_name,
d.sale_price,
d.normal_price,
d.savings,
g.metacritic_score,
g.steam_rating_percent,
g.release_date,
d.hk_deal_h,
l.hk_game_h,
d.store_id
FROM deal_ranked AS d
INNER JOIN link_ranked AS l
ON l.hk_deal_h = d.hk_deal_h AND l.rn = 1
INNER JOIN game_ranked g
ON g.hk_game_h = l.hk_game_h AND g.rn = 1
LEFT JOIN {{ ref('store_rt')}} st
ON d.store_id = st.store_id
WHERE d.rn = 1