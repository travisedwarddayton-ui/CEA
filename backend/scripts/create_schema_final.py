#!/usr/bin/env python3
"""
Create database schema in the correct schema (tsdbadmin)
"""
import psycopg2

DB_CONFIG = {
    'host': 'x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
    'port': 38596,
    'database': 'postgres',
    'user': 'tsdbadmin',
    'password': 'REDACTED_DB_CRED'
}

def create_schema():
    try:
        print("=" * 80)
        print("🏗️  CREATING DATABASE SCHEMA IN tsdbadmin SCHEMA")
        print("=" * 80)
        print()
        
        conn = psycopg2.connect(**DB_CONFIG)
        conn.autocommit = True
        cursor = conn.cursor()
        
        # Confirm current schema
        cursor.execute("SELECT current_schema();")
        current = cursor.fetchone()[0]
        print(f"Current schema: {current}")
        print()
        
        # Drop existing tables if any
        print("🧹 Cleaning up existing tables...")
        cursor.execute("DROP TABLE IF EXISTS validation_results CASCADE;")
        cursor.execute("DROP TABLE IF EXISTS processing_history CASCADE;")
        cursor.execute("DROP TABLE IF EXISTS entities CASCADE;")
        cursor.execute("DROP TABLE IF EXISTS certificates CASCADE;")
        print("   ✅ Cleanup complete")
        print()
        
        # 1. Certificates table
        print("📋 Creating 'certificates' table...")
        cursor.execute("""
            CREATE TABLE certificates (
                id UUID PRIMARY KEY,
                file_name VARCHAR(255) NOT NULL,
                file_size INTEGER,
                file_path TEXT,
                uploaded_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                processed_at TIMESTAMP WITH TIME ZONE,
                status VARCHAR(50) NOT NULL DEFAULT 'uploaded',
                
                certificate_number VARCHAR(100),
                issue_date DATE,
                valid_until DATE,
                building_address TEXT,
                building_type VARCHAR(100),
                energy_class VARCHAR(10),
                energy_rating DECIMAL(10, 2),
                energy_rating_unit VARCHAR(50),
                co2_emissions DECIMAL(10, 2),
                co2_emissions_unit VARCHAR(50),
                primary_energy_consumption DECIMAL(10, 2),
                inspector_name VARCHAR(255),
                inspector_id VARCHAR(100),
                inspector_registration VARCHAR(100),
                
                total_pages INTEGER,
                processing_time_ms INTEGER,
                confidence_score DECIMAL(5, 4),
                error_message TEXT,
                
                created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
            );
        """)
        print("   ✅ Created")
        
        # 2. Entities table
        print("📋 Creating 'entities' table...")
        cursor.execute("""
            CREATE TABLE entities (
                id SERIAL PRIMARY KEY,
                certificate_id UUID NOT NULL REFERENCES certificates(id) ON DELETE CASCADE,
                page_number INTEGER NOT NULL,
                entity_type VARCHAR(100),
                entity_text TEXT,
                confidence DECIMAL(5, 4),
                
                x1 DECIMAL(10, 8) NOT NULL,
                y1 DECIMAL(10, 8) NOT NULL,
                x2 DECIMAL(10, 8) NOT NULL,
                y2 DECIMAL(10, 8) NOT NULL,
                
                created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
            );
        """)
        print("   ✅ Created")
        
        # 3. Processing history table
        print("📋 Creating 'processing_history' table...")
        cursor.execute("""
            CREATE TABLE processing_history (
                id SERIAL PRIMARY KEY,
                certificate_id UUID NOT NULL REFERENCES certificates(id) ON DELETE CASCADE,
                status VARCHAR(50) NOT NULL,
                message TEXT,
                processing_stage VARCHAR(100),
                started_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                completed_at TIMESTAMP WITH TIME ZONE,
                duration_ms INTEGER,
                error_details TEXT
            );
        """)
        print("   ✅ Created")
        
        # 4. Validation results table
        print("📋 Creating 'validation_results' table...")
        cursor.execute("""
            CREATE TABLE validation_results (
                id SERIAL PRIMARY KEY,
                certificate_id UUID NOT NULL REFERENCES certificates(id) ON DELETE CASCADE,
                field_name VARCHAR(100) NOT NULL,
                field_value TEXT,
                is_valid BOOLEAN NOT NULL,
                validation_rule VARCHAR(255),
                error_message TEXT,
                validated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
            );
        """)
        print("   ✅ Created")
        
        # Create indexes
        print()
        print("🔍 Creating indexes...")
        cursor.execute("CREATE INDEX idx_certificates_status ON certificates(status);")
        cursor.execute("CREATE INDEX idx_certificates_cert_num ON certificates(certificate_number);")
        cursor.execute("CREATE INDEX idx_certificates_uploaded ON certificates(uploaded_at DESC);")
        cursor.execute("CREATE INDEX idx_entities_cert_id ON entities(certificate_id);")
        cursor.execute("CREATE INDEX idx_history_cert_id ON processing_history(certificate_id);")
        print("   ✅ All indexes created")
        
        print()
        print("=" * 80)
        print("✅ DATABASE SCHEMA CREATED SUCCESSFULLY!")
        print("=" * 80)
        print()
        
        # Verify using direct catalog query
        cursor.execute("""
            SELECT c.relname
            FROM pg_catalog.pg_class c
            LEFT JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
            WHERE c.relkind = 'r'
            AND n.nspname = current_schema()
            ORDER BY c.relname;
        """)
        tables = cursor.fetchall()
        
        print(f"📋 Tables created in '{current}' schema ({len(tables)}):")
        for (table,) in tables:
            # Get row count
            cursor.execute(f"SELECT COUNT(*) FROM {table};")
            count = cursor.fetchone()[0]
            print(f"   • {table} ({count} rows)")
        print()
        
        print("📊 Database is ready for CAE certificate storage!")
        
        cursor.close()
        conn.close()
        
        return True
        
    except Exception as e:
        print(f"\n❌ Error: {e}")
        import traceback
        traceback.print_exc()
        return False

if __name__ == "__main__":
    import sys
    success = create_schema()
    sys.exit(0 if success else 1)
