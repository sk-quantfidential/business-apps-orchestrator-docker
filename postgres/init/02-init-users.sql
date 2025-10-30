-- PostgreSQL Initialization Script - User Creation and Permissions
-- Project: Quantfidential Business Applications
-- Component: VAT Income & Expense Tracker with GnuCash Integration
-- Database: business_apps

-- ============================================================================
-- USER CREATION
-- ============================================================================

-- VAT Tracker Application User
-- This user is used by the VAT Tracker Next.js application
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'vat_app') THEN
        CREATE USER vat_app WITH PASSWORD 'vat_app_password';
        RAISE NOTICE 'Created user: vat_app';
    ELSE
        RAISE NOTICE 'User vat_app already exists';
    END IF;
END $$;

-- GnuCash Application User
-- This user is used by GnuCash and the Python bridge service
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'gnucash_user') THEN
        CREATE USER gnucash_user WITH PASSWORD 'gnucash_password';
        RAISE NOTICE 'Created user: gnucash_user';
    ELSE
        RAISE NOTICE 'User gnucash_user already exists';
    END IF;
END $$;

-- Read-Only User (for future reporting/analytics)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'vat_readonly') THEN
        CREATE USER vat_readonly WITH PASSWORD 'readonly_password';
        RAISE NOTICE 'Created user: vat_readonly';
    ELSE
        RAISE NOTICE 'User vat_readonly already exists';
    END IF;
END $$;

-- ============================================================================
-- SCHEMA PERMISSIONS - VAT Application User
-- ============================================================================

-- VAT Tracker Schema - Full Access
GRANT USAGE ON SCHEMA vat_tracker TO vat_app;
GRANT CREATE ON SCHEMA vat_tracker TO vat_app;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA vat_tracker TO vat_app;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA vat_tracker TO vat_app;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA vat_tracker TO vat_app;

-- Ensure future tables/sequences inherit permissions
ALTER DEFAULT PRIVILEGES IN SCHEMA vat_tracker
    GRANT ALL ON TABLES TO vat_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA vat_tracker
    GRANT ALL ON SEQUENCES TO vat_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA vat_tracker
    GRANT EXECUTE ON FUNCTIONS TO vat_app;

-- Shared Schema - Full Access
GRANT USAGE ON SCHEMA shared TO vat_app;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA shared TO vat_app;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA shared TO vat_app;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA shared TO vat_app;

ALTER DEFAULT PRIVILEGES IN SCHEMA shared
    GRANT ALL ON TABLES TO vat_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA shared
    GRANT ALL ON SEQUENCES TO vat_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA shared
    GRANT EXECUTE ON FUNCTIONS TO vat_app;

-- GnuCash Schema - Read-Only Access (can query accounts, transactions)
GRANT USAGE ON SCHEMA gnucash TO vat_app;
GRANT SELECT ON ALL TABLES IN SCHEMA gnucash TO vat_app;

ALTER DEFAULT PRIVILEGES IN SCHEMA gnucash
    GRANT SELECT ON TABLES TO vat_app;

-- ============================================================================
-- SCHEMA PERMISSIONS - GnuCash User
-- ============================================================================

-- GnuCash Schema - Full Access
GRANT USAGE ON SCHEMA gnucash TO gnucash_user;
GRANT CREATE ON SCHEMA gnucash TO gnucash_user;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA gnucash TO gnucash_user;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA gnucash TO gnucash_user;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA gnucash TO gnucash_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA gnucash
    GRANT ALL ON TABLES TO gnucash_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA gnucash
    GRANT ALL ON SEQUENCES TO gnucash_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA gnucash
    GRANT EXECUTE ON FUNCTIONS TO gnucash_user;

-- Shared Schema - Read Access
GRANT USAGE ON SCHEMA shared TO gnucash_user;
GRANT SELECT ON ALL TABLES IN SCHEMA shared TO gnucash_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA shared
    GRANT SELECT ON TABLES TO gnucash_user;

-- VAT Tracker Schema - Read-Only Access (can query transactions)
GRANT USAGE ON SCHEMA vat_tracker TO gnucash_user;
GRANT SELECT ON ALL TABLES IN SCHEMA vat_tracker TO gnucash_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA vat_tracker
    GRANT SELECT ON TABLES TO gnucash_user;

-- ============================================================================
-- SCHEMA PERMISSIONS - Read-Only User
-- ============================================================================

-- All Schemas - Read-Only Access
GRANT USAGE ON SCHEMA vat_tracker TO vat_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA vat_tracker TO vat_readonly;

GRANT USAGE ON SCHEMA gnucash TO vat_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA gnucash TO vat_readonly;

GRANT USAGE ON SCHEMA shared TO vat_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA shared TO vat_readonly;

ALTER DEFAULT PRIVILEGES IN SCHEMA vat_tracker
    GRANT SELECT ON TABLES TO vat_readonly;
ALTER DEFAULT PRIVILEGES IN SCHEMA gnucash
    GRANT SELECT ON TABLES TO vat_readonly;
ALTER DEFAULT PRIVILEGES IN SCHEMA shared
    GRANT SELECT ON TABLES TO vat_readonly;

-- ============================================================================
-- CONNECTION LIMITS
-- ============================================================================

-- Set connection limits (prevent connection exhaustion)
ALTER USER vat_app CONNECTION LIMIT 20;
ALTER USER gnucash_user CONNECTION LIMIT 10;
ALTER USER vat_readonly CONNECTION LIMIT 5;

-- ============================================================================
-- SECURITY SETTINGS
-- ============================================================================

-- Prevent users from creating objects in public schema
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE business_apps FROM PUBLIC;

-- Allow users to connect to the database
GRANT CONNECT ON DATABASE business_apps TO vat_app;
GRANT CONNECT ON DATABASE business_apps TO gnucash_user;
GRANT CONNECT ON DATABASE business_apps TO vat_readonly;

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) - FUTURE MULTI-TENANCY
-- ============================================================================

-- Note: RLS will be enabled in future for multi-user/multi-tenant support
-- For now, all users have access to all data within their schema permissions

-- Example for future implementation:
-- ALTER TABLE vat_tracker.transactions ENABLE ROW LEVEL SECURITY;
-- CREATE POLICY transactions_user_policy ON vat_tracker.transactions
--     FOR ALL
--     TO vat_app
--     USING (user_id = current_user);

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Verify users were created
DO $$
DECLARE
    user_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO user_count
    FROM pg_catalog.pg_roles
    WHERE rolname IN ('vat_app', 'gnucash_user', 'vat_readonly');

    IF user_count = 3 THEN
        RAISE NOTICE 'Successfully created all 3 users';
    ELSE
        RAISE WARNING 'Expected 3 users, found %', user_count;
    END IF;
END $$;

-- Verify schema permissions
DO $$
BEGIN
    -- Check vat_app has access to vat_tracker
    IF EXISTS (
        SELECT 1 FROM information_schema.role_table_grants
        WHERE grantee = 'vat_app'
        AND table_schema = 'vat_tracker'
        AND privilege_type = 'SELECT'
    ) THEN
        RAISE NOTICE 'vat_app has correct permissions on vat_tracker schema';
    ELSE
        RAISE WARNING 'vat_app missing permissions on vat_tracker schema';
    END IF;

    -- Check gnucash_user has access to gnucash
    IF EXISTS (
        SELECT 1 FROM pg_namespace n
        JOIN pg_roles r ON TRUE
        WHERE n.nspname = 'gnucash'
        AND r.rolname = 'gnucash_user'
        AND has_schema_privilege(r.oid, n.oid, 'USAGE')
    ) THEN
        RAISE NOTICE 'gnucash_user has correct permissions on gnucash schema';
    ELSE
        RAISE WARNING 'gnucash_user missing permissions on gnucash schema';
    END IF;
END $$;

-- ============================================================================
-- SECURITY NOTES
-- ============================================================================

-- ⚠️  IMPORTANT SECURITY NOTES:
--
-- 1. **Default Passwords**: The passwords in this script are default values
--    for development. MUST be changed for production deployment via environment
--    variables or secrets management.
--
-- 2. **Connection Security**: Use SSL/TLS connections in production.
--    Configure pg_hba.conf to require SSL: hostssl all all 0.0.0.0/0 md5
--
-- 3. **Network Isolation**: In production, restrict database access to
--    application servers only. Do not expose PostgreSQL port publicly.
--
-- 4. **Password Rotation**: Implement regular password rotation policy
--    (90-day recommended for production systems).
--
-- 5. **Audit Logging**: Enable PostgreSQL audit logging for compliance:
--    - log_connections = on
--    - log_disconnections = on
--    - log_statement = 'ddl'
--
-- 6. **Backup User**: Create separate backup user with minimal permissions:
--    CREATE USER backup_user WITH PASSWORD 'secure_backup_password' REPLICATION;
--
-- 7. **Future Multi-Tenancy**: When implementing multi-user support, enable
--    Row Level Security (RLS) to isolate data by organization/user.
--
-- ============================================================================

-- ============================================================================
-- COMPLETION
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '============================================================================';
    RAISE NOTICE 'User initialization completed successfully';
    RAISE NOTICE 'Created users: vat_app, gnucash_user, vat_readonly';
    RAISE NOTICE 'Granted permissions: vat_tracker (full), gnucash (read), shared (full/read)';
    RAISE NOTICE '============================================================================';
    RAISE NOTICE 'SECURITY REMINDER: Change default passwords before production deployment!';
    RAISE NOTICE '============================================================================';
END $$;
