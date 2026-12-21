-- Rule 1: HIGH_VALUE  (> 50,000, US Dollar only: no mixing of currencies)
INSERT INTO alert_fact (scenario_code, account_key, source_file, source_row_no, time_reference, value_trigger)
SELECT 'HIGH_VALUE', from_bank || '|' || from_account, source_file, source_row_no, tx_timestamp, amount_paid
FROM transactions_valid
WHERE payment_currency = 'US Dollar'
  AND amount_paid > 50000
  AND source_file NOT LIKE 'TEST\_%'
ON CONFLICT (scenario_code, source_file, source_row_no) DO NOTHING;

-- Rule 2: HIGH_FREQUENCY (5+ outgoing payments in a rolling 24h window)
-- One alert per breach: the row where the count first reaches 5.
INSERT INTO alert_fact (scenario_code, account_key, source_file, source_row_no, time_reference, value_trigger)
SELECT 'HIGH_FREQUENCY', from_bank || '|' || from_account, source_file, source_row_no, tx_timestamp, cnt_24h
FROM (
    SELECT c.*, LAG(cnt_24h) OVER (PARTITION BY from_bank, from_account
                                   ORDER BY tx_timestamp, source_row_no) AS prev_cnt
    FROM (
        SELECT source_file, source_row_no, from_bank, from_account, tx_timestamp,
               COUNT(*) OVER (PARTITION BY from_bank, from_account
                              ORDER BY tx_timestamp
                              RANGE BETWEEN INTERVAL '24 hours' PRECEDING AND CURRENT ROW) AS cnt_24h
        FROM transactions_valid
        WHERE source_file NOT LIKE 'TEST\_%'
    ) c
) t
WHERE cnt_24h >= 5 AND COALESCE(prev_cnt, 0) < 5
ON CONFLICT (scenario_code, source_file, source_row_no) DO NOTHING;

SELECT scenario_code, COUNT(*) AS alerts FROM alert_fact GROUP BY scenario_code;
