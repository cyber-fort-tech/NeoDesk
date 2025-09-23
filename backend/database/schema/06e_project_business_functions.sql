-- =====================================================
-- NeoDesk Enterprise Platform - Project Business Functions
-- File: backend/database/schema/06e_project_business_functions.sql
-- Purpose: Business logic functions for project management operations
-- Dependencies: 06a_project_core_tables.sql, 06b_project_tasks_sprints.sql, 06c_project_milestones_kanban.sql
-- =====================================================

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
                NULL; -- Placeholder for phase creation logic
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

-- Function to create a sprint with validation
CREATE OR REPLACE FUNCTION create_sprint(
    p_project_id UUID,
    p_name VARCHAR,
    p_goal TEXT,
    p_start_date DATE,
    p_end_date DATE,
    p_created_by_user_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_organization_id UUID;
    v_sprint_id UUID;
    v_sprint_number INTEGER;
BEGIN
    -- Get organization from project
    SELECT organization_id INTO v_organization_id
    FROM projects WHERE id = p_project_id;

    IF v_organization_id IS NULL THEN
        RAISE EXCEPTION 'Project not found';
    END IF;

    -- Validate dates
    IF p_end_date <= p_start_date THEN
        RAISE EXCEPTION 'Sprint end date must be after start date';
    END IF;

    -- Check for overlapping active sprints
    IF EXISTS (
        SELECT 1 FROM sprints 
        WHERE project_id = p_project_id 
        AND status IN ('planning', 'active')
        AND (
            (p_start_date BETWEEN start_date AND end_date) OR
            (p_end_date BETWEEN start_date AND end_date) OR
            (start_date BETWEEN p_start_date AND p_end_date)
        )
    ) THEN
        RAISE EXCEPTION 'Sprint dates overlap with existing active sprint';
    END IF;

    -- Get next sprint number
    SELECT COALESCE(MAX(sprint_number), 0) + 1
    INTO v_sprint_number
    FROM sprints
    WHERE project_id = p_project_id;

    -- Create sprint
    INSERT INTO sprints (
        organization_id, project_id, name, sprint_number, goal,
        start_date, end_date, created_by_user_id
    ) VALUES (
        v_organization_id, p_project_id, p_name, v_sprint_number, p_goal,
        p_start_date, p_end_date, p_created_by_user_id
    ) RETURNING id INTO v_sprint_id;

    RETURN v_sprint_id;
END;
$$;

-- Function to create a task with validation and auto-assignment
CREATE OR REPLACE FUNCTION create_task(
    p_project_id UUID,
    p_title VARCHAR,
    p_description TEXT DEFAULT NULL,
    p_task_type VARCHAR DEFAULT 'task',
    p_assigned_to_user_id UUID DEFAULT NULL,
    p_reporter_user_id UUID,
    p_priority VARCHAR DEFAULT 'medium',
    p_story_points INTEGER DEFAULT NULL,
    p_due_date DATE DEFAULT NULL,
    p_parent_task_id UUID DEFAULT NULL,
    p_epic_id UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_organization_id UUID;
    v_task_id UUID;
    v_task_number INTEGER;
BEGIN
    -- Get organization from project
    SELECT organization_id INTO v_organization_id
    FROM projects WHERE id = p_project_id;

    IF v_organization_id IS NULL THEN
        RAISE EXCEPTION 'Project not found';
    END IF;

    -- Validate assigned user if provided
    IF p_assigned_to_user_id IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM project_members 
            WHERE project_id = p_project_id 
            AND user_id = p_assigned_to_user_id 
            AND status = 'active'
        ) THEN
            RAISE EXCEPTION 'Assigned user is not a member of this project';
        END IF;
    END IF;

    -- Validate parent task if provided
    IF p_parent_task_id IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM tasks 
            WHERE id = p_parent_task_id 
            AND project_id = p_project_id 
            AND deleted_at IS NULL
        ) THEN
            RAISE EXCEPTION 'Parent task not found in this project';
        END IF;
    END IF;

    -- Get next task number
    SELECT COALESCE(MAX(task_number), 0) + 1
    INTO v_task_number
    FROM tasks
    WHERE project_id = p_project_id
    AND organization_id = v_organization_id;

    -- Create task
    INSERT INTO tasks (
        organization_id, project_id, task_number, title, description,
        task_type, assigned_to_user_id, reporter_user_id, priority,
        story_points, due_date, parent_task_id, epic_id
    ) VALUES (
        v_organization_id, p_project_id, v_task_number, p_title, p_description,
        p_task_type, p_assigned_to_user_id, p_reporter_user_id, p_priority,
        p_story_points, p_due_date, p_parent_task_id, p_epic_id
    ) RETURNING id INTO v_task_id;

    -- Log task creation
    PERFORM log_audit_event(
        v_organization_id,
        'CREATE',
        'project_management',
        'task',
        v_task_id,
        p_reporter_user_id,
        'Task created: ' || p_title,
        NULL,
        jsonb_build_object(
            'task_type', p_task_type,
            'priority', p_priority,
            'assigned_to', p_assigned_to_user_id
        ),
        NULL,
        0.1,
        'internal'
    );

    RETURN v_task_id;
END;
$$;

-- Function to update task status with validation
CREATE OR REPLACE FUNCTION update_task_status(
    p_task_id UUID,
    p_new_status VARCHAR,
    p_updated_by_user_id UUID,
    p_resolution VARCHAR DEFAULT NULL,
    p_comment TEXT DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_task RECORD;
    v_old_status VARCHAR;
    v_organization_id UUID;
BEGIN
    -- Get task details
    SELECT * INTO v_task FROM tasks WHERE id = p_task_id AND deleted_at IS NULL;

    IF v_task.id IS NULL THEN
        RAISE EXCEPTION 'Task not found';
    END IF;

    v_old_status := v_task.status;
    v_organization_id := v_task.organization_id;

    -- Validate user has access to project
    IF NOT EXISTS (
        SELECT 1 FROM project_members 
        WHERE project_id = v_task.project_id 
        AND user_id = p_updated_by_user_id 
        AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'User does not have access to this project';
    END IF;

    -- Update task status
    UPDATE tasks
    SET 
        status = p_new_status,
        resolution = CASE WHEN p_new_status = 'done' THEN COALESCE(p_resolution, 'fixed') ELSE NULL END,
        resolved_date = CASE WHEN p_new_status = 'done' AND v_old_status != 'done' THEN CURRENT_DATE ELSE resolved_date END,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_task_id;

    -- Handle status-specific logic
    IF v_old_status = 'done' AND p_new_status != 'done' THEN
        -- Task reopened
        UPDATE tasks
        SET resolved_date = NULL, resolution = NULL
        WHERE id = p_task_id;
    ELSIF p_new_status = 'done' AND v_old_status != 'done' THEN
        -- Task completed
        UPDATE tasks
        SET resolved_date = CURRENT_DATE,
            resolution = COALESCE(p_resolution, 'fixed')
        WHERE id = p_task_id;
    ELSE
        -- Regular status change
        UPDATE tasks
        SET updated_at = CURRENT_TIMESTAMP
        WHERE id = p_task_id;
    END IF;

    -- Add comment if provided
    IF p_comment IS NOT NULL THEN
        INSERT INTO task_comments (
            organization_id, task_id, user_id, comment_text, comment_type
        ) VALUES (
            v_organization_id, p_task_id, p_updated_by_user_id, p_comment, 'status_change'
        );
    END IF;

    -- Log status change
    PERFORM log_audit_event(
        v_organization_id,
        'UPDATE',
        'project_management',
        'task',
        p_task_id,
        p_updated_by_user_id,
        'Task status changed: ' || v_old_status || ' -> ' || p_new_status,
        jsonb_build_object('old_status', v_old_status),
        jsonb_build_object('new_status', p_new_status, 'resolution', p_resolution),
        NULL,
        0.1,
        'internal'
    );

    RETURN TRUE;
END;
$$;

-- Function to assign task to user with validation
CREATE OR REPLACE FUNCTION assign_task_to_user(
    p_task_id UUID,
    p_user_id UUID,
    p_assigned_by_user_id UUID,
    p_comment TEXT DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_task RECORD;
    v_old_assignee UUID;
    v_organization_id UUID;
BEGIN
    -- Get task details
    SELECT * INTO v_task FROM tasks WHERE id = p_task_id AND deleted_at IS NULL;

    IF v_task.id IS NULL THEN
        RAISE EXCEPTION 'Task not found';
    END IF;

    v_old_assignee := v_task.assigned_to_user_id;
    v_organization_id := v_task.organization_id;

    -- Validate new assignee if provided
    IF p_user_id IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM project_members 
            WHERE project_id = v_task.project_id 
            AND user_id = p_user_id 
            AND status = 'active'
        ) THEN
            RAISE EXCEPTION 'User is not a member of this project';
        END IF;
    END IF;

    -- Validate assigning user has permission
    IF NOT EXISTS (
        SELECT 1 FROM project_members 
        WHERE project_id = v_task.project_id 
        AND user_id = p_assigned_by_user_id 
        AND status = 'active'
        AND (can_create_tasks = TRUE OR project_role IN ('project_manager', 'tech_lead'))
    ) THEN
        RAISE EXCEPTION 'User does not have permission to assign tasks';
    END IF;

    -- Update task assignment
    UPDATE tasks
    SET assigned_to_user_id = p_user_id,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_task_id;

    -- Add comment if provided
    IF p_comment IS NOT NULL THEN
        INSERT INTO task_comments (
            organization_id, task_id, user_id, comment_text, comment_type
        ) VALUES (
            v_organization_id, p_task_id, p_assigned_by_user_id, p_comment, 'assignment'
        );
    END IF;

    -- Log assignment change
    PERFORM log_audit_event(
        v_organization_id,
        'UPDATE',
        'project_management',
        'task',
        p_task_id,
        p_assigned_by_user_id,
        'Task assignment changed',
        jsonb_build_object('old_assignee', v_old_assignee),
        jsonb_build_object('new_assignee', p_user_id),
        NULL,
        0.1,
        'internal'
    );

    RETURN TRUE;
END;
$$;

-- Function to log time on a task
CREATE OR REPLACE FUNCTION log_time_on_task(
    p_task_id UUID,
    p_user_id UUID,
    p_duration_hours DECIMAL,
    p_description TEXT,
    p_work_type VARCHAR DEFAULT 'development',
    p_logged_date DATE DEFAULT CURRENT_DATE,
    p_is_billable BOOLEAN DEFAULT TRUE
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_task RECORD;
    v_time_log_id UUID;
    v_organization_id UUID;
BEGIN
    -- Get task details
    SELECT * INTO v_task FROM tasks WHERE id = p_task_id AND deleted_at IS NULL;

    IF v_task.id IS NULL THEN
        RAISE EXCEPTION 'Task not found';
    END IF;

    v_organization_id := v_task.organization_id;

    -- Validate user has access to project
    IF NOT EXISTS (
        SELECT 1 FROM project_members 
        WHERE project_id = v_task.project_id 
        AND user_id = p_user_id 
        AND status = 'active'
        AND can_log_time = TRUE
    ) THEN
        RAISE EXCEPTION 'User does not have permission to log time on this project';
    END IF;

    -- Validate time entry
    IF p_duration_hours <= 0 THEN
        RAISE EXCEPTION 'Duration must be greater than 0';
    END IF;

    IF p_logged_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'Cannot log time for future dates';
    END IF;

    -- Create time log entry
    INSERT INTO time_logs (
        organization_id, task_id, user_id, project_id,
        duration_hours, description, work_type, logged_date, is_billable
    ) VALUES (
        v_organization_id, p_task_id, p_user_id, v_task.project_id,
        p_duration_hours, p_description, p_work_type, p_logged_date, p_is_billable
    ) RETURNING id INTO v_time_log_id;

    -- Update task time spent
    UPDATE tasks
    SET time_spent_hours = time_spent_hours + p_duration_hours,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_task_id;

    RETURN v_time_log_id;
END;
$$;

-- =====================================================
-- END OF PROJECT BUSINESS FUNCTIONS
-- =====================================================
