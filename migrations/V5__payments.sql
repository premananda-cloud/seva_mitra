-- V5: payments
-- Payment history is financial record-keeping: users and payments that
-- reference them cannot be deleted out from under each other (RESTRICT).

CREATE TABLE payment_profiles (
    id                   VARCHAR(100) PRIMARY KEY,
    user_id              BIGINT       NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    portone_customer_id  VARCHAR(200),
    razorpay_customer_id VARCHAR(200),
    name                 VARCHAR(200) NOT NULL,
    contact              VARCHAR(20)  NOT NULL,
    email                VARCHAR(200),
    default_method       VARCHAR(50),
    preferred_gateway    VARCHAR(50)  NOT NULL DEFAULT 'portone',
    is_default           BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at           TIMESTAMPTZ  NOT NULL DEFAULT now(),

    CONSTRAINT uq_payment_profiles_user     UNIQUE (user_id),
    CONSTRAINT uq_payment_profiles_portone  UNIQUE (portone_customer_id),
    CONSTRAINT ck_payment_profiles_gateway  CHECK (preferred_gateway IN ('portone', 'razorpay', 'mock')),
    CONSTRAINT ck_payment_profiles_method   CHECK (
        default_method IS NULL OR default_method IN ('upi', 'card', 'netbanking')
    )
);
CREATE TRIGGER trg_payment_profiles_updated_at BEFORE UPDATE ON payment_profiles
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();


CREATE TABLE payments (
    id                 VARCHAR(100) PRIMARY KEY,

    -- Who paid: a registered user, a kiosk visitor, or both.
    user_id            BIGINT       REFERENCES users (id)         ON DELETE RESTRICT,
    kiosk_session_id   BIGINT       REFERENCES kiosk_sessions (id) ON DELETE RESTRICT,

    bill_id            VARCHAR(100) NOT NULL,
    department         VARCHAR(50)  NOT NULL,
    consumer_number    VARCHAR(100),
    billing_period     VARCHAR(20),                         -- YYYY-MM, or YYYY for annual tax

    amount             NUMERIC(12,2) NOT NULL,
    currency           CHAR(3)       NOT NULL DEFAULT 'INR',

    gateway            VARCHAR(50)  NOT NULL,
    gateway_payment_id VARCHAR(200),
    gateway_order_id   VARCHAR(200),
    gateway_status     VARCHAR(50),
    payment_method     VARCHAR(50),
    reference_no       VARCHAR(100),

    status             VARCHAR(50)  NOT NULL DEFAULT 'pending',
    error_message      TEXT,
    metadata           JSONB        NOT NULL DEFAULT '{}'::jsonb,

    created_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    paid_at            TIMESTAMPTZ,

    CONSTRAINT uq_payments_reference_no UNIQUE (reference_no),
    CONSTRAINT ck_payments_payer      CHECK (user_id IS NOT NULL OR kiosk_session_id IS NOT NULL),
    CONSTRAINT ck_payments_amount     CHECK (amount > 0),
    CONSTRAINT ck_payments_department CHECK (department IN ('electricity', 'water', 'gas', 'municipal')),
    CONSTRAINT ck_payments_gateway    CHECK (gateway IN ('portone', 'razorpay', 'mock')),
    CONSTRAINT ck_payments_method     CHECK (
        payment_method IS NULL OR payment_method IN ('upi', 'card', 'netbanking')
    ),
    CONSTRAINT ck_payments_status     CHECK (
        status IN ('pending', 'paid', 'failed', 'refunded', 'offline_queued')
    )
);

CREATE INDEX idx_payments_user            ON payments (user_id) WHERE user_id IS NOT NULL;
CREATE INDEX idx_payments_kiosk_session   ON payments (kiosk_session_id) WHERE kiosk_session_id IS NOT NULL;
CREATE INDEX idx_payments_dept_status     ON payments (department, status);
CREATE INDEX idx_payments_created_at      ON payments (created_at DESC);
CREATE INDEX idx_payments_consumer_number ON payments (consumer_number) WHERE consumer_number IS NOT NULL;
CREATE INDEX idx_payments_gateway_order   ON payments (gateway_order_id) WHERE gateway_order_id IS NOT NULL;
-- Webhook idempotency: the same gateway payment can never be recorded twice
CREATE UNIQUE INDEX uq_payments_gateway_payment
    ON payments (gateway, gateway_payment_id) WHERE gateway_payment_id IS NOT NULL;

CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON payments
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();


CREATE TABLE refunds (
    id                VARCHAR(100)  PRIMARY KEY,
    payment_id        VARCHAR(100)  NOT NULL REFERENCES payments (id) ON DELETE RESTRICT,
    amount            NUMERIC(12,2) NOT NULL,
    reason            TEXT,
    gateway_refund_id VARCHAR(200),
    status            VARCHAR(50)   NOT NULL DEFAULT 'pending',
    created_at        TIMESTAMPTZ   NOT NULL DEFAULT now(),

    CONSTRAINT ck_refunds_amount CHECK (amount > 0)
);
CREATE INDEX idx_refunds_payment ON refunds (payment_id);
