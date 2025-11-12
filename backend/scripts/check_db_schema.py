#!/usr/bin/env python3
"""
Check PostgreSQL database schema for grecert CAE processor
"""
import sys

try:
    import psycopg2
    from psycopg2 import sql
except ImportError:
    print("Installing psycopg2-binary...")
    import subprocess
    subprocess.check_call([sys.executable, "-m", "pip", "install", "psycopg2-binary"])
    import psycopg2
    from psycopg2 import sql

# Database connection details
DB_CONFIG = {
    'host': 'x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
    'port': 38596,
    'database': 'postgres',
    'user': 'tsdbadmin',
    'password': 'bgmzbsijh0kgstuf'
}

def check_database_schema():
    """Connect to database and examine schema"""
    try:
        print("=" * 80)
        print("📊 CONNECTING TO POSTGRESQL DATABASE")
        print("=" * 80)
        print(f"Host: {DB_CONFIG['host']}")
        print(f"Port: {DB_CONFIG['port']}")
        print(f"Database: {DB_CONFIG['database']}")
        print(f"User: {DB_CONFIG['user']}")
        print()
        
        # Connect to database
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        
        print("✅ Successfully connected to database!")
        print()
        
        # Get database version
        cursor.execute("SELECT version();")
        version = cursor.fetchone()[0]
        print(f"📌 Database Version:")
        print(f"   {version}")
        print()
        
        # Get list of all schemas
        print("=" * 80)
        print("📂 DATABASE SCHEMAS")
        print("=" * 80)
        cursor.execute("""
            SELECT schema_name 
            FROM information_schema.schemata 
            WHERE schema_name NOT IN ('pg_catalog', 'information_schema', 'pg_toast', '_timescaledb_internal', '_timescaledb_catalog', '_timescaledb_config', '_timescaledb_cache')
            ORDER BY schema_name;
        """)
        schemas = cursor.fetchall()
        for schema in schemas:
            print(f"   • {schema[0]}")
        print()
        
        # Get list of all tables in public schema
        print("=" * 80)
        print("📋 TABLES IN 'public' SCHEMA")
        print("=" * 80)
        cursor.execute("""
            SELECT table_name 
            FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_type = 'BASE TABLE'
            ORDER BY table_name;
        """)
        tables = cursor.fetchall()
        
        if not tables:
            print("   ⚠️  No tables found in 'public' schema")
            print()
        else:
            for table in tables:
                print(f"   • {table[0]}")
            print()
        
        # For each table, show detailed structure
        for table in tables:
            table_name = table[0]
            print("=" * 80)
            print(f"🔍 TABLE: {table_name}")
            print("=" * 80)
            
            # Get column information
            cursor.execute("""
                SELECT 
                    column_name,
                    data_type,
                    character_maximum_length,
                    is_nullable,
                    column_default
                FROM information_schema.columns
                WHERE table_schema = 'public' 
                AND table_name = %s
                ORDER BY ordinal_position;
            """, (table_name,))
            
            columns = cursor.fetchall()
            print(f"Columns ({len(columns)}):")
            print()
            for col in columns:
                col_name, data_type, max_length, nullable, default = col
                type_str = data_type
                if max_length:
                    type_str += f"({max_length})"
                nullable_str = "NULL" if nullable == "YES" else "NOT NULL"
                default_str = f", DEFAULT: {default}" if default else ""
                print(f"   • {col_name:30s} {type_str:20s} {nullable_str:10s}{default_str}")
            print()
            
            # Get primary key information
            cursor.execute("""
                SELECT a.attname
                FROM pg_index i
                JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = ANY(i.indkey)
                WHERE i.indrelid = %s::regclass AND i.indisprimary;
            """, (f'public.{table_name}',))
            
            pkeys = cursor.fetchall()
            if pkeys:
                print("   Primary Key:")
                for pk in pkeys:
                    print(f"      • {pk[0]}")
                print()
            
            # Get foreign key information
            cursor.execute("""
                SELECT
                    kcu.column_name,
                    ccu.table_name AS foreign_table_name,
                    ccu.column_name AS foreign_column_name
                FROM information_schema.table_constraints AS tc
                JOIN information_schema.key_column_usage AS kcu
                  ON tc.constraint_name = kcu.constraint_name
                  AND tc.table_schema = kcu.table_schema
                JOIN information_schema.constraint_column_usage AS ccu
                  ON ccu.constraint_name = tc.constraint_name
                  AND ccu.table_schema = tc.table_schema
                WHERE tc.constraint_type = 'FOREIGN KEY' 
                AND tc.table_name = %s;
            """, (table_name,))
            
            fkeys = cursor.fetchall()
            if fkeys:
                print("   Foreign Keys:")
                for fk in fkeys:
                    print(f"      • {fk[0]} → {fk[1]}.{fk[2]}")
                print()
            
            # Get row count
            cursor.execute(sql.SQL("SELECT COUNT(*) FROM {}").format(
                sql.Identifier(table_name)
            ))
            row_count = cursor.fetchone()[0]
            print(f"   📊 Row Count: {row_count}")
            
            # Show sample data if exists
            if row_count > 0:
                print()
                print("   Sample Data (first 3 rows):")
                cursor.execute(sql.SQL("SELECT * FROM {} LIMIT 3").format(
                    sql.Identifier(table_name)
                ))
                sample_rows = cursor.fetchall()
                
                # Get column names
                col_names = [desc[0] for desc in cursor.description]
                
                for i, row in enumerate(sample_rows, 1):
                    print(f"\n   Row {i}:")
                    for col_name, value in zip(col_names, row):
                        # Truncate long values
                        value_str = str(value)
                        if len(value_str) > 100:
                            value_str = value_str[:100] + "..."
                        print(f"      {col_name}: {value_str}")
            
            print()
        
        # Summary
        print("=" * 80)
        print("📊 SUMMARY")
        print("=" * 80)
        print(f"   Total Schemas: {len(schemas)}")
        print(f"   Total Tables in 'public': {len(tables)}")
        print()
        print("✅ Database schema inspection complete!")
        
        # Close connection
        cursor.close()
        conn.close()
        
    except Exception as e:
        print(f"\n❌ Error: {e}")
        import traceback
        traceback.print_exc()
        return False
    
    return True

if __name__ == "__main__":
    success = check_database_schema()
    sys.exit(0 if success else 1)
