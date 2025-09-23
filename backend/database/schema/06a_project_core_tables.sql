-- =====================================================
-- NeoDesk Enterprise Platform - Project Core Tables
-- File: backend/database/schema/06a_project_core_tables.sql
-- Purpose: Core project tables, templates, and team management
-- Dependencies: 01_foundation.sql, 02_user_management.sql, 03_rbac.sql, 04_audit_system.sql
-- =====================================================

-- =====================================================
-- PROJECT TYPES & TEMPLATES
-- =====================================================

-- Project Templates - Reusable project configurations
CREATE TABLE IF NOT EXISTS project_templates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE, -- NULL for system templates

    -- Template Identity
    name VARCHAR(255) NOT NULL,
    display_name VARCHAR(255) NOT NULL,
    description TEXT,
    template_category VARCHAR(100) NOT NULL, -- 'software', 'marketing', 'operations', 'research', 'generic'
    
    -- Template Properties
    is_system_template BOOLEAN DEFAULT FALSE, -- System-provided templates
    is_public BOOLEAN DEFAULT FALSE, -- Available to other organizations
    usage_count INTEGER DEFAULT 0,
    rating DECIMAL(3,2) DEFAULT 0.00, -- User ratings 0.00-5.00
    
    -- Project Configuration
    default_settings JSONB DEFAULT '{}', -- Default project settings
    workflow_config JSONB DEFAULT '{}', -- Default workflow configuration
    field_config JSONB DEFAULT '{}', -- Custom fields configuration
    permission_config JSONB DEFAULT '{}', -- Default permission settings
    
    -- Lifecycle & Phases
    default_phases JSONB DEFAULT '[]', -- Array of default project phases
    default_milestones JSONB DEFAULT '[]', -- Default milestone templates
    
    -- Metadata
    tags TEXT[],
    metadata JSONB DEFAULT '{}',
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_template_category CHECK (template_category IN ('software', 'marketing', 'operations', 'research', 'generic')),
    CONSTRAINT check_rating_range CHECK (rating >= 0.00 AND rating <= 5.00),
    CONSTRAINT check_usage_count_positive CHECK (usage_count >= 0),

    -- Unique constraints
    UNIQUE(organization_id, name)
);

-- Indexes for project_templates
CREATE INDEX IF NOT EXISTS idx_project_templates_org ON project_templates(organization_id);
CREATE INDEX IF NOT EXISTS idx_project_templates_category ON project_templates(template_category);
CREATE INDEX IF NOT EXISTS idx_project_templates_system ON project_templates(is_system_template) WHERE is_system_template = TRUE;
CREATE INDEX IF NOT EXISTS idx_project_templates_public ON project_templates(is_public) WHERE is_public = TRUE;
CREATE INDEX IF NOT EXISTS idx_project_templates_tags ON project_templates USING GIN(tags);

-- =====================================================
-- TEAMS MANAGEMENT
-- =====================================================

-- Teams - Project teams and organizational units
CREATE TABLE IF NOT EXISTS teams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Team Identity
    name VARCHAR(255) NOT NULL,
    display_name VARCHAR(255) NOT NULL,
    description TEXT,
    team_code VARCHAR(50), -- Short team identifier (TEAM-DEV, TEAM-MKT)
    
    -- Team Hierarchy
    parent_team_id UUID REFERENCES teams(id) ON DELETE SET NULL,
    team_level INTEGER DEFAULT 0, -- 0=root, 1=child, etc.
    hierarchy_path LTREE, -- Materialized path for efficient queries
    
    -- Team Properties
    team_type VARCHAR(50) DEFAULT 'project', -- 'department', 'project', 'cross_functional', 'temporary'
    team_purpose VARCHAR(100), -- 'development', 'qa', 'design', 'marketing', 'sales'
    max_members INTEGER, -- Maximum team size
    current_members INTEGER DEFAULT 0,
    
    -- Team Lead & Management
    team_lead_user_id UUID REFERENCES users(id),
    team_managers UUID[], -- Array of manager user IDs
    
    -- Location & Scheduling
    primary_timezone VARCHAR(50) DEFAULT 'America/New_York',
    office_location VARCHAR(255),
    working_hours JSONB DEFAULT '{}', -- {"start": "09:00", "end": "17:00", "timezone": "EST"}
    meeting_schedule JSONB DEFAULT '{}', -- Regular meeting schedules
    
    -- Communication
    slack_channel VARCHAR(100),
    teams_channel VARCHAR(100),
    email_alias VARCHAR(255),
    
    -- Performance & Metrics
    performance_metrics JSONB DEFAULT '{}', -- Team KPIs and metrics
    budget_allocated DECIMAL(15,2) DEFAULT 0.00,
    budget_currency VARCHAR(3) DEFAULT 'USD',
    cost_center VARCHAR(100),
    
    -- Status & Lifecycle
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'inactive', 'archived', 'disbanded'
    formation_date DATE DEFAULT CURRENT_DATE,
    dissolution_date DATE,
    
    -- Settings & Preferences
    team_settings JSONB DEFAULT '{}',
    notification_preferences JSONB DEFAULT '{}',
    
    -- Metadata
    tags TEXT[],
    metadata JSONB DEFAULT '{}',
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_team_type CHECK (team_type IN ('department', 'project', 'cross_functional', 'temporary')),
    CONSTRAINT check_team_status CHECK (status IN ('active', 'inactive', 'archived', 'disbanded')),
    CONSTRAINT check_team_level_positive CHECK (team_level >= 0),
    CONSTRAINT check_max_members_positive CHECK (max_members IS NULL OR max_members > 0),
    CONSTRAINT check_current_members_positive CHECK (current_members >= 0),
    CONSTRAINT check_budget_positive CHECK (budget_allocated >= 0),
    CONSTRAINT check_dissolution_after_formation CHECK (dissolution_date IS NULL OR dissolution_date >= formation_date),

    -- Unique constraints
    UNIQUE(organization_id, name),
    UNIQUE(organization_id, team_code)
);

-- Indexes for teams
CREATE INDEX IF NOT EXISTS idx_teams_org ON teams(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_teams_parent ON teams(parent_team_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_teams_hierarchy ON teams USING GIST(hierarchy_path) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_teams_lead ON teams(team_lead_user_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_teams_status ON teams(status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_teams_type ON teams(team_type) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_teams_tags ON teams USING GIN(tags) WHERE deleted_at IS NULL;

-- =====================================================
-- TEAM MEMBERSHIP
-- =====================================================

-- Team Members - Team membership with roles and permissions
CREATE TABLE IF NOT EXISTS team_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Membership
    team_id UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,

    -- Role in Team
    team_role VARCHAR(100) NOT NULL DEFAULT 'member', -- 'lead', 'manager', 'member', 'contributor', 'observer'
    role_description TEXT,
    responsibilities TEXT[],
    
    -- Membership Properties
    membership_type VARCHAR(20) DEFAULT 'permanent', -- 'permanent', 'temporary', 'contractor', 'consultant'
    commitment_level VARCHAR(20) DEFAULT 'full_time', -- 'full_time', 'part_time', 'as_needed'
    allocation_percentage INTEGER DEFAULT 100, -- Percentage of time allocated to this team
    
    -- Dates & Duration
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    effective_from DATE DEFAULT CURRENT_DATE,
    effective_until DATE, -- NULL for permanent membership
    
    -- Permissions & Access
    can_invite_members BOOLEAN DEFAULT FALSE,
    can_manage_projects BOOLEAN DEFAULT FALSE,
    can_approve_time BOOLEAN DEFAULT FALSE,
    can_view_budget BOOLEAN DEFAULT FALSE,
    
    -- Performance & Billing
    hourly_rate DECIMAL(10,2), -- For contractors/consultants
    performance_rating DECIMAL(3,2), -- 0.00-5.00 rating
    last_performance_review DATE,
    billable_to_client BOOLEAN DEFAULT FALSE,
    
    -- Status & Activity
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'inactive', 'on_leave', 'removed'
    last_activity_at TIMESTAMP WITH TIME ZONE,
    
    -- Notifications
    notification_preferences JSONB DEFAULT '{}',
    
    -- Metadata
    metadata JSONB DEFAULT '{}',
    notes TEXT, -- Administrative notes
    
    -- Audit Fields
    added_by_user_id UUID NOT NULL REFERENCES users(id),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    removed_at TIMESTAMP WITH TIME ZONE,
    removed_by_user_id UUID REFERENCES users(id),
    removal_reason TEXT,

    -- Constraints
    CONSTRAINT check_team_role CHECK (team_role IN ('lead', 'manager', 'member', 'contributor', 'observer')),
    CONSTRAINT check_membership_type CHECK (membership_type IN ('permanent', 'temporary', 'contractor', 'consultant')),
    CONSTRAINT check_commitment_level CHECK (commitment_level IN ('full_time', 'part_time', 'as_needed')),
    CONSTRAINT check_allocation_percentage CHECK (allocation_percentage > 0 AND allocation_percentage <= 100),
    CONSTRAINT check_status_tm CHECK (status IN ('active', 'inactive', 'on_leave', 'removed')),
    CONSTRAINT check_effective_dates CHECK (effective_until IS NULL OR effective_until >= effective_from),
    CONSTRAINT check_hourly_rate_positive CHECK (hourly_rate IS NULL OR hourly_rate >= 0),
    CONSTRAINT check_performance_rating_range CHECK (performance_rating IS NULL OR (performance_rating >= 0.00 AND performance_rating <= 5.00)),

    -- Unique constraints
    UNIQUE(organization_id, team_id, user_id)
);

-- Indexes for team_members
CREATE INDEX IF NOT EXISTS idx_team_members_team ON team_members(team_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_team_members_user ON team_members(user_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_team_members_role ON team_members(team_role) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_team_members_effective ON team_members(effective_from, effective_until);

-- =====================================================
-- PROJECTS
-- =====================================================

-- Projects - Core project management
CREATE TABLE IF NOT EXISTS projects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Project Identity
    name VARCHAR(255) NOT NULL,
    display_name VARCHAR(255) NOT NULL,
    description TEXT,
    project_key VARCHAR(20) NOT NULL, -- Unique short identifier (PROJ, DEV, MKT)
    project_code VARCHAR(50), -- Extended code with versioning
    
    -- Project Classification
    project_type VARCHAR(50) NOT NULL DEFAULT 'software', -- 'software', 'marketing', 'research', 'operations', 'infrastructure'
    project_category VARCHAR(100), -- 'web_development', 'mobile_app', 'data_migration', 'campaign'
    methodology VARCHAR(50) DEFAULT 'agile', -- 'agile', 'waterfall', 'kanban', 'scrum', 'hybrid'
    
    -- Hierarchy & Relationships
    parent_project_id UUID REFERENCES projects(id) ON DELETE SET NULL,
    project_level INTEGER DEFAULT 0, -- 0=root, 1=subproject
    hierarchy_path LTREE,
    portfolio_id UUID, -- Reference to portfolio (future feature)
    
    -- Project Team & Ownership
    project_manager_user_id UUID REFERENCES users(id),
    project_owner_user_id UUID REFERENCES users(id), -- Business owner
    tech_lead_user_id UUID REFERENCES users(id),
    primary_team_id UUID REFERENCES teams(id),
    assigned_teams UUID[], -- Array of team IDs assigned to project
    
    -- Timeline & Scheduling
    planned_start_date DATE,
    planned_end_date DATE,
    actual_start_date DATE,
    actual_end_date DATE,
    baseline_start_date DATE, -- Original planned dates for variance tracking
    baseline_end_date DATE,
    
    -- Status & Health
    status VARCHAR(20) DEFAULT 'planning', -- 'planning', 'active', 'on_hold', 'cancelled', 'completed', 'archived'
    health_status VARCHAR(20) DEFAULT 'green', -- 'green', 'yellow', 'red', 'unknown'
    completion_percentage INTEGER DEFAULT 0, -- 0-100
    
    -- Priority & Impact
    priority VARCHAR(20) DEFAULT 'medium', -- 'critical', 'high', 'medium', 'low'
    business_priority INTEGER DEFAULT 50, -- 1-100 business priority score
    strategic_alignment VARCHAR(100), -- Which business strategy this supports
    
    -- Budget & Resources
    budget_allocated DECIMAL(15,2) DEFAULT 0.00,
    budget_spent DECIMAL(15,2) DEFAULT 0.00,
    budget_currency VARCHAR(3) DEFAULT 'USD',
    cost_center VARCHAR(100),
    billing_type VARCHAR(20) DEFAULT 'internal', -- 'internal', 'billable', 'fixed_price', 'time_and_materials'
    client_id UUID, -- Reference to client/customer
    
    -- Effort & Capacity
    estimated_effort_hours DECIMAL(10,2) DEFAULT 0.00,
    actual_effort_hours DECIMAL(10,2) DEFAULT 0.00,
    story_points_estimated INTEGER DEFAULT 0,
    story_points_completed INTEGER DEFAULT 0,
    
    -- Risk & Quality
    risk_level VARCHAR(20) DEFAULT 'medium', -- 'low', 'medium', 'high', 'critical'
    quality_gate_status VARCHAR(20) DEFAULT 'not_started', -- 'not_started', 'in_progress', 'passed', 'failed'
    blockers_count INTEGER DEFAULT 0,
    
    -- Visibility & Access
    visibility VARCHAR(20) DEFAULT 'team', -- 'public', 'organization', 'team', 'private'
    is_billable BOOLEAN DEFAULT FALSE,
    is_template BOOLEAN DEFAULT FALSE,
    is_archived BOOLEAN DEFAULT FALSE,
    
    -- Client & Stakeholder Information
    client_contact_info JSONB DEFAULT '{}',
    stakeholders JSONB DEFAULT '[]', -- Array of stakeholder objects
    external_references JSONB DEFAULT '{}', -- External system references
    
    -- Project Configuration
    workflow_config JSONB DEFAULT '{}', -- Custom workflow settings
    notification_config JSONB DEFAULT '{}', -- Project notification settings
    integration_config JSONB DEFAULT '{}', -- Third-party integrations
    custom_fields JSONB DEFAULT '{}', -- Organization-specific fields
    
    -- Communication
    slack_channel VARCHAR(100),
    teams_channel VARCHAR(100),
    confluence_space VARCHAR(100),
    repository_url VARCHAR(500),
    documentation_url VARCHAR(500),
    
    -- Compliance & Governance
    compliance_requirements TEXT[],
    approval_required BOOLEAN DEFAULT FALSE,
    approved_by_user_id UUID REFERENCES users(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    
    -- Automation
    auto_close_completed_tasks BOOLEAN DEFAULT FALSE,
    auto_assign_tasks BOOLEAN DEFAULT FALSE,
    time_tracking_required BOOLEAN DEFAULT FALSE,
    
    -- Metadata
    tags TEXT[],
    metadata JSONB DEFAULT '{}',
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_project_type CHECK (project_type IN ('software', 'marketing', 'research', 'operations', 'infrastructure')),
    CONSTRAINT check_methodology CHECK (methodology IN ('agile', 'waterfall', 'kanban', 'scrum', 'hybrid')),
    CONSTRAINT check_status CHECK (status IN ('planning', 'active', 'on_hold', 'cancelled', 'completed', 'archived')),
    CONSTRAINT check_health_status CHECK (health_status IN ('green', 'yellow', 'red', 'unknown')),
    CONSTRAINT check_priority CHECK (priority IN ('critical', 'high', 'medium', 'low')),
    CONSTRAINT check_risk_level CHECK (risk_level IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT check_visibility CHECK (visibility IN ('public', 'organization', 'team', 'private')),
    CONSTRAINT check_billing_type CHECK (billing_type IN ('internal', 'billable', 'fixed_price', 'time_and_materials')),
    CONSTRAINT check_quality_gate_status CHECK (quality_gate_status IN ('not_started', 'in_progress', 'passed', 'failed')),
    CONSTRAINT check_completion_percentage CHECK (completion_percentage >= 0 AND completion_percentage <= 100),
    CONSTRAINT check_business_priority CHECK (business_priority >= 1 AND business_priority <= 100),
    CONSTRAINT check_budget_positive CHECK (budget_allocated >= 0 AND budget_spent >= 0),
    CONSTRAINT check_effort_positive CHECK (estimated_effort_hours >= 0 AND actual_effort_hours >= 0),
    CONSTRAINT check_story_points_positive CHECK (story_points_estimated >= 0 AND story_points_completed >= 0),
    CONSTRAINT check_blockers_positive CHECK (blockers_count >= 0),
    CONSTRAINT check_project_level_positive CHECK (project_level >= 0),
    CONSTRAINT check_planned_dates CHECK (planned_end_date IS NULL OR planned_start_date IS NULL OR planned_end_date >= planned_start_date),
    CONSTRAINT check_actual_dates CHECK (actual_end_date IS NULL OR actual_start_date IS NULL OR actual_end_date >= actual_start_date),

    -- Unique constraints
    UNIQUE(organization_id, project_key),
    UNIQUE(organization_id, name)
);

-- Indexes for projects
CREATE INDEX IF NOT EXISTS idx_projects_org ON projects(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_key ON projects(project_key) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_status ON projects(status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_manager ON projects(project_manager_user_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_owner ON projects(project_owner_user_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_team ON projects(primary_team_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_parent ON projects(parent_project_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_hierarchy ON projects USING GIST(hierarchy_path) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_priority ON projects(priority, business_priority) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_health ON projects(health_status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_dates ON projects(planned_start_date, planned_end_date) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_tags ON projects USING GIN(tags) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_assigned_teams ON projects USING GIN(assigned_teams) WHERE deleted_at IS NULL;

-- =====================================================
-- PROJECT MEMBERS
-- =====================================================

-- Project Members - Project team assignments with roles
CREATE TABLE IF NOT EXISTS project_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Assignment
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,

    -- Role & Responsibilities
    project_role VARCHAR(100) NOT NULL DEFAULT 'team_member', -- 'project_manager', 'tech_lead', 'developer', 'designer', 'qa', 'stakeholder', 'observer'
    role_description TEXT,
    responsibilities TEXT[],
    permissions JSONB DEFAULT '{}', -- Project-specific permissions
    
    -- Assignment Details
    assignment_type VARCHAR(20) DEFAULT 'permanent', -- 'permanent', 'temporary', 'consultant', 'stakeholder'
    allocation_percentage INTEGER DEFAULT 100, -- Percentage of time allocated
    hourly_rate DECIMAL(10,2), -- For billing purposes
    
    -- Timeline
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    assignment_start_date DATE DEFAULT CURRENT_DATE,
    assignment_end_date DATE, -- NULL for permanent assignments
    
    -- Access & Permissions
    can_create_tasks BOOLEAN DEFAULT TRUE,
    can_edit_tasks BOOLEAN DEFAULT TRUE,
    can_delete_tasks BOOLEAN DEFAULT FALSE,
    can_manage_sprints BOOLEAN DEFAULT FALSE,
    can_invite_members BOOLEAN DEFAULT FALSE,
    can_view_budget BOOLEAN DEFAULT FALSE,
    can_log_time BOOLEAN DEFAULT TRUE,
    
    -- Status & Activity
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'inactive', 'completed', 'removed'
    last_activity_at TIMESTAMP WITH TIME ZONE,
    
    -- Performance Tracking
    tasks_completed INTEGER DEFAULT 0,
    story_points_completed INTEGER DEFAULT 0,
    total_time_logged_hours DECIMAL(10,2) DEFAULT 0.00,
    
    -- Notification Preferences
    notification_preferences JSONB DEFAULT '{}',
    
    -- Metadata
    metadata JSONB DEFAULT '{}',
    notes TEXT,
    
    -- Audit Fields
    assigned_by_user_id UUID NOT NULL REFERENCES users(id),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    removed_at TIMESTAMP WITH TIME ZONE,
    removed_by_user_id UUID REFERENCES users(id),
    removal_reason TEXT,

    -- Constraints
    CONSTRAINT check_project_role CHECK (project_role IN ('project_manager', 'tech_lead', 'developer', 'designer', 'qa', 'stakeholder', 'observer', 'team_member')),
    CONSTRAINT check_assignment_type_pm CHECK (assignment_type IN ('permanent', 'temporary', 'consultant', 'stakeholder')),
    CONSTRAINT check_allocation_percentage_pm CHECK (allocation_percentage > 0 AND allocation_percentage <= 100),
    CONSTRAINT check_status_pm CHECK (status IN ('active', 'inactive', 'completed', 'removed')),
    CONSTRAINT check_assignment_dates CHECK (assignment_end_date IS NULL OR assignment_end_date >= assignment_start_date),
    CONSTRAINT check_hourly_rate_positive_pm CHECK (hourly_rate IS NULL OR hourly_rate >= 0),
    CONSTRAINT check_performance_metrics_positive CHECK (
        tasks_completed >= 0 AND 
        story_points_completed >= 0 AND 
        total_time_logged_hours >= 0
    ),

    -- Unique constraints
    UNIQUE(organization_id, project_id, user_id)
);

-- Indexes for project_members
CREATE INDEX IF NOT EXISTS idx_project_members_project ON project_members(project_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_project_members_user ON project_members(user_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_project_members_role ON project_members(project_role) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_project_members_assignment_dates ON project_members(assignment_start_date, assignment_end_date);

-- =====================================================
-- ROW LEVEL SECURITY SETUP
-- =====================================================

-- Enable RLS on core project tables
ALTER TABLE project_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE project_members ENABLE ROW LEVEL SECURITY;

-- Create organization isolation policies
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'project_templates' AND policyname = 'org_isolation_project_templates') THEN
        CREATE POLICY org_isolation_project_templates ON project_templates
        FOR ALL USING (
            organization_id IS NULL OR
            organization_id = current_setting('app.current_organization_id', true)::UUID
        );
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'teams' AND policyname = 'org_isolation_teams') THEN
        CREATE POLICY org_isolation_teams ON teams
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'team_members' AND policyname = 'org_isolation_team_members') THEN
        CREATE POLICY org_isolation_team_members ON team_members
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'projects' AND policyname = 'org_isolation_projects') THEN
        CREATE POLICY org_isolation_projects ON projects
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'project_members' AND policyname = 'org_isolation_project_members') THEN
        CREATE POLICY org_isolation_project_members ON project_members
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

-- =====================================================
-- END OF PROJECT CORE TABLES
-- =====================================================