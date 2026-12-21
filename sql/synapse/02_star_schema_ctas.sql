-- Dedicated pool does not support DROP TABLE IF EXISTS: use OBJECT_ID checks.
IF OBJECT_ID('dbo.dim_currency') IS NOT NULL DROP TABLE dbo.dim_currency;
GO
CREATE TABLE dbo.dim_currency WITH (DISTRIBUTION = REPLICATE, CLUSTERED INDEX (currency_sk)) AS
SELECT CAST(currency_sk AS INT) AS currency_sk,
       CAST(REPLACE(currency_code, '"', '') AS NVARCHAR(100)) AS currency_code
FROM dbo.dimcurrency;
GO
IF OBJECT_ID('dbo.dim_payment_format') IS NOT NULL DROP TABLE dbo.dim_payment_format;
GO
CREATE TABLE dbo.dim_payment_format WITH (DISTRIBUTION = REPLICATE, CLUSTERED INDEX (payment_format_sk)) AS
SELECT payment_format_sk, CAST(payment_format_name AS NVARCHAR(100)) AS payment_format_name
FROM dbo.vw_dimpaymentformat;
GO
IF OBJECT_ID('dbo.dim_date') IS NOT NULL DROP TABLE dbo.dim_date;
GO
CREATE TABLE dbo.dim_date WITH (DISTRIBUTION = REPLICATE, CLUSTERED INDEX (date_sk)) AS
SELECT date_sk, full_timestamp, tx_date,
       CAST(tx_year AS SMALLINT) AS tx_year, CAST(tx_month AS TINYINT) AS tx_month, CAST(tx_day AS TINYINT) AS tx_day,
       CAST(day_of_week AS TINYINT) AS day_of_week, CAST(tx_hour AS TINYINT) AS tx_hour, CAST(tx_minute AS TINYINT) AS tx_minute
FROM dbo.vw_dimdate;
GO
IF OBJECT_ID('dbo.dim_account') IS NOT NULL DROP TABLE dbo.dim_account;
GO
CREATE TABLE dbo.dim_account WITH (DISTRIBUTION = HASH(account_sk), CLUSTERED COLUMNSTORE INDEX) AS
SELECT account_sk, bank_id, CAST(account_number AS VARCHAR(50)) AS account_number
FROM dbo.vw_dimaccount;
GO
IF OBJECT_ID('dbo.fact_transactions') IS NOT NULL DROP TABLE dbo.fact_transactions;
GO
CREATE TABLE dbo.fact_transactions WITH (DISTRIBUTION = HASH(transaction_sk), CLUSTERED COLUMNSTORE INDEX) AS
SELECT transaction_sk, date_sk, from_account_sk, to_account_sk, payment_currency_sk, receiving_currency_sk,
       payment_format_sk, amount_paid, amount_received, CAST(is_laundering AS BIT) AS is_laundering
FROM dbo.vw_facttransactions;
GO
CREATE STATISTICS st_fact_date     ON dbo.fact_transactions(date_sk);
CREATE STATISTICS st_fact_from_acc ON dbo.fact_transactions(from_account_sk);
CREATE STATISTICS st_fact_to_acc   ON dbo.fact_transactions(to_account_sk);
CREATE STATISTICS st_fact_pay_cur  ON dbo.fact_transactions(payment_currency_sk);
CREATE STATISTICS st_fact_rec_cur  ON dbo.fact_transactions(receiving_currency_sk);
CREATE STATISTICS st_fact_pay_fmt  ON dbo.fact_transactions(payment_format_sk);
GO
