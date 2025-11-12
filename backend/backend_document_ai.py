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
from google.oauth2 import service_account
import traceback

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter web

# Google Document AI configuration
PROJECT_ID = "studio-1328044589-2fff1"  # Using service account's project
LOCATION = "eu"  # Processor is in EU region as per original endpoint
PROCESSOR_ID = "4350304ff82aa3f9"
SERVICE_ACCOUNT_FILE = "/opt/flutter/firebase-admin-sdk.json"

# Initialize Document AI client
credentials = service_account.Credentials.from_service_account_file(
    SERVICE_ACCOUNT_FILE
)
client = documentai.DocumentProcessorServiceClient(credentials=credentials)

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
        
        return jsonify({
            "success": True,
            "data": extracted_data,
            "entities": entities_list,
            "total_pages": len(document.pages),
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
    print()
    print("🌐 Starting Flask server on port 5001...")
    print("   Health check: http://localhost:5001/health")
    print("   Process endpoint: http://localhost:5001/process")
    print()
    
    # Run Flask server
    app.run(host='0.0.0.0', port=5001, debug=True)
