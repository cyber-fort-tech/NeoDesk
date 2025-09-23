// backend/services/project-service/src/app.js
require('dotenv').config();

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const { Pool } = require('pg');
const redis = require('redis');
const jwt = require('jsonwebtoken');

class ProjectService {
  constructor() {
    this.app = express();
    this.setupDatabase();
    this.setupRedis();
    this.setupMiddleware();
    this.setupRoutes();
    this.setupErrorHandling();
  }

  setupDatabase() {
    this.db = new Pool({
      connectionString: process.env.DATABASE_URL,
      max: 20,
      idleTimeoutMillis: 30000,
      connectionTimeoutMillis: 2000,
    });

    // Test database connection
    this.db.query('SELECT NOW()', (err, res) => {
      if (err) {
        console.error('Database connection failed:', err);
        process.exit(1);
      } else {
        console.log('Database connected successfully');
      }
    });
  }

  setupRedis() {
    this.redis = redis.createClient({
      url: process.env.REDIS_URL
    });

    this.redis.on('error', (err) => {
      console.error('Redis connection error:', err);
    });

    this.redis.on('connect', () => {
      console.log('Redis connected successfully');
    });

    this.redis.connect();
  }

  setupMiddleware() {
    // Security middleware
    this.app.use(helmet());
    
    // CORS
    this.app.use(cors({
      origin: process.env.FRONTEND_URL || "*",
      credentials: true
    }));

    // Logging
    if (process.env.NODE_ENV !== 'test') {
      this.app.use(morgan('combined'));
    }

    // Body parsing
    this.app.use(express.json({ limit: '10mb' }));
    this.app.use(express.urlencoded({ extended: true }));

    // Custom middleware
    this.app.use(this.requestLogger.bind(this));
    this.app.use(this.authMiddleware.bind(this));
  }

  requestLogger(req, res, next) {
    req.startTime = Date.now();
    console.log(`${new Date().toISOString()} - ${req.method} ${req.path}`);
    next();
  }

  async authMiddleware(req, res, next) {
    // Skip auth for health check and public routes
    if (req.path === '/health' || req.path.startsWith('/public')) {
      return next();
    }

    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Authorization header required' });
    }

    const token = authHeader.substring(7);
    
    try {
      const decoded = jwt.verify(token, process.env.JWT_SECRET);
      req.user = {
        id: decoded.user_id,
        organizationId: decoded.organization_id
      };
      
      // Set organization context for database queries
      await this.db.query("SELECT set_config('app.current_organization_id', $1, true)", [decoded.organization_id]);
      
      next();
    } catch (error) {
      console.error('Auth error:', error);
      return res.status(401).json({ error: 'Invalid token' });
    }
  }

  setupRoutes() {
    // Health check
    this.app.get('/health', (req, res) => {
      res.json({
        status: 'healthy',
        service: 'project-service',
        timestamp: new Date().toISOString(),
        uptime: process.uptime()
      });
    });

    // API routes
    const apiRouter = express.Router();
    
    // Projects routes
    apiRouter.get('/projects', this.getProjects.bind(this));
    apiRouter.post('/projects', this.createProject.bind(this));
    apiRouter.get('/projects/:id', this.getProject.bind(this));
    apiRouter.put('/projects/:id', this.updateProject.bind(this));
    apiRouter.delete('/projects/:id', this.deleteProject.bind(this));

    // Tasks routes
    apiRouter.get('/projects/:projectId/tasks', this.getTasks.bind(this));
    apiRouter.post('/projects/:projectId/tasks', this.createTask.bind(this));
    apiRouter.get('/tasks/:id', this.getTask.bind(this));
    apiRouter.put('/tasks/:id', this.updateTask.bind(this));
    apiRouter.delete('/tasks/:id', this.deleteTask.bind(this));

    // Mount API routes
    this.app.use('/api/v1', apiRouter);

    // 404 handler
    this.app.use('*', (req, res) => {
      res.status(404).json({
        error: 'Not Found',
        message: `Route ${req.originalUrl} not found`
      });
    });
  }

  // Project CRUD operations
  async getProjects(req, res) {
    try {
      const query = `
        SELECT p.id, p.name, p.description, p.status, p.created_at, p.updated_at,
               COUNT(t.id) as task_count,
               COUNT(CASE WHEN t.status = 'completed' THEN 1 END) as completed_tasks
        FROM projects p
        LEFT JOIN tasks t ON p.id = t.project_id AND t.deleted_at IS NULL
        WHERE p.deleted_at IS NULL
        GROUP BY p.id, p.name, p.description, p.status, p.created_at, p.updated_at
        ORDER BY p.updated_at DESC
      `;
      
      const result = await this.db.query(query);
      res.json({
        projects: result.rows,
        total: result.rows.length
      });
    } catch (error) {
      console.error('Error fetching projects:', error);
      res.status(500).json({ error: 'Failed to fetch projects' });
    }
  }

  async createProject(req, res) {
    const { name, description, status = 'active' } = req.body;

    if (!name) {
      return res.status(400).json({ error: 'Project name is required' });
    }

    try {
      const query = `
        INSERT INTO projects (name, description, status, created_by_user_id, organization_id)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING id, name, description, status, created_at, updated_at
      `;
      
      const result = await this.db.query(query, [
        name, 
        description, 
        status, 
        req.user.id, 
        req.user.organizationId
      ]);

      res.status(201).json({
        message: 'Project created successfully',
        project: result.rows[0]
      });
    } catch (error) {
      console.error('Error creating project:', error);
      res.status(500).json({ error: 'Failed to create project' });
    }
  }

  async getProject(req, res) {
    try {
      const query = `
        SELECT p.*, 
               COUNT(t.id) as task_count,
               COUNT(CASE WHEN t.status = 'completed' THEN 1 END) as completed_tasks,
               u.first_name || ' ' || u.last_name as created_by_name
        FROM projects p
        LEFT JOIN tasks t ON p.id = t.project_id AND t.deleted_at IS NULL
        LEFT JOIN users u ON p.created_by_user_id = u.id
        WHERE p.id = $1 AND p.deleted_at IS NULL
        GROUP BY p.id, u.first_name, u.last_name
      `;
      
      const result = await this.db.query(query, [req.params.id]);
      
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Project not found' });
      }

      res.json({ project: result.rows[0] });
    } catch (error) {
      console.error('Error fetching project:', error);
      res.status(500).json({ error: 'Failed to fetch project' });
    }
  }

  async updateProject(req, res) {
    const { name, description, status } = req.body;

    try {
      const query = `
        UPDATE projects 
        SET name = COALESCE($1, name),
            description = COALESCE($2, description),
            status = COALESCE($3, status),
            updated_at = CURRENT_TIMESTAMP
        WHERE id = $4 AND deleted_at IS NULL
        RETURNING id, name, description, status, created_at, updated_at
      `;
      
      const result = await this.db.query(query, [name, description, status, req.params.id]);
      
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Project not found' });
      }

      res.json({
        message: 'Project updated successfully',
        project: result.rows[0]
      });
    } catch (error) {
      console.error('Error updating project:', error);
      res.status(500).json({ error: 'Failed to update project' });
    }
  }

  async deleteProject(req, res) {
    try {
      const query = `
        UPDATE projects 
        SET deleted_at = CURRENT_TIMESTAMP
        WHERE id = $1 AND deleted_at IS NULL
        RETURNING id
      `;
      
      const result = await this.db.query(query, [req.params.id]);
      
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Project not found' });
      }

      res.json({ message: 'Project deleted successfully' });
    } catch (error) {
      console.error('Error deleting project:', error);
      res.status(500).json({ error: 'Failed to delete project' });
    }
  }

  // Task CRUD operations
  async getTasks(req, res) {
    try {
      const query = `
        SELECT t.*, u.first_name || ' ' || u.last_name as assigned_to_name
        FROM tasks t
        LEFT JOIN users u ON t.assigned_to_user_id = u.id
        WHERE t.project_id = $1 AND t.deleted_at IS NULL
        ORDER BY t.created_at DESC
      `;
      
      const result = await this.db.query(query, [req.params.projectId]);
      res.json({
        tasks: result.rows,
        total: result.rows.length
      });
    } catch (error) {
      console.error('Error fetching tasks:', error);
      res.status(500).json({ error: 'Failed to fetch tasks' });
    }
  }

  async createTask(req, res) {
    const { title, description, status = 'todo', priority = 'medium', assigned_to_user_id } = req.body;

    if (!title) {
      return res.status(400).json({ error: 'Task title is required' });
    }

    try {
      const query = `
        INSERT INTO tasks (project_id, title, description, status, priority, assigned_to_user_id, created_by_user_id, organization_id)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        RETURNING id, title, description, status, priority, created_at, updated_at
      `;
      
      const result = await this.db.query(query, [
        req.params.projectId,
        title,
        description,
        status,
        priority,
        assigned_to_user_id,
        req.user.id,
        req.user.organizationId
      ]);

      res.status(201).json({
        message: 'Task created successfully',
        task: result.rows[0]
      });
    } catch (error) {
      console.error('Error creating task:', error);
      res.status(500).json({ error: 'Failed to create task' });
    }
  }

  async getTask(req, res) {
    try {
      const query = `
        SELECT t.*, 
               u1.first_name || ' ' || u1.last_name as assigned_to_name,
               u2.first_name || ' ' || u2.last_name as created_by_name,
               p.name as project_name
        FROM tasks t
        LEFT JOIN users u1 ON t.assigned_to_user_id = u1.id
        LEFT JOIN users u2 ON t.created_by_user_id = u2.id
        LEFT JOIN projects p ON t.project_id = p.id
        WHERE t.id = $1 AND t.deleted_at IS NULL
      `;
      
      const result = await this.db.query(query, [req.params.id]);
      
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Task not found' });
      }

      res.json({ task: result.rows[0] });
    } catch (error) {
      console.error('Error fetching task:', error);
      res.status(500).json({ error: 'Failed to fetch task' });
    }
  }

  async updateTask(req, res) {
    const { title, description, status, priority, assigned_to_user_id } = req.body;

    try {
      const query = `
        UPDATE tasks 
        SET title = COALESCE($1, title),
            description = COALESCE($2, description),
            status = COALESCE($3, status),
            priority = COALESCE($4, priority),
            assigned_to_user_id = COALESCE($5, assigned_to_user_id),
            updated_at = CURRENT_TIMESTAMP
        WHERE id = $6 AND deleted_at IS NULL
        RETURNING id, title, description, status, priority, created_at, updated_at
      `;
      
      const result = await this.db.query(query, [
        title, description, status, priority, assigned_to_user_id, req.params.id
      ]);
      
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Task not found' });
      }

      res.json({
        message: 'Task updated successfully',
        task: result.rows[0]
      });
    } catch (error) {
      console.error('Error updating task:', error);
      res.status(500).json({ error: 'Failed to update task' });
    }
  }

  async deleteTask(req, res) {
    try {
      const query = `
        UPDATE tasks 
        SET deleted_at = CURRENT_TIMESTAMP
        WHERE id = $1 AND deleted_at IS NULL
        RETURNING id
      `;
      
      const result = await this.db.query(query, [req.params.id]);
      
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Task not found' });
      }

      res.json({ message: 'Task deleted successfully' });
    } catch (error) {
      console.error('Error deleting task:', error);
      res.status(500).json({ error: 'Failed to delete task' });
    }
  }

  setupErrorHandling() {
    // Global error handler
    this.app.use((error, req, res, next) => {
      console.error('Unhandled error:', error);
      res.status(500).json({
        error: 'Internal Server Error',
        timestamp: new Date().toISOString()
      });
    });
  }

  start() {
    const port = process.env.PROJECT_SERVICE_PORT || 4003;
    this.app.listen(port, () => {
      console.log(`Project service started on port ${port}`);
      console.log(`Environment: ${process.env.NODE_ENV}`);
    });
  }
}

// Start the service
if (require.main === module) {
  const service = new ProjectService();
  service.start();
}

module.exports = ProjectService;