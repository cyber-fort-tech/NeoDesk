-- =====================================================
-- NeoDesk Enterprise Platform - Migration Runner
-- File: backend/database/schema/00_migration_runner.sql
-- Purpose: Master migration script to set up the entire database
-- Run this file to create the complete database structure
-- =====================================================

-- Set client encoding and timezone
SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- Enable timing to track migration performance
\timing on

-- Start transaction for atomic migration
BEGIN;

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

-- =====================================================
-- HELPER FUNCTIONS FOR MIGRATION
-- =====================================================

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

-- Function to check if migration already ran
CREATE OR REPLACE FUNCTION migration_exists(p_version VARCHAR(50))
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM schema_migrations 
        WHERE version = p_version AND success = TRUE
    );
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- SCHEMA VERSION TRACKING
-- =====================================================

DO $$
DECLARE
    start_time TIMESTAMP WITH TIME ZONE;
    end_time TIMESTAMP WITH TIME ZONE;
    execution_time INTEGER;
BEGIN
    -- Log the migration start
    RAISE NOTICE 'Starting NeoDesk database migration...';
    start_time := CURRENT_TIMESTAMP;
    
    -- Foundation Schema (01)
    IF NOT migration_exists('01_foundation') THEN
        RAISE NOTICE 'Running 01_foundation.sql...';
        \i 01_foundation.sql
        PERFORM log_migration('01_foundation', 'Foundation - Multi-tenancy and Core Tables');
        RAISE NOTICE 'Completed 01_foundation.sql';
    ELSE
        RAISE NOTICE 'Skipping 01_foundation.sql (already applied)';
    END IF;
    
    -- User Management Schema (02)
    IF NOT migration_exists('02_user_management') THEN
        RAISE NOTICE 'Running 02_user_management.sql...';
        \i 02_user_management.sql
        PERFORM log_migration('02_user_management', 'User Management - Authentication and Security');
        RAISE NOTICE 'Completed 02_user_management.sql';
    ELSE
        RAISE NOTICE 'Skipping 02_user_management.sql (already applied)';
    END IF;
    
    -- RBAC Schema (03)
    IF NOT migration_exists('03_rbac') THEN
        RAISE NOTICE 'Running 03_rbac.sql...';
        \i 03_rbac.sql
        PERFORM log_migration('03_rbac', 'RBAC - Roles, Permissions, and Access Control');
        RAISE NOTICE 'Completed 03_rbac.sql';
    ELSE
        RAISE NOTICE 'Skipping 03_rbac.sql (already applied)';
    END IF;
    
    -- Audit System Schema (04)
    IF NOT migration_exists('04_audit_system') THEN
        RAISE NOTICE 'Running 04_audit_system.sql...';
        \i 04_audit_system.sql
        PERFORM log_migration('04_audit_system', 'Audit System - Compliance and Logging');
        RAISE NOTICE 'Completed 04_audit_system.sql';
    ELSE
        RAISE NOTICE 'Skipping 04_audit_system.sql (already applied)';
    END IF;
    
    -- Calculate total execution time
    end_time := CURRENT_TIMESTAMP;
    execution_time := EXTRACT(EPOCH FROM (end_time - start_time)) * 1000;
    
    RAISE NOTICE 'Schema migration completed in % ms', execution_time;
    
EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION 'Migration failed: %', SQLERRM;
END $$;

-- =====================================================
-- POST-MIGRATION FOREIGN KEY SETUP
-- =====================================================

-- Add foreign key constraints that reference tables created in different files
DO $$
BEGIN
    -- Add foreign key from organizations to users (circular reference)
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_organizations_created_by'
    ) THEN
        ALTER TABLE organizations ADD CONSTRAINT fk_organizations_created_by 
            FOREIGN KEY (created_by_user_id) REFERENCES users(id);
    END IF;

    -- Add foreign key from system_settings to users
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_system_settings_created_by'
    ) THEN
        ALTER TABLE system_settings ADD CONSTRAINT fk_system_settings_created_by 
            FOREIGN KEY (created_by_user_id) REFERENCES users(id);
    END IF;

    RAISE NOTICE 'Foreign key constraints added successfully';
END $$;

-- =====================================================
-- SEED DATA INITIALIZATION
-- =====================================================

DO $$
BEGIN
    -- Run seed data if not already applied
    IF NOT migration_exists('05_seed_data') THEN
        RAISE NOTICE 'Running 05_seed_data.sql...';
        \i 05_seed_data.sql
        PERFORM log_migration('05_seed_data', 'Seed Data - Initial System Data');
        RAISE NOTICE 'Completed 05_seed_data.sql';
    ELSE
        RAISE NOTICE 'Skipping 05_seed_data.sql (already applied)';
    END IF;
END $$;

-- =====================================================
-- VERIFICATION AND VALIDATION
-- =====================================================

-- Verify all tables were created successfully
DO $$
DECLARE
    table_count INTEGER;
    expected_tables TEXT[] := ARRAY[
        'organizations', 'system_settings', 'users', 'user_sessions', 
        'user_invitations', 'password_history', 'security_events', 'user_preferences',
        'permissions', 'roles', 'role_permissions', 'user_roles', 'user_permissions', 
        'role_templates', 'audit_logs', 'data_access_logs', 'compliance_reports',
        'data_retention_policies', 'legal_holds', 'audit_configuration'
    ];
    missing_tables TEXT[] := '{}';
    table_name TEXT;
BEGIN
    -- Check for missing tables
    FOREACH table_name IN ARRAY expected_tables
    LOOP
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_name = table_name AND table_schema = 'public'
        ) THEN
            missing_tables := array_append(missing_tables, table_name);
        END IF;
    END LOOP;

    SELECT COUNT(*) INTO table_count 
    FROM information_schema.tables 
    WHERE table_schema = 'public' AND table_type = 'BASE TABLE';

    RAISE NOTICE 'Database verification complete:';
    RAISE NOTICE '- Total tables created: %', table_count;
    RAISE NOTICE '- Expected core tables: %', array_length(expected_tables, 1);
    
    IF array_length(missing_tables, 1) > 0 THEN
        RAISE WARNING 'Missing tables: %', array_to_string(missing_tables, ', ');
    ELSE
        RAISE NOTICE '- All core tables created successfully ✓';
    END IF;
END $$;

-- Check RLS is enabled on critical tables
DO $$
DECLARE
    rls_tables TEXT[] := ARRAY[
        'organizations', 'users', 'user_sessions', 'permissions', 'roles', 
        'user_roles', 'audit_logs', 'data_access_logs'
    ];
    table_name TEXT;
    rls_enabled BOOLEAN;
BEGIN
    RAISE NOTICE 'Verifying Row Level Security (RLS) configuration:';
    
    FOREACH table_name IN ARRAY rls_tables
    LOOP
        SELECT rowsecurity INTO rls_enabled
        FROM pg_tables 
        WHERE tablename = table_name AND schemaname = 'public';
        
        IF rls_enabled THEN
            RAISE NOTICE '- RLS enabled on %: ✓', table_name;
        ELSE
            RAISE WARNING '- RLS NOT enabled on %: ✗', table_name;
        END IF;
    END LOOP;
END $$;

-- =====================================================
-- PERFORMANCE OPTIMIZATION
-- =====================================================

-- Update table statistics for query optimization
ANALYZE;

-- =====================================================
-- MIGRATION COMPLETION
-- =====================================================

DO $$
DECLARE
    total_migrations INTEGER;
    successful_migrations INTEGER;
BEGIN
    SELECT COUNT(*) INTO total_migrations FROM schema_migrations;
    SELECT COUNT(*) INTO successful_migrations FROM schema_migrations WHERE success = TRUE;
    
    RAISE NOTICE '========================================';
    RAISE NOTICE 'NeoDesk Database Migration Summary';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Total migrations: %', total_migrations;
    RAISE NOTICE 'Successful: %', successful_migrations;
    RAISE NOTICE 'Failed: %', (total_migrations - successful_migrations);
    
    IF successful_migrations = total_migrations THEN
        RAISE NOTICE 'Status: ALL MIGRATIONS SUCCESSFUL ✓';
        RAISE NOTICE 'Database is ready for application use';
    ELSE
        RAISE WARNING 'Status: SOME MIGRATIONS FAILED ✗';
        RAISE WARNING 'Please check migration logs for details';
    END IF;
    
    RAISE NOTICE '========================================';
    
    -- Log the completion
    PERFORM log_migration('migration_complete', 'Database migration completed', NULL, 
        successful_migrations = total_migrations);
END $$;

-- Commit the transaction
COMMIT;

-- =====================================================
-- USAGE INSTRUCTIONS
-- =====================================================

/*
USAGE:
======

To set up the database, run:
psql -d your_database_name -f 00_migration_runner.sql

ENVIRONMENT SETUP:
==================

1. Create a PostgreSQL database:
   createdb neodesk_dev

2. Run the migration:
   psql -d neodesk_dev -f 00_migration_runner.sql

3. Verify the setup:
   psql -d neodesk_dev -c "SELECT * FROM schema_migrations ORDER BY executed_at;"

4. Check initial data:
   psql -d neodesk_dev -c "SELECT COUNT(*) as organizations FROM organizations;"
   psql -d neodesk_dev -c "SELECT COUNT(*) as permissions FROM permissions;"

DEVELOPMENT WORKFLOW:
====================

1. Make schema changes in individual files (01_foundation.sql, etc.)
2. Re-run this migration script - it will skip already applied migrations
3. Use the migration log to track what has been applied

PRODUCTION DEPLOYMENT:
=====================

1. Always backup the database before running migrations
2. Test migrations on a staging environment first
3. Monitor the migration logs for any issues
4. Verify all RLS policies are working correctly

*/

-- =====================================================
-- END OF MIGRATION RUNNER
-- =====================================================