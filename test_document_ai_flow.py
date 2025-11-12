#!/usr/bin/env python3
"""
Test script to verify complete Document AI flow:
1. Read a test PDF file
2. Send to backend for processing
3. Verify response structure
4. Check database for saved data
"""
import requests
import base64
import psycopg2
import json
import sys

# Backend URL
BACKEND_URL = "https://5001-ij1em8amf8n3cthxneiy2-5634da27.sandbox.novita.ai/process"

# Database config
DB_CONFIG = {
    'host': 'x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
    'port': 38596,
    'database': 'postgres',
    'user': 'tsdbadmin',
    'password': 'REDACTED_DB_CRED'
}

def test_health():
    """Test backend health endpoint"""
    health_url = BACKEND_URL.replace('/process', '/health')
    print("1️⃣ Testing backend health...")
    try:
        response = requests.get(health_url, timeout=5)
        if response.status_code == 200:
            print(f"   ✅ Backend is healthy: {response.json()}")
            return True
        else:
            print(f"   ❌ Backend returned {response.status_code}")
            return False
    except Exception as e:
        print(f"   ❌ Failed to connect: {e}")
        return False

def test_database():
    """Test database connectivity"""
    print("\n2️⃣ Testing database connection...")
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        cursor.execute("SET search_path TO tsdbadmin;")
        cursor.execute("SELECT COUNT(*) FROM certificates;")
        count = cursor.fetchone()[0]
        print(f"   ✅ Database connected! Found {count} certificates")
        cursor.close()
        conn.close()
        return True
    except Exception as e:
        print(f"   ❌ Database error: {e}")
        return False

def process_test_pdf(pdf_path):
    """Process a test PDF through the backend"""
    print(f"\n3️⃣ Processing test PDF: {pdf_path}")
    
    try:
        # Read PDF file
        with open(pdf_path, 'rb') as f:
            pdf_bytes = f.read()
        
        print(f"   📄 PDF size: {len(pdf_bytes)} bytes")
        
        # Encode to base64
        pdf_base64 = base64.b64encode(pdf_bytes).decode('utf-8')
        
        # Send to backend
        print(f"   🔄 Sending to backend: {BACKEND_URL}")
        response = requests.post(
            BACKEND_URL,
            json={
                'pdf_base64': pdf_base64,
                'filename': pdf_path.split('/')[-1]
            },
            timeout=60
        )
        
        print(f"   📊 Response status: {response.status_code}")
        
        if response.status_code == 200:
            result = response.json()
            print(f"   ✅ Processing successful!")
            print(f"      Certificate ID: {result.get('certificate_id')}")
            print(f"      Success: {result.get('success')}")
            print(f"      Total pages: {result.get('total_pages')}")
            print(f"      Entities found: {len(result.get('entities', []))}")
            print(f"      Fields extracted: {len(result.get('data', {}))}")
            print(f"      Database saved: {result.get('database_saved')}")
            
            # Show extracted data
            if result.get('data'):
                print(f"\n   📊 Extracted fields:")
                for key, value in result.get('data', {}).items():
                    print(f"      • {key}: {value}")
            
            return result
        else:
            print(f"   ❌ Processing failed: {response.status_code}")
            print(f"      Error: {response.text}")
            return None
            
    except Exception as e:
        print(f"   ❌ Error: {e}")
        import traceback
        traceback.print_exc()
        return None

def verify_database_save(certificate_id):
    """Verify data was saved to database"""
    print(f"\n4️⃣ Verifying database save for certificate: {certificate_id}")
    
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        cursor.execute("SET search_path TO tsdbadmin;")
        
        # Check certificate table
        cursor.execute("SELECT * FROM certificates WHERE id = %s", (certificate_id,))
        cert = cursor.fetchone()
        
        if cert:
            print(f"   ✅ Certificate found in database!")
            print(f"      File name: {cert[1]}")  # file_name column
            print(f"      Status: {cert[3]}")     # status column
            print(f"      Total pages: {cert[16]}") # total_pages column
        else:
            print(f"   ❌ Certificate NOT found in database")
            return False
        
        # Check entities
        cursor.execute("SELECT COUNT(*) FROM entities WHERE certificate_id = %s", (certificate_id,))
        entity_count = cursor.fetchone()[0]
        print(f"   ✅ Found {entity_count} entities with bounding boxes")
        
        cursor.close()
        conn.close()
        return True
        
    except Exception as e:
        print(f"   ❌ Database verification error: {e}")
        return False

def main():
    """Run all tests"""
    print("=" * 80)
    print("🧪 Document AI Integration Test")
    print("=" * 80)
    
    # Check for test PDF file
    if len(sys.argv) > 1:
        pdf_path = sys.argv[1]
    else:
        print("\n⚠️  No PDF file provided")
        print("Usage: python3 test_document_ai_flow.py <path_to_pdf>")
        print("\nRunning health checks only...\n")
        pdf_path = None
    
    # Run tests
    health_ok = test_health()
    db_ok = test_database()
    
    if pdf_path:
        if health_ok and db_ok:
            result = process_test_pdf(pdf_path)
            
            if result and result.get('success') and result.get('certificate_id'):
                verify_database_save(result['certificate_id'])
        else:
            print("\n⚠️  Skipping PDF processing due to failed health checks")
    
    print("\n" + "=" * 80)
    print("✅ Test completed!")
    print("=" * 80)

if __name__ == '__main__':
    main()
