-- Run from the repository root:  psql -d aml -f sql/postgres/02_load_data.sql
-- CSV files must be in ./data/ . Each \copy must stay on ONE line.
-- Check that the CSV column order matches the column lists below.

\copy dim_currency FROM 'data/public.dim_currency.csv' WITH (FORMAT csv, HEADER true)
\copy dim_payment_format FROM 'data/public.dim_payment_format.csv' WITH (FORMAT csv, HEADER true)
\copy dim_date FROM 'data/public.dim_date.csv' WITH (FORMAT csv, HEADER true)
\copy dim_account FROM 'data/public.dim_account.csv' WITH (FORMAT csv, HEADER true)
\copy fact_transactions FROM 'data/public.fact_transactions.csv' WITH (FORMAT csv, HEADER true)

-- Raw transactions: row_no keeps the original row order of the file
CREATE TEMP TABLE tmp_stg (
    row_no BIGSERIAL,
    tx_timestamp TEXT, from_bank TEXT, from_account TEXT, to_bank TEXT, to_account TEXT,
    amount_received TEXT, receiving_currency TEXT, amount_paid TEXT,
    payment_currency TEXT, payment_format TEXT, is_laundering TEXT
);

\copy tmp_stg (tx_timestamp, from_bank, from_account, to_bank, to_account, amount_received, receiving_currency, amount_paid, payment_currency, payment_format, is_laundering) FROM 'data/public.stg_aml_transactions.csv' WITH (FORMAT csv, HEADER true)

-- Idempotent: re-running adds nothing
INSERT INTO staging_transactions
    (source_file, source_row_no, tx_timestamp, from_bank, from_account, to_bank, to_account,
     amount_received, receiving_currency, amount_paid, payment_currency, payment_format, is_laundering)
SELECT 'stg_aml_transactions.csv', row_no, tx_timestamp, from_bank, from_account, to_bank, to_account,
       amount_received, receiving_currency, amount_paid, payment_currency, payment_format, is_laundering
FROM tmp_stg
ON CONFLICT (source_file, source_row_no) DO NOTHING;
