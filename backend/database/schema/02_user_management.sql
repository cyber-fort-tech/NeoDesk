-- =====================================================
-- NeoDesk Enterprise Platform - User Management Schema
-- File: backend/database/schema/02_user_management.sql
-- Purpose: Advanced user management with enhanced security features
-- Dependencies: 01_foundation.sql
-- =====================================================

-- =====================================================
-- ADVANCED USER MANAGEMENT
-- =====================================================

-- Users - Universal user table with enterprise-grade security
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Authentication
    email VARCHAR(255) NOT NULL,
    email_verified BOOLEAN DEFAULT FALSE,
    email_verification_token VARCHAR(255),
    email_verification_expires TIMESTAMP WITH TIME ZONE,
    phone VARCHAR(20),
    phone_verified BOOLEAN DEFAULT FALSE,
    phone_verification_code VARCHAR(10),
    phone_verification_expires TIMESTAMP WITH TIME ZONE,

    -- Password & Security
    password_hash VARCHAR(255), -- NULL for SSO-only users
    password_salt VARCHAR(255),
    password_reset_token VARCHAR(255),
    password_reset_expires TIMESTAMP WITH TIME ZONE,
    password_changed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    password_history JSONB DEFAULT '[]', -- Store last 5 password hashes

    -- Multi-Factor Authentication
    mfa_enabled BOOLEAN DEFAULT FALSE,
    mfa_secret VARCHAR(255), -- TOTP secret
    mfa_backup_codes TEXT[], -- Recovery codes
    mfa_method VARCHAR(20) DEFAULT 'totp', -- 'totp', 'sms', 'email'
    mfa_enforced BOOLEAN DEFAULT FALSE, -- Org-level MFA enforcement

    -- Profile Information
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    display_name VARCHAR(255),
    title VARCHAR(100), -- Job title
    department VARCHAR(100),
    bio TEXT,

    -- Contact Information
    address_line1 VARCHAR(255),
    address_line2 VARCHAR(255),
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100),
    postal_code VARCHAR(20),

    -- User Status & Properties
    status VARCHAR(20) NOT NULL DEFAULT 'active', -- 'active', 'inactive', 'suspended', 'pending_verification'
    user_type VARCHAR(50) NOT NULL DEFAULT 'user', -- 'super_admin', 'org_admin', 'manager', 'user', 'guest'
    is_organization_owner BOOLEAN DEFAULT FALSE,

    -- Profile & Preferences
    avatar_url VARCHAR(500),
    language VARCHAR(10) DEFAULT 'en',
    timezone VARCHAR(50) DEFAULT 'America/New_York',
    theme VARCHAR(20) DEFAULT 'system', -- 'light', 'dark', 'system'

    -- Security & Login Tracking
    last_login_at TIMESTAMP WITH TIME ZONE,
    last_login_ip INET,
    current_login_ip INET,
    login_count INTEGER DEFAULT 0,
    failed_login_attempts INTEGER DEFAULT 0,
    locked_until TIMESTAMP WITH TIME ZONE,

    -- Session Management
    concurrent_sessions_limit INTEGER DEFAULT 5,
    force_logout BOOLEAN DEFAULT FALSE, -- Force logout on next request

    -- Privacy & Consent
    gdpr_consent_given BOOLEAN DEFAULT FALSE,
    gdpr_consent_date TIMESTAMP WITH TIME ZONE,
    marketing_consent BOOLEAN DEFAULT FALSE,
    analytics_consent BOOLEAN DEFAULT TRUE,

    -- Terms & Compliance
    terms_accepted_version VARCHAR(20),
    terms_accepted_date TIMESTAMP WITH TIME ZONE,
    privacy_policy_accepted_version VARCHAR(20),
    privacy_policy_accepted_date TIMESTAMP WITH TIME ZONE,

    -- Emergency Information
    emergency_contact_name VARCHAR(255),
    emergency_contact_phone VARCHAR(20),
    emergency_contact_relationship VARCHAR(100),

    -- API Access
    api_key VARCHAR(255) UNIQUE, -- Personal API key
    api_key_created_at TIMESTAMP WITH TIME ZONE,
    api_key_last_used TIMESTAMP WITH TIME ZONE,
    api_calls_count INTEGER DEFAULT 0,

    -- Metadata & Settings
    preferences JSONB DEFAULT '{}',
    custom_fields JSONB DEFAULT '{}',
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    created_by_user_id UUID REFERENCES users(id),
    deleted_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT check_user_status CHECK (status IN ('active', 'inactive', 'suspended', 'pending_verification')),
    CONSTRAINT check_user_type CHECK (user_type IN ('super_admin', 'org_admin', 'manager', 'user', 'guest')),
    CONSTRAINT check_failed_attempts_positive CHECK (failed_login_attempts >= 0),
    CONSTRAINT check_login_count_positive CHECK (login_count >= 0),
    CONSTRAINT check_concurrent_sessions_positive CHECK (concurrent_sessions_limit > 0),

    -- Unique constraints
    UNIQUE(organization_id, email)
);

-- Add foreign key reference to organizations table
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints 
                   WHERE constraint_name = 'fk_organizations_created_by' 
                   AND table_name = 'organizations') THEN
        ALTER TABLE organizations ADD CONSTRAINT fk_organizations_created_by
        FOREIGN KEY (created_by_user_id) REFERENCES users(id);
    END IF;
END
$$;

-- Indexes for users
CREATE INDEX IF NOT EXISTS idx_users_organization ON users(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_users_status ON users(status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_users_user_type ON users(user_type) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_users_last_login ON users(last_login_at);
CREATE INDEX IF NOT EXISTS idx_users_created_at ON users(created_at);
CREATE INDEX IF NOT EXISTS idx_users_locked ON users(locked_until) WHERE locked_until IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_users_api_key ON users(api_key) WHERE api_key IS NOT NULL;

-- =====================================================
-- SESSION MANAGEMENT
-- =====================================================

-- User Sessions - Enhanced session tracking with security features
CREATE TABLE IF NOT EXISTS user_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,

    -- Session Identity & Tokens
    session_token TEXT UNIQUE NOT NULL,
    refresh_token TEXT UNIQUE,
    session_type VARCHAR(30) DEFAULT 'web', -- 'web', 'mobile', 'api', 'desktop'

    -- Session Lifecycle
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    last_activity_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    is_active BOOLEAN DEFAULT TRUE,

    -- Login Information
    login_method VARCHAR(30) DEFAULT 'password', -- 'password', 'sso', 'api_key', 'mfa'
    ip_address INET NOT NULL,
    login_location JSONB DEFAULT '{}', -- Geolocation data
    login_success BOOLEAN DEFAULT TRUE,

    -- Device Information
    device_info JSONB DEFAULT '{}',
    user_agent TEXT,
    browser_name VARCHAR(50),
    browser_version VARCHAR(20),
    operating_system VARCHAR(50),
    device_type VARCHAR(20), -- 'desktop', 'mobile', 'tablet', 'unknown'
    is_mobile BOOLEAN DEFAULT FALSE,

    -- Security Information
    authentication_factors INTEGER DEFAULT 1, -- Number of auth factors used
    risk_score DECIMAL(3,2) DEFAULT 0.0, -- 0.0 to 1.0 risk assessment
    is_suspicious BOOLEAN DEFAULT FALSE,
    security_flags JSONB DEFAULT '[]',

    -- Authorization Cache
    active_roles JSONB DEFAULT '[]',
    permissions_cache JSONB DEFAULT '{}',
    impersonated_by_user_id UUID REFERENCES users(id), -- Admin impersonation

    -- Session Features
    remember_me BOOLEAN DEFAULT FALSE,
    auto_extended BOOLEAN DEFAULT FALSE,
    concurrent_session_count INTEGER DEFAULT 1,

    -- Activity Tracking
    pages_visited INTEGER DEFAULT 0,
    actions_performed INTEGER DEFAULT 0,
    last_page_visited VARCHAR(500),
    session_duration_seconds INTEGER GENERATED ALWAYS AS (
        EXTRACT(EPOCH FROM (last_activity_at - created_at))
    ) STORED,

    -- Logout Information
    logout_method VARCHAR(30), -- 'manual', 'timeout', 'forced', 'security'
    logout_reason TEXT,
    logout_at TIMESTAMP WITH TIME ZONE,

    -- API Integration
    api_version VARCHAR(20),
    application_name VARCHAR(100),
    integration_context JSONB DEFAULT '{}',

    -- Custom Fields
    session_settings JSONB DEFAULT '{}',
    metadata JSONB DEFAULT '{}',

    -- Constraints
    CONSTRAINT check_expires_at_future CHECK (expires_at > created_at),
    CONSTRAINT check_last_activity CHECK (last_activity_at >= created_at),
    CONSTRAINT check_risk_score_range CHECK (risk_score >= 0.0 AND risk_score <= 1.0),
    CONSTRAINT check_auth_factors_positive CHECK (authentication_factors > 0)
);

-- Indexes for user_sessions
CREATE INDEX IF NOT EXISTS idx_user_sessions_token ON user_sessions(session_token) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_user_sessions_user_id ON user_sessions(user_id) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_user_sessions_expires ON user_sessions(expires_at);
CREATE INDEX IF NOT EXISTS idx_user_sessions_last_activity ON user_sessions(last_activity_at);
CREATE INDEX IF NOT EXISTS idx_user_sessions_suspicious ON user_sessions(is_suspicious) WHERE is_suspicious = TRUE;
CREATE INDEX IF NOT EXISTS idx_user_sessions_impersonation ON user_sessions(impersonated_by_user_id) WHERE impersonated_by_user_id IS NOT NULL;

-- =====================================================
-- USER INVITATIONS
-- =====================================================

-- User Invitations - Secure invitation system
CREATE TABLE IF NOT EXISTS user_invitations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Invitation Details
    email VARCHAR(255) NOT NULL,
    invitation_token VARCHAR(255) UNIQUE NOT NULL,
    invitation_type VARCHAR(50) DEFAULT 'user', -- 'user', 'admin', 'manager'

    -- Inviter Information
    invited_by_user_id UUID NOT NULL REFERENCES users(id),
    invited_by_name VARCHAR(255),
    invited_by_email VARCHAR(255),

    -- Invitation Configuration
    role_assignments JSONB DEFAULT '[]', -- Roles to assign upon acceptance
    team_assignments JSONB DEFAULT '[]', -- Teams to join
    custom_message TEXT,

    -- Status & Lifecycle
    status VARCHAR(20) DEFAULT 'pending', -- 'pending', 'accepted', 'expired', 'revoked'
    expires_at TIMESTAMP WITH TIME ZONE DEFAULT (CURRENT_TIMESTAMP + INTERVAL '7 days'),

    -- Acceptance Information
    accepted_at TIMESTAMP WITH TIME ZONE,
    accepted_by_user_id UUID REFERENCES users(id),
    accepted_from_ip INET,

    -- Security Features
    max_uses INTEGER DEFAULT 1,
    current_uses INTEGER DEFAULT 0,
    require_email_verification BOOLEAN DEFAULT TRUE,

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    revoked_at TIMESTAMP WITH TIME ZONE,
    revoked_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_invitation_status CHECK (status IN ('pending', 'accepted', 'expired', 'revoked')),
    CONSTRAINT check_max_uses_positive CHECK (max_uses > 0),
    CONSTRAINT check_current_uses_valid CHECK (current_uses >= 0 AND current_uses <= max_uses),

    -- Unique constraints
    UNIQUE(organization_id, email, status) -- Only one pending invitation per email per org
);

-- Indexes for user_invitations
CREATE INDEX IF NOT EXISTS idx_user_invitations_org ON user_invitations(organization_id);
CREATE INDEX IF NOT EXISTS idx_user_invitations_email ON user_invitations(email);
CREATE INDEX IF NOT EXISTS idx_user_invitations_token ON user_invitations(invitation_token);
CREATE INDEX IF NOT EXISTS idx_user_invitations_status ON user_invitations(status);
CREATE INDEX IF NOT EXISTS idx_user_invitations_expires ON user_invitations(expires_at) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_user_invitations_invited_by ON user_invitations(invited_by_user_id);

-- =====================================================
-- PASSWORD HISTORY & SECURITY
-- =====================================================

-- Password History - Track password changes for security
CREATE TABLE IF NOT EXISTS password_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,

    -- Password Information
    password_hash VARCHAR(255) NOT NULL,
    password_salt VARCHAR(255) NOT NULL,

    -- Change Information
    changed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    changed_by_user_id UUID REFERENCES users(id), -- Admin-initiated changes
    change_reason VARCHAR(50), -- 'user_initiated', 'admin_reset', 'security_policy', 'compromise'

    -- Security Context
    ip_address INET,
    user_agent TEXT,
    is_forced_change BOOLEAN DEFAULT FALSE,

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Constraints
    CONSTRAINT check_change_reason CHECK (change_reason IN ('user_initiated', 'admin_reset', 'security_policy', 'compromise'))
);

-- Indexes for password_history
CREATE INDEX IF NOT EXISTS idx_password_history_user ON password_history(user_id);
CREATE INDEX IF NOT EXISTS idx_password_history_changed_at ON password_history(changed_at);

-- =====================================================
-- SECURITY EVENTS
-- =====================================================

-- Security Events - Track security-related events
CREATE TABLE IF NOT EXISTS security_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,

    -- Event Information
    event_type VARCHAR(100) NOT NULL, -- 'login_failed', 'account_locked', 'suspicious_activity', 'mfa_disabled'
    event_category VARCHAR(50) NOT NULL, -- 'authentication', 'authorization', 'account_management', 'data_access'
    severity VARCHAR(20) DEFAULT 'medium', -- 'low', 'medium', 'high', 'critical'

    -- Event Details
    description TEXT NOT NULL,
    details JSONB DEFAULT '{}',

    -- Context Information
    ip_address INET,
    user_agent TEXT,
    location JSONB DEFAULT '{}',
    session_id UUID REFERENCES user_sessions(id),

    -- Detection Information
    detection_method VARCHAR(50), -- 'rule_based', 'ml_model', 'manual_review', 'external_system'
    confidence_score DECIMAL(3,2), -- 0.0 to 1.0

    -- Resolution Information
    status VARCHAR(20) DEFAULT 'open', -- 'open', 'investigating', 'resolved', 'false_positive'
    resolved_at TIMESTAMP WITH TIME ZONE,
    resolved_by_user_id UUID REFERENCES users(id),
    resolution_notes TEXT,

    -- Response Actions
    actions_taken JSONB DEFAULT '[]', -- Array of automated/manual actions
    blocked_until TIMESTAMP WITH TIME ZONE,

    -- Audit Fields
    occurred_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,

    -- Constraints
    CONSTRAINT check_event_category CHECK (event_category IN ('authentication', 'authorization', 'account_management', 'data_access')),
    CONSTRAINT check_severity CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT check_status CHECK (status IN ('open', 'investigating', 'resolved', 'false_positive')),
    CONSTRAINT check_confidence_score CHECK (confidence_score IS NULL OR (confidence_score >= 0.0 AND confidence_score <= 1.0))
);

-- Indexes for security_events
CREATE INDEX IF NOT EXISTS idx_security_events_org ON security_events(organization_id);
CREATE INDEX IF NOT EXISTS idx_security_events_user ON security_events(user_id);
CREATE INDEX IF NOT EXISTS idx_security_events_type ON security_events(event_type);
CREATE INDEX IF NOT EXISTS idx_security_events_severity ON security_events(severity);
CREATE INDEX IF NOT EXISTS idx_security_events_status ON security_events(status);
CREATE INDEX IF NOT EXISTS idx_security_events_occurred_at ON security_events(occurred_at);
CREATE INDEX IF NOT EXISTS idx_security_events_ip ON security_events(ip_address);

-- =====================================================
-- USER PREFERENCES & SETTINGS
-- =====================================================

-- User Preferences - Detailed user preferences and settings
CREATE TABLE IF NOT EXISTS user_preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,

    -- Notification Preferences
    email_notifications BOOLEAN DEFAULT TRUE,
    push_notifications BOOLEAN DEFAULT TRUE,
    sms_notifications BOOLEAN DEFAULT FALSE,

    -- Notification Types
    notification_types JSONB DEFAULT '{
        "task_assigned": true,
        "task_completed": true,
        "project_updates": true,
        "team_mentions": true,
        "deadline_reminders": true,
        "weekly_digest": true
    }',

    -- Communication Preferences
    preferred_communication_method VARCHAR(20) DEFAULT 'email', -- 'email', 'slack', 'teams', 'in_app'
    communication_frequency VARCHAR(20) DEFAULT 'immediate', -- 'immediate', 'hourly', 'daily', 'weekly'
    quiet_hours_start TIME DEFAULT '22:00:00',
    quiet_hours_end TIME DEFAULT '08:00:00',

    -- UI/UX Preferences
    dashboard_layout JSONB DEFAULT '{}',
    sidebar_collapsed BOOLEAN DEFAULT FALSE,
    table_page_size INTEGER DEFAULT 25,
    date_format VARCHAR(20) DEFAULT 'MM/DD/YYYY',
    time_format VARCHAR(10) DEFAULT '12h', -- '12h', '24h'

    -- Privacy Preferences
    profile_visibility VARCHAR(20) DEFAULT 'organization', -- 'public', 'organization', 'team', 'private'
    activity_visibility VARCHAR(20) DEFAULT 'team',
    allow_mentions BOOLEAN DEFAULT TRUE,

    -- Feature Preferences
    keyboard_shortcuts_enabled BOOLEAN DEFAULT TRUE,
    beta_features_enabled BOOLEAN DEFAULT FALSE,
    analytics_tracking BOOLEAN DEFAULT TRUE,

    -- Accessibility
    high_contrast_mode BOOLEAN DEFAULT FALSE,
    font_size VARCHAR(10) DEFAULT 'medium', -- 'small', 'medium', 'large'
    reduce_animations BOOLEAN DEFAULT FALSE,

    -- Integration Preferences
    connected_accounts JSONB DEFAULT '[]',
    auto_sync_calendars BOOLEAN DEFAULT FALSE,

    -- Custom Preferences
    custom_preferences JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,

    -- Constraints
    CONSTRAINT check_table_page_size CHECK (table_page_size > 0 AND table_page_size <= 100),
    CONSTRAINT check_profile_visibility CHECK (profile_visibility IN ('public', 'organization', 'team', 'private')),
    CONSTRAINT check_communication_method CHECK (preferred_communication_method IN ('email', 'slack', 'teams', 'in_app')),
    CONSTRAINT check_communication_frequency CHECK (communication_frequency IN ('immediate', 'hourly', 'daily', 'weekly')),

    -- Unique constraint
    UNIQUE(organization_id, user_id)
);

-- Indexes for user_preferences
CREATE INDEX IF NOT EXISTS idx_user_preferences_user ON user_preferences(user_id);

-- =====================================================
-- ROW LEVEL SECURITY SETUP
-- =====================================================

-- Enable Row Level Security on all user management tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE password_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE security_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_preferences ENABLE ROW LEVEL SECURITY;

-- Create policies for organization isolation
-- Users: Users can only see users from their organization
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'users' AND policyname = 'org_isolation_users') THEN
        CREATE POLICY org_isolation_users ON users
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- User Sessions: Users can only see sessions from their organization
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_sessions' AND policyname = 'org_isolation_user_sessions') THEN
        CREATE POLICY org_isolation_user_sessions ON user_sessions
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- User Invitations: Users can only see invitations from their organization
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_invitations' AND policyname = 'org_isolation_user_invitations') THEN
        CREATE POLICY org_isolation_user_invitations ON user_invitations
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- Password History: Users can only see password history from their organization
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'password_history' AND policyname = 'org_isolation_password_history') THEN
        CREATE POLICY org_isolation_password_history ON password_history
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- Security Events: Users can only see security events from their organization
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'security_events' AND policyname = 'org_isolation_security_events') THEN
        CREATE POLICY org_isolation_security_events ON security_events
        FOR ALL USING (
            organization_id IS NULL OR
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- User Preferences: Users can only see preferences from their organization
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_preferences' AND policyname = 'org_isolation_user_preferences') THEN
        CREATE POLICY org_isolation_user_preferences ON user_preferences
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- =====================================================
-- USER MANAGEMENT FUNCTIONS
-- =====================================================

-- Function to create a new user with proper validation
CREATE OR REPLACE FUNCTION create_user(
    p_organization_id UUID,
    p_email VARCHAR,
    p_first_name VARCHAR,
    p_last_name VARCHAR,
    p_user_type VARCHAR DEFAULT 'user',
    p_invited_by_user_id UUID DEFAULT NULL,
    p_send_invitation BOOLEAN DEFAULT TRUE
)
RETURNS UUID 
LANGUAGE plpgsql 
SECURITY DEFINER
AS $$
DECLARE
    v_user_id UUID;
    v_invitation_token VARCHAR;
BEGIN
    -- Validate organization exists and is active
    IF NOT EXISTS (
        SELECT 1 FROM organizations
        WHERE id = p_organization_id AND status = 'active' AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'Organization not found or inactive';
    END IF;

    -- Check if user already exists
    IF EXISTS (
        SELECT 1 FROM users
        WHERE organization_id = p_organization_id AND email = p_email AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'User already exists in this organization';
    END IF;

    -- Create the user
    INSERT INTO users (
        organization_id, email, first_name, last_name, user_type,
        status, created_by_user_id
    ) VALUES (
        p_organization_id, p_email, p_first_name, p_last_name, p_user_type,
        'pending_verification', p_invited_by_user_id
    ) RETURNING id INTO v_user_id;

    -- Send invitation if requested
    IF p_send_invitation THEN
        v_invitation_token := encode(gen_random_bytes(32), 'hex');
        INSERT INTO user_invitations (
            organization_id, email, invitation_token, invitation_type,
            invited_by_user_id
        ) VALUES (
            p_organization_id, p_email, v_invitation_token, p_user_type,
            p_invited_by_user_id
        );
    END IF;

    RETURN v_user_id;
END;
$$;

-- Function to authenticate user
CREATE OR REPLACE FUNCTION authenticate_user(
    p_email VARCHAR,
    p_password_hash VARCHAR,
    p_ip_address INET,
    p_user_agent TEXT DEFAULT NULL
)
RETURNS TABLE (
    user_id UUID,
    organization_id UUID,
    session_token TEXT,
    requires_mfa BOOLEAN,
    is_locked BOOLEAN
) 
LANGUAGE plpgsql 
SECURITY DEFINER
AS $$
DECLARE
    v_user RECORD;
    v_session_token TEXT;
    v_session_id UUID;
    v_failed_attempts INTEGER;
    v_max_attempts INTEGER;
BEGIN
    -- Get system setting for max failed attempts
    SELECT COALESCE((setting_value #>> '{}')::INTEGER, 5)
    INTO v_max_attempts
    FROM system_settings
    WHERE setting_key = 'auth.max_failed_attempts' AND organization_id IS NULL;

    -- Find user by email (across all organizations for login)
    SELECT u.*, o.enforce_mfa
    INTO v_user
    FROM users u
    JOIN organizations o ON u.organization_id = o.id
    WHERE u.email = p_email 
        AND u.deleted_at IS NULL
        AND o.status = 'active'
    ORDER BY u.last_login_at DESC NULLS LAST
    LIMIT 1;

    -- Check if user exists
    IF v_user.id IS NULL THEN
        -- Log failed login attempt
        INSERT INTO security_events (
            event_type, event_category, severity, description, ip_address, user_agent
        ) VALUES (
            'login_failed', 'authentication', 'medium',
            'Login attempt with non-existent email: ' || p_email,
            p_ip_address, p_user_agent
        );
        RETURN QUERY SELECT NULL::UUID, NULL::UUID, NULL::TEXT, FALSE, FALSE;
        RETURN;
    END IF;

    -- Check if account is locked
    IF v_user.locked_until IS NOT NULL AND v_user.locked_until > CURRENT_TIMESTAMP THEN
        RETURN QUERY SELECT v_user.id, v_user.organization_id, NULL::TEXT, FALSE, TRUE;
        RETURN;
    END IF;

    -- Verify password
    IF v_user.password_hash != p_password_hash THEN
        -- Increment failed attempts
        UPDATE users
        SET
            failed_login_attempts = failed_login_attempts + 1,
            locked_until = CASE
                WHEN failed_login_attempts + 1 >= v_max_attempts
                THEN CURRENT_TIMESTAMP + INTERVAL '30 minutes'
                ELSE NULL
            END
        WHERE id = v_user.id;

        -- Log failed login
        INSERT INTO security_events (
            organization_id, user_id, event_type, event_category, severity,
            description, ip_address, user_agent
        ) VALUES (
            v_user.organization_id, v_user.id, 'login_failed', 'authentication', 'medium',
            'Failed login attempt - incorrect password', p_ip_address, p_user_agent
        );
        RETURN QUERY SELECT v_user.id, v_user.organization_id, NULL::TEXT, FALSE,
            (v_user.failed_login_attempts + 1) >= v_max_attempts;
        RETURN;
    END IF;

    -- Successful authentication - reset failed attempts and update login info
    UPDATE users
    SET
        failed_login_attempts = 0,
        locked_until = NULL,
        last_login_at = CURRENT_TIMESTAMP,
        last_login_ip = current_login_ip,
        current_login_ip = p_ip_address,
        login_count = login_count + 1
    WHERE id = v_user.id;

    -- Check if MFA is required
    IF v_user.mfa_enabled OR v_user.enforce_mfa THEN
        RETURN QUERY SELECT v_user.id, v_user.organization_id, NULL::TEXT, TRUE, FALSE;
        RETURN;
    END IF;

    -- Create session
    v_session_token := encode(gen_random_bytes(64), 'hex');
    INSERT INTO user_sessions (
        organization_id, user_id, session_token, expires_at,
        ip_address, user_agent, login_method
    ) VALUES (
        v_user.organization_id, v_user.id, v_session_token,
        CURRENT_TIMESTAMP + INTERVAL '24 hours',
        p_ip_address, p_user_agent, 'password'
    ) RETURNING id INTO v_session_id;

    -- Log successful login
    INSERT INTO security_events (
        organization_id, user_id, event_type, event_category, severity,
        description, ip_address, user_agent, session_id
    ) VALUES (
        v_user.organization_id, v_user.id, 'login_success', 'authentication', 'low',
        'Successful login', p_ip_address, p_user_agent, v_session_id
    );

    RETURN QUERY SELECT v_user.id, v_user.organization_id, v_session_token, FALSE, FALSE;
END;
$$;

-- Function to clean up expired sessions
CREATE OR REPLACE FUNCTION cleanup_expired_sessions()
RETURNS INTEGER 
LANGUAGE plpgsql
AS $$
DECLARE
    cleaned_count INTEGER;
BEGIN
    -- Mark expired sessions as inactive
    UPDATE user_sessions
    SET
        is_active = FALSE,
        logout_at = CURRENT_TIMESTAMP,
        logout_method = 'timeout',
        logout_reason = 'Session expired'
    WHERE expires_at < CURRENT_TIMESTAMP
        AND is_active = TRUE;

    GET DIAGNOSTICS cleaned_count = ROW_COUNT;

    -- Clean up old inactive sessions (older than 30 days)
    DELETE FROM user_sessions
    WHERE is_active = FALSE
        AND (logout_at < CURRENT_TIMESTAMP - INTERVAL '30 days' 
             OR expires_at < CURRENT_TIMESTAMP - INTERVAL '30 days');

    RETURN cleaned_count;
END;
$$;

-- Function to check and enforce password policy
CREATE OR REPLACE FUNCTION validate_password_policy(
    p_organization_id UUID,
    p_password TEXT,
    p_user_id UUID DEFAULT NULL
)
RETURNS JSONB 
LANGUAGE plpgsql 
SECURITY DEFINER
AS $$
DECLARE
    v_policy JSONB;
    v_result JSONB;
    v_errors TEXT[] := '{}';
    v_password_history JSONB[];
BEGIN
    -- Get organization password policy
    SELECT COALESCE(password_policy, '{"min_length": 8}')
    INTO v_policy
    FROM organizations
    WHERE id = p_organization_id;

    -- Check minimum length
    IF LENGTH(p_password) < COALESCE((v_policy->>'min_length')::INTEGER, 8) THEN
        v_errors := array_append(v_errors, 'Password must be at least ' || (v_policy->>'min_length') || ' characters long');
    END IF;

    -- Check uppercase requirement
    IF COALESCE((v_policy->>'require_uppercase')::BOOLEAN, false) AND p_password !~ '[A-Z]' THEN
        v_errors := array_append(v_errors, 'Password must contain at least one uppercase letter');
    END IF;

    -- Check lowercase requirement
    IF COALESCE((v_policy->>'require_lowercase')::BOOLEAN, false) AND p_password !~ '[a-z]' THEN
        v_errors := array_append(v_errors, 'Password must contain at least one lowercase letter');
    END IF;

    -- Check numbers requirement
    IF COALESCE((v_policy->>'require_numbers')::BOOLEAN, false) AND p_password !~ '[0-9]' THEN
        v_errors := array_append(v_errors, 'Password must contain at least one number');
    END IF;

    -- Check symbols requirement
    IF COALESCE((v_policy->>'require_symbols')::BOOLEAN, false) AND p_password !~ '[^A-Za-z0-9]' THEN
        v_errors := array_append(v_errors, 'Password must contain at least one symbol');
    END IF;

    -- Check password history if user provided
    IF p_user_id IS NOT NULL THEN
        SELECT array_agg(password_hash)
        INTO v_password_history
        FROM password_history
        WHERE user_id = p_user_id
        ORDER BY changed_at DESC
        LIMIT 5;

        -- Check if password was used recently (simplified check)
        -- In production, you'd hash the password and compare properly
        IF array_length(v_password_history, 1) > 0 THEN
            -- This is a simplified check - in reality you'd hash and compare
            -- v_errors := array_append(v_errors, 'Password was recently used');
        END IF;
    END IF;

    -- Build result
    v_result := jsonb_build_object(
        'valid', array_length(v_errors, 1) = 0,
        'errors', v_errors,
        'policy', v_policy
    );

    RETURN v_result;
END;
$$;

-- =====================================================
-- TRIGGERS FOR UPDATED_AT FIELDS
-- =====================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_users_updated_at' 
                   AND event_object_table = 'users') THEN
        CREATE TRIGGER trigger_users_updated_at
            BEFORE UPDATE ON users
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_user_invitations_updated_at' 
                   AND event_object_table = 'user_invitations') THEN
        CREATE TRIGGER trigger_user_invitations_updated_at
            BEFORE UPDATE ON user_invitations
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_security_events_updated_at' 
                   AND event_object_table = 'security_events') THEN
        CREATE TRIGGER trigger_security_events_updated_at
            BEFORE UPDATE ON security_events
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_user_preferences_updated_at' 
                   AND event_object_table = 'user_preferences') THEN
        CREATE TRIGGER trigger_user_preferences_updated_at
            BEFORE UPDATE ON user_preferences
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

-- =====================================================
-- COMMENTS FOR DOCUMENTATION
-- =====================================================

-- Table comments
COMMENT ON TABLE users IS 'Enterprise user management with enhanced security features, MFA, and audit trails';
COMMENT ON TABLE user_sessions IS 'Comprehensive session tracking with device fingerprinting and security monitoring';
COMMENT ON TABLE user_invitations IS 'Secure user invitation system with expiration and usage tracking';
COMMENT ON TABLE password_history IS 'Password change history for security policy enforcement';
COMMENT ON TABLE security_events IS 'Security event tracking for compliance and threat detection';
COMMENT ON TABLE user_preferences IS 'Detailed user preferences and personalization settings';

-- Key column comments
COMMENT ON COLUMN users.user_type IS 'User role type: super_admin, org_admin, manager, user, guest';
COMMENT ON COLUMN users.mfa_enforced IS 'Whether MFA is enforced by organization policy';
COMMENT ON COLUMN user_sessions.risk_score IS 'Security risk score from 0.0 (safe) to 1.0 (high risk)';
COMMENT ON COLUMN security_events.confidence_score IS 'ML confidence score for threat detection (0.0 to 1.0)';

-- =====================================================
-- END OF USER MANAGEMENT SCHEMA
-- =====================================================
