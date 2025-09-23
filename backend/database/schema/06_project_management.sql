-- =====================================================
-- NeoDesk Enterprise Platform - Project Management Schema
-- File: backend/database/schema/06_project_management.sql
-- Purpose: Comprehensive project management system with advanced features for enterprise teams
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
    team_code VARCHAR(50) UNIQUE, -- Short team identifier (TEAM-DEV, TEAM-MKT)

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
-- SPRINTS & ITERATIONS
-- =====================================================

-- Sprints - Agile sprint management
CREATE TABLE IF NOT EXISTS sprints (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Sprint Identity
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    sprint_number INTEGER NOT NULL, -- Sequential number within project
    goal TEXT, -- Sprint goal/objective

    -- Sprint Timeline
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    planned_capacity_hours DECIMAL(10,2) DEFAULT 0.00,

    -- Sprint Status
    status VARCHAR(20) DEFAULT 'planning', -- 'planning', 'active', 'completed', 'cancelled'
    completion_percentage INTEGER DEFAULT 0,

    -- Sprint Metrics
    story_points_committed INTEGER DEFAULT 0,
    story_points_completed INTEGER DEFAULT 0,
    tasks_committed INTEGER DEFAULT 0,
    tasks_completed INTEGER DEFAULT 0,

    -- Velocity & Capacity
    team_velocity DECIMAL(10,2) DEFAULT 0.00, -- Average story points per sprint
    available_capacity_hours DECIMAL(10,2) DEFAULT 0.00,
    actual_capacity_hours DECIMAL(10,2) DEFAULT 0.00,

    -- Sprint Health
    burndown_data JSONB DEFAULT '[]', -- Daily burndown chart data
    impediments_count INTEGER DEFAULT 0,
    scope_changes_count INTEGER DEFAULT 0,

    -- Sprint Events
    sprint_planning_date TIMESTAMP WITH TIME ZONE,
    daily_standup_time TIME DEFAULT '09:00:00',
    sprint_review_date TIMESTAMP WITH TIME ZONE,
    sprint_retrospective_date TIMESTAMP WITH TIME ZONE,

    -- Review & Retrospective
    demo_notes TEXT,
    retrospective_notes TEXT,
    lessons_learned TEXT[],
    action_items JSONB DEFAULT '[]',

    -- Metadata
    metadata JSONB DEFAULT '{}',
    tags TEXT[],

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_sprint_status CHECK (status IN ('planning', 'active', 'completed', 'cancelled')),
    CONSTRAINT check_sprint_dates CHECK (end_date > start_date),
    CONSTRAINT check_completion_percentage_sprint CHECK (completion_percentage >= 0 AND completion_percentage <= 100),
    CONSTRAINT check_story_points_positive CHECK (story_points_committed >= 0 AND story_points_completed >= 0 AND story_points_completed <= story_points_committed + 50), -- Allow some scope increase
    CONSTRAINT check_tasks_positive CHECK (tasks_committed >= 0 AND tasks_completed >= 0),
    CONSTRAINT check_capacity_positive CHECK (planned_capacity_hours >= 0 AND available_capacity_hours >= 0 AND actual_capacity_hours >= 0),
    CONSTRAINT check_impediments_positive CHECK (impediments_count >= 0),
    CONSTRAINT check_scope_changes_positive CHECK (scope_changes_count >= 0),
    CONSTRAINT check_velocity_positive CHECK (team_velocity >= 0),
    CONSTRAINT check_sprint_number_positive CHECK (sprint_number > 0),

    -- Unique constraints
    UNIQUE(organization_id, project_id, sprint_number),
    UNIQUE(organization_id, project_id, name)
);

-- Indexes for sprints
CREATE INDEX IF NOT EXISTS idx_sprints_project ON sprints(project_id);
CREATE INDEX IF NOT EXISTS idx_sprints_status ON sprints(status);
CREATE INDEX IF NOT EXISTS idx_sprints_dates ON sprints(start_date, end_date);
CREATE INDEX IF NOT EXISTS idx_sprints_number ON sprints(project_id, sprint_number);

-- =====================================================
-- TASKS & WORK ITEMS
-- =====================================================

-- Tasks - Core work items in projects
CREATE TABLE IF NOT EXISTS tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Task Identity
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    task_number INTEGER NOT NULL, -- Sequential number within project
    title VARCHAR(500) NOT NULL,
    description TEXT,

    -- Task Classification
    task_type VARCHAR(50) DEFAULT 'task', -- 'epic', 'story', 'task', 'subtask', 'bug', 'improvement', 'spike'
    category VARCHAR(100), -- 'feature', 'bugfix', 'maintenance', 'documentation', 'testing'
    component VARCHAR(100), -- System component (frontend, backend, database, etc.)

    -- Task Hierarchy
    parent_task_id UUID REFERENCES tasks(id) ON DELETE SET NULL,
    epic_id UUID REFERENCES tasks(id), -- Link to epic (if task_type = 'epic')
    task_level INTEGER DEFAULT 0, -- 0=epic, 1=story, 2=task, 3=subtask

    -- Assignment & Ownership
    assigned_to_user_id UUID REFERENCES users(id),
    reporter_user_id UUID NOT NULL REFERENCES users(id),
    sprint_id UUID REFERENCES sprints(id),

    -- Status & Workflow
    status VARCHAR(20) DEFAULT 'todo', -- 'todo', 'in_progress', 'review', 'testing', 'done', 'cancelled'
    workflow_status VARCHAR(50), -- Custom workflow status
    resolution VARCHAR(50), -- 'fixed', 'wont_fix', 'duplicate', 'cannot_reproduce'

    -- Priority & Effort
    priority VARCHAR(20) DEFAULT 'medium', -- 'critical', 'high', 'medium', 'low', 'trivial'
    severity VARCHAR(20), -- For bugs: 'critical', 'major', 'minor', 'cosmetic'
    story_points INTEGER, -- Effort estimation
    original_estimate_hours DECIMAL(10,2),
    remaining_estimate_hours DECIMAL(10,2),
    time_spent_hours DECIMAL(10,2) DEFAULT 0.00,

    -- Timeline & Dates
    created_date DATE DEFAULT CURRENT_DATE,
    due_date DATE,
    start_date DATE,
    resolved_date DATE,

    -- Dependencies & Blocking
    depends_on_tasks UUID[], -- Array of task IDs this depends on
    blocks_tasks UUID[], -- Array of task IDs this blocks
    is_blocked BOOLEAN DEFAULT FALSE,
    blocking_reason TEXT,

    -- Quality & Testing
    acceptance_criteria TEXT[],
    test_cases JSONB DEFAULT '[]',
    definition_of_done TEXT,
    quality_checklist JSONB DEFAULT '[]',

    -- Business Value
    business_value INTEGER, -- 1-100 business value score
    customer_impact VARCHAR(20), -- 'high', 'medium', 'low', 'none'
    risk_level VARCHAR(20) DEFAULT 'low', -- 'critical', 'high', 'medium', 'low'

    -- Labels & Tags
    labels TEXT[], -- Custom labels (frontend, backend, urgent, etc.)
    tags TEXT[], -- General tags
    fix_versions TEXT[], -- Target release versions
    affects_versions TEXT[], -- Versions where issue was found

    -- Environment & Context
    environment VARCHAR(50), -- 'development', 'staging', 'production'
    browser VARCHAR(100), -- For frontend issues
    operating_system VARCHAR(100),

    -- External References
    external_issue_id VARCHAR(255), -- Reference to external system (Jira, GitHub)
    external_url VARCHAR(500),
    related_commits JSONB DEFAULT '[]',

    -- Workflow Automation
    auto_assign_on_status JSONB DEFAULT '{}', -- Auto-assignment rules
    notification_settings JSONB DEFAULT '{}',

    -- Custom Fields
    custom_fields JSONB DEFAULT '{}',

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete

    -- Constraints
    CONSTRAINT check_task_type CHECK (task_type IN ('epic', 'story', 'task', 'subtask', 'bug', 'improvement', 'spike')),
    CONSTRAINT check_task_status CHECK (status IN ('todo', 'in_progress', 'review', 'testing', 'done', 'cancelled')),
    CONSTRAINT check_task_priority CHECK (priority IN ('critical', 'high', 'medium', 'low', 'trivial')),
    CONSTRAINT check_task_severity CHECK (severity IS NULL OR severity IN ('critical', 'major', 'minor', 'cosmetic')),
    CONSTRAINT check_customer_impact CHECK (customer_impact IS NULL OR customer_impact IN ('high', 'medium', 'low', 'none')),
    CONSTRAINT check_task_risk_level CHECK (risk_level IN ('critical', 'high', 'medium', 'low')),
    CONSTRAINT check_story_points_range CHECK (story_points IS NULL OR (story_points >= 0 AND story_points <= 100)),
    CONSTRAINT check_business_value_range CHECK (business_value IS NULL OR (business_value >= 1 AND business_value <= 100)),
    CONSTRAINT check_task_level_positive CHECK (task_level >= 0),
    CONSTRAINT check_task_number_positive CHECK (task_number > 0),
    CONSTRAINT check_estimates_positive CHECK (
        (original_estimate_hours IS NULL OR original_estimate_hours >= 0) AND
        (remaining_estimate_hours IS NULL OR remaining_estimate_hours >= 0) AND
        time_spent_hours >= 0
    ),
    CONSTRAINT check_resolution_dates CHECK (resolved_date IS NULL OR resolved_date >= created_date),
    CONSTRAINT check_due_after_start CHECK (due_date IS NULL OR start_date IS NULL OR due_date >= start_date),

    -- Unique constraints
    UNIQUE(organization_id, project_id, task_number)
);

-- Indexes for tasks
CREATE INDEX IF NOT EXISTS idx_tasks_project ON tasks(project_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_number ON tasks(project_id, task_number) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_assigned ON tasks(assigned_to_user_id) WHERE deleted_at IS NULL AND assigned_to_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_reporter ON tasks(reporter_user_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_sprint ON tasks(sprint_id) WHERE deleted_at IS NULL AND sprint_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_status ON tasks(status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_type ON tasks(task_type) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_priority ON tasks(priority) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_parent ON tasks(parent_task_id) WHERE deleted_at IS NULL AND parent_task_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_epic ON tasks(epic_id) WHERE deleted_at IS NULL AND epic_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_due_date ON tasks(due_date) WHERE deleted_at IS NULL AND due_date IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_labels ON tasks USING GIN(labels) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_tags ON tasks USING GIN(tags) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_depends_on ON tasks USING GIN(depends_on_tasks) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tasks_blocks ON tasks USING GIN(blocks_tasks) WHERE deleted_at IS NULL;

-- =====================================================
-- TASK RELATIONSHIPS & DEPENDENCIES
-- =====================================================

-- Task Dependencies - Explicit task dependency tracking
CREATE TABLE IF NOT EXISTS task_dependencies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Dependency
    source_task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    target_task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,

    -- Dependency Type
    dependency_type VARCHAR(20) NOT NULL DEFAULT 'blocks', -- 'blocks', 'depends_on', 'relates_to', 'duplicates'
    dependency_strength VARCHAR(20) DEFAULT 'hard', -- 'hard', 'soft', 'preferred'

    -- Description & Reasoning
    description TEXT,
    business_reason TEXT,

    -- Timeline Impact
    estimated_delay_days INTEGER DEFAULT 0,
    actual_delay_days INTEGER DEFAULT 0,

    -- Status
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'resolved', 'removed'
    resolved_at TIMESTAMP WITH TIME ZONE,
    resolved_by_user_id UUID REFERENCES users(id),

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),
    removed_at TIMESTAMP WITH TIME ZONE,
    removed_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_dependency_type CHECK (dependency_type IN ('blocks', 'depends_on', 'relates_to', 'duplicates')),
    CONSTRAINT check_dependency_strength CHECK (dependency_strength IN ('hard', 'soft', 'preferred')),
    CONSTRAINT check_dependency_status CHECK (status IN ('active', 'resolved', 'removed')),
    CONSTRAINT check_no_self_dependency CHECK (source_task_id != target_task_id),
    CONSTRAINT check_delay_days_positive CHECK (estimated_delay_days >= 0 AND actual_delay_days >= 0),

    -- Unique constraints
    UNIQUE(organization_id, source_task_id, target_task_id, dependency_type)
);

-- Indexes for task_dependencies
CREATE INDEX IF NOT EXISTS idx_task_dependencies_source ON task_dependencies(source_task_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_task_dependencies_target ON task_dependencies(target_task_id) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_task_dependencies_type ON task_dependencies(dependency_type) WHERE status = 'active';

-- =====================================================
-- TASK COMMENTS & ACTIVITIES
-- =====================================================

-- Task Comments - Comments and activity on tasks
CREATE TABLE IF NOT EXISTS task_comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Comment
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id),
    comment_text TEXT NOT NULL,

    -- Comment Type
    comment_type VARCHAR(20) DEFAULT 'comment', -- 'comment', 'status_change', 'assignment', 'time_log', 'attachment'
    is_internal BOOLEAN DEFAULT FALSE, -- Internal team comment vs customer-visible

    -- Rich Content
    mentions UUID[], -- Array of mentioned user IDs
    attachments JSONB DEFAULT '[]', -- File attachments
    formatted_content JSONB DEFAULT '{}', -- Rich text formatting

    -- Threading
    parent_comment_id UUID REFERENCES task_comments(id) ON DELETE SET NULL,
    thread_level INTEGER DEFAULT 0,

    -- Status & Visibility
    is_pinned BOOLEAN DEFAULT FALSE,
    is_solution BOOLEAN DEFAULT FALSE, -- Marks comment as solution
    visibility VARCHAR(20) DEFAULT 'team', -- 'public', 'team', 'assignee_only', 'private'

    -- Reactions & Engagement
    reactions JSONB DEFAULT '{}', -- User reactions/emojis

    -- System Activity
    activity_data JSONB DEFAULT '{}', -- For system-generated comments

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    edited_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_comment_type CHECK (comment_type IN ('comment', 'status_change', 'assignment', 'time_log', 'attachment')),
    CONSTRAINT check_comment_visibility CHECK (visibility IN ('public', 'team', 'assignee_only', 'private')),
    CONSTRAINT check_thread_level_positive CHECK (thread_level >= 0),

    -- Unique constraints
    UNIQUE(organization_id, task_id, created_at, user_id) -- Prevent duplicate comments
);

-- Indexes for task_comments
CREATE INDEX IF NOT EXISTS idx_task_comments_task ON task_comments(task_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_task_comments_user ON task_comments(user_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_task_comments_type ON task_comments(comment_type) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_task_comments_created ON task_comments(created_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_task_comments_parent ON task_comments(parent_comment_id) WHERE deleted_at IS NULL AND parent_comment_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_task_comments_mentions ON task_comments USING GIN(mentions) WHERE deleted_at IS NULL;

-- =====================================================
-- TIME TRACKING
-- =====================================================

-- Time Logs - Detailed time tracking for tasks
CREATE TABLE IF NOT EXISTS time_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Core Time Entry
    task_id UUID NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id),
    project_id UUID NOT NULL REFERENCES projects(id),

    -- Time Details
    start_time TIMESTAMP WITH TIME ZONE,
    end_time TIMESTAMP WITH TIME ZONE,
    duration_hours DECIMAL(10,2) NOT NULL,

    -- Work Description
    description TEXT NOT NULL,
    work_type VARCHAR(50) DEFAULT 'development', -- 'development', 'testing', 'debugging', 'meeting', 'research', 'documentation'

    -- Billing & Rates
    is_billable BOOLEAN DEFAULT TRUE,
    hourly_rate DECIMAL(10,2),
    total_cost DECIMAL(10,2),
    billing_category VARCHAR(50),

    -- Approval & Status
    status VARCHAR(20) DEFAULT 'draft', -- 'draft', 'submitted', 'approved', 'rejected', 'invoiced'
    approved_by_user_id UUID REFERENCES users(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    rejection_reason TEXT,

    -- Location & Context
    location VARCHAR(100), -- 'office', 'home', 'client_site', 'remote'
    timezone VARCHAR(50),

    -- Integration
    external_reference VARCHAR(255), -- Reference to external time tracking system
    imported_from VARCHAR(100),

    -- Metadata
    metadata JSONB DEFAULT '{}',
    tags TEXT[],

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    logged_date DATE DEFAULT CURRENT_DATE,

    -- Constraints
    CONSTRAINT check_work_type CHECK (work_type IN ('development', 'testing', 'debugging', 'meeting', 'research', 'documentation', 'planning', 'review')),
    CONSTRAINT check_time_log_status CHECK (status IN ('draft', 'submitted', 'approved', 'rejected', 'invoiced')),
    CONSTRAINT check_duration_positive CHECK (duration_hours > 0),
    CONSTRAINT check_time_range CHECK (end_time IS NULL OR start_time IS NULL OR end_time > start_time),
    CONSTRAINT check_hourly_rate_positive CHECK (hourly_rate IS NULL OR hourly_rate >= 0),
    CONSTRAINT check_total_cost_positive CHECK (total_cost IS NULL OR total_cost >= 0),
    CONSTRAINT check_logged_date_recent CHECK (logged_date >= (CURRENT_DATE - INTERVAL '90 days') AND logged_date <= CURRENT_DATE)
);

-- Indexes for time_logs
CREATE INDEX IF NOT EXISTS idx_time_logs_task ON time_logs(task_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_time_logs_user ON time_logs(user_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_time_logs_project ON time_logs(project_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_time_logs_date ON time_logs(logged_date) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_time_logs_billable ON time_logs(is_billable, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_time_logs_approval ON time_logs(status, approved_by_user_id) WHERE deleted_at IS NULL;

-- =====================================================
-- PROJECT MILESTONES
-- =====================================================

-- Milestones - Key project deliverables and checkpoints
CREATE TABLE IF NOT EXISTS milestones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Milestone Identity
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    milestone_type VARCHAR(50) DEFAULT 'delivery', -- 'delivery', 'checkpoint', 'review', 'approval', 'release'

    -- Timeline
    planned_date DATE NOT NULL,
    actual_date DATE,
    baseline_date DATE, -- Original planned date

    -- Status & Progress
    status VARCHAR(20) DEFAULT 'planned', -- 'planned', 'in_progress', 'completed', 'overdue', 'cancelled'
    completion_percentage INTEGER DEFAULT 0,

    -- Deliverables & Criteria
    deliverables TEXT[],
    success_criteria TEXT[],
    acceptance_criteria TEXT[],

    -- Dependencies
    depends_on_milestones UUID[], -- Array of milestone IDs
    blocks_milestones UUID[], -- Array of milestone IDs this blocks

    -- Stakeholders
    owner_user_id UUID REFERENCES users(id),
    approver_user_id UUID REFERENCES users(id),
    stakeholders UUID[], -- Array of stakeholder user IDs

    -- Quality & Risk
    quality_gate_status VARCHAR(20) DEFAULT 'not_started', -- 'not_started', 'in_progress', 'passed', 'failed'
    risk_level VARCHAR(20) DEFAULT 'medium',
    issues_count INTEGER DEFAULT 0,

    -- Business Impact
    business_value INTEGER, -- 1-100 business value score
    customer_impact VARCHAR(20),
    revenue_impact DECIMAL(15,2) DEFAULT 0.00,

    -- External References
    external_dependencies TEXT[],
    related_contracts VARCHAR(255),

    -- Metadata
    tags TEXT[],
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_milestone_type CHECK (milestone_type IN ('delivery', 'checkpoint', 'review', 'approval', 'release')),
    CONSTRAINT check_milestone_status CHECK (status IN ('planned', 'in_progress', 'completed', 'overdue', 'cancelled')),
    CONSTRAINT check_milestone_quality_gate CHECK (quality_gate_status IN ('not_started', 'in_progress', 'passed', 'failed')),
    CONSTRAINT check_milestone_risk CHECK (risk_level IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT check_milestone_customer_impact CHECK (customer_impact IS NULL OR customer_impact IN ('high', 'medium', 'low', 'none')),
    CONSTRAINT check_milestone_completion CHECK (completion_percentage >= 0 AND completion_percentage <= 100),
    CONSTRAINT check_milestone_business_value CHECK (business_value IS NULL OR (business_value >= 1 AND business_value <= 100)),
    CONSTRAINT check_milestone_issues_positive CHECK (issues_count >= 0),
    CONSTRAINT check_milestone_revenue_impact CHECK (revenue_impact >= 0),

    -- Unique constraints
    UNIQUE(organization_id, project_id, name)
);

-- Indexes for milestones
CREATE INDEX IF NOT EXISTS idx_milestones_project ON milestones(project_id);
CREATE INDEX IF NOT EXISTS idx_milestones_status ON milestones(status);
CREATE INDEX IF NOT EXISTS idx_milestones_date ON milestones(planned_date);
CREATE INDEX IF NOT EXISTS idx_milestones_owner ON milestones(owner_user_id) WHERE owner_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_milestones_depends ON milestones USING GIN(depends_on_milestones);
-- FIXED: Remove the immutable function call from index predicate
CREATE INDEX IF NOT EXISTS idx_milestones_overdue ON milestones(planned_date) WHERE status IN ('planned', 'in_progress');

-- =====================================================
-- PROJECT PHASES
-- =====================================================

-- Project Phases - High-level project phases (waterfall/hybrid methodologies)
CREATE TABLE IF NOT EXISTS project_phases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Phase Identity
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    phase_number INTEGER NOT NULL, -- Sequential order
    phase_type VARCHAR(50) DEFAULT 'development', -- 'initiation', 'planning', 'development', 'testing', 'deployment', 'closure'

    -- Timeline
    planned_start_date DATE,
    planned_end_date DATE,
    actual_start_date DATE,
    actual_end_date DATE,

    -- Status & Progress
    status VARCHAR(20) DEFAULT 'planned', -- 'planned', 'active', 'completed', 'on_hold', 'cancelled'
    completion_percentage INTEGER DEFAULT 0,

    -- Dependencies
    depends_on_phases UUID[],

    -- Resources & Budget
    budget_allocated DECIMAL(15,2) DEFAULT 0.00,
    budget_spent DECIMAL(15,2) DEFAULT 0.00,
    estimated_effort_hours DECIMAL(10,2) DEFAULT 0.00,
    actual_effort_hours DECIMAL(10,2) DEFAULT 0.00,

    -- Deliverables
    key_deliverables TEXT[],
    acceptance_criteria TEXT[],

    -- Quality & Risk
    quality_metrics JSONB DEFAULT '{}',
    risk_assessment TEXT,

    -- Phase Gate
    gate_criteria TEXT[],
    gate_status VARCHAR(20) DEFAULT 'not_ready', -- 'not_ready', 'ready', 'passed', 'failed'
    gate_approved_by_user_id UUID REFERENCES users(id),
    gate_approved_at TIMESTAMP WITH TIME ZONE,

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_phase_type CHECK (phase_type IN ('initiation', 'planning', 'development', 'testing', 'deployment', 'closure')),
    CONSTRAINT check_phase_status CHECK (status IN ('planned', 'active', 'completed', 'on_hold', 'cancelled')),
    CONSTRAINT check_phase_gate_status CHECK (gate_status IN ('not_ready', 'ready', 'passed', 'failed')),
    CONSTRAINT check_phase_completion CHECK (completion_percentage >= 0 AND completion_percentage <= 100),
    CONSTRAINT check_phase_budget CHECK (budget_allocated >= 0 AND budget_spent >= 0),
    CONSTRAINT check_phase_effort CHECK (estimated_effort_hours >= 0 AND actual_effort_hours >= 0),
    CONSTRAINT check_phase_number_positive CHECK (phase_number > 0),
    CONSTRAINT check_phase_planned_dates CHECK (planned_end_date IS NULL OR planned_start_date IS NULL OR planned_end_date >= planned_start_date),
    CONSTRAINT check_phase_actual_dates CHECK (actual_end_date IS NULL OR actual_start_date IS NULL OR actual_end_date >= actual_start_date),

    -- Unique constraints
    UNIQUE(organization_id, project_id, phase_number),
    UNIQUE(organization_id, project_id, name)
);

-- Indexes for project_phases
CREATE INDEX IF NOT EXISTS idx_project_phases_project ON project_phases(project_id);
CREATE INDEX IF NOT EXISTS idx_project_phases_status ON project_phases(status);
CREATE INDEX IF NOT EXISTS idx_project_phases_number ON project_phases(project_id, phase_number);
CREATE INDEX IF NOT EXISTS idx_project_phases_dates ON project_phases(planned_start_date, planned_end_date);

-- =====================================================
-- KANBAN BOARDS & COLUMNS
-- =====================================================

-- Kanban Boards - Customizable kanban board configurations
CREATE TABLE IF NOT EXISTS kanban_boards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Board Identity
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    board_type VARCHAR(20) DEFAULT 'project', -- 'project', 'team', 'personal', 'sprint'

    -- Board Configuration
    is_default BOOLEAN DEFAULT FALSE, -- Default board for project
    swim_lanes_enabled BOOLEAN DEFAULT FALSE,
    swim_lane_config JSONB DEFAULT '{}',
    wip_limits_enabled BOOLEAN DEFAULT TRUE,

    -- Visibility & Access
    visibility VARCHAR(20) DEFAULT 'team', -- 'public', 'team', 'private'
    allowed_users UUID[], -- Specific users who can access this board

    -- Filters & Views
    default_filters JSONB DEFAULT '{}',
    quick_filters JSONB DEFAULT '[]',

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_board_type CHECK (board_type IN ('project', 'team', 'personal', 'sprint')),
    CONSTRAINT check_board_visibility CHECK (visibility IN ('public', 'team', 'private')),

    -- Unique constraints
    UNIQUE(organization_id, project_id, name)
);

-- Kanban Columns - Configurable workflow columns
CREATE TABLE IF NOT EXISTS kanban_columns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

    -- Column Identity
    board_id UUID NOT NULL REFERENCES kanban_boards(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    column_order INTEGER NOT NULL,

    -- Column Type & Behavior
    column_type VARCHAR(20) DEFAULT 'in_progress', -- 'backlog', 'todo', 'in_progress', 'review', 'done'
    is_done_column BOOLEAN DEFAULT FALSE,
    auto_assign_users UUID[], -- Auto-assign tasks moved to this column

    -- Work In Progress Limits
    wip_limit INTEGER, -- Maximum items in this column
    wip_warning_threshold INTEGER, -- Warning threshold

    -- Visual Configuration
    color VARCHAR(7) DEFAULT '#6B7280',
    icon VARCHAR(50),

    -- Status Mapping
    mapped_task_statuses VARCHAR(20)[], -- Task statuses that belong in this column

    -- Rules & Automation
    entry_rules JSONB DEFAULT '{}', -- Rules for entering this column
    exit_rules JSONB DEFAULT '{}', -- Rules for leaving this column

    -- Metadata
    metadata JSONB DEFAULT '{}',

    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_column_type CHECK (column_type IN ('backlog', 'todo', 'in_progress', 'review', 'done')),
    CONSTRAINT check_column_order_positive CHECK (column_order > 0),
    CONSTRAINT check_wip_limit_positive CHECK (wip_limit IS NULL OR wip_limit > 0),
    CONSTRAINT check_wip_warning_positive CHECK (wip_warning_threshold IS NULL OR wip_warning_threshold > 0),
    CONSTRAINT check_wip_warning_less_than_limit CHECK (wip_warning_threshold IS NULL OR wip_limit IS NULL OR wip_warning_threshold <= wip_limit),

    -- Unique constraints
    UNIQUE(organization_id, board_id, column_order),
    UNIQUE(organization_id, board_id, name)
);

-- Indexes for kanban_boards and kanban_columns
CREATE INDEX IF NOT EXISTS idx_kanban_boards_project ON kanban_boards(project_id);
CREATE INDEX IF NOT EXISTS idx_kanban_boards_default ON kanban_boards(project_id, is_default) WHERE is_default = TRUE;
CREATE INDEX IF NOT EXISTS idx_kanban_columns_board ON kanban_columns(board_id);
CREATE INDEX IF NOT EXISTS idx_kanban_columns_order ON kanban_columns(board_id, column_order);

-- =====================================================
-- ROW LEVEL SECURITY SETUP
-- =====================================================

-- Enable RLS on all project management tables
ALTER TABLE project_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE project_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE sprints ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_dependencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE time_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE project_phases ENABLE ROW LEVEL SECURITY;
ALTER TABLE kanban_boards ENABLE ROW LEVEL SECURITY;
ALTER TABLE kanban_columns ENABLE ROW LEVEL SECURITY;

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

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'sprints' AND policyname = 'org_isolation_sprints') THEN
        CREATE POLICY org_isolation_sprints ON sprints
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'tasks' AND policyname = 'org_isolation_tasks') THEN
        CREATE POLICY org_isolation_tasks ON tasks
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'task_dependencies' AND policyname = 'org_isolation_task_dependencies') THEN
        CREATE POLICY org_isolation_task_dependencies ON task_dependencies
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'task_comments' AND policyname = 'org_isolation_task_comments') THEN
        CREATE POLICY org_isolation_task_comments ON task_comments
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'time_logs' AND policyname = 'org_isolation_time_logs') THEN
        CREATE POLICY org_isolation_time_logs ON time_logs
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'milestones' AND policyname = 'org_isolation_milestones') THEN
        CREATE POLICY org_isolation_milestones ON milestones
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'project_phases' AND policyname = 'org_isolation_project_phases') THEN
        CREATE POLICY org_isolation_project_phases ON project_phases
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'kanban_boards' AND policyname = 'org_isolation_kanban_boards') THEN
        CREATE POLICY org_isolation_kanban_boards ON kanban_boards
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'kanban_columns' AND policyname = 'org_isolation_kanban_columns') THEN
        CREATE POLICY org_isolation_kanban_columns ON kanban_columns
        FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
    END IF;
END
$$;

-- =====================================================
-- PROJECT UTILITY FUNCTIONS
-- =====================================================

-- Function to update team hierarchy path
CREATE OR REPLACE FUNCTION update_team_hierarchy()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    parent_path LTREE;
    parent_level INTEGER;
BEGIN
    -- Handle INSERT and UPDATE
    IF TG_OP = 'INSERT' OR TG_OP = 'UPDATE' THEN
        IF NEW.parent_team_id IS NULL THEN
            -- Root team
            NEW.team_level := 0;
            NEW.hierarchy_path := NEW.id::TEXT::LTREE;
        ELSE
            -- Child team - get parent info
            SELECT hierarchy_path, team_level
            INTO parent_path, parent_level
            FROM teams
            WHERE id = NEW.parent_team_id
            AND organization_id = NEW.organization_id;

            IF parent_path IS NULL THEN
                RAISE EXCEPTION 'Parent team not found or not in same organization';
            END IF;

            -- Set child properties
            NEW.team_level := parent_level + 1;
            NEW.hierarchy_path := parent_path || NEW.id::TEXT;
        END IF;
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$;

-- Create trigger for team hierarchy
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_update_team_hierarchy'
                   AND event_object_table = 'teams') THEN
        CREATE TRIGGER trigger_update_team_hierarchy
            BEFORE INSERT OR UPDATE ON teams
            FOR EACH ROW EXECUTE FUNCTION update_team_hierarchy();
    END IF;
END
$$;

-- Function to update team member count
CREATE OR REPLACE FUNCTION update_team_member_count()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- Increment count
        UPDATE teams
        SET current_members = current_members + 1
        WHERE id = NEW.team_id;
        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' THEN
        -- Handle status changes
        IF OLD.status = 'active' AND NEW.status != 'active' THEN
            UPDATE teams
            SET current_members = current_members - 1
            WHERE id = OLD.team_id;
        ELSIF OLD.status != 'active' AND NEW.status = 'active' THEN
            UPDATE teams
            SET current_members = current_members + 1
            WHERE id = NEW.team_id;
        END IF;
        RETURN NEW;

    ELSIF TG_OP = 'DELETE' THEN
        -- Decrement count
        UPDATE teams
        SET current_members = current_members - 1
        WHERE id = OLD.team_id;
        RETURN OLD;
    END IF;

    RETURN NULL;
END;
$$;

-- Create trigger for team member count
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_update_team_member_count'
                   AND event_object_table = 'team_members') THEN
        CREATE TRIGGER trigger_update_team_member_count
            AFTER INSERT OR UPDATE OR DELETE ON team_members
            FOR EACH ROW EXECUTE FUNCTION update_team_member_count();
    END IF;
END
$$;

-- Function to auto-assign task numbers
CREATE OR REPLACE FUNCTION assign_task_number()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    next_number INTEGER;
BEGIN
    IF NEW.task_number IS NULL THEN
        -- Get next task number for this project
        SELECT COALESCE(MAX(task_number), 0) + 1
        INTO next_number
        FROM tasks
        WHERE project_id = NEW.project_id
        AND organization_id = NEW.organization_id;

        NEW.task_number := next_number;
    END IF;
    RETURN NEW;
END;
$$;

-- Create trigger for task number assignment
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_assign_task_number'
                   AND event_object_table = 'tasks') THEN
        CREATE TRIGGER trigger_assign_task_number
            BEFORE INSERT ON tasks
            FOR EACH ROW EXECUTE FUNCTION assign_task_number();
    END IF;
END
$$;

-- Function to validate task dependencies (prevent circular dependencies)
CREATE OR REPLACE FUNCTION validate_task_dependency()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- Check for circular dependency using recursive CTE
    IF EXISTS (
        WITH RECURSIVE dependency_chain AS (
            -- Start with the new dependency
            SELECT NEW.source_task_id as task_id, NEW.target_task_id as depends_on
            UNION ALL
            -- Follow the chain of dependencies
            SELECT dc.depends_on, td.target_task_id
            FROM dependency_chain dc
            JOIN task_dependencies td ON dc.depends_on = td.source_task_id
            WHERE td.dependency_type = 'depends_on'
            AND td.status = 'active'
        )
        SELECT 1 FROM dependency_chain
        WHERE task_id = NEW.target_task_id AND depends_on = NEW.source_task_id
    ) THEN
        RAISE EXCEPTION 'Circular dependency detected: Task % cannot depend on Task % as it would create a circular reference',
            NEW.source_task_id, NEW.target_task_id;
    END IF;
    RETURN NEW;
END;
$$;

-- Create trigger for dependency validation
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_validate_task_dependency'
                   AND event_object_table = 'task_dependencies') THEN
        CREATE TRIGGER trigger_validate_task_dependency
            BEFORE INSERT OR UPDATE ON task_dependencies
            FOR EACH ROW EXECUTE FUNCTION validate_task_dependency();
    END IF;
END
$$;

-- Function to update project completion percentage
CREATE OR REPLACE FUNCTION update_project_completion()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    total_tasks INTEGER;
    completed_tasks INTEGER;
    completion_pct INTEGER;
BEGIN
    -- Get task counts for the project
    SELECT 
        COUNT(*) as total,
        COUNT(CASE WHEN status = 'done' THEN 1 END) as completed
    INTO total_tasks, completed_tasks
    FROM tasks
    WHERE project_id = COALESCE(NEW.project_id, OLD.project_id)
    AND deleted_at IS NULL;

    -- Calculate completion percentage
    IF total_tasks > 0 THEN
        completion_pct := (completed_tasks * 100) / total_tasks;
    ELSE
        completion_pct := 0;
    END IF;

    -- Update project
    UPDATE projects
    SET completion_percentage = completion_pct,
        actual_end_date = CASE 
            WHEN completion_pct = 100 AND actual_end_date IS NULL THEN CURRENT_DATE
            WHEN completion_pct < 100 THEN NULL
            ELSE actual_end_date
        END
    WHERE id = COALESCE(NEW.project_id, OLD.project_id);

    RETURN COALESCE(NEW, OLD);
END;
$$;

-- Create trigger for project completion
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_update_project_completion'
                   AND event_object_table = 'tasks') THEN
        CREATE TRIGGER trigger_update_project_completion
            AFTER INSERT OR UPDATE OR DELETE ON tasks
            FOR EACH ROW EXECUTE FUNCTION update_project_completion();
    END IF;
END
$$;

-- Function to create a project with default structure
CREATE OR REPLACE FUNCTION create_project_with_defaults(
    p_organization_id UUID,
    p_name VARCHAR,
    p_project_key VARCHAR,
    p_project_type VARCHAR DEFAULT 'software',
    p_methodology VARCHAR DEFAULT 'agile',
    p_template_id UUID DEFAULT NULL,
    p_project_manager_id UUID DEFAULT NULL,
    p_created_by_user_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_project_id UUID;
    v_board_id UUID;
    v_template RECORD;
    v_column_config JSONB;
    v_col_order INTEGER := 1;
BEGIN
    -- Validate organization
    IF NOT EXISTS (
        SELECT 1 FROM organizations 
        WHERE id = p_organization_id AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'Organization not found or inactive';
    END IF;

    -- Check for duplicate project key
    IF EXISTS (
        SELECT 1 FROM projects 
        WHERE organization_id = p_organization_id 
        AND project_key = p_project_key 
        AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'Project key already exists in organization';
    END IF;

    -- Create the project
    INSERT INTO projects (
        organization_id, name, project_key, project_type, methodology,
        project_manager_user_id, created_by_user_id, status
    ) VALUES (
        p_organization_id, p_name, p_project_key, p_project_type, p_methodology,
        p_project_manager_id, p_created_by_user_id, 'planning'
    ) RETURNING id INTO v_project_id;

    -- Add project manager as project member
    IF p_project_manager_id IS NOT NULL THEN
        INSERT INTO project_members (
            organization_id, project_id, user_id, project_role,
            assigned_by_user_id, can_manage_sprints, can_invite_members
        ) VALUES (
            p_organization_id, v_project_id, p_project_manager_id, 'project_manager',
            p_created_by_user_id, TRUE, TRUE
        );
    END IF;

    -- Create default kanban board
    INSERT INTO kanban_boards (
        organization_id, project_id, name, is_default, created_by_user_id
    ) VALUES (
        p_organization_id, v_project_id, p_name || ' Board', TRUE, p_created_by_user_id
    ) RETURNING id INTO v_board_id;

    -- Create default kanban columns
    INSERT INTO kanban_columns (organization_id, board_id, name, column_order, column_type, mapped_task_statuses, created_by_user_id) VALUES
        (p_organization_id, v_board_id, 'Backlog', 1, 'backlog', ARRAY['todo'], p_created_by_user_id),
        (p_organization_id, v_board_id, 'To Do', 2, 'todo', ARRAY['todo'], p_created_by_user_id),
        (p_organization_id, v_board_id, 'In Progress', 3, 'in_progress', ARRAY['in_progress'], p_created_by_user_id),
        (p_organization_id, v_board_id, 'Review', 4, 'review', ARRAY['review'], p_created_by_user_id),
        (p_organization_id, v_board_id, 'Testing', 5, 'review', ARRAY['testing'], p_created_by_user_id),
        (p_organization_id, v_board_id, 'Done', 6, 'done', ARRAY['done'], p_created_by_user_id);

    -- Apply template if provided
    IF p_template_id IS NOT NULL THEN
        SELECT * INTO v_template FROM project_templates WHERE id = p_template_id;

        IF v_template.id IS NOT NULL THEN
            -- Update project with template settings
            UPDATE projects
            SET 
                description = v_template.description,
                workflow_config = v_template.workflow_config,
                custom_fields = v_template.field_config
            WHERE id = v_project_id;

            -- Create default phases if defined in template
            IF v_template.default_phases IS NOT NULL AND jsonb_array_length(v_template.default_phases) > 0 THEN
                -- This would create phases from template
                -- Implementation depends on template phase structure
            END IF;
        END IF;
    END IF;

    -- Log project creation in audit
    PERFORM log_audit_event(
        p_organization_id,
        'CREATE',
        'project_management',
        'project',
        v_project_id,
        p_created_by_user_id,
        'Project created: ' || p_name,
        NULL,
        jsonb_build_object(
            'project_name', p_name,
            'project_key', p_project_key,
            'project_type', p_project_type,
            'methodology', p_methodology
        ),
        jsonb_build_object('template_id', p_template_id),
        0.1,
        'internal'
    );

    RETURN v_project_id;
END;
$$;

-- Function to get project statistics
CREATE OR REPLACE FUNCTION get_project_stats(p_project_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_stats JSONB;
    v_total_tasks INTEGER;
    v_completed_tasks INTEGER;
    v_in_progress_tasks INTEGER;
    v_overdue_tasks INTEGER;
    v_total_time_logged DECIMAL(10,2);
    v_team_size INTEGER;
    v_active_sprints INTEGER;
BEGIN
    -- Get task statistics
    SELECT 
        COUNT(*) as total,
        COUNT(CASE WHEN status = 'done' THEN 1 END) as completed,
        COUNT(CASE WHEN status = 'in_progress' THEN 1 END) as in_progress,
        COUNT(CASE WHEN due_date < CURRENT_DATE AND status NOT IN ('done', 'cancelled') THEN 1 END) as overdue
    INTO v_total_tasks, v_completed_tasks, v_in_progress_tasks, v_overdue_tasks
    FROM tasks
    WHERE project_id = p_project_id AND deleted_at IS NULL;

    -- Get time tracking statistics
    SELECT COALESCE(SUM(duration_hours), 0)
    INTO v_total_time_logged
    FROM time_logs
    WHERE project_id = p_project_id AND deleted_at IS NULL;

    -- Get team size
    SELECT COUNT(*)
    INTO v_team_size
    FROM project_members
    WHERE project_id = p_project_id AND status = 'active';

    -- Get active sprints
    SELECT COUNT(*)
    INTO v_active_sprints
    FROM sprints
    WHERE project_id = p_project_id AND status = 'active';

    -- Build statistics JSON
    v_stats := jsonb_build_object(
        'tasks', jsonb_build_object(
            'total', v_total_tasks,
            'completed', v_completed_tasks,
            'in_progress', v_in_progress_tasks,
            'overdue', v_overdue_tasks,
            'completion_rate', CASE WHEN v_total_tasks > 0 THEN (v_completed_tasks * 100) / v_total_tasks ELSE 0 END
        ),
        'time_tracking', jsonb_build_object(
            'total_hours_logged', v_total_time_logged,
            'average_per_task', CASE WHEN v_total_tasks > 0 THEN v_total_time_logged / v_total_tasks ELSE 0 END
        ),
        'team', jsonb_build_object(
            'size', v_team_size
        ),
        'sprints', jsonb_build_object(
            'active', v_active_sprints
        )
    );

    RETURN v_stats;
END;
$$;

-- Function to assign user to project
CREATE OR REPLACE FUNCTION assign_user_to_project(
    p_project_id UUID,
    p_user_id UUID,
    p_project_role VARCHAR DEFAULT 'team_member',
    p_assigned_by_user_id UUID,
    p_allocation_percentage INTEGER DEFAULT 100
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_organization_id UUID;
    v_assignment_id UUID;
BEGIN
    -- Get organization from project
    SELECT organization_id INTO v_organization_id
    FROM projects WHERE id = p_project_id;

    IF v_organization_id IS NULL THEN
        RAISE EXCEPTION 'Project not found';
    END IF;

    -- Verify user exists in same organization
    IF NOT EXISTS (
        SELECT 1 FROM users 
        WHERE id = p_user_id AND organization_id = v_organization_id
    ) THEN
        RAISE EXCEPTION 'User not found in project organization';
    END IF;

    -- Check if already assigned
    IF EXISTS (
        SELECT 1 FROM project_members 
        WHERE project_id = p_project_id AND user_id = p_user_id AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'User already assigned to project';
    END IF;

    -- Create assignment
    INSERT INTO project_members (
        organization_id, project_id, user_id, project_role,
        allocation_percentage, assigned_by_user_id
    ) VALUES (
        v_organization_id, p_project_id, p_user_id, p_project_role,
        p_allocation_percentage, p_assigned_by_user_id
    ) RETURNING id INTO v_assignment_id;

    RETURN v_assignment_id;
END;
$$;

-- =====================================================
-- TRIGGERS FOR UPDATED_AT FIELDS
-- =====================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_project_templates_updated_at'
                   AND event_object_table = 'project_templates') THEN
        CREATE TRIGGER trigger_project_templates_updated_at
            BEFORE UPDATE ON project_templates
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_teams_updated_at'
                   AND event_object_table = 'teams') THEN
        CREATE TRIGGER trigger_teams_updated_at
            BEFORE UPDATE ON teams
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_team_members_updated_at'
                   AND event_object_table = 'team_members') THEN
        CREATE TRIGGER trigger_team_members_updated_at
            BEFORE UPDATE ON team_members
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_projects_updated_at'
                   AND event_object_table = 'projects') THEN
        CREATE TRIGGER trigger_projects_updated_at
            BEFORE UPDATE ON projects
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_project_members_updated_at'
                   AND event_object_table = 'project_members') THEN
        CREATE TRIGGER trigger_project_members_updated_at
            BEFORE UPDATE ON project_members
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_sprints_updated_at'
                   AND event_object_table = 'sprints') THEN
        CREATE TRIGGER trigger_sprints_updated_at
            BEFORE UPDATE ON sprints
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_tasks_updated_at'
                   AND event_object_table = 'tasks') THEN
        CREATE TRIGGER trigger_tasks_updated_at
            BEFORE UPDATE ON tasks
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_task_comments_updated_at'
                   AND event_object_table = 'task_comments') THEN
        CREATE TRIGGER trigger_task_comments_updated_at
            BEFORE UPDATE ON task_comments
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_time_logs_updated_at'
                   AND event_object_table = 'time_logs') THEN
        CREATE TRIGGER trigger_time_logs_updated_at
            BEFORE UPDATE ON time_logs
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_milestones_updated_at'
                   AND event_object_table = 'milestones') THEN
        CREATE TRIGGER trigger_milestones_updated_at
            BEFORE UPDATE ON milestones
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_project_phases_updated_at'
                   AND event_object_table = 'project_phases') THEN
        CREATE TRIGGER trigger_project_phases_updated_at
            BEFORE UPDATE ON project_phases
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_kanban_boards_updated_at'
                   AND event_object_table = 'kanban_boards') THEN
        CREATE TRIGGER trigger_kanban_boards_updated_at
            BEFORE UPDATE ON kanban_boards
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_kanban_columns_updated_at'
                   AND event_object_table = 'kanban_columns') THEN
        CREATE TRIGGER trigger_kanban_columns_updated_at
            BEFORE UPDATE ON kanban_columns
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

-- =====================================================
-- INITIAL PROJECT PERMISSIONS & DATA
-- =====================================================

-- Add project-specific permissions to the permissions table
INSERT INTO permissions (organization_id, permission_key, display_name, description, module, category, resource_type, action_type, scope_level, risk_level, business_impact) VALUES
    -- Project Management Permissions
    (NULL, 'projects.create', 'Create Projects', 'Create new projects', 'projects', 'management', 'project', 'create', 'organization', 'low', 'medium'),
    (NULL, 'projects.view.all', 'View All Projects', 'View all projects in organization', 'projects', 'management', 'project', 'read', 'organization', 'low', 'low'),
    (NULL, 'projects.view.assigned', 'View Assigned Projects', 'View only assigned projects', 'projects', 'collaboration', 'project', 'read', 'project', 'low', 'low'),
    (NULL, 'projects.edit', 'Edit Projects', 'Edit project information and settings', 'projects', 'management', 'project', 'update', 'project', 'medium', 'medium'),
    (NULL, 'projects.delete', 'Delete Projects', 'Delete projects and all associated data', 'projects', 'management', 'project', 'delete', 'project', 'high', 'high'),
    (NULL, 'projects.manage.members', 'Manage Project Members', 'Add and remove project team members', 'projects', 'management', 'project', 'manage', 'project', 'medium', 'medium'),
    (NULL, 'projects.manage.budget', 'Manage Project Budget', 'View and modify project budget information', 'projects', 'management', 'budget', 'manage', 'project', 'high', 'high'),
    (NULL, 'projects.view.analytics', 'View Project Analytics', 'Access project analytics and reports', 'projects', 'reporting', 'analytics', 'read', 'project', 'low', 'low'),

    -- Task Management Permissions
    (NULL, 'tasks.create', 'Create Tasks', 'Create new tasks', 'tasks', 'collaboration', 'task', 'create', 'project', 'low', 'low'),
    (NULL, 'tasks.view.all', 'View All Tasks', 'View all tasks in accessible projects', 'tasks', 'collaboration', 'task', 'read', 'project', 'low', 'low'),
    (NULL, 'tasks.view.assigned', 'View Assigned Tasks', 'View only assigned tasks', 'tasks', 'collaboration', 'task', 'read', 'individual', 'low', 'low'),
    (NULL, 'tasks.edit', 'Edit Tasks', 'Edit task information and properties', 'tasks', 'collaboration', 'task', 'update', 'project', 'low', 'low'),
    (NULL, 'tasks.delete', 'Delete Tasks', 'Delete tasks', 'tasks', 'collaboration', 'task', 'delete', 'project', 'medium', 'low'),
    (NULL, 'tasks.assign', 'Assign Tasks', 'Assign tasks to team members', 'tasks', 'management', 'task', 'assign', 'project', 'low', 'low'),
    (NULL, 'tasks.comment', 'Comment on Tasks', 'Add comments to tasks', 'tasks', 'collaboration', 'comment', 'create', 'individual', 'low', 'low'),

    -- Sprint Management Permissions
    (NULL, 'sprints.create', 'Create Sprints', 'Create new sprints', 'sprints', 'management', 'sprint', 'create', 'project', 'low', 'medium'),
    (NULL, 'sprints.edit', 'Edit Sprints', 'Edit sprint information and settings', 'sprints', 'management', 'sprint', 'update', 'project', 'low', 'medium'),
    (NULL, 'sprints.delete', 'Delete Sprints', 'Delete sprints', 'sprints', 'management', 'sprint', 'delete', 'project', 'medium', 'medium'),
    (NULL, 'sprints.manage', 'Manage Sprints', 'Full sprint management including planning', 'sprints', 'management', 'sprint', 'manage', 'project', 'medium', 'medium'),

    -- Team Management Permissions
    (NULL, 'teams.create', 'Create Teams', 'Create new teams', 'teams', 'management', 'team', 'create', 'organization', 'low', 'medium'),
    (NULL, 'teams.view.all', 'View All Teams', 'View all teams in organization', 'teams', 'management', 'team', 'read', 'organization', 'low', 'low'),
    (NULL, 'teams.edit', 'Edit Teams', 'Edit team information and settings', 'teams', 'management', 'team', 'update', 'team', 'medium', 'medium'),
    (NULL, 'teams.delete', 'Delete Teams', 'Delete teams', 'teams', 'management', 'team', 'delete', 'team', 'high', 'high'),
    (NULL, 'teams.manage.members', 'Manage Team Members', 'Add and remove team members', 'teams', 'management', 'team', 'manage', 'team', 'medium', 'medium'),

    -- Time Tracking Permissions
    (NULL, 'time.log', 'Log Time', 'Log time on tasks and projects', 'time_tracking', 'collaboration', 'time_log', 'create', 'individual', 'low', 'low'),
    (NULL, 'time.view.own', 'View Own Time Logs', 'View own time tracking entries', 'time_tracking', 'collaboration', 'time_log', 'read', 'individual', 'low', 'low'),
    (NULL, 'time.view.team', 'View Team Time Logs', 'View time logs for team members', 'time_tracking', 'management', 'time_log', 'read', 'team', 'medium', 'medium'),
    (NULL, 'time.approve', 'Approve Time Logs', 'Approve time log entries for billing', 'time_tracking', 'management', 'time_log', 'approve', 'team', 'high', 'high')
ON CONFLICT (organization_id, permission_key) DO NOTHING;

-- System project templates
INSERT INTO project_templates (organization_id, name, display_name, description, template_category, is_system_template, default_settings, workflow_config, created_by_user_id) VALUES
    (NULL, 'software_development_agile', 'Agile Software Development', 'Standard agile software development project with sprints and kanban', 'software', TRUE, 
     '{"methodology": "agile", "sprint_length": 14, "auto_assign_tasks": true}',
     '{"workflow": "agile", "statuses": ["todo", "in_progress", "review", "testing", "done"]}',
     NULL),
    
    (NULL, 'software_development_waterfall', 'Waterfall Software Development', 'Traditional waterfall software development with phases', 'software', TRUE,
     '{"methodology": "waterfall", "phases": true, "quality_gates": true}',
     '{"workflow": "waterfall", "phases": ["requirements", "design", "implementation", "testing", "deployment"]}',
     NULL),
     
    (NULL, 'marketing_campaign', 'Marketing Campaign', 'Marketing campaign management template', 'marketing', TRUE,
     '{"methodology": "hybrid", "campaign_tracking": true}',
     '{"workflow": "campaign", "statuses": ["planning", "creative", "review", "approved", "launched", "completed"]}',
     NULL),
     
    (NULL, 'generic_project', 'Generic Project', 'Basic project template for any type of work', 'generic', TRUE,
     '{"methodology": "kanban", "flexible_workflow": true}',
     '{"workflow": "basic", "statuses": ["todo", "doing", "done"]}',
     NULL)
ON CONFLICT (organization_id, name) DO NOTHING;

-- =====================================================
-- HELPER VIEWS FOR PROJECT MANAGEMENT
-- =====================================================

-- View: Project Overview with Statistics
CREATE OR REPLACE VIEW v_project_overview AS
SELECT 
    p.id,
    p.organization_id,
    p.name,
    p.display_name,
    p.project_key,
    p.status,
    p.health_status,
    p.completion_percentage,
    p.priority,
    p.planned_start_date,
    p.planned_end_date,
    p.actual_start_date,
    p.actual_end_date,
    p.budget_allocated,
    p.budget_spent,
    
    -- Manager information
    pm.first_name || ' ' || pm.last_name as manager_name,
    po.first_name || ' ' || po.last_name as owner_name,
    
    -- Statistics
    COALESCE(task_stats.total_tasks, 0) as total_tasks,
    COALESCE(task_stats.completed_tasks, 0) as completed_tasks,
    COALESCE(task_stats.in_progress_tasks, 0) as in_progress_tasks,
    COALESCE(task_stats.overdue_tasks, 0) as overdue_tasks,
    
    -- Team size
    COALESCE(team_stats.team_size, 0) as team_size,
    COALESCE(team_stats.active_members, 0) as active_members,
    
    -- Time tracking
    COALESCE(time_stats.total_logged_hours, 0) as total_logged_hours,
    COALESCE(time_stats.billable_hours, 0) as billable_hours,
    
    -- Sprint information
    COALESCE(sprint_stats.total_sprints, 0) as total_sprints,
    COALESCE(sprint_stats.active_sprints, 0) as active_sprints,
    
    p.created_at,
    p.updated_at
FROM projects p
LEFT JOIN users pm ON p.project_manager_user_id = pm.id
LEFT JOIN users po ON p.project_owner_user_id = po.id
LEFT JOIN (
    SELECT 
        project_id,
        COUNT(*) as total_tasks,
        COUNT(CASE WHEN status = 'done' THEN 1 END) as completed_tasks,
        COUNT(CASE WHEN status = 'in_progress' THEN 1 END) as in_progress_tasks,
        COUNT(CASE WHEN due_date < CURRENT_DATE AND status NOT IN ('done', 'cancelled') THEN 1 END) as overdue_tasks
    FROM tasks 
    WHERE deleted_at IS NULL
    GROUP BY project_id
) task_stats ON p.id = task_stats.project_id
LEFT JOIN (
    SELECT 
        project_id,
        COUNT(*) as team_size,
        COUNT(CASE WHEN status = 'active' THEN 1 END) as active_members
    FROM project_members
    GROUP BY project_id
) team_stats ON p.id = team_stats.project_id
LEFT JOIN (
    SELECT 
        project_id,
        SUM(duration_hours) as total_logged_hours,
        SUM(CASE WHEN is_billable THEN duration_hours ELSE 0 END) as billable_hours
    FROM time_logs
    WHERE deleted_at IS NULL
    GROUP BY project_id
) time_stats ON p.id = time_stats.project_id
LEFT JOIN (
    SELECT 
        project_id,
        COUNT(*) as total_sprints,
        COUNT(CASE WHEN status = 'active' THEN 1 END) as active_sprints
    FROM sprints
    GROUP BY project_id
) sprint_stats ON p.id = sprint_stats.project_id
WHERE p.deleted_at IS NULL;

-- View: Task Overview with Project and Assignment Information
CREATE OR REPLACE VIEW v_task_overview AS
SELECT 
    t.id,
    t.organization_id,
    t.project_id,
    p.name as project_name,
    p.project_key,
    t.task_number,
    p.project_key || '-' || t.task_number as task_key,
    t.title,
    t.task_type,
    t.status,
    t.priority,
    t.story_points,
    t.due_date,
    t.created_date,
    t.resolved_date,
    
    -- Assignment information
    a.first_name || ' ' || a.last_name as assignee_name,
    r.first_name || ' ' || r.last_name as reporter_name,
    
    -- Sprint information
    s.name as sprint_name,
    s.sprint_number,
    
    -- Time tracking
    COALESCE(time_stats.total_logged, 0) as total_logged_hours,
    COALESCE(time_stats.remaining_estimate, t.remaining_estimate_hours) as remaining_estimate_hours,
    
    -- Dependencies
    array_length(t.depends_on_tasks, 1) as dependency_count,
    array_length(t.blocks_tasks, 1) as blocking_count,
    t.is_blocked,
    
    -- Comments count
    COALESCE(comment_stats.comment_count, 0) as comment_count,
    
    t.created_at,
    t.updated_at
FROM tasks t
JOIN projects p ON t.project_id = p.id
LEFT JOIN users a ON t.assigned_to_user_id = a.id
LEFT JOIN users r ON t.reporter_user_id = r.id
LEFT JOIN sprints s ON t.sprint_id = s.id
LEFT JOIN (
    SELECT 
        task_id,
        SUM(duration_hours) as total_logged,
        AVG(remaining_estimate_hours) as remaining_estimate
    FROM time_logs
    WHERE deleted_at IS NULL
    GROUP BY task_id
) time_stats ON t.id = time_stats.task_id
LEFT JOIN (
    SELECT 
        task_id,
        COUNT(*) as comment_count
    FROM task_comments
    WHERE deleted_at IS NULL
    GROUP BY task_id
) comment_stats ON t.id = comment_stats.task_id
WHERE t.deleted_at IS NULL;

-- View: Team Performance Overview
CREATE OR REPLACE VIEW v_team_performance AS
SELECT 
    t.id as team_id,
    t.organization_id,
    t.name as team_name,
    t.team_type,
    t.status,
    t.current_members,
    t.max_members,
    
    -- Team lead information
    tl.first_name || ' ' || tl.last_name as team_lead_name,
    
    -- Project assignments
    COALESCE(project_stats.assigned_projects, 0) as assigned_projects,
    COALESCE(project_stats.active_projects, 0) as active_projects,
    
    -- Task statistics
    COALESCE(task_stats.total_tasks, 0) as total_tasks,
    COALESCE(task_stats.completed_tasks, 0) as completed_tasks,
    COALESCE(task_stats.overdue_tasks, 0) as overdue_tasks,
    
    -- Time tracking
    COALESCE(time_stats.total_logged_hours, 0) as total_logged_hours,
    COALESCE(time_stats.avg_hours_per_member, 0) as avg_hours_per_member,
    
    -- Performance metrics
    CASE 
        WHEN COALESCE(task_stats.total_tasks, 0) > 0 
        THEN (COALESCE(task_stats.completed_tasks, 0) * 100.0) / task_stats.total_tasks
        ELSE 0 
    END as completion_rate,
    
    t.created_at,
    t.updated_at
FROM teams t
LEFT JOIN users tl ON t.team_lead_user_id = tl.id
LEFT JOIN (
    SELECT 
        tm.team_id,
        COUNT(DISTINCT pm.project_id) as assigned_projects,
        COUNT(DISTINCT CASE WHEN p.status = 'active' THEN pm.project_id END) as active_projects
    FROM team_members tm
    JOIN project_members pm ON tm.user_id = pm.user_id
    JOIN projects p ON pm.project_id = p.id
    WHERE tm.status = 'active' AND pm.status = 'active' AND p.deleted_at IS NULL
    GROUP BY tm.team_id
) project_stats ON t.id = project_stats.team_id
LEFT JOIN (
    SELECT 
        tm.team_id,
        COUNT(DISTINCT ta.id) as total_tasks,
        COUNT(DISTINCT CASE WHEN ta.status = 'done' THEN ta.id END) as completed_tasks,
        COUNT(DISTINCT CASE WHEN ta.due_date < CURRENT_DATE AND ta.status NOT IN ('done', 'cancelled') THEN ta.id END) as overdue_tasks
    FROM team_members tm
    JOIN tasks ta ON tm.user_id = ta.assigned_to_user_id
    WHERE tm.status = 'active' AND ta.deleted_at IS NULL
    GROUP BY tm.team_id
) task_stats ON t.id = task_stats.team_id
LEFT JOIN (
    SELECT 
        tm.team_id,
        SUM(tl.duration_hours) as total_logged_hours,
        AVG(tl.duration_hours) as avg_hours_per_member
    FROM team_members tm
    JOIN time_logs tl ON tm.user_id = tl.user_id
    WHERE tm.status = 'active' AND tl.deleted_at IS NULL
    GROUP BY tm.team_id
) time_stats ON t.id = time_stats.team_id
WHERE t.deleted_at IS NULL;

-- View: Sprint Performance
CREATE OR REPLACE VIEW v_sprint_performance AS
SELECT 
    s.id,
    s.organization_id,
    s.project_id,
    p.name as project_name,
    s.name as sprint_name,
    s.sprint_number,
    s.status,
    s.start_date,
    s.end_date,
    s.story_points_committed,
    s.story_points_completed,
    s.completion_percentage,
    
    -- Velocity calculation
    CASE 
        WHEN s.status = 'completed' AND s.end_date <= CURRENT_DATE
        THEN s.story_points_completed
        ELSE 0
    END as velocity_points,
    
    -- Task statistics
    COALESCE(task_stats.total_tasks, 0) as total_tasks,
    COALESCE(task_stats.completed_tasks, 0) as completed_tasks,
    COALESCE(task_stats.in_progress_tasks, 0) as in_progress_tasks,
    
    -- Time tracking
    COALESCE(time_stats.total_logged_hours, 0) as total_logged_hours,
    COALESCE(time_stats.remaining_hours, 0) as remaining_hours,
    
    -- Sprint health indicators
    CASE 
        WHEN s.end_date < CURRENT_DATE AND s.status != 'completed' THEN 'overdue'
        WHEN s.story_points_completed < (s.story_points_committed * 0.8) THEN 'at_risk'
        WHEN s.story_points_completed >= s.story_points_committed THEN 'on_track'
        ELSE 'normal'
    END as health_status,
    
    s.created_at,
    s.updated_at
FROM sprints s
JOIN projects p ON s.project_id = p.id
LEFT JOIN (
    SELECT 
        sprint_id,
        COUNT(*) as total_tasks,
        COUNT(CASE WHEN status = 'done' THEN 1 END) as completed_tasks,
        COUNT(CASE WHEN status = 'in_progress' THEN 1 END) as in_progress_tasks
    FROM tasks
    WHERE sprint_id IS NOT NULL AND deleted_at IS NULL
    GROUP BY sprint_id
) task_stats ON s.id = task_stats.sprint_id
LEFT JOIN (
    SELECT 
        t.sprint_id,
        SUM(tl.duration_hours) as total_logged_hours,
        SUM(t.remaining_estimate_hours) as remaining_hours
    FROM tasks t
    LEFT JOIN time_logs tl ON t.id = tl.task_id AND tl.deleted_at IS NULL
    WHERE t.sprint_id IS NOT NULL AND t.deleted_at IS NULL
    GROUP BY t.sprint_id
) time_stats ON s.id = time_stats.sprint_id
WHERE p.deleted_at IS NULL;

-- =====================================================
-- ADDITIONAL UTILITY FUNCTIONS
-- =====================================================

-- Function to update project health status automatically
CREATE OR REPLACE FUNCTION update_project_health_status()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    project_record RECORD;
    health_score INTEGER;
    new_health_status VARCHAR(20);
    updated_count INTEGER := 0;
BEGIN
    -- Iterate through all active projects
    FOR project_record IN 
        SELECT * FROM projects 
        WHERE status IN ('active', 'planning') AND deleted_at IS NULL
    LOOP
        health_score := 100;
        
        -- Check timeline health
        IF project_record.planned_end_date IS NOT NULL AND project_record.planned_end_date < CURRENT_DATE AND project_record.status != 'completed' THEN
            health_score := health_score - 30;
        END IF;
        
        -- Check budget health
        IF project_record.budget_allocated > 0 AND project_record.budget_spent > project_record.budget_allocated * 0.9 THEN
            health_score := health_score - 20;
        END IF;
        
        -- Check completion vs timeline
        IF project_record.completion_percentage < 50 AND 
           project_record.planned_end_date IS NOT NULL AND 
           project_record.planned_end_date <= CURRENT_DATE + INTERVAL '30 days' THEN
            health_score := health_score - 25;
        END IF;
        
        -- Check for blockers
        IF EXISTS (
            SELECT 1 FROM tasks 
            WHERE project_id = project_record.id AND is_blocked = TRUE AND status NOT IN ('done', 'cancelled')
        ) THEN
            health_score := health_score - 15;
        END IF;
        
        -- Determine health status
        IF health_score >= 80 THEN
            new_health_status := 'green';
        ELSIF health_score >= 60 THEN
            new_health_status := 'yellow';
        ELSE
            new_health_status := 'red';
        END IF;
        
        -- Update project if health status changed
        UPDATE projects 
        SET health_status = new_health_status,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = project_record.id 
        AND health_status != new_health_status;
        
        IF FOUND THEN
            updated_count := updated_count + 1;
        END IF;
    END LOOP;
    
    RETURN updated_count;
END;
$$;

-- Function to archive completed projects
CREATE OR REPLACE FUNCTION archive_completed_projects()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    archived_count INTEGER;
BEGIN
    -- Archive projects that have been completed for more than 90 days
    UPDATE projects
    SET status = 'archived',
        updated_at = CURRENT_TIMESTAMP
    WHERE status = 'completed'
    AND actual_end_date IS NOT NULL
    AND actual_end_date < CURRENT_DATE - INTERVAL '90 days';
    
    GET DIAGNOSTICS archived_count = ROW_COUNT;
    
    RETURN archived_count;
END;
$$;

-- Function to cleanup old time logs
CREATE OR REPLACE FUNCTION cleanup_old_time_logs()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    -- Delete time logs older than 7 years (for compliance)
    DELETE FROM time_logs
    WHERE created_at < CURRENT_TIMESTAMP - INTERVAL '7 years'
    AND status IN ('approved', 'invoiced');
    
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    
    -- Update related task time spent
    UPDATE tasks
    SET time_spent_hours = (
        SELECT COALESCE(SUM(duration_hours), 0)
        FROM time_logs
        WHERE task_id = tasks.id AND deleted_at IS NULL
    )
    WHERE id IN (
        SELECT DISTINCT task_id 
        FROM time_logs 
        WHERE created_at >= CURRENT_TIMESTAMP - INTERVAL '7 years'
    );
    
    RETURN deleted_count;
END;
$$;

-- =====================================================
-- COMMENTS FOR DOCUMENTATION
-- =====================================================

COMMENT ON TABLE project_templates IS 'Reusable project templates with default configurations and workflows';
COMMENT ON TABLE teams IS 'Organizational teams with hierarchy, members, and performance tracking';
COMMENT ON TABLE team_members IS 'Team membership with roles, permissions, and performance metrics';
COMMENT ON TABLE projects IS 'Core project management with comprehensive tracking and analytics';
COMMENT ON TABLE project_members IS 'Project team assignments with roles and access control';
COMMENT ON TABLE sprints IS 'Agile sprint management with velocity tracking and burndown data';
COMMENT ON TABLE tasks IS 'Work items with full lifecycle tracking, dependencies, and time estimation';
COMMENT ON TABLE task_dependencies IS 'Task relationships and dependency management with impact tracking';
COMMENT ON TABLE task_comments IS 'Task discussions, updates, and activity tracking with rich content support';
COMMENT ON TABLE time_logs IS 'Detailed time tracking with billing, approval, and reporting capabilities';
COMMENT ON TABLE milestones IS 'Project milestones with deliverables, dependencies, and business impact tracking';
COMMENT ON TABLE project_phases IS 'Waterfall/hybrid project phases with gate controls and resource allocation';
COMMENT ON TABLE kanban_boards IS 'Customizable kanban boards with workflow configuration';
COMMENT ON TABLE kanban_columns IS 'Workflow columns with WIP limits and automation rules';

-- Key column comments
COMMENT ON COLUMN projects.project_key IS 'Unique short identifier for the project (e.g., PROJ, DEV, MKT)';
COMMENT ON COLUMN tasks.task_number IS 'Sequential task number within project for reference (e.g., PROJ-123)';
COMMENT ON COLUMN teams.hierarchy_path IS 'Materialized path for efficient team hierarchy queries using ltree';
COMMENT ON COLUMN sprints.burndown_data IS 'Daily burndown chart data stored as JSONB array';
COMMENT ON COLUMN time_logs.is_billable IS 'Whether this time entry should be included in client billing';

-- Function comments
COMMENT ON FUNCTION create_project_with_defaults IS 'Creates a new project with default kanban board, columns, and optional template application';
COMMENT ON FUNCTION get_project_stats IS 'Returns comprehensive project statistics including tasks, time, team size, and sprints';
COMMENT ON FUNCTION assign_user_to_project IS 'Assigns a user to a project with specified role and validates organization membership';
COMMENT ON FUNCTION update_project_health_status IS 'Automatically calculates and updates health status for all active projects based on timeline, budget, and progress';

-- =====================================================
-- END OF PROJECT MANAGEMENT SCHEMA
-- =====================================================
