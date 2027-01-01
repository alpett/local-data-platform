# local-data-platform (work in progress)

A small local data platform built with Python, dbt and Data Vault 2.1, running on a single machine. It ingests price data for PC games from the public CheapShark API and models it so that price changes can be tracked over time across stores.

This is a practice project to learn popular tools using video game deals as a use case.

The data currently ingested comes from CheapShark deals for four stores, games on sale only with a price up to 40 USD. Exchange rates from European Central Bank (ECB) are extracted to convert prices into euro currency.

An Airflow DAG is scheduled to run ingestion and dbt build daily, and every API response is stored in PostgreSQL as it arrives.

A Grafana dashboard shows free deals, how often each store is the cheapest and the average discount per store.

The project can be set up from a fresh clone: see the [Quickstart](#quickstart).

[Quickstart](#quickstart) · [Use case](#use-case) · [Current status](#current-status) · [Data model](#data-model) · [Design decisions](#design-decisions) · [Stack](#stack) · [About this project](#about-this-project) · [License](#license)

![Architecture of the local data platform](docs/architecture.drawio.png)

Exchange rates bypass the Raw Vault and go from staging directly to the marts.

## Use case

- **Source.** CheapShark is a price comparison website for video games. I chose its API as the main source of the project since it is free to use.
- **Scope.** I chose to request only games on sale and I capped deals at 40 USD to keep the number of requests manageable. I chose four stores (Steam, GOG, Epic Games Store and Humble Store) among the best known. Humble Store has returned no deals since 23rd of November 2026, when CheapShark marked it inactive.
- **Price bands.** The API stops at about 50 pages per query, with 60 deals per page, and some stores have more deals than that. Each store is therefore requested in 25 price bands, narrow where deals are dense (0 to 0.45, 0.45 to 0.5, up to 0.98 to 1) and wider for higher prices (up to 20 to 40). Earlier, wider bands reached the page limit, so some past runs are missing deals. A band can still reach the limit if the number of deals on sale grows. The upper bound is inclusive while the lower bound is exclusive, except when the lower bound is 0, in which case free games are included too, so bands never overlap.
- **Rate limit and pace.** CheapShark documents the limit only qualitatively: too many requests get an HTTP 429 and a temporary block. My own runs have been blocked after roughly 240 to 320 requests within an hour, an estimate rather than a documented value, so I wait 15 seconds between requests.

## Current status

- **Ingestion:** two Python scripts pull game deals from the CheapShark API (four stores) and exchange rates from the ECB API. Every response is stored untouched in PostgreSQL (landing layer, one row per response, plus request metadata). CheapShark runs are also registered in a runs table, so complete and failed runs can be told apart.
- **Orchestration:** an Airflow DAG runs the two ingestions in parallel, checks how fresh the ECB rates are, then runs `dbt build`.
- **Staging:** dbt models flatten the JSON into one row per deal (and one row per game) per run, and prepare hash keys and hashdiffs. Only deals from complete runs are used.
- **Raw Vault:** built with the datavault4dbt package. Hubs for deals and games, a link between them, satellites for deal prices, deal ratings and game attributes, record-tracking satellites, and a reference table for stores.
- **Marts:** three models built on the latest ingestion, with prices in USD and EUR, shown on a Grafana dashboard.
- **Tests and docs:** 23 dbt models and 93 dbt tests, all passing (uniqueness of hash keys and load dates, relationships between satellites and hubs, uniqueness and not-null checks on the marts), with descriptions for every Raw Vault and marts model.

## Data model

![Raw Vault model](docs/raw_vault_model.png)

*Raw Vault diagram drawn with [Visual Data Vault](https://visualdatavault.com/), Scalefree's browser-based Data Vault modeling tool.*

The model has hubs for games and deals, a link between them, satellites for descriptive attributes (with deal ratings in a separate satellite because they change on almost every run), record-tracking satellites, and a reference table for stores.

## Design decisions

- **Raw responses in the landing layer.** The API response is stored as received (JSON, all values as strings), so parsing and casting happen in dbt and can be changed without calling the API again. The layer is called 'landing', not 'raw', to avoid confusion with the Raw Vault.
- **Game-grain staging.** A game appears in several stores and on several pages of the same run, with slightly different values (for example the review count). Feeding the game satellite from the deal-grain stage created two rows with the same key and load date, so games now have their own stage with one row per game per run.
- **Deal rating in its own satellite.** The rating changes on almost every run even when nothing else does, so keeping it in the main deal satellite would store a new row per deal per run for no real change.
- **Run tracking.** The script registers each run in 'landing.cheapshark_runs' when it starts, with status 'running'. When every deals request has succeeded, the run is marked 'complete'. Any non-200 response on a deals request stops the run, marks it 'failed' and saves the error message. A run that ends without either mark, for example if the script crashes, stays 'running'. The deals staging model reads only runs marked 'complete', so a partial run cannot make deals look like they disappeared. The stores request comes after the deals and does not change the status, because stores are only reference data: if it fails, the error is saved in the run and the run stays 'complete'. A price band that reaches the page limit is only printed in the console and does not affect the status of the run, so a run marked 'complete' can still be missing some deals.
- **Failure handling in the DAG.** Each ingestion is retried once. A failed ECB run does not block dbt build as long as the last successful one is at most 30 days old. A failed CheapShark ingestion does block it. Missed days are not backfilled, since the API only returns current deals.

## Stack

- Python (requests, psycopg)
- PostgreSQL 17 in a container (Podman), defined in `compose.yml`
- dbt with datavault4dbt 2.4.0 and dbt_utils
- Grafana 13.4
- Airflow 3.4.1

## Quickstart

Requirements: Git, Python 3 (developed with 3.14), and Podman with podman-compose
(Docker has not been tested yet, but testing it is planned).

1. Clone the repository and copy the example environment file (change 
   passwords if you want):

   ```bash
   git clone https://github.com/alpett/local-data-platform.git
   cd local-data-platform
   cp .env.example .env
   ```

2. Create the Python environment and install the dependencies:

   ```bash
   python -m venv .venv
   source .venv/bin/activate
   python -m pip install -r requirements.txt
   ```

3. Start PostgreSQL, Grafana and Airflow. If you don't have podman-compose, install it first in the
   virtual environment with `python -m pip install podman-compose`, then run:

   ```bash
   podman-compose up -d
   ```

   The first start takes longer, because the Airflow image has to be built.
   On that start the database is also created and the scripts in `sql/` create
   the landing tables and the read-only Grafana user. Stop everything with
   `podman-compose down`; the database data is kept in a volume.

4. Run the pipeline with Airflow. First install the dbt packages:

   ```bash
   cd dbt_project
   dbt deps
   cd ..
   ```

   Then open `http://localhost:8082`, log in as `admin` and switch on the `game_deals` DAG.
   The generated password is printed in the container logs:

   ```bash
   podman logs ldp-airflow | grep -i password
   ```

   Switching the DAG on may start a run right away. A full run can take more than four hours,
   because there are many price bands and the ingestion waits 15 seconds between requests
   to stay under the CheapShark rate limit.

5. Alternatively, run the pipeline by hand:

   ```bash
   python ingestion/cheapshark.py
   python ingestion/ecb.py
   cd dbt_project
   set -a; source ../.env; set +a
   dbt deps
   dbt build
   ```

   `dbt build` also works before any data is loaded (the models are just empty), so
   you can check the setup without waiting for the ingestion.

6. Open Grafana at `http://localhost:3000`, log in as `admin` with the `GRAFANA_ADMIN_PASSWORD` from your `.env`, and open the game deals dashboard.

## About this project

This is a personal project to practise and expand my knowledge of data engineering, analytics and data science. I write all the code myself. I use Claude through the regular chat interface (free plan) as a tutor for troubleshooting, for planning the workflow and for reviewing documentation, not through Claude Code or any other coding agent.

## License

MIT, see [LICENSE](LICENSE).