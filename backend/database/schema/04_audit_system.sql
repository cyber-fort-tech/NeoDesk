-- =====================================================
-- NeoDesk Enterprise Platform - Audit System Schema
-- File: backend/database/schema/04_audit_system.sql
-- Purpose: Comprehensive audit logging and compliance system for enterprise security
-- Dependencies: 01_foundation.sql, 02_user_management.sql, 03_rbac.sql
-- =====================================================

-- =====================================================
-- COMPREHENSIVE AUDIT LOGGING
-- =====================================================

-- Audit Logs - Enterprise-grade audit trail system
CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id), -- NULL for system-level events

    -- Event Identity & Classification
    event_type VARCHAR(100) NOT NULL, -- 'CREATE', 'UPDATE', 'DELETE', 'LOGIN', 'PERMISSION_GRANT', 'DATA_EXPORT'
    event_category VARCHAR(100) NOT NULL, -- 'authentication', 'authorization', 'data_management', 'system_admin', 'user_management'
    event_subcategory VARCHAR(100), -- 'password_change', 'role_assignment', 'project_creation', 'data_download'
    entity_type VARCHAR(100) NOT NULL, -- 'user', 'project', 'task', 'role', 'permission', 'organization'
    entity_id UUID, -- ID of the affected entity
    entity_name VARCHAR(255), -- Name/title of the affected entity for quick reference

    -- Actor Information (Who performed the action)
    actor_user_id UUID REFERENCES users(id),
    actor_email VARCHAR(255), -- Cached for performance and deleted user scenarios
    actor_name VARCHAR(255), -- Cached for performance
    actor_type VARCHAR(50) DEFAULT 'user', -- 'user', 'system', 'api', 'scheduled_job', 'webhook'
    actor_ip_address INET,

    -- Target Information (Who/what was affected)
    target_user_id UUID REFERENCES users(id), -- If action affects another user
    target_email VARCHAR(255),
    target_name VARCHAR(255),

    -- Request & Session Context
    session_id UUID REFERENCES user_sessions(id),
    request_id VARCHAR(255), -- Correlation ID for distributed tracing
    api_endpoint VARCHAR(500), -- API endpoint accessed
    http_method VARCHAR(10), -- GET, POST, PUT, DELETE
    user_agent TEXT,

    -- Event Details & Data Changes
    action_description TEXT NOT NULL, -- Human-readable description
    old_values JSONB, -- Previous state of the entity
    new_values JSONB, -- New state of the entity
    changes JSONB, -- Specific fields that changed
    additional_data JSONB DEFAULT '{}', -- Extra context data

    -- Security & Risk Assessment
    risk_score DECIMAL(3,2) DEFAULT 0.0, -- 0.0 (safe) to 1.0 (high risk)
    sensitivity_level VARCHAR(20) DEFAULT 'standard', -- 'public', 'internal', 'confidential', 'restricted'
    compliance_tags TEXT[], -- Array of compliance frameworks this relates to

    -- Event Metadata
    event_timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    processing_timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    timezone VARCHAR(50),

    -- Result & Impact
    result_status VARCHAR(20) DEFAULT 'success', -- 'success', 'failure', 'partial', 'error'
    error_message TEXT, -- Error details if applicable
    impact_scope VARCHAR(50), -- 'individual', 'team', 'project', 'organization', 'system'
    affected_users_count INTEGER DEFAULT 0,

    -- Data Protection & Privacy
    contains_pii BOOLEAN DEFAULT FALSE, -- Contains personally identifiable information
    data_retention_days INTEGER DEFAULT 2555, -- 7 years default
    anonymization_eligible BOOLEAN DEFAULT TRUE, -- Can be anonymized for compliance

    -- Compliance & Regulatory
    regulatory_event BOOLEAN DEFAULT FALSE, -- Requires regulatory reporting
    compliance_notes TEXT, -- Additional compliance information
    reviewed_by_user_id UUID REFERENCES users(id), -- Compliance officer review
    reviewed_at TIMESTAMP WITH TIME ZONE,

    -- Workflow & Investigation
    investigation_status VARCHAR(20) DEFAULT 'none', -- 'none', 'pending', 'in_progress', 'completed', 'closed'
    investigation_assigned_to UUID REFERENCES users(id),
    investigation_notes TEXT,
    investigation_priority VARCHAR(10) DEFAULT 'low', -- 'low', 'medium', 'high', 'critical'

    -- Alerting & Monitoring
    alert_triggered BOOLEAN DEFAULT FALSE,
    alert_level VARCHAR(20), -- 'info', 'warning', 'error', 'critical'
    notification_sent BOOLEAN DEFAULT FALSE,
    escalation_level INTEGER DEFAULT 0,

    -- Metadata & Tags
    metadata JSONB DEFAULT '{}',
    tags TEXT[], -- For categorization and filtering

    -- Constraints
    CONSTRAINT check_event_category CHECK (event_category IN (
        'authentication', 'authorization', 'data_management', 'system_admin',
        'user_management', 'project_management', 'billing', 'integration', 'security'
    )),
    CONSTRAINT check_actor_type CHECK (actor_type IN ('user', 'system', 'api', 'scheduled_job', 'webhook')),
    CONSTRAINT check_result_status CHECK (result_status IN ('success', 'failure', 'partial', 'error')),
    CONSTRAINT check_risk_score_range CHECK (risk_score >= 0.0 AND risk_score <= 1.0),
    CONSTRAINT check_sensitivity_level CHECK (sensitivity_level IN ('public', 'internal', 'confidential', 'restricted')),
    CONSTRAINT check_impact_scope CHECK (impact_scope IN ('individual', 'team', 'project', 'organization', 'system')),
    CONSTRAINT check_investigation_status CHECK (investigation_status IN ('none', 'pending', 'in_progress', 'completed', 'closed')),
    CONSTRAINT check_investigation_priority CHECK (investigation_priority IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT check_alert_level CHECK (alert_level IN ('info', 'warning', 'error', 'critical')),
    CONSTRAINT check_affected_users_positive CHECK (affected_users_count >= 0),
    CONSTRAINT check_escalation_level_positive CHECK (escalation_level >= 0)
);

-- Indexes for audit_logs (optimized for compliance queries)
CREATE INDEX IF NOT EXISTS idx_audit_logs_organization ON audit_logs(organization_id);
CREATE INDEX IF NOT EXISTS idx_audit_logs_timestamp ON audit_logs(event_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_entity ON audit_logs(entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_audit_logs_actor ON audit_logs(actor_user_id) WHERE actor_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_audit_logs_target ON audit_logs(target_user_id) WHERE target_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_audit_logs_event_type ON audit_logs(event_type, event_category);
CREATE INDEX IF NOT EXISTS idx_audit_logs_session ON audit_logs(session_id) WHERE session_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_audit_logs_risk_score ON audit_logs(risk_score) WHERE risk_score > 0.5;
CREATE INDEX IF NOT EXISTS idx_audit_logs_compliance ON audit_logs USING GIN(compliance_tags);
CREATE INDEX IF NOT EXISTS idx_audit_logs_investigation ON audit_logs(investigation_status) WHERE investigation_status != 'none';
CREATE INDEX IF NOT EXISTS idx_audit_logs_pii ON audit_logs(contains_pii) WHERE contains_pii = TRUE;
CREATE INDEX IF NOT EXISTS idx_audit_logs_regulatory ON audit_logs(regulatory_event) WHERE regulatory_event = TRUE;
CREATE INDEX IF NOT EXISTS idx_audit_logs_tags ON audit_logs USING GIN(tags);

-- Partial index for recent high-risk events (performance optimization)
CREATE INDEX IF NOT EXISTS idx_audit_logs_recent_high_risk ON audit_logs(event_timestamp DESC, risk_score)
    WHERE event_timestamp > (CURRENT_TIMESTAMP - INTERVAL '30 days') AND risk_score > 0.7;

-- =====================================================
-- DATA ACCESS TRACKING
-- =====================================================

-- Data Access Logs - Track all data access for compliance
CREATE TABLE IF NOT EXISTS data_access_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Access Event Details
    accessed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    access_type VARCHAR(50) NOT NULL, -- 'read', 'write', 'delete', 'export', 'import', 'bulk_operation'
    access_method VARCHAR(50) NOT NULL, -- 'web_ui', 'api', 'bulk_export', 'report_generation', 'integration'

    -- Actor Information
    user_id UUID REFERENCES users(id),
    user_email VARCHAR(255),
    session_id UUID REFERENCES user_sessions(id),
    ip_address INET,
    user_agent TEXT,

    -- Data Being Accessed
    resource_type VARCHAR(100) NOT NULL, -- 'user_profile', 'project_data', 'financial_data', 'analytics_data'
    resource_id UUID, -- Specific resource ID
    resource_name VARCHAR(255), -- Resource name/title
    table_name VARCHAR(100), -- Database table accessed
    field_names TEXT[], -- Specific fields accessed

    -- Access Context
    permission_used VARCHAR(200), -- Which permission enabled this access
    role_context VARCHAR(100), -- Role used for access
    business_justification TEXT, -- Why was this data accessed

    -- Data Details
    record_count INTEGER DEFAULT 1, -- Number of records accessed
    data_size_bytes BIGINT DEFAULT 0, -- Size of data accessed
    data_classification VARCHAR(20) DEFAULT 'internal', -- 'public', 'internal', 'confidential', 'restricted'
    contains_pii BOOLEAN DEFAULT FALSE,
    contains_financial_data BOOLEAN DEFAULT FALSE,
    contains_health_data BOOLEAN DEFAULT FALSE,

    -- Geographic & Legal Context
    data_residency_region VARCHAR(100), -- Where the data is stored
    legal_basis VARCHAR(100), -- Legal basis for processing (GDPR Article 6)
    consent_obtained BOOLEAN DEFAULT FALSE,

    -- Query & Filter Details
    query_parameters JSONB DEFAULT '{}', -- Search/filter criteria used
    sort_parameters JSONB DEFAULT '{}', -- Sorting applied
    page_info JSONB DEFAULT '{}', -- Pagination details

    -- Access Duration & Performance
    query_duration_ms INTEGER, -- How long the query took
    connection_duration_ms INTEGER, -- How long the connection was held

    -- Security Context
    encryption_used BOOLEAN DEFAULT TRUE,
    vpn_used BOOLEAN DEFAULT FALSE,
    mfa_verified BOOLEAN DEFAULT FALSE,

    -- Export/Download Details
    export_format VARCHAR(50), -- 'csv', 'json', 'pdf', 'excel' (if exported)
    export_filename VARCHAR(500), -- Filename if downloaded
    export_retention_days INTEGER, -- How long export is retained

    -- Compliance & Retention
    purpose_limitation TEXT, -- Purpose for which data was accessed
    retention_period_days INTEGER DEFAULT 90, -- How long to keep this log
    anonymize_after_days INTEGER DEFAULT 365, -- When to anonymize this log

    -- Investigation & Review
    requires_review BOOLEAN DEFAULT FALSE,
    reviewed_by_user_id UUID REFERENCES users(id),
    reviewed_at TIMESTAMP WITH TIME ZONE,
    review_notes TEXT,

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Constraints
    CONSTRAINT check_access_type CHECK (access_type IN ('read', 'write', 'delete', 'export', 'import', 'bulk_operation')),
    CONSTRAINT check_access_method CHECK (access_method IN ('web_ui', 'api', 'bulk_export', 'report_generation', 'integration')),
    CONSTRAINT check_data_classification CHECK (data_classification IN ('public', 'internal', 'confidential', 'restricted')),
    CONSTRAINT check_record_count_positive CHECK (record_count > 0),
    CONSTRAINT check_data_size_positive CHECK (data_size_bytes >= 0),
    CONSTRAINT check_query_duration_positive CHECK (query_duration_ms IS NULL OR query_duration_ms >= 0)
);

-- Indexes for data_access_logs
CREATE INDEX IF NOT EXISTS idx_data_access_logs_org ON data_access_logs(organization_id);
CREATE INDEX IF NOT EXISTS idx_data_access_logs_user ON data_access_logs(user_id);
CREATE INDEX IF NOT EXISTS idx_data_access_logs_accessed_at ON data_access_logs(accessed_at DESC);
CREATE INDEX IF NOT EXISTS idx_data_access_logs_resource ON data_access_logs(resource_type, resource_id);
CREATE INDEX IF NOT EXISTS idx_data_access_logs_pii ON data_access_logs(contains_pii) WHERE contains_pii = TRUE;
CREATE INDEX IF NOT EXISTS idx_data_access_logs_financial ON data_access_logs(contains_financial_data) WHERE contains_financial_data = TRUE;
CREATE INDEX IF NOT EXISTS idx_data_access_logs_export ON data_access_logs(access_type, export_format) WHERE access_type = 'export';
CREATE INDEX IF NOT EXISTS idx_data_access_logs_review ON data_access_logs(requires_review) WHERE requires_review = TRUE;

-- =====================================================
-- COMPLIANCE REPORTING
-- =====================================================

-- Compliance Reports - Pre-configured compliance report templates
CREATE TABLE IF NOT EXISTS compliance_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Report Identity
    report_name VARCHAR(255) NOT NULL,
    report_type VARCHAR(100) NOT NULL, -- 'gdpr_access', 'sox_controls', 'pci_audit', 'hipaa_access', 'custom'
    compliance_framework VARCHAR(100) NOT NULL, -- 'GDPR', 'SOX', 'PCI-DSS', 'HIPAA', 'SOC2', 'ISO27001'

    -- Report Configuration
    report_config JSONB NOT NULL, -- Query configuration and parameters
    schedule VARCHAR(50), -- 'manual', 'daily', 'weekly', 'monthly', 'quarterly', 'annually'
    auto_generate BOOLEAN DEFAULT FALSE,

    -- Data Scope
    date_range_type VARCHAR(50) DEFAULT 'custom', -- 'last_7_days', 'last_30_days', 'last_quarter', 'custom'
    include_deleted_data BOOLEAN DEFAULT FALSE,
    include_anonymous_data BOOLEAN DEFAULT FALSE,

    -- Recipients & Distribution
    recipients JSONB DEFAULT '[]', -- Email addresses for report distribution
    distribution_method VARCHAR(50) DEFAULT 'email', -- 'email', 'secure_download', 'api'

    -- Security & Access
    requires_approval BOOLEAN DEFAULT TRUE,
    approved_by_user_id UUID REFERENCES users(id),
    access_restricted_to UUID[], -- Array of user IDs who can access this report

    -- Generation History
    last_generated_at TIMESTAMP WITH TIME ZONE,
    last_generated_by_user_id UUID REFERENCES users(id),
    next_generation_due TIMESTAMP WITH TIME ZONE,
    generation_count INTEGER DEFAULT 0,

    -- Report Status
    is_active BOOLEAN DEFAULT TRUE,

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_report_type CHECK (report_type IN ('gdpr_access', 'sox_controls', 'pci_audit', 'hipaa_access', 'custom')),
    CONSTRAINT check_compliance_framework CHECK (compliance_framework IN ('GDPR', 'SOX', 'PCI-DSS', 'HIPAA', 'SOC2', 'ISO27001', 'CUSTOM')),
    CONSTRAINT check_schedule CHECK (schedule IN ('manual', 'daily', 'weekly', 'monthly', 'quarterly', 'annually')),
    CONSTRAINT check_date_range_type CHECK (date_range_type IN ('last_7_days', 'last_30_days', 'last_quarter', 'last_year', 'custom')),
    CONSTRAINT check_distribution_method CHECK (distribution_method IN ('email', 'secure_download', 'api')),
    CONSTRAINT check_generation_count_positive CHECK (generation_count >= 0)
);

-- Indexes for compliance_reports
CREATE INDEX IF NOT EXISTS idx_compliance_reports_org ON compliance_reports(organization_id);
CREATE INDEX IF NOT EXISTS idx_compliance_reports_framework ON compliance_reports(compliance_framework);
CREATE INDEX IF NOT EXISTS idx_compliance_reports_schedule ON compliance_reports(schedule, next_generation_due) WHERE auto_generate = TRUE;
CREATE INDEX IF NOT EXISTS idx_compliance_reports_active ON compliance_reports(is_active) WHERE is_active = TRUE;

-- =====================================================
-- DATA RETENTION & PURGING
-- =====================================================

-- Data Retention Policies - Automated data lifecycle management
CREATE TABLE IF NOT EXISTS data_retention_policies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Policy Identity
    policy_name VARCHAR(255) NOT NULL,
    policy_description TEXT,
    policy_type VARCHAR(50) NOT NULL, -- 'audit_logs', 'user_data', 'project_data', 'financial_data', 'system_logs'

    -- Data Scope
    table_name VARCHAR(100), -- Specific table this policy applies to
    data_category VARCHAR(100), -- Category of data
    data_sensitivity VARCHAR(20) DEFAULT 'internal', -- 'public', 'internal', 'confidential', 'restricted'

    -- Retention Rules
    retention_period_days INTEGER NOT NULL, -- How long to keep data
    grace_period_days INTEGER DEFAULT 30, -- Additional time before actual deletion

    -- Lifecycle Stages
    archive_after_days INTEGER, -- Move to archive storage
    anonymize_after_days INTEGER, -- Remove PII but keep aggregate data
    encrypt_after_days INTEGER, -- Additional encryption requirements

    -- Purging Configuration
    purge_method VARCHAR(50) DEFAULT 'soft_delete', -- 'soft_delete', 'hard_delete', 'anonymize', 'archive'
    batch_size INTEGER DEFAULT 1000, -- Records to process in each batch
    execution_schedule VARCHAR(50) DEFAULT 'weekly', -- 'daily', 'weekly', 'monthly'

    -- Conditions & Exceptions
    conditions JSONB DEFAULT '{}', -- Additional conditions for retention
    exceptions JSONB DEFAULT '[]', -- Exceptions to this policy
    legal_hold_exempt BOOLEAN DEFAULT FALSE, -- Can be overridden by legal holds

    -- Compliance Requirements
    regulatory_basis TEXT, -- Legal or regulatory requirement
    compliance_frameworks TEXT[], -- Which frameworks require this retention

    -- Execution Tracking
    last_executed_at TIMESTAMP WITH TIME ZONE,
    next_execution_due TIMESTAMP WITH TIME ZONE,
    total_records_processed INTEGER DEFAULT 0,
    total_records_purged INTEGER DEFAULT 0,

    -- Status & Control
    is_active BOOLEAN DEFAULT TRUE,
    requires_manual_approval BOOLEAN DEFAULT FALSE,

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_policy_type CHECK (policy_type IN ('audit_logs', 'user_data', 'project_data', 'financial_data', 'system_logs')),
    CONSTRAINT check_data_sensitivity CHECK (data_sensitivity IN ('public', 'internal', 'confidential', 'restricted')),
    CONSTRAINT check_purge_method CHECK (purge_method IN ('soft_delete', 'hard_delete', 'anonymize', 'archive')),
    CONSTRAINT check_execution_schedule CHECK (execution_schedule IN ('daily', 'weekly', 'monthly')),
    CONSTRAINT check_retention_period_positive CHECK (retention_period_days > 0),
    CONSTRAINT check_grace_period_positive CHECK (grace_period_days >= 0),
    CONSTRAINT check_batch_size_positive CHECK (batch_size > 0),
    CONSTRAINT check_archive_before_purge CHECK (archive_after_days IS NULL OR archive_after_days < retention_period_days)
);

-- Indexes for data_retention_policies
CREATE INDEX IF NOT EXISTS idx_data_retention_policies_org ON data_retention_policies(organization_id);
CREATE INDEX IF NOT EXISTS idx_data_retention_policies_table ON data_retention_policies(table_name);
CREATE INDEX IF NOT EXISTS idx_data_retention_policies_execution ON data_retention_policies(next_execution_due) WHERE is_active = TRUE;

-- =====================================================
-- LEGAL HOLDS & PRESERVATION
-- =====================================================

-- Legal Holds - Preserve data for legal/compliance reasons
CREATE TABLE IF NOT EXISTS legal_holds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Hold Identity
    hold_name VARCHAR(255) NOT NULL,
    case_number VARCHAR(100), -- Legal case or investigation number
    hold_description TEXT NOT NULL,
    hold_reason VARCHAR(100) NOT NULL, -- 'litigation', 'investigation', 'audit', 'regulatory_request'

    -- Legal Context
    requesting_authority VARCHAR(255), -- Court, regulator, internal legal
    legal_counsel_contact VARCHAR(255),
    external_counsel VARCHAR(255),
    case_jurisdiction VARCHAR(100),

    -- Hold Scope
    data_scope JSONB NOT NULL, -- What data is covered by this hold
    user_scope UUID[], -- Specific users whose data is on hold
    date_range_start DATE, -- Start of relevant time period
    date_range_end DATE, -- End of relevant time period

    -- Hold Status & Lifecycle
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'released', 'expired', 'partially_released'
    hold_effective_date DATE NOT NULL,
    hold_release_date DATE,
    automatic_release BOOLEAN DEFAULT FALSE,

    -- Notifications & Communications
    custodian_notifications_sent BOOLEAN DEFAULT FALSE,
    it_department_notified BOOLEAN DEFAULT FALSE,
    external_notifications JSONB DEFAULT '[]',

    -- Preservation Actions
    preservation_actions JSONB DEFAULT '[]', -- Actions taken to preserve data
    systems_affected TEXT[], -- Systems where data is preserved
    preservation_cost DECIMAL(12,2) DEFAULT 0.00,

    -- Review & Monitoring
    review_frequency VARCHAR(20) DEFAULT 'quarterly', -- 'monthly', 'quarterly', 'biannually'
    last_reviewed_at TIMESTAMP WITH TIME ZONE,
    next_review_due TIMESTAMP WITH TIME ZONE,
    review_notes TEXT,

    -- Release Documentation
    release_authorization_by_user_id UUID REFERENCES users(id),
    release_reason TEXT,
    release_documentation_url VARCHAR(500),

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_hold_reason CHECK (hold_reason IN ('litigation', 'investigation', 'audit', 'regulatory_request')),
    CONSTRAINT check_status CHECK (status IN ('active', 'released', 'expired', 'partially_released')),
    CONSTRAINT check_review_frequency CHECK (review_frequency IN ('monthly', 'quarterly', 'biannually', 'annually')),
    CONSTRAINT check_date_range CHECK (date_range_end IS NULL OR date_range_end >= date_range_start),
    CONSTRAINT check_preservation_cost_positive CHECK (preservation_cost >= 0)
);

-- Indexes for legal_holds
CREATE INDEX IF NOT EXISTS idx_legal_holds_org ON legal_holds(organization_id);
CREATE INDEX IF NOT EXISTS idx_legal_holds_status ON legal_holds(status);
CREATE INDEX IF NOT EXISTS idx_legal_holds_review ON legal_holds(next_review_due) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_legal_holds_effective_date ON legal_holds(hold_effective_date);

-- =====================================================
-- AUDIT CONFIGURATION & SETTINGS
-- =====================================================

-- Audit Configuration - Organization-specific audit settings
CREATE TABLE IF NOT EXISTS audit_configuration (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID UNIQUE NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- General Audit Settings
    audit_enabled BOOLEAN DEFAULT TRUE,
    audit_level VARCHAR(20) DEFAULT 'standard', -- 'minimal', 'standard', 'comprehensive', 'maximum'

    -- Event Filtering
    events_to_audit JSONB DEFAULT '[]', -- Specific event types to audit
    events_to_exclude JSONB DEFAULT '[]', -- Event types to exclude
    audit_failed_actions BOOLEAN DEFAULT TRUE,
    audit_read_operations BOOLEAN DEFAULT FALSE, -- Can be expensive
    audit_system_actions BOOLEAN DEFAULT TRUE,

    -- Data Sensitivity Configuration
    always_audit_pii_access BOOLEAN DEFAULT TRUE,
    always_audit_financial_data BOOLEAN DEFAULT TRUE,
    always_audit_admin_actions BOOLEAN DEFAULT TRUE,
    audit_threshold_risk_score DECIMAL(3,2) DEFAULT 0.3, -- Auto-audit above this risk score

    -- Retention Configuration
    default_retention_days INTEGER DEFAULT 2555, -- 7 years
    high_risk_retention_days INTEGER DEFAULT 3650, -- 10 years for high-risk events
    regulatory_retention_days INTEGER DEFAULT 2555, -- Regulatory events

    -- Real-time Monitoring
    real_time_monitoring_enabled BOOLEAN DEFAULT TRUE,
    alert_on_high_risk_events BOOLEAN DEFAULT TRUE,
    alert_threshold_risk_score DECIMAL(3,2) DEFAULT 0.8,

    -- Integration Settings
    siem_integration_enabled BOOLEAN DEFAULT FALSE,
    siem_endpoint VARCHAR(500),
    external_log_forwarding BOOLEAN DEFAULT FALSE,
    log_forwarding_endpoints JSONB DEFAULT '[]',

    -- Compliance Requirements
    gdpr_enhanced_logging BOOLEAN DEFAULT FALSE,
    sox_compliance_mode BOOLEAN DEFAULT FALSE,
    pci_compliance_mode BOOLEAN DEFAULT FALSE,
    hipaa_compliance_mode BOOLEAN DEFAULT FALSE,

    -- Performance Settings
    async_logging BOOLEAN DEFAULT TRUE,
    batch_size INTEGER DEFAULT 100,
    max_queue_size INTEGER DEFAULT 10000,

    -- Storage Configuration
    compress_old_logs BOOLEAN DEFAULT TRUE,
    archive_after_days INTEGER DEFAULT 365,
    purge_after_days INTEGER DEFAULT 2555,

    -- Notification Settings
    notification_recipients JSONB DEFAULT '[]',
    daily_summary_enabled BOOLEAN DEFAULT FALSE,
    weekly_report_enabled BOOLEAN DEFAULT TRUE,

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_audit_level CHECK (audit_level IN ('minimal', 'standard', 'comprehensive', 'maximum')),
    CONSTRAINT check_risk_score_range CHECK (
        audit_threshold_risk_score >= 0.0 AND audit_threshold_risk_score <= 1.0 AND
        alert_threshold_risk_score >= 0.0 AND alert_threshold_risk_score <= 1.0
    ),
    CONSTRAINT check_retention_days_positive CHECK (
        default_retention_days > 0 AND high_risk_retention_days > 0 AND regulatory_retention_days > 0
    ),
    CONSTRAINT check_batch_settings_positive CHECK (batch_size > 0 AND max_queue_size > 0)
);

-- =====================================================
-- ROW LEVEL SECURITY FOR AUDIT TABLES
-- =====================================================

-- Enable RLS on all audit tables
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE data_access_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE compliance_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE data_retention_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE legal_holds ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_configuration ENABLE ROW LEVEL SECURITY;

-- Create organization isolation policies
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'audit_logs' AND policyname = 'org_isolation_audit_logs') THEN
        CREATE POLICY org_isolation_audit_logs ON audit_logs
        FOR ALL USING (
            organization_id IS NULL OR
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'data_access_logs' AND policyname = 'org_isolation_data_access_logs') THEN
        CREATE POLICY org_isolation_data_access_logs ON data_access_logs
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'compliance_reports' AND policyname = 'org_isolation_compliance_reports') THEN
        CREATE POLICY org_isolation_compliance_reports ON compliance_reports
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'data_retention_policies' AND policyname = 'org_isolation_data_retention_policies') THEN
        CREATE POLICY org_isolation_data_retention_policies ON data_retention_policies
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'legal_holds' AND policyname = 'org_isolation_legal_holds') THEN
        CREATE POLICY org_isolation_legal_holds ON legal_holds
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'audit_configuration' AND policyname = 'org_isolation_audit_configuration') THEN
        CREATE POLICY org_isolation_audit_configuration ON audit_configuration
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

-- =====================================================
-- AUDIT UTILITY FUNCTIONS
-- =====================================================

-- Function to log audit events
CREATE OR REPLACE FUNCTION log_audit_event(
    p_organization_id UUID,
    p_event_type VARCHAR,
    p_event_category VARCHAR,
    p_entity_type VARCHAR,
    p_entity_id UUID,
    p_actor_user_id UUID,
    p_action_description TEXT,
    p_old_values JSONB DEFAULT NULL,
    p_new_values JSONB DEFAULT NULL,
    p_additional_data JSONB DEFAULT '{}',
    p_risk_score DECIMAL DEFAULT 0.0,
    p_sensitivity_level VARCHAR DEFAULT 'standard'
)
RETURNS UUID 
LANGUAGE plpgsql 
SECURITY DEFINER
AS $$
DECLARE
    v_audit_id UUID;
    v_actor_email VARCHAR;
    v_actor_name VARCHAR;
    v_entity_name VARCHAR;
    v_changes JSONB;
    key TEXT;
BEGIN
    -- Get actor information
    SELECT email, first_name || ' ' || last_name
    INTO v_actor_email, v_actor_name
    FROM users
    WHERE id = p_actor_user_id;

    -- Calculate changes if both old and new values provided
    IF p_old_values IS NOT NULL AND p_new_values IS NOT NULL THEN
        v_changes := jsonb_build_object();
        
        -- Simple change detection (can be enhanced for complex objects)
        FOR key IN SELECT jsonb_object_keys(p_new_values)
        LOOP
            IF (p_old_values ->> key) IS DISTINCT FROM (p_new_values ->> key) THEN
                v_changes := v_changes || jsonb_build_object(
                    key, jsonb_build_object(
                        'old', p_old_values -> key,
                        'new', p_new_values -> key
                    )
                );
            END IF;
        END LOOP;
    END IF;

    -- Insert audit log
    INSERT INTO audit_logs (
        organization_id, event_type, event_category, entity_type, entity_id,
        actor_user_id, actor_email, actor_name, action_description,
        old_values, new_values, changes, additional_data,
        risk_score, sensitivity_level
    ) VALUES (
        p_organization_id, p_event_type, p_event_category, p_entity_type, p_entity_id,
        p_actor_user_id, v_actor_email, v_actor_name, p_action_description,
        p_old_values, p_new_values, v_changes, p_additional_data,
        p_risk_score, p_sensitivity_level
    ) RETURNING id INTO v_audit_id;

    RETURN v_audit_id;
END;
$$;

-- Function to log data access
CREATE OR REPLACE FUNCTION log_data_access(
    p_organization_id UUID,
    p_user_id UUID,
    p_access_type VARCHAR,
    p_resource_type VARCHAR,
    p_resource_id UUID DEFAULT NULL,
    p_record_count INTEGER DEFAULT 1,
    p_permission_used VARCHAR DEFAULT NULL,
    p_contains_pii BOOLEAN DEFAULT FALSE
)
RETURNS UUID 
LANGUAGE plpgsql 
SECURITY DEFINER
AS $$
DECLARE
    v_access_log_id UUID;
    v_user_email VARCHAR;
BEGIN
    -- Get user email
    SELECT email INTO v_user_email FROM users WHERE id = p_user_id;

    -- Insert data access log
    INSERT INTO data_access_logs (
        organization_id, user_id, user_email, access_type, access_method,
        resource_type, resource_id, record_count, permission_used, contains_pii
    ) VALUES (
        p_organization_id, p_user_id, v_user_email, p_access_type, 'api',
        p_resource_type, p_resource_id, p_record_count, p_permission_used, p_contains_pii
    ) RETURNING id INTO v_access_log_id;

    RETURN v_access_log_id;
END;
$$;

-- Function to clean up old audit logs based on retention policies
CREATE OR REPLACE FUNCTION cleanup_audit_logs()
RETURNS INTEGER 
LANGUAGE plpgsql
AS $$
DECLARE
    v_deleted_count INTEGER := 0;
    v_org_record RECORD;
    v_retention_days INTEGER;
BEGIN
    -- Process each organization's retention settings
    FOR v_org_record IN
        SELECT DISTINCT organization_id FROM audit_logs WHERE organization_id IS NOT NULL
    LOOP
        -- Get retention setting for this organization
        SELECT default_retention_days INTO v_retention_days
        FROM audit_configuration
        WHERE organization_id = v_org_record.organization_id;

        -- Use default if no specific setting
        v_retention_days := COALESCE(v_retention_days, 2555);

        -- Delete old audit logs
        DELETE FROM audit_logs
        WHERE organization_id = v_org_record.organization_id
          AND event_timestamp < (CURRENT_TIMESTAMP - (v_retention_days || ' days')::INTERVAL)
          AND regulatory_event = FALSE; -- Never auto-delete regulatory events

        GET DIAGNOSTICS v_deleted_count = v_deleted_count + ROW_COUNT;
    END LOOP;

    RETURN v_deleted_count;
END;
$$;

-- Function to generate compliance report
CREATE OR REPLACE FUNCTION generate_compliance_report(
    p_report_id UUID,
    p_start_date TIMESTAMP DEFAULT NULL,
    p_end_date TIMESTAMP DEFAULT NULL
)
RETURNS JSONB 
LANGUAGE plpgsql 
SECURITY DEFINER
AS $$
DECLARE
    v_report RECORD;
    v_result JSONB;
    v_start_date TIMESTAMP;
    v_end_date TIMESTAMP;
BEGIN
    -- Get report configuration
    SELECT * INTO v_report FROM compliance_reports WHERE id = p_report_id;
    
    IF v_report.id IS NULL THEN
        RAISE EXCEPTION 'Report not found';
    END IF;

    -- Determine date range
    v_start_date := COALESCE(p_start_date, CURRENT_TIMESTAMP - INTERVAL '30 days');
    v_end_date := COALESCE(p_end_date, CURRENT_TIMESTAMP);

    -- Generate report based on type
    CASE v_report.report_type
        WHEN 'gdpr_access' THEN
            v_result := jsonb_build_object(
                'report_type', 'GDPR Data Access Report',
                'period', jsonb_build_object('start', v_start_date, 'end', v_end_date),
                'data_access_count', (
                    SELECT COUNT(*) FROM data_access_logs
                    WHERE organization_id = v_report.organization_id
                      AND accessed_at BETWEEN v_start_date AND v_end_date
                      AND contains_pii = TRUE
                ),
                'unique_users', (
                    SELECT COUNT(DISTINCT user_id) FROM data_access_logs
                    WHERE organization_id = v_report.organization_id
                      AND accessed_at BETWEEN v_start_date AND v_end_date
                      AND contains_pii = TRUE
                )
            );
        ELSE
            v_result := jsonb_build_object('error', 'Unsupported report type');
    END CASE;

    -- Update generation tracking
    UPDATE compliance_reports
    SET
        last_generated_at = CURRENT_TIMESTAMP,
        generation_count = generation_count + 1
    WHERE id = p_report_id;

    RETURN v_result;
END;
$$;

-- =====================================================
-- TRIGGERS FOR UPDATED_AT FIELDS
-- =====================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_compliance_reports_updated_at' 
                   AND event_object_table = 'compliance_reports') THEN
        CREATE TRIGGER trigger_compliance_reports_updated_at
            BEFORE UPDATE ON compliance_reports
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_data_retention_policies_updated_at' 
                   AND event_object_table = 'data_retention_policies') THEN
        CREATE TRIGGER trigger_data_retention_policies_updated_at
            BEFORE UPDATE ON data_retention_policies
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_legal_holds_updated_at' 
                   AND event_object_table = 'legal_holds') THEN
        CREATE TRIGGER trigger_legal_holds_updated_at
            BEFORE UPDATE ON legal_holds
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers 
                   WHERE trigger_name = 'trigger_audit_configuration_updated_at' 
                   AND event_object_table = 'audit_configuration') THEN
        CREATE TRIGGER trigger_audit_configuration_updated_at
            BEFORE UPDATE ON audit_configuration
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

-- =====================================================
-- INITIAL AUDIT CONFIGURATION
-- =====================================================

-- Function to create default audit configuration for new organizations
CREATE OR REPLACE FUNCTION create_default_audit_config(p_organization_id UUID)
RETURNS VOID 
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO audit_configuration (
        organization_id,
        audit_enabled,
        audit_level,
        events_to_audit,
        default_retention_days,
        always_audit_pii_access,
        always_audit_financial_data,
        always_audit_admin_actions
    ) VALUES (
        p_organization_id,
        TRUE,
        'standard',
        '["CREATE", "UPDATE", "DELETE", "LOGIN", "PERMISSION_GRANT", "ROLE_ASSIGNMENT"]'::JSONB,
        2555, -- 7 years
        TRUE,
        TRUE,
        TRUE
    ) ON CONFLICT (organization_id) DO NOTHING;
END;
$$;

-- =====================================================
-- COMMENTS FOR DOCUMENTATION
-- =====================================================

-- Table comments
COMMENT ON TABLE audit_logs IS 'Comprehensive audit trail system for enterprise compliance and security monitoring';
COMMENT ON TABLE data_access_logs IS 'Detailed tracking of all data access for privacy compliance (GDPR, CCPA, etc.)';
COMMENT ON TABLE compliance_reports IS 'Pre-configured compliance report templates for automated regulatory reporting';
COMMENT ON TABLE data_retention_policies IS 'Automated data lifecycle management for compliance and storage optimization';
COMMENT ON TABLE legal_holds IS 'Legal preservation notices to prevent data deletion during litigation or investigations';
COMMENT ON TABLE audit_configuration IS 'Organization-specific audit settings and compliance requirements';

-- Key column comments
COMMENT ON COLUMN audit_logs.risk_score IS 'Risk assessment score from 0.0 (safe) to 1.0 (high risk) for security monitoring';
COMMENT ON COLUMN audit_logs.compliance_tags IS 'Array of compliance frameworks this event relates to (GDPR, SOX, PCI, etc.)';
COMMENT ON COLUMN data_access_logs.legal_basis IS 'Legal basis for data processing under GDPR Article 6';
COMMENT ON COLUMN legal_holds.preservation_actions IS 'Documented actions taken to preserve data for legal proceedings';

-- =====================================================
-- END OF AUDIT SYSTEM SCHEMA
-- =====================================================
