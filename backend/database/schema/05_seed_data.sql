-- =====================================================
-- NeoDesk Enterprise Platform - Seed Data
-- File: backend/database/schema/05_seed_data.sql
-- Purpose: Initial system data, super admin user, and default configurations
-- Dependencies: All previous schema files (01-04)
-- =====================================================

-- Drop existing temp table if it exists
DROP TABLE IF EXISTS seed_variables;

-- =====================================================
-- INITIAL SYSTEM ORGANIZATION (Platform Management)
-- =====================================================

-- Create the system organization for platform management
DO $$
DECLARE
    v_system_org_id UUID;
BEGIN
    -- Create temporary table to store variables across DO blocks
    CREATE TEMP TABLE IF NOT EXISTS seed_variables (
        key VARCHAR PRIMARY KEY,
        value TEXT
    );

    -- Only create if not exists
    IF NOT EXISTS (SELECT 1 FROM organizations WHERE subdomain = 'system') THEN
        -- Create system organization
        INSERT INTO organizations (
            id,
            name,
            display_name,
            subdomain,
            slug,
            email,
            business_type,
            plan_type,
            status,
            max_users,
            max_projects,
            max_storage_gb,
            enforce_mfa,
            features_enabled,
            country,
            timezone,
            locale,
            currency
        ) VALUES (
            gen_random_uuid(),
            'NeoDesk System',
            'NeoDesk Platform Administration',
            'system',
            'neodesk-system',
            'admin@neodesk.com',
            'company',
            'enterprise',
            'active',
            1000, -- Max users for system org
            1000, -- Max projects
            1000, -- Max storage GB
            TRUE, -- Enforce MFA for system users
            '{"all_features": true, "beta_features": true, "advanced_security": true, "white_label": true}',
            'United States',
            'America/New_York',
            'en_US',
            'USD'
        ) RETURNING id INTO v_system_org_id;
        
        RAISE NOTICE 'Created system organization with ID: %', v_system_org_id;
    ELSE
        SELECT id INTO v_system_org_id FROM organizations WHERE subdomain = 'system';
        RAISE NOTICE 'System organization already exists with ID: %', v_system_org_id;
    END IF;
    
    -- Store the system org ID
    INSERT INTO seed_variables (key, value) VALUES 
        ('system_org_id', v_system_org_id::TEXT)
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
END $$;

-- =====================================================
-- SUPER ADMIN USER CREATION
-- =====================================================

DO $$
DECLARE
    v_system_org_id UUID;
    v_super_admin_id UUID;
    v_password_hash VARCHAR;
    v_api_key VARCHAR;
BEGIN
    -- Get system org ID from temporary table
    SELECT value::UUID INTO v_system_org_id FROM seed_variables WHERE key = 'system_org_id';
    
    -- Only create if not exists
    IF NOT EXISTS (SELECT 1 FROM users WHERE email = 'admin@neodesk.com') THEN
        -- Generate a secure password hash for 'ChangeMe123!'
        -- In production, this should be changed immediately
        v_password_hash := crypt('ChangeMe123!', gen_salt('bf', 12));
        
        -- Generate API key
        v_api_key := 'ndk_' || encode(gen_random_bytes(32), 'hex');
        
        -- Create super admin user
        INSERT INTO users (
            id,
            organization_id,
            email,
            email_verified,
            first_name,
            last_name,
            display_name,
            title,
            password_hash,
            password_changed_at,
            status,
            user_type,
            is_organization_owner,
            mfa_enforced,
            api_key,
            api_key_created_at,
            gdpr_consent_given,
            marketing_consent,
            analytics_consent,
            terms_accepted_version,
            terms_accepted_date,
            privacy_policy_accepted_version,
            privacy_policy_accepted_date,
            preferences,
            timezone
        ) VALUES (
            gen_random_uuid(),
            v_system_org_id,
            'admin@neodesk.com',
            TRUE,
            'System',
            'Administrator',
            'Super Admin',
            'Platform Administrator',
            v_password_hash,
            CURRENT_TIMESTAMP,
            'active',
            'super_admin',
            TRUE,
            TRUE, -- MFA enforced for super admin
            v_api_key,
            CURRENT_TIMESTAMP,
            TRUE,
            FALSE,
            TRUE,
            '1.0',
            CURRENT_TIMESTAMP,
            '1.0',
            CURRENT_TIMESTAMP,
            '{"theme": "dark", "sidebar_collapsed": false, "notifications": {"all": true}}',
            'America/New_York'
        ) RETURNING id INTO v_super_admin_id;
        
        RAISE NOTICE 'Created super admin user with ID: %', v_super_admin_id;
        RAISE NOTICE 'Super admin credentials:';
        RAISE NOTICE ' Email: admin@neodesk.com';
        RAISE NOTICE ' Password: ChangeMe123! (CHANGE IMMEDIATELY)';
        RAISE NOTICE ' API Key: %', v_api_key;
        
        -- Update organization created_by
        UPDATE organizations
        SET created_by_user_id = v_super_admin_id
        WHERE id = v_system_org_id;
    ELSE
        SELECT id INTO v_super_admin_id FROM users WHERE email = 'admin@neodesk.com';
        RAISE NOTICE 'Super admin user already exists with ID: %', v_super_admin_id;
    END IF;
    
    -- Store super admin ID
    INSERT INTO seed_variables (key, value) VALUES 
        ('super_admin_id', v_super_admin_id::TEXT)
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
END $$;

-- =====================================================
-- SYSTEM ROLES CREATION
-- =====================================================

DO $$
DECLARE
    v_system_org_id UUID;
    v_super_admin_id UUID;
    v_super_admin_role_id UUID;
    v_org_admin_role_id UUID;
    v_system_perm_ids UUID[];
    v_org_perm_ids UUID[];
    v_perm_id UUID;
BEGIN
    -- Get stored variables
    SELECT value::UUID INTO v_system_org_id FROM seed_variables WHERE key = 'system_org_id';
    SELECT value::UUID INTO v_super_admin_id FROM seed_variables WHERE key = 'super_admin_id';
    
    -- Create Super Admin Role (if not exists)
    IF NOT EXISTS (SELECT 1 FROM roles WHERE organization_id = v_system_org_id AND name = 'super_admin') THEN
        INSERT INTO roles (
            id,
            organization_id,
            name,
            display_name,
            description,
            color,
            icon,
            role_type,
            role_category,
            is_system_role,
            is_exclusive,
            requires_approval,
            requires_mfa,
            created_by_user_id
        ) VALUES (
            gen_random_uuid(),
            v_system_org_id,
            'super_admin',
            'Super Administrator',
            'Platform super administrator with full system access',
            '#DC2626', -- Red color for high privilege
            'crown',
            'system',
            'executive',
            TRUE,
            TRUE, -- Exclusive role
            TRUE, -- Requires approval
            TRUE, -- Requires MFA
            v_super_admin_id
        ) RETURNING id INTO v_super_admin_role_id;
        
        RAISE NOTICE 'Created Super Admin role with ID: %', v_super_admin_role_id;
    ELSE
        SELECT id INTO v_super_admin_role_id FROM roles
        WHERE organization_id = v_system_org_id AND name = 'super_admin';
        RAISE NOTICE 'Super Admin role already exists with ID: %', v_super_admin_role_id;
    END IF;

    -- Create Organization Admin Role (if not exists)
    IF NOT EXISTS (SELECT 1 FROM roles WHERE organization_id IS NULL AND name = 'org_admin') THEN
        INSERT INTO roles (
            id,
            organization_id,
            name,
            display_name,
            description,
            color,
            icon,
            role_type,
            role_category,
            is_system_role,
            requires_mfa,
            is_template,
            created_by_user_id
        ) VALUES (
            gen_random_uuid(),
            NULL, -- System-wide template role
            'org_admin',
            'Organization Administrator',
            'Organization administrator with full organizational access',
            '#7C3AED', -- Purple color
            'settings',
            'system',
            'executive',
            TRUE,
            TRUE, -- Requires MFA
            TRUE, -- Is template
            v_super_admin_id
        ) RETURNING id INTO v_org_admin_role_id;
        
        RAISE NOTICE 'Created Organization Admin role template with ID: %', v_org_admin_role_id;
    ELSE
        SELECT id INTO v_org_admin_role_id FROM roles WHERE organization_id IS NULL AND name = 'org_admin';
        RAISE NOTICE 'Organization Admin role template already exists with ID: %', v_org_admin_role_id;
    END IF;

    -- Get system permission IDs
    SELECT ARRAY_AGG(id) INTO v_system_perm_ids
    FROM permissions
    WHERE organization_id IS NULL
      AND permission_key IN (
        'system.admin.full',
        'organizations.manage',
        'system.settings.manage'
      );

    -- Assign all system permissions to Super Admin role
    IF v_super_admin_role_id IS NOT NULL AND array_length(v_system_perm_ids, 1) > 0 THEN
        FOREACH v_perm_id IN ARRAY v_system_perm_ids
        LOOP
            INSERT INTO role_permissions (
                organization_id,
                role_id,
                permission_id,
                grant_type,
                created_by_user_id
            ) VALUES (
                v_system_org_id,
                v_super_admin_role_id,
                v_perm_id,
                'grant',
                v_super_admin_id
            ) ON CONFLICT (organization_id, role_id, permission_id) DO NOTHING;
        END LOOP;
        
        RAISE NOTICE 'Assigned % system permissions to Super Admin role', array_length(v_system_perm_ids, 1);
    END IF;

    -- Get organization admin permission IDs
    SELECT ARRAY_AGG(id) INTO v_org_perm_ids
    FROM permissions
    WHERE organization_id IS NULL
      AND permission_key IN (
        'organization.settings.manage',
        'organization.billing.manage',
        'organization.integrations.manage',
        'users.create',
        'users.view.all',
        'users.edit.profile',
        'users.delete',
        'users.manage.roles',
        'projects.view.all',
        'analytics.view.organization',
        'audit.view.logs'
      );

    -- Assign permissions to Organization Admin template role
    IF v_org_admin_role_id IS NOT NULL AND array_length(v_org_perm_ids, 1) > 0 THEN
        FOREACH v_perm_id IN ARRAY v_org_perm_ids
        LOOP
            INSERT INTO role_permissions (
                organization_id,
                role_id,
                permission_id,
                grant_type,
                created_by_user_id
            ) VALUES (
                NULL, -- System template
                v_org_admin_role_id,
                v_perm_id,
                'grant',
                v_super_admin_id
            ) ON CONFLICT (organization_id, role_id, permission_id) DO NOTHING;
        END LOOP;
        
        RAISE NOTICE 'Assigned % permissions to Organization Admin template', array_length(v_org_perm_ids, 1);
    END IF;

    -- Store role IDs
    INSERT INTO seed_variables (key, value) VALUES 
        ('super_admin_role_id', v_super_admin_role_id::TEXT),
        ('org_admin_role_id', COALESCE(v_org_admin_role_id::TEXT, ''))
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
END $$;

-- =====================================================
-- ASSIGN SUPER ADMIN ROLE TO SUPER ADMIN USER
-- =====================================================

DO $$
DECLARE
    v_system_org_id UUID;
    v_super_admin_id UUID;
    v_super_admin_role_id UUID;
BEGIN
    -- Get stored variables
    SELECT value::UUID INTO v_system_org_id FROM seed_variables WHERE key = 'system_org_id';
    SELECT value::UUID INTO v_super_admin_id FROM seed_variables WHERE key = 'super_admin_id';
    SELECT value::UUID INTO v_super_admin_role_id FROM seed_variables WHERE key = 'super_admin_role_id';
    
    -- Assign Super Admin role to Super Admin user
    IF NOT EXISTS (
        SELECT 1 FROM user_roles
        WHERE user_id = v_super_admin_id AND role_id = v_super_admin_role_id
    ) THEN
        INSERT INTO user_roles (
            organization_id,
            user_id,
            role_id,
            assignment_type,
            is_primary_role,
            assigned_by_user_id,
            assignment_reason,
            approval_status
        ) VALUES (
            v_system_org_id,
            v_super_admin_id,
            v_super_admin_role_id,
            'permanent',
            TRUE,
            v_super_admin_id, -- Self-assigned for initial setup
            'Initial system setup - Super Admin role assignment',
            'approved'
        );
        
        RAISE NOTICE 'Assigned Super Admin role to Super Admin user';
    ELSE
        RAISE NOTICE 'Super Admin role already assigned to Super Admin user';
    END IF;
END $$;

-- =====================================================
-- DEFAULT AUDIT CONFIGURATION FOR SYSTEM ORG
-- =====================================================

DO $$
DECLARE
    v_system_org_id UUID;
BEGIN
    -- Get stored variables
    SELECT value::UUID INTO v_system_org_id FROM seed_variables WHERE key = 'system_org_id';
    
    -- Create comprehensive audit configuration for system org
    PERFORM create_default_audit_config(v_system_org_id);
    
    -- Update to maximum audit level for system org
    UPDATE audit_configuration
    SET
        audit_level = 'maximum',
        always_audit_pii_access = TRUE,
        always_audit_financial_data = TRUE,
        always_audit_admin_actions = TRUE,
        real_time_monitoring_enabled = TRUE,
        alert_on_high_risk_events = TRUE,
        gdpr_enhanced_logging = TRUE,
        sox_compliance_mode = TRUE
    WHERE organization_id = v_system_org_id;
    
    RAISE NOTICE 'Created maximum-level audit configuration for system organization';
END $$;

-- =====================================================
-- SAMPLE ORGANIZATION FOR DEVELOPMENT
-- =====================================================

DO $$
DECLARE
    v_sample_org_id UUID;
    v_sample_admin_id UUID;
    v_password_hash VARCHAR;
BEGIN
    -- Only create sample org in development (assume development if no setting exists)
    IF current_setting('seed.create_sample_org', true) = 'true' OR
       current_setting('app.environment', true) = 'development' OR
       NOT EXISTS (SELECT 1 FROM pg_settings WHERE name = 'seed.create_sample_org') THEN
        
        -- Create sample organization
        IF NOT EXISTS (SELECT 1 FROM organizations WHERE subdomain = 'acme') THEN
            INSERT INTO organizations (
                id,
                name,
                display_name,
                subdomain,
                slug,
                email,
                business_type,
                plan_type,
                status,
                max_users,
                max_projects,
                max_storage_gb,
                features_enabled,
                country
            ) VALUES (
                gen_random_uuid(),
                'Acme Corporation',
                'Acme Corp',
                'acme',
                'acme-corp',
                'admin@acme.com',
                'company',
                'professional',
                'active',
                100,
                50,
                50,
                '{"projects": true, "analytics": true, "api_access": true}',
                'United States'
            ) RETURNING id INTO v_sample_org_id;

            -- Create sample admin user
            v_password_hash := crypt('Admin123!', gen_salt('bf', 12));
            
            INSERT INTO users (
                organization_id,
                email,
                email_verified,
                first_name,
                last_name,
                display_name,
                password_hash,
                status,
                user_type,
                is_organization_owner,
                gdpr_consent_given,
                terms_accepted_version,
                terms_accepted_date
            ) VALUES (
                v_sample_org_id,
                'admin@acme.com',
                TRUE,
                'John',
                'Admin',
                'John Admin',
                v_password_hash,
                'active',
                'org_admin',
                TRUE,
                TRUE,
                '1.0',
                CURRENT_TIMESTAMP
            ) RETURNING id INTO v_sample_admin_id;

            -- Update organization created_by
            UPDATE organizations
            SET created_by_user_id = v_sample_admin_id
            WHERE id = v_sample_org_id;

            -- Create default audit config for sample org
            PERFORM create_default_audit_config(v_sample_org_id);

            RAISE NOTICE 'Created sample organization "Acme Corporation"';
            RAISE NOTICE 'Sample admin credentials:';
            RAISE NOTICE ' Email: admin@acme.com';
            RAISE NOTICE ' Password: Admin123!';
            RAISE NOTICE ' Subdomain: acme.neodesk.com';
        END IF;
    END IF;
END $$;

-- =====================================================
-- ADDITIONAL SYSTEM PERMISSIONS
-- =====================================================

-- Add any missing system permissions that might be needed
INSERT INTO permissions (organization_id, permission_key, display_name, description, module, category, resource_type, action_type, scope_level, risk_level, business_impact) VALUES
    -- Super Admin specific permissions
    (NULL, 'system.maintenance.mode', 'Enable Maintenance Mode', 'Enable/disable system maintenance mode', 'system', 'administration', 'system', 'manage', 'system', 'high', 'critical'),
    (NULL, 'system.backup.manage', 'Manage System Backups', 'Create and manage system backups', 'system', 'administration', 'backup', 'manage', 'system', 'high', 'high'),
    (NULL, 'system.logs.view', 'View System Logs', 'Access system-level logs and diagnostics', 'system', 'administration', 'logs', 'read', 'system', 'medium', 'medium'),
    
    -- Enhanced organization management
    (NULL, 'organizations.suspend', 'Suspend Organizations', 'Suspend organization accounts', 'organizations', 'administration', 'organization', 'manage', 'system', 'high', 'high'),
    (NULL, 'organizations.billing.view', 'View All Organization Billing', 'View billing information for all organizations', 'organizations', 'finance', 'billing', 'read', 'system', 'high', 'medium')
ON CONFLICT (organization_id, permission_key) DO NOTHING;

-- =====================================================
-- UPDATE SYSTEM SETTINGS
-- =====================================================

-- Update system settings with production-ready defaults
UPDATE system_settings SET setting_value = '"2.0.0"' WHERE setting_key = 'platform.version';

INSERT INTO system_settings (setting_key, setting_category, setting_value, description, is_public) VALUES
    -- Security settings
    ('auth.mfa_grace_period_hours', 'security', '24', 'Grace period for MFA setup after account creation', false),
    ('auth.session_concurrent_limit', 'security', '5', 'Maximum concurrent sessions per user', false),
    ('auth.password_history_count', 'security', '5', 'Number of previous passwords to remember', false),
    ('auth.account_lockout_duration_minutes', 'security', '30', 'Account lockout duration after max failed attempts', false),
    ('auth.password_expiry_days', 'security', '90', 'Password expiration period in days (0 = never)', false),
    
    -- API settings
    ('api.rate_limit_burst', 'api', '100', 'Burst limit for API rate limiting', false),
    ('api.webhook_timeout_seconds', 'api', '30', 'Webhook request timeout', false),
    ('api.max_request_size_mb', 'api', '50', 'Maximum API request size', false),
    
    -- File and storage settings
    ('file.allowed_extensions', 'storage', '["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "jpg", "jpeg", "png", "gif", "svg"]', 'Allowed file extensions for uploads', false),
    ('file.scan_for_viruses', 'storage', 'true', 'Enable virus scanning for uploaded files', false),
    ('file.auto_backup_enabled', 'storage', 'true', 'Enable automatic file backups', false),
    
    -- Email and communication
    ('email.from_address', 'communication', '"noreply@neodesk.com"', 'Default from email address', false),
    ('email.reply_to_address', 'communication', '"support@neodesk.com"', 'Default reply-to email address', false),
    ('email.max_send_rate_per_hour', 'communication', '1000', 'Maximum emails per hour per organization', false),
    
    -- Feature flags
    ('features.beta_access_enabled', 'features', 'false', 'Enable beta feature access', false),
    ('features.api_v2_enabled', 'features', 'true', 'Enable API v2 endpoints', false),
    ('features.advanced_analytics', 'features', 'true', 'Enable advanced analytics features', false),
    ('features.white_label_branding', 'features', 'false', 'Enable white-label branding options', false),
    
    -- Performance and scaling
    ('performance.cache_ttl_seconds', 'performance', '3600', 'Default cache TTL in seconds', false),
    ('performance.query_timeout_seconds', 'performance', '30', 'Database query timeout', false),
    ('performance.max_export_records', 'performance', '100000', 'Maximum records for data export', false),
    
    -- Compliance and audit
    ('compliance.data_retention_default_days', 'compliance', '2555', 'Default data retention period (7 years)', false),
    ('compliance.anonymization_delay_days', 'compliance', '30', 'Days to wait before anonymizing deleted user data', false),
    ('compliance.audit_log_compression_days', 'compliance', '90', 'Compress audit logs after this many days', false),
    
    -- Monitoring and alerting
    ('monitoring.health_check_interval_seconds', 'monitoring', '60', 'Health check interval', false),
    ('monitoring.alert_email_recipients', 'monitoring', '["admin@neodesk.com"]', 'Email addresses for system alerts', false),
    ('monitoring.performance_threshold_ms', 'monitoring', '1000', 'Performance alert threshold in milliseconds', false)
ON CONFLICT (organization_id, setting_key) DO NOTHING;

-- =====================================================
-- AUDIT LOG FOR INITIAL SETUP
-- =====================================================

DO $$
DECLARE
    v_system_org_id UUID;
    v_super_admin_id UUID;
BEGIN
    -- Get stored variables
    SELECT value::UUID INTO v_system_org_id FROM seed_variables WHERE key = 'system_org_id';
    SELECT value::UUID INTO v_super_admin_id FROM seed_variables WHERE key = 'super_admin_id';
    
    -- Log the initial system setup
    PERFORM log_audit_event(
        v_system_org_id,
        'SYSTEM_INITIALIZATION',
        'system_admin',
        'system',
        v_system_org_id,
        v_super_admin_id,
        'Initial NeoDesk platform setup completed with super admin user and system organization',
        NULL,
        jsonb_build_object(
            'super_admin_email', 'admin@neodesk.com',
            'system_org_subdomain', 'system',
            'permissions_count', (SELECT COUNT(*) FROM permissions WHERE organization_id IS NULL),
            'roles_created', (SELECT COUNT(*) FROM roles WHERE organization_id = v_system_org_id)
        ),
        jsonb_build_object('setup_version', '1.0', 'database_version', '1.0'),
        0.1, -- Low risk score for setup
        'internal'
    );
    
    RAISE NOTICE 'Logged initial system setup in audit trail';
END $$;

-- =====================================================
-- VERIFICATION AND SUMMARY
-- =====================================================

DO $$
DECLARE
    v_org_count INTEGER;
    v_user_count INTEGER;
    v_permission_count INTEGER;
    v_role_count INTEGER;
    v_system_setting_count INTEGER;
    v_super_admin_email VARCHAR;
    v_system_org_id UUID;
    v_super_admin_id UUID;
BEGIN
    -- Get stored variables (with error handling)
    BEGIN
        SELECT value::UUID INTO v_system_org_id FROM seed_variables WHERE key = 'system_org_id';
        SELECT value::UUID INTO v_super_admin_id FROM seed_variables WHERE key = 'super_admin_id';
    EXCEPTION WHEN OTHERS THEN
        -- Handle case where variables don't exist
        SELECT id INTO v_system_org_id FROM organizations WHERE subdomain = 'system' LIMIT 1;
        SELECT id INTO v_super_admin_id FROM users WHERE email = 'admin@neodesk.com' LIMIT 1;
    END;
    
    -- Count created entities
    SELECT COUNT(*) INTO v_org_count FROM organizations;
    SELECT COUNT(*) INTO v_user_count FROM users;
    SELECT COUNT(*) INTO v_permission_count FROM permissions WHERE organization_id IS NULL;
    SELECT COUNT(*) INTO v_role_count FROM roles;
    SELECT COUNT(*) INTO v_system_setting_count FROM system_settings WHERE organization_id IS NULL;
    
    -- Get super admin email for confirmation
    SELECT email INTO v_super_admin_email FROM users WHERE user_type = 'super_admin' LIMIT 1;
    
    RAISE NOTICE '========================================';
    RAISE NOTICE 'NEODESK SEED DATA SUMMARY';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Organizations created: %', v_org_count;
    RAISE NOTICE 'Users created: %', v_user_count;
    RAISE NOTICE 'System permissions: %', v_permission_count;
    RAISE NOTICE 'Roles created: %', v_role_count;
    RAISE NOTICE 'System settings: %', v_system_setting_count;
    RAISE NOTICE '';
    RAISE NOTICE 'SUPER ADMIN ACCESS:';
    RAISE NOTICE 'Email: %', COALESCE(v_super_admin_email, 'admin@neodesk.com');
    RAISE NOTICE 'Password: ChangeMe123! (CHANGE IMMEDIATELY)';
    RAISE NOTICE 'System URL: https://system.neodesk.com';
    RAISE NOTICE '';
    RAISE NOTICE 'SAMPLE ORGANIZATION:';
    RAISE NOTICE 'URL: https://acme.neodesk.com';
    RAISE NOTICE 'Email: admin@acme.com';
    RAISE NOTICE 'Password: Admin123!';
    RAISE NOTICE '';
    RAISE NOTICE 'SECURITY REMINDERS:';
    RAISE NOTICE '1. Change default passwords immediately';
    RAISE NOTICE '2. Enable MFA for all admin accounts';
    RAISE NOTICE '3. Review and update system settings';
    RAISE NOTICE '4. Configure proper SSL certificates';
    RAISE NOTICE '5. Set up monitoring and backups';
    RAISE NOTICE '========================================';
END $$;

-- Clean up temporary table
DROP TABLE IF EXISTS seed_variables;

-- =====================================================
-- PRODUCTION SECURITY CHECKLIST
-- =====================================================

/*
PRODUCTION DEPLOYMENT SECURITY CHECKLIST:
==========================================

IMMEDIATE ACTIONS (Before going live):
1. Change super admin password from 'ChangeMe123!'
2. Enable MFA for super admin account
3. Review and update system_settings for your environment
4. Configure proper email settings (SMTP)
5. Set up SSL certificates for all subdomains
6. Configure database connection encryption
7. Set up proper backup procedures
8. Configure monitoring and alerting

ENVIRONMENT VARIABLES REQUIRED:
1. DATABASE_URL - PostgreSQL connection string
2. REDIS_URL - Redis connection string (for sessions/cache)
3. JWT_SECRET - Strong random secret for JWT tokens
4. ENCRYPTION_KEY - For encrypting sensitive data
5. SMTP_* settings for email delivery
6. STRIPE_* settings for billing (if applicable)

SECURITY CONFIGURATION:
1. Enable Row Level Security (RLS) - Already done in schema
2. Configure IP whitelisting for admin access
3. Set up Web Application Firewall (WAF)
4. Enable audit logging (already configured)
5. Configure GDPR compliance features
6. Set up vulnerability scanning

DATABASE SECURITY:
1. Create read-only database users for reporting
2. Set up database connection pooling
3. Enable query logging for security events
4. Configure automated backups with encryption
5. Test disaster recovery procedures

APPLICATION SECURITY:
1. Set proper CORS headers
2. Enable rate limiting on all APIs
3. Configure session timeout appropriately
4. Set up content security policy headers
5. Enable HTTPS everywhere

COMPLIANCE:
1. Review data retention policies
2. Configure privacy settings
3. Set up compliance reporting
4. Document security procedures
5. Perform security audit
*/

-- =====================================================
-- END OF SEED DATA
-- =====================================================
