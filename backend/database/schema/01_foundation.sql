-- =====================================================
-- NeoDesk Enterprise Platform - Foundation Schema
-- File: backend/database/schema/01_foundation.sql
-- Purpose: Core multi-tenancy foundation with organizations and basic setup
-- Dependencies: None (Foundation level)
-- =====================================================

-- Enable required PostgreSQL extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "ltree";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- For better text search

-- =====================================================
-- MULTI-TENANT FOUNDATION
-- =====================================================

-- Organizations (Tenants) - Central multi-tenancy registry
CREATE TABLE organizations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Basic Organization Information
    name VARCHAR(255) NOT NULL,
    display_name VARCHAR(255) NOT NULL,
    subdomain VARCHAR(100) UNIQUE NOT NULL, -- mohsin.neodesk.com
    slug VARCHAR(100) UNIQUE NOT NULL,
    
    -- Contact Information
    email VARCHAR(255),
    phone VARCHAR(20),
    website VARCHAR(255),
    
    -- Address Information
    address_line1 VARCHAR(255),
    address_line2 VARCHAR(255),
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) DEFAULT 'United States',
    postal_code VARCHAR(20),
    
    -- Business Information
    business_type VARCHAR(50) DEFAULT 'company', -- 'company', 'agency', 'startup', 'enterprise', 'nonprofit'
    industry VARCHAR(100),
    company_size VARCHAR(50), -- 'startup', 'small', 'medium', 'large', 'enterprise'
    registration_number VARCHAR(100), -- Business registration
    tax_number VARCHAR(100), -- Tax ID
    
    -- Platform Configuration
    plan_type VARCHAR(50) NOT NULL DEFAULT 'starter', -- 'trial', 'starter', 'professional', 'enterprise', 'custom'
    status VARCHAR(20) NOT NULL DEFAULT 'active', -- 'active', 'suspended', 'inactive', 'trial_expired'
    
    -- Feature Flags & Limits
    max_users INTEGER DEFAULT 25,
    max_projects INTEGER DEFAULT 10,
    max_storage_gb INTEGER DEFAULT 10,
    features_enabled JSONB DEFAULT '{}', -- Feature flags per organization
    api_rate_limit INTEGER DEFAULT 1000, -- Requests per hour
    
    -- Branding & Customization
    logo_url VARCHAR(500),
    favicon_url VARCHAR(500),
    primary_color VARCHAR(7) DEFAULT '#3B82F6',
    secondary_color VARCHAR(7) DEFAULT '#6B7280',
    accent_color VARCHAR(7) DEFAULT '#10B981',
    
    -- Security Settings
    enforce_mfa BOOLEAN DEFAULT FALSE,
    allowed_domains TEXT[], -- Email domains allowed for signup
    ip_whitelist INET[], -- IP addresses allowed
    session_timeout_hours INTEGER DEFAULT 24,
    password_policy JSONB DEFAULT '{"min_length": 8, "require_uppercase": true, "require_lowercase": true, "require_numbers": true, "require_symbols": false}',
    
    -- Integration Settings
    sso_enabled BOOLEAN DEFAULT FALSE,
    sso_configuration JSONB DEFAULT '{}',
    webhook_endpoints JSONB DEFAULT '[]',
    
    -- Billing & Subscription
    stripe_customer_id VARCHAR(255),
    subscription_id VARCHAR(255),
    billing_email VARCHAR(255),
    current_period_start TIMESTAMP WITH TIME ZONE,
    current_period_end TIMESTAMP WITH TIME ZONE,
    trial_ends_at TIMESTAMP WITH TIME ZONE,
    
    -- Settings & Configuration
    settings JSONB DEFAULT '{}', -- Organization-specific settings
    metadata JSONB DEFAULT '{}', -- Additional metadata
    
    -- Compliance & Regional
    timezone VARCHAR(50) DEFAULT 'America/New_York',
    locale VARCHAR(10) DEFAULT 'en_US',
    currency VARCHAR(3) DEFAULT 'USD',
    date_format VARCHAR(20) DEFAULT 'MM/DD/YYYY',
    
    -- Data Retention & Compliance
    data_retention_days INTEGER DEFAULT 2555, -- 7 years default
    gdpr_compliant BOOLEAN DEFAULT TRUE,
    data_processing_agreement_accepted BOOLEAN DEFAULT FALSE,
    data_processing_agreement_date TIMESTAMP WITH TIME ZONE,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE NULL, -- Soft delete
    created_by_user_id UUID, -- Will be added after users table creation
    
    -- Constraints
    CONSTRAINT check_subdomain_format CHECK (subdomain ~ '^[a-z0-9][a-z0-9-]*[a-z0-9]$'),
    CONSTRAINT check_plan_type CHECK (plan_type IN ('trial', 'starter', 'professional', 'enterprise', 'custom')),
    CONSTRAINT check_status CHECK (status IN ('active', 'suspended', 'inactive', 'trial_expired')),
    CONSTRAINT check_business_type CHECK (business_type IN ('company', 'agency', 'startup', 'enterprise', 'nonprofit')),
    CONSTRAINT check_max_limits_positive CHECK (max_users > 0 AND max_projects > 0 AND max_storage_gb > 0),
    CONSTRAINT check_session_timeout_positive CHECK (session_timeout_hours > 0)
);

-- Indexes for organizations
CREATE INDEX idx_organizations_subdomain ON organizations(subdomain) WHERE deleted_at IS NULL;
CREATE INDEX idx_organizations_status ON organizations(status) WHERE deleted_at IS NULL;
CREATE INDEX idx_organizations_plan_type ON organizations(plan_type) WHERE deleted_at IS NULL;
CREATE INDEX idx_organizations_created_at ON organizations(created_at);
CREATE INDEX idx_organizations_trial_ends ON organizations(trial_ends_at) WHERE trial_ends_at IS NOT NULL;

-- =====================================================
-- SYSTEM SETTINGS
-- =====================================================

-- System Settings - Global and organization-specific configuration
CREATE TABLE system_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id), -- NULL for global settings
    
    -- Setting Identity
    setting_key VARCHAR(200) NOT NULL,
    setting_category VARCHAR(100) NOT NULL DEFAULT 'general',
    
    -- Setting Value
    setting_value JSONB NOT NULL,
    default_value JSONB,
    
    -- Setting Properties
    is_encrypted BOOLEAN DEFAULT FALSE,
    is_public BOOLEAN DEFAULT FALSE, -- Can be accessed by frontend
    requires_restart BOOLEAN DEFAULT FALSE,
    
    -- Validation
    validation_rules JSONB DEFAULT '{}',
    
    -- Metadata
    description TEXT,
    display_name VARCHAR(200),
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID, -- Will be added after users table creation
    
    -- Constraints
    UNIQUE(organization_id, setting_key),
    CONSTRAINT check_setting_key_format CHECK (setting_key ~ '^[a-z0-9._]+$')
);

-- Indexes for system_settings
CREATE INDEX idx_system_settings_org_key ON system_settings(organization_id, setting_key);
CREATE INDEX idx_system_settings_category ON system_settings(setting_category);
CREATE INDEX idx_system_settings_public ON system_settings(is_public) WHERE is_public = TRUE;

-- =====================================================
-- UTILITY FUNCTIONS
-- =====================================================

-- Function to set current organization context
CREATE OR REPLACE FUNCTION set_current_organization(org_uuid UUID)
RETURNS VOID AS $$
BEGIN
    PERFORM set_config('app.current_organization_id', org_uuid::TEXT, true);
END;
$$ LANGUAGE plpgsql;

-- Function to get current organization
CREATE OR REPLACE FUNCTION get_current_organization()
RETURNS UUID AS $$
BEGIN
    RETURN current_setting('app.current_organization_id', true)::UUID;
EXCEPTION
    WHEN OTHERS THEN
        RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- TRIGGERS FOR UPDATED_AT
-- =====================================================

-- Create triggers for updated_at fields
CREATE TRIGGER trigger_organizations_updated_at
    BEFORE UPDATE ON organizations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_system_settings_updated_at
    BEFORE UPDATE ON system_settings
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- INITIAL DATA SETUP
-- =====================================================

-- Insert default system settings
INSERT INTO system_settings (setting_key, setting_category, setting_value, description, is_public) VALUES
('platform.name', 'general', '"NeoDesk"', 'Platform name', true),
('platform.version', 'general', '"1.0.0"', 'Platform version', true),
('platform.maintenance_mode', 'general', 'false', 'Maintenance mode flag', false),
('auth.password_min_length', 'security', '8', 'Minimum password length', false),
('auth.session_timeout_hours', 'security', '24', 'Session timeout in hours', false),
('auth.max_failed_attempts', 'security', '5', 'Maximum failed login attempts', false),
('auth.mfa_required_for_admins', 'security', 'true', 'MFA required for admin users', false),
('file.max_upload_size_mb', 'storage', '100', 'Maximum file upload size in MB', false),
('notification.email_enabled', 'communication', 'true', 'Email notifications enabled', false),
('api.rate_limit_per_hour', 'api', '1000', 'API rate limit per hour', false),
('gdpr.data_retention_days', 'compliance', '2555', 'Data retention period in days (7 years)', false),
('billing.trial_period_days', 'billing', '14', 'Trial period in days', false);

-- =====================================================
-- COMMENTS FOR DOCUMENTATION
-- =====================================================

-- Table comments
COMMENT ON TABLE organizations IS 'Central registry of all organizations (tenants) using the platform with subdomain-based multi-tenancy';
COMMENT ON TABLE system_settings IS 'Global and organization-specific system configuration settings';

-- Key column comments
COMMENT ON COLUMN organizations.subdomain IS 'Unique subdomain for organization access (e.g., mohsin.neodesk.com)';
COMMENT ON COLUMN organizations.features_enabled IS 'JSON object containing feature flags and limits for this organization';
COMMENT ON COLUMN organizations.data_retention_days IS 'Number of days to retain data for compliance (default 7 years)';
COMMENT ON COLUMN system_settings.is_public IS 'Whether this setting can be accessed by frontend applications';

-- =====================================================
-- END OF FOUNDATION SCHEMA
-- =====================================================