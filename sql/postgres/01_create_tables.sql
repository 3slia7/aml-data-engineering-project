-- Star schema + pipeline tables (PostgreSQL)
CREATE TABLE IF NOT EXISTS dim_currency (
    currency_sk   INT PRIMARY KEY,
    currency_code VARCHAR(100)
);
CREATE TABLE IF NOT EXISTS dim_payment_format (
    payment_format_sk   INT PRIMARY KEY,
    payment_format_name VARCHAR(100)
);
CREATE TABLE IF NOT EXISTS dim_date (
    date_sk        BIGINT PRIMARY KEY,
    full_timestamp TIMESTAMP,
    tx_date        DATE,
    tx_year        SMALLINT,
    tx_month       SMALLINT,
    tx_day         SMALLINT,
    day_of_week    SMALLINT,
    tx_hour        SMALLINT,
    tx_minute      SMALLINT
);
CREATE TABLE IF NOT EXISTS dim_account (
    account_sk     BIGINT PRIMARY KEY,
    bank_id        BIGINT,
    account_number VARCHAR(50)
);
CREATE TABLE IF NOT EXISTS fact_transactions (
    transaction_sk        BIGINT PRIMARY KEY,
    date_sk               BIGINT,
    from_account_sk       BIGINT,
    to_account_sk         BIGINT,
    payment_currency_sk   INT,
    receiving_currency_sk INT,
    payment_format_sk     INT,
    amount_paid           NUMERIC(28,6),
    amount_received       NUMERIC(28,6),
    is_laundering         SMALLINT
);

-- Raw staging: everything as text so bad values never break the load
CREATE TABLE IF NOT EXISTS staging_transactions (
    source_file        VARCHAR(200) NOT NULL,
    source_row_no      BIGINT       NOT NULL,
    tx_timestamp       TEXT,
    from_bank          TEXT,
    from_account       TEXT,
    to_bank            TEXT,
    to_account         TEXT,
    amount_received    TEXT,
    receiving_currency TEXT,
    amount_paid        TEXT,
    payment_currency   TEXT,
    payment_format     TEXT,
    is_laundering      TEXT,
    loaded_at          TIMESTAMPTZ DEFAULT now(),
    PRIMARY KEY (source_file, source_row_no)
);

CREATE TABLE IF NOT EXISTS transactions_rejected (
    source_file      VARCHAR(200) NOT NULL,
    source_row_no    BIGINT       NOT NULL,
    reject_reason    VARCHAR(50)  NOT NULL,
    tx_timestamp     TEXT,
    from_bank        TEXT,
    from_account     TEXT,
    to_bank          TEXT,
    to_account       TEXT,
    amount_paid      TEXT,
    payment_currency TEXT,
    rejected_at      TIMESTAMPTZ DEFAULT now(),
    PRIMARY KEY (source_file, source_row_no)
);

CREATE TABLE IF NOT EXISTS transactions_valid (
    source_file        VARCHAR(200) NOT NULL,
    source_row_no      BIGINT       NOT NULL,
    tx_timestamp       TIMESTAMP    NOT NULL,
    from_bank          BIGINT,
    from_account       VARCHAR(100) NOT NULL,
    to_bank            BIGINT,
    to_account         VARCHAR(100) NOT NULL,
    amount_received    NUMERIC(28,6),
    receiving_currency VARCHAR(100),
    amount_paid        NUMERIC(28,6) NOT NULL,
    payment_currency   VARCHAR(100) NOT NULL,
    payment_format     VARCHAR(100),
    is_laundering      SMALLINT,
    PRIMARY KEY (source_file, source_row_no)
);
CREATE INDEX IF NOT EXISTS ix_valid_sender ON transactions_valid (from_bank, from_account, tx_timestamp);

CREATE TABLE IF NOT EXISTS pipeline_runs (
    run_id        SERIAL PRIMARY KEY,
    run_started   TIMESTAMPTZ DEFAULT now(),
    read_rows     BIGINT,
    valid_rows    BIGINT,
    rejected_rows BIGINT,
    inserted_rows BIGINT,   -- new valid rows added by THIS run
    status        VARCHAR(20)
);

CREATE TABLE IF NOT EXISTS alert_fact (
    alert_id       BIGSERIAL PRIMARY KEY,
    scenario_code  VARCHAR(30)  NOT NULL,
    account_key    VARCHAR(150) NOT NULL,
    source_file    VARCHAR(200) NOT NULL,
    source_row_no  BIGINT       NOT NULL,
    time_reference TIMESTAMP    NOT NULL,
    value_trigger  NUMERIC(28,6) NOT NULL,
    created_at     TIMESTAMPTZ DEFAULT now(),
    UNIQUE (scenario_code, source_file, source_row_no)
);

-- Safe casts (PostgreSQL has no TRY_CAST)
CREATE OR REPLACE FUNCTION try_timestamp(t TEXT) RETURNS TIMESTAMP AS $$
BEGIN RETURN t::timestamp; EXCEPTION WHEN others THEN RETURN NULL; END $$
LANGUAGE plpgsql IMMUTABLE;

CREATE OR REPLACE FUNCTION try_numeric(t TEXT) RETURNS NUMERIC AS $$
BEGIN RETURN t::numeric; EXCEPTION WHEN others THEN RETURN NULL; END $$
LANGUAGE plpgsql IMMUTABLE;
