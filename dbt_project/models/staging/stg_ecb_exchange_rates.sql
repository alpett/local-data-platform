SELECT DISTINCT ON (currency, rate_date)
    currency,
    rate_date,
    rate,
    fetched_at
FROM {{ ref('base_ecb_exchange_rates') }}
ORDER BY
    currency,
    rate_date,
    fetched_at DESC