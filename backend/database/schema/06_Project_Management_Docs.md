# NeoDesk Project Management - Complete API & Development Documentation

## Table of Contents
1. [Schema Overview](#schema-overview)
2. [Database Architecture](#database-architecture)
3. [Core Entities & Relationships](#core-entities--relationships)
4. [API Design Guidelines](#api-design-guidelines)
5. [Business Logic Patterns](#business-logic-patterns)
6. [Security & Authentication](#security--authentication)
7. [Performance Considerations](#performance-considerations)
8. [Real-time Features](#real-time-features)
9. [Integration Points](#integration-points)
10. [Error Handling](#error-handling)

---

## Schema Overview

### Architecture Principles
- **Multi-tenant SaaS** with organization-based isolation
- **Row Level Security (RLS)** for data protection
- **Comprehensive audit trails** for compliance
- **Hierarchical data structures** using PostgreSQL ltree
- **Flexible extensibility** with JSONB fields
- **Enterprise-grade constraints** and validation

### File Structure
```
06a_project_core_tables.sql     - Templates, Teams, Projects, Members
06b_project_tasks_sprints.sql   - Tasks, Sprints, Comments, Time Tracking
06c_project_milestones_kanban.sql - Milestones, Phases, Kanban Boards
06d_project_functions_views.sql  - Utility Functions and Triggers
06e_project_business_functions.sql - Business Logic Functions
06f_project_performance_functions.sql - Performance & Monitoring
06g_project_triggers_updated_at.sql - Audit Triggers
06h_project_permissions_data.sql - Permissions & Seed Data
06i_project_analytics_views.sql  - Analytics & Reporting Views
06j_project_documentation_comments.sql - Documentation
```

---

## Database Architecture

### Multi-Tenancy Pattern
```sql
-- Every table includes organization_id for tenant isolation
organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE

-- RLS Policy Example
CREATE POLICY org_isolation_projects ON projects
FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
```

### Standard Table Structure
```sql
CREATE TABLE example_table (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    
    -- Business fields here
    
    -- Standard audit fields
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    created_by_user_id UUID REFERENCES users(id),
    
    -- Extensibility
    metadata JSONB DEFAULT '{}',
    custom_fields JSONB DEFAULT '{}'
);
```

---

## Core Entities & Relationships

### 1. Project Templates
**Purpose**: Reusable project configurations for quick setup

**Key Fields**:
- `name`, `display_name`, `description`
- `template_category`: 'software', 'marketing', 'operations', 'research', 'generic'
- `is_system_template`: Boolean for system-provided templates
- `default_settings`: JSONB configuration
- `workflow_config`: Default workflow setup
- `default_phases`: Array of project phases

**API Endpoints**:
```
GET    /api/project-templates
POST   /api/project-templates
GET    /api/project-templates/{id}
PUT    /api/project-templates/{id}
DELETE /api/project-templates/{id}
```

**Business Logic**:
```javascript
// Template application during project creation
const applyTemplate = async (projectId, templateId) => {
  const template = await getTemplate(templateId);
  await updateProject(projectId, {
    workflow_config: template.workflow_config,
    custom_fields: template.field_config
  });
  await createDefaultKanbanBoard(projectId, template.workflow_config);
};
```

### 2. Teams
**Purpose**: Hierarchical team management with ltree for efficient queries

**Key Fields**:
- `hierarchy_path`: LTREE for efficient hierarchy queries
- `team_level`: Integer depth in hierarchy
- `parent_team_id`: Self-referencing for tree structure
- `team_type`: 'department', 'project', 'cross_functional', 'temporary'
- `current_members`: Auto-maintained member count

**API Endpoints**:
```
GET    /api/teams
POST   /api/teams
GET    /api/teams/{id}
PUT    /api/teams/{id}
DELETE /api/teams/{id}
GET    /api/teams/{id}/members
POST   /api/teams/{id}/members
GET    /api/teams/hierarchy
```

**Business Logic**:
```javascript
// Hierarchy management
const getTeamHierarchy = async (organizationId) => {
  return await db.query(`
    SELECT *, nlevel(hierarchy_path) as level
    FROM teams 
    WHERE organization_id = $1 
    ORDER BY hierarchy_path
  `, [organizationId]);
};

const addTeamMember = async (teamId, userId, role) => {
  // Auto-increment team member count via trigger
  return await db.query(`
    INSERT INTO team_members (team_id, user_id, team_role)
    VALUES ($1, $2, $3)
  `, [teamId, userId, role]);
};
```

### 3. Projects
**Purpose**: Core project management with comprehensive tracking

**Key Fields**:
- `project_key`: Unique identifier (e.g., "PROJ", "DEV")
- `methodology`: 'agile', 'waterfall', 'kanban', 'scrum', 'hybrid'
- `health_status`: Auto-calculated 'green', 'yellow', 'red', 'unknown'
- `completion_percentage`: Auto-calculated from tasks
- `business_priority`: 1-100 for portfolio prioritization

**API Endpoints**:
```
GET    /api/projects
POST   /api/projects
GET    /api/projects/{id}
PUT    /api/projects/{id}
DELETE /api/projects/{id}
GET    /api/projects/{id}/statistics
GET    /api/projects/{id}/health
POST   /api/projects/{id}/members
```

**Business Logic**:
```javascript
// Project creation with defaults
const createProject = async (projectData) => {
  const project = await db.func('create_project_with_defaults', [
    projectData.organization_id,
    projectData.name,
    projectData.project_key,
    projectData.project_type,
    projectData.methodology,
    projectData.template_id,
    projectData.project_manager_id,
    projectData.created_by_user_id
  ]);
  return project;
};

// Get project statistics
const getProjectStats = async (projectId) => {
  const stats = await db.func('get_project_stats', [projectId]);
  return stats; // Returns JSONB with comprehensive metrics
};
```

### 4. Tasks
**Purpose**: Comprehensive task management with dependencies and workflow

**Key Fields**:
- `task_number`: Auto-assigned sequential number within project
- `task_type`: 'epic', 'story', 'task', 'subtask', 'bug', 'improvement', 'spike'
- `depends_on_tasks`: Array of task IDs for dependencies
- `is_blocked`: Auto-calculated based on dependencies
- `story_points`: Agile estimation
- `acceptance_criteria`: Array of completion criteria

**API Endpoints**:
```
GET    /api/projects/{projectId}/tasks
POST   /api/projects/{projectId}/tasks
GET    /api/tasks/{id}
PUT    /api/tasks/{id}
DELETE /api/tasks/{id}
POST   /api/tasks/{id}/comments
PUT    /api/tasks/{id}/status
POST   /api/tasks/{id}/assign
POST   /api/tasks/{id}/time-logs
GET    /api/tasks/{id}/dependencies
POST   /api/tasks/{id}/dependencies
```

**Business Logic**:
```javascript
// Task creation with validation
const createTask = async (taskData) => {
  const task = await db.func('create_task', [
    taskData.project_id,
    taskData.title,
    taskData.description,
    taskData.task_type,
    taskData.assigned_to_user_id,
    taskData.reporter_user_id,
    taskData.priority,
    taskData.story_points,
    taskData.due_date,
    taskData.parent_task_id,
    taskData.epic_id
  ]);
  return task;
};

// Status update with workflow validation
const updateTaskStatus = async (taskId, newStatus, userId, comment) => {
  const result = await db.func('update_task_status', [
    taskId, newStatus, userId, null, comment
  ]);
  
  // Trigger real-time updates
  await notifyTaskUpdate(taskId, newStatus);
  return result;
};

// Dependency management with circular detection
const addTaskDependency = async (sourceTaskId, targetTaskId, type) => {
  // Function automatically validates circular dependencies
  return await db.query(`
    INSERT INTO task_dependencies (source_task_id, target_task_id, dependency_type)
    VALUES ($1, $2, $3)
  `, [sourceTaskId, targetTaskId, type]);
};
```

### 5. Sprints
**Purpose**: Agile sprint management with burndown tracking

**Key Fields**:
- `sprint_number`: Sequential within project
- `story_points_committed` / `story_points_completed`
- `burndown_data`: JSONB array of daily progress
- `team_velocity`: Average story points per sprint

**API Endpoints**:
```
GET    /api/projects/{projectId}/sprints
POST   /api/projects/{projectId}/sprints
GET    /api/sprints/{id}
PUT    /api/sprints/{id}
DELETE /api/sprints/{id}
GET    /api/sprints/{id}/burndown
POST   /api/sprints/{id}/start
POST   /api/sprints/{id}/complete
```

**Business Logic**:
```javascript
// Sprint creation with validation
const createSprint = async (sprintData) => {
  const sprint = await db.func('create_sprint', [
    sprintData.project_id,
    sprintData.name,
    sprintData.goal,
    sprintData.start_date,
    sprintData.end_date,
    sprintData.created_by_user_id
  ]);
  return sprint;
};

// Burndown chart generation
const updateSprintBurndown = async (sprintId) => {
  const burndownData = await db.func('update_sprint_burndown', [sprintId]);
  return burndownData; // JSONB array with daily data points
};
```

### 6. Time Logs
**Purpose**: Detailed time tracking with billing and approval

**Key Fields**:
- `duration_hours`: Decimal time spent
- `is_billable`: Boolean for billing
- `hourly_rate`: Rate for this entry
- `work_type`: 'development', 'testing', 'meeting', etc.
- `status`: 'draft', 'submitted', 'approved', 'rejected', 'invoiced'

**API Endpoints**:
```
GET    /api/time-logs
POST   /api/time-logs
GET    /api/time-logs/{id}
PUT    /api/time-logs/{id}
DELETE /api/time-logs/{id}
POST   /api/time-logs/{id}/approve
GET    /api/projects/{projectId}/time-summary
GET    /api/users/{userId}/time-summary
```

**Business Logic**:
```javascript
// Time logging with validation
const logTime = async (timeData) => {
  const timeLog = await db.func('log_time_on_task', [
    timeData.task_id,
    timeData.user_id,
    timeData.duration_hours,
    timeData.description,
    timeData.work_type,
    timeData.logged_date,
    timeData.is_billable
  ]);
  
  // Update task time automatically via trigger
  return timeLog;
};
```

### 7. Kanban Boards & Columns
**Purpose**: Customizable workflow visualization

**Key Fields**:
- `board_type`: 'project', 'team', 'personal', 'sprint'
- `wip_limit`: Work in progress limits
- `mapped_task_statuses`: Array of statuses for this column
- `entry_rules` / `exit_rules`: JSONB automation rules

**API Endpoints**:
```
GET    /api/projects/{projectId}/boards
POST   /api/projects/{projectId}/boards
GET    /api/boards/{id}
PUT    /api/boards/{id}
POST   /api/boards/{id}/columns
PUT    /api/columns/{id}
GET    /api/boards/{id}/tasks
POST   /api/tasks/{taskId}/move
```

---

## API Design Guidelines

### 1. Authentication & Context
```javascript
// Middleware for organization context
const setOrganizationContext = async (req, res, next) => {
  const orgId = req.user.organization_id;
  await db.query('SET app.current_organization_id = $1', [orgId]);
  next();
};

// All API routes require organization context for RLS
app.use('/api', authenticateUser, setOrganizationContext);
```

### 2. Standard Response Format
```javascript
// Success Response
{
  "success": true,
  "data": { ... },
  "meta": {
    "total": 100,
    "page": 1,
    "limit": 20
  }
}

// Error Response
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Invalid project key format",
    "details": { ... }
  }
}
```

### 3. Filtering & Pagination
```javascript
// Standard query parameters
GET /api/projects?
  status=active&
  health_status=red&
  page=1&
  limit=20&
  sort=created_at&
  order=desc&
  search=web%20app

// Implementation
const getProjects = async (filters) => {
  const { status, health_status, page = 1, limit = 20, sort = 'created_at', order = 'desc', search } = filters;
  
  let query = `
    SELECT * FROM v_project_overview 
    WHERE organization_id = current_setting('app.current_organization_id', true)::UUID
  `;
  
  const params = [];
  let paramIndex = 1;
  
  if (status) {
    query += ` AND status = $${paramIndex++}`;
    params.push(status);
  }
  
  if (search) {
    query += ` AND (name ILIKE $${paramIndex++} OR description ILIKE $${paramIndex++})`;
    params.push(`%${search}%`, `%${search}%`);
  }
  
  query += ` ORDER BY ${sort} ${order} LIMIT $${paramIndex++} OFFSET $${paramIndex++}`;
  params.push(limit, (page - 1) * limit);
  
  return await db.query(query, params);
};
```

### 4. Bulk Operations
```javascript
// Bulk task updates
POST /api/tasks/bulk-update
{
  "task_ids": ["uuid1", "uuid2", "uuid3"],
  "updates": {
    "status": "in_progress",
    "assigned_to_user_id": "user-uuid"
  }
}

// Implementation with transaction
const bulkUpdateTasks = async (taskIds, updates) => {
  return await db.transaction(async (tx) => {
    const results = [];
    for (const taskId of taskIds) {
      const result = await tx.query(`
        UPDATE tasks SET 
          status = COALESCE($1, status),
          assigned_to_user_id = COALESCE($2, assigned_to_user_id),
          updated_at = CURRENT_TIMESTAMP
        WHERE id = $3 AND organization_id = current_setting('app.current_organization_id', true)::UUID
        RETURNING *
      `, [updates.status, updates.assigned_to_user_id, taskId]);
      results.push(result[0]);
    }
    return results;
  });
};
```

---

## Business Logic Patterns

### 1. State Management
```javascript
// Task status transitions with validation
const VALID_TRANSITIONS = {
  'todo': ['in_progress', 'cancelled'],
  'in_progress': ['review', 'testing', 'done', 'cancelled'],
  'review': ['in_progress', 'testing', 'done'],
  'testing': ['in_progress', 'review', 'done'],
  'done': ['in_progress'], // Reopening
  'cancelled': ['todo'] // Reactivating
};

const validateStatusTransition = (currentStatus, newStatus) => {
  return VALID_TRANSITIONS[currentStatus]?.includes(newStatus);
};
```

### 2. Business Rules Engine
```javascript
// Automatic assignment rules
const applyAutoAssignmentRules = async (taskId, newStatus) => {
  const rules = await db.query(`
    SELECT auto_assign_on_status FROM projects p
    JOIN tasks t ON p.id = t.project_id
    WHERE t.id = $1
  `, [taskId]);
  
  const autoAssignRules = rules[0]?.auto_assign_on_status || {};
  
  if (autoAssignRules[newStatus]) {
    await db.query(`
      UPDATE tasks SET assigned_to_user_id = $1
      WHERE id = $2
    `, [autoAssignRules[newStatus], taskId]);
  }
};
```

### 3. Performance Monitoring
```javascript
// Automated health status updates (run via cron)
const updateProjectHealthStatuses = async () => {
  const updatedCount = await db.func('update_project_health_status');
  console.log(`Updated health status for ${updatedCount} projects`);
  
  // Notify stakeholders of critical projects
  const criticalProjects = await db.query(`
    SELECT * FROM projects 
    WHERE health_status = 'red' 
    AND organization_id = current_setting('app.current_organization_id', true)::UUID
  `);
  
  for (const project of criticalProjects) {
    await notifyProjectStakeholders(project.id, 'health_critical');
  }
};
```

---

## Security & Authentication

### 1. Row Level Security
```sql
-- Automatically applied to all queries
CREATE POLICY org_isolation_projects ON projects
FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
```

### 2. Permission Checking
```javascript
const checkPermission = async (userId, permission, resourceId = null) => {
  const hasPermission = await db.query(`
    SELECT check_user_permission($1, $2, $3) as has_permission
  `, [userId, permission, resourceId]);
  
  return hasPermission[0].has_permission;
};

// Middleware for route protection
const requirePermission = (permission) => {
  return async (req, res, next) => {
    const hasPermission = await checkPermission(req.user.id, permission, req.params.id);
    if (!hasPermission) {
      return res.status(403).json({ error: 'Insufficient permissions' });
    }
    next();
  };
};

// Usage
app.get('/api/projects/:id', requirePermission('projects.view'), getProject);
app.put('/api/projects/:id', requirePermission('projects.edit'), updateProject);
```

### 3. Audit Logging
```javascript
// Automatic audit logging via triggers + manual business events
const logBusinessEvent = async (userId, action, resourceType, resourceId, details) => {
  await db.func('log_audit_event', [
    req.user.organization_id,
    action,
    'project_management',
    resourceType,
    resourceId,
    userId,
    `${action} ${resourceType}`,
    null, // old_values
    details, // new_values
    {}, // metadata
    0.5, // risk_score
    'user_action' // event_source
  ]);
};
```

---

## Performance Considerations

### 1. Database Optimization
```javascript
// Use views for complex reporting
const getProjectDashboard = async (organizationId) => {
  return await db.query(`
    SELECT * FROM v_project_overview 
    WHERE organization_id = $1
    ORDER BY health_status DESC, business_priority DESC
  `, [organizationId]);
};

// Efficient hierarchy queries with ltree
const getTeamSubtree = async (teamId) => {
  return await db.query(`
    SELECT * FROM teams 
    WHERE hierarchy_path <@ (
      SELECT hierarchy_path FROM teams WHERE id = $1
    )
  `, [teamId]);
};
```

### 2. Caching Strategy
```javascript
// Redis caching for frequently accessed data
const getProjectStats = async (projectId) => {
  const cacheKey = `project:${projectId}:stats`;
  let stats = await redis.get(cacheKey);
  
  if (!stats) {
    stats = await db.func('get_project_stats', [projectId]);
    await redis.setex(cacheKey, 300, JSON.stringify(stats)); // 5 min cache
  } else {
    stats = JSON.parse(stats);
  }
  
  return stats;
};
```

### 3. Background Jobs
```javascript
// Queue maintenance tasks
const scheduleMaintenanceTasks = () => {
  // Daily health status updates
  agenda.define('update project health', async () => {
    await updateProjectHealthStatuses();
  });
  
  // Weekly cleanup
  agenda.define('cleanup old data', async () => {
    await db.func('cleanup_old_time_logs');
    await db.func('archive_completed_projects', [30]);
  });
  
  agenda.every('1 hour', 'update project health');
  agenda.every('1 week', 'cleanup old data');
};
```

---

## Real-time Features

### 1. WebSocket Integration
```javascript
// Socket.io setup for real-time collaboration
const setupRealTimeUpdates = (io) => {
  io.on('connection', (socket) => {
    socket.on('join_project', (projectId) => {
      socket.join(`project_${projectId}`);
    });
    
    socket.on('task_update', async (data) => {
      // Update task in database
      await updateTask(data.taskId, data.updates);
      
      // Broadcast to all project members
      socket.to(`project_${data.projectId}`).emit('task_updated', {
        taskId: data.taskId,
        updates: data.updates,
        updatedBy: socket.user.name
      });
    });
  });
};

// Emit updates from API endpoints
const updateTaskWithNotification = async (taskId, updates) => {
  const task = await updateTask(taskId, updates);
  
  // Emit real-time update
  io.to(`project_${task.project_id}`).emit('task_updated', {
    taskId,
    updates,
    task
  });
  
  return task;
};
```

### 2. Activity Feeds
```javascript
// Real-time activity tracking
const trackActivity = async (userId, action, resourceType, resourceId, details) => {
  const activity = {
    user_id: userId,
    action,
    resource_type: resourceType,
    resource_id: resourceId,
    details,
    timestamp: new Date()
  };
  
  // Store in database
  await db.query(`
    INSERT INTO activities (user_id, action, resource_type, resource_id, details)
    VALUES ($1, $2, $3, $4, $5)
  `, [userId, action, resourceType, resourceId, details]);
  
  // Emit to relevant users
  io.to(`project_${details.project_id}`).emit('activity', activity);
};
```

---

## Integration Points

### 1. External Tool Integration
```javascript
// Webhook endpoints for external tools
app.post('/api/webhooks/github', async (req, res) => {
  const { commits, repository } = req.body;
  
  for (const commit of commits) {
    // Extract task references from commit message
    const taskMatches = commit.message.match(/(?:fixes|closes|refs)\s+#(\d+)/gi);
    
    for (const match of taskMatches || []) {
      const taskNumber = match.match(/\d+/)[0];
      
      // Find task and update
      const task = await db.query(`
        SELECT id FROM tasks 
        WHERE task_number = $1 AND project_id IN (
          SELECT id FROM projects WHERE repository_url LIKE '%' || $2 || '%'
        )
      `, [taskNumber, repository.name]);
      
      if (task[0]) {
        await addTaskComment(task[0].id, {
          comment_text: `Commit: ${commit.message}`,
          comment_type: 'system',
          metadata: { commit_sha: commit.id, repository: repository.name }
        });
      }
    }
  }
  
  res.json({ success: true });
});
```

### 2. Third-party APIs
```javascript
// Slack notifications
const sendSlackNotification = async (channelId, message) => {
  await slack.chat.postMessage({
    channel: channelId,
    text: message,
    attachments: [{
      color: 'warning',
      fields: [{
        title: 'Project',
        value: message.project_name,
        short: true
      }]
    }]
  });
};

// Email notifications
const sendProjectNotification = async (projectId, eventType, data) => {
  const stakeholders = await db.query(`
    SELECT DISTINCT u.email, u.first_name
    FROM users u
    JOIN project_members pm ON u.id = pm.user_id
    WHERE pm.project_id = $1 AND pm.status = 'active'
  `, [projectId]);
  
  for (const stakeholder of stakeholders) {
    await emailService.send({
      to: stakeholder.email,
      template: `project_${eventType}`,
      data: { ...data, recipientName: stakeholder.first_name }
    });
  }
};
```

---

## Error Handling

### 1. Standardized Error Types
```javascript
class ValidationError extends Error {
  constructor(message, field) {
    super(message);
    this.name = 'ValidationError';
    this.field = field;
    this.statusCode = 400;
  }
}

class PermissionError extends Error {
  constructor(message = 'Insufficient permissions') {
    super(message);
    this.name = 'PermissionError';
    this.statusCode = 403;
  }
}

class BusinessLogicError extends Error {
  constructor(message, code) {
    super(message);
    this.name = 'BusinessLogicError';
    this.code = code;
    this.statusCode = 422;
  }
}
```

### 2. Global Error Handler
```javascript
const errorHandler = (err, req, res, next) => {
  console.error(err);
  
  // Database constraint violations
  if (err.code === '23505') { // Unique violation
    return res.status(409).json({
      success: false,
      error: {
        code: 'DUPLICATE_RESOURCE',
        message: 'Resource already exists'
      }
    });
  }
  
  // Custom application errors
  if (err.statusCode) {
    return res.status(err.statusCode).json({
      success: false,
      error: {
        code: err.name.toUpperCase(),
        message: err.message,
        field: err.field
      }
    });
  }
  
  // Unknown errors
  res.status(500).json({
    success: false,
    error: {
      code: 'INTERNAL_SERVER_ERROR',
      message: 'An unexpected error occurred'
    }
  });
};
```

### 3. Validation Patterns
```javascript
const validateProjectData = (data) => {
  const errors = [];
  
  if (!data.name || data.name.length < 3) {
    errors.push({ field: 'name', message: 'Name must be at least 3 characters' });
  }
  
  if (!data.project_key || !/^[A-Z]{2,10}$/.test(data.project_key)) {
    errors.push({ field: 'project_key', message: 'Project key must be 2-10 uppercase letters' });
  }
  
  if (!['agile', 'waterfall', 'kanban', 'scrum', 'hybrid'].includes(data.methodology)) {
    errors.push({ field: 'methodology', message: 'Invalid methodology' });
  }
  
  if (errors.length > 0) {
    throw new ValidationError('Validation failed', errors);
  }
};
```

---

## Development Workflow

### 1. Testing Strategy
```javascript
// Unit tests for business logic
describe('Task Management', () => {
  test('should create task with auto-assigned number', async () => {
    const task = await createTask({
      project_id: 'project-uuid',
      title: 'Test task',
      reporter_user_id: 'user-uuid'
    });
    
    expect(task.task_number).toBe(1);
  });
  
  test('should prevent circular dependencies', async () => {
    await expect(addTaskDependency('task1', 'task2')).resolves.toBeTruthy();
    await expect(addTaskDependency('task2', 'task1')).rejects.toThrow('Circular dependency');
  });
});

// Integration tests for API endpoints
describe('Projects API', () => {
  test('GET /api/projects', async () => {
    const response = await request(app)
      .get('/api/projects')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);
    
    expect(response.body.success).toBe(true);
    expect(Array.isArray(response.body.data)).toBe(true);
  });
});
```

### 2. Database Migrations
```javascript
// Migration runner integration
const runMigrations = async () => {
  const migrationFiles = [
    '01_foundation.sql',
    '02_user_management.sql',
    '03_rbac.sql',
    '04_audit_system.sql',
    '05_seed_data.sql',
    '06a_project_core_tables.sql',
    '06b_project_tasks_sprints.sql',
    '06c_project_milestones_kanban.sql',
    '06d_project_functions_views.sql',
    '06e_project_business_functions.sql',
    '06f_project_performance_functions.sql',
    '06g_project_triggers_updated_at.sql',
    '06h_project_permissions_data.sql',
    '06i_project_analytics_views.sql',
    '06j_project_documentation_comments.sql'
  ];
  
  for (const file of migrationFiles) {
    await db.query(fs.readFileSync(`./migrations/${file}`, 'utf8'));
    console.log(`✓ Applied ${file}`);
  }
};
```

### 3. Deployment Checklist
- [ ] Run all migrations in order
- [ ] Verify RLS policies are active
- [ ] Test organization isolation
- [ ] Set up monitoring and alerting
- [ ] Configure backup procedures
- [ ] Performance test with production data volumes
- [ ] Security audit and penetration testing

---

## AI/ML Integration Guidelines

### 1. Data Preparation for ML Models
```javascript
// Extract features for project success prediction
const getProjectFeatures = async (projectId) => {
  return await db.query(`
    SELECT 
      p.business_priority,
      p.budget_allocated,
      p.completion_percentage,
      (SELECT COUNT(*) FROM project_members WHERE project_id = p.id) as team_size,
      (SELECT COUNT(*) FROM tasks WHERE project_id = p.id) as total_tasks,
      (SELECT COUNT(*) FROM tasks WHERE project_id = p.id AND is_blocked = true) as blocked_tasks,
      EXTRACT(days FROM (p.planned_end_date - p.planned_start_date)) as planned_duration,
      p.methodology,
      p.project_type
    FROM projects p WHERE id = $1
  `, [projectId]);
};

// Task completion time prediction features
const getTaskPredictionFeatures = async (taskId) => {
  return await db.query(`
    SELECT 
      t.story_points,
      t.priority,
      t.task_type,
      (SELECT COUNT(*) FROM task_dependencies WHERE target_task_id = t.id) as dependency_count,
      u.experience_level,
      (SELECT AVG(time_spent_hours) FROM tasks WHERE assigned_to_user_id = t.assigned_to_user_id AND status = 'done') as avg_completion_time
    FROM tasks t
    LEFT JOIN users u ON t.assigned_to_user_id = u.id
    WHERE t.id = $1
  `, [taskId]);
};
```

### 2. ML Model Integration Points
```javascript
// Risk assessment using ML model
const assessProjectRisk = async (projectId) => {
  const features = await getProjectFeatures(projectId);
  const prediction = await mlService.predict('project_risk_model', features);
  
  // Combine with rule-based assessment
  const ruleBasedRisk = await db.func('get_project_risk_indicators', [projectId]);
  
  return {
    ml_prediction: prediction,
    rule_based: ruleBasedRisk,
    combined_score: (prediction.risk_score * 0.7) + (ruleBasedRisk.risk_score * 0.3)
  };
};

// Intelligent task assignment
const suggestTaskAssignment = async (taskId) => {
  const taskFeatures = await getTaskPredictionFeatures(taskId);
  const availableUsers = await getAvailableTeamMembers(taskFeatures.project_id);
  
  const suggestions = await mlService.predict('task_assignment_model', {
    task: taskFeatures,
    candidates: availableUsers
  });
  
  return suggestions.map(s => ({
    user_id: s.user_id,
    confidence: s.confidence,
    estimated_completion_time: s.estimated_hours,
    workload_impact: s.workload_score
  }));
};
```

### 3. Natural Language Processing
```javascript
// Extract insights from task descriptions and comments
const analyzeTaskContent = async (taskId) => {
  const content = await db.query(`
    SELECT 
      t.title || ' ' || COALESCE(t.description, '') as task_content,
      STRING_AGG(tc.comment_text, ' ') as comments
    FROM tasks t
    LEFT JOIN task_comments tc ON t.id = tc.task_id
    WHERE t.id = $1
    GROUP BY t.id, t.title, t.description
  `, [taskId]);
  
  const analysis = await nlpService.analyze(content[0]);
  
  return {
    sentiment: analysis.sentiment,
    complexity: analysis.complexity_score,
    extracted_requirements: analysis.requirements,
    suggested_labels: analysis.labels,
    estimated_effort: analysis.effort_estimate
  };
};

// Auto-categorization of tasks
const categorizeTasks = async (projectId) => {
  const tasks = await db.query(`
    SELECT id, title, description FROM tasks 
    WHERE project_id = $1 AND deleted_at IS NULL
  `, [projectId]);
  
  for (const task of tasks) {
    const category = await nlpService.categorize(task.title + ' ' + task.description);
    
    await db.query(`
      UPDATE tasks SET 
        category = $1,
        labels = ARRAY(SELECT DISTINCT unnest(labels || $2))
      WHERE id = $3
    `, [category.primary, category.suggested_labels, task.id]);
  }
};
```

### 4. Automated Insights
```javascript
// Generate project insights using ML
const generateProjectInsights = async (projectId) => {
  const stats = await db.func('get_project_stats', [projectId]);
  const riskIndicators = await db.func('get_project_risk_indicators', [projectId]);
  const teamPerformance = await db.func('analyze_team_performance', [null, projectId]);
  
  const insights = await mlService.generateInsights({
    project_stats: stats,
    risk_indicators: riskIndicators,
    team_performance: teamPerformance
  });
  
  return {
    key_insights: insights.insights,
    recommendations: insights.recommendations,
    predicted_outcomes: insights.predictions,
    attention_areas: insights.attention_areas
  };
};
```

---

## API Reference Summary

### Core Endpoints

#### Projects
```
GET    /api/projects                    - List projects with filtering
POST   /api/projects                    - Create new project
GET    /api/projects/{id}               - Get project details
PUT    /api/projects/{id}               - Update project
DELETE /api/projects/{id}               - Delete project
GET    /api/projects/{id}/stats         - Get project statistics
GET    /api/projects/{id}/health        - Get health assessment
GET    /api/projects/{id}/insights      - Get AI-generated insights
POST   /api/projects/{id}/members       - Add team member
DELETE /api/projects/{id}/members/{uid} - Remove team member
```

#### Tasks
```
GET    /api/projects/{pid}/tasks        - List project tasks
POST   /api/projects/{pid}/tasks        - Create task
GET    /api/tasks/{id}                  - Get task details
PUT    /api/tasks/{id}                  - Update task
DELETE /api/tasks/{id}                  - Delete task
PUT    /api/tasks/{id}/status           - Update status
POST   /api/tasks/{id}/assign           - Assign to user
POST   /api/tasks/{id}/comments         - Add comment
GET    /api/tasks/{id}/time-logs        - Get time logs
POST   /api/tasks/{id}/time-logs        - Log time
POST   /api/tasks/{id}/dependencies     - Add dependency
```

#### Teams
```
GET    /api/teams                       - List teams
POST   /api/teams                       - Create team
GET    /api/teams/{id}                  - Get team details
PUT    /api/teams/{id}                  - Update team
DELETE /api/teams/{id}                  - Delete team
GET    /api/teams/hierarchy             - Get team hierarchy
POST   /api/teams/{id}/members          - Add member
DELETE /api/teams/{id}/members/{uid}    - Remove member
```

#### Sprints
```
GET    /api/projects/{pid}/sprints      - List sprints
POST   /api/projects/{pid}/sprints      - Create sprint
GET    /api/sprints/{id}                - Get sprint details
PUT    /api/sprints/{id}                - Update sprint
DELETE /api/sprints/{id}                - Delete sprint
GET    /api/sprints/{id}/burndown       - Get burndown data
POST   /api/sprints/{id}/start          - Start sprint
POST   /api/sprints/{id}/complete       - Complete sprint
```

#### Analytics
```
GET    /api/analytics/dashboard         - Organization dashboard
GET    /api/analytics/projects          - Project analytics
GET    /api/analytics/teams             - Team performance
GET    /api/analytics/time-tracking     - Time tracking summary
GET    /api/analytics/burndown/{sid}    - Sprint burndown
GET    /api/analytics/velocity/{pid}    - Team velocity
```

### Database Functions Reference

#### Project Management
```sql
-- Core Functions
create_project_with_defaults(org_id, name, key, type, methodology, template_id, manager_id, creator_id)
get_project_stats(project_id) -> JSONB
assign_user_to_project(project_id, user_id, role, assigned_by, allocation)

-- Task Management
create_task(project_id, title, description, type, assigned_to, reporter, priority, points, due_date, parent, epic)
update_task_status(task_id, new_status, updated_by, resolution, comment)
assign_task_to_user(task_id, user_id, assigned_by, comment)
log_time_on_task(task_id, user_id, duration, description, work_type, date, billable)

-- Sprint Management
create_sprint(project_id, name, goal, start_date, end_date, created_by)
update_sprint_burndown(sprint_id) -> JSONB
calculate_team_velocity(project_id, sprint_count) -> DECIMAL

-- Performance & Analytics
update_project_health_status() -> INTEGER
analyze_team_performance(team_id, project_id, date_from, date_to) -> JSONB
get_project_risk_indicators(project_id) -> JSONB
calculate_budget_utilization(project_id) -> JSONB
```

### Key Database Views

#### Analytics Views
```sql
v_project_overview           -- Comprehensive project statistics
v_task_summary_by_project    -- Task breakdowns by project
v_team_workload             -- User workload analysis
v_sprint_burndown           -- Sprint burndown data
v_sprint_performance        -- Sprint metrics
v_time_tracking_summary     -- Time tracking analytics
v_milestone_performance     -- Milestone delivery tracking
v_organization_summary      -- Portfolio overview
```

---

## Implementation Roadmap

### Phase 1: Core API (Weeks 1-4)
1. **Authentication & Authorization**
   - JWT-based authentication
   - Organization context middleware
   - Permission checking system
   - RLS setup

2. **Basic CRUD Operations**
   - Projects, Teams, Tasks APIs
   - Standard filtering and pagination
   - Input validation
   - Error handling

3. **Database Integration**
   - Connection pooling
   - Migration runner
   - Basic business functions
   - Audit logging

### Phase 2: Advanced Features (Weeks 5-8)
1. **Sprint Management**
   - Sprint CRUD operations
   - Burndown chart generation
   - Velocity calculation
   - Sprint planning tools

2. **Time Tracking**
   - Time logging APIs
   - Approval workflows
   - Billing integration
   - Reporting

3. **Kanban Boards**
   - Board configuration
   - Column management
   - Task movement
   - WIP limits

### Phase 3: Analytics & Intelligence (Weeks 9-12)
1. **Reporting Dashboard**
   - Project health monitoring
   - Team performance analytics
   - Resource utilization
   - Executive dashboards

2. **AI/ML Integration**
   - Risk assessment models
   - Task assignment suggestions
   - Effort estimation
   - Insight generation

3. **Real-time Features**
   - WebSocket integration
   - Live collaboration
   - Activity feeds
   - Notifications

### Phase 4: Enterprise Features (Weeks 13-16)
1. **Integration Platform**
   - Webhook system
   - Third-party APIs
   - Import/Export tools
   - External tool connectors

2. **Advanced Administration**
   - Bulk operations
   - Data archival
   - Performance monitoring
   - Security auditing

3. **Mobile & Offline**
   - Progressive Web App
   - Offline synchronization
   - Mobile-optimized APIs
   - Push notifications

---

This documentation provides a complete foundation for building APIs and business logic on top of your NeoDesk project management schema. The modular design, comprehensive examples, and detailed patterns should enable efficient development by AI/ML systems or development teams.