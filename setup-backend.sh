#!/bin/bash
# NeoDesk Enterprise Backend Setup Commands

# Navigate to your project root

# Create main backend directory structure
mkdir -p backend/{services,shared,infrastructure,tests,scripts,docs}

# =====================================================
# AUTH SERVICE (Go) - Port 4001
# =====================================================
mkdir -p backend/services/auth-service/{cmd,internal/{config,database,handlers,middleware,models,services,utils},pkg}

# Create Go files structure for auth service
touch backend/services/auth-service/main.go
touch backend/services/auth-service/go.mod
touch backend/services/auth-service/go.sum
touch backend/services/auth-service/Dockerfile
touch backend/services/auth-service/.env.example
touch backend/services/auth-service/README.md

# Internal packages
touch backend/services/auth-service/internal/config/config.go
touch backend/services/auth-service/internal/database/database.go
touch backend/services/auth-service/internal/database/redis.go
touch backend/services/auth-service/internal/handlers/auth_handler.go
touch backend/services/auth-service/internal/handlers/user_handler.go
touch backend/services/auth-service/internal/middleware/auth.go
touch backend/services/auth-service/internal/middleware/cors.go
touch backend/services/auth-service/internal/middleware/rate_limit.go
touch backend/services/auth-service/internal/models/user.go
touch backend/services/auth-service/internal/models/session.go
touch backend/services/auth-service/internal/models/requests.go
touch backend/services/auth-service/internal/services/auth_service.go
touch backend/services/auth-service/internal/services/email_service.go
touch backend/services/auth-service/internal/utils/jwt.go
touch backend/services/auth-service/internal/utils/crypto.go
touch backend/services/auth-service/internal/utils/validation.go

# =====================================================
# USER SERVICE (Go) - Port 4002
# =====================================================
mkdir -p backend/services/user-service/{cmd,internal/{config,database,handlers,middleware,models,services,utils},pkg}

# Create Go files structure for user service
touch backend/services/user-service/main.go
touch backend/services/user-service/go.mod
touch backend/services/user-service/go.sum
touch backend/services/user-service/Dockerfile
touch backend/services/user-service/.env.example
touch backend/services/user-service/README.md

# Internal packages
touch backend/services/user-service/internal/config/config.go
touch backend/services/user-service/internal/database/database.go
touch backend/services/user-service/internal/handlers/user_handler.go
touch backend/services/user-service/internal/handlers/role_handler.go
touch backend/services/user-service/internal/handlers/permission_handler.go
touch backend/services/user-service/internal/middleware/auth.go
touch backend/services/user-service/internal/middleware/rbac.go
touch backend/services/user-service/internal/models/user.go
touch backend/services/user-service/internal/models/role.go
touch backend/services/user-service/internal/models/permission.go
touch backend/services/user-service/internal/services/user_service.go
touch backend/services/user-service/internal/services/rbac_service.go
touch backend/services/user-service/internal/utils/rbac.go

# =====================================================
# PROJECT SERVICE (Node.js) - Port 4003
# =====================================================
mkdir -p backend/services/project-service/{src/{config,controllers,middleware,models,routes,services,utils,validators},tests,scripts}

# Create Node.js files structure for project service
touch backend/services/project-service/package.json
touch backend/services/project-service/package-lock.json
touch backend/services/project-service/.env.example
touch backend/services/project-service/Dockerfile
touch backend/services/project-service/README.md
touch backend/services/project-service/.eslintrc.js
touch backend/services/project-service/.gitignore
touch backend/services/project-service/jest.config.js

# Main application files
touch backend/services/project-service/src/app.js
touch backend/services/project-service/src/server.js

# Configuration
touch backend/services/project-service/src/config/index.js
touch backend/services/project-service/src/config/database.js
touch backend/services/project-service/src/config/redis.js

# Controllers
touch backend/services/project-service/src/controllers/project_controller.js
touch backend/services/project-service/src/controllers/task_controller.js
touch backend/services/project-service/src/controllers/team_controller.js
touch backend/services/project-service/src/controllers/sprint_controller.js

# Middleware
touch backend/services/project-service/src/middleware/auth.js
touch backend/services/project-service/src/middleware/rbac.js
touch backend/services/project-service/src/middleware/validation.js
touch backend/services/project-service/src/middleware/error_handler.js
touch backend/services/project-service/src/middleware/rate_limit.js

# Models
touch backend/services/project-service/src/models/project.js
touch backend/services/project-service/src/models/task.js
touch backend/services/project-service/src/models/team.js
touch backend/services/project-service/src/models/sprint.js

# Routes
touch backend/services/project-service/src/routes/index.js
touch backend/services/project-service/src/routes/projects.js
touch backend/services/project-service/src/routes/tasks.js
touch backend/services/project-service/src/routes/teams.js
touch backend/services/project-service/src/routes/sprints.js

# Services
touch backend/services/project-service/src/services/project_service.js
touch backend/services/project-service/src/services/task_service.js
touch backend/services/project-service/src/services/notification_service.js
touch backend/services/project-service/src/services/socket_service.js

# Utils
touch backend/services/project-service/src/utils/database.js
touch backend/services/project-service/src/utils/redis.js
touch backend/services/project-service/src/utils/logger.js
touch backend/services/project-service/src/utils/jwt.js
touch backend/services/project-service/src/utils/helpers.js

# Validators
touch backend/services/project-service/src/validators/project_validator.js
touch backend/services/project-service/src/validators/task_validator.js

# =====================================================
# DOCUMENT SERVICE (Node.js) - Port 4004
# =====================================================
mkdir -p backend/services/document-service/{src/{config,controllers,middleware,models,routes,services,utils},tests}

# Create Node.js files for document service
touch backend/services/document-service/package.json
touch backend/services/document-service/.env.example
touch backend/services/document-service/Dockerfile
touch backend/services/document-service/README.md
touch backend/services/document-service/src/app.js
touch backend/services/document-service/src/config/index.js
touch backend/services/document-service/src/controllers/document_controller.js
touch backend/services/document-service/src/middleware/auth.js
touch backend/services/document-service/src/models/document.js
touch backend/services/document-service/src/routes/documents.js
touch backend/services/document-service/src/services/document_service.js
touch backend/services/document-service/src/utils/file_upload.js

# =====================================================
# ANALYTICS SERVICE (Python) - Port 4005
# =====================================================
mkdir -p backend/services/analytics-service/{app/{api,core,models,services,utils},tests,scripts}

# Create Python files for analytics service
touch backend/services/analytics-service/requirements.txt
touch backend/services/analytics-service/Dockerfile
touch backend/services/analytics-service/.env.example
touch backend/services/analytics-service/README.md
touch backend/services/analytics-service/main.py
touch backend/services/analytics-service/app/__init__.py
touch backend/services/analytics-service/app/api/__init__.py
touch backend/services/analytics-service/app/api/analytics.py
touch backend/services/analytics-service/app/core/config.py
touch backend/services/analytics-service/app/core/database.py
touch backend/services/analytics-service/app/models/__init__.py
touch backend/services/analytics-service/app/models/analytics.py
touch backend/services/analytics-service/app/services/__init__.py
touch backend/services/analytics-service/app/services/analytics_service.py
touch backend/services/analytics-service/app/utils/__init__.py
touch backend/services/analytics-service/app/utils/helpers.py

# =====================================================
# WORKFLOW SERVICE (Go) - Port 4006
# =====================================================
mkdir -p backend/services/workflow-service/{cmd,internal/{config,handlers,models,services},pkg}

# Create Go files for workflow service
touch backend/services/workflow-service/main.go
touch backend/services/workflow-service/go.mod
touch backend/services/workflow-service/Dockerfile
touch backend/services/workflow-service/.env.example
touch backend/services/workflow-service/README.md
touch backend/services/workflow-service/internal/config/config.go
touch backend/services/workflow-service/internal/handlers/workflow_handler.go
touch backend/services/workflow-service/internal/models/workflow.go
touch backend/services/workflow-service/internal/services/workflow_service.go

# =====================================================
# NOTIFICATION SERVICE (Node.js) - Port 4007
# =====================================================
mkdir -p backend/services/notification-service/{src/{config,controllers,models,services,utils},tests}

# Create Node.js files for notification service
touch backend/services/notification-service/package.json
touch backend/services/notification-service/.env.example
touch backend/services/notification-service/Dockerfile
touch backend/services/notification-service/README.md
touch backend/services/notification-service/src/app.js
touch backend/services/notification-service/src/config/index.js
touch backend/services/notification-service/src/controllers/notification_controller.js
touch backend/services/notification-service/src/models/notification.js
touch backend/services/notification-service/src/services/email_service.js
touch backend/services/notification-service/src/services/push_service.js
touch backend/services/notification-service/src/utils/templates.js

# =====================================================
# API GATEWAY (Kong + Node.js) - Port 8000
# =====================================================
mkdir -p backend/services/api-gateway/{config,plugins,scripts}

touch backend/services/api-gateway/kong.yml
touch backend/services/api-gateway/docker-compose.yml
touch backend/services/api-gateway/Dockerfile
touch backend/services/api-gateway/README.md
touch backend/services/api-gateway/config/kong.conf
touch backend/services/api-gateway/scripts/setup.sh

# =====================================================
# SHARED LIBRARIES
# =====================================================
mkdir -p backend/shared/{auth,rbac,validation,errors,utils,database}

# Database schemas (you already have these)
mkdir -p backend/shared/database/{schema,migrations,seeds}
# Copy your existing schema files here later

# Shared utilities
touch backend/shared/auth/jwt.go
touch backend/shared/auth/middleware.js
touch backend/shared/rbac/permissions.go
touch backend/shared/rbac/roles.js
touch backend/shared/validation/schemas.js
touch backend/shared/errors/types.go
touch backend/shared/errors/handlers.js
touch backend/shared/utils/logger.go
touch backend/shared/utils/helpers.js

# =====================================================
# INFRASTRUCTURE
# =====================================================
mkdir -p backend/infrastructure/{docker,kubernetes,terraform,monitoring}

# Docker
touch backend/infrastructure/docker/docker-compose.yml
touch backend/infrastructure/docker/docker-compose.prod.yml
touch backend/infrastructure/docker/.env.example

# Kubernetes
mkdir -p backend/infrastructure/kubernetes/{manifests,helm}
touch backend/infrastructure/kubernetes/manifests/auth-service.yaml
touch backend/infrastructure/kubernetes/manifests/user-service.yaml
touch backend/infrastructure/kubernetes/manifests/project-service.yaml
touch backend/infrastructure/kubernetes/manifests/postgres.yaml
touch backend/infrastructure/kubernetes/manifests/redis.yaml
touch backend/infrastructure/kubernetes/manifests/kong.yaml

# Terraform
mkdir -p backend/infrastructure/terraform/{modules,environments}
touch backend/infrastructure/terraform/main.tf
touch backend/infrastructure/terraform/variables.tf
touch backend/infrastructure/terraform/outputs.tf

# Monitoring
touch backend/infrastructure/monitoring/prometheus.yml
touch backend/infrastructure/monitoring/grafana-dashboard.json

# =====================================================
# TESTS
# =====================================================
mkdir -p backend/tests/{integration,e2e,performance,fixtures}

touch backend/tests/integration/auth_test.go
touch backend/tests/integration/user_test.go
touch backend/tests/integration/project_test.js
touch backend/tests/e2e/user_journey.js
touch backend/tests/performance/load_test.js

# =====================================================
# SCRIPTS
# =====================================================
touch backend/scripts/deploy.sh
touch backend/scripts/migrate.sh
touch backend/scripts/seed-data.sh
touch backend/scripts/backup.sh
touch backend/scripts/setup-dev.sh

# =====================================================
# DOCUMENTATION
# =====================================================
mkdir -p backend/docs/{api,architecture,deployment}

touch backend/docs/api/openapi.yml
touch backend/docs/architecture/microservices.md
touch backend/docs/deployment/production.md

# =====================================================
# ROOT LEVEL FILES
# =====================================================
touch backend/Makefile
touch backend/README.md
touch backend/.env.example
touch backend/.gitignore
touch backend/docker-compose.yml
touch backend/docker-compose.prod.yml

# Make scripts executable
chmod +x backend/scripts/*.sh

# Create .gitignore files for different services
cat > backend/.gitignore << 'EOF'
# Dependencies
node_modules/
vendor/

# Environment files
.env
.env.local
.env.production

# Logs
logs/
*.log
npm-debug.log*

# Runtime data
pids/
*.pid
*.seed
*.pid.lock

# Coverage directory used by tools like istanbul
coverage/

# Compiled binary files
*.exe
*.dll
*.so
*.dylib
main
auth-service
user-service
workflow-service

# Database
*.db
*.sqlite

# IDE
.vscode/
.idea/
*.swp
*.swo

# OS
.DS_Store
Thumbs.db

# Uploads
uploads/
temp/
EOF

echo "Backend directory structure created successfully!"
echo "Next steps:"
echo "1. Copy your existing schema files to backend/shared/database/schema/"
echo "2. Create environment files from .env.example templates"
echo "3. Start implementing individual service files"
echo "4. Run 'docker-compose up' to start development environment"