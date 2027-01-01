from airflow.sdk import dag, task
import pendulum
from datetime import timedelta

@task.bash(retries=1, retry_delay=timedelta(minutes=45))
def ingest_cheapshark() -> str:
    return "/opt/airflow/project-venv/bin/python /opt/project/ingestion/cheapshark.py"

@task.bash(retries = 1, retry_delay = timedelta(minutes = 30))
def ingest_ecb() -> str:
    return "/opt/airflow/project-venv/bin/python /opt/project/ingestion/ecb.py"

@task.bash(trigger_rule="all_done")
def check_ecb() -> str:
    return "/opt/airflow/project-venv/bin/python /opt/project/ingestion/check_ecb.py"

@task.bash
def dbt_build() -> str:
    return "cd /opt/project/dbt_project && /opt/airflow/project-venv/bin/dbt build"


@dag(schedule = "0 19 * * *",
     start_date = pendulum.datetime(2026, 12, 30, tz="Europe/Rome"),
     catchup = False
     )
def game_deals():
    cheapshark = ingest_cheapshark()
    ecb = ingest_ecb()
    ecb_check = check_ecb()
    build = dbt_build()
    cheapshark >> build
    ecb >> ecb_check >> build
game_deals()