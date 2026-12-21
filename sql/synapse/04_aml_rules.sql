-- Run each statement separately.
CREATE TABLE dbo.alert_fact (
    alert_id BIGINT IDENTITY(1,1), scenario_code VARCHAR(30) NOT NULL, account_key VARCHAR(120) NOT NULL,
    source_file VARCHAR(200) NULL, source_row_no BIGINT NULL, time_reference DATETIME2(0) NOT NULL,
    value_trigger DECIMAL(28,6) NOT NULL, created_at DATETIME2(0) NOT NULL)
WITH (DISTRIBUTION = ROUND_ROBIN, HEAP);

-- HIGH_VALUE: > 50,000, US Dollar only
INSERT INTO dbo.alert_fact (scenario_code, account_key, source_file, source_row_no, time_reference, value_trigger, created_at)
SELECT 'HIGH_VALUE', CAST(t.from_bank AS VARCHAR(20)) + '|' + t.from_account, t.source_file, t.source_row_no,
       t.tx_timestamp, t.amount_paid, SYSDATETIME()
FROM dbo.transactions_valid t
WHERE t.payment_currency = 'US Dollar' AND t.amount_paid > 50000 AND t.source_file NOT LIKE 'TEST[_]%'
  AND NOT EXISTS (SELECT 1 FROM dbo.alert_fact a WHERE a.scenario_code = 'HIGH_VALUE'
                  AND a.source_file = t.source_file AND a.source_row_no = t.source_row_no);

-- HIGH_FREQUENCY: 5+ outgoing in a rolling 24h window (can be slow: correlated subquery)
IF OBJECT_ID('tempdb..#freq') IS NOT NULL DROP TABLE #freq;
SELECT t.source_file, t.source_row_no, t.from_bank, t.from_account, t.tx_timestamp,
       (SELECT COUNT(*) FROM dbo.transactions_valid p
        WHERE p.from_bank = t.from_bank AND p.from_account = t.from_account
          AND p.tx_timestamp > DATEADD(HOUR, -24, t.tx_timestamp) AND p.tx_timestamp <= t.tx_timestamp
          AND p.source_file NOT LIKE 'TEST[_]%') AS tx_count_24h
INTO #freq
FROM dbo.transactions_valid t WHERE t.source_file NOT LIKE 'TEST[_]%';

INSERT INTO dbo.alert_fact (scenario_code, account_key, source_file, source_row_no, time_reference, value_trigger, created_at)
SELECT 'HIGH_FREQUENCY', CAST(f.from_bank AS VARCHAR(20)) + '|' + f.from_account, f.source_file, f.source_row_no,
       f.tx_timestamp, f.tx_count_24h, SYSDATETIME()
FROM #freq f
WHERE f.tx_count_24h = 5
  AND NOT EXISTS (SELECT 1 FROM dbo.alert_fact a WHERE a.scenario_code = 'HIGH_FREQUENCY'
                  AND a.source_file = f.source_file AND a.source_row_no = f.source_row_no);

SELECT scenario_code, COUNT(*) AS alerts FROM dbo.alert_fact GROUP BY scenario_code;
