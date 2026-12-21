SELECT 'dim_currency' AS tbl, COUNT(*) AS cnt FROM dbo.dim_currency
UNION ALL SELECT 'dim_payment_format', COUNT(*) FROM dbo.dim_payment_format
UNION ALL SELECT 'dim_date', COUNT(*) FROM dbo.dim_date
UNION ALL SELECT 'dim_account', COUNT(*) FROM dbo.dim_account
UNION ALL SELECT 'fact_transactions', COUNT(*) FROM dbo.fact_transactions;

-- Orphans (all should be 0)
SELECT SUM(CASE WHEN d.date_sk IS NULL THEN 1 ELSE 0 END) AS missing_date,
       SUM(CASE WHEN a1.account_sk IS NULL THEN 1 ELSE 0 END) AS missing_from_acc,
       SUM(CASE WHEN a2.account_sk IS NULL THEN 1 ELSE 0 END) AS missing_to_acc,
       SUM(CASE WHEN c1.currency_sk IS NULL THEN 1 ELSE 0 END) AS missing_pay_cur,
       SUM(CASE WHEN c2.currency_sk IS NULL THEN 1 ELSE 0 END) AS missing_rec_cur,
       SUM(CASE WHEN p.payment_format_sk IS NULL THEN 1 ELSE 0 END) AS missing_fmt
FROM dbo.fact_transactions f
LEFT JOIN dbo.dim_date d ON f.date_sk = d.date_sk
LEFT JOIN dbo.dim_account a1 ON f.from_account_sk = a1.account_sk
LEFT JOIN dbo.dim_account a2 ON f.to_account_sk = a2.account_sk
LEFT JOIN dbo.dim_currency c1 ON f.payment_currency_sk = c1.currency_sk
LEFT JOIN dbo.dim_currency c2 ON f.receiving_currency_sk = c2.currency_sk
LEFT JOIN dbo.dim_payment_format p ON f.payment_format_sk = p.payment_format_sk;

-- Duplicate keys (should return no rows)
SELECT transaction_sk, COUNT(*) AS cnt FROM dbo.fact_transactions GROUP BY transaction_sk HAVING COUNT(*) > 1;
