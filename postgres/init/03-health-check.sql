-- PostgreSQL Initialization Script - Health Check Functions
-- Project: Quantfidential Business Applications
-- Component: VAT Income & Expense Tracker with GnuCash Integration
-- Database: business_apps

-- ============================================================================
-- HEALTH CHECK FUNCTIONS
-- ============================================================================

-- Function: Database Health Check
-- Returns comprehensive health status for monitoring
CREATE OR REPLACE FUNCTION public.database_health_check()
RETURNS TABLE (
    check_name TEXT,
    status TEXT,
    details TEXT
) AS $$
BEGIN
    -- Check 1: Database is accessible
    RETURN QUERY SELECT
        'database_accessible'::TEXT,
        'OK'::TEXT,
        'Database connection successful'::TEXT;

    -- Check 2: Required schemas exist
    RETURN QUERY SELECT
        'schemas_exist'::TEXT,
        CASE
            WHEN (SELECT COUNT(*) FROM information_schema.schemata
                  WHERE schema_name IN ('vat_tracker', 'gnucash', 'shared')) = 3
            THEN 'OK'::TEXT
            ELSE 'FAIL'::TEXT
        END,
        (SELECT string_agg(schema_name, ', ')
         FROM information_schema.schemata
         WHERE schema_name IN ('vat_tracker', 'gnucash', 'shared'))::TEXT;

    -- Check 3: Required users exist
    RETURN QUERY SELECT
        'users_exist'::TEXT,
        CASE
            WHEN (SELECT COUNT(*) FROM pg_catalog.pg_roles
                  WHERE rolname IN ('vat_app', 'gnucash_user', 'vat_readonly')) = 3
            THEN 'OK'::TEXT
            ELSE 'FAIL'::TEXT
        END,
        (SELECT string_agg(rolname, ', ')
         FROM pg_catalog.pg_roles
         WHERE rolname IN ('vat_app', 'gnucash_user', 'vat_readonly'))::TEXT;

    -- Check 4: Required tables exist in vat_tracker
    RETURN QUERY SELECT
        'vat_tracker_tables'::TEXT,
        CASE
            WHEN (SELECT COUNT(*) FROM information_schema.tables
                  WHERE table_schema = 'vat_tracker'
                  AND table_name IN ('transactions', 'documents', 'reconciliations', 'audit_log')) = 4
            THEN 'OK'::TEXT
            ELSE 'FAIL'::TEXT
        END,
        (SELECT COUNT(*)::TEXT || ' tables found'
         FROM information_schema.tables
         WHERE table_schema = 'vat_tracker');

    -- Check 5: Database size
    RETURN QUERY SELECT
        'database_size'::TEXT,
        'INFO'::TEXT,
        pg_size_pretty(pg_database_size(current_database()))::TEXT;

    -- Check 6: Connection count
    RETURN QUERY SELECT
        'connection_count'::TEXT,
        CASE
            WHEN (SELECT COUNT(*) FROM pg_stat_activity WHERE datname = current_database()) < 50
            THEN 'OK'::TEXT
            ELSE 'WARN'::TEXT
        END,
        (SELECT COUNT(*)::TEXT || ' active connections'
         FROM pg_stat_activity WHERE datname = current_database());

    -- Check 7: Transaction rate
    RETURN QUERY SELECT
        'transaction_rate'::TEXT,
        'INFO'::TEXT,
        COALESCE((SELECT COUNT(*)::TEXT || ' transactions'
         FROM vat_tracker.transactions), '0 transactions')::TEXT;

END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION public.database_health_check() IS 'Comprehensive database health check for monitoring';

-- ============================================================================
-- SIMPLE HEALTH CHECK (FOR DOCKER HEALTHCHECK)
-- ============================================================================

-- Function: Simple Health Check
-- Quick check for docker healthcheck - just verifies database is responding
CREATE OR REPLACE FUNCTION public.simple_health_check()
RETURNS BOOLEAN AS $$
BEGIN
    -- Just return true if we can execute a query
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION public.simple_health_check() IS 'Simple health check for Docker healthcheck command';

-- ============================================================================
-- MONITORING VIEWS
-- ============================================================================

-- View: Database Statistics
CREATE OR REPLACE VIEW public.database_stats AS
SELECT
    current_database() as database_name,
    pg_size_pretty(pg_database_size(current_database())) as database_size,
    (SELECT COUNT(*) FROM pg_stat_activity WHERE datname = current_database()) as active_connections,
    (SELECT COUNT(*) FROM vat_tracker.transactions) as transaction_count,
    (SELECT COUNT(*) FROM vat_tracker.documents) as document_count,
    (SELECT COUNT(*) FROM vat_tracker.reconciliations) as reconciliation_count,
    NOW() as checked_at;

COMMENT ON VIEW public.database_stats IS 'Quick database statistics for monitoring dashboards';

-- View: Schema Status
CREATE OR REPLACE VIEW public.schema_status AS
SELECT
    schema_name,
    (SELECT COUNT(*) FROM information_schema.tables t WHERE t.table_schema = s.schema_name) as table_count,
    (SELECT COUNT(*) FROM information_schema.views v WHERE v.table_schema = s.schema_name) as view_count,
    (SELECT pg_size_pretty(SUM(pg_total_relation_size(quote_ident(t.table_schema) || '.' || quote_ident(t.table_name)))::BIGINT)
     FROM information_schema.tables t
     WHERE t.table_schema = s.schema_name) as schema_size
FROM information_schema.schemata s
WHERE schema_name IN ('vat_tracker', 'gnucash', 'shared')
ORDER BY schema_name;

COMMENT ON VIEW public.schema_status IS 'Schema-level statistics and status';

-- ============================================================================
-- GRANT PERMISSIONS TO HEALTH CHECK FUNCTIONS
-- ============================================================================

-- Allow all users to execute health check functions
GRANT EXECUTE ON FUNCTION public.database_health_check() TO PUBLIC;
GRANT EXECUTE ON FUNCTION public.simple_health_check() TO PUBLIC;

-- Allow all users to query health views
GRANT SELECT ON public.database_stats TO PUBLIC;
GRANT SELECT ON public.schema_status TO PUBLIC;

-- ============================================================================
-- TEST HEALTH CHECK
-- ============================================================================

-- Run health check to verify everything is working
DO $$
DECLARE
    health_result RECORD;
    failed_checks INTEGER := 0;
BEGIN
    RAISE NOTICE '============================================================================';
    RAISE NOTICE 'Running database health check...';
    RAISE NOTICE '============================================================================';

    FOR health_result IN SELECT * FROM public.database_health_check() LOOP
        RAISE NOTICE '% % %', health_result.check_name, health_result.status, health_result.details;
        IF health_result.status = 'FAIL' THEN
            failed_checks := failed_checks + 1;
        END IF;
    END LOOP;

    RAISE NOTICE '============================================================================';

    IF failed_checks = 0 THEN
        RAISE NOTICE 'All health checks passed successfully!';
    ELSE
        RAISE WARNING '% health check(s) failed', failed_checks;
    END IF;

    RAISE NOTICE '============================================================================';
END $$;

-- ============================================================================
-- USAGE EXAMPLES
-- ============================================================================

-- Example 1: Run full health check
-- SELECT * FROM public.database_health_check();

-- Example 2: Check if database is healthy (for docker healthcheck)
-- SELECT public.simple_health_check();

-- Example 3: View database statistics
-- SELECT * FROM public.database_stats;

-- Example 4: View schema status
-- SELECT * FROM public.schema_status;

-- Example 5: Docker healthcheck command
-- psql -U postgres -d business_apps -c "SELECT public.simple_health_check();"

-- ============================================================================
-- COMPLETION
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '============================================================================';
    RAISE NOTICE 'Health check functions created successfully';
    RAISE NOTICE 'Functions: database_health_check(), simple_health_check()';
    RAISE NOTICE 'Views: database_stats, schema_status';
    RAISE NOTICE '============================================================================';
    RAISE NOTICE 'Docker healthcheck command:';
    RAISE NOTICE 'pg_isready -U postgres && psql -U postgres -d business_apps -c "SELECT simple_health_check();"';
    RAISE NOTICE '============================================================================';
END $$;
