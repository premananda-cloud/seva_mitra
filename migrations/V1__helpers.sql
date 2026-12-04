-- V1: shared helpers
-- Keeps updated_at correct no matter who writes the row (app, psql, import script).

CREATE FUNCTION set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;
