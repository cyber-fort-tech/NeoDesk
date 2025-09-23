-- =====================================================
-- NeoDesk Enterprise Platform - Project Permissions & Initial Data
-- File: backend/database/schema/06h_project_permissions_data.sql
-- Purpose: Project management permissions and initial seed data
-- Dependencies: 03_rbac.sql, 06a_project_core_tables.sql
-- =====================================================

-- =====================================================
-- PROJECT MANAGEMENT PERMISSIONS
-- =====================================================

-- Add project-specific permissions to the permissions table
INSERT INTO permissions (organization_id, permission_key, display_name, description, module, category, resource_type, action_type, scope_level, risk_level, business_impact) VALUES
    -- Project Management Permissions
    (NULL, 'projects.create', 'Create Projects', 'Create new projects', 'projects', 'management', 'project', 'create', 'organization', 'low', 'medium'),
    (NULL, 'projects.view.all', 'View All Projects', 'View all projects in organization', 'projects', 'management', 'project', 'read', 'organization', 'low', 'low'),
    (NULL, 'projects.view.assigned', 'View Assigned Projects', 'View only assigned projects', 'projects', 'collaboration', 'project', 'read', 'project', 'low', 'low'),
    (NULL, 'projects.edit', 'Edit Projects', 'Edit project information and settings', 'projects', 'management', 'project', 'update', 'project', 'medium', 'medium'),
    (NULL, 'projects.delete', 'Delete Projects', 'Delete projects and all associated data', 'projects', 'management', 'project', 'delete', 'project', 'high', 'high'),
    (NULL, 'projects.archive', 'Archive Projects', 'Archive completed or cancelled projects', 'projects', 'management', 'project', 'archive', 'project', 'medium', 'low'),
    (NULL, 'projects.manage.members', 'Manage Project Members', 'Add and remove project team members', 'projects', 'management', 'project', 'manage', 'project', 'medium', 'medium'),
    (NULL, 'projects.manage.settings', 'Manage Project Settings', 'Configure project settings and workflows', 'projects', 'management', 'project', 'manage', 'project', 'medium', 'medium'),
    (NULL, 'projects.manage.budget', 'Manage Project Budget', 'View and modify project budget information', 'projects', 'management', 'project', 'manage', 'project', 'high', 'high'),
    (NULL, 'projects.export', 'Export Project Data', 'Export project data and reports', 'projects', 'reporting', 'project', 'export', 'project', 'low', 'low'),

    -- Task Management Permissions
    (NULL, 'tasks.create', 'Create Tasks', 'Create new tasks', 'projects', 'collaboration', 'task', 'create', 'project', 'low', 'low'),
    (NULL, 'tasks.view.all', 'View All Tasks', 'View all tasks in accessible projects', 'projects', 'collaboration', 'task', 'read', 'project', 'low', 'low'),
    (NULL, 'tasks.view.assigned', 'View Assigned Tasks', 'View only assigned tasks', 'projects', 'collaboration', 'task', 'read', 'individual', 'low', 'low'),
    (NULL, 'tasks.edit', 'Edit Tasks', 'Edit task information and properties', 'projects', 'collaboration', 'task', 'update', 'project', 'low', 'low'),
    (NULL, 'tasks.edit.own', 'Edit Own Tasks', 'Edit only tasks assigned to self', 'projects', 'collaboration', 'task', 'update', 'individual', 'low', 'low'),
    (NULL, 'tasks.delete', 'Delete Tasks', 'Delete tasks', 'projects', 'collaboration', 'task', 'delete', 'project', 'medium', 'low'),
    (NULL, 'tasks.assign', 'Assign Tasks', 'Assign tasks to team members', 'projects', 'management', 'task', 'assign', 'project', 'low', 'low'),
    (NULL, 'tasks.manage.dependencies', 'Manage Task Dependencies', 'Create and manage task dependencies', 'projects', 'management', 'task', 'manage', 'project', 'medium', 'medium'),
    (NULL, 'tasks.change.status', 'Change Task Status', 'Update task status and workflow', 'projects', 'collaboration', 'task', 'update', 'project', 'low', 'low'),
    (NULL, 'tasks.bulk.operations', 'Bulk Task Operations', 'Perform bulk operations on multiple tasks', 'projects', 'management', 'task', 'manage', 'project', 'medium', 'medium'),

    -- Sprint Management Permissions
    (NULL, 'sprints.create', 'Create Sprints', 'Create and plan sprints', 'projects', 'management', 'sprint', 'create', 'project', 'low', 'medium'),
    (NULL, 'sprints.edit', 'Edit Sprints', 'Edit sprint information and timeline', 'projects', 'management', 'sprint', 'update', 'project', 'medium', 'medium'),
    (NULL, 'sprints.delete', 'Delete Sprints', 'Delete sprints', 'projects', 'management', 'sprint', 'delete', 'project', 'high', 'medium'),
    (NULL, 'sprints.manage', 'Manage Sprints', 'Manage sprint lifecycle and planning', 'projects', 'management', 'sprint', 'manage', 'project', 'medium', 'medium'),
    (NULL, 'sprints.view', 'View Sprints', 'View sprint information and metrics', 'projects', 'collaboration', 'sprint', 'read', 'project', 'low', 'low'),
    (NULL, 'sprints.planning', 'Sprint Planning', 'Participate in sprint planning activities', 'projects', 'management', 'sprint', 'manage', 'project', 'low', 'medium'),
    (NULL, 'sprints.reports', 'Sprint Reports', 'View sprint reports and analytics', 'projects', 'reporting', 'sprint', 'read', 'project', 'low', 'low'),

    -- Time Tracking Permissions
    (NULL, 'time.log', 'Log Time', 'Log time against tasks', 'projects', 'collaboration', 'time_log', 'create', 'individual', 'low', 'low'),
    (NULL, 'time.edit.own', 'Edit Own Time Logs', 'Edit own time tracking entries', 'projects', 'collaboration', 'time_log', 'update', 'individual', 'low', 'low'),
    (NULL, 'time.delete.own', 'Delete Own Time Logs', 'Delete own time tracking entries', 'projects', 'collaboration', 'time_log', 'delete', 'individual', 'medium', 'low'),
    (NULL, 'time.view.own', 'View Own Time Logs', 'View own time tracking entries', 'projects', 'collaboration', 'time_log', 'read', 'individual', 'low', 'low'),
    (NULL, 'time.view.team', 'View Team Time Logs', 'View team time tracking entries', 'projects', 'management', 'time_log', 'read', 'team', 'medium', 'low'),
    (NULL, 'time.view.all', 'View All Time Logs', 'View all time tracking entries in organization', 'projects', 'management', 'time_log', 'read', 'organization', 'high', 'medium'),
    (NULL, 'time.approve', 'Approve Time Logs', 'Approve time entries for billing', 'projects', 'management', 'time_log', 'approve', 'project', 'medium', 'medium'),
    (NULL, 'time.reports', 'Time Reports', 'Generate time tracking reports', 'projects', 'reporting', 'time_log', 'read', 'project', 'low', 'low'),

    -- Team Management Permissions
    (NULL, 'teams.create', 'Create Teams', 'Create new teams', 'teams', 'management', 'team', 'create', 'organization', 'low', 'medium'),
    (NULL, 'teams.view.all', 'View All Teams', 'View all teams in organization', 'teams', 'management', 'team', 'read', 'organization', 'low', 'low'),
    (NULL, 'teams.view.own', 'View Own Teams', 'View teams user is member of', 'teams', 'collaboration', 'team', 'read', 'individual', 'low', 'low'),
    (NULL, 'teams.edit', 'Edit Teams', 'Edit team information and settings', 'teams', 'management', 'team', 'update', 'team', 'medium', 'medium'),
    (NULL, 'teams.delete', 'Delete Teams', 'Delete teams', 'teams', 'management', 'team', 'delete', 'team', 'high', 'medium'),
    (NULL, 'teams.manage.members', 'Manage Team Members', 'Add and remove team members', 'teams', 'management', 'team', 'manage', 'team', 'medium', 'medium'),
    (NULL, 'teams.manage.hierarchy', 'Manage Team Hierarchy', 'Create and manage team hierarchies', 'teams', 'management', 'team', 'manage', 'organization', 'medium', 'medium'),

    -- Milestone & Phase Permissions
    (NULL, 'milestones.create', 'Create Milestones', 'Create project milestones', 'projects', 'management', 'milestone', 'create', 'project', 'low', 'medium'),
    (NULL, 'milestones.edit', 'Edit Milestones', 'Edit milestone information', 'projects', 'management', 'milestone', 'update', 'project', 'medium', 'medium'),
    (NULL, 'milestones.delete', 'Delete Milestones', 'Delete milestones', 'projects', 'management', 'milestone', 'delete', 'project', 'high', 'medium'),
    (NULL, 'milestones.view', 'View Milestones', 'View milestone information', 'projects', 'collaboration', 'milestone', 'read', 'project', 'low', 'low'),
    (NULL, 'phases.manage', 'Manage Project Phases', 'Create and manage project phases', 'projects', 'management', 'phase', 'manage', 'project', 'medium', 'medium'),

    -- Kanban & Board Permissions
    (NULL, 'boards.create', 'Create Boards', 'Create kanban boards', 'projects', 'management', 'board', 'create', 'project', 'low', 'low'),
    (NULL, 'boards.edit', 'Edit Boards', 'Edit board configuration', 'projects', 'management', 'board', 'update', 'project', 'medium', 'low'),
    (NULL, 'boards.delete', 'Delete Boards', 'Delete kanban boards', 'projects', 'management', 'board', 'delete', 'project', 'high', 'low'),
    (NULL, 'boards.view', 'View Boards', 'View kanban boards', 'projects', 'collaboration', 'board', 'read', 'project', 'low', 'low'),

    -- Reporting & Analytics Permissions
    (NULL, 'reports.project', 'Project Reports', 'Generate project reports and analytics', 'projects', 'reporting', 'report', 'read', 'project', 'low', 'low'),
    (NULL, 'reports.team', 'Team Reports', 'Generate team performance reports', 'projects', 'reporting', 'report', 'read', 'team', 'medium', 'low'),
    (NULL, 'reports.organization', 'Organization Reports', 'Generate organization-wide reports', 'projects', 'reporting', 'report', 'read', 'organization', 'high', 'medium'),
    (NULL, 'analytics.view', 'View Analytics', 'Access project analytics dashboards', 'projects', 'reporting', 'analytics', 'read', 'project', 'low', 'low'),
    (NULL, 'analytics.advanced', 'Advanced Analytics', 'Access advanced analytics and insights', 'projects', 'reporting', 'analytics', 'read', 'organization', 'medium', 'medium')

ON CONFLICT (organization_id, permission_key) DO NOTHING;

-- =====================================================
-- PROJECT TEMPLATES SEED DATA
-- =====================================================

-- Create default project templates
INSERT INTO project_templates (organization_id, name, display_name, description, template_category, is_system_template, default_settings, workflow_config, default_phases) VALUES
    (NULL, 'software_development', 'Software Development', 'Standard software development project with agile methodology', 'software', TRUE,
     '{"methodology": "agile", "time_tracking_required": true, "auto_assign_tasks": false, "auto_close_completed_tasks": false}',
     '{"default_columns": ["Backlog", "To Do", "In Progress", "Review", "Testing", "Done"], "wip_limits": {"In Progress": 5, "Review": 3, "Testing": 2}}',
     '[{"name": "Planning", "type": "planning", "description": "Project planning and requirements gathering"}, {"name": "Development", "type": "development", "description": "Core development work"}, {"name": "Testing", "type": "testing", "description": "Quality assurance and testing"}, {"name": "Deployment", "type": "deployment", "description": "Release and deployment activities"}]'),
    
    (NULL, 'marketing_campaign', 'Marketing Campaign', 'Marketing campaign project template with creative workflow', 'marketing', TRUE,
     '{"methodology": "kanban", "time_tracking_required": false, "auto_assign_tasks": true, "auto_close_completed_tasks": true}',
     '{"default_columns": ["Ideas", "Planning", "Creation", "Review", "Approved", "Live"], "wip_limits": {"Creation": 3, "Review": 2}}',
     '[{"name": "Strategy", "type": "planning", "description": "Campaign strategy and planning"}, {"name": "Creative", "type": "development", "description": "Creative asset development"}, {"name": "Launch", "type": "deployment", "description": "Campaign launch and monitoring"}]'),
    
    (NULL, 'research_project', 'Research Project', 'Research and analysis project template', 'research', TRUE,
     '{"methodology": "waterfall", "time_tracking_required": true, "auto_assign_tasks": false, "auto_close_completed_tasks": false}',
     '{"default_columns": ["Research", "Analysis", "Documentation", "Review", "Complete"], "wip_limits": {"Analysis": 2, "Documentation": 1}}',
     '[{"name": "Literature Review", "type": "planning", "description": "Background research and literature review"}, {"name": "Data Collection", "type": "development", "description": "Primary data collection activities"}, {"name": "Analysis", "type": "development", "description": "Data analysis and interpretation"}, {"name": "Report", "type": "closure", "description": "Final report writing and presentation"}]'),
    
    (NULL, 'operations_project', 'Operations Project', 'Operational improvement project template', 'operations', TRUE,
     '{"methodology": "hybrid", "time_tracking_required": true, "auto_assign_tasks": false, "auto_close_completed_tasks": false}',
     '{"default_columns": ["Backlog", "Planning", "Implementation", "Testing", "Done"], "wip_limits": {"Implementation": 4, "Testing": 2}}',
     '[{"name": "Assessment", "type": "planning", "description": "Current state assessment"}, {"name": "Implementation", "type": "development", "description": "Process implementation"}, {"name": "Validation", "type": "testing", "description": "Results validation and optimization"}]'),
    
    (NULL, 'product_launch', 'Product Launch', 'Product launch project with cross-functional coordination', 'software', TRUE,
     '{"methodology": "hybrid", "time_tracking_required": true, "auto_assign_tasks": false, "auto_close_completed_tasks": false}',
     '{"default_columns": ["Backlog", "Development", "QA", "Staging", "Ready", "Live"], "wip_limits": {"Development": 8, "QA": 4, "Staging": 2}}',
     '[{"name": "Pre-Launch", "type": "planning", "description": "Launch preparation and coordination"}, {"name": "Launch", "type": "deployment", "description": "Product launch execution"}, {"name": "Post-Launch", "type": "closure", "description": "Launch monitoring and optimization"}]'),

    (NULL, 'event_management', 'Event Management', 'Event planning and execution project template', 'operations', TRUE,
     '{"methodology": "waterfall", "time_tracking_required": false, "auto_assign_tasks": true, "auto_close_completed_tasks": true}',
     '{"default_columns": ["Planning", "Coordination", "Execution", "Follow-up", "Complete"], "wip_limits": {"Coordination": 6, "Execution": 4}}',
     '[{"name": "Planning", "type": "planning", "description": "Event planning and logistics"}, {"name": "Execution", "type": "development", "description": "Event execution"}, {"name": "Wrap-up", "type": "closure", "description": "Post-event activities and analysis"}]')

ON CONFLICT (organization_id, name) DO NOTHING;

-- =====================================================
-- SYSTEM ROLES WITH PROJECT PERMISSIONS
-- =====================================================

-- Update system roles to include project management permissions
INSERT INTO role_permissions (role_id, permission_id) 
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.organization_id IS NULL 
AND p.organization_id IS NULL
AND r.role_key = 'super_admin'
AND p.permission_key LIKE 'projects.%'
OR p.permission_key LIKE 'tasks.%'
OR p.permission_key LIKE 'sprints.%'
OR p.permission_key LIKE 'time.%'
OR p.permission_key LIKE 'teams.%'
OR p.permission_key LIKE 'milestones.%'
OR p.permission_key LIKE 'phases.%'
OR p.permission_key LIKE 'boards.%'
OR p.permission_key LIKE 'reports.%'
OR p.permission_key LIKE 'analytics.%'
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- Project Manager role permissions
INSERT INTO role_permissions (role_id, permission_id) 
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.organization_id IS NULL 
AND p.organization_id IS NULL
AND r.role_key = 'project_manager'
AND (
    p.permission_key IN (
        'projects.create', 'projects.view.all', 'projects.edit', 'projects.archive',
        'projects.manage.members', 'projects.manage.settings', 'projects.export',
        'tasks.create', 'tasks.view.all', 'tasks.edit', 'tasks.assign', 'tasks.manage.dependencies',
        'tasks.change.status', 'tasks.bulk.operations',
        'sprints.create', 'sprints.edit', 'sprints.manage', 'sprints.view', 'sprints.planning', 'sprints.reports',
        'time.view.team', 'time.approve', 'time.reports',
        'teams.view.all', 'teams.manage.members',
        'milestones.create', 'milestones.edit', 'milestones.view', 'phases.manage',
        'boards.create', 'boards.edit', 'boards.view',
        'reports.project', 'reports.team', 'analytics.view'
    )
)
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- Team Lead role permissions
INSERT INTO role_permissions (role_id, permission_id) 
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.organization_id IS NULL 
AND p.organization_id IS NULL
AND r.role_key = 'team_lead'
AND (
    p.permission_key IN (
        'projects.view.assigned', 'projects.edit',
        'tasks.create', 'tasks.view.all', 'tasks.edit', 'tasks.assign', 'tasks.change.status',
        'sprints.view', 'sprints.planning', 'sprints.reports',
        'time.view.team', 'time.reports',
        'teams.view.own', 'teams.manage.members',
        'milestones.view', 'boards.view',
        'reports.project', 'analytics.view'
    )
)
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- Developer role permissions
INSERT INTO role_permissions (role_id, permission_id) 
SELECT r.id, p.id
FROM roles r, permissions p
WHERE r.organization_id IS NULL 
AND p.organization_id IS NULL
AND r.role_key = 'developer'
AND (
    p.permission_key IN (
        'projects.view.assigned',
        'tasks.create', 'tasks.view.all', 'tasks.edit.own', 'tasks.change.status',
        'sprints.view',
        'time.log', 'time.edit.own', 'time.view.own',
        'teams.view.own',
        'milestones.view', 'boards.view'
    )
)
ON CONFLICT (role_id, permission_id) DO NOTHING;

-- =====================================================
-- WORKFLOW STATUS CONFIGURATIONS
-- =====================================================

-- Create workflow status mapping table for future use
CREATE TABLE IF NOT EXISTS workflow_statuses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,
    
    -- Status Identity
    status_key VARCHAR(50) NOT NULL,
    display_name VARCHAR(100) NOT NULL,
    description TEXT,
    
    -- Workflow Properties
    status_type VARCHAR(20) NOT NULL, -- 'todo', 'in_progress', 'review', 'done', 'cancelled'
    is_initial BOOLEAN DEFAULT FALSE,
    is_final BOOLEAN DEFAULT FALSE,
    color VARCHAR(7) DEFAULT '#6B7280',
    icon VARCHAR(50),
    
    -- Automation
    auto_assign_to UUID REFERENCES users(id),
    auto_notify_users UUID[],
    
    -- Metadata
    sort_order INTEGER DEFAULT 0,
    metadata JSONB DEFAULT '{}',
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by_user_id UUID REFERENCES users(id),

    -- Constraints
    CONSTRAINT check_status_type CHECK (status_type IN ('todo', 'in_progress', 'review', 'done', 'cancelled')),
    
    -- Unique constraints
    UNIQUE(organization_id, status_key)
);

-- Enable RLS
ALTER TABLE workflow_statuses ENABLE ROW LEVEL SECURITY;

-- Create organization isolation policy
CREATE POLICY org_isolation_workflow_statuses ON workflow_statuses
FOR ALL USING (
    organization_id IS NULL OR
    organization_id = current_setting('app.current_organization_id', true)::UUID
);

-- Add default workflow statuses
INSERT INTO workflow_statuses (organization_id, status_key, display_name, description, status_type, is_initial, is_final, color, sort_order) VALUES
    (NULL, 'todo', 'To Do', 'Task is ready to be worked on', 'todo', TRUE, FALSE, '#6B7280', 1),
    (NULL, 'in_progress', 'In Progress', 'Task is actively being worked on', 'in_progress', FALSE, FALSE, '#3B82F6', 2),
    (NULL, 'review', 'Review', 'Task is ready for review', 'review', FALSE, FALSE, '#F59E0B', 3),
    (NULL, 'testing', 'Testing', 'Task is being tested', 'review', FALSE, FALSE, '#8B5CF6', 4),
    (NULL, 'done', 'Done', 'Task is completed', 'done', FALSE, TRUE, '#10B981', 5),
    (NULL, 'cancelled', 'Cancelled', 'Task was cancelled', 'cancelled', FALSE, TRUE, '#EF4444', 6)
ON CONFLICT (organization_id, status_key) DO NOTHING;

-- =====================================================
-- END OF PROJECT PERMISSIONS & DATA
-- =====================================================