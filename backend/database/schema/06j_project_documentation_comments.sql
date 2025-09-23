-- =====================================================
-- NeoDesk Enterprise Platform - Project Documentation & Comments
-- File: backend/database/schema/06j_project_documentation_comments.sql
-- Purpose: Comprehensive documentation, comments, and schema metadata
-- Dependencies: All previous project schema files (06a through 06i)
-- =====================================================

-- =====================================================
-- TABLE DOCUMENTATION
-- =====================================================

-- Core Project Tables
COMMENT ON TABLE project_templates IS 'Reusable project configuration templates for quick project setup with predefined workflows, phases, and settings';
COMMENT ON TABLE teams IS 'Organizational teams and project teams with hierarchical structure using ltree for efficient hierarchy queries';
COMMENT ON TABLE team_members IS 'Team membership with roles, responsibilities, allocation tracking, and performance metrics';
COMMENT ON TABLE projects IS 'Core project management with comprehensive tracking, enterprise features, and multi-methodology support';
COMMENT ON TABLE project_members IS 'Project team assignments with role-based permissions and allocation management';

-- Task Management Tables
COMMENT ON TABLE sprints IS 'Agile sprint management with burndown tracking, velocity metrics, and retrospective data';
COMMENT ON TABLE tasks IS 'Comprehensive task management with dependencies, time tracking, workflow states, and business value';
COMMENT ON TABLE task_dependencies IS 'Explicit task dependency relationships with impact tracking and circular dependency prevention';
COMMENT ON TABLE task_comments IS 'Task comments, activity feed, collaboration features with threading and rich content support';
COMMENT ON TABLE time_logs IS 'Detailed time tracking with billing, approval workflows, and project cost management';

-- Planning & Delivery Tables
COMMENT ON TABLE milestones IS 'Project milestones and key deliverables tracking with business impact and quality gates';
COMMENT ON TABLE project_phases IS 'High-level project phases for waterfall and hybrid methodologies with gate criteria';
COMMENT ON TABLE kanban_boards IS 'Customizable kanban board configurations with swim lanes and filtering capabilities';
COMMENT ON TABLE kanban_columns IS 'Kanban workflow columns with WIP limits, automation rules, and status mapping';

-- Workflow Configuration
COMMENT ON TABLE workflow_statuses IS 'Organization-specific workflow status definitions with automation and visual configuration';

-- =====================================================
-- CRITICAL COLUMN DOCUMENTATION
-- =====================================================

-- Project Health & Performance
COMMENT ON COLUMN projects.health_status IS 'Automated project health assessment: green (healthy), yellow (at risk), red (critical), unknown (insufficient data)';
COMMENT ON COLUMN projects.completion_percentage IS 'Calculated completion percentage based on completed tasks vs total tasks in project';
COMMENT ON COLUMN projects.business_priority IS 'Business priority score 1-100 for portfolio prioritization and resource allocation';
COMMENT ON COLUMN projects.strategic_alignment IS 'Business strategy or objective this project supports for executive reporting';

-- Task Management & Estimation
COMMENT ON COLUMN tasks.story_points IS 'Agile story point estimation for effort tracking and velocity calculations';
COMMENT ON COLUMN tasks.depends_on_tasks IS 'Array of task IDs this task depends on for completion - used for dependency management';
COMMENT ON COLUMN tasks.blocks_tasks IS 'Array of task IDs this task blocks - used for impact analysis';
COMMENT ON COLUMN tasks.is_blocked IS 'Automatically calculated field indicating if task is blocked by incomplete dependencies';
COMMENT ON COLUMN tasks.business_value IS 'Business value score 1-100 for prioritization and ROI calculations';
COMMENT ON COLUMN tasks.acceptance_criteria IS 'Array of acceptance criteria that must be met for task completion';

-- Team & Resource Management
COMMENT ON COLUMN teams.hierarchy_path IS 'Materialized path using ltree for efficient hierarchy queries and team reporting';
COMMENT ON COLUMN teams.current_members IS 'Automatically maintained count of active team members via triggers';
COMMENT ON COLUMN team_members.allocation_percentage IS 'Percentage of time allocated to this team (1-100) for capacity planning';
COMMENT ON COLUMN project_members.allocation_percentage IS 'Percentage of time allocated to this project (1-100) for resource planning';

-- Time Tracking & Billing
COMMENT ON COLUMN time_logs.is_billable IS 'Whether this time entry can be billed to client - used for revenue tracking';
COMMENT ON COLUMN time_logs.hourly_rate IS 'Hourly rate for this time entry - can override user default rate';
COMMENT ON COLUMN time_logs.total_cost IS 'Calculated total cost (duration * hourly_rate) for project budgeting';
COMMENT ON COLUMN time_logs.work_type IS 'Category of work performed for detailed project cost analysis';

-- Sprint & Agile Metrics
COMMENT ON COLUMN sprints.burndown_data IS 'JSON array of daily burndown chart data points for sprint visualization';
COMMENT ON COLUMN sprints.team_velocity IS 'Average story points completed per sprint for capacity planning';
COMMENT ON COLUMN sprints.impediments_count IS 'Number of impediments encountered during sprint for process improvement';

-- Milestone & Delivery Tracking
COMMENT ON COLUMN milestones.quality_gate_status IS 'Quality gate status for milestone delivery: not_started, in_progress, passed, failed';
COMMENT ON COLUMN milestones.business_value IS 'Business value score 1-100 for milestone prioritization';
COMMENT ON COLUMN milestones.revenue_impact IS 'Expected revenue impact of milestone completion for business planning';

-- Kanban & Workflow
COMMENT ON COLUMN kanban_columns.wip_limit IS 'Work In Progress limit for this column to optimize flow';
COMMENT ON COLUMN kanban_columns.mapped_task_statuses IS 'Array of task statuses that belong in this column for workflow automation';
COMMENT ON COLUMN kanban_columns.entry_rules IS 'JSON rules for tasks entering this column (validation, assignment, etc.)';
COMMENT ON COLUMN kanban_columns.exit_rules IS 'JSON rules for tasks leaving this column (requirements, approvals, etc.)';

-- =====================================================
-- FUNCTION DOCUMENTATION
-- =====================================================

-- Project Management Functions
COMMENT ON FUNCTION create_project_with_defaults IS 'Creates a new project with default kanban board, columns, team assignments, and applies template configuration if specified';
COMMENT ON FUNCTION get_project_stats IS 'Returns comprehensive project statistics as JSON including tasks, time tracking, team size, and performance metrics for dashboards';
COMMENT ON FUNCTION assign_user_to_project IS 'Assigns a user to a project with role validation, organization verification, and duplicate checking';

-- Task Management Functions
COMMENT ON FUNCTION create_task IS 'Creates a new task with comprehensive validation, auto-numbering, and audit logging';
COMMENT ON FUNCTION update_task_status IS 'Updates task status with workflow validation, automatic field updates, and audit trail';
COMMENT ON FUNCTION assign_task_to_user IS 'Assigns task to user with project membership validation and permission checking';
COMMENT ON FUNCTION log_time_on_task IS 'Logs time against a task with billing calculation and project time aggregation';

-- Sprint & Agile Functions
COMMENT ON FUNCTION create_sprint IS 'Creates a sprint with date validation, overlap checking, and automatic sprint numbering';
COMMENT ON FUNCTION update_sprint_burndown IS 'Updates sprint burndown data with daily progress calculation and ideal line generation';
COMMENT ON FUNCTION calculate_team_velocity IS 'Calculates team velocity based on recent sprint performance for capacity planning';

-- Performance & Maintenance Functions
COMMENT ON FUNCTION update_project_health_status IS 'Automatically calculates and updates project health status based on multiple risk factors and performance indicators';
COMMENT ON FUNCTION update_blocked_tasks IS 'Identifies and updates blocked task status based on dependency completion';
COMMENT ON FUNCTION update_milestone_status IS 'Updates milestone status based on related task completion and timeline analysis';
COMMENT ON FUNCTION analyze_team_performance IS 'Analyzes team performance over specified period with productivity and efficiency metrics';
COMMENT ON FUNCTION get_project_risk_indicators IS 'Analyzes project risk factors and provides risk score with mitigation recommendations';

-- Utility & Trigger Functions
COMMENT ON FUNCTION validate_task_dependency IS 'Prevents circular task dependencies using recursive CTE validation before insertion';
COMMENT ON FUNCTION update_team_hierarchy IS 'Maintains team hierarchy path using ltree for efficient hierarchy queries';
COMMENT ON FUNCTION update_team_member_count IS 'Automatically maintains team member count when members are added/removed/status changed';
COMMENT ON FUNCTION assign_task_number IS 'Auto-assigns sequential task numbers within project scope for task identification';
COMMENT ON FUNCTION update_project_completion IS 'Automatically updates project completion percentage when task status changes';

-- Archive & Cleanup Functions
COMMENT ON FUNCTION archive_completed_projects IS 'Archives projects that have been completed for specified number of days';
COMMENT ON FUNCTION cleanup_old_time_logs IS 'Removes old draft time logs and archives old approved logs for data retention compliance';
COMMENT ON FUNCTION calculate_budget_utilization IS 'Calculates detailed budget utilization including time costs and resource expenses';

-- =====================================================
-- VIEW DOCUMENTATION
-- =====================================================

-- Analytics Views
COMMENT ON VIEW v_project_overview IS 'Comprehensive project overview with statistics, health indicators, budget utilization, and performance metrics for executive dashboards';
COMMENT ON VIEW v_task_summary_by_project IS 'Task analytics by project including status, priority, type breakdowns, effort tracking, and completion rates for project reporting';
COMMENT ON VIEW v_team_workload IS 'Team member workload analysis across projects with capacity indicators, time tracking, and performance metrics for resource management';
COMMENT ON VIEW v_sprint_burndown IS 'Daily sprint burndown data with ideal vs actual progress for sprint tracking and velocity analysis';
COMMENT ON VIEW v_sprint_performance IS 'Sprint performance summary with delivery assessment, velocity metrics, and capacity utilization for agile reporting';
COMMENT ON VIEW v_time_tracking_summary IS 'Time tracking analytics with work type breakdown, billable vs non-billable hours, and financial summary for billing and cost analysis';
COMMENT ON VIEW v_milestone_performance IS 'Milestone delivery performance with timeline analysis, business impact assessment, and dependency tracking';
COMMENT ON VIEW v_organization_summary IS 'Organization-level project portfolio summary with health metrics, budget overview, and team utilization for executive reporting';

-- =====================================================
-- SCHEMA DESIGN PRINCIPLES DOCUMENTATION
-- =====================================================

/*
SCHEMA DESIGN PRINCIPLES FOR NEODESK PROJECT MANAGEMENT

1. ENTERPRISE-GRADE MULTI-TENANCY
   - Every table has organization_id for tenant isolation
   - Row Level Security (RLS) enabled on all tenant tables
   - Subdomain-based organization access pattern
   - Comprehensive data isolation and security

2. COMPREHENSIVE AUDIT TRAIL
   - All tables include created_at, updated_at, deleted_at
   - Soft deletes preserve data integrity and audit history
   - created_by_user_id and updated_by_user_id for accountability
   - Integration with audit_logs table for compliance

3. HIERARCHICAL DATA MANAGEMENT
   - Teams use ltree for efficient hierarchy queries
   - Projects support parent-child relationships
   - Tasks support epic -> story -> task -> subtask hierarchy
   - Materialized paths for performance optimization

4. FLEXIBLE EXTENSIBILITY
   - metadata JSONB fields for organization-specific data
   - custom_fields JSONB for user-defined attributes
   - settings and configuration JSONB fields
   - Template system for reusable configurations

5. BUSINESS LOGIC ENFORCEMENT
   - Comprehensive constraints at database level
   - Triggers for automatic calculations and validations
   - Circular dependency prevention for tasks
   - Status workflow validation and automation

6. PERFORMANCE OPTIMIZATION
   - Strategic indexing for common query patterns
   - Partial indexes for filtered queries
   - GIN indexes for array and JSONB operations
   - Materialized paths for hierarchy traversal

7. ENTERPRISE REPORTING
   - Comprehensive views for analytics and reporting
   - Performance metrics calculation
   - Business intelligence support
   - Real-time dashboard data

8. COMPLIANCE & GOVERNANCE
   - GDPR-ready with PII identification
   - SOX compliance with audit requirements
   - Role-based access control integration
   - Data retention and archival support

9. AGILE & TRADITIONAL PROJECT SUPPORT
   - Sprint management for agile methodologies
   - Phase management for waterfall approaches
   - Hybrid methodology support
   - Flexible workflow configuration

10. FINANCIAL & RESOURCE TRACKING
    - Time tracking with billing integration
    - Budget management and utilization
    - Resource allocation and capacity planning
    - Cost center and financial reporting

SCHEMA EVOLUTION GUIDELINES:
- Always add organization_id to new tables
- Enable RLS and create organization isolation policies
- Include standard audit fields (created_at, updated_at, deleted_at)
- Add appropriate indexes for query performance
- Document all tables, columns, and functions
- Follow naming conventions (snake_case, descriptive names)
- Validate business rules with constraints and triggers
- Consider multi-tenancy implications for all changes
*/

-- =====================================================
-- PERFORMANCE TUNING RECOMMENDATIONS
-- =====================================================

/*
PERFORMANCE OPTIMIZATION CHECKLIST FOR PRODUCTION

1. INDEX OPTIMIZATION
   - Monitor query performance with pg_stat_statements
   - Add composite indexes for common WHERE clauses
   - Use partial indexes for filtered queries (deleted_at IS NULL)
   - Consider GIN indexes for array and JSONB columns

2. QUERY OPTIMIZATION
   - Use EXPLAIN ANALYZE for slow queries
   - Optimize views with materialized views for heavy analytics
   - Consider query result caching for dashboard data
   - Use connection pooling (PgBouncer) for high concurrency

3. TABLE PARTITIONING (Future Consideration)
   - Partition large tables by organization_id or date
   - Consider partitioning time_logs by logged_date
   - Partition audit_logs by created_at for retention

4. MAINTENANCE TASKS
   - Schedule VACUUM and ANALYZE operations
   - Monitor table bloat and reindex when necessary
   - Archive old data according to retention policies
   - Clean up draft time logs and temporary data

5. MONITORING & ALERTING
   - Set up monitoring for slow queries
   - Monitor connection counts and pool usage
   - Track database size and growth trends
   - Alert on failed constraint violations

6. BACKUP & RECOVERY
   - Implement point-in-time recovery (PITR)
   - Test backup restoration procedures
   - Consider read replicas for reporting workloads
   - Document disaster recovery procedures
*/

-- =====================================================
-- SECURITY CONFIGURATION CHECKLIST
-- =====================================================

/*
SECURITY HARDENING CHECKLIST FOR PRODUCTION

1. DATABASE SECURITY
   - Ensure all RLS policies are properly configured
   - Test organization isolation thoroughly
   - Use separate database users for different services
   - Implement connection encryption (SSL/TLS)

2. ACCESS CONTROL
   - Grant minimum required privileges to database users
   - Use connection pooling with limited database connections
   - Implement database firewall rules
   - Regular security audits and penetration testing

3. DATA PROTECTION
   - Encrypt sensitive data at application level if required
   - Implement data masking for non-production environments
   - Set up secure backup encryption
   - Document data classification and handling procedures

4. AUDIT & COMPLIANCE
   - Enable comprehensive audit logging
   - Set up log rotation and retention
   - Monitor for suspicious access patterns
   - Regular compliance assessments

5. INCIDENT RESPONSE
   - Document security incident procedures
   - Set up automated security alerts
   - Regular security training for development team
   - Maintain security contact information
*/

-- =====================================================
-- MIGRATION INTEGRATION INSTRUCTIONS
-- =====================================================

/*
INTEGRATION WITH MIGRATION RUNNER (00_migration_runner.sql)

Add these entries to the main migration runner to execute project schema files in order:

-- Project Management Schema Files (Add to migration_runner.sql)
IF NOT migration_exists('06a_project_core_tables') THEN
    RAISE NOTICE 'Running 06a_project_core_tables.sql...';
    \i 06a_project_core_tables.sql
    PERFORM log_migration('06a_project_core_tables', 'Project Core Tables - Templates, Teams, Projects, Members');
    RAISE NOTICE 'Completed 06a_project_core_tables.sql';
ELSE
    RAISE NOTICE 'Skipping 06a_project_core_tables.sql (already applied)';
END IF;

IF NOT migration_exists('06b_project_tasks_sprints') THEN
    RAISE NOTICE 'Running 06b_project_tasks_sprints.sql...';
    \i 06b_project_tasks_sprints.sql
    PERFORM log_migration('06b_project_tasks_sprints', 'Tasks, Sprints, Comments, Time Tracking');
    RAISE NOTICE 'Completed 06b_project_tasks_sprints.sql';
ELSE
    RAISE NOTICE 'Skipping 06b_project_tasks_sprints.sql (already applied)';
END IF;

IF NOT migration_exists('06c_project_milestones_kanban') THEN
    RAISE NOTICE 'Running 06c_project_milestones_kanban.sql...';
    \i 06c_project_milestones_kanban.sql
    PERFORM log_migration('06c_project_milestones_kanban', 'Milestones, Phases, Kanban Boards');
    RAISE NOTICE 'Completed 06c_project_milestones_kanban.sql';
ELSE
    RAISE NOTICE 'Skipping 06c_project_milestones_kanban.sql (already applied)';
END IF;

IF NOT migration_exists('06d_project_functions_views') THEN
    RAISE NOTICE 'Running 06d_project_functions_views.sql...';
    \i 06d_project_functions_views.sql
    PERFORM log_migration('06d_project_functions_views', 'Project Utility Functions and Triggers');
    RAISE NOTICE 'Completed 06d_project_functions_views.sql';
ELSE
    RAISE NOTICE 'Skipping 06d_project_functions_views.sql (already applied)';
END IF;

IF NOT migration_exists('06e_project_business_functions') THEN
    RAISE NOTICE 'Running 06e_project_business_functions.sql...';
    \i 06e_project_business_functions.sql
    PERFORM log_migration('06e_project_business_functions', 'Project Business Logic Functions');
    RAISE NOTICE 'Completed 06e_project_business_functions.sql';
ELSE
    RAISE NOTICE 'Skipping 06e_project_business_functions.sql (already applied)';
END IF;

IF NOT migration_exists('06f_project_performance_functions') THEN
    RAISE NOTICE 'Running 06f_project_performance_functions.sql...';
    \i 06f_project_performance_functions.sql
    PERFORM log_migration('06f_project_performance_functions', 'Performance and Maintenance Functions');
    RAISE NOTICE 'Completed 06f_project_performance_functions.sql';
ELSE
    RAISE NOTICE 'Skipping 06f_project_performance_functions.sql (already applied)';
END IF;

IF NOT migration_exists('06g_project_triggers_updated_at') THEN
    RAISE NOTICE 'Running 06g_project_triggers_updated_at.sql...';
    \i 06g_project_triggers_updated_at.sql
    PERFORM log_migration('06g_project_triggers_updated_at', 'Updated_At Triggers for Project Tables');
    RAISE NOTICE 'Completed 06g_project_triggers_updated_at.sql';
ELSE
    RAISE NOTICE 'Skipping 06g_project_triggers_updated_at.sql (already applied)';
END IF;

IF NOT migration_exists('06h_project_permissions_data') THEN
    RAISE NOTICE 'Running 06h_project_permissions_data.sql...';
    \i 06h_project_permissions_data.sql
    PERFORM log_migration('06h_project_permissions_data', 'Project Permissions and Initial Data');
    RAISE NOTICE 'Completed 06h_project_permissions_data.sql';
ELSE
    RAISE NOTICE 'Skipping 06h_project_permissions_data.sql (already applied)';
END IF;

IF NOT migration_exists('06i_project_analytics_views') THEN
    RAISE NOTICE 'Running 06i_project_analytics_views.sql...';
    \i 06i_project_analytics_views.sql
    PERFORM log_migration('06i_project_analytics_views', 'Project Analytics and Reporting Views');
    RAISE NOTICE 'Completed 06i_project_analytics_views.sql';
ELSE
    RAISE NOTICE 'Skipping 06i_project_analytics_views.sql (already applied)';
END IF;

IF NOT migration_exists('06j_project_documentation_comments') THEN
    RAISE NOTICE 'Running 06j_project_documentation_comments.sql...';
    \i 06j_project_documentation_comments.sql
    PERFORM log_migration('06j_project_documentation_comments', 'Project Schema Documentation and Comments');
    RAISE NOTICE 'Completed 06j_project_documentation_comments.sql';
ELSE
    RAISE NOTICE 'Skipping 06j_project_documentation_comments.sql (already applied)';
END IF;
*/

-- =====================================================
-- DEVELOPMENT WORKFLOW RECOMMENDATIONS
-- =====================================================

/*
RECOMMENDED DEVELOPMENT WORKFLOW FOR PROJECT MANAGEMENT MODULE

1. DATABASE SETUP
   - Run migrations in order (01_foundation through 06j_project_documentation_comments)
   - Verify all RLS policies are working correctly
   - Test organization isolation with sample data
   - Set up development user with appropriate permissions

2. BACKEND API DEVELOPMENT
   - Create project management service (Go or Node.js)
   - Implement authentication middleware with organization context
   - Create REST endpoints for each entity (projects, tasks, sprints, etc.)
   - Add GraphQL resolvers for complex queries if using GraphQL
   - Implement real-time updates with WebSocket/Socket.io

3. FRONTEND INTEGRATION
   - Create project management pages in Next.js
   - Implement kanban board component with drag-and-drop
   - Add sprint planning and management interfaces
   - Create dashboard with analytics views
   - Implement real-time updates for collaborative editing

4. TESTING STRATEGY
   - Unit tests for all business logic functions
   - Integration tests for API endpoints
   - E2E tests for critical user workflows
   - Performance tests for large datasets
   - Security tests for tenant isolation

5. DEPLOYMENT CHECKLIST
   - Performance tuning with production data volumes
   - Security review and penetration testing
   - Backup and recovery testing
   - Monitoring and alerting setup
   - Documentation for operations team
*/

-- =====================================================
-- SCHEMA FILE SUMMARY
-- =====================================================

/*
PROJECT MANAGEMENT SCHEMA FILES SUMMARY

06a_project_core_tables.sql (750 lines)
- Project templates for reusable configurations
- Teams with hierarchical structure using ltree
- Team membership with roles and allocations
- Core projects table with comprehensive tracking
- Project member assignments with permissions

06b_project_tasks_sprints.sql (650 lines)
- Sprint management with burndown tracking
- Comprehensive task management with dependencies
- Task relationships and dependency tracking
- Task comments with threading and rich content
- Time logging with billing and approval workflows

06c_project_milestones_kanban.sql (400 lines)
- Milestone tracking with business impact
- Project phases for waterfall methodologies
- Customizable kanban boards with multiple views
- Kanban columns with WIP limits and automation

06d_project_functions_views.sql (300 lines)
- Utility functions for hierarchy and triggers
- Core business logic functions
- Project creation with default structure
- Basic reporting and statistics functions

06e_project_business_functions.sql (600 lines)
- Advanced business logic functions
- Task creation, assignment, and status updates
- Sprint creation and management
- Time logging with comprehensive validation

06f_project_performance_functions.sql (500 lines)
- Performance optimization functions
- Health status calculation and monitoring
- Team velocity and burndown calculations
- Risk analysis and project assessment
- Archive and cleanup maintenance functions

06g_project_triggers_updated_at.sql (200 lines)
- Updated_at triggers for all project tables
- Consistent trigger creation with error handling
- Maintains audit trail automatically

06h_project_permissions_data.sql (600 lines)
- 50+ project-specific permissions
- Role-based permission assignments
- System project templates and initial data
- Workflow status configurations

06i_project_analytics_views.sql (700 lines)
- Comprehensive analytics views for reporting
- Project overview with health indicators
- Team workload and performance analysis
- Sprint burndown and performance metrics
- Time tracking and financial summaries
- Organization-level portfolio views

06j_project_documentation_comments.sql (400 lines)
- Comprehensive documentation for all tables and columns
- Function documentation with usage examples
- Schema design principles and guidelines
- Performance tuning recommendations
- Security configuration checklist
- Migration integration instructions

TOTAL: ~4,200 lines of enterprise-grade PostgreSQL schema
*/

-- =====================================================
-- END OF PROJECT MANAGEMENT SCHEMA DOCUMENTATION
-- =====================================================