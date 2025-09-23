-- =====================================================
-- NeoDesk Enterprise Platform - Project Analytics Views
-- File: backend/database/schema/06i_project_analytics_views.sql
-- Purpose: Analytics views and reporting tables for project management
-- Dependencies: 06a_project_core_tables.sql, 06b_project_tasks_sprints.sql, 06c_project_milestones_kanban.sql
-- =====================================================

-- =====================================================
-- PROJECT OVERVIEW ANALYTICS
-- =====================================================

-- View: Project Overview with Statistics
CREATE OR REPLACE VIEW v_project_overview AS
SELECT 
    p.id,
    p.organization_id,
    p.name,
    p.project_key,
    p.status,
    p.health_status,
    p.completion_percentage,
    p.project_manager_user_id,
    pm.first_name || ' ' || pm.last_name as project_manager_name,
    p.project_owner_user_id,
    po.first_name || ' ' || po.last_name as project_owner_name,
    p.planned_start_date,
    p.planned_end_date,
    p.actual_start_date,
    p.actual_end_date,
    p.budget_allocated,
    p.budget_spent,
    p.project_type,
    p.methodology,
    p.priority,
    p.business_priority,
    
    -- Task Statistics
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id AND t.deleted_at IS NULL) as total_tasks,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id AND t.status = 'done' AND t.deleted_at IS NULL) as completed_tasks,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id AND t.status = 'in_progress' AND t.deleted_at IS NULL) as in_progress_tasks,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id AND t.due_date < CURRENT_DATE AND t.status NOT IN ('done', 'cancelled') AND t.deleted_at IS NULL) as overdue_tasks,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id AND t.is_blocked = TRUE AND t.status NOT IN ('done', 'cancelled') AND t.deleted_at IS NULL) as blocked_tasks,
    
    -- Story Points
    (SELECT COALESCE(SUM(t.story_points), 0) FROM tasks t WHERE t.project_id = p.id AND t.deleted_at IS NULL) as total_story_points,
    (SELECT COALESCE(SUM(t.story_points), 0) FROM tasks t WHERE t.project_id = p.id AND t.status = 'done' AND t.deleted_at IS NULL) as completed_story_points,
    
    -- Team Statistics
    (SELECT COUNT(*) FROM project_members pm WHERE pm.project_id = p.id AND pm.status = 'active') as team_size,
    (SELECT STRING_AGG(DISTINCT u.first_name || ' ' || u.last_name, ', ') 
     FROM project_members pm2 
     JOIN users u ON pm2.user_id = u.id 
     WHERE pm2.project_id = p.id AND pm2.status = 'active') as team_members,
    
    -- Sprint Statistics
    (SELECT COUNT(*) FROM sprints s WHERE s.project_id = p.id AND s.status = 'active') as active_sprints,
    (SELECT COUNT(*) FROM sprints s WHERE s.project_id = p.id AND s.status = 'completed') as completed_sprints,
    (SELECT AVG(s.story_points_completed) FROM sprints s WHERE s.project_id = p.id AND s.status = 'completed') as avg_sprint_velocity,
    
    -- Time Tracking
    (SELECT COALESCE(SUM(tl.duration_hours), 0) FROM time_logs tl WHERE tl.project_id = p.id AND tl.deleted_at IS NULL) as total_time_logged,
    (SELECT COALESCE(SUM(tl.duration_hours), 0) FROM time_logs tl WHERE tl.project_id = p.id AND tl.is_billable = TRUE AND tl.deleted_at IS NULL) as billable_time_logged,
    
    -- Milestone Statistics
    (SELECT COUNT(*) FROM milestones m WHERE m.project_id = p.id) as total_milestones,
    (SELECT COUNT(*) FROM milestones m WHERE m.project_id = p.id AND m.status = 'completed') as completed_milestones,
    (SELECT COUNT(*) FROM milestones m WHERE m.project_id = p.id AND m.status = 'overdue') as overdue_milestones,
    
    -- Recent Activity
    p.updated_at as last_activity,
    (SELECT MAX(t.updated_at) FROM tasks t WHERE t.project_id = p.id AND t.deleted_at IS NULL) as last_task_activity,
    
    -- Health Indicators
    CASE 
        WHEN p.planned_end_date IS NOT NULL AND p.planned_end_date < CURRENT_DATE AND p.status NOT IN ('completed', 'cancelled') THEN TRUE
        ELSE FALSE
    END as is_overdue,
    
    CASE 
        WHEN p.budget_allocated > 0 THEN ROUND((p.budget_spent / p.budget_allocated * 100), 2)
        ELSE 0
    END as budget_utilization_percentage,
    
    -- Progress Indicators
    CASE 
        WHEN p.planned_start_date IS NOT NULL AND p.planned_end_date IS NOT NULL THEN
            CASE 
                WHEN CURRENT_DATE < p.planned_start_date THEN 0
                WHEN CURRENT_DATE > p.planned_end_date THEN 100
                ELSE ROUND(((CURRENT_DATE - p.planned_start_date)::numeric / (p.planned_end_date - p.planned_start_date)::numeric * 100), 2)
            END
        ELSE NULL
    END as schedule_progress_percentage,
    
    -- Risk Indicators
    CASE 
        WHEN p.completion_percentage < 50 AND p.planned_end_date < CURRENT_DATE + INTERVAL '30 days' THEN 'high'
        WHEN EXISTS (SELECT 1 FROM tasks t WHERE t.project_id = p.id AND t.is_blocked = TRUE AND t.status NOT IN ('done', 'cancelled')) THEN 'medium'
        WHEN p.budget_allocated > 0 AND p.budget_spent > p.budget_allocated * 0.9 THEN 'medium'
        ELSE 'low'
    END as risk_level

FROM projects p
LEFT JOIN users pm ON p.project_manager_user_id = pm.id
LEFT JOIN users po ON p.project_owner_user_id = po.id
WHERE p.deleted_at IS NULL;

-- =====================================================
-- TASK ANALYTICS VIEWS
-- =====================================================

-- View: Task Summary by Project
CREATE OR REPLACE VIEW v_task_summary_by_project AS
SELECT 
    t.project_id,
    t.organization_id,
    p.name as project_name,
    p.project_key,
    
    -- Task Counts by Status
    COUNT(*) as total_tasks,
    COUNT(CASE WHEN t.status = 'todo' THEN 1 END) as todo_tasks,
    COUNT(CASE WHEN t.status = 'in_progress' THEN 1 END) as in_progress_tasks,
    COUNT(CASE WHEN t.status = 'review' THEN 1 END) as review_tasks,
    COUNT(CASE WHEN t.status = 'testing' THEN 1 END) as testing_tasks,
    COUNT(CASE WHEN t.status = 'done' THEN 1 END) as completed_tasks,
    COUNT(CASE WHEN t.status = 'cancelled' THEN 1 END) as cancelled_tasks,
    
    -- Priority Breakdown
    COUNT(CASE WHEN t.priority = 'critical' THEN 1 END) as critical_tasks,
    COUNT(CASE WHEN t.priority = 'high' THEN 1 END) as high_priority_tasks,
    COUNT(CASE WHEN t.priority = 'medium' THEN 1 END) as medium_priority_tasks,
    COUNT(CASE WHEN t.priority = 'low' THEN 1 END) as low_priority_tasks,
    
    -- Type Breakdown
    COUNT(CASE WHEN t.task_type = 'epic' THEN 1 END) as epic_count,
    COUNT(CASE WHEN t.task_type = 'story' THEN 1 END) as story_count,
    COUNT(CASE WHEN t.task_type = 'task' THEN 1 END) as task_count,
    COUNT(CASE WHEN t.task_type = 'bug' THEN 1 END) as bug_count,
    COUNT(CASE WHEN t.task_type = 'improvement' THEN 1 END) as improvement_count,
    
    -- Timing Analysis
    COUNT(CASE WHEN t.due_date < CURRENT_DATE AND t.status NOT IN ('done', 'cancelled') THEN 1 END) as overdue_tasks,
    COUNT(CASE WHEN t.due_date BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL '7 days' AND t.status NOT IN ('done', 'cancelled') THEN 1 END) as due_this_week,
    COUNT(CASE WHEN t.due_date BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL '30 days' AND t.status NOT IN ('done', 'cancelled') THEN 1 END) as due_this_month,
    COUNT(CASE WHEN t.is_blocked = TRUE AND t.status NOT IN ('done', 'cancelled') THEN 1 END) as blocked_tasks,
    
    -- Effort Tracking
    COALESCE(SUM(t.story_points), 0) as total_story_points,
    COALESCE(SUM(CASE WHEN t.status = 'done' THEN t.story_points END), 0) as completed_story_points,
    COALESCE(SUM(t.original_estimate_hours), 0) as total_estimated_hours,
    COALESCE(SUM(t.time_spent_hours), 0) as total_time_spent,
    COALESCE(AVG(CASE WHEN t.status = 'done' AND t.original_estimate_hours > 0 AND t.time_spent_hours > 0 
                     THEN t.time_spent_hours / t.original_estimate_hours END), 0) as avg_estimation_accuracy,
    
    -- Recent Activity
    MAX(t.updated_at) as last_task_update,
    COUNT(CASE WHEN t.created_at >= CURRENT_DATE - INTERVAL '7 days' THEN 1 END) as tasks_created_this_week,
    COUNT(CASE WHEN t.status = 'done' AND t.resolved_date >= CURRENT_DATE - INTERVAL '7 days' THEN 1 END) as tasks_completed_this_week,
    COUNT(CASE WHEN t.created_at >= CURRENT_DATE - INTERVAL '30 days' THEN 1 END) as tasks_created_this_month,
    COUNT(CASE WHEN t.status = 'done' AND t.resolved_date >= CURRENT_DATE - INTERVAL '30 days' THEN 1 END) as tasks_completed_this_month,
    
    -- Performance Metrics
    CASE WHEN COUNT(*) > 0 THEN ROUND((COUNT(CASE WHEN t.status = 'done' THEN 1 END)::decimal / COUNT(*) * 100), 2) ELSE 0 END as completion_rate,
    CASE WHEN SUM(t.story_points) > 0 THEN ROUND((SUM(CASE WHEN t.status = 'done' THEN t.story_points END)::decimal / SUM(t.story_points) * 100), 2) ELSE 0 END as story_points_completion_rate

FROM tasks t
JOIN projects p ON t.project_id = p.id
WHERE t.deleted_at IS NULL AND p.deleted_at IS NULL
GROUP BY t.project_id, t.organization_id, p.name, p.project_key;

-- =====================================================
-- TEAM WORKLOAD ANALYTICS
-- =====================================================

-- View: Team Workload Analysis
CREATE OR REPLACE VIEW v_team_workload AS
SELECT 
    u.id as user_id,
    u.organization_id,
    u.first_name || ' ' || u.last_name as user_name,
    u.email,
    u.job_title,
    
    -- Project Assignments
    COUNT(DISTINCT pm.project_id) as assigned_projects,
    STRING_AGG(DISTINCT p.name, ', ' ORDER BY p.name) as project_names,
    STRING_AGG(DISTINCT pm.project_role, ', ') as project_roles,
    
    -- Task Assignments
    COUNT(DISTINCT t.id) as assigned_tasks,
    COUNT(CASE WHEN t.status = 'in_progress' THEN 1 END) as active_tasks,
    COUNT(CASE WHEN t.status = 'done' THEN 1 END) as completed_tasks,
    COUNT(CASE WHEN t.due_date < CURRENT_DATE AND t.status NOT IN ('done', 'cancelled') THEN 1 END) as overdue_tasks,
    COUNT(CASE WHEN t.is_blocked = TRUE AND t.status NOT IN ('done', 'cancelled') THEN 1 END) as blocked_tasks,
    
    -- Effort and Capacity
    COALESCE(SUM(t.story_points), 0) as total_story_points,
    COALESCE(SUM(CASE WHEN t.status = 'done' THEN t.story_points END), 0) as completed_story_points,
    COALESCE(SUM(pm.allocation_percentage), 0) as total_allocation_percentage,
    COALESCE(AVG(pm.allocation_percentage), 0) as avg_allocation_percentage,
    
    -- Time Tracking
    (SELECT COALESCE(SUM(tl.duration_hours), 0) 
     FROM time_logs tl 
     WHERE tl.user_id = u.id 
     AND tl.logged_date >= CURRENT_DATE - INTERVAL '7 days'
     AND tl.deleted_at IS NULL) as hours_logged_last_7_days,
    
    (SELECT COALESCE(SUM(tl.duration_hours), 0) 
     FROM time_logs tl 
     WHERE tl.user_id = u.id 
     AND tl.logged_date >= CURRENT_DATE - INTERVAL '30 days'
     AND tl.deleted_at IS NULL) as hours_logged_last_30_days,
    
    (SELECT COALESCE(SUM(tl.duration_hours), 0) 
     FROM time_logs tl 
     WHERE tl.user_id = u.id 
     AND tl.is_billable = TRUE
     AND tl.logged_date >= CURRENT_DATE - INTERVAL '30 days'
     AND tl.deleted_at IS NULL) as billable_hours_last_30_days,
    
    -- Performance Metrics
    CASE 
        WHEN COUNT(DISTINCT t.id) > 0 THEN 
            ROUND((COUNT(CASE WHEN t.status = 'done' THEN 1 END)::DECIMAL / COUNT(DISTINCT t.id) * 100), 2)
        ELSE 0 
    END as task_completion_rate,
    
    -- Recent Activity
    MAX(t.updated_at) as last_task_activity,
    MAX(pm.updated_at) as last_project_activity

FROM users u
LEFT JOIN project_members pm ON u.id = pm.user_id AND pm.status = 'active'
LEFT JOIN projects p ON pm.project_id = p.id AND p.deleted_at IS NULL
LEFT JOIN tasks t ON u.id = t.assigned_to_user_id AND t.deleted_at IS NULL
WHERE u.deleted_at IS NULL
GROUP BY u.id, u.organization_id, u.first_name, u.last_name, u.email, u.job_title;

-- =====================================================
-- SPRINT ANALYTICS VIEWS
-- =====================================================

-- View: Sprint Burndown Data
CREATE OR REPLACE VIEW v_sprint_burndown AS
WITH sprint_dates AS (
    SELECT 
        s.id as sprint_id,
        s.project_id,
        s.organization_id,
        s.name as sprint_name,
        s.start_date,
        s.end_date,
        s.story_points_committed,
        s.status,
        generate_series(s.start_date, s.end_date, '1 day'::interval)::date as burn_date
    FROM sprints s
    WHERE s.status IN ('active', 'completed')
),
daily_completion AS (
    SELECT 
        sd.sprint_id,
        sd.burn_date,
        COALESCE(SUM(t.story_points), 0) as points_completed_by_date
    FROM sprint_dates sd
    LEFT JOIN tasks t ON t.sprint_id = sd.sprint_id 
        AND t.status = 'done' 
        AND t.resolved_date <= sd.burn_date
        AND t.deleted_at IS NULL
    GROUP BY sd.sprint_id, sd.burn_date
)
SELECT 
    sd.sprint_id,
    sd.project_id,
    sd.organization_id,
    sd.sprint_name,
    sd.burn_date,
    sd.story_points_committed,
    dc.points_completed_by_date,
    sd.story_points_committed - dc.points_completed_by_date as points_remaining,
    
    -- Ideal burndown line
    CASE 
        WHEN sd.burn_date <= sd.start_date THEN sd.story_points_committed
        WHEN sd.burn_date >= sd.end_date THEN 0
        ELSE ROUND(
            sd.story_points_committed * 
            (1 - (sd.burn_date - sd.start_date)::numeric / (sd.end_date - sd.start_date)::numeric)
        )
    END as ideal_points_remaining,
    
    -- Progress metrics
    CASE 
        WHEN sd.story_points_committed > 0 THEN 
            ROUND((dc.points_completed_by_date::decimal / sd.story_points_committed * 100), 2)
        ELSE 0 
    END as completion_percentage,
    
    -- Timeline position
    CASE 
        WHEN sd.burn_date < sd.start_date THEN 'before_sprint'
        WHEN sd.burn_date > sd.end_date THEN 'after_sprint'
        ELSE 'during_sprint'
    END as timeline_position,
    
    -- Sprint status
    sd.status as sprint_status

FROM sprint_dates sd
JOIN daily_completion dc ON sd.sprint_id = dc.sprint_id AND sd.burn_date = dc.burn_date
ORDER BY sd.sprint_id, sd.burn_date;

-- View: Sprint Performance Summary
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
    s.goal,
    
    -- Commitment vs Delivery
    s.story_points_committed,
    s.story_points_completed,
    s.tasks_committed,
    s.tasks_completed,
    
    -- Performance Metrics
    CASE 
        WHEN s.story_points_committed > 0 THEN 
            ROUND((s.story_points_completed::decimal / s.story_points_committed * 100), 2)
        ELSE 0 
    END as story_points_completion_rate,
    
    CASE 
        WHEN s.tasks_committed > 0 THEN 
            ROUND((s.tasks_completed::decimal / s.tasks_committed * 100), 2)
        ELSE 0 
    END as tasks_completion_rate,
    
    -- Velocity Metrics
    s.team_velocity,
    CASE 
        WHEN s.end_date >= s.start_date THEN 
            ROUND(s.story_points_completed::decimal / (s.end_date - s.start_date + 1), 2)
        ELSE 0 
    END as daily_velocity,
    
    -- Capacity Metrics
    s.planned_capacity_hours,
    s.available_capacity_hours,
    s.actual_capacity_hours,
    CASE 
        WHEN s.planned_capacity_hours > 0 THEN 
            ROUND((s.actual_capacity_hours / s.planned_capacity_hours * 100), 2)
        ELSE 0 
    END as capacity_utilization,
    
    -- Health Indicators
    s.impediments_count,
    s.scope_changes_count,
    
    -- Time Tracking
    (SELECT COALESCE(SUM(tl.duration_hours), 0) 
     FROM time_logs tl 
     JOIN tasks t ON tl.task_id = t.id 
     WHERE t.sprint_id = s.id AND tl.deleted_at IS NULL) as total_time_logged,
    
    -- Sprint Duration
    (s.end_date - s.start_date + 1) as sprint_duration_days,
    
    -- Completion Status
    CASE 
        WHEN s.status = 'completed' THEN 
            CASE 
                WHEN s.story_points_completed >= s.story_points_committed THEN 'over_delivered'
                WHEN s.story_points_completed >= s.story_points_committed * 0.9 THEN 'on_target'
                WHEN s.story_points_completed >= s.story_points_committed * 0.7 THEN 'under_delivered'
                ELSE 'significantly_under'
            END
        ELSE 'in_progress'
    END as delivery_assessment

FROM sprints s
JOIN projects p ON s.project_id = p.id
WHERE p.deleted_at IS NULL;

-- =====================================================
-- TIME TRACKING ANALYTICS
-- =====================================================

-- View: Time Tracking Summary
CREATE OR REPLACE VIEW v_time_tracking_summary AS
SELECT 
    tl.organization_id,
    tl.project_id,
    p.name as project_name,
    tl.user_id,
    u.first_name || ' ' || u.last_name as user_name,
    
    -- Time Aggregations
    DATE_TRUNC('week', tl.logged_date) as week_starting,
    DATE_TRUNC('month', tl.logged_date) as month_starting,
    tl.logged_date,
    
    -- Daily Summary
    COUNT(*) as log_entries,
    SUM(tl.duration_hours) as total_hours,
    SUM(CASE WHEN tl.is_billable THEN tl.duration_hours ELSE 0 END) as billable_hours,
    SUM(CASE WHEN NOT tl.is_billable THEN tl.duration_hours ELSE 0 END) as non_billable_hours,
    
    -- Work Type Breakdown
    SUM(CASE WHEN tl.work_type = 'development' THEN tl.duration_hours ELSE 0 END) as development_hours,
    SUM(CASE WHEN tl.work_type = 'testing' THEN tl.duration_hours ELSE 0 END) as testing_hours,
    SUM(CASE WHEN tl.work_type = 'meeting' THEN tl.duration_hours ELSE 0 END) as meeting_hours,
    SUM(CASE WHEN tl.work_type = 'research' THEN tl.duration_hours ELSE 0 END) as research_hours,
    SUM(CASE WHEN tl.work_type = 'documentation' THEN tl.duration_hours ELSE 0 END) as documentation_hours,
    
    -- Financial
    SUM(CASE WHEN tl.total_cost IS NOT NULL THEN tl.total_cost ELSE 0 END) as total_cost,
    AVG(tl.hourly_rate) as avg_hourly_rate,
    
    -- Status
    COUNT(CASE WHEN tl.status = 'approved' THEN 1 END) as approved_entries,
    COUNT(CASE WHEN tl.status = 'draft' THEN 1 END) as draft_entries,
    COUNT(CASE WHEN tl.status = 'submitted' THEN 1 END) as submitted_entries

FROM time_logs tl
JOIN projects p ON tl.project_id = p.id
JOIN users u ON tl.user_id = u.id
WHERE tl.deleted_at IS NULL 
AND p.deleted_at IS NULL 
AND u.deleted_at IS NULL
GROUP BY 
    tl.organization_id, tl.project_id, p.name, tl.user_id, 
    u.first_name, u.last_name, tl.logged_date
ORDER BY tl.logged_date DESC;

-- =====================================================
-- MILESTONE & DELIVERY ANALYTICS
-- =====================================================

-- View: Milestone Performance
CREATE OR REPLACE VIEW v_milestone_performance AS
SELECT 
    m.id,
    m.organization_id,
    m.project_id,
    p.name as project_name,
    m.name as milestone_name,
    m.milestone_type,
    m.status,
    m.planned_date,
    m.actual_date,
    m.baseline_date,
    m.completion_percentage,
    
    -- Timeline Analysis
    CASE 
        WHEN m.actual_date IS NOT NULL AND m.planned_date IS NOT NULL THEN 
            (m.actual_date - m.planned_date)
        WHEN m.status = 'overdue' AND m.planned_date IS NOT NULL THEN 
            (CURRENT_DATE - m.planned_date)
        ELSE NULL
    END as days_variance,
    
    CASE 
        WHEN m.actual_date IS NOT NULL AND m.planned_date IS NOT NULL THEN 
            CASE 
                WHEN m.actual_date <= m.planned_date THEN 'on_time'
                WHEN m.actual_date <= m.planned_date + INTERVAL '3 days' THEN 'slightly_late'
                WHEN m.actual_date <= m.planned_date + INTERVAL '7 days' THEN 'late'
                ELSE 'significantly_late'
            END
        WHEN m.status = 'overdue' THEN 'overdue'
        WHEN m.planned_date > CURRENT_DATE THEN 'future'
        ELSE 'on_track'
    END as delivery_status,
    
    -- Business Impact
    m.business_value,
    m.customer_impact,
    m.revenue_impact,
    m.risk_level,
    
    -- Quality Metrics
    m.quality_gate_status,
    m.issues_count,
    
    -- Stakeholder Info
    m.owner_user_id,
    owner.first_name || ' ' || owner.last_name as owner_name,
    m.approver_user_id,
    approver.first_name || ' ' || approver.last_name as approver_name,
    
    -- Dependencies
    array_length(m.depends_on_milestones, 1) as dependency_count,
    array_length(m.blocks_milestones, 1) as blocking_count

FROM milestones m
JOIN projects p ON m.project_id = p.id
LEFT JOIN users owner ON m.owner_user_id = owner.id
LEFT JOIN users approver ON m.approver_user_id = approver.id
WHERE p.deleted_at IS NULL;

-- =====================================================
-- ORGANIZATION-LEVEL ANALYTICS
-- =====================================================

-- View: Organization Project Summary
CREATE OR REPLACE VIEW v_organization_summary AS
SELECT 
    p.organization_id,
    
    -- Project Counts
    COUNT(*) as total_projects,
    COUNT(CASE WHEN p.status = 'active' THEN 1 END) as active_projects,
    COUNT(CASE WHEN p.status = 'completed' THEN 1 END) as completed_projects,
    COUNT(CASE WHEN p.status = 'on_hold' THEN 1 END) as on_hold_projects,
    COUNT(CASE WHEN p.status = 'cancelled' THEN 1 END) as cancelled_projects,
    
    -- Health Status
    COUNT(CASE WHEN p.health_status = 'green' THEN 1 END) as healthy_projects,
    COUNT(CASE WHEN p.health_status = 'yellow' THEN 1 END) as at_risk_projects,
    COUNT(CASE WHEN p.health_status = 'red' THEN 1 END) as critical_projects,
    
    -- Budget Summary
    SUM(p.budget_allocated) as total_budget_allocated,
    SUM(p.budget_spent) as total_budget_spent,
    CASE 
        WHEN SUM(p.budget_allocated) > 0 THEN 
            ROUND((SUM(p.budget_spent) / SUM(p.budget_allocated) * 100), 2)
        ELSE 0 
    END as overall_budget_utilization,
    
    -- Team Summary
    COUNT(DISTINCT pm.user_id) as total_team_members,
    COUNT(DISTINCT pm.user_id) FILTER (WHERE pm.status = 'active') as active_team_members,
    
    -- Task Summary
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = ANY(ARRAY_AGG(p.id)) AND t.deleted_at IS NULL) as total_tasks,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = ANY(ARRAY_AGG(p.id)) AND t.status = 'done' AND t.deleted_at IS NULL) as completed_tasks,
    
    -- Time Summary
    (SELECT COALESCE(SUM(tl.duration_hours), 0) FROM time_logs tl WHERE tl.project_id = ANY(ARRAY_AGG(p.id)) AND tl.deleted_at IS NULL) as total_hours_logged,
    
    -- Recent Activity
    MAX(p.updated_at) as last_project_update

FROM projects p
LEFT JOIN project_members pm ON p.id = pm.project_id
WHERE p.deleted_at IS NULL
GROUP BY p.organization_id;

-- =====================================================
-- COMMENTS FOR DOCUMENTATION
-- =====================================================

-- View comments
COMMENT ON VIEW v_project_overview IS 'Comprehensive project overview with statistics, health indicators, and performance metrics';
COMMENT ON VIEW v_task_summary_by_project IS 'Task analytics by project including status, priority, type breakdowns and performance metrics';
COMMENT ON VIEW v_team_workload IS 'Team member workload analysis across projects with capacity and performance indicators';
COMMENT ON VIEW v_sprint_burndown IS 'Daily sprint burndown data for burndown charts and sprint tracking';
COMMENT ON VIEW v_sprint_performance IS 'Sprint performance summary with delivery assessment and velocity metrics';
COMMENT ON VIEW v_time_tracking_summary IS 'Time tracking analytics with work type breakdown and financial summary';
COMMENT ON VIEW v_milestone_performance IS 'Milestone delivery performance with timeline analysis and business impact';
COMMENT ON VIEW v_organization_summary IS 'Organization-level project portfolio summary and health metrics';

-- =====================================================
-- END OF PROJECT ANALYTICS VIEWS
-- =====================================================