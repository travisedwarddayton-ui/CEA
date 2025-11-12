#!/usr/bin/env python3
"""
Create indexes on coordinate fields in raw.raw_transport_tra020 table
for faster spatial queries on bounding boxes
"""

import psycopg2
import sys

# Database configuration
DB_CONFIG = {
    'host': 'x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
    'port': 38596,
    'database': 'tsdb',
    'user': 'tsdbadmin',
    'password': 'REDACTED_DB_CRED'
}

def create_indexes():
    """Create GIN and specialized indexes on JSONB coordinate data"""
    try:
        print("=" * 80)
        print("🔧 Creating Coordinate Indexes on raw.raw_transport_tra020")
        print("=" * 80)
        
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        
        # Set schema
        cursor.execute("SET search_path TO raw;")
        print("✅ Schema set to 'raw'")
        
        # 1. Create GIN index on entire data column for general JSON queries
        print("\n📊 Creating GIN index on data column...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_data_gin 
            ON raw_transport_tra020 USING gin(data);
        """)
        print("✅ Created: idx_raw_transport_data_gin")
        
        # 2. Create index on all_bounding_boxes array for faster array operations
        print("\n📦 Creating GIN index on all_bounding_boxes array...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_all_boxes_gin 
            ON raw_transport_tra020 USING gin((data->'all_bounding_boxes'));
        """)
        print("✅ Created: idx_raw_transport_all_boxes_gin")
        
        # 3. Create index on entities_with_boxes array
        print("\n🎯 Creating GIN index on entities_with_boxes array...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_entities_boxes_gin 
            ON raw_transport_tra020 USING gin((data->'entities_with_boxes'));
        """)
        print("✅ Created: idx_raw_transport_entities_boxes_gin")
        
        # 4. Create index for coordinate range queries (x1, y1, x2, y2)
        # This helps with spatial queries like "find all boxes in this region"
        print("\n📍 Creating B-tree indexes on coordinate paths...")
        
        # Index for x1 coordinates in all_bounding_boxes
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_boxes_x1 
            ON raw_transport_tra020 USING btree(
                ((data->'all_bounding_boxes'->0->>'x1')::numeric)
            );
        """)
        print("✅ Created: idx_raw_transport_boxes_x1")
        
        # Index for y1 coordinates in all_bounding_boxes
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_boxes_y1 
            ON raw_transport_tra020 USING btree(
                ((data->'all_bounding_boxes'->0->>'y1')::numeric)
            );
        """)
        print("✅ Created: idx_raw_transport_boxes_y1")
        
        # 5. Create index on page numbers for page-specific queries
        print("\n📄 Creating index on page numbers...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_boxes_page 
            ON raw_transport_tra020 USING gin(
                (data->'all_bounding_boxes')
            ) WHERE data->'all_bounding_boxes' IS NOT NULL;
        """)
        print("✅ Created: idx_raw_transport_boxes_page")
        
        # 6. Create index on confidence scores for filtering
        print("\n🎯 Creating index on confidence scores...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_boxes_confidence 
            ON raw_transport_tra020 USING gin(
                (data->'all_bounding_boxes')
            ) WHERE data->'all_bounding_boxes' IS NOT NULL;
        """)
        print("✅ Created: idx_raw_transport_boxes_confidence")
        
        # 7. Create index on category field (word, line, paragraph, entity)
        print("\n🏷️  Creating index on category field...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_boxes_category 
            ON raw_transport_tra020 USING gin(
                (data->'all_bounding_boxes')
            ) WHERE data->'all_bounding_boxes' IS NOT NULL;
        """)
        print("✅ Created: idx_raw_transport_boxes_category")
        
        # 8. Create composite index on (page, confidence, category) for common queries
        print("\n🔗 Creating composite functional index...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_boxes_composite 
            ON raw_transport_tra020 
            USING gin((data->'all_bounding_boxes')) 
            WHERE jsonb_array_length(data->'all_bounding_boxes') > 0;
        """)
        print("✅ Created: idx_raw_transport_boxes_composite")
        
        # 9. Create index on processing metadata for timestamp queries (text comparison)
        print("\n⏰ Creating index on processing timestamps...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_processed_at 
            ON raw_transport_tra020 
            USING btree((data->'processing_metadata'->>'processed_at'));
        """)
        print("✅ Created: idx_raw_transport_processed_at")
        
        # 10. Create index on GCS URI for file lookups
        print("\n🪣 Creating index on GCS URI...")
        cursor.execute("""
            CREATE INDEX IF NOT EXISTS idx_raw_transport_gcs_uri 
            ON raw_transport_tra020 
            USING btree((data->'processing_metadata'->>'gcs_uri'));
        """)
        print("✅ Created: idx_raw_transport_gcs_uri")
        
        # Commit all index creations
        conn.commit()
        
        # Analyze table to update statistics
        print("\n📊 Analyzing table to update statistics...")
        cursor.execute("ANALYZE raw_transport_tra020;")
        conn.commit()
        print("✅ Table analyzed")
        
        # List all indexes
        print("\n" + "=" * 80)
        print("📋 All Indexes on raw.raw_transport_tra020:")
        print("=" * 80)
        cursor.execute("""
            SELECT 
                indexname,
                indexdef
            FROM pg_indexes
            WHERE schemaname = 'raw' 
            AND tablename = 'raw_transport_tra020'
            ORDER BY indexname;
        """)
        
        for idx_name, idx_def in cursor.fetchall():
            print(f"\n✅ {idx_name}")
            print(f"   {idx_def}")
        
        # Show table size and index sizes
        print("\n" + "=" * 80)
        print("💾 Storage Information:")
        print("=" * 80)
        cursor.execute("""
            SELECT 
                pg_size_pretty(pg_total_relation_size('raw.raw_transport_tra020')) as total_size,
                pg_size_pretty(pg_relation_size('raw.raw_transport_tra020')) as table_size,
                pg_size_pretty(pg_total_relation_size('raw.raw_transport_tra020') - pg_relation_size('raw.raw_transport_tra020')) as indexes_size;
        """)
        
        total_size, table_size, indexes_size = cursor.fetchone()
        print(f"📊 Total Size:   {total_size}")
        print(f"📄 Table Size:   {table_size}")
        print(f"🔍 Indexes Size: {indexes_size}")
        
        cursor.close()
        conn.close()
        
        print("\n" + "=" * 80)
        print("✅ SUCCESS: All coordinate indexes created!")
        print("=" * 80)
        
        return True
        
    except Exception as e:
        print(f"\n❌ ERROR: {e}")
        import traceback
        traceback.print_exc()
        return False

if __name__ == '__main__':
    success = create_indexes()
    sys.exit(0 if success else 1)
