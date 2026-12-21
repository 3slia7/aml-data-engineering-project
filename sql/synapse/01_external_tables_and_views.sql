-- Azure Synapse Dedicated SQL pool. Run each block separately.
-- Replace the storage account / container in LOCATION with your own.
IF NOT EXISTS (SELECT * FROM sys.external_file_formats WHERE name = 'CsvWithHeader')
    CREATE EXTERNAL FILE FORMAT [CsvWithHeader]
    WITH (FORMAT_TYPE = DELIMITEDTEXT,
          FORMAT_OPTIONS (FIELD_TERMINATOR = ',', STRING_DELIMITER = '"', FIRST_ROW = 2, USE_TYPE_DEFAULT = FALSE))
GO
IF NOT EXISTS (SELECT * FROM sys.external_data_sources WHERE name = 'amlfile_ds')
    CREATE EXTERNAL DATA SOURCE [amlfile_ds]
    WITH (LOCATION = 'abfss://<container>@<storageaccount>.dfs.core.windows.net', TYPE = HADOOP)
GO

-- All columns are read as varchar (no conversion while reading the file);
-- types are fixed in views with TRY_CONVERT.
CREATE EXTERNAL TABLE dbo.dimcurrency (currency_sk varchar(20), currency_code nvarchar(4000))
WITH (LOCATION='public.dim_currency.csv', DATA_SOURCE=[amlfile_ds], FILE_FORMAT=[CsvWithHeader])
GO
CREATE EXTERNAL TABLE dbo.dimpaymentformat (payment_format_sk varchar(20), payment_format_name nvarchar(4000))
WITH (LOCATION='public.dim_payment_format.csv', DATA_SOURCE=[amlfile_ds], FILE_FORMAT=[CsvWithHeader])
GO
CREATE EXTERNAL TABLE dbo.dimdate (
    date_sk varchar(20), full_timestamp varchar(30), tx_date varchar(30), tx_year varchar(10),
    tx_month varchar(10), tx_day varchar(10), day_of_week varchar(10), tx_hour varchar(10), tx_minute varchar(10))
WITH (LOCATION='public.dim_date.csv', DATA_SOURCE=[amlfile_ds], FILE_FORMAT=[CsvWithHeader])
GO
CREATE EXTERNAL TABLE dbo.dimaccount (account_sk varchar(20), bank_id varchar(20), account_number nvarchar(4000))
WITH (LOCATION='public.dim_account.csv', DATA_SOURCE=[amlfile_ds], FILE_FORMAT=[CsvWithHeader])
GO
CREATE EXTERNAL TABLE dbo.facttransactions (
    transaction_sk varchar(20), date_sk varchar(20), from_account_sk varchar(20), to_account_sk varchar(20),
    payment_currency_sk varchar(20), receiving_currency_sk varchar(20), payment_format_sk varchar(20),
    amount_paid varchar(50), amount_received varchar(50), is_laundering varchar(10))
WITH (LOCATION='public.fact_transactions.csv', DATA_SOURCE=[amlfile_ds], FILE_FORMAT=[CsvWithHeader])
GO
CREATE EXTERNAL TABLE dbo.stgamltransactions (
    tx_timestamp varchar(30), from_bank varchar(20), from_account nvarchar(4000), to_bank varchar(20),
    to_account nvarchar(4000), amount_received varchar(50), receiving_currency nvarchar(4000),
    amount_paid varchar(50), payment_currency nvarchar(4000), payment_format nvarchar(4000), is_laundering varchar(10))
WITH (LOCATION='public.stg_aml_transactions.csv', DATA_SOURCE=[amlfile_ds], FILE_FORMAT=[CsvWithHeader])
GO

CREATE VIEW dbo.vw_dimpaymentformat AS
SELECT TRY_CONVERT(bigint, payment_format_sk) AS payment_format_sk, payment_format_name FROM dbo.dimpaymentformat
GO
CREATE VIEW dbo.vw_dimdate AS
SELECT TRY_CONVERT(bigint, date_sk) AS date_sk,
       TRY_CONVERT(datetime2(0), LEFT(full_timestamp, 19)) AS full_timestamp,   -- strips the .000
       TRY_CONVERT(date, tx_date) AS tx_date,
       TRY_CONVERT(bigint, tx_year) AS tx_year, TRY_CONVERT(bigint, tx_month) AS tx_month,
       TRY_CONVERT(bigint, tx_day) AS tx_day, TRY_CONVERT(bigint, day_of_week) AS day_of_week,
       TRY_CONVERT(bigint, tx_hour) AS tx_hour, TRY_CONVERT(bigint, tx_minute) AS tx_minute
FROM dbo.dimdate
GO
CREATE VIEW dbo.vw_dimaccount AS
SELECT TRY_CONVERT(bigint, account_sk) AS account_sk, TRY_CONVERT(bigint, bank_id) AS bank_id, account_number
FROM dbo.dimaccount
GO
CREATE VIEW dbo.vw_facttransactions AS
SELECT TRY_CONVERT(bigint, transaction_sk) AS transaction_sk, TRY_CONVERT(bigint, date_sk) AS date_sk,
       TRY_CONVERT(bigint, from_account_sk) AS from_account_sk, TRY_CONVERT(bigint, to_account_sk) AS to_account_sk,
       TRY_CONVERT(int, payment_currency_sk) AS payment_currency_sk,
       TRY_CONVERT(int, receiving_currency_sk) AS receiving_currency_sk,
       TRY_CONVERT(int, payment_format_sk) AS payment_format_sk,
       TRY_CONVERT(decimal(28,6), amount_paid) AS amount_paid,
       TRY_CONVERT(decimal(28,6), amount_received) AS amount_received,
       TRY_CONVERT(tinyint, is_laundering) AS is_laundering
FROM dbo.facttransactions
GO
