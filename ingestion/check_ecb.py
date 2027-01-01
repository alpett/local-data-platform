import psycopg
from dotenv import load_dotenv
import sys
import os

# Load postgres credentials and define connection parameters
load_dotenv()
conn = psycopg.connect(host=os.getenv("POSTGRES_HOST", "127.0.0.1"), port=5432, dbname=os.environ["POSTGRES_DB"], user=os.environ["POSTGRES_USER"], password=os.environ["POSTGRES_PASSWORD"])

curs = conn.cursor()

sql = """
    SELECT fetched_at, (fetched_at > now() - INTERVAL '30 days') is_fresh 
    FROM landing.ecb_exchange_rates 
    WHERE http_status = 200 
    ORDER BY fetched_at DESC LIMIT 1;
    """

curs.execute(sql)
row = curs.fetchone()

if row is None:
    sys.exit("No successful ECB run found")
elif not row[1]:
    sys.exit("No fresh ECB run found")
else:
    print(row[0])

conn.close()