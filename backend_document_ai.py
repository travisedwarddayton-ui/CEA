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
from google.protobuf.json_format import MessageToDict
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
    'password': 'REDACTED_DB_CRED'
}

def is_license_plate(filename):
    """
    Detect if filename is a license plate (Spanish format)
    Examples: 1234ABC, ABC1234, 1234-ABC, etc.
    """
    import re
    # Remove file extension
    name = filename.replace('.pdf', '').replace('.PDF', '').strip()
    
    # Spanish license plate patterns:
    # Old format: 1234-ABC or 1234ABC (4 digits + 3 letters)
    # New format: 1234-BBB or 1234BBB (4 digits + 3 letters)
    # Also: ABC-1234 or ABC1234 (3 letters + 4 digits)
    pattern = r'^[A-Z]{0,3}\-?[0-9]{4}\-?[A-Z]{0,3}$|^[0-9]{4}\-?[A-Z]{3}$'
    
    return bool(re.match(pattern, name.upper()))

def upload_to_gcs(certificate_id, pdf_content, original_filename):
    """Upload PDF to Google Cloud Storage bucket with smart folder routing"""
    try:
        bucket = storage_client.bucket(GCS_BUCKET_NAME)
        
        # Detect certificate type based on filename
        if is_license_plate(original_filename):
            folder = "pdfs/Transport/"
            cert_type = "Transport"
        else:
            folder = "pdfs/Residential/"
            cert_type = "Residential"
        
        # Create filename: pdfs/Transport/{uuid}.pdf or pdfs/Residential/{uuid}.pdf
        gcs_filename = f"{folder}{certificate_id}.pdf"
        blob = bucket.blob(gcs_filename)
        
        # Set metadata
        blob.metadata = {
            'original_filename': original_filename,
            'uploaded_at': datetime.now().isoformat(),
            'certificate_id': certificate_id,
            'certificate_type': cert_type
        }
        
        # Upload PDF
        blob.upload_from_string(
            pdf_content,
            content_type='application/pdf'
        )
        
        # Generate GCS URI
        gcs_uri = f"gs://{GCS_BUCKET_NAME}/{gcs_filename}"
        
        print(f"✅ Uploaded to GCS ({cert_type}): {gcs_uri}")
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
            
            # Extract matricula from filename or extracted_data if available
            matricula = extracted_data.get('matricula') or extracted_data.get('registration_number') or 'UNKNOWN'
            
            cursor.execute("""
                INSERT INTO raw_transport_tra020 (
                    id, matricula, file_name, data, file_hash, created_at
                ) VALUES (%s, %s, %s, %s, %s, %s)
            """, (
                certificate_id, matricula, filename, 
                json.dumps(raw_response),  # Store as JSONB in 'data' column
                file_hash,
                datetime.now()
            ))
        
        # ONLY save to raw.raw_transport_tra020 (other tables don't exist in raw schema)
        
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

# Service account file - try local path first, then /opt/flutter
import os
SERVICE_ACCOUNT_FILE = os.path.join(os.path.dirname(__file__), "firebase-admin-sdk.json")
if not os.path.exists(SERVICE_ACCOUNT_FILE):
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

@app.route('/query_latest', methods=['GET'])
def query_latest():
    """
    Query the latest processed document from raw_transport_tra020 table
    
    Optional query params:
    - certificate_id: Specific certificate ID to query
    - matricula: Query by specific matricula
    
    Returns:
    {
        "success": true,
        "data": {
            "id": "uuid",
            "matricula": "...",
            "file_name": "...",
            "extracted_data": { ... all fields ... },
            "created_at": "..."
        }
    }
    """
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        cursor.execute("SET search_path TO raw;")
        
        # Check if certificate_id or matricula is provided
        certificate_id = request.args.get('certificate_id')
        matricula_param = request.args.get('matricula')
        
        if certificate_id:
            # Query specific certificate by ID
            cursor.execute("""
                SELECT id, matricula, file_name, data, created_at 
                FROM raw_transport_tra020 
                WHERE id = %s
            """, (certificate_id,))
        elif matricula_param:
            # Query by matricula (check nested JSON field)
            cursor.execute("""
                SELECT id, matricula, file_name, data, created_at 
                FROM raw_transport_tra020 
                WHERE data->'extracted_data'->>'matricula' = %s
                ORDER BY created_at DESC
                LIMIT 1
            """, (matricula_param,))
        else:
            # Query latest certificate WITH STRUCTURED DATA
            # Check nested JSON: data->'extracted_data'->>'matricula' is not null/empty
            cursor.execute("""
                SELECT id, matricula, file_name, data, created_at 
                FROM raw_transport_tra020 
                WHERE data->'extracted_data'->>'matricula' IS NOT NULL
                  AND data->'extracted_data'->>'matricula' != ''
                ORDER BY created_at DESC 
                LIMIT 1
            """)
            
            result = cursor.fetchone()
            
            # If no structured data found, fall back to latest
            if not result:
                cursor.execute("""
                    SELECT id, matricula, file_name, data, created_at 
                    FROM raw_transport_tra020 
                    ORDER BY created_at DESC 
                    LIMIT 1
                """)
                result = cursor.fetchone()
        cursor.close()
        conn.close()
        
        if not result:
            return jsonify({
                "success": False,
                "error": "No records found"
            }), 404
        
        # Parse result
        id_val, matricula, file_name, data_json, created_at = result
        
        # Extract fields from data JSON
        data = data_json if isinstance(data_json, dict) else json.loads(data_json)
        extracted_data = data.get('extracted_data', {})
        
        return jsonify({
            "success": True,
            "data": {
                "id": id_val,
                "matricula": matricula,
                "file_name": file_name,
                "extracted_data": extracted_data,
                "created_at": created_at.isoformat() if hasattr(created_at, 'isoformat') else str(created_at)
            }
        })
        
    except Exception as e:
        error_msg = str(e)
        stack_trace = traceback.format_exc()
        
        print(f"❌ Error querying database: {error_msg}")
        print(stack_trace)
        
        return jsonify({
            "success": False,
            "error": error_msg,
            "details": stack_trace
        }), 500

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
        
        # Validate PDF before sending to Document AI
        if not pdf_content.startswith(b'%PDF'):
            raise Exception("Invalid PDF: File does not start with PDF header")
        
        if len(pdf_content) < 100:
            raise Exception("Invalid PDF: File is too small (< 100 bytes)")
        
        # Call Document AI
        print("🔄 Calling Google Document AI...")
        try:
            result = client.process_document(request=request_obj)
            document = result.document
        except Exception as doc_ai_error:
            error_str = str(doc_ai_error)
            if "Unsupported input file format" in error_str:
                raise Exception(f"Document AI rejected the PDF: The file format is not supported or the PDF is corrupted. Please ensure you're uploading a valid, unencrypted PDF file.")
            elif "INVALID_ARGUMENT" in error_str:
                raise Exception(f"Invalid PDF format: {error_str}")
            else:
                raise  # Re-raise the original error
        
        print(f"✅ Document AI response received")
        print(f"   Pages: {len(document.pages)}")
        print(f"   Entities: {len(document.entities)}")
        
        # Extract structured data
        extracted_data = {}
        entities_list = []
        all_bounding_boxes = []  # ALL bounding boxes from document
        
        # Parse entities (high-level extracted fields)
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
                            "type": entity_type,
                            "category": "entity"
                        })
        
        # Extract ALL bounding boxes from document elements (tokens, lines, paragraphs)
        print("🔍 Extracting all bounding boxes from document...")
        for page_idx, page in enumerate(document.pages):
            page_number = page_idx + 1
            
            # Extract token (word) bounding boxes
            for token in page.tokens:
                if token.layout and token.layout.bounding_poly and token.layout.bounding_poly.normalized_vertices:
                    vertices = token.layout.bounding_poly.normalized_vertices
                    if len(vertices) >= 2:
                        # Get text from document using text_anchor
                        text = ""
                        if token.layout.text_anchor and token.layout.text_anchor.text_segments:
                            start = token.layout.text_anchor.text_segments[0].start_index
                            end = token.layout.text_anchor.text_segments[0].end_index
                            text = document.text[start:end] if start < len(document.text) else ""
                        
                        all_bounding_boxes.append({
                            "page": page_number,
                            "x1": float(vertices[0].x),
                            "y1": float(vertices[0].y),
                            "x2": float(vertices[2].x if len(vertices) > 2 else vertices[1].x),
                            "y2": float(vertices[2].y if len(vertices) > 2 else vertices[1].y),
                            "text": text,
                            "confidence": float(token.layout.confidence) if token.layout.confidence else 0.9,
                            "type": "token",
                            "category": "word"
                        })
            
            # Extract line bounding boxes
            for line in page.lines:
                if line.layout and line.layout.bounding_poly and line.layout.bounding_poly.normalized_vertices:
                    vertices = line.layout.bounding_poly.normalized_vertices
                    if len(vertices) >= 2:
                        text = ""
                        if line.layout.text_anchor and line.layout.text_anchor.text_segments:
                            start = line.layout.text_anchor.text_segments[0].start_index
                            end = line.layout.text_anchor.text_segments[0].end_index
                            text = document.text[start:end] if start < len(document.text) else ""
                        
                        all_bounding_boxes.append({
                            "page": page_number,
                            "x1": float(vertices[0].x),
                            "y1": float(vertices[0].y),
                            "x2": float(vertices[2].x if len(vertices) > 2 else vertices[1].x),
                            "y2": float(vertices[2].y if len(vertices) > 2 else vertices[1].y),
                            "text": text,
                            "confidence": float(line.layout.confidence) if line.layout.confidence else 0.95,
                            "type": "line",
                            "category": "line"
                        })
            
            # Extract paragraph bounding boxes
            for paragraph in page.paragraphs:
                if paragraph.layout and paragraph.layout.bounding_poly and paragraph.layout.bounding_poly.normalized_vertices:
                    vertices = paragraph.layout.bounding_poly.normalized_vertices
                    if len(vertices) >= 2:
                        text = ""
                        if paragraph.layout.text_anchor and paragraph.layout.text_anchor.text_segments:
                            start = paragraph.layout.text_anchor.text_segments[0].start_index
                            end = paragraph.layout.text_anchor.text_segments[0].end_index
                            text = document.text[start:end] if start < len(document.text) else ""
                        
                        all_bounding_boxes.append({
                            "page": page_number,
                            "x1": float(vertices[0].x),
                            "y1": float(vertices[0].y),
                            "x2": float(vertices[2].x if len(vertices) > 2 else vertices[1].x),
                            "y2": float(vertices[2].y if len(vertices) > 2 else vertices[1].y),
                            "text": text[:100] + "..." if len(text) > 100 else text,  # Truncate long text
                            "confidence": float(paragraph.layout.confidence) if paragraph.layout.confidence else 0.98,
                            "type": "paragraph",
                            "category": "paragraph"
                        })
        
        print(f"📊 Extracted {len(extracted_data)} entity fields")
        print(f"📍 Generated {len(entities_list)} entity bounding boxes")
        print(f"🔲 Generated {len(all_bounding_boxes)} total bounding boxes (tokens, lines, paragraphs)")
        
        # Log extracted data
        for key, value in extracted_data.items():
            print(f"   • {key}: {value}")
        
        # Generate certificate ID
        certificate_id = str(uuid.uuid4())
        filename = data.get('filename', 'unknown.pdf')
        
        # Upload PDF to GCS
        print("📤 Uploading PDF to GCS bucket...")
        gcs_uri = upload_to_gcs(certificate_id, pdf_content, filename)
        
        # Prepare COMPLETE raw response for storage
        # Convert Document AI protobuf to JSON (FULL API RESPONSE)
        # Convert the entire Document AI response to dictionary
        full_api_response = MessageToDict(result._pb)
        
        # Enhance with additional metadata
        raw_response = {
            'document_ai_response': full_api_response,  # COMPLETE API RESPONSE
            'processing_metadata': {
                'certificate_id': certificate_id,
                'filename': filename,
                'file_size': len(pdf_content),
                'total_pages': len(document.pages),
                'total_entities': len(document.entities),
                'total_bounding_boxes': len(all_bounding_boxes),
                'gcs_uri': gcs_uri,
                'processed_at': datetime.now().isoformat()
            },
            'extracted_data': extracted_data,
            'entities_with_boxes': entities_list,
            'all_bounding_boxes': all_bounding_boxes  # ALL boxes (tokens, lines, paragraphs)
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
            "entities": entities_list,  # High-level extracted entities
            "all_boxes": all_bounding_boxes,  # ALL bounding boxes (tokens, lines, paragraphs)
            "total_pages": len(document.pages),
            "total_boxes": len(all_bounding_boxes),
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
