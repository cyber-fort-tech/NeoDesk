-- =====================================================
-- NeoDesk Enterprise Platform - Tasks & Sprints
-- File: backend/database/schema/06b_project_tasks_sprints.sql
-- Purpose: Task management, sprints, and agile features
-- Dependencies: 06a_project_core_tables.sql
-- =====================================================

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
-- ROW LEVEL SECURITY SETUP
-- =====================================================

-- Enable RLS on all task-related tables
ALTER TABLE sprints ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_dependencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE time_logs ENABLE ROW LEVEL SECURITY;

-- FIXED: Create organization isolation policies with proper $$ syntax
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

-- =====================================================
-- END OF TASKS & SPRINTS SCHEMA
-- =====================================================
