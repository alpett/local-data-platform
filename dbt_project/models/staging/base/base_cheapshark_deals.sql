with parsed as (
    select
        l.run_id,
        min(l.fetched_at) over (partition by l.run_id)                   as load_ts,
        'cheapshark_deals_api'                                           as record_source,
        l.id                                                             as landing_id,
        l.fetched_at                                                     as fetched_at,

        -- business keys (kept as text on purpose)
        d.deal ->> 'dealID'                                              as deal_id,
        d.deal ->> 'gameID'                                              as game_id,
        d.deal ->> 'storeID'                                             as store_id,

        -- descriptive attributes
        d.deal ->> 'internalName'                                        as internal_name,
        d.deal ->> 'title'                                               as title,
        cast(d.deal ->> 'salePrice' as decimal(10,2))                    as sale_price,
        cast(d.deal ->> 'normalPrice' as decimal(10,2))                  as normal_price,
        cast(cast(d.deal ->> 'isOnSale' as integer) as boolean)          as is_on_sale,
        cast(d.deal ->> 'savings' as decimal(12,6))                      as savings,
        cast(nullif(d.deal ->> 'metacriticScore', '') as integer)        as metacritic_score,
        d.deal ->> 'metacriticLink'                                      as metacritic_link,
        d.deal ->> 'steamRatingText'                                     as steam_rating_text,
        cast(nullif(d.deal ->> 'steamRatingPercent', '') as integer)     as steam_rating_percent,
        cast(nullif(d.deal ->> 'steamRatingCount', '') as integer)       as steam_rating_count,
        d.deal ->> 'steamAppID'                                          as steam_app_id,
        to_timestamp(cast(d.deal ->> 'releaseDate' as bigint))           as release_date,
        to_timestamp(cast(d.deal ->> 'lastChange' as bigint))            as last_change,
        cast(d.deal ->> 'dealRating' as decimal(4,1))                    as deal_rating,
        d.deal ->> 'thumb'                                               as thumb,
        row_number() over (
            partition by l.run_id, d.deal ->> 'dealID'
            order by l.fetched_at desc, l.id desc
        ) as rn
    from {{ source('landing', 'cheapshark_deals') }} as l
    inner join {{ source('landing', 'cheapshark_runs') }} as r
        on r.run_id = l.run_id
    cross join lateral jsonb_array_elements(l.payload) as d(deal)
    where l.http_status = 200
      and r.status = 'complete'
)

select *
from parsed
where rn = 1