-- =====================================================
-- NeoDesk Enterprise Platform - Project Performance Functions
-- File: backend/database/schema/06f_project_performance_functions.sql
-- Purpose: Performance optimization, health monitoring, and maintenance functions
-- Dependencies: 06a_project_core_tables.sql, 06b_project_tasks_sprints.sql, 06c_project_milestones_kanban.sql, 06d_project_functions_views.sql, 06e_project_business_functions.sql
-- =====================================================

-- =====================================================
-- PERFORMANCE OPTIMIZATION FUNCTIONS
-- =====================================================

-- Function to update project health status automatically
CREATE OR REPLACE FUNCTION update_project_health_status()
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    project_record RECORD;
    health_score INTEGER;
    new_health_status VARCHAR(20);
    updated_count INTEGER := 0;
BEGIN
    FOR project_record IN 
        SELECT id, status, completion_percentage, planned_end_date, budget_allocated, budget_spent
        FROM projects 
        WHERE status IN ('active', 'planning') AND deleted_at IS NULL
    LOOP
        health_score := 100; -- Start with perfect score
        
        -- Deduct points for being overdue
        IF project_record.planned_end_date IS NOT NULL AND project_record.planned_end_date < CURRENT_DATE THEN
            health_score := health_score - 30;
        END IF;
        
        -- Deduct points for budget overrun
        IF project_record.budget_allocated > 0 AND project_record.budget_spent > project_record.budget_allocated THEN
            health_score := health_score - 25;
        END IF;
        
        -- Deduct points for low completion rate vs time elapsed
        IF project_record.completion_percentage < 50 AND 
           project_record.planned_end_date IS NOT NULL AND 
           project_record.planned_end_date < CURRENT_DATE + INTERVAL '30 days' THEN
            health_score := health_score - 20;
        END IF;
        
        -- Check for overdue tasks
        IF EXISTS (
            SELECT 1 FROM tasks 
            WHERE project_id = project_record.id 
            AND due_date < CURRENT_DATE 
            AND status NOT IN ('done', 'cancelled')
            AND deleted_at IS NULL
        ) THEN
            health_score := health_score - 15;
        END IF;
        
        -- Check for blocked tasks
        IF EXISTS (
            SELECT 1 FROM tasks
            WHERE project_id = project_record.id
            AND is_blocked = TRUE
            AND status NOT IN ('done', 'cancelled')
            AND deleted_at IS NULL
        ) THEN
            health_score := health_score - 10;
        END IF;
        
        -- Determine health status
        IF health_score >= 80 THEN
            new_health_status := 'green';
        ELSIF health_score >= 60 THEN
            new_health_status := 'yellow';
        ELSE
            new_health_status := 'red';
        END IF;
        
        -- Update if changed
        UPDATE projects 
        SET health_status = new_health_status 
        WHERE id = project_record.id 
        AND health_status != new_health_status;
        
        IF FOUND THEN
            updated_count := updated_count + 1;
        END IF;
    END LOOP;
    
    RETURN updated_count;
END;
$$;

-- Function to calculate team velocity for sprints
CREATE OR REPLACE FUNCTION calculate_team_velocity(
    p_project_id UUID,
    p_number_of_sprints INTEGER DEFAULT 3
)
RETURNS DECIMAL
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_average_velocity DECIMAL(10,2);
BEGIN
    SELECT AVG(story_points_completed)
    INTO v_average_velocity
    FROM (
        SELECT story_points_completed
        FROM sprints
        WHERE project_id = p_project_id
        AND status = 'completed'
        ORDER BY sprint_number DESC
        LIMIT p_number_of_sprints
    ) recent_sprints;
    
    RETURN COALESCE(v_average_velocity, 0.00);
END;
$$;

-- Function to update sprint burndown data
CREATE OR REPLACE FUNCTION update_sprint_burndown(p_sprint_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_sprint RECORD;
    v_current_date DATE := CURRENT_DATE;
    v_burndown_data JSONB := '[]';
    v_daily_entry JSONB;
    v_remaining_points INTEGER;
    v_date_cursor DATE;
BEGIN
    -- Get sprint info
    SELECT * INTO v_sprint FROM sprints WHERE id = p_sprint_id;
    
    IF v_sprint.id IS NULL THEN
        RAISE EXCEPTION 'Sprint not found';
    END IF;
    
    -- Calculate burndown for each day from start to end (or current date if ongoing)
    v_date_cursor := v_sprint.start_date;
    
    WHILE v_date_cursor <= LEAST(v_sprint.end_date, v_current_date) LOOP
        -- Calculate remaining story points as of this date
        SELECT v_sprint.story_points_committed - COALESCE(SUM(t.story_points), 0)
        INTO v_remaining_points
        FROM tasks t
        WHERE t.sprint_id = p_sprint_id
        AND t.status = 'done'
        AND t.resolved_date <= v_date_cursor
        AND t.deleted_at IS NULL;
        
        -- Create daily entry
        v_daily_entry := jsonb_build_object(
            'date', v_date_cursor,
            'remaining_points', COALESCE(v_remaining_points, v_sprint.story_points_committed),
            'ideal_remaining', ROUND(
                v_sprint.story_points_committed * 
                (1 - (v_date_cursor - v_sprint.start_date)::numeric / (v_sprint.end_date - v_sprint.start_date)::numeric)
            )
        );
        
        v_burndown_data := v_burndown_data || v_daily_entry;
        v_date_cursor := v_date_cursor + INTERVAL '1 day';
    END LOOP;
    
    -- Update sprint with burndown data
    UPDATE sprints
    SET burndown_data = v_burndown_data,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_sprint_id;
    
    RETURN v_burndown_data;
END;
$$;

-- Function to detect and update blocked tasks
CREATE OR REPLACE FUNCTION update_blocked_tasks()
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    task_record RECORD;
    updated_count INTEGER := 0;
    v_is_blocked BOOLEAN;
    v_blocking_reason TEXT;
BEGIN
    FOR task_record IN 
        SELECT id, depends_on_tasks
        FROM tasks 
        WHERE status NOT IN ('done', 'cancelled') 
        AND deleted_at IS NULL
        AND depends_on_tasks IS NOT NULL
        AND array_length(depends_on_tasks, 1) > 0
    LOOP
        v_is_blocked := FALSE;
        v_blocking_reason := '';
        
        -- Check if any dependency is not completed
        IF EXISTS (
            SELECT 1 FROM tasks
            WHERE id = ANY(task_record.depends_on_tasks)
            AND status NOT IN ('done', 'cancelled')
            AND deleted_at IS NULL
        ) THEN
            v_is_blocked := TRUE;
            v_blocking_reason := 'Waiting for dependent tasks to complete';
        END IF;
        
        -- Update task if blocked status changed
        UPDATE tasks
        SET is_blocked = v_is_blocked,
            blocking_reason = CASE WHEN v_is_blocked THEN v_blocking_reason ELSE NULL END,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = task_record.id
        AND (is_blocked != v_is_blocked OR (blocking_reason IS NULL) != (v_blocking_reason IS NULL));
        
        IF FOUND THEN
            updated_count := updated_count + 1;
        END IF;
    END LOOP;
    
    RETURN updated_count;
END;
$$;

-- Function to archive completed projects
CREATE OR REPLACE FUNCTION archive_completed_projects(p_days_since_completion INTEGER DEFAULT 30)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    archived_count INTEGER := 0;
BEGIN
    UPDATE projects
    SET 
        status = 'archived',
        is_archived = TRUE,
        updated_at = CURRENT_TIMESTAMP
    WHERE status = 'completed'
    AND actual_end_date IS NOT NULL
    AND actual_end_date < CURRENT_DATE - (p_days_since_completion || ' days')::INTERVAL
    AND is_archived = FALSE
    AND deleted_at IS NULL;
    
    GET DIAGNOSTICS archived_count = ROW_COUNT;
    
    RETURN archived_count;
END;
$$;

-- Function to clean up old time logs
CREATE OR REPLACE FUNCTION cleanup_old_time_logs()
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    deleted_count INTEGER := 0;
BEGIN
    -- Delete draft time logs older than 30 days
    DELETE FROM time_logs
    WHERE status = 'draft'
    AND created_at < CURRENT_TIMESTAMP - INTERVAL '30 days';
    
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    
    -- Archive old approved time logs (older than 2 years)
    UPDATE time_logs
    SET deleted_at = CURRENT_TIMESTAMP
    WHERE status IN ('approved', 'invoiced')
    AND created_at < CURRENT_TIMESTAMP - INTERVAL '2 years'
    AND deleted_at IS NULL;
    
    RETURN deleted_count;
END;
$$;

-- Function to calculate project budget utilization
CREATE OR REPLACE FUNCTION calculate_budget_utilization(p_project_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_project RECORD;
    v_time_cost DECIMAL(15,2);
    v_resource_cost DECIMAL(15,2);
    v_utilization_data JSONB;
BEGIN
    -- Get project budget info
    SELECT budget_allocated, budget_spent, budget_currency
    INTO v_project
    FROM projects
    WHERE id = p_project_id AND deleted_at IS NULL;
    
    IF v_project.budget_allocated IS NULL THEN
        RETURN jsonb_build_object('error', 'Project not found or has no budget');
    END IF;
    
    -- Calculate time-based costs
    SELECT COALESCE(SUM(tl.duration_hours * COALESCE(tl.hourly_rate, pm.hourly_rate, 0)), 0)
    INTO v_time_cost
    FROM time_logs tl
    JOIN project_members pm ON tl.user_id = pm.user_id AND tl.project_id = pm.project_id
    WHERE tl.project_id = p_project_id
    AND tl.deleted_at IS NULL
    AND tl.status IN ('approved', 'invoiced');
    
    -- Calculate resource costs (placeholder for future implementation)
    v_resource_cost := 0;
    
    -- Build utilization data
    v_utilization_data := jsonb_build_object(
        'budget_allocated', v_project.budget_allocated,
        'budget_spent', v_project.budget_spent,
        'time_cost', v_time_cost,
        'resource_cost', v_resource_cost,
        'total_calculated_cost', v_time_cost + v_resource_cost,
        'utilization_percentage', CASE 
            WHEN v_project.budget_allocated > 0 THEN 
                ROUND((v_project.budget_spent / v_project.budget_allocated * 100), 2)
            ELSE 0 
        END,
        'remaining_budget', v_project.budget_allocated - v_project.budget_spent,
        'budget_currency', v_project.budget_currency
    );
    
    RETURN v_utilization_data;
END;
$$;

-- Function to update milestone status based on deliverables
CREATE OR REPLACE FUNCTION update_milestone_status()
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    milestone_record RECORD;
    updated_count INTEGER := 0;
    v_completion_pct INTEGER;
    v_new_status VARCHAR(20);
BEGIN
    FOR milestone_record IN 
        SELECT m.id, m.project_id, m.planned_date, m.status, m.completion_percentage
        FROM milestones m
        WHERE m.status IN ('planned', 'in_progress')
    LOOP
        -- Calculate completion based on related tasks (if any)
        SELECT COALESCE(
            (COUNT(CASE WHEN t.status = 'done' THEN 1 END) * 100) / NULLIF(COUNT(*), 0),
            milestone_record.completion_percentage
        )
        INTO v_completion_pct
        FROM tasks t
        WHERE t.project_id = milestone_record.project_id
        AND t.due_date <= milestone_record.planned_date
        AND t.deleted_at IS NULL;
        
        -- Determine new status
        IF v_completion_pct >= 100 THEN
            v_new_status := 'completed';
        ELSIF milestone_record.planned_date < CURRENT_DATE AND milestone_record.status = 'planned' THEN
            v_new_status := 'overdue';
        ELSIF v_completion_pct > 0 AND milestone_record.status = 'planned' THEN
            v_new_status := 'in_progress';
        ELSE
            v_new_status := milestone_record.status;
        END IF;
        
        -- Update if changed
        UPDATE milestones
        SET status = v_new_status,
            completion_percentage = v_completion_pct,
            actual_date = CASE WHEN v_new_status = 'completed' AND actual_date IS NULL THEN CURRENT_DATE ELSE actual_date END,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = milestone_record.id
        AND (status != v_new_status OR completion_percentage != v_completion_pct);
        
        IF FOUND THEN
            updated_count := updated_count + 1;
        END IF;
    END LOOP;
    
    RETURN updated_count;
END;
$$;

-- Function to analyze team performance
CREATE OR REPLACE FUNCTION analyze_team_performance(
    p_team_id UUID DEFAULT NULL,
    p_project_id UUID DEFAULT NULL,
    p_date_from DATE DEFAULT CURRENT_DATE - INTERVAL '30 days',
    p_date_to DATE DEFAULT CURRENT_DATE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_performance_data JSONB;
BEGIN
    -- Calculate performance metrics
    WITH team_stats AS (
        SELECT 
            COUNT(DISTINCT pm.user_id) as team_size,
            COUNT(DISTINCT t.id) as total_tasks,
            COUNT(CASE WHEN t.status = 'done' AND t.resolved_date BETWEEN p_date_from AND p_date_to THEN 1 END) as completed_tasks,
            COALESCE(SUM(CASE WHEN t.status = 'done' AND t.resolved_date BETWEEN p_date_from AND p_date_to THEN t.story_points END), 0) as story_points_completed,
            COALESCE(SUM(tl.duration_hours), 0) as total_hours_logged,
            AVG(CASE WHEN t.status = 'done' AND t.resolved_date BETWEEN p_date_from AND p_date_to THEN t.time_spent_hours END) as avg_time_per_task
        FROM project_members pm
        LEFT JOIN team_members tm ON pm.user_id = tm.user_id
        LEFT JOIN tasks t ON pm.user_id = t.assigned_to_user_id AND t.deleted_at IS NULL
        LEFT JOIN time_logs tl ON pm.user_id = tl.user_id AND tl.logged_date BETWEEN p_date_from AND p_date_to AND tl.deleted_at IS NULL
        WHERE pm.status = 'active'
        AND (p_team_id IS NULL OR tm.team_id = p_team_id)
        AND (p_project_id IS NULL OR pm.project_id = p_project_id)
    )
    SELECT jsonb_build_object(
        'period', jsonb_build_object(
            'from', p_date_from,
            'to', p_date_to,
            'days', p_date_to - p_date_from + 1
        ),
        'team_metrics', jsonb_build_object(
            'team_size', team_size,
            'total_tasks', total_tasks,
            'completed_tasks', completed_tasks,
            'completion_rate', CASE WHEN total_tasks > 0 THEN ROUND((completed_tasks::decimal / total_tasks * 100), 2) ELSE 0 END,
            'story_points_completed', story_points_completed,
            'total_hours_logged', total_hours_logged,
            'avg_time_per_task', ROUND(COALESCE(avg_time_per_task, 0), 2),
            'velocity', ROUND(story_points_completed / NULLIF((p_date_to - p_date_from + 1)::decimal / 7, 0), 2)
        )
    )
    INTO v_performance_data
    FROM team_stats;
    
    RETURN v_performance_data;
END;
$$;

-- Function to get project risk indicators
CREATE OR REPLACE FUNCTION get_project_risk_indicators(p_project_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_project RECORD;
    v_risk_data JSONB;
    v_risk_score INTEGER := 0;
    v_risk_level VARCHAR(20);
    v_risk_factors TEXT[] := '{}';
BEGIN
    -- Get project info
    SELECT * INTO v_project
    FROM projects
    WHERE id = p_project_id AND deleted_at IS NULL;
    
    IF v_project.id IS NULL THEN
        RETURN jsonb_build_object('error', 'Project not found');
    END IF;
    
    -- Check various risk factors
    
    -- Timeline risk
    IF v_project.planned_end_date IS NOT NULL AND v_project.planned_end_date < CURRENT_DATE AND v_project.status NOT IN ('completed', 'cancelled') THEN
        v_risk_score := v_risk_score + 25;
        v_risk_factors := v_risk_factors || 'Project is overdue';
    END IF;
    
    -- Budget risk
    IF v_project.budget_allocated > 0 AND v_project.budget_spent > v_project.budget_allocated * 0.9 AND v_project.status NOT IN ('completed', 'cancelled') THEN
        v_risk_score := v_risk_score + 20;
        v_risk_factors := v_risk_factors || 'Budget nearly exhausted';
    END IF;
    
    -- Blocked tasks risk
    IF EXISTS (
        SELECT 1 FROM tasks
        WHERE project_id = p_project_id
        AND is_blocked = TRUE
        AND status NOT IN ('done', 'cancelled')
        AND deleted_at IS NULL
    ) THEN
        v_risk_score := v_risk_score + 15;
        v_risk_factors := v_risk_factors || 'Tasks are blocked';
    END IF;
    
    -- Team capacity risk
    IF (
        SELECT COUNT(*)
        FROM project_members
        WHERE project_id = p_project_id AND status = 'active'
    ) < 2 THEN
        v_risk_score := v_risk_score + 10;
        v_risk_factors := v_risk_factors || 'Small team size';
    END IF;
    
    -- Scope creep risk
    IF (
        SELECT COUNT(*)
        FROM tasks
        WHERE project_id = p_project_id
        AND created_at > v_project.created_at + INTERVAL '30 days'
        AND deleted_at IS NULL
    ) > (
        SELECT COUNT(*) * 0.3
        FROM tasks
        WHERE project_id = p_project_id
        AND deleted_at IS NULL
    ) THEN
        v_risk_score := v_risk_score + 15;
        v_risk_factors := v_risk_factors || 'Significant scope increase';
    END IF;
    
    -- Determine overall risk level
    IF v_risk_score >= 50 THEN
        v_risk_level := 'critical';
    ELSIF v_risk_score >= 30 THEN
        v_risk_level := 'high';
    ELSIF v_risk_score >= 15 THEN
        v_risk_level := 'medium';
    ELSE
        v_risk_level := 'low';
    END IF;
    
    -- Build risk data
    v_risk_data := jsonb_build_object(
        'project_id', p_project_id,
        'risk_score', v_risk_score,
        'risk_level', v_risk_level,
        'risk_factors', to_jsonb(v_risk_factors),
        'assessment_date', CURRENT_TIMESTAMP,
        'recommendations', CASE v_risk_level
            WHEN 'critical' THEN jsonb_build_array('Immediate intervention required', 'Escalate to senior management', 'Consider project restructuring')
            WHEN 'high' THEN jsonb_build_array('Schedule risk review meeting', 'Adjust timeline or scope', 'Increase monitoring frequency')
            WHEN 'medium' THEN jsonb_build_array('Monitor closely', 'Identify mitigation strategies', 'Update stakeholders')
            ELSE jsonb_build_array('Continue regular monitoring', 'Maintain current practices')
        END
    );
    
    RETURN v_risk_data;
END;
$$;

-- =====================================================
-- END OF PROJECT PERFORMANCE FUNCTIONS
-- =====================================================