select
    l.id as landing_id,
    l.run_id,
    l.fetched_at,
    min(l.fetched_at) over (partition by l.run_id) as load_ts,
    'ecb_exchange_rates_api' as record_source,

    -- business keys (kept as text on purpose)
    d.exc ->> 'CURRENCY' as currency,
    d.exc ->> 'CURRENCY_DENOM' as currency_denom,

    -- descriptive attributes
    cast(d.exc ->> 'TIME_PERIOD' as date) as rate_date,
    cast(d.exc ->> 'OBS_VALUE' as decimal(18, 6)) as rate
from {{ source('landing', 'ecb_exchange_rates') }} as l
cross join lateral jsonb_array_elements(l.payload) as d(exc) -- Each rate in the payload becomes a row, with the run_id and load_ts of the response it came from
where l.http_status = 200