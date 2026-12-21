-- Test C (quality) + Test B (idempotency). Run after 03_validate_and_load.sql.
-- Expected: 12 new rejected rows, valid rows unchanged, second run inserts 0.

INSERT INTO staging_transactions
 (source_file, source_row_no, tx_timestamp, from_bank, from_account, to_bank, to_account,
  amount_received, receiving_currency, amount_paid, payment_currency, payment_format, is_laundering)
VALUES
 ('TEST_REJECTED.csv',101,'not-a-date','10','A1','20','B1','100','US Dollar','100','US Dollar','Cheque','0'),
 ('TEST_REJECTED.csv',102,'2022-13-45 99:99:99','10','A2','20','B2','250','US Dollar','250','US Dollar','ACH','0'),
 ('TEST_REJECTED.csv',103,'','10','A3','20','B3','75','Euro','75','Euro','Credit Card','0'),
 ('TEST_REJECTED.csv',104,'2022-09-01 10:00:00','10','','20','B4','100','US Dollar','100','US Dollar','Cheque','0'),
 ('TEST_REJECTED.csv',105,'2022-09-01 10:05:00','10','A5','20','   ','300','US Dollar','300','US Dollar','Wire','0'),
 ('TEST_REJECTED.csv',106,'2022-09-01 10:10:00','10',NULL,'20','B6','120','Euro','120','Euro','ACH','0'),
 ('TEST_REJECTED.csv',107,'2022-09-01 10:15:00','10','A7','20','B7','abc','US Dollar','abc','US Dollar','Cheque','0'),
 ('TEST_REJECTED.csv',108,'2022-09-01 10:20:00','10','A8','20','B8','12,5x','Euro','12,5x','Euro','Credit Card','1'),
 ('TEST_REJECTED.csv',109,'2022-09-01 10:25:00','10','A9','20','B9','-50','US Dollar','-50','US Dollar','Cheque','0'),
 ('TEST_REJECTED.csv',110,'2022-09-01 10:30:00','10','A10','20','B10','-0.01','Euro','-0.01','Euro','ACH','0'),
 ('TEST_REJECTED.csv',111,'2022-09-01 10:35:00','10','A11','20','B11','100','US Dollar','100','','Cheque','0'),
 ('TEST_REJECTED.csv',112,'2022-09-01 10:40:00','10','A12','20','B12','500','Euro','500',NULL,'Wire','0');

\i sql/postgres/03_validate_and_load.sql
-- run it again: inserted_rows of the newest run must be 0
\i sql/postgres/03_validate_and_load.sql

SELECT reject_reason, COUNT(*) FROM transactions_rejected
WHERE source_file = 'TEST_REJECTED.csv' GROUP BY 1 ORDER BY 1;
-- Cleanup after the demo:
-- DELETE FROM transactions_rejected WHERE source_file='TEST_REJECTED.csv';
-- DELETE FROM staging_transactions  WHERE source_file='TEST_REJECTED.csv';
