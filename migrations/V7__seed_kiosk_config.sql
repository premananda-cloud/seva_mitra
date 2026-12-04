-- V7: reference data the kiosk needs on first boot.
-- Gateway keys are NOT seeded; a super admin sets them via /admin/kiosk-config.
-- The default admin account is NOT seeded here either (no password hashes in SQL).

INSERT INTO kiosk_config (department, is_active, settings) VALUES
    ('electricity', TRUE, '{}'::jsonb),
    ('water',       TRUE, '{}'::jsonb),
    ('gas',         TRUE, '{}'::jsonb),
    ('municipal',   TRUE, '{}'::jsonb),
    ('global',      TRUE, '{
        "kiosk_name":       "SUVIDHA Kiosk",
        "kiosk_location":   "",
        "default_language": "en",
        "otp_expiry_secs":  300,
        "session_ttl_secs": 1800,
        "support_phone":    ""
    }'::jsonb)
ON CONFLICT (department) DO NOTHING;
