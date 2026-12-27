import requests
import csv
import io
import uuid
import psycopg
from dotenv import load_dotenv
from datetime import datetime, timezone
from psycopg.types.json import Jsonb
import sys
import hashlib
import time
import os

# Load postgres credentials and define connection parameters
load_dotenv()
conn = psycopg.connect(host=os.getenv("POSTGRES_HOST", "127.0.0.1"), port=5432, dbname=os.environ["POSTGRES_DB"], user=os.environ["POSTGRES_USER"], password=os.environ["POSTGRES_PASSWORD"])

headers = {'user-agent': 'local-data-platform/0.1 (github.com/alpett/local-data-platform)'}

url = 'https://data-api.ecb.europa.eu/service/data/EXR/D..EUR.SP00.A'

params = {'lastNObservations' : 1,
          'format' : 'csvdata'
          }

exchange_rates_table = "landing.ecb_exchange_rates"

# Define a run id as uuid
run_id = uuid.uuid4()


def fetch(url, params = None, headers = headers):
    max_attempts = 3
    for attempt in range(max_attempts):
        try:
            r = requests.get(url, headers = headers, timeout = (5, 30), params = params)
            if not (r.status_code >= 500 or r.status_code == 408) or attempt == (max_attempts - 1):
                break  # 200, any other 4xx, or last attempt: keep this response
        except (requests.exceptions.Timeout, requests.exceptions.ConnectionError):
            if attempt == (max_attempts - 1):  # No response to save, so give up
                raise
        time.sleep(5 * (attempt + 1))  # Waits 5 seconds, then 10

    fetched_at = datetime.now(timezone.utc)
    return r, fetched_at

def save_response(table, r, fetched_at, rows=None, params=None):
    sql = f"""
    insert into {table}
    (run_id, request_url, request_params, http_status, fetched_at, payload, payload_hash)
    values (%s, %s, %s, %s, %s, %s, %s)
    """
    if r.status_code == 200:
        payload = Jsonb(rows)
        payload_hash = hashlib.sha256(r.content).hexdigest()
    else:
        payload = None
        payload_hash = None

    conn.execute(sql, (run_id, r.url, Jsonb(params or {}), r.status_code, fetched_at, payload, payload_hash))
    conn.commit()


r, fetched_at = fetch(url, params, headers)

rows = None
if r.status_code == 200:
    reader = csv.DictReader(io.StringIO(r.text))
    rows = list(reader)

save_response(exchange_rates_table, r, fetched_at, rows, params)

if r.status_code != 200:
    sys.exit(f"exchange rates: status {r.status_code}, exchange rates not loaded")

if not rows:
    sys.exit("exchange rates: response is empty, nothing to check")

required = {'CURRENCY', 'TIME_PERIOD', 'OBS_VALUE'}
missing = required - set(rows[0])
if missing:
    sys.exit(f"exchange rates: missing columns {missing}")

max_age_days = 30

usd = None
for row in rows:
    if row['CURRENCY'] == 'USD':
        usd = row
        break

if usd is None:
    sys.exit("exchange rates: USD not found in the response")

usd_date = datetime.strptime(usd['TIME_PERIOD'], '%Y-%m-%d').date()
age_days = (datetime.now(timezone.utc).date() - usd_date).days

if age_days > max_age_days:
    print(f"WARNING: USD rate is {age_days} days old (date {usd_date})")

print(f"{len(rows)} exchange rates saved (run {run_id})")

conn.close()