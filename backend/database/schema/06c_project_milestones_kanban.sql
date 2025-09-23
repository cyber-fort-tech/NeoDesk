-- =====================================================
-- NeoDesk Enterprise Platform - Milestones & Kanban
-- File: backend/database/schema/06c_project_milestones_kanban.sql
-- Purpose: Project milestones, phases, and kanban board management
-- Dependencies: 06a_project_core_tables.sql, 06b_project_tasks_sprints.sql
-- =====================================================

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

-- Enable RLS on milestone and kanban tables
ALTER TABLE milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE project_phases ENABLE ROW LEVEL SECURITY;
ALTER TABLE kanban_boards ENABLE ROW LEVEL SECURITY;
ALTER TABLE kanban_columns ENABLE ROW LEVEL SECURITY;

-- FIXED: Create organization isolation policies with proper $$ syntax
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
-- END OF MILESTONES & KANBAN SCHEMA
-- =====================================================
