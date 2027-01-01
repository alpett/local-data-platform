FROM docker.io/apache/airflow:3.4.1

COPY requirements.txt /opt/airflow/requirements.txt

RUN python -m venv /opt/airflow/project-venv \
    && PIP_USER=false /opt/airflow/project-venv/bin/python -m pip install -r /opt/airflow/requirements.txt

ENV DBT_ENGINE_MANAGE_STATE=0