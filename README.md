# AML Data Engineering Project

Banking transactions ETL pipeline and simple AML monitoring, built on the IBM synthetic AML dataset.

## Architecture
```
CSV files -> staging (raw, as text) -> validation (valid / rejected)
          -> star schema (dim_* + fact_transactions) -> AML rules -> alert_fact
```
Two implementations of the same design are included:

| Folder | Target | Notes |
|---|---|---|
| `sql/postgres/` | PostgreSQL 14+ (local) | Main version. Uniqueness enforced by primary keys, `ON CONFLICT DO NOTHING` |
| `sql/synapse/` | Azure Synapse Dedicated SQL pool | Cloud version: external tables, views, CTAS, distribution choices |

## Data
Not included (size and license). Download from Kaggle:
https://www.kaggle.com/datasets/ealtman2019/ibm-transactions-for-anti-money-laundering-aml
Put the CSV files in `data/` (git-ignored). Small samples are in `data/sample/`.

## Run (PostgreSQL)
Run from the repository root:
```bash
createdb aml
psql -d aml -f sql/postgres/01_create_tables.sql
psql -d aml -f sql/postgres/02_load_data.sql
psql -d aml -f sql/postgres/03_validate_and_load.sql
psql -d aml -f sql/postgres/04_aml_rules.sql
psql -d aml -f sql/postgres/05_data_quality_checks.sql
```

## Data quality rules
A row goes to `transactions_rejected` (with a reason) if it has:
`INVALID_TIMESTAMP`, `MISSING_ACCOUNT`, `NON_NUMERIC_AMOUNT`, `NEGATIVE_AMOUNT` or `EMPTY_CURRENCY`.
Every run checks `read_rows = valid_rows + rejected_rows` and logs it in `pipeline_runs`.

## Idempotency
Rows are keyed by `(source_file, source_row_no)`. Re-running a file adds no rows and no alerts
(see `tests/test_rejected_and_idempotency.sql`).

## AML scenarios
- `HIGH_VALUE`: single outgoing payment above 50,000, US Dollar only (currencies are never mixed).
- `HIGH_FREQUENCY`: 5 or more outgoing payments from one account in a rolling 24 hours (one alert per breach).

An alert means a rule was triggered and needs review. It does not prove money laundering.

## Status
- [x] Star schema, staging, validation, rejected rows, pipeline run log
- [x] AML rules and `alert_fact`
- [x] Data quality checks and a rejected-rows / idempotency test
- [ ] Python ingestion with pandas `chunksize` (`src/`)
- [ ] `summary_transaction_daily`
- [ ] Airflow DAG (`dags/`)
- [ ] Streamlit dashboard (`dashboard/`)
