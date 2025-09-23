# NeoDesk Enterprise Schema Development Guide

## Project Overview

**NeoDesk** is an enterprise-grade SaaS platform combining project management, CRM, knowledge management, and workflow automation. This guide ensures consistent, production-ready PostgreSQL schemas that meet enterprise security, compliance, and scalability requirements.

## Architecture Principles

### Multi-Tenancy (CRITICAL)
- **Every table MUST have `organization_id UUID REFERENCES organizations(id)`**
- **Row Level Security (RLS) MUST be enabled on all tenant tables**
- **Subdomain-based isolation**: `mohsin.neodesk.com`, `acme.neodesk.com`
- **Global system tables can have `organization_id = NULL`**

### Security & Compliance
- **Audit everything**: All CUD operations must be auditable
- **GDPR/SOX/HIPAA ready**: Include PII flags, retention policies
- **Soft deletes**: Use `deleted_at TIMESTAMP WITH TIME ZONE`
- **Comprehensive constraints**: Validate all inputs at database level

### Enterprise Features
- **RBAC Integration**: Consider permission requirements for new features
- **Performance**: Proper indexing for enterprise scale (millions of records)
- **Extensibility**: JSON fields for custom properties, metadata
- **Internationalization**: Support multiple locales, timezones, currencies

## Required File Structure

### File Naming Convention
```
backend/database/schema/XX_feature_name.sql
```

Where XX is sequential number (06, 07, 08, etc.)

### File Header Template
```sql
-- =====================================================
-- NeoDesk Enterprise Platform - [Feature Name] Schema
-- File: backend/database/schema/XX_feature_name.sql
-- Purpose: [Brief description of what this schema provides]
-- Dependencies: [List required schema files, e.g., 01_foundation.sql, 02_user_management.sql]
-- =====================================================
```

## Table Design Standards

### Required Columns for ALL Tables

```sql
CREATE TABLE your_table_name (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    
    -- Your business columns here
    
    -- REQUIRED: Audit Fields (MUST be included)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE, -- Soft delete
    created_by_user_id UUID REFERENCES users(id),
    updated_by_user_id UUID REFERENCES users(id),
    
    -- RECOMMENDED: Metadata (for extensibility)
    metadata JSONB DEFAULT '{}',
    custom_fields JSONB DEFAULT '{}'
);
```

### Constraint Naming Convention
```sql
-- Use descriptive constraint names
CONSTRAINT check_table_status CHECK (status IN ('active', 'inactive', 'archived')),
CONSTRAINT check_table_amount_positive CHECK (amount >= 0),
CONSTRAINT fk_table_organization FOREIGN KEY (organization_id) REFERENCES organizations(id),
CONSTRAINT uk_table_org_name UNIQUE(organization_id, name)
```

### Index Standards
```sql
-- REQUIRED: Organization isolation index
CREATE INDEX idx_table_organization ON table_name(organization_id) WHERE deleted_at IS NULL;

-- REQUIRED: Common query patterns
CREATE INDEX idx_table_created_at ON table_name(created_at);
CREATE INDEX idx_table_status ON table_name(status) WHERE deleted_at IS NULL;

-- Partial indexes for better performance
CREATE INDEX idx_table_active ON table_name(organization_id, status) 
    WHERE status = 'active' AND deleted_at IS NULL;
```

## PostgreSQL Function Standards

### Function Syntax (CRITICAL)
```sql
-- CORRECT: Use double dollar signs $$
CREATE OR REPLACE FUNCTION function_name(
    p_param1 UUID,
    p_param2 VARCHAR
)
RETURNS UUID AS $$
DECLARE
    v_variable UUID;
BEGIN
    -- Function body
    RETURN v_variable;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- WRONG: Single dollar sign causes syntax errors
-- RETURNS UUID AS $ -- THIS IS WRONG
-- $ LANGUAGE plpgsql  -- THIS IS WRONG
```

### Parameter Naming
- Prefix parameters with `p_`: `p_user_id`, `p_organization_id`
- Prefix variables with `v_`: `v_result`, `v_count`
- Use descriptive names: `p_organization_id` not `org_id`

### Error Handling
```sql
BEGIN
    -- Validate organization exists
    IF NOT EXISTS (SELECT 1 FROM organizations WHERE id = p_organization_id) THEN
        RAISE EXCEPTION 'Organization not found: %', p_organization_id;
    END IF;
    
    -- Your logic here
    
EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION 'Function failed: %', SQLERRM;
END;
```

## Row Level Security (RLS)

### Enable RLS on All Tables
```sql
-- Enable RLS
ALTER TABLE table_name ENABLE ROW LEVEL SECURITY;

-- Create organization isolation policy
CREATE POLICY org_isolation_table_name ON table_name
    FOR ALL USING (
        organization_id = current_setting('app.current_organization_id', true)::UUID
    );
```

### System Tables (organization_id can be NULL)
```sql
CREATE POLICY org_isolation_system_table ON system_table
    FOR ALL USING (
        organization_id IS NULL OR 
        organization_id = current_setting('app.current_organization_id', true)::UUID
    );
```

## Data Types & Standards

### Use Appropriate Data Types
```sql
-- UUIDs for all IDs
id UUID PRIMARY KEY DEFAULT gen_random_uuid()

-- Timestamps with timezone
created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP

-- Monetary values (avoid FLOAT/REAL)
amount DECIMAL(15,2) -- 15 digits total, 2 decimal places

-- Text fields with reasonable limits
name VARCHAR(255) NOT NULL
description TEXT
short_code VARCHAR(50)

-- Status fields with constraints
status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'archived'))

-- JSON for flexible data
metadata JSONB DEFAULT '{}'
settings JSONB DEFAULT '{}'
```

### JSON Field Standards
```sql
-- Use JSONB for performance
settings JSONB DEFAULT '{}',
preferences JSONB DEFAULT '{}',
custom_fields JSONB DEFAULT '{}',

-- Document JSON structure in comments
-- settings: {"theme": "dark", "notifications": {"email": true}}
-- custom_fields: {"field_name": {"type": "text", "value": "data", "label": "Display Name"}}
```

## Audit Integration

### Audit-Enabled Tables
```sql
-- Add audit trigger for updated_at
CREATE TRIGGER trigger_table_updated_at
    BEFORE UPDATE ON table_name
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- For sensitive tables, add audit logging trigger (if implementing)
CREATE TRIGGER trigger_table_audit_log
    AFTER INSERT OR UPDATE OR DELETE ON table_name
    FOR EACH ROW EXECUTE FUNCTION log_table_changes();
```

### Sensitive Data Handling
```sql
-- Flag tables that contain PII
COMMENT ON TABLE table_name IS 'Contains PII - subject to GDPR retention policies';

-- Flag sensitive columns
COMMENT ON COLUMN table_name.email IS 'PII - Personal email address';
COMMENT ON COLUMN table_name.phone IS 'PII - Personal phone number';
```

## Performance Considerations

### Query Optimization
```sql
-- Use partial indexes for common query patterns
CREATE INDEX idx_table_active_users ON table_name(organization_id, user_id) 
    WHERE status = 'active' AND deleted_at IS NULL;

-- Composite indexes for common WHERE clauses
CREATE INDEX idx_table_org_type_status ON table_name(organization_id, type, status);

-- GIN indexes for JSON queries
CREATE INDEX idx_table_metadata ON table_name USING GIN(metadata);
CREATE INDEX idx_table_tags ON table_name USING GIN(tags);
```

### Large Table Considerations
```sql
-- For tables expected to have millions of rows
-- Consider partitioning by organization_id or date
-- Add appropriate indexes for pagination queries

-- Pagination-friendly indexes
CREATE INDEX idx_table_pagination ON table_name(organization_id, created_at DESC, id);
```

## Integration with Existing Schema

### Reference Existing Tables
```sql
-- Always reference users table for user IDs
assigned_to_user_id UUID REFERENCES users(id),
created_by_user_id UUID REFERENCES users(id),

-- Reference organizations
organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,

-- Consider RBAC integration
-- If the feature needs permissions, define them in the permissions table
```

### Follow Naming Patterns
```sql
-- Status columns should use consistent values
status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'archived', 'deleted'))

-- Priority fields
priority VARCHAR(20) DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high', 'critical'))

-- Type fields should be descriptive
type VARCHAR(50) NOT NULL -- 'task', 'bug', 'feature', 'epic'
```

## Documentation Requirements

### Table Comments
```sql
COMMENT ON TABLE table_name IS 'Brief description of table purpose and business context';
COMMENT ON COLUMN table_name.column_name IS 'Description of column purpose and valid values';
```

### Function Documentation
```sql
/*
FUNCTION: function_name()
PURPOSE: What this function does
PARAMETERS:
  - p_organization_id: Organization context
  - p_user_id: User performing the action
RETURNS: What the function returns
SECURITY: Who can call this function
EXAMPLE:
  SELECT function_name('org-uuid', 'user-uuid');
*/
```

## Testing Checklist

Before submitting schema:

### Syntax Validation
- [ ] All functions use `$$` not `$` for delimiters
- [ ] All constraints have proper names
- [ ] All indexes follow naming convention
- [ ] All foreign keys reference correct tables

### Security Validation
- [ ] RLS enabled on all tenant tables
- [ ] Organization isolation policies created
- [ ] Soft delete implemented where appropriate
- [ ] Audit fields included

### Performance Validation
- [ ] Appropriate indexes for query patterns
- [ ] No missing foreign key indexes
- [ ] JSON fields use JSONB not JSON
- [ ] Constraints prevent invalid data

### Integration Validation
- [ ] References users(id) for user columns
- [ ] References organizations(id) for tenant isolation
- [ ] Compatible with existing RBAC system
- [ ] Follows established naming patterns

## Common Pitfalls to Avoid

### PostgreSQL Syntax Errors
```sql
-- WRONG: This causes syntax errors
RETURNS UUID AS $  -- Missing second $
$ LANGUAGE plpgsql  -- Missing second $

-- CORRECT: Always use double $$
RETURNS UUID AS $$
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

### Missing Multi-Tenancy
```sql
-- WRONG: No organization isolation
CREATE TABLE projects (
    id UUID PRIMARY KEY,
    name VARCHAR(255)
);

-- CORRECT: Proper multi-tenancy
CREATE TABLE projects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL
);
```

### Security Oversights
```sql
-- WRONG: No RLS, anyone can see all data
CREATE TABLE sensitive_data (...);

-- CORRECT: RLS enabled with proper policies
CREATE TABLE sensitive_data (...);
ALTER TABLE sensitive_data ENABLE ROW LEVEL SECURITY;
CREATE POLICY org_isolation_sensitive_data ON sensitive_data
    FOR ALL USING (organization_id = current_setting('app.current_organization_id', true)::UUID);
```

## Migration Integration

### Add to Migration Runner
```sql
-- Update 00_migration_runner.sql to include your schema file
IF NOT migration_exists('XX_feature_name') THEN
    RAISE NOTICE 'Running XX_feature_name.sql...';
    \i XX_feature_name.sql
    PERFORM log_migration('XX_feature_name', 'Feature Name - Brief Description');
    RAISE NOTICE 'Completed XX_feature_name.sql';
ELSE
    RAISE NOTICE 'Skipping XX_feature_name.sql (already applied)';
END IF;
```

## Enterprise-Grade Quality Standards

This is not just a startup MVP - this is enterprise software that must handle:
- **Millions of users** across thousands of organizations
- **Strict compliance** requirements (GDPR, SOX, HIPAA)
- **High availability** and performance at scale
- **Advanced security** with comprehensive audit trails
- **Multi-tenant isolation** with guaranteed data separation

Every schema file must meet these enterprise standards. There are no shortcuts or "we'll fix it later" approaches. The foundation must be solid from day one.

## Questions to Ask Before Creating Schema

1. How does this feature integrate with the existing RBAC system?
2. What permissions should be created for this feature?
3. How will this scale to millions of records per organization?
4. What audit requirements does this feature have?
5. Are there any compliance considerations (PII, financial data)?
6. How will this feature work across different organizations?
7. What custom fields or extensibility does this need?
8. What are the expected query patterns for indexing?

## Getting Help

If you're unsure about any aspect of schema design:
1. Review existing schema files (01-05) for patterns
2. Check this guide for specific requirements
3. Consider the enterprise nature of this platform
4. When in doubt, err on the side of more security and audit capability

Remember: We're building enterprise software that competes with Salesforce, Jira, and Notion. The quality bar is extremely high.