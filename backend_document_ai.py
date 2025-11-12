#!/usr/bin/env python3
"""
Backend proxy for Google Document AI processing
This service runs as a local API that Flutter can call
"""
from flask import Flask, request, jsonify
from flask_cors import CORS
import base64
import json
from google.cloud import documentai_v1 as documentai
from google.cloud import storage
from google.oauth2 import service_account
import traceback
import psycopg2
import uuid
from datetime import datetime

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter web

# Database configuration
DB_CONFIG = {
    'host': 'x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
    'port': 38596,
    'database': 'tsdb',  # CORRECT DATABASE with 'raw' schema
    'user': 'tsdbadmin',
    'password': 'bgmzbsijh0kgstuf'
}

def upload_to_gcs(certificate_id, pdf_content, original_filename):
    """Upload PDF to Google Cloud Storage bucket"""
    try:
        bucket = storage_client.bucket(GCS_BUCKET_NAME)
        
        # Create filename: pdfs/{uuid}.pdf
        gcs_filename = f"{GCS_FOLDER_PATH}{certificate_id}.pdf"
        blob = bucket.blob(gcs_filename)
        
        # Set metadata
        blob.metadata = {
            'original_filename': original_filename,
            'uploaded_at': datetime.now().isoformat(),
            'certificate_id': certificate_id
        }
        
        # Upload PDF
        blob.upload_from_string(
            pdf_content,
            content_type='application/pdf'
        )
        
        # Generate GCS URI
        gcs_uri = f"gs://{GCS_BUCKET_NAME}/{gcs_filename}"
        
        print(f"✅ Uploaded to GCS: {gcs_uri}")
        return gcs_uri
        
    except Exception as e:
        print(f"❌ GCS upload error: {e}")
        traceback.print_exc()
        return None

def save_to_database(certificate_id, filename, file_size, extracted_data, entities, total_pages, processing_time_ms, raw_response=None, gcs_uri=None, pdf_content=None):
    """Save processed certificate to PostgreSQL database"""
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        
        # Save raw JSON response to raw.raw_transport_tra020
        # Table structure: id, matricula, batch_id, file_name, file_hash, created_at, data
        if raw_response:
            cursor.execute("SET search_path TO raw;")
            
            # Generate file hash for deduplication (optional)
            import hashlib
            file_hash = hashlib.md5(pdf_content).hexdigest() if pdf_content else None
            
            cursor.execute("""
                INSERT INTO raw_transport_tra020 (
                    id, file_name, data, file_hash, created_at
                ) VALUES (%s, %s, %s, %s, %s)
            """, (
                certificate_id, filename, 
                json.dumps(raw_response),  # Store as JSONB in 'data' column
                file_hash,
                datetime.now()
            ))
        
        # Set search path to raw schema for other tables too
        cursor.execute("SET search_path TO raw;")
        
        # Insert into certificates table
        cursor.execute("""
            INSERT INTO certificates (
                id, file_name, file_size, file_path, status,
                certificate_number, issue_date, valid_until,
                building_address, building_type, energy_class,
                energy_rating, energy_rating_unit,
                co2_emissions, co2_emissions_unit,
                inspector_name, inspector_id,
                total_pages, processing_time_ms,
                processed_at
            ) VALUES (
                %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s
            )
        """, (
            certificate_id, filename, file_size, gcs_uri, 'completed',
            extracted_data.get('certificate_number'),
            extracted_data.get('issue_date'),
            extracted_data.get('valid_until'),
            extracted_data.get('building_address'),
            extracted_data.get('building_type'),
            extracted_data.get('energy_class'),
            extracted_data.get('energy_rating'),
            extracted_data.get('energy_rating_unit'),
            extracted_data.get('co2_emissions'),
            extracted_data.get('co2_emissions_unit'),
            extracted_data.get('inspector_name'),
            extracted_data.get('inspector_id'),
            total_pages, processing_time_ms,
            datetime.now()
        ))
        
        # Insert entities
        for entity in entities:
            cursor.execute("""
                INSERT INTO entities (
                    certificate_id, page_number, entity_type, entity_text,
                    confidence, x1, y1, x2, y2
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
            """, (
                certificate_id, entity['page'], entity.get('type'),
                entity['text'], entity['confidence'],
                entity['x1'], entity['y1'], entity['x2'], entity['y2']
            ))
        
        conn.commit()
        cursor.close()
        conn.close()
        
        print(f"✅ Saved to database: {certificate_id}")
        return True
        
    except Exception as e:
        print(f"❌ Database error: {e}")
        traceback.print_exc()
        return False

# Google Document AI configuration
PROJECT_ID = "181508378788"  # Numeric project ID
LOCATION = "eu"  # Processor deployed in EU region
PROCESSOR_ID = "4350304ff82aa3f9"  # Existing transport_tra020 processor
SERVICE_ACCOUNT_FILE = "/opt/flutter/firebase-admin-sdk.json"

# Google Cloud Storage configuration
GCS_BUCKET_NAME = "grecert-spain"
GCS_FOLDER_PATH = "pdfs/"

# Initialize credentials
credentials = service_account.Credentials.from_service_account_file(
    SERVICE_ACCOUNT_FILE
)

# Initialize Document AI client with EU endpoint
client_options = {"api_endpoint": "eu-documentai.googleapis.com"}
client = documentai.DocumentProcessorServiceClient(
    credentials=credentials,
    client_options=client_options
)

# Initialize GCS client
storage_client = storage.Client(credentials=credentials, project=PROJECT_ID)

# Processor name
processor_name = client.processor_path(PROJECT_ID, LOCATION, PROCESSOR_ID)

@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({"status": "healthy", "service": "Document AI Backend"})

@app.route('/process', methods=['POST'])
def process_document():
    """
    Process PDF document with Google Document AI
    
    Expects JSON body:
    {
        "pdf_base64": "base64 encoded PDF data"
    }
    
    Returns:
    {
        "success": true,
        "data": { ... extracted fields ... },
        "entities": [ ... bounding boxes ... ],
        "raw_response": { ... full Document AI response ... }
    }
    """
    try:
        # Get PDF data from request
        data = request.get_json()
        
        if not data or 'pdf_base64' not in data:
            return jsonify({
                "success": False,
                "error": "Missing pdf_base64 in request body"
            }), 400
        
        pdf_base64 = data['pdf_base64']
        
        # Decode base64 PDF
        pdf_content = base64.b64decode(pdf_base64)
        
        print(f"📄 Processing document: {len(pdf_content)} bytes")
        
        # Prepare Document AI request
        raw_document = documentai.RawDocument(
            content=pdf_content,
            mime_type="application/pdf"
        )
        
        request_obj = documentai.ProcessRequest(
            name=processor_name,
            raw_document=raw_document
        )
        
        # Call Document AI
        print("🔄 Calling Google Document AI...")
        result = client.process_document(request=request_obj)
        document = result.document
        
        print(f"✅ Document AI response received")
        print(f"   Pages: {len(document.pages)}")
        print(f"   Entities: {len(document.entities)}")
        
        # Extract structured data
        extracted_data = {}
        entities_list = []
        
        # Parse entities
        for entity in document.entities:
            entity_type = entity.type_
            entity_text = entity.mention_text
            confidence = entity.confidence
            
            # Store in extracted data dict
            extracted_data[entity_type] = entity_text
            
            # Extract bounding box coordinates
            if entity.page_anchor and entity.page_anchor.page_refs:
                page_ref = entity.page_anchor.page_refs[0]
                page_number = page_ref.page + 1  # Convert from 0-indexed to 1-indexed
                
                if page_ref.bounding_poly and page_ref.bounding_poly.normalized_vertices:
                    vertices = page_ref.bounding_poly.normalized_vertices
                    
                    # Get bounding box (top-left and bottom-right)
                    if len(vertices) >= 2:
                        x1 = vertices[0].x
                        y1 = vertices[0].y
                        x2 = vertices[2].x if len(vertices) > 2 else vertices[1].x
                        y2 = vertices[2].y if len(vertices) > 2 else vertices[1].y
                        
                        entities_list.append({
                            "page": page_number,
                            "x1": float(x1),
                            "y1": float(y1),
                            "x2": float(x2),
                            "y2": float(y2),
                            "text": entity_text,
                            "confidence": float(confidence),
                            "type": entity_type
                        })
        
        print(f"📊 Extracted {len(extracted_data)} fields")
        print(f"📍 Generated {len(entities_list)} bounding boxes")
        
        # Log extracted data
        for key, value in extracted_data.items():
            print(f"   • {key}: {value}")
        
        # Generate certificate ID
        certificate_id = str(uuid.uuid4())
        filename = data.get('filename', 'unknown.pdf')
        
        # Upload PDF to GCS
        print("📤 Uploading PDF to GCS bucket...")
        gcs_uri = upload_to_gcs(certificate_id, pdf_content, filename)
        
        # Prepare raw response for storage
        raw_response = {
            'text': document.text,
            'pages': len(document.pages),
            'entities': [
                {
                    'type': e.type_,
                    'mention_text': e.mention_text,
                    'confidence': float(e.confidence),
                    'normalized_value': e.normalized_value.text if e.normalized_value else None
                }
                for e in document.entities
            ],
            'extracted_data': extracted_data,
            'entities_with_boxes': entities_list,
            'gcs_uri': gcs_uri
        }
        
        # Save to database
        db_saved = save_to_database(
            certificate_id=certificate_id,
            filename=filename,
            file_size=len(pdf_content),
            extracted_data=extracted_data,
            entities=entities_list,
            total_pages=len(document.pages),
            processing_time_ms=0,  # TODO: track actual processing time
            raw_response=raw_response,
            gcs_uri=gcs_uri,
            pdf_content=pdf_content
        )
        
        return jsonify({
            "success": True,
            "certificate_id": certificate_id,
            "data": extracted_data,
            "entities": entities_list,
            "total_pages": len(document.pages),
            "database_saved": db_saved,
            "gcs_uploaded": gcs_uri is not None,
            "gcs_uri": gcs_uri,
            "text": document.text[:500] if document.text else ""  # First 500 chars
        })
        
    except Exception as e:
        error_msg = str(e)
        stack_trace = traceback.format_exc()
        
        print(f"❌ Error processing document: {error_msg}")
        print(stack_trace)
        
        return jsonify({
            "success": False,
            "error": error_msg,
            "details": stack_trace
        }), 500

if __name__ == '__main__':
    print("=" * 80)
    print("🚀 Starting Document AI Backend Service")
    print("=" * 80)
    print(f"📍 Processor: projects/{PROJECT_ID}/locations/{LOCATION}/processors/{PROCESSOR_ID}")
    print(f"🔑 Service Account: {SERVICE_ACCOUNT_FILE}")
    print(f"🪣 GCS Bucket: gs://{GCS_BUCKET_NAME}/{GCS_FOLDER_PATH}")
    print(f"💾 Database: {DB_CONFIG['host']}:{DB_CONFIG['port']}/{DB_CONFIG['database']}")
    print()
    print("🌐 Starting Flask server on port 5001...")
    print("   Health check: http://localhost:5001/health")
    print("   Process endpoint: http://localhost:5001/process")
    print()
    
    # Run Flask server
    app.run(host='0.0.0.0', port=5001, debug=True)
