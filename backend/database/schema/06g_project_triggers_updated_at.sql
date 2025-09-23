-- =====================================================
-- NeoDesk Enterprise Platform - Project Updated_At Triggers
-- File: backend/database/schema/06g_project_triggers_updated_at.sql
-- Purpose: Create all updated_at triggers for project management tables
-- Dependencies: 06a_project_core_tables.sql, 06b_project_tasks_sprints.sql, 06c_project_milestones_kanban.sql
-- =====================================================

-- =====================================================
-- TRIGGERS FOR UPDATED_AT FIELDS
-- =====================================================

-- Project Templates updated_at trigger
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

-- Teams updated_at trigger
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

-- Team Members updated_at trigger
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

-- Projects updated_at trigger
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

-- Project Members updated_at trigger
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

-- Sprints updated_at trigger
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

-- Tasks updated_at trigger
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

-- Task Dependencies updated_at trigger
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.triggers
                   WHERE trigger_name = 'trigger_task_dependencies_updated_at'
                   AND event_object_table = 'task_dependencies') THEN
        CREATE TRIGGER trigger_task_dependencies_updated_at
            BEFORE UPDATE ON task_dependencies
            FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END
$$;

-- Task Comments updated_at trigger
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

-- Time Logs updated_at trigger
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

-- Milestones updated_at trigger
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

-- Project Phases updated_at trigger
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

-- Kanban Boards updated_at trigger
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

-- Kanban Columns updated_at trigger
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
-- END OF PROJECT UPDATED_AT TRIGGERS
-- =====================================================