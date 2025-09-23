-- =====================================================
-- NeoDesk Enterprise Platform - Migration Runner
-- File: 00_migration_runner.sql
-- =====================================================

-- Set client encoding and timezone
SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- Enable timing to track migration performance
\timing on

-- =====================================================
-- MIGRATION LOG TABLE (Create first for tracking)
-- =====================================================

CREATE TABLE IF NOT EXISTS schema_migrations (
    id SERIAL PRIMARY KEY,
    version VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(255) NOT NULL,
    executed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    execution_time_ms INTEGER,
    checksum VARCHAR(64),
    success BOOLEAN DEFAULT TRUE,
    error_message TEXT
);

-- Function to log migration execution
CREATE OR REPLACE FUNCTION log_migration(
    p_version VARCHAR(50),
    p_name VARCHAR(255),
    p_execution_time_ms INTEGER DEFAULT NULL,
    p_success BOOLEAN DEFAULT TRUE,
    p_error_message TEXT DEFAULT NULL
)
RETURNS VOID AS $$
BEGIN
    INSERT INTO schema_migrations (version, name, execution_time_ms, success, error_message)
    VALUES (p_version, p_name, p_execution_time_ms, p_success, p_error_message)
    ON CONFLICT (version) DO UPDATE SET
        executed_at = CURRENT_TIMESTAMP,
        execution_time_ms = EXCLUDED.execution_time_ms,
        success = EXCLUDED.success,
        error_message = EXCLUDED.error_message;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- MIGRATION EXECUTION
-- =====================================================

-- This block executes individual migration scripts one by one
-- Note: Run each script individually outside of a transaction to avoid conflicts
-- Usage: \i 01_foundation.sql, etc.

\echo 'Starting migration...'

\echo 'Running 01_foundation.sql'
\i 01_foundation.sql
SELECT log_migration('01_foundation', 'Foundation - Multi-tenancy and Core Tables');

\echo 'Running 02_user_management.sql'
\i 02_user_management.sql
SELECT log_migration('02_user_management', 'User Management - Authentication and Security');

\echo 'Running 03_rbac.sql'
\i 03_rbac.sql
SELECT log_migration('03_rbac', 'RBAC - Roles, Permissions, and Access Control');

\echo 'Running 04_audit_system.sql'
\i 04_audit_system.sql
SELECT log_migration('04_audit_system', 'Audit System - Compliance and Logging');

\echo 'Running 05_seed_data.sql'
\i 05_seed_data.sql
SELECT log_migration('05_seed_data', 'Seed Data - Initial System Data');

\echo 'Migration completed successfully!'

-- =====================================================
-- END OF MIGRATION RUNNER
-- =====================================================
