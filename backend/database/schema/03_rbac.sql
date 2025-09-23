-- =====================================================
-- NeoDesk Enterprise Platform - Advanced RBAC Schema
-- File: backend/database/schema/03_rbac.sql
-- Purpose: Enterprise-grade Role-Based Access Control with hierarchical roles and fine-grained permissions
-- Dependencies: 01_foundation.sql, 02_user_management.sql
-- =====================================================

-- =====================================================
-- PERMISSIONS SYSTEM
-- =====================================================

-- Permissions - Fine-grained permission definitions
CREATE TABLE IF NOT EXISTS permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE, -- NULL for system-wide permissions

    -- Permission Identity
    permission_key VARCHAR(200) NOT NULL, -- projects.create, users.manage, analytics.view
    display_name VARCHAR(200) NOT NULL,
    description TEXT,

    -- Permission Categorization
    module VARCHAR(100) NOT NULL, -- projects, users, analytics, billing, system
    category VARCHAR(100) NOT NULL, -- management, collaboration, administration, finance
    subcategory VARCHAR(100), -- project_creation, user_administration, team_management

    -- Resource & Action Definition
    resource_type VARCHAR(100) NOT NULL, -- project, user, team, document, report
    action_type VARCHAR(50) NOT NULL, -- create, read, update, delete, manage, approve

    -- Scope & Context
    scope_level VARCHAR(50) NOT NULL DEFAULT 'organization', -- system, organization, team, project, individual
    context_required BOOLEAN DEFAULT FALSE, -- Does this permission require context (e.g., specific project)

    -- Permission Properties
    is_sensitive BOOLEAN DEFAULT FALSE, -- Requires additional verification/approval
    is_audit_logged BOOLEAN DEFAULT TRUE, -- Should usage be logged
    is_time_restricted BOOLEAN DEFAULT FALSE, -- Can have time-based restrictions

    -- Risk & Security Classification
    risk_level VARCHAR(20) DEFAULT 'low', -- low, medium, high, critical
    requires_mfa BOOLEAN DEFAULT FALSE, -- Requires multi-factor authentication
    requires_approval BOOLEAN DEFAULT FALSE, -- Usage requires approval

    -- Business Impact
    business_impact VARCHAR(20) DEFAULT 'low', -- low, medium, high, critical
    compliance_level VARCHAR(20) DEFAULT 'standard', -- standard, sensitive, restricted, confidential

    -- Dependencies & Conflicts
    depends_on_permissions UUID[], -- Array of permission IDs this depends on
    conflicts_with_permissions UUID[], -- Array of permission IDs this conflicts with
    implies_permissions UUID[], -- Array of permission IDs this automatically grants

    -- Usage Analytics
    usage_count INTEGER DEFAULT 0,
    last_used_at TIMESTAMP WITH TIME ZONE,

    -- Lifecycle
    is_active BOOLEAN DEFAULT TRUE,
    deprecated_at TIMESTAMP WITH TIME ZONE,
    replacement_permission_id UUID REFERENCES permissions(id),

    -- Metadata
    metadata JSONB DEFAULT '{}',
    tags TEXT[], -- For grouping and filtering

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_permission_key_format CHECK (permission_key ~ '^[a-z0-9._]+$'),
    CONSTRAINT check_scope_level CHECK (scope_level IN ('system', 'organization', 'team', 'project', 'individual')),
    CONSTRAINT check_risk_level CHECK (risk_level IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT check_business_impact CHECK (business_impact IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT check_compliance_level CHECK (compliance_level IN ('standard', 'sensitive', 'restricted', 'confidential')),
    CONSTRAINT check_usage_count_positive CHECK (usage_count >= 0),

    -- Unique constraints
    UNIQUE(organization_id, permission_key) -- NULL organization_id for system permissions
);

-- Indexes for permissions
CREATE INDEX IF NOT EXISTS idx_permissions_organization ON permissions(organization_id);
CREATE INDEX IF NOT EXISTS idx_permissions_key ON permissions(permission_key);
CREATE INDEX IF NOT EXISTS idx_permissions_module_category ON permissions(module, category);
CREATE INDEX IF NOT EXISTS idx_permissions_resource_action ON permissions(resource_type, action_type);
CREATE INDEX IF NOT EXISTS idx_permissions_scope ON permissions(scope_level);
CREATE INDEX IF NOT EXISTS idx_permissions_risk_level ON permissions(risk_level);
CREATE INDEX IF NOT EXISTS idx_permissions_sensitive ON permissions(is_sensitive) WHERE is_sensitive = TRUE;
CREATE INDEX IF NOT EXISTS idx_permissions_active ON permissions(is_active) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_permissions_tags ON permissions USING GIN(tags);

-- =====================================================
-- ROLES SYSTEM
-- =====================================================

-- Roles - Hierarchical role definitions with inheritance
CREATE TABLE IF NOT EXISTS roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE, -- NULL for system roles

    -- Role Identity
    name VARCHAR(100) NOT NULL, -- Internal name (e.g., project_manager_senior)
    display_name VARCHAR(200) NOT NULL, -- User-friendly name
    description TEXT,
    color VARCHAR(7) DEFAULT '#6B7280', -- UI color for role
    icon VARCHAR(50), -- Icon identifier for UI

    -- Role Type & Properties
    role_type VARCHAR(50) NOT NULL DEFAULT 'custom', -- system, predefined, custom, template
    role_category VARCHAR(100) DEFAULT 'operational', -- executive, management, operational, collaborative

    -- Hierarchy Support (using ltree for efficient queries)
    parent_role_id UUID REFERENCES roles(id) ON DELETE SET NULL,
    role_level INTEGER DEFAULT 0, -- 0=root role, 1=child, 2=grandchild, etc.
    hierarchy_path LTREE, -- Materialized path (1.2.3) for efficient hierarchy queries
    full_path VARCHAR(500), -- Human readable (Admin.ProjectManager.SeniorPM)

    -- Role Constraints & Limits
    max_assignees INTEGER, -- Maximum users that can have this role
    current_assignees INTEGER DEFAULT 0, -- Current count of users with this role
    is_exclusive BOOLEAN DEFAULT FALSE, -- User can only have this role (no other roles)
    requires_approval BOOLEAN DEFAULT FALSE, -- Role assignment requires approval

    -- Inheritance Configuration
    inherit_permissions BOOLEAN DEFAULT TRUE, -- Inherit from parent role
    override_parent_permissions BOOLEAN DEFAULT FALSE, -- Can override parent permissions
    inherit_context BOOLEAN DEFAULT TRUE, -- Inherit parent's context restrictions

    -- Role Status & Lifecycle
    is_active BOOLEAN DEFAULT TRUE,
    is_system_role BOOLEAN DEFAULT FALSE, -- Cannot be deleted or modified
    is_template BOOLEAN DEFAULT FALSE, -- Template for creating other roles
    is_default BOOLEAN DEFAULT FALSE, -- Default role for new users

    -- Context & Scope Restrictions
    allowed_contexts JSONB DEFAULT '[]', -- Which contexts this role can be assigned to
    default_context JSONB DEFAULT '{}', -- Default context when assigning role

    -- Time-based Restrictions
    allow_temporary_assignment BOOLEAN DEFAULT TRUE,
    max_assignment_duration_days INTEGER, -- Maximum days for temporary assignment

    -- Delegation Settings
    can_delegate BOOLEAN DEFAULT FALSE, -- Role can be delegated to others
    can_receive_delegation BOOLEAN DEFAULT TRUE, -- Can receive delegated roles
    delegation_requires_approval BOOLEAN DEFAULT TRUE,

    -- Security & Compliance
    requires_mfa BOOLEAN DEFAULT FALSE, -- Multi-factor authentication required
    ip_restrictions JSONB DEFAULT '[]', -- IP address restrictions
    time_restrictions JSONB DEFAULT '{}', -- Time-based access restrictions
    compliance_requirements JSONB DEFAULT '{}', -- Compliance requirements

    -- Business Configuration
    cost_per_month DECIMAL(10,2) DEFAULT 0.00, -- Cost for this role
    billing_category VARCHAR(50), -- For billing purposes

    -- Performance & Analytics
    performance_metrics JSONB DEFAULT '{}', -- KPIs for this role
    default_dashboard_config JSONB DEFAULT '{}', -- Default dashboard layout

    -- Metadata & Custom Properties
    custom_properties JSONB DEFAULT '{}', -- Organization-specific role properties
    metadata JSONB DEFAULT '{}',
    tags TEXT[], -- For filtering and organization

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    created_by_user_id UUID REFERENCES users(id),
    last_modified_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_role_type CHECK (role_type IN ('system', 'predefined', 'custom', 'template')),
    CONSTRAINT check_role_category CHECK (role_category IN ('executive', 'management', 'operational', 'collaborative')),
    CONSTRAINT check_role_level_positive CHECK (role_level >= 0),
    CONSTRAINT check_max_assignees_positive CHECK (max_assignees IS NULL OR max_assignees > 0),
    CONSTRAINT check_current_assignees_positive CHECK (current_assignees >= 0),
    CONSTRAINT check_max_assignment_duration_positive CHECK (max_assignment_duration_days IS NULL OR max_assignment_duration_days > 0),
    CONSTRAINT check_cost_positive CHECK (cost_per_month >= 0),

    -- Unique constraints
    UNIQUE(organization_id, name) -- Allow same name across organizations
);

-- Indexes for roles
CREATE INDEX IF NOT EXISTS idx_roles_organization ON roles(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_roles_parent ON roles(parent_role_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_roles_hierarchy_path ON roles USING GIST(hierarchy_path) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_roles_type_category ON roles(role_type, role_category) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_roles_active ON roles(is_active) WHERE is_active = TRUE AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_roles_system ON roles(is_system_role) WHERE is_system_role = TRUE;
CREATE INDEX IF NOT EXISTS idx_roles_template ON roles(is_template) WHERE is_template = TRUE;
CREATE INDEX IF NOT EXISTS idx_roles_default ON roles(is_default) WHERE is_default = TRUE;
CREATE INDEX IF NOT EXISTS idx_roles_tags ON roles USING GIN(tags) WHERE deleted_at IS NULL;

-- =====================================================
-- ROLE-PERMISSION MAPPING
-- =====================================================

-- Role Permissions - Define which permissions each role has
CREATE TABLE IF NOT EXISTS role_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Mapping
    role_id UUID NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
    permission_id UUID NOT NULL REFERENCES permissions(id) ON DELETE CASCADE,

    -- Permission Grant Type
    grant_type VARCHAR(20) NOT NULL DEFAULT 'grant', -- grant, deny

    -- Context & Scope Restrictions
    resource_constraints JSONB DEFAULT '{}', -- Limit which resources this applies to
    context_constraints JSONB DEFAULT '{}', -- Additional context constraints
    field_constraints JSONB DEFAULT '{}', -- Field-level access controls

    -- Conditions & Time Restrictions
    conditions JSONB DEFAULT '{}', -- Conditions for permission usage
    time_restrictions JSONB DEFAULT '{}', -- Time-based restrictions
    location_restrictions JSONB DEFAULT '{}', -- IP/location restrictions

    -- Inheritance Properties
    is_inherited BOOLEAN DEFAULT FALSE, -- Inherited from parent role
    inherited_from_role_id UUID REFERENCES roles(id), -- Which role this was inherited from
    can_be_overridden BOOLEAN DEFAULT TRUE, -- Can child roles override this
    override_priority INTEGER DEFAULT 0, -- Priority for conflict resolution

    -- Delegation Properties
    is_delegatable BOOLEAN DEFAULT TRUE, -- Can be included in role delegation
    requires_approval_for_delegation BOOLEAN DEFAULT FALSE,

    -- Usage Tracking
    last_used_at TIMESTAMP WITH TIME ZONE,
    usage_count INTEGER DEFAULT 0,

    -- Approval Workflow
    requires_approval BOOLEAN DEFAULT FALSE, -- Specific approval for this permission
    approval_workflow_id UUID, -- Reference to approval workflow

    -- Metadata
    metadata JSONB DEFAULT '{}',
    notes TEXT, -- Administrative notes
    tags TEXT[], -- For organization

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),
    revoked_at TIMESTAMP WITH TIME ZONE,
    revoked_by_user_id UUID REFERENCES users(id),
    revocation_reason TEXT,

    -- Constraints
    CONSTRAINT check_grant_type CHECK (grant_type IN ('grant', 'deny')),
    CONSTRAINT check_override_priority_positive CHECK (override_priority >= 0),
    CONSTRAINT check_usage_count_positive CHECK (usage_count >= 0),

    -- Unique constraints
    UNIQUE(organization_id, role_id, permission_id)
);

-- Indexes for role_permissions
CREATE INDEX IF NOT EXISTS idx_role_permissions_role ON role_permissions(role_id) WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_role_permissions_permission ON role_permissions(permission_id) WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_role_permissions_grant_type ON role_permissions(grant_type);
CREATE INDEX IF NOT EXISTS idx_role_permissions_inherited ON role_permissions(is_inherited);
CREATE INDEX IF NOT EXISTS idx_role_permissions_delegatable ON role_permissions(is_delegatable) WHERE is_delegatable = TRUE;
CREATE INDEX IF NOT EXISTS idx_role_permissions_tags ON role_permissions USING GIN(tags) WHERE revoked_at IS NULL;

-- =====================================================
-- USER ROLE ASSIGNMENTS
-- =====================================================

-- User Roles - Multi-role assignments with context and conditions
CREATE TABLE IF NOT EXISTS user_roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Assignment
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role_id UUID NOT NULL REFERENCES roles(id) ON DELETE CASCADE,

    -- Context & Scope
    context_type VARCHAR(50), -- global, team, project, workspace
    context_id UUID, -- ID of team/project/workspace
    context_metadata JSONB DEFAULT '{}', -- Additional context information

    -- Assignment Properties
    assignment_type VARCHAR(20) DEFAULT 'permanent', -- permanent, temporary, emergency, trial
    is_primary_role BOOLEAN DEFAULT FALSE, -- User's primary role
    assignment_priority INTEGER DEFAULT 0, -- Higher number = higher priority for conflicts

    -- Time-based Assignment
    effective_from TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    effective_until TIMESTAMP WITH TIME ZONE, -- NULL for permanent assignments

    -- Assignment Conditions & Restrictions
    conditions JSONB DEFAULT '{}', -- Assignment conditions (IP, time, etc.)
    restrictions JSONB DEFAULT '{}', -- Usage restrictions
    override_permissions JSONB DEFAULT '{}', -- Specific permission overrides

    -- Delegation Properties
    can_delegate BOOLEAN DEFAULT FALSE, -- Can delegate this role to others
    can_be_delegated BOOLEAN DEFAULT TRUE, -- Can receive delegation of this role
    max_delegation_duration_days INTEGER DEFAULT 30,

    -- Status & Lifecycle
    status VARCHAR(20) DEFAULT 'active', -- active, suspended, expired, revoked

    -- Emergency & Break-glass Access
    is_emergency_access BOOLEAN DEFAULT FALSE, -- Emergency assignment
    emergency_justification TEXT, -- Reason for emergency access
    emergency_expires_at TIMESTAMP WITH TIME ZONE, -- Emergency access expiration
    emergency_approved_by_user_id UUID REFERENCES users(id),

    -- Approval Workflow
    requires_approval BOOLEAN DEFAULT FALSE,
    approval_status VARCHAR(20) DEFAULT 'approved', -- pending, approved, rejected
    approved_by_user_id UUID REFERENCES users(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    approval_notes TEXT,
    approval_workflow_id UUID, -- Reference to approval workflow

    -- Usage Tracking
    last_used_at TIMESTAMP WITH TIME ZONE,
    login_count_with_role INTEGER DEFAULT 0,
    permissions_used_count INTEGER DEFAULT 0,

    -- Cost & Billing
    monthly_cost DECIMAL(10,2) DEFAULT 0.00,
    cost_center VARCHAR(100), -- For cost allocation

    -- Metadata
    metadata JSONB DEFAULT '{}',
    assignment_reason TEXT, -- Why this role was assigned
    tags TEXT[], -- For organization and filtering

    -- Audit Fields
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    assigned_by_user_id UUID NOT NULL REFERENCES users(id),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    revoked_at TIMESTAMP WITH TIME ZONE,
    revoked_by_user_id UUID REFERENCES users(id),
    revocation_reason TEXT,

    -- Constraints
    CONSTRAINT check_assignment_type CHECK (assignment_type IN ('permanent', 'temporary', 'emergency', 'trial')),
    CONSTRAINT check_assignment_priority_positive CHECK (assignment_priority >= 0),
    CONSTRAINT check_status CHECK (status IN ('active', 'suspended', 'expired', 'revoked')),
    CONSTRAINT check_approval_status CHECK (approval_status IN ('pending', 'approved', 'rejected')),
    CONSTRAINT check_effective_dates CHECK (effective_until IS NULL OR effective_until > effective_from),
    CONSTRAINT check_emergency_expiration CHECK (NOT is_emergency_access OR emergency_expires_at IS NOT NULL),
    CONSTRAINT check_max_delegation_duration_positive CHECK (max_delegation_duration_days IS NULL OR max_delegation_duration_days > 0),
    CONSTRAINT check_monthly_cost_positive CHECK (monthly_cost >= 0),

    -- Unique constraints for specific contexts
    UNIQUE(organization_id, user_id, role_id, context_type, context_id)
);

-- Indexes for user_roles
CREATE INDEX IF NOT EXISTS idx_user_roles_user ON user_roles(user_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_user_roles_role ON user_roles(role_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_user_roles_context ON user_roles(context_type, context_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_user_roles_primary ON user_roles(user_id, is_primary_role) WHERE is_primary_role = TRUE;
CREATE INDEX IF NOT EXISTS idx_user_roles_effective ON user_roles(effective_from, effective_until);
CREATE INDEX IF NOT EXISTS idx_user_roles_emergency ON user_roles(is_emergency_access) WHERE is_emergency_access = TRUE;
CREATE INDEX IF NOT EXISTS idx_user_roles_approval ON user_roles(approval_status) WHERE approval_status = 'pending';
CREATE INDEX IF NOT EXISTS idx_user_roles_expires ON user_roles(effective_until) WHERE effective_until IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_user_roles_tags ON user_roles USING GIN(tags) WHERE status = 'active';

-- =====================================================
-- DIRECT USER PERMISSIONS (FIXED)
-- =====================================================

-- User Permissions - Direct permission assignments (bypass roles)
CREATE TABLE IF NOT EXISTS user_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Assignment
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    permission_id UUID NOT NULL REFERENCES permissions(id) ON DELETE CASCADE,

    -- Permission Type
    permission_type VARCHAR(20) NOT NULL DEFAULT 'grant', -- grant, deny

    -- Context & Scope
    resource_type VARCHAR(100), -- Specific resource type this applies to
    resource_ids UUID[], -- Array of specific resource IDs
    context_constraints JSONB DEFAULT '{}', -- Additional context constraints
    field_constraints JSONB DEFAULT '{}', -- Field-level permissions

    -- Conditions & Restrictions
    conditions JSONB DEFAULT '{}', -- Usage conditions
    time_restrictions JSONB DEFAULT '{}', -- Time-based restrictions
    location_restrictions JSONB DEFAULT '{}', -- IP/location restrictions

    -- Assignment Properties
    assignment_type VARCHAR(20) DEFAULT 'manual', -- manual, inherited, computed, emergency
    override_priority INTEGER DEFAULT 100, -- Higher priority than role permissions

    -- Time-based Assignment
    effective_from TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    effective_until TIMESTAMP WITH TIME ZONE, -- NULL for permanent

    -- Emergency Access
    is_emergency_grant BOOLEAN DEFAULT FALSE,
    emergency_justification TEXT,
    emergency_expires_at TIMESTAMP WITH TIME ZONE,
    emergency_approved_by_user_id UUID REFERENCES users(id),

    -- Approval Workflow
    requires_approval BOOLEAN DEFAULT FALSE,
    approval_status VARCHAR(20) DEFAULT 'approved', -- pending, approved, rejected
    approved_by_user_id UUID REFERENCES users(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    approval_workflow_id UUID, -- Reference to approval workflow

    -- Usage Tracking
    last_used_at TIMESTAMP WITH TIME ZONE,
    usage_count INTEGER DEFAULT 0,

    -- Cost & Billing
    monthly_cost DECIMAL(10,2) DEFAULT 0.00,
    cost_center VARCHAR(100),

    -- Metadata
    reason TEXT NOT NULL, -- Why this permission was directly assigned
    metadata JSONB DEFAULT '{}',
    tags TEXT[], -- For organization

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID NOT NULL REFERENCES users(id),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    revoked_at TIMESTAMP WITH TIME ZONE,
    revoked_by_user_id UUID REFERENCES users(id),
    revocation_reason TEXT,

    -- Constraints
    CONSTRAINT check_permission_type CHECK (permission_type IN ('grant', 'deny')),
    CONSTRAINT check_assignment_type_up CHECK (assignment_type IN ('manual', 'inherited', 'computed', 'emergency')),
    CONSTRAINT check_override_priority_positive CHECK (override_priority >= 0),
    CONSTRAINT check_approval_status_up CHECK (approval_status IN ('pending', 'approved', 'rejected')),
    CONSTRAINT check_effective_dates_up CHECK (effective_until IS NULL OR effective_until > effective_from),
    CONSTRAINT check_emergency_access_up CHECK (NOT is_emergency_grant OR (emergency_justification IS NOT NULL AND emergency_expires_at IS NOT NULL)),
    CONSTRAINT check_usage_count_positive_up CHECK (usage_count >= 0),
    CONSTRAINT check_monthly_cost_positive_up CHECK (monthly_cost >= 0)
);

-- FIXED: Use separate unique indexes instead of complex constraint
-- For permissions without specific resource IDs (most common case)
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_permissions_unique_no_resources
    ON user_permissions(organization_id, user_id, permission_id, resource_type)
    WHERE resource_ids IS NULL AND revoked_at IS NULL;

-- For permissions with resource IDs, allow multiple as long as resource arrays are different
CREATE INDEX IF NOT EXISTS idx_user_permissions_with_resources
    ON user_permissions(organization_id, user_id, permission_id, resource_type)
    WHERE resource_ids IS NOT NULL AND revoked_at IS NULL;

-- Indexes for user_permissions
CREATE INDEX IF NOT EXISTS idx_user_permissions_user ON user_permissions(user_id) WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_user_permissions_permission ON user_permissions(permission_id) WHERE revoked_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_user_permissions_type ON user_permissions(permission_type);
CREATE INDEX IF NOT EXISTS idx_user_permissions_emergency ON user_permissions(is_emergency_grant) WHERE is_emergency_grant = TRUE;
CREATE INDEX IF NOT EXISTS idx_user_permissions_approval ON user_permissions(approval_status) WHERE approval_status = 'pending';
CREATE INDEX IF NOT EXISTS idx_user_permissions_expires ON user_permissions(effective_until) WHERE effective_until IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_user_permissions_tags ON user_permissions USING GIN(tags) WHERE revoked_at IS NULL;

-- =====================================================
-- ROLE TEMPLATES & PRESETS
-- =====================================================

-- Role Templates - Predefined role templates for quick setup
CREATE TABLE IF NOT EXISTS role_templates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Template Identity
    name VARCHAR(100) NOT NULL,
    display_name VARCHAR(200) NOT NULL,
    description TEXT,
    category VARCHAR(100) NOT NULL, -- executive, management, operational, collaborative

    -- Template Properties
    template_type VARCHAR(50) DEFAULT 'standard', -- standard, industry_specific, compliance_required
    industry VARCHAR(100), -- technology, healthcare, finance, manufacturing
    company_size VARCHAR(50), -- startup, small, medium, large, enterprise

    -- Role Configuration
    role_config JSONB NOT NULL, -- Complete role configuration
    permissions_config JSONB NOT NULL, -- Associated permissions
    default_settings JSONB DEFAULT '{}', -- Default role settings

    -- Customization
    is_customizable BOOLEAN DEFAULT TRUE,
    required_fields JSONB DEFAULT '[]', -- Fields that must be set when using template
    optional_fields JSONB DEFAULT '[]', -- Optional customization fields

    -- Usage & Popularity
    usage_count INTEGER DEFAULT 0,
    rating DECIMAL(3,2) DEFAULT 0.00, -- Average rating from users

    -- Status
    is_active BOOLEAN DEFAULT TRUE,
    is_featured BOOLEAN DEFAULT FALSE,
    is_system_template BOOLEAN DEFAULT FALSE,

    -- Metadata
    metadata JSONB DEFAULT '{}',
    tags TEXT[],

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_template_type CHECK (template_type IN ('standard', 'industry_specific', 'compliance_required')),
    CONSTRAINT check_category_rt CHECK (category IN ('executive', 'management', 'operational', 'collaborative')),
    CONSTRAINT check_company_size CHECK (company_size IN ('startup', 'small', 'medium', 'large', 'enterprise')),
    CONSTRAINT check_rating_range CHECK (rating >= 0.00 AND rating <= 5.00),
    CONSTRAINT check_usage_count_positive_rt CHECK (usage_count >= 0),

    -- Unique constraints
    UNIQUE(name)
);

-- Indexes for role_templates
CREATE INDEX IF NOT EXISTS idx_role_templates_category ON role_templates(category);
CREATE INDEX IF NOT EXISTS idx_role_templates_industry ON role_templates(industry);
CREATE INDEX IF NOT EXISTS idx_role_templates_company_size ON role_templates(company_size);
CREATE INDEX IF NOT EXISTS idx_role_templates_featured ON role_templates(is_featured) WHERE is_featured = TRUE;
CREATE INDEX IF NOT EXISTS idx_role_templates_tags ON role_templates USING GIN(tags);

-- =====================================================
-- ROW LEVEL SECURITY FOR RBAC TABLES
-- =====================================================

-- Enable RLS on all RBAC tables
ALTER TABLE permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE role_templates ENABLE ROW LEVEL SECURITY;

-- Create organization isolation policies for RBAC tables
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'permissions' AND policyname = 'org_isolation_permissions') THEN
        CREATE POLICY org_isolation_permissions ON permissions
        FOR ALL USING (
            organization_id IS NULL OR
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'roles' AND policyname = 'org_isolation_roles') THEN
        CREATE POLICY org_isolation_roles ON roles
        FOR ALL USING (
            organization_id IS NULL OR
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'role_permissions' AND policyname = 'org_isolation_role_permissions') THEN
        CREATE POLICY org_isolation_role_permissions ON role_permissions
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_roles' AND policyname = 'org_isolation_user_roles') THEN
        CREATE POLICY org_isolation_user_roles ON user_roles
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_permissions' AND policyname = 'org_isolation_user_permissions') THEN
        CREATE POLICY org_isolation_user_permissions ON user_permissions
        FOR ALL USING (
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

-- Role templates are global, no RLS policy needed

-- =====================================================
-- RBAC UTILITY FUNCTIONS
-- =====================================================

-- Function to build role hierarchy path
CREATE OR REPLACE FUNCTION update_role_hierarchy()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    parent_path LTREE;
    parent_level INTEGER;
BEGIN
    -- Handle INSERT and UPDATE
    IF TG_OP = 'INSERT' OR TG_OP = 'UPDATE' THEN
        IF NEW.parent_role_id IS NULL THEN
            -- Root role
            NEW.role_level := 0;
            NEW.hierarchy_path := NEW.id::TEXT::LTREE;
            NEW.full_path := NEW.name;
        ELSE
            -- Child role - get parent info
            SELECT hierarchy_path, role_level, full_path
            INTO parent_path, parent_level, NEW.full_path
            FROM roles
            WHERE id = NEW.parent_role_id
            AND organization_id = NEW.organization_id;

            IF parent_path IS NULL THEN
                RAISE EXCEPTION 'Parent role not found or not in same organization';
            END IF;

            -- Set child properties
            NEW.role_level := parent_level + 1;
            NEW.hierarchy_path := parent_path || NEW.id::TEXT;
            NEW.full_path := NEW.full_path || '.' || NEW.name;
        END IF;
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$;

-- Create trigger for role hierarchy
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_update_role_hierarchy'
                   AND event_object_table = 'roles') THEN
        CREATE TRIGGER trigger_update_role_hierarchy
            BEFORE INSERT OR UPDATE ON roles
            FOR EACH ROW EXECUTE FUNCTION update_role_hierarchy();
    END IF;
END
$$;

-- Function to check permission conflicts
CREATE OR REPLACE FUNCTION check_permission_conflicts()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    conflict_count INTEGER;
BEGIN
    -- Check for conflicting permissions
    SELECT COUNT(*)
    INTO conflict_count
    FROM permissions p1, permissions p2
    WHERE p1.id = NEW.permission_id
    AND p2.id = ANY(p1.conflicts_with_permissions)
    AND EXISTS (
        SELECT 1 FROM role_permissions rp
        WHERE rp.role_id = NEW.role_id
        AND rp.permission_id = p2.id
        AND rp.revoked_at IS NULL
    );

    IF conflict_count > 0 THEN
        RAISE EXCEPTION 'Permission conflicts with existing role permissions';
    END IF;

    RETURN NEW;
END;
$$;

-- Create trigger for permission conflicts
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_check_permission_conflicts'
                   AND event_object_table = 'role_permissions') THEN
        CREATE TRIGGER trigger_check_permission_conflicts
            BEFORE INSERT OR UPDATE ON role_permissions
            FOR EACH ROW EXECUTE FUNCTION check_permission_conflicts();
    END IF;
END
$$;

-- Function to update role assignee count
CREATE OR REPLACE FUNCTION update_role_assignee_count()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- Increment count
        UPDATE roles
        SET current_assignees = current_assignees + 1
        WHERE id = NEW.role_id;

        -- Check max assignees limit
        IF EXISTS (
            SELECT 1 FROM roles
            WHERE id = NEW.role_id
              AND max_assignees IS NOT NULL
              AND current_assignees > max_assignees
        ) THEN
            RAISE EXCEPTION 'Maximum assignees limit exceeded for role';
        END IF;
        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' THEN
        -- Handle status changes
        IF OLD.status = 'active' AND NEW.status != 'active' THEN
            UPDATE roles
            SET current_assignees = current_assignees - 1
            WHERE id = OLD.role_id;
        ELSIF OLD.status != 'active' AND NEW.status = 'active' THEN
            UPDATE roles
            SET current_assignees = current_assignees + 1
            WHERE id = NEW.role_id;
        END IF;
        RETURN NEW;

    ELSIF TG_OP = 'DELETE' THEN
        -- Decrement count
        UPDATE roles
        SET current_assignees = current_assignees - 1
        WHERE id = OLD.role_id;
        RETURN OLD;
    END IF;

    RETURN NULL;
END;
$$;

-- Create trigger for role assignee count
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_update_role_assignee_count'
                   AND event_object_table = 'user_roles') THEN
        CREATE TRIGGER trigger_update_role_assignee_count
            AFTER INSERT OR UPDATE OR DELETE ON user_roles
            FOR EACH ROW EXECUTE FUNCTION update_role_assignee_count();
    END IF;
END
$$;

-- Function to auto-expire temporary assignments
CREATE OR REPLACE FUNCTION auto_expire_assignments()
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    expired_count INTEGER;
BEGIN
    -- Expire user role assignments
    UPDATE user_roles
    SET status = 'expired'
    WHERE effective_until < CURRENT_TIMESTAMP
      AND status = 'active';

    GET DIAGNOSTICS expired_count = ROW_COUNT;

    -- Expire user permissions
    UPDATE user_permissions
    SET revoked_at = CURRENT_TIMESTAMP,
        revocation_reason = 'Automatic expiration'
    WHERE effective_until < CURRENT_TIMESTAMP
      AND revoked_at IS NULL;

    -- Expire emergency access
    UPDATE user_roles
    SET status = 'expired'
    WHERE is_emergency_access = TRUE
      AND emergency_expires_at < CURRENT_TIMESTAMP
      AND status = 'active';

    UPDATE user_permissions
    SET revoked_at = CURRENT_TIMESTAMP,
        revocation_reason = 'Emergency access expired'
    WHERE is_emergency_grant = TRUE
      AND emergency_expires_at < CURRENT_TIMESTAMP
      AND revoked_at IS NULL;

    RETURN expired_count;
END;
$$;

-- Function: Get User Effective Permissions
CREATE OR REPLACE FUNCTION get_user_permissions(
    p_user_id UUID,
    p_resource_type VARCHAR DEFAULT NULL,
    p_context_type VARCHAR DEFAULT NULL,
    p_context_id UUID DEFAULT NULL
)
RETURNS TABLE (
    permission_key VARCHAR,
    source_type VARCHAR,
    source_name VARCHAR,
    grant_type VARCHAR,
    conditions JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    WITH role_perms AS (
        -- Permissions from active roles
        SELECT DISTINCT
            p.permission_key,
            'role' as source_type,
            r.display_name as source_name,
            rp.grant_type,
            rp.conditions
        FROM user_roles ur
        JOIN roles r ON ur.role_id = r.id
        JOIN role_permissions rp ON r.id = rp.role_id
        JOIN permissions p ON rp.permission_id = p.id
        WHERE ur.user_id = p_user_id
          AND ur.status = 'active'
          AND ur.revoked_at IS NULL
          AND rp.revoked_at IS NULL
          AND r.is_active = TRUE
          AND r.deleted_at IS NULL
          AND p.is_active = TRUE
          AND (ur.effective_until IS NULL OR ur.effective_until > CURRENT_TIMESTAMP)
          AND (p_resource_type IS NULL OR p.resource_type = p_resource_type)
          AND (p_context_type IS NULL OR ur.context_type = p_context_type OR ur.context_type IS NULL)
          AND (p_context_id IS NULL OR ur.context_id = p_context_id OR ur.context_id IS NULL)
    ),
    direct_perms AS (
        -- Direct permission assignments
        SELECT DISTINCT
            p.permission_key,
            'direct' as source_type,
            'Direct Assignment' as source_name,
            up.permission_type as grant_type,
            up.conditions
        FROM user_permissions up
        JOIN permissions p ON up.permission_id = p.id
        WHERE up.user_id = p_user_id
          AND up.revoked_at IS NULL
          AND p.is_active = TRUE
          AND (up.effective_until IS NULL OR up.effective_until > CURRENT_TIMESTAMP)
          AND (p_resource_type IS NULL OR p.resource_type = p_resource_type)
    )
    -- Union all permission sources
    SELECT * FROM role_perms
    UNION ALL
    SELECT * FROM direct_perms
    ORDER BY permission_key, grant_type DESC; -- 'grant' comes before 'deny'
END;
$$;

-- Function: Check User Permission
CREATE OR REPLACE FUNCTION check_user_permission(
    p_user_id UUID,
    p_permission_key VARCHAR,
    p_resource_type VARCHAR DEFAULT NULL,
    p_context_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    has_grant BOOLEAN DEFAULT FALSE;
    has_deny BOOLEAN DEFAULT FALSE;
BEGIN
    -- Check for grant permissions
    SELECT EXISTS (
        SELECT 1 FROM get_user_permissions(p_user_id, p_resource_type, NULL, p_context_id) gup
        WHERE gup.permission_key = p_permission_key
          AND gup.grant_type = 'grant'
    ) INTO has_grant;

    -- Check for explicit denials
    SELECT EXISTS (
        SELECT 1 FROM get_user_permissions(p_user_id, p_resource_type, NULL, p_context_id) gup
        WHERE gup.permission_key = p_permission_key
          AND gup.grant_type = 'deny'
    ) INTO has_deny;

    -- Deny takes precedence over grant
    RETURN has_grant AND NOT has_deny;
END;
$$;

-- =====================================================
-- TRIGGERS FOR UPDATED_AT FIELDS
-- =====================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_permissions_updated_at'
                   AND event_object_table = 'permissions') THEN
        CREATE TRIGGER trigger_permissions_updated_at
            BEFORE UPDATE ON permissions
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_roles_updated_at'
                   AND event_object_table = 'roles') THEN
        CREATE TRIGGER trigger_roles_updated_at
            BEFORE UPDATE ON roles
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_role_permissions_updated_at'
                   AND event_object_table = 'role_permissions') THEN
        CREATE TRIGGER trigger_role_permissions_updated_at
            BEFORE UPDATE ON role_permissions
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_user_roles_updated_at'
                   AND event_object_table = 'user_roles') THEN
        CREATE TRIGGER trigger_user_roles_updated_at
            BEFORE UPDATE ON user_roles
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_user_permissions_updated_at'
                   AND event_object_table = 'user_permissions') THEN
        CREATE TRIGGER trigger_user_permissions_updated_at
            BEFORE UPDATE ON user_permissions
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_role_templates_updated_at'
                   AND event_object_table = 'role_templates') THEN
        CREATE TRIGGER trigger_role_templates_updated_at
            BEFORE UPDATE ON role_templates
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

-- =====================================================
-- INITIAL RBAC DATA SETUP
-- =====================================================

-- System-wide permissions (organization_id = NULL)
INSERT INTO permissions (organization_id, permission_key, display_name, description, module, category, resource_type, action_type, scope_level, risk_level, business_impact) VALUES
    -- System Administration
    (NULL, 'system.admin.full', 'Full System Administration', 'Complete system administration access', 'system', 'administration', 'system', 'manage', 'system', 'critical', 'critical'),
    (NULL, 'organizations.manage', 'Manage Organizations', 'Create, update, and manage organizations', 'system', 'administration', 'organization', 'manage', 'system', 'high', 'high'),
    (NULL, 'system.settings.manage', 'Manage System Settings', 'Configure global system settings', 'system', 'administration', 'settings', 'manage', 'system', 'high', 'medium'),

    -- Organization Management
    (NULL, 'organization.settings.manage', 'Manage Organization Settings', 'Configure organization-specific settings', 'organization', 'administration', 'organization', 'manage', 'organization', 'medium', 'medium'),
    (NULL, 'organization.billing.manage', 'Manage Organization Billing', 'Manage billing and subscription settings', 'organization', 'finance', 'billing', 'manage', 'organization', 'high', 'high'),
    (NULL, 'organization.integrations.manage', 'Manage Integrations', 'Configure third-party integrations', 'organization', 'administration', 'integration', 'manage', 'organization', 'medium', 'medium'),

    -- User Management
    (NULL, 'users.create', 'Create Users', 'Create new user accounts', 'users', 'management', 'user', 'create', 'organization', 'medium', 'medium'),
    (NULL, 'users.view.all', 'View All Users', 'View all users in organization', 'users', 'management', 'user', 'read', 'organization', 'low', 'low'),
    (NULL, 'users.edit.profile', 'Edit User Profiles', 'Edit user profile information', 'users', 'management', 'user', 'update', 'individual', 'medium', 'medium'),
    (NULL, 'users.delete', 'Delete Users', 'Delete user accounts', 'users', 'management', 'user', 'delete', 'individual', 'high', 'high'),
    (NULL, 'users.manage.roles', 'Manage User Roles', 'Assign and remove user roles', 'users', 'management', 'user', 'manage', 'individual', 'high', 'high'),
    (NULL, 'users.impersonate', 'Impersonate Users', 'Login as another user for support', 'users', 'administration', 'user', 'impersonate', 'individual', 'critical', 'medium'),

    -- Project Management
    (NULL, 'projects.create', 'Create Projects', 'Create new projects', 'projects', 'management', 'project', 'create', 'organization', 'low', 'medium'),
    (NULL, 'projects.view.all', 'View All Projects', 'View all projects in organization', 'projects', 'management', 'project', 'read', 'organization', 'low', 'low'),
    (NULL, 'projects.view.assigned', 'View Assigned Projects', 'View only assigned projects', 'projects', 'collaboration', 'project', 'read', 'project', 'low', 'low'),
    (NULL, 'projects.edit', 'Edit Projects', 'Edit project information and settings', 'projects', 'management', 'project', 'update', 'project', 'medium', 'medium'),
    (NULL, 'projects.delete', 'Delete Projects', 'Delete projects and all associated data', 'projects', 'management', 'project', 'delete', 'project', 'high', 'high'),
    (NULL, 'projects.manage.members', 'Manage Project Members', 'Add and remove project team members', 'projects', 'management', 'project', 'manage', 'project', 'medium', 'medium'),

    -- Task Management
    (NULL, 'tasks.create', 'Create Tasks', 'Create new tasks', 'projects', 'collaboration', 'task', 'create', 'project', 'low', 'low'),
    (NULL, 'tasks.view.all', 'View All Tasks', 'View all tasks in accessible projects', 'projects', 'collaboration', 'task', 'read', 'project', 'low', 'low'),
    (NULL, 'tasks.view.assigned', 'View Assigned Tasks', 'View only assigned tasks', 'projects', 'collaboration', 'task', 'read', 'individual', 'low', 'low'),
    (NULL, 'tasks.edit', 'Edit Tasks', 'Edit task information and properties', 'projects', 'collaboration', 'task', 'update', 'project', 'low', 'low'),
    (NULL, 'tasks.delete', 'Delete Tasks', 'Delete tasks', 'projects', 'collaboration', 'task', 'delete', 'project', 'medium', 'low'),
    (NULL, 'tasks.assign', 'Assign Tasks', 'Assign tasks to team members', 'projects', 'management', 'task', 'assign', 'project', 'low', 'low'),

    -- Analytics & Reporting
    (NULL, 'analytics.view.organization', 'View Organization Analytics', 'View organization-wide analytics', 'analytics', 'reporting', 'analytics', 'read', 'organization', 'medium', 'low'),
    (NULL, 'analytics.view.projects', 'View Project Analytics', 'View project-specific analytics', 'analytics', 'reporting', 'analytics', 'read', 'project', 'low', 'low'),
    (NULL, 'analytics.export', 'Export Analytics Data', 'Export analytics data and reports', 'analytics', 'reporting', 'data', 'export', 'organization', 'medium', 'medium'),

    -- Team Management
    (NULL, 'teams.create', 'Create Teams', 'Create new teams', 'teams', 'management', 'team', 'create', 'organization', 'low', 'medium'),
    (NULL, 'teams.view.all', 'View All Teams', 'View all teams in organization', 'teams', 'management', 'team', 'read', 'organization', 'low', 'low'),
    (NULL, 'teams.manage.members', 'Manage Team Members', 'Add and remove team members', 'teams', 'management', 'team', 'manage', 'team', 'medium', 'medium'),

    -- API & Integration
    (NULL, 'api.access', 'API Access', 'Access to API endpoints', 'api', 'integration', 'api', 'access', 'organization', 'medium', 'medium'),
    (NULL, 'api.manage.keys', 'Manage API Keys', 'Create and manage API keys', 'api', 'integration', 'api_key', 'manage', 'individual', 'high', 'medium'),

    -- Audit & Compliance
    (NULL, 'audit.view.logs', 'View Audit Logs', 'View system audit logs', 'audit', 'compliance', 'audit_log', 'read', 'organization', 'high', 'medium'),
    (NULL, 'audit.export.logs', 'Export Audit Logs', 'Export audit logs for compliance', 'audit', 'compliance', 'audit_log', 'export', 'organization', 'high', 'high')
ON CONFLICT (organization_id, permission_key) DO NOTHING;

-- System role templates (organization_id = NULL, is_system_template = TRUE)
INSERT INTO role_templates (name, display_name, description, category, template_type, is_system_template, role_config, permissions_config) VALUES
    ('super_admin_template', 'Super Administrator', 'Platform super administrator with full system access', 'executive', 'standard', TRUE,
     '{"role_type": "system", "role_category": "executive", "requires_mfa": true, "is_exclusive": true}',
     '["system.admin.full", "organizations.manage", "system.settings.manage"]'),

    ('org_admin_template', 'Organization Administrator', 'Organization administrator with full org access', 'executive', 'standard', TRUE,
     '{"role_type": "predefined", "role_category": "executive", "requires_mfa": true}',
     '["organization.settings.manage", "organization.billing.manage", "users.create", "users.view.all", "users.edit.profile", "users.delete", "users.manage.roles", "projects.view.all", "analytics.view.organization", "audit.view.logs"]'),

    ('project_manager_template', 'Project Manager', 'Manages projects and teams', 'management', 'standard', TRUE,
     '{"role_type": "predefined", "role_category": "management"}',
     '["projects.create", "projects.view.all", "projects.edit", "projects.manage.members", "tasks.create", "tasks.view.all", "tasks.edit", "tasks.assign", "teams.create", "teams.manage.members", "analytics.view.projects"]'),

    ('team_lead_template', 'Team Lead', 'Leads development teams and manages tasks', 'management', 'standard', TRUE,
     '{"role_type": "predefined", "role_category": "management"}',
     '["projects.view.assigned", "projects.edit", "projects.manage.members", "tasks.create", "tasks.view.all", "tasks.edit", "tasks.assign", "teams.manage.members", "analytics.view.projects"]'),

    ('developer_template', 'Developer', 'Software developer with project access', 'operational', 'standard', TRUE,
     '{"role_type": "predefined", "role_category": "operational"}',
     '["projects.view.assigned", "tasks.create", "tasks.view.all", "tasks.edit", "tasks.view.assigned", "api.access"]'),

    ('viewer_template', 'Viewer', 'Read-only access to assigned projects', 'collaborative', 'standard', TRUE,
     '{"role_type": "predefined", "role_category": "collaborative"}',
     '["projects.view.assigned", "tasks.view.assigned"]')
ON CONFLICT (name) DO NOTHING;

-- =====================================================
-- RBAC HELPER VIEWS
-- =====================================================

-- View: User Effective Permissions Summary
CREATE OR REPLACE VIEW v_user_effective_permissions AS
WITH role_perms AS (
    -- Permissions from roles
    SELECT DISTINCT
        ur.organization_id,
        ur.user_id,
        rp.permission_id,
        p.permission_key,
        p.display_name,
        p.module,
        p.category,
        p.resource_type,
        p.action_type,
        p.scope_level,
        'role' as source_type,
        r.display_name as source_name,
        ur.context_type,
        ur.context_id,
        rp.grant_type,
        rp.conditions,
        ur.effective_from,
        ur.effective_until
    FROM user_roles ur
    JOIN roles r ON ur.role_id = r.id AND r.deleted_at IS NULL
    JOIN role_permissions rp ON r.id = rp.role_id AND rp.revoked_at IS NULL
    JOIN permissions p ON rp.permission_id = p.id
    WHERE ur.status = 'active'
      AND ur.revoked_at IS NULL
      AND r.is_active = TRUE
      AND p.is_active = TRUE
      AND (ur.effective_until IS NULL OR ur.effective_until > CURRENT_TIMESTAMP)
),
direct_perms AS (
    -- Direct permission assignments
    SELECT DISTINCT
        up.organization_id,
        up.user_id,
        up.permission_id,
        p.permission_key,
        p.display_name,
        p.module,
        p.category,
        p.resource_type,
        p.action_type,
        p.scope_level,
        'direct' as source_type,
        'Direct Assignment' as source_name,
        up.resource_type as context_type,
        NULL::UUID as context_id,
        up.permission_type as grant_type,
        up.conditions,
        up.effective_from,
        up.effective_until
    FROM user_permissions up
    JOIN permissions p ON up.permission_id = p.id
    WHERE up.revoked_at IS NULL
      AND p.is_active = TRUE
      AND (up.effective_until IS NULL OR up.effective_until > CURRENT_TIMESTAMP)
)
-- Union all permission sources
SELECT * FROM role_perms
UNION ALL
SELECT * FROM direct_perms;

-- View: Role Hierarchy with Permissions Count
CREATE OR REPLACE VIEW v_role_hierarchy AS
WITH RECURSIVE role_tree AS (
    -- Root roles
    SELECT
        r.id, r.organization_id, r.name, r.display_name, r.parent_role_id, r.role_level,
        r.hierarchy_path, r.full_path, r.role_type, r.role_category,
        r.current_assignees, r.max_assignees, r.is_active,
        ARRAY[r.id] as path_ids,
        ARRAY[r.name]::VARCHAR[] as path_names
    FROM roles r
    WHERE r.parent_role_id IS NULL AND r.deleted_at IS NULL

    UNION ALL

    -- Child roles
    SELECT
        r.id, r.organization_id, r.name, r.display_name, r.parent_role_id, r.role_level,
        r.hierarchy_path, r.full_path, r.role_type, r.role_category,
        r.current_assignees, r.max_assignees, r.is_active,
        rt.path_ids || r.id,
        rt.path_names || r.name
    FROM roles r
    JOIN role_tree rt ON r.parent_role_id = rt.id
    WHERE r.deleted_at IS NULL
)
SELECT
    rt.*,
    array_length(rt.path_ids, 1) - 1 as depth,
    (SELECT COUNT(*) FROM roles WHERE parent_role_id = rt.id AND deleted_at IS NULL) as child_count,
    (SELECT COUNT(*) FROM role_permissions WHERE role_id = rt.id AND revoked_at IS NULL) as permissions_count,
    (SELECT COUNT(*) FROM user_roles WHERE role_id = rt.id AND status = 'active') as active_assignments
FROM role_tree rt;

-- View: User Role Summary
CREATE OR REPLACE VIEW v_user_role_summary AS
SELECT
    ur.organization_id,
    ur.user_id,
    u.first_name,
    u.last_name,
    u.email,
    u.status as user_status,
    COUNT(ur.role_id) as total_roles,
    COUNT(CASE WHEN ur.is_primary_role THEN 1 END) as primary_roles,
    COUNT(CASE WHEN ur.assignment_type = 'temporary' THEN 1 END) as temporary_roles,
    COUNT(CASE WHEN ur.is_emergency_access THEN 1 END) as emergency_roles,
    MIN(ur.effective_from) as first_role_assigned,
    MAX(ur.effective_until) as latest_role_expires,
    ARRAY_AGG(DISTINCT r.display_name ORDER BY r.display_name) as role_names,
    ARRAY_AGG(DISTINCT ur.context_type ORDER BY ur.context_type) FILTER (WHERE ur.context_type IS NOT NULL) as contexts,
    SUM(ur.monthly_cost) as total_monthly_cost
FROM user_roles ur
JOIN users u ON ur.user_id = u.id AND u.deleted_at IS NULL
JOIN roles r ON ur.role_id = r.id AND r.deleted_at IS NULL
WHERE ur.status = 'active' AND ur.revoked_at IS NULL
GROUP BY ur.organization_id, ur.user_id, u.first_name, u.last_name, u.email, u.status;

-- =====================================================
-- RBAC STORED PROCEDURES
-- =====================================================

-- Function: Assign Role to User with Validation
CREATE OR REPLACE FUNCTION assign_user_role(
    p_user_id UUID,
    p_role_id UUID,
    p_context_type VARCHAR DEFAULT NULL,
    p_context_id UUID DEFAULT NULL,
    p_assigned_by_user_id UUID DEFAULT NULL,
    p_assignment_reason TEXT DEFAULT NULL,
    p_effective_until TIMESTAMP WITH TIME ZONE DEFAULT NULL,
    p_is_primary BOOLEAN DEFAULT FALSE
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_organization_id UUID;
    v_assignment_id UUID;
    v_requires_approval BOOLEAN;
    v_max_assignees INTEGER;
    v_current_assignees INTEGER;
    v_role_cost DECIMAL(10,2);
BEGIN
    -- Get organization_id and role properties
    SELECT u.organization_id, r.requires_approval, r.max_assignees, r.current_assignees, r.cost_per_month
    INTO v_organization_id, v_requires_approval, v_max_assignees, v_current_assignees, v_role_cost
    FROM users u, roles r
    WHERE u.id = p_user_id AND r.id = p_role_id
      AND u.organization_id = r.organization_id
      AND u.deleted_at IS NULL AND r.deleted_at IS NULL;

    IF v_organization_id IS NULL THEN
        RAISE EXCEPTION 'User and role must be in the same organization and both must exist';
    END IF;

    -- Check assignee limits
    IF v_max_assignees IS NOT NULL AND v_current_assignees >= v_max_assignees THEN
        RAISE EXCEPTION 'Maximum assignees limit exceeded for this role';
    END IF;

    -- Check for existing assignment
    IF EXISTS (
        SELECT 1 FROM user_roles
        WHERE user_id = p_user_id AND role_id = p_role_id
          AND context_type = p_context_type AND context_id = p_context_id
          AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'User already has this role in the specified context';
    END IF;

    -- Insert role assignment
    INSERT INTO user_roles (
        organization_id, user_id, role_id, context_type, context_id,
        assigned_by_user_id, assignment_reason, effective_until,
        approval_status, requires_approval, is_primary_role, monthly_cost
    ) VALUES (
        v_organization_id, p_user_id, p_role_id, p_context_type, p_context_id,
        p_assigned_by_user_id, p_assignment_reason, p_effective_until,
        CASE WHEN v_requires_approval THEN 'pending' ELSE 'approved' END,
        v_requires_approval, p_is_primary, v_role_cost
    ) RETURNING id INTO v_assignment_id;

    RETURN v_assignment_id;
END;
$$;

-- Function: Create Role with Permissions
CREATE OR REPLACE FUNCTION create_role_with_permissions(
    p_organization_id UUID,
    p_role_name VARCHAR,
    p_display_name VARCHAR,
    p_description TEXT,
    p_parent_role_id UUID DEFAULT NULL,
    p_permission_keys VARCHAR[] DEFAULT NULL,
    p_created_by_user_id UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_role_id UUID;
    v_permission_id UUID;
    v_permission_key VARCHAR;
BEGIN
    -- Create the role
    INSERT INTO roles (
        organization_id, name, display_name, description, parent_role_id, created_by_user_id
    ) VALUES (
        p_organization_id, p_role_name, p_display_name, p_description, p_parent_role_id, p_created_by_user_id
    ) RETURNING id INTO v_role_id;

    -- Assign permissions if provided
    IF p_permission_keys IS NOT NULL THEN
        FOREACH v_permission_key IN ARRAY p_permission_keys
        LOOP
            -- Get permission ID
            SELECT id INTO v_permission_id
            FROM permissions
            WHERE permission_key = v_permission_key
              AND (organization_id = p_organization_id OR organization_id IS NULL);

            IF v_permission_id IS NOT NULL THEN
                INSERT INTO role_permissions (organization_id, role_id, permission_id, created_by_user_id)
                VALUES (p_organization_id, v_role_id, v_permission_id, p_created_by_user_id);
            END IF;
        END LOOP;
    END IF;

    RETURN v_role_id;
END;
$$;

-- Function: Bulk Role Assignment
CREATE OR REPLACE FUNCTION bulk_assign_roles(
    p_user_ids UUID[],
    p_role_id UUID,
    p_assigned_by_user_id UUID,
    p_assignment_reason TEXT DEFAULT 'Bulk assignment'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_user_id UUID;
    v_success_count INTEGER := 0;
    v_error_count INTEGER := 0;
    v_errors JSONB := '[]'::JSONB;
    v_assignment_id UUID;
BEGIN
    FOREACH v_user_id IN ARRAY p_user_ids
    LOOP
        BEGIN
            SELECT assign_user_role(v_user_id, p_role_id, NULL, NULL, p_assigned_by_user_id, p_assignment_reason)
            INTO v_assignment_id;
            v_success_count := v_success_count + 1;
        EXCEPTION WHEN OTHERS THEN
            v_error_count := v_error_count + 1;
            v_errors := v_errors || jsonb_build_object(
                'user_id', v_user_id,
                'error', SQLERRM
            );
        END;
    END LOOP;

    RETURN jsonb_build_object(
        'success_count', v_success_count,
        'error_count', v_error_count,
        'errors', v_errors
    );
END;
$$;

-- =====================================================
-- ADDITIONAL RBAC UTILITY FUNCTIONS
-- =====================================================

-- Function: Revoke User Role
CREATE OR REPLACE FUNCTION revoke_user_role(
    p_user_role_id UUID,
    p_revoked_by_user_id UUID,
    p_revocation_reason TEXT DEFAULT 'Manual revocation'
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_role_id UUID;
BEGIN
    -- Get role_id for updating assignee count
    SELECT role_id INTO v_role_id FROM user_roles WHERE id = p_user_role_id;

    IF v_role_id IS NULL THEN
        RAISE EXCEPTION 'User role assignment not found';
    END IF;

    -- Revoke the role assignment
    UPDATE user_roles
    SET
        status = 'revoked',
        revoked_at = CURRENT_TIMESTAMP,
        revoked_by_user_id = p_revoked_by_user_id,
        revocation_reason = p_revocation_reason
    WHERE id = p_user_role_id
      AND status = 'active';

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    RETURN TRUE;
END;
$$;

-- Function: Grant Direct Permission to User
CREATE OR REPLACE FUNCTION grant_user_permission(
    p_user_id UUID,
    p_permission_key VARCHAR,
    p_granted_by_user_id UUID,
    p_reason TEXT,
    p_resource_type VARCHAR DEFAULT NULL,
    p_resource_ids UUID[] DEFAULT NULL,
    p_effective_until TIMESTAMP WITH TIME ZONE DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_organization_id UUID;
    v_permission_id UUID;
    v_assignment_id UUID;
BEGIN
    -- Get user's organization
    SELECT organization_id INTO v_organization_id FROM users WHERE id = p_user_id;

    IF v_organization_id IS NULL THEN
        RAISE EXCEPTION 'User not found';
    END IF;

    -- Get permission ID
    SELECT id INTO v_permission_id
    FROM permissions
    WHERE permission_key = p_permission_key
      AND (organization_id = v_organization_id OR organization_id IS NULL);

    IF v_permission_id IS NULL THEN
        RAISE EXCEPTION 'Permission not found: %', p_permission_key;
    END IF;

    -- Check if permission already exists (for simple case without resource IDs)
    IF p_resource_ids IS NULL AND EXISTS (
        SELECT 1 FROM user_permissions
        WHERE user_id = p_user_id
          AND permission_id = v_permission_id
          AND resource_type = p_resource_type
          AND resource_ids IS NULL
          AND revoked_at IS NULL
    ) THEN
        RAISE EXCEPTION 'User already has this permission';
    END IF;

    -- Grant the permission
    INSERT INTO user_permissions (
        organization_id, user_id, permission_id, resource_type, resource_ids,
        created_by_user_id, reason, effective_until
    ) VALUES (
        v_organization_id, p_user_id, v_permission_id, p_resource_type, p_resource_ids,
        p_granted_by_user_id, p_reason, p_effective_until
    ) RETURNING id INTO v_assignment_id;

    RETURN v_assignment_id;
END;
$$;

-- Function: Revoke Direct Permission from User
CREATE OR REPLACE FUNCTION revoke_user_permission(
    p_user_permission_id UUID,
    p_revoked_by_user_id UUID,
    p_revocation_reason TEXT DEFAULT 'Manual revocation'
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    UPDATE user_permissions
    SET
        revoked_at = CURRENT_TIMESTAMP,
        revoked_by_user_id = p_revoked_by_user_id,
        revocation_reason = p_revocation_reason
    WHERE id = p_user_permission_id
      AND revoked_at IS NULL;

    RETURN FOUND;
END;
$$;

-- Function: Get Role Hierarchy (with all descendants)
CREATE OR REPLACE FUNCTION get_role_descendants(p_role_id UUID)
RETURNS TABLE (
    role_id UUID,
    role_name VARCHAR,
    display_name VARCHAR,
    level INTEGER,
    path VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    WITH RECURSIVE role_descendants AS (
        -- Start with the given role
        SELECT
            r.id as role_id,
            r.name as role_name,
            r.display_name,
            r.role_level as level,
            r.full_path as path
        FROM roles r
        WHERE r.id = p_role_id AND r.deleted_at IS NULL

        UNION ALL

        -- Get all descendants
        SELECT
            r.id as role_id,
            r.name as role_name,
            r.display_name,
            r.role_level as level,
            r.full_path as path
        FROM roles r
        JOIN role_descendants rd ON r.parent_role_id = rd.role_id
        WHERE r.deleted_at IS NULL
    )
    SELECT * FROM role_descendants
    ORDER BY level, role_name;
END;
$$;

-- Function: Clone Role with Permissions
CREATE OR REPLACE FUNCTION clone_role(
    p_source_role_id UUID,
    p_new_role_name VARCHAR,
    p_new_display_name VARCHAR,
    p_target_organization_id UUID,
    p_created_by_user_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_new_role_id UUID;
    v_source_role RECORD;
    v_permission RECORD;
BEGIN
    -- Get source role details
    SELECT * INTO v_source_role FROM roles WHERE id = p_source_role_id;

    IF v_source_role.id IS NULL THEN
        RAISE EXCEPTION 'Source role not found';
    END IF;

    -- Create new role with same properties
    INSERT INTO roles (
        organization_id, name, display_name, description, color, icon,
        role_type, role_category, max_assignees, is_exclusive, requires_approval,
        inherit_permissions, override_parent_permissions, inherit_context,
        allow_temporary_assignment, max_assignment_duration_days,
        can_delegate, can_receive_delegation, delegation_requires_approval,
        requires_mfa, cost_per_month, billing_category,
        custom_properties, metadata, tags, created_by_user_id
    ) VALUES (
        p_target_organization_id, p_new_role_name, p_new_display_name, v_source_role.description,
        v_source_role.color, v_source_role.icon, 'custom', v_source_role.role_category,
        v_source_role.max_assignees, v_source_role.is_exclusive, v_source_role.requires_approval,
        v_source_role.inherit_permissions, v_source_role.override_parent_permissions, v_source_role.inherit_context,
        v_source_role.allow_temporary_assignment, v_source_role.max_assignment_duration_days,
        v_source_role.can_delegate, v_source_role.can_receive_delegation, v_source_role.delegation_requires_approval,
        v_source_role.requires_mfa, v_source_role.cost_per_month, v_source_role.billing_category,
        v_source_role.custom_properties, v_source_role.metadata, v_source_role.tags, p_created_by_user_id
    ) RETURNING id INTO v_new_role_id;

    -- Copy all permissions from source role
    FOR v_permission IN
        SELECT rp.permission_id, rp.grant_type, rp.resource_constraints, rp.context_constraints,
               rp.field_constraints, rp.conditions, rp.time_restrictions, rp.location_restrictions,
               rp.is_delegatable, rp.requires_approval_for_delegation, rp.requires_approval,
               rp.metadata, rp.notes, rp.tags
        FROM role_permissions rp
        WHERE rp.role_id = p_source_role_id AND rp.revoked_at IS NULL
    LOOP
        INSERT INTO role_permissions (
            organization_id, role_id, permission_id, grant_type, resource_constraints,
            context_constraints, field_constraints, conditions, time_restrictions,
            location_restrictions, is_delegatable, requires_approval_for_delegation,
            requires_approval, metadata, notes, tags, created_by_user_id
        ) VALUES (
            p_target_organization_id, v_new_role_id, v_permission.permission_id, v_permission.grant_type,
            v_permission.resource_constraints, v_permission.context_constraints, v_permission.field_constraints,
            v_permission.conditions, v_permission.time_restrictions, v_permission.location_restrictions,
            v_permission.is_delegatable, v_permission.requires_approval_for_delegation, v_permission.requires_approval,
            v_permission.metadata, v_permission.notes, v_permission.tags, p_created_by_user_id
        );
    END LOOP;

    RETURN v_new_role_id;
END;
$$;

-- =====================================================
-- COMMENTS FOR DOCUMENTATION
-- =====================================================

-- Table comments
COMMENT ON TABLE permissions IS 'Fine-grained permission definitions with business impact and risk classification';
COMMENT ON TABLE roles IS 'Hierarchical role definitions with inheritance, delegation, and cost tracking';
COMMENT ON TABLE role_permissions IS 'Role-permission mapping with context restrictions and inheritance properties';
COMMENT ON TABLE user_roles IS 'Multi-role user assignments with context, time restrictions, and approval workflows';
COMMENT ON TABLE user_permissions IS 'Direct permission assignments bypassing role hierarchy';
COMMENT ON TABLE role_templates IS 'Predefined role templates for quick setup and industry-specific configurations';

-- Key column comments
COMMENT ON COLUMN permissions.permission_key IS 'Unique permission identifier in format module.action.scope (e.g., projects.create.organization)';
COMMENT ON COLUMN roles.hierarchy_path IS 'Materialized path using ltree for efficient hierarchy queries';
COMMENT ON COLUMN user_roles.context_type IS 'Context type for role assignment: global, team, project, workspace';
COMMENT ON COLUMN user_roles.monthly_cost IS 'Monthly cost for this role assignment for billing purposes';
COMMENT ON COLUMN permissions.business_impact IS 'Business impact level: low, medium, high, critical';

-- Function comments
COMMENT ON FUNCTION assign_user_role IS 'Assigns a role to a user with validation and approval workflow support';
COMMENT ON FUNCTION create_role_with_permissions IS 'Creates a new role and assigns specified permissions in one transaction';
COMMENT ON FUNCTION bulk_assign_roles IS 'Assigns a role to multiple users with error handling and reporting';
COMMENT ON FUNCTION get_user_permissions IS 'Returns all effective permissions for a user from both roles and direct assignments';
COMMENT ON FUNCTION check_user_permission IS 'Checks if a user has a specific permission, considering denials';
COMMENT ON FUNCTION clone_role IS 'Creates a copy of an existing role with all its permissions';

-- =====================================================
-- END OF RBAC SCHEMA
-- =====================================================
