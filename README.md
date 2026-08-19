# Real-Time Data Pipeline — NiFi → S3 → Snowpipe → Snowflake (SCD1 & SCD2)

A real-time / near-real-time data pipeline that generates synthetic customer data, streams it through **Apache NiFi** into **Amazon S3**, auto-ingests it into **Snowflake** via **Snowpipe**, and applies **Slowly Changing Dimension (SCD Type 1 and Type 2)** logic using **Snowflake Streams and Tasks** — with zero manual intervention once it's running.

## Architecture

![Architecture Diagram](docs/Codex Image Aug 17, 2026, 04_38_24 AM.png)

**Flow:**

1. **Data generation** — A Python script (`DATA_GENERATION.py`) uses the `Faker` library to generate synthetic customer records and writes them out as CSV files.
2. **Ingestion (EC2 + Docker + NiFi)** — Apache NiFi, running in a Docker container on an Amazon EC2 instance, picks up the CSV files (`ListFile` → `FetchFile`) and pushes them to an S3 bucket (`PutS3Object`).
3. **Landing (S3)** — Files land in an S3 bucket/prefix that is registered as a Snowflake external stage.
4. **Auto-ingestion (Snowpipe)** — Snowpipe listens for new files in S3 and automatically loads them into a Snowflake **staging table** (`customer_raw`).
5. **Change capture (Snowflake Stream)** — A stream (`customer_table_changes`) tracks inserts/updates/deletes on the `customer` table.
6. **Transformation (Snowflake Tasks)** — Two scheduled Snowflake Tasks process the data every minute:
   - **`tsk_scd_raw`** merges `customer_raw` into the `customer` table (**SCD Type 1** — overwrite in place) and truncates the raw/staging table.
   - **`tsk_scd_hist`** uses the stream and a change-data view (`v_customer_change_data`) to merge history into `customer_history` (**SCD Type 2** — full change history with `start_time`, `end_time`, `is_current`).
7. **Target tables** — Two Snowflake tables are kept in sync automatically:
   - `customer` — current state only (SCD1)
   - `customer_history` — full historical record of every change (SCD2)

### NiFi Flow (EC2/Docker)

![NiFi Flow UI](docs/nifi-flow-ui.png)

The NiFi flow above (`snowflake-db-pipeline`) shows the three processors that drive the ingestion side of the pipeline: `ListFile` detects new CSVs, `FetchFile` reads their contents, and `PutS3Object` uploads them to the S3 landing bucket.

## Tech Stack

- **Python** + `Faker` — synthetic data generation
- **Docker / Docker Compose** — containerized services (NiFi, ZooKeeper, JupyterLab)
- **Apache NiFi** — file pickup and delivery to S3
- **Amazon EC2** — hosts the Dockerized NiFi flow
- **Amazon S3** — landing zone / external stage for Snowflake
- **Snowflake** — Snowpipe (auto-ingest), Streams (CDC), Tasks (scheduled orchestration), Stored Procedures (SCD1 merge logic), Views (SCD2 change-data derivation)

## Project Structure

```
Snowflake_pro/
├── DATA_GENERATION.py            # Generates fake customer CSV data (Faker)
├── FakeDataset/                  # Generated CSV output files
├── docker-exp/
│   └── docker-compose.yml        # NiFi + ZooKeeper + JupyterLab containers
└── snowflake_SQL/
    ├── DATABASE_SETUP_SQL.sql    # Database, schema, tables (raw/current/history) & stream
    ├── EXTERNAL_PIPE.sql         # External stage, file format & Snowpipe
    ├── SCD1_TASK.sql             # SCD1 merge procedure + scheduled task
    └── SCD2_TASK.sql             # SCD2 change-data view + scheduled task
```

## Getting Started

### Prerequisites

- Docker & Docker Compose
- An AWS account with an S3 bucket and IAM credentials (for NiFi → S3 and Snowflake → S3)
- A Snowflake account with `ACCOUNTADMIN` (or sufficient privileges to create pipes, tasks, and grant task execution)
- Python 3.8+ (for the data generator)

### 1. Generate sample data

```bash
pip install faker
python DATA_GENERATION.py
```

This creates a timestamped CSV file under `FakeDataset/`.

### 2. Spin up NiFi (Docker)

```bash
cd docker-exp
docker-compose up -d
```

NiFi will be available at `http://<host>:2080/nifi`. Build/import a flow with `ListFile → FetchFile → PutS3Object` (or use the flow shown above) pointing at your `FakeDataset/` directory and target S3 bucket, then start the processors.

### 3. Set up Snowflake

Run the SQL scripts in this order from a Snowflake worksheet (update the S3 URL, `aws_key_id`, and `aws_secret_key` in `EXTERNAL_PIPE.sql` first):

```sql
-- 1. Create database, schema, tables & stream
snowflake_SQL/DATABASE_SETUP_SQL.sql

-- 2. Create external stage, file format & Snowpipe
snowflake_SQL/EXTERNAL_PIPE.sql

-- 3. Create the SCD1 merge procedure + task
snowflake_SQL/SCD1_TASK.sql

-- 4. Create the SCD2 change-data view + task
snowflake_SQL/SCD2_TASK.sql
```

Once the pipe is created, configure S3 event notifications (SQS) to point at the Snowpipe `notification_channel`, per [Snowflake's Snowpipe auto-ingest documentation](https://docs.snowflake.com/en/user-guide/data-load-snowpipe-auto-s3), so new files are ingested automatically.

### 4. Verify

- Drop a new CSV into the NiFi-watched folder (or re-run `DATA_GENERATION.py`) and confirm it lands in S3.
- Check `customer_raw` in Snowflake for newly loaded rows.
- Within a minute, confirm `customer` reflects the latest state and `customer_history` records the change with the correct `start_time`/`end_time`/`is_current` values.

## Notes

- Both Snowflake tasks (`tsk_scd_raw`, `tsk_scd_hist`) run on a 1-minute schedule — adjust `SCHEDULE` in the SQL scripts to suit your latency requirements.
- Credentials in `EXTERNAL_PIPE.sql` are left blank intentionally — never commit real AWS keys. Prefer a Snowflake **storage integration** over hardcoded keys for production use.

## License

This project is provided as-is for learning/demo purposes.
