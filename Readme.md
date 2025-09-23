# NeoDesk Enterprise Platform

**The Ultimate All-in-One Enterprise SaaS Platform**

> Project Management • Knowledge Management • CRM • Analytics • Automation

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![TypeScript](https://img.shields.io/badge/TypeScript-007ACC?logo=typescript&logoColor=white)](https://typescriptlang.org/)
[![Next.js](https://img.shields.io/badge/Next.js-000000?logo=next.js&logoColor=white)](https://nextjs.org/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-316192?logo=postgresql&logoColor=white)](https://postgresql.org/)
[![Go](https://img.shields.io/badge/Go-00ADD8?logo=go&logoColor=white)](https://golang.org/)

---

## 🎯 Vision & Mission

### Vision
To create the world's most comprehensive enterprise workspace platform that eliminates the need for multiple disconnected tools by providing an integrated ecosystem where teams can manage projects, track goals, handle customer relationships, and automate processes in a unified experience.

### Mission
Empower organizations of all sizes with enterprise-grade tools that scale from startup to global enterprise, while maintaining security, compliance, and performance standards that compete directly with industry leaders like Salesforce, Jira, Atlassian, and Notion.

### Core Value Proposition
**"One Platform, Every Workflow"** - Replace 10+ enterprise tools with one secure, scalable, and intelligent platform.

---

## 🏢 Target Market & Positioning

### Primary Markets
- **Enterprise Teams** (500-5000+ employees)
- **Growing Scale-ups** (50-500 employees) 
- **Digital Agencies** managing multiple client projects
- **Professional Services** requiring comprehensive client management

### Competitive Positioning
- **vs Salesforce**: More affordable, better project management integration
- **vs Jira/Atlassian**: Better user experience, integrated CRM and knowledge management
- **vs Notion**: Enterprise security, advanced workflow automation, better scalability
- **vs Monday.com**: More comprehensive feature set, better compliance, advanced RBAC

---

## 🚀 Product Features & Capabilities

### 🏗️ Core Platform Features

#### 1. Project Management Suite
- **Advanced Kanban Boards** with 6-column workflow (Backlog → Todo → In Progress → Review → Testing → Done)
- **Sprint Management** with burndown charts, velocity tracking, and health scoring
- **Multiple Project Views**: List, Calendar, Gantt, Timeline, Table, Gallery
- **Advanced Ticketing System** with dependencies, custom fields, time tracking
- **Team Collaboration** with real-time updates and activity feeds

#### 2. Knowledge Management System
- **Rich Document Editor** with block-based content (Notion-style)
- **Hierarchical Wiki System** with categories and version control
- **Meeting Management** with notes, action items, and recording integration
- **Template System** for reusable content and processes
- **Advanced Search** across all content with AI-powered suggestions

#### 3. Customer Relationship Management (CRM)
- **Contact & Company Management** with relationship mapping
- **Sales Pipeline Management** with multiple customizable pipelines
- **Deal Tracking** with forecasting and win/loss analysis
- **Marketing Automation** with email campaigns and lead nurturing
- **Customer Support** ticketing with SLA management

#### 4. Analytics & Business Intelligence
- **Real-time Dashboards** with customizable widgets
- **Advanced Reporting** with automated insights
- **Performance Analytics** for teams, projects, and individuals
- **Business Metrics** tracking with goal alignment
- **Custom Analytics** with data export capabilities

#### 5. Workflow Automation
- **Visual Workflow Builder** with drag-and-drop interface
- **Business Rules Engine** with conditional logic
- **Integration Hub** with 100+ third-party connectors
- **API Automation** with webhook management
- **Approval Processes** with multi-step workflows

#### 6. Goals & Performance Management
- **OKR Framework** with objectives and key results tracking
- **Performance Reviews** with 360-degree feedback
- **Career Development** planning with skill assessments
- **Team Analytics** with productivity insights
- **Goal Alignment** across organization hierarchy

### 🛡️ Enterprise Security & Compliance
- **Advanced RBAC** with hierarchical roles and fine-grained permissions
- **Multi-Factor Authentication** with TOTP, SMS, and hardware keys
- **Single Sign-On (SSO)** with SAML, OIDC, and OAuth support
- **Comprehensive Audit Logging** for all user actions
- **Data Encryption** at rest and in transit (AES-256, TLS 1.3)
- **Compliance Ready**: GDPR, SOX, PCI-DSS, HIPAA, SOC 2
- **Row-Level Security** for complete data isolation
- **Legal Hold Management** for litigation support

---

## 🏗️ Technical Architecture

### Architecture Philosophy
- **Multi-Tenant SaaS** with subdomain isolation (`company.neodesk.com`)
- **Microservices Architecture** for scalability and maintainability
- **API-First Design** with comprehensive REST and GraphQL APIs
- **Event-Driven Architecture** for real-time updates and integrations
- **Zero-Trust Security** with defense in depth

### High-Level System Design

```mermaid
graph TB
    subgraph "Client Layer"
        WEB[Web App - Next.js 14]
        MOBILE[Mobile PWA]
        DESKTOP[Desktop App - Tauri]
        API_CLIENTS[Third-party Clients]
    end

    subgraph "Edge Layer"
        CDN[CloudFlare CDN]
        WAF[Web Application Firewall]
        LB[Load Balancer]
    end

    subgraph "Application Layer"
        GATEWAY[API Gateway - Kong]
        AUTH[Auth Service - Go]
        USER[User Service - Go]
        PROJECT[Project Service - Node.js]
        CRM[CRM Service - Go]
        DOCS[Document Service - Node.js]
        ANALYTICS[Analytics Service - Python]
        WORKFLOW[Workflow Service - Go]
        REALTIME[Real-time Service - Node.js/Socket.io]
    end

    subgraph "Data Layer"
        POSTGRES[(PostgreSQL 15+)]
        REDIS[(Redis 7+)]
        ELASTICSEARCH[(Elasticsearch)]
        S3[(Object Storage)]
    end

    WEB --> CDN
    MOBILE --> CDN
    DESKTOP --> CDN
    CDN --> WAF
    WAF --> LB
    LB --> GATEWAY
    
    GATEWAY --> AUTH
    GATEWAY --> USER
    GATEWAY --> PROJECT
    GATEWAY --> CRM
    GATEWAY --> DOCS
    GATEWAY --> ANALYTICS
    GATEWAY --> WORKFLOW
    GATEWAY --> REALTIME

    AUTH --> POSTGRES
    USER --> POSTGRES
    PROJECT --> POSTGRES
    CRM --> POSTGRES
    DOCS --> POSTGRES
    ANALYTICS --> POSTGRES
    WORKFLOW --> POSTGRES
    
    AUTH --> REDIS
    REALTIME --> REDIS
    ANALYTICS --> ELASTICSEARCH
    DOCS --> S3
```

### Technology Stack

#### Backend Services
| Service | Technology | Purpose |
|---------|------------|---------|
| **API Gateway** | Kong | Request routing, rate limiting, authentication |
| **Authentication** | Go + JWT | User auth, MFA, session management |
| **User Management** | Go + PostgreSQL | User profiles, organizations, RBAC |
| **Project Management** | Node.js + TypeScript | Projects, tasks, sprints, kanban |
| **CRM Service** | Go + PostgreSQL | Contacts, deals, sales pipeline |
| **Document Service** | Node.js + TypeScript | Knowledge base, wiki, file management |
| **Analytics Service** | Python + ClickHouse | Business intelligence, reporting |
| **Workflow Service** | Go + PostgreSQL | Automation, business rules |
| **Real-time Service** | Node.js + Socket.io | Live collaboration, notifications |

#### Frontend Applications
| Application | Technology | Purpose |
|-------------|------------|---------|
| **Web App** | Next.js 14 + TypeScript | Primary web interface |
| **Mobile PWA** | React Native + Expo | Mobile application |
| **Desktop App** | Tauri + React | Native desktop experience |

#### Database & Storage
| Component | Technology | Purpose |
|-----------|------------|---------|
| **Primary Database** | PostgreSQL 15+ | Transactional data with JSONB support |
| **Cache & Sessions** | Redis 7+ | Session storage, real-time data |
| **Search Engine** | Elasticsearch | Full-text search, analytics |
| **File Storage** | AWS S3 / MinIO | Documents, attachments, media |
| **Time Series DB** | ClickHouse | Analytics, metrics, audit logs |

#### Infrastructure & DevOps
| Component | Technology | Purpose |
|-----------|------------|---------|
| **Containerization** | Docker + Kubernetes | Application orchestration |
| **CI/CD** | GitHub Actions | Automated deployment pipeline |
| **Monitoring** | Prometheus + Grafana | Performance and health monitoring |
| **Logging** | ELK Stack | Centralized logging and analysis |
| **Security** | Vault + SIEM | Secrets management, security monitoring |

---

## 🗃️ Database Architecture

### Enterprise-Grade Schema Design

#### Foundation Tables
- **organizations**: Multi-tenant isolation with subdomain support
- **users**: Enterprise user management with MFA and security
- **system_settings**: Global and organization-specific configuration

#### Advanced RBAC System
- **permissions**: 200+ fine-grained permissions with risk classification
- **roles**: Hierarchical roles with inheritance (using ltree)
- **user_roles**: Context-aware role assignments with approval workflows
- **role_delegations**: Temporary role delegation for coverage scenarios

#### Comprehensive Audit System
- **audit_logs**: Every user action tracked with risk scoring
- **data_access_logs**: GDPR-compliant data access tracking
- **compliance_reports**: Automated regulatory reporting
- **legal_holds**: Litigation hold management

#### Security Features
- **Row-Level Security (RLS)** on all tenant tables
- **Multi-tenant isolation** with organization context
- **Soft deletes** with audit trails
- **Data retention policies** with automated cleanup
- **Password history** and policy enforcement

### Schema Files Structure
```
backend/database/schema/
├── 00_migration_runner.sql     # Automated migration system
├── 01_foundation.sql           # Core multi-tenancy
├── 02_user_management.sql      # Enterprise user system
├── 03_rbac.sql                 # Advanced role-based access control
├── 04_audit_system.sql         # Compliance and audit logging
├── 05_seed_data.sql            # Initial system data
└── SCHEMA_DEVELOPMENT_GUIDE.md # Standards for new schemas
```

---

## 🎯 MVP Strategy & Development Phases

### Phase 1: Foundation + Authentication (Weeks 1-2)
**Goal**: Secure, multi-tenant foundation that can scale

#### Deliverables
- ✅ **Database Schema**: Complete enterprise-grade foundation
- ✅ **Authentication API**: JWT-based auth with MFA support
- ✅ **User Management**: Registration, profiles, organizations
- ✅ **RBAC System**: Role assignments and permission checking
- ✅ **Audit Logging**: Comprehensive activity tracking

#### Success Criteria
- Multi-tenant isolation working correctly
- Super admin can create organizations
- Organization admins can manage users
- All user actions are audited
- Security policies enforced

### Phase 2: Project Management MVP (Weeks 3-5)
**Goal**: Core project management features that compete with basic Jira

#### Deliverables
- **Project Creation**: Organizations can create and manage projects
- **Task Management**: Create, assign, and track tasks
- **Basic Kanban**: 6-column workflow with drag-and-drop
- **Team Collaboration**: Add members, assign roles
- **Basic Reporting**: Project progress and team productivity

#### Success Criteria
- Teams can manage projects end-to-end
- Real-time collaboration working
- Basic analytics and reporting
- Export capabilities for data
- Mobile-responsive interface

### Phase 3: Enhanced Project Features (Weeks 6-8)
**Goal**: Advanced project management that matches enterprise tools

#### Deliverables
- **Sprint Management**: Sprint planning, burndown charts
- **Advanced Views**: Gantt charts, timeline, calendar
- **Dependencies**: Task dependencies and critical path
- **Time Tracking**: Detailed time logging and reports
- **Custom Fields**: Flexible project and task customization

### Phase 4: Knowledge Management (Weeks 9-11)
**Goal**: Notion-like document management with enterprise security

#### Deliverables
- **Document Editor**: Rich, block-based content editor
- **Wiki System**: Hierarchical knowledge organization
- **Templates**: Reusable document and project templates
- **Search**: Full-text search across all content
- **Collaboration**: Real-time editing and comments

### Phase 5: Basic CRM (Weeks 12-14)
**Goal**: Simple but effective CRM for customer management

#### Deliverables
- **Contact Management**: Individuals and companies
- **Deal Pipeline**: Basic sales process tracking
- **Activity Tracking**: Interactions and communication history
- **Basic Automation**: Simple workflows and notifications
- **Integration**: Connect with project management data

---

## 🖥️ Frontend Architecture

### Design System & User Experience

#### Design Philosophy
- **Enterprise-First**: Professional, clean interface suitable for business
- **Dark Mode Priority**: Reduced eye strain for extended use
- **Accessibility**: WCAG 2.1 AA compliant
- **Mobile-Responsive**: Works seamlessly across all devices
- **Performance-Focused**: Sub-1s load times, smooth interactions

#### Component Architecture
```
frontend/src/
├── app/                        # Next.js 14 App Router
│   ├── (auth)/                 # Authentication pages
│   ├── (dashboard)/            # Main application
│   └── api/                    # API proxy routes
├── components/                 # Reusable components
│   ├── ui/                     # Base design system
│   ├── forms/                  # Form components
│   ├── charts/                 # Data visualization
│   ├── kanban/                 # Kanban board
│   └── editor/                 # Document editor
├── lib/                        # Utilities and config
├── stores/                     # State management (Zustand)
├── hooks/                      # Custom React hooks
└── types/                      # TypeScript definitions
```

#### Technology Choices
- **Framework**: Next.js 14 with App Router for optimal performance
- **Styling**: Tailwind CSS + shadcn/ui for consistent design
- **State Management**: Zustand for simple, performant state
- **Data Fetching**: TanStack Query for server state management
- **Forms**: React Hook Form + Zod for validation
- **Charts**: Recharts for data visualization
- **Real-time**: Socket.io client for live updates
- **Icons**: Lucide React for consistent iconography

### Key User Interfaces

#### Dashboard Overview
- **Customizable Widgets**: Drag-and-drop dashboard configuration
- **Real-time Metrics**: Live project and team performance data
- **Quick Actions**: One-click access to common tasks
- **Activity Feed**: Recent activities across all projects
- **Smart Notifications**: Contextual alerts and reminders

#### Project Management Interface
- **Multi-view Support**: Kanban, List, Calendar, Gantt, Timeline
- **Advanced Filtering**: Complex queries with saved views
- **Bulk Operations**: Mass updates and assignments
- **Keyboard Shortcuts**: Power user efficiency features
- **Collaborative Editing**: Real-time updates and conflict resolution

#### Administrative Interface
- **User Management**: Comprehensive user and role administration
- **System Configuration**: Organization settings and preferences
- **Analytics Dashboard**: Business intelligence and reporting
- **Audit Interface**: Security and compliance monitoring
- **Integration Management**: Third-party service configuration

---

## 🔧 Development Setup & Workflow

### Prerequisites
- **Node.js** 18+ (for frontend and some backend services)
- **Go** 1.21+ (for high-performance backend services)
- **Python** 3.11+ (for analytics and AI services)
- **PostgreSQL** 15+ (primary database)
- **Redis** 7+ (caching and sessions)
- **Docker** (for development environment)

### Quick Start
```bash
# Clone the repository
git clone https://github.com/your-org/neodesk.git
cd neodesk

# Set up database
createdb neodesk_dev
psql -d neodesk_dev -f backend/database/schema/00_migration_runner.sql

# Set up environment variables
cp .env.example .env
# Edit .env with your configuration

# Install dependencies
npm run install:all

# Start development services
npm run dev
```

### Development Workflow
1. **Feature Branches**: Create feature branches from `develop`
2. **Schema Changes**: Follow `SCHEMA_DEVELOPMENT_GUIDE.md`
3. **Code Review**: All changes require peer review
4. **Testing**: Comprehensive unit and integration tests
5. **Deployment**: Automated CI/CD pipeline

### Environment Configuration
```env
# Database
DATABASE_URL=postgresql://user:pass@localhost:5432/neodesk_dev
REDIS_URL=redis://localhost:6379

# Security
JWT_SECRET=your-super-secure-secret
ENCRYPTION_KEY=your-32-character-key

# Services
API_PORT=4000
FRONTEND_URL=http://localhost:3000

# External Services
STRIPE_SECRET_KEY=sk_test_...
SENDGRID_API_KEY=SG...
```

---

## 🛡️ Security & Compliance

### Security Architecture
- **Zero-Trust Model**: Verify every request, trust nothing
- **Defense in Depth**: Multiple security layers
- **Principle of Least Privilege**: Minimum required permissions
- **Continuous Monitoring**: Real-time threat detection
- **Incident Response**: Automated security workflows

### Data Protection
- **Encryption at Rest**: AES-256 encryption for all stored data
- **Encryption in Transit**: TLS 1.3 for all communications
- **Field-Level Encryption**: PII and sensitive data encrypted
- **Key Management**: Hardware Security Modules (HSM)
- **Data Anonymization**: GDPR-compliant data handling

### Compliance Framework
- **GDPR**: Complete data protection and privacy compliance
- **SOX**: Financial controls and audit requirements
- **PCI-DSS**: Payment card data security standards
- **HIPAA**: Healthcare data protection (optional module)
- **SOC 2 Type II**: Security and availability controls

### Audit & Monitoring
- **Comprehensive Logging**: Every action tracked and timestamped
- **Real-time Monitoring**: Security events and anomaly detection
- **Automated Reporting**: Compliance reports and dashboards
- **Legal Hold**: Litigation support and data preservation
- **Penetration Testing**: Regular security assessments

---

## 📊 Performance & Scalability

### Performance Targets
- **API Response Time**: <50ms (95th percentile)
- **Page Load Time**: <1.5s (First Contentful Paint)
- **Database Queries**: <10ms (average)
- **Real-time Updates**: <100ms (end-to-end)
- **Concurrent Users**: 100,000+ per organization

### Scalability Architecture
- **Horizontal Scaling**: Auto-scaling microservices
- **Database Optimization**: Read replicas, connection pooling
- **Caching Strategy**: Multi-layer caching (CDN, Redis, Application)
- **Geographic Distribution**: Multi-region deployment
- **Load Balancing**: Intelligent request routing

### Monitoring & Observability
- **APM**: Application Performance Monitoring (Datadog/New Relic)
- **Metrics**: Business and technical KPIs
- **Distributed Tracing**: Request flow across services
- **Error Tracking**: Real-time error monitoring and alerting
- **Health Checks**: Automated service health monitoring

---

## 🚀 Deployment & Infrastructure

### Cloud Architecture
- **Multi-Cloud Strategy**: AWS primary, Azure/GCP secondary
- **Kubernetes**: Container orchestration and management
- **Infrastructure as Code**: Terraform for resource management
- **GitOps**: Automated deployment via ArgoCD
- **Blue-Green Deployment**: Zero-downtime releases

### Production Infrastructure
```
Production Environment:
├── Load Balancer (AWS ALB)
├── Kubernetes Cluster (EKS)
│   ├── API Gateway (Kong)
│   ├── Microservices (Go/Node.js)
│   ├── Frontend (Next.js)
│   └── Background Jobs (BullMQ)
├── Database Cluster (RDS PostgreSQL)
├── Cache Cluster (ElastiCache Redis)
├── Search Cluster (OpenSearch)
└── Object Storage (S3)
```

### Disaster Recovery
- **RPO**: 15 minutes (Recovery Point Objective)
- **RTO**: 1 hour (Recovery Time Objective)
- **Backup Strategy**: Automated daily backups with point-in-time recovery
- **Geographic Redundancy**: Multi-region data replication
- **Failover Testing**: Monthly disaster recovery drills

---

## 🎯 Go-to-Market Strategy

### Launch Strategy
1. **Private Beta** (Month 1-2): 10 enterprise customers
2. **Public Beta** (Month 3-4): 100 organizations
3. **General Availability** (Month 5): Full market launch
4. **Enterprise Sales** (Month 6+): Direct enterprise sales

### Pricing Strategy
| Plan | Price | Users | Features |
|------|-------|-------|----------|
| **Startup** | $10/user/month | Up to 25 | Core project management |
| **Professional** | $25/user/month | Up to 250 | + CRM, Advanced analytics |
| **Enterprise** | $50/user/month | Unlimited | + Compliance, SSO, Custom |
| **Enterprise Plus** | Custom | Unlimited | + Dedicated support, SLA |

### Competitive Advantages
- **Unified Platform**: Replace 5-10 separate tools
- **Enterprise Security**: Built-in compliance and audit
- **Better UX**: Modern interface vs legacy tools
- **Transparent Pricing**: No hidden fees or module costs
- **Rapid Implementation**: Deploy in days, not months

---

## 🔮 Future Roadmap

### Year 1: Foundation & Core Features
- ✅ Q1: MVP project management and user system
- Q2: Knowledge management and basic CRM
- Q3: Workflow automation and advanced analytics
- Q4: Mobile apps and enterprise sales

### Year 2: AI & Advanced Features
- Q1: AI-powered project insights and recommendations
- Q2: Advanced workflow automation with ML
- Q3: Voice interfaces and natural language processing
- Q4: Predictive analytics and business intelligence

### Year 3: Platform & Ecosystem
- Q1: Third-party developer platform and API marketplace
- Q2: Industry-specific modules (healthcare, finance, legal)
- Q3: Advanced AI features (document generation, smart automation)
- Q4: Global expansion and localization

### Emerging Technology Integration
- **AI/ML Integration**: Smart automation, predictive analytics
- **Blockchain**: Immutable audit trails, smart contracts
- **IoT Integration**: Device management and automation
- **AR/VR**: Immersive collaboration experiences
- **Voice Interfaces**: Natural language project management

---

## 📈 Success Metrics & KPIs

### Business Metrics
- **Monthly Recurring Revenue (MRR)**: Target $10M by end of Year 2
- **Customer Acquisition Cost (CAC)**: <$1,000 per enterprise customer
- **Lifetime Value (LTV)**: >$50,000 per enterprise customer
- **Churn Rate**: <5% monthly for enterprise customers
- **Net Promoter Score (NPS)**: >50

### Product Metrics
- **Daily Active Users**: >80% of licensed users
- **Feature Adoption**: >60% for core features
- **Customer Support**: <2 hour response time
- **Platform Uptime**: 99.99% availability
- **Performance**: Sub-second response times

### Technical Metrics
- **Code Coverage**: >90% test coverage
- **Security**: Zero critical vulnerabilities
- **Performance**: <50ms API response time
- **Scalability**: Handle 10x traffic spikes
- **Reliability**: <0.1% error rate

---

## 🤝 Contributing & Community

### Development Guidelines
- Follow the **SCHEMA_DEVELOPMENT_GUIDE.md** for database changes
- Use conventional commits for version control
- Comprehensive testing required for all features
- Security review required for authentication/authorization changes
- Performance testing for all database queries

### Code Standards
- **Backend**: Follow Go/Node.js best practices
- **Frontend**: ESLint + Prettier for consistency
- **Database**: Enterprise-grade schema standards
- **Documentation**: Comprehensive API and code documentation
- **Testing**: Unit, integration, and end-to-end tests

### Community Support
- **Documentation**: Comprehensive developer guides
- **API Reference**: Interactive API documentation
- **Developer Forums**: Community support and discussion
- **Office Hours**: Weekly developer Q&A sessions
- **Contribution Recognition**: Contributor hall of fame

---

## 📞 Support & Contact

### Customer Support
- **Enterprise Support**: 24/7 dedicated support team
- **Response Times**: <2 hours for critical issues
- **Multiple Channels**: Email, chat, phone, and video
- **Knowledge Base**: Comprehensive self-help resources
- **Training**: Live and recorded training sessions

### Technical Support
- **Developer Support**: Technical integration assistance
- **API Support**: Comprehensive API documentation and examples
- **Security Support**: Dedicated security team for incidents
- **Performance Support**: Optimization and scaling guidance

### Sales & Partnerships
- **Enterprise Sales**: enterprise@neodesk.com
- **Partnerships**: partners@neodesk.com
- **Investors**: investors@neodesk.com
- **Press Inquiries**: press@neodesk.com

---

## 📋 Legal & Compliance

### Terms & Privacy
- **Terms of Service**: Comprehensive service agreement
- **Privacy Policy**: GDPR and CCPA compliant privacy practices
- **Data Processing Agreement**: Enterprise data handling terms
- **Security Policy**: Detailed security practices and procedures

### Compliance Certifications
- **SOC 2 Type II**: Security and availability controls
- **ISO 27001**: Information security management
- **GDPR**: Data protection and privacy compliance
- **PCI-DSS**: Payment card data security (if applicable)

---

**NeoDesk** - Empowering enterprises with the ultimate all-in-one platform for modern work.

*Built with enterprise security, designed for scale, optimized for productivity.*