-- 1) Staging with source_file + source_row_no
IF OBJECT_ID('dbo.staging_transactions') IS NOT NULL DROP TABLE dbo.staging_transactions;
GO
CREATE TABLE dbo.staging_transactions WITH (DISTRIBUTION = ROUND_ROBIN, CLUSTERED COLUMNSTORE INDEX) AS
SELECT 'public.stg_aml_transactions.csv' AS source_file,
       CAST(ROW_NUMBER() OVER (ORDER BY tx_timestamp, from_bank, from_account, to_bank, to_account, amount_paid) AS BIGINT) AS source_row_no,
       tx_timestamp, from_bank, from_account, to_bank, to_account, amount_received, receiving_currency,
       amount_paid, payment_currency, payment_format, is_laundering, SYSDATETIME() AS loaded_at
FROM dbo.stgamltransactions;
GO
-- 2) Rejected rows
IF OBJECT_ID('dbo.transactions_rejected') IS NOT NULL DROP TABLE dbo.transactions_rejected;
GO
CREATE TABLE dbo.transactions_rejected (
    source_file VARCHAR(200) NOT NULL, source_row_no BIGINT NOT NULL, reject_reason VARCHAR(200) NOT NULL,
    tx_timestamp VARCHAR(50), from_bank VARCHAR(50), from_account VARCHAR(100), to_bank VARCHAR(50),
    to_account VARCHAR(100), amount_paid VARCHAR(50), payment_currency VARCHAR(50), rejected_at DATETIME2(0) NOT NULL)
WITH (DISTRIBUTION = ROUND_ROBIN, CLUSTERED COLUMNSTORE INDEX);
GO
INSERT INTO dbo.transactions_rejected
SELECT source_file, source_row_no,
  CASE WHEN TRY_CONVERT(datetime2(0), LEFT(tx_timestamp,19)) IS NULL THEN 'INVALID_TIMESTAMP'
       WHEN NULLIF(LTRIM(RTRIM(from_account)),'') IS NULL OR NULLIF(LTRIM(RTRIM(to_account)),'') IS NULL THEN 'MISSING_ACCOUNT'
       WHEN TRY_CONVERT(float, amount_paid) IS NULL THEN 'NON_NUMERIC_AMOUNT'
       WHEN TRY_CONVERT(float, amount_paid) < 0 THEN 'NEGATIVE_AMOUNT'
       WHEN NULLIF(LTRIM(RTRIM(payment_currency)),'') IS NULL THEN 'EMPTY_CURRENCY' END,
  tx_timestamp, from_bank, from_account, to_bank, to_account, amount_paid, payment_currency, SYSDATETIME()
FROM dbo.staging_transactions
WHERE TRY_CONVERT(datetime2(0), LEFT(tx_timestamp,19)) IS NULL
   OR NULLIF(LTRIM(RTRIM(from_account)),'') IS NULL OR NULLIF(LTRIM(RTRIM(to_account)),'') IS NULL
   OR TRY_CONVERT(float, amount_paid) IS NULL OR TRY_CONVERT(float, amount_paid) < 0
   OR NULLIF(LTRIM(RTRIM(payment_currency)),'') IS NULL;
GO
-- 3) Valid rows
IF OBJECT_ID('dbo.transactions_valid') IS NOT NULL DROP TABLE dbo.transactions_valid;
GO
CREATE TABLE dbo.transactions_valid WITH (DISTRIBUTION = HASH(source_row_no), CLUSTERED COLUMNSTORE INDEX) AS
SELECT s.source_file, s.source_row_no, TRY_CONVERT(datetime2(0), LEFT(s.tx_timestamp,19)) AS tx_timestamp,
       TRY_CONVERT(bigint, s.from_bank) AS from_bank, LTRIM(RTRIM(s.from_account)) AS from_account,
       TRY_CONVERT(bigint, s.to_bank) AS to_bank, LTRIM(RTRIM(s.to_account)) AS to_account,
       TRY_CONVERT(decimal(28,6), s.amount_received) AS amount_received, s.receiving_currency,
       TRY_CONVERT(decimal(28,6), s.amount_paid) AS amount_paid, s.payment_currency, s.payment_format,
       TRY_CONVERT(tinyint, s.is_laundering) AS is_laundering
FROM dbo.staging_transactions s
WHERE NOT EXISTS (SELECT 1 FROM dbo.transactions_rejected r
                  WHERE r.source_file = s.source_file AND r.source_row_no = s.source_row_no);
GO
-- 4) Reconciliation: read = valid + rejected
SELECT (SELECT COUNT(*) FROM dbo.staging_transactions) AS read_rows,
       (SELECT COUNT(*) FROM dbo.transactions_valid) AS valid_rows,
       (SELECT COUNT(*) FROM dbo.transactions_rejected) AS rejected_rows,
       CASE WHEN (SELECT COUNT(*) FROM dbo.staging_transactions)
                 = (SELECT COUNT(*) FROM dbo.transactions_valid) + (SELECT COUNT(*) FROM dbo.transactions_rejected)
            THEN 'OK' ELSE 'MISMATCH' END AS check_result;
GO
-- 5) Run log: CREATE once, INSERT on every run (run each statement separately)
-- CREATE TABLE dbo.pipeline_runs (run_id INT IDENTITY(1,1), source_file VARCHAR(200), run_started DATETIME2(0),
--   read_rows BIGINT, valid_rows BIGINT, rejected_rows BIGINT, inserted_rows BIGINT, status VARCHAR(20))
-- WITH (DISTRIBUTION = ROUND_ROBIN, HEAP);
INSERT INTO dbo.pipeline_runs (source_file, run_started, read_rows, valid_rows, rejected_rows, inserted_rows, status)
SELECT 'public.stg_aml_transactions.csv', SYSDATETIME(),
       (SELECT COUNT(*) FROM dbo.staging_transactions), (SELECT COUNT(*) FROM dbo.transactions_valid),
       (SELECT COUNT(*) FROM dbo.transactions_rejected), (SELECT COUNT(*) FROM dbo.transactions_valid),
       CASE WHEN (SELECT COUNT(*) FROM dbo.staging_transactions)
                 = (SELECT COUNT(*) FROM dbo.transactions_valid) + (SELECT COUNT(*) FROM dbo.transactions_rejected)
            THEN 'SUCCESS' ELSE 'FAILED' END;
