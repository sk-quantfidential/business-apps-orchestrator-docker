-- PostgreSQL Initialization Script - Schema Creation
-- Project: Quantfidential Business Applications
-- Component: VAT Income & Expense Tracker with GnuCash Integration
-- Database: business_apps

-- ============================================================================
-- SCHEMA CREATION
-- ============================================================================

-- VAT Tracker Schema
-- Contains all VAT tracker-specific tables (transactions, documents, etc.)
CREATE SCHEMA IF NOT EXISTS vat_tracker;
COMMENT ON SCHEMA vat_tracker IS 'VAT Income & Expense Tracker application data';

-- GnuCash Schema
-- Reserved for GnuCash accounting tables (will be populated by GnuCash or piecash)
CREATE SCHEMA IF NOT EXISTS gnucash;
COMMENT ON SCHEMA gnucash IS 'GnuCash double-entry accounting data';

-- Shared Schema
-- Contains shared lookup tables, reference data, and cross-cutting concerns
CREATE SCHEMA IF NOT EXISTS shared;
COMMENT ON SCHEMA shared IS 'Shared reference data and lookup tables';

-- ============================================================================
-- VAT TRACKER TABLES
-- ============================================================================

-- Transactions Table
-- Stores VAT-categorized income and expense transactions
CREATE TABLE IF NOT EXISTS vat_tracker.transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type VARCHAR(50) NOT NULL CHECK (type IN ('income', 'expense')),
    date DATE NOT NULL,
    description TEXT NOT NULL,

    -- Amounts
    gross_amount DECIMAL(12, 2) NOT NULL,
    vat_amount DECIMAL(12, 2) NOT NULL DEFAULT 0,
    net_amount DECIMAL(12, 2) NOT NULL,
    vat_percentage DECIMAL(5, 2) NOT NULL DEFAULT 0,

    -- Categorization
    category VARCHAR(100),
    ifrs_category VARCHAR(50) CHECK (ifrs_category IN ('operating', 'investing', 'financing')),
    tax_category VARCHAR(50),

    -- Additional Details
    invoice_number VARCHAR(100),
    supplier_name VARCHAR(255),
    supplier_vat_number VARCHAR(50),
    payment_method VARCHAR(50),
    project_code VARCHAR(50),
    cost_center VARCHAR(50),

    -- Document Linking
    source_document_id UUID,
    import_batch_id UUID,

    -- Accounting Integration
    journal_entry_id UUID,
    exported_to_gnucash BOOLEAN DEFAULT FALSE,
    exported_at TIMESTAMP,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Constraints
    CONSTRAINT positive_amounts CHECK (gross_amount >= 0 AND vat_amount >= 0 AND net_amount >= 0)
);

CREATE INDEX idx_transactions_date ON vat_tracker.transactions(date DESC);
CREATE INDEX idx_transactions_type ON vat_tracker.transactions(type);
CREATE INDEX idx_transactions_category ON vat_tracker.transactions(category);
CREATE INDEX idx_transactions_source_document ON vat_tracker.transactions(source_document_id);
CREATE INDEX idx_transactions_exported ON vat_tracker.transactions(exported_to_gnucash);

COMMENT ON TABLE vat_tracker.transactions IS 'VAT-categorized income and expense transactions';

-- Documents Table
-- Stores metadata for imported financial documents
CREATE TABLE IF NOT EXISTS vat_tracker.documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type VARCHAR(50) NOT NULL CHECK (type IN ('invoice', 'bank_statement', 'credit_card', 'tax_document')),
    subtype VARCHAR(50),
    status VARCHAR(50) NOT NULL DEFAULT 'uploaded' CHECK (status IN ('uploaded', 'extracting', 'extracted', 'reviewing', 'approved', 'rejected')),

    -- File Paths
    pdf_path TEXT,
    yaml_path TEXT,

    -- Document Metadata
    document_number VARCHAR(100),
    document_date DATE,
    period_start DATE,
    period_end DATE,

    -- Parties
    issuer_name VARCHAR(255),
    issuer_vat_number VARCHAR(50),
    recipient_name VARCHAR(255),
    recipient_vat_number VARCHAR(50),

    -- Amounts
    total_amount DECIMAL(12, 2),
    currency VARCHAR(3) DEFAULT 'GBP',

    -- Extraction Metadata
    extraction_method VARCHAR(50),
    extraction_confidence DECIMAL(5, 4),
    template_id VARCHAR(100),

    -- Processing
    processed BOOLEAN DEFAULT FALSE,
    processed_at TIMESTAMP,
    error_message TEXT,

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reviewed_by VARCHAR(100),
    reviewed_at TIMESTAMP
);

CREATE INDEX idx_documents_type ON vat_tracker.documents(type);
CREATE INDEX idx_documents_status ON vat_tracker.documents(status);
CREATE INDEX idx_documents_date ON vat_tracker.documents(document_date DESC);
CREATE INDEX idx_documents_period ON vat_tracker.documents(period_start, period_end);
CREATE INDEX idx_documents_processed ON vat_tracker.documents(processed);

COMMENT ON TABLE vat_tracker.documents IS 'Imported financial document metadata';

-- Reconciliations Table
-- Tracks relationships and matches between documents
CREATE TABLE IF NOT EXISTS vat_tracker.reconciliations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type VARCHAR(50) NOT NULL CHECK (type IN ('invoice_to_statement', 'payment_to_statement', 'document_to_transaction')),
    status VARCHAR(50) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'matched', 'unmatched', 'manual_override')),

    -- Source and Target
    source_document_id UUID,
    target_document_id UUID,
    transaction_id UUID,

    -- Match Details
    confidence_score DECIMAL(5, 4),
    match_criteria JSONB,
    match_method VARCHAR(100),

    -- Amounts
    source_amount DECIMAL(12, 2),
    target_amount DECIMAL(12, 2),
    difference DECIMAL(12, 2),

    -- Audit
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reconciled_by VARCHAR(100),
    reconciled_at TIMESTAMP,
    notes TEXT
);

CREATE INDEX idx_reconciliations_source ON vat_tracker.reconciliations(source_document_id);
CREATE INDEX idx_reconciliations_target ON vat_tracker.reconciliations(target_document_id);
CREATE INDEX idx_reconciliations_transaction ON vat_tracker.reconciliations(transaction_id);
CREATE INDEX idx_reconciliations_status ON vat_tracker.reconciliations(status);
CREATE INDEX idx_reconciliations_confidence ON vat_tracker.reconciliations(confidence_score DESC);

COMMENT ON TABLE vat_tracker.reconciliations IS 'Document and transaction reconciliation tracking';

-- Audit Log Table
-- Tracks all changes for compliance and debugging
CREATE TABLE IF NOT EXISTS vat_tracker.audit_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entity_type VARCHAR(50) NOT NULL,
    entity_id UUID NOT NULL,
    action VARCHAR(50) NOT NULL CHECK (action IN ('created', 'updated', 'deleted', 'exported')),

    -- Change Details
    changed_fields JSONB,
    old_values JSONB,
    new_values JSONB,

    -- User Context
    user_id VARCHAR(100),
    ip_address VARCHAR(45),
    user_agent TEXT,

    -- Timestamp
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_log_entity ON vat_tracker.audit_log(entity_type, entity_id);
CREATE INDEX idx_audit_log_created_at ON vat_tracker.audit_log(created_at DESC);
CREATE INDEX idx_audit_log_user ON vat_tracker.audit_log(user_id);

COMMENT ON TABLE vat_tracker.audit_log IS 'Audit trail for all data changes';

-- ============================================================================
-- SHARED REFERENCE DATA
-- ============================================================================

-- Categories Table
-- Predefined expense and income categories
CREATE TABLE IF NOT EXISTS shared.categories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    type VARCHAR(50) NOT NULL CHECK (type IN ('income', 'expense')),
    ifrs_category VARCHAR(50),
    description TEXT,
    active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_categories_type ON shared.categories(type);
CREATE INDEX idx_categories_active ON shared.categories(active);

COMMENT ON TABLE shared.categories IS 'Predefined transaction categories';

-- Insert Default Categories
INSERT INTO shared.categories (name, type, ifrs_category, description) VALUES
    -- Income Categories
    ('Sales Income', 'income', 'operating', 'Revenue from sales of goods or services'),
    ('UK Sales', 'income', 'operating', 'Sales to UK customers'),
    ('EU Sales', 'income', 'operating', 'Sales to EU customers'),
    ('Export Sales', 'income', 'operating', 'Sales outside UK/EU'),
    ('Interest Income', 'income', 'operating', 'Interest received'),
    ('Other Income', 'income', 'operating', 'Miscellaneous income'),

    -- Expense Categories
    ('Hardware & Equipment', 'expense', 'operating', 'Computer hardware and equipment'),
    ('Software & Subscriptions', 'expense', 'operating', 'Software licenses and subscriptions'),
    ('Professional Services', 'expense', 'operating', 'Consulting, legal, accounting fees'),
    ('Office Expenses', 'expense', 'operating', 'Office supplies and expenses'),
    ('Rent', 'expense', 'operating', 'Office or workspace rent'),
    ('Utilities', 'expense', 'operating', 'Electricity, water, internet'),
    ('Travel', 'expense', 'operating', 'Business travel expenses'),
    ('Marketing', 'expense', 'operating', 'Advertising and marketing'),
    ('Training', 'expense', 'operating', 'Professional development and training'),
    ('Insurance', 'expense', 'operating', 'Business insurance'),
    ('Bank Fees', 'expense', 'operating', 'Bank charges and fees'),
    ('Depreciation', 'expense', 'operating', 'Asset depreciation'),
    ('Other Expenses', 'expense', 'operating', 'Miscellaneous expenses')
ON CONFLICT (name) DO NOTHING;

-- VAT Rates Table
-- UK VAT rates for validation
CREATE TABLE IF NOT EXISTS shared.vat_rates (
    id SERIAL PRIMARY KEY,
    rate DECIMAL(5, 2) NOT NULL UNIQUE,
    description VARCHAR(100) NOT NULL,
    effective_from DATE NOT NULL,
    effective_to DATE,
    active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_vat_rates_active ON shared.vat_rates(active);

COMMENT ON TABLE shared.vat_rates IS 'UK VAT rates';

-- Insert UK VAT Rates
INSERT INTO shared.vat_rates (rate, description, effective_from, effective_to, active) VALUES
    (20.00, 'Standard Rate', '2011-01-04', NULL, TRUE),
    (5.00, 'Reduced Rate', '2011-01-04', NULL, TRUE),
    (0.00, 'Zero Rate', '2011-01-04', NULL, TRUE)
ON CONFLICT (rate) DO NOTHING;

-- ============================================================================
-- FUNCTIONS AND TRIGGERS
-- ============================================================================

-- Function: Update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger: Update updated_at on transactions
CREATE TRIGGER update_transactions_updated_at
    BEFORE UPDATE ON vat_tracker.transactions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger: Update updated_at on documents
CREATE TRIGGER update_documents_updated_at
    BEFORE UPDATE ON vat_tracker.documents
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger: Update updated_at on reconciliations
CREATE TRIGGER update_reconciliations_updated_at
    BEFORE UPDATE ON vat_tracker.reconciliations
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- VIEWS
-- ============================================================================

-- View: Transaction Summary
CREATE OR REPLACE VIEW vat_tracker.transaction_summary AS
SELECT
    type,
    category,
    COUNT(*) as transaction_count,
    SUM(gross_amount) as total_gross,
    SUM(vat_amount) as total_vat,
    SUM(net_amount) as total_net,
    DATE_TRUNC('month', date) as month
FROM vat_tracker.transactions
GROUP BY type, category, DATE_TRUNC('month', date);

COMMENT ON VIEW vat_tracker.transaction_summary IS 'Monthly transaction summary by type and category';

-- View: VAT Report
CREATE OR REPLACE VIEW vat_tracker.vat_report AS
SELECT
    DATE_TRUNC('quarter', date) as quarter,
    SUM(CASE WHEN type = 'income' THEN vat_amount ELSE 0 END) as output_vat,
    SUM(CASE WHEN type = 'expense' THEN vat_amount ELSE 0 END) as input_vat,
    SUM(CASE WHEN type = 'income' THEN vat_amount ELSE 0 END) -
    SUM(CASE WHEN type = 'expense' THEN vat_amount ELSE 0 END) as vat_payable
FROM vat_tracker.transactions
WHERE vat_amount > 0
GROUP BY DATE_TRUNC('quarter', date)
ORDER BY quarter DESC;

COMMENT ON VIEW vat_tracker.vat_report IS 'Quarterly VAT report (Output VAT - Input VAT)';

-- ============================================================================
-- GRANTS (Users will be created in separate script)
-- ============================================================================

-- Note: User creation and grants handled in 02-init-users.sql

-- ============================================================================
-- COMPLETION
-- ============================================================================

-- Log successful schema initialization
DO $$
BEGIN
    RAISE NOTICE 'Schema initialization completed successfully';
    RAISE NOTICE 'Created schemas: vat_tracker, gnucash, shared';
    RAISE NOTICE 'Created tables: transactions, documents, reconciliations, audit_log, categories, vat_rates';
    RAISE NOTICE 'Created views: transaction_summary, vat_report';
END $$;
