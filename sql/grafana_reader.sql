\getenv reader_password GRAFANA_READER_PASSWORD

CREATE ROLE grafana_reader LOGIN PASSWORD :'reader_password';

CREATE SCHEMA IF NOT EXISTS marts;

GRANT USAGE ON SCHEMA marts TO grafana_reader;

ALTER DEFAULT PRIVILEGES IN SCHEMA marts
    GRANT SELECT ON TABLES TO grafana_reader;