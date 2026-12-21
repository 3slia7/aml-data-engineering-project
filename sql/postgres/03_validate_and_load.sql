-- Split staging into valid / rejected, then log the run. Safe to re-run.
DO $$
DECLARE
    v_rej BIGINT; v_ins BIGINT; v_read BIGINT; v_valid BIGINT; v_rejtotal BIGINT;
BEGIN
    INSERT INTO transactions_rejected
        (source_file, source_row_no, reject_reason, tx_timestamp, from_bank, from_account,
         to_bank, to_account, amount_paid, payment_currency)
    SELECT source_file, source_row_no, reject_reason, tx_timestamp, from_bank, from_account,
           to_bank, to_account, amount_paid, payment_currency
    FROM (
        SELECT s.*,
          CASE
            WHEN try_timestamp(s.tx_timestamp) IS NULL                              THEN 'INVALID_TIMESTAMP'
            WHEN NULLIF(btrim(s.from_account),'') IS NULL
              OR NULLIF(btrim(s.to_account),'')   IS NULL                           THEN 'MISSING_ACCOUNT'
            WHEN try_numeric(s.amount_paid) IS NULL                                 THEN 'NON_NUMERIC_AMOUNT'
            WHEN try_numeric(s.amount_paid) < 0                                     THEN 'NEGATIVE_AMOUNT'
            WHEN NULLIF(btrim(s.payment_currency),'') IS NULL                       THEN 'EMPTY_CURRENCY'
          END AS reject_reason
        FROM staging_transactions s
    ) x
    WHERE reject_reason IS NOT NULL
    ON CONFLICT (source_file, source_row_no) DO NOTHING;
    GET DIAGNOSTICS v_rej = ROW_COUNT;

    INSERT INTO transactions_valid
    SELECT s.source_file, s.source_row_no,
           try_timestamp(s.tx_timestamp),
           try_numeric(s.from_bank)::bigint, btrim(s.from_account),
           try_numeric(s.to_bank)::bigint,   btrim(s.to_account),
           try_numeric(s.amount_received), s.receiving_currency,
           try_numeric(s.amount_paid), s.payment_currency, s.payment_format,
           try_numeric(s.is_laundering)::smallint
    FROM staging_transactions s
    WHERE NOT EXISTS (SELECT 1 FROM transactions_rejected r
                      WHERE r.source_file = s.source_file AND r.source_row_no = s.source_row_no)
    ON CONFLICT (source_file, source_row_no) DO NOTHING;
    GET DIAGNOSTICS v_ins = ROW_COUNT;

    SELECT COUNT(*) INTO v_read     FROM staging_transactions;
    SELECT COUNT(*) INTO v_valid    FROM transactions_valid;
    SELECT COUNT(*) INTO v_rejtotal FROM transactions_rejected;

    INSERT INTO pipeline_runs (read_rows, valid_rows, rejected_rows, inserted_rows, status)
    VALUES (v_read, v_valid, v_rejtotal, v_ins,
            CASE WHEN v_read = v_valid + v_rejtotal THEN 'SUCCESS' ELSE 'FAILED' END);
END $$;

SELECT reject_reason, COUNT(*) FROM transactions_rejected GROUP BY reject_reason ORDER BY 1;
SELECT * FROM pipeline_runs ORDER BY run_id DESC LIMIT 5;
