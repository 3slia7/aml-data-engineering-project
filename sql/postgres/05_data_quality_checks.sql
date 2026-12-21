-- 1) Row counts
SELECT 'dim_currency' t, COUNT(*) FROM dim_currency
UNION ALL SELECT 'dim_payment_format', COUNT(*) FROM dim_payment_format
UNION ALL SELECT 'dim_date', COUNT(*) FROM dim_date
UNION ALL SELECT 'dim_account', COUNT(*) FROM dim_account
UNION ALL SELECT 'fact_transactions', COUNT(*) FROM fact_transactions
UNION ALL SELECT 'staging_transactions', COUNT(*) FROM staging_transactions;

-- 2) Reconciliation: read = valid + rejected
SELECT (SELECT COUNT(*) FROM staging_transactions)  AS read_rows,
       (SELECT COUNT(*) FROM transactions_valid)    AS valid_rows,
       (SELECT COUNT(*) FROM transactions_rejected) AS rejected_rows,
       CASE WHEN (SELECT COUNT(*) FROM staging_transactions)
                = (SELECT COUNT(*) FROM transactions_valid) + (SELECT COUNT(*) FROM transactions_rejected)
            THEN 'OK' ELSE 'MISMATCH' END AS check_result;

-- 3) Referential integrity (all should be 0)
SELECT
  COUNT(*) FILTER (WHERE d.date_sk IS NULL)              AS missing_date,
  COUNT(*) FILTER (WHERE a1.account_sk IS NULL)          AS missing_from_account,
  COUNT(*) FILTER (WHERE a2.account_sk IS NULL)          AS missing_to_account,
  COUNT(*) FILTER (WHERE c1.currency_sk IS NULL)         AS missing_payment_currency,
  COUNT(*) FILTER (WHERE c2.currency_sk IS NULL)         AS missing_receiving_currency,
  COUNT(*) FILTER (WHERE p.payment_format_sk IS NULL)    AS missing_payment_format
FROM fact_transactions f
LEFT JOIN dim_date d            ON f.date_sk = d.date_sk
LEFT JOIN dim_account a1        ON f.from_account_sk = a1.account_sk
LEFT JOIN dim_account a2        ON f.to_account_sk = a2.account_sk
LEFT JOIN dim_currency c1       ON f.payment_currency_sk = c1.currency_sk
LEFT JOIN dim_currency c2       ON f.receiving_currency_sk = c2.currency_sk
LEFT JOIN dim_payment_format p  ON f.payment_format_sk = p.payment_format_sk;

-- 4) Nulls and sanity
SELECT COUNT(*) FILTER (WHERE amount_paid IS NULL) AS null_amount,
       MIN(amount_paid) AS min_paid, MAX(amount_paid) AS max_paid,
       SUM(is_laundering) AS laundering_count, COUNT(*) AS total
FROM fact_transactions;
