from airflow.sdk import dag, task
import pendulum


@task.bash
def ingest_cheapshark() -> str:
    return "python /opt/project/ingestion/cheapshark.py"

@task.bash
def ingest_ecb() -> str:
    return "python /opt/project/ingestion/ecb.py"

@task.bash
def dbt_build() -> str:
    return "cd /opt/project/dbt_project && dbt build"


@dag(schedule = "0 19 * * *",
     start_date = pendulum.datetime(2026, 12, 30, tz="Europe/Rome"),
     catchup = False
     )
def game_deals():
    cheapshark = ingest_cheapshark()
    ecb = ingest_ecb()
    build = dbt_build()
    cheapshark >> build
game_deals()