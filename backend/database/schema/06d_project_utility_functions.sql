-- =====================================================
-- NeoDesk Enterprise Platform - Project Utility Functions
-- File: backend/database/schema/06d_project_utility_functions.sql
-- Purpose: Core utility functions and triggers required by other project files
-- Dependencies: 06a_project_core_tables.sql, 06b_project_tasks_sprints.sql, 06c_project_milestones_kanban.sql
-- =====================================================

-- =====================================================
-- UTILITY FUNCTIONS & TRIGGERS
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
    target_project_id UUID;
BEGIN
    -- Get project ID from NEW or OLD record
    target_project_id := COALESCE(NEW.project_id, OLD.project_id);
    
    -- Get task counts for the project
    SELECT 
        COUNT(*) as total,
        COUNT(CASE WHEN status = 'done' THEN 1 END) as completed
    INTO total_tasks, completed_tasks
    FROM tasks 
    WHERE project_id = target_project_id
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
    WHERE id = target_project_id;
    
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

-- =====================================================
-- CORE BUSINESS LOGIC FUNCTIONS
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
-- END OF PROJECT UTILITY FUNCTIONS
-- =====================================================