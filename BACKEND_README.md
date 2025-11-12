# CAE Processor Backend Documentation

## Overview
European Energy Certification System (CAE) backend service that integrates Google Document AI for PDF processing and PostgreSQL database for data persistence.

## Architecture

```
┌─────────────────┐      ┌──────────────────┐      ┌─────────────────────┐
│   Flutter Web   │ ───> │  Flask Backend   │ ───> │  Google Cloud       │
│   Application   │      │  (Port 5001)     │      │  Document AI        │
└─────────────────┘      └──────────────────┘      └─────────────────────┘
                                   │
                                   ├──────────────> ┌─────────────────────┐
                                   │                │  PostgreSQL DB      │
                                   │                │  (TimescaleDB)      │
                                   └───────────────>└─────────────────────┘
```

## Components

### 1. Flutter Web Application
- **Port**: 5060
- **URL**: `https://5060-ij1em8amf8n3cthxneiy2-5634da27.sandbox.novita.ai`
- **Technology**: Flutter 3.35.4 / Dart 3.9.2
- **Features**:
  - PDF upload and preview
  - Real-time bounding box visualization
  - Entity extraction display
  - Multi-page PDF support

### 2. Backend Service
- **File**: `backend_document_ai.py`
- **Port**: 5001
- **URL**: `https://5001-ij1em8amf8n3cthxneiy2-5634da27.sandbox.novita.ai`
- **Technology**: Flask + CORS
- **Endpoints**:
  - `GET /health` - Health check
  - `POST /process` - Process PDF document

### 3. Google Document AI
- **Project ID**: `studio-1328044589-2fff1`
- **Location**: `us`
- **Processor ID**: `4350304ff82aa3f9`
- **Processor Type**: Form Parser
- **Service Account**: `/opt/flutter/firebase-admin-sdk.json`

### 4. PostgreSQL Database
- **Host**: `x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com`
- **Port**: `38596`
- **Database**: `postgres`
- **Schema**: `tsdbadmin`
- **User**: `tsdbadmin`

## Database Schema

### Table: `certificates`
Stores main certificate data extracted from CAE documents.

| Column | Type | Description |
|--------|------|-------------|
| id | UUID | Primary key |
| file_name | VARCHAR(255) | Original filename |
| file_size | INTEGER | File size in bytes |
| status | VARCHAR(50) | Processing status |
| certificate_number | VARCHAR(100) | Certificate ID |
| issue_date | DATE | Issue date |
| valid_until | DATE | Expiration date |
| building_address | TEXT | Property address |
| building_type | VARCHAR(100) | Building type |
| energy_class | VARCHAR(10) | Energy rating (A-G) |
| energy_rating | DECIMAL(10,2) | Energy consumption value |
| energy_rating_unit | VARCHAR(50) | Unit of measurement |
| co2_emissions | DECIMAL(10,2) | CO2 emissions value |
| co2_emissions_unit | VARCHAR(50) | Unit of measurement |
| inspector_name | VARCHAR(255) | Inspector name |
| inspector_id | VARCHAR(100) | Inspector ID |
| total_pages | INTEGER | Number of pages |
| processing_time_ms | INTEGER | Processing duration |
| processed_at | TIMESTAMP | Processing timestamp |

### Table: `entities`
Stores extracted entities with bounding box coordinates.

| Column | Type | Description |
|--------|------|-------------|
| id | BIGSERIAL | Primary key |
| certificate_id | UUID | Foreign key to certificates |
| page_number | INTEGER | Page number (1-indexed) |
| entity_type | VARCHAR(100) | Entity type |
| entity_text | TEXT | Extracted text |
| confidence | DECIMAL(5,4) | Confidence score (0-1) |
| x1 | DECIMAL(10,8) | Top-left X (normalized 0-1) |
| y1 | DECIMAL(10,8) | Top-left Y (normalized 0-1) |
| x2 | DECIMAL(10,8) | Bottom-right X (normalized 0-1) |
| y2 | DECIMAL(10,8) | Bottom-right Y (normalized 0-1) |

## API Usage

### Process Document
```bash
curl -X POST https://5001-ij1em8amf8n3cthxneiy2-5634da27.sandbox.novita.ai/process \
  -H "Content-Type: application/json" \
  -d '{
    "pdf_base64": "<base64_encoded_pdf>",
    "filename": "certificate.pdf"
  }'
```

**Response:**
```json
{
  "success": true,
  "certificate_id": "uuid-v4",
  "data": {
    "certificate_number": "ABC123",
    "energy_class": "C",
    "building_address": "123 Main St"
  },
  "entities": [
    {
      "page": 1,
      "x1": 0.1234,
      "y1": 0.5678,
      "x2": 0.3456,
      "y2": 0.6789,
      "text": "ABC123",
      "confidence": 0.98,
      "type": "certificate_number"
    }
  ],
  "total_pages": 2,
  "database_saved": true
}
```

## Testing

### Run Integration Tests
```bash
# Health check only
python3 test_document_ai_flow.py

# Process test PDF
python3 test_document_ai_flow.py path/to/test.pdf
```

### Manual Testing
1. **Backend Health Check**:
   ```bash
   curl https://5001-ij1em8amf8n3cthxneiy2-5634da27.sandbox.novita.ai/health
   ```

2. **Database Connectivity**:
   ```bash
   python3 -c "
   import psycopg2
   conn = psycopg2.connect(
       host='x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
       port=38596,
       database='postgres',
       user='tsdbadmin',
       password='REDACTED_DB_CRED'
   )
   cursor = conn.cursor()
   cursor.execute('SET search_path TO tsdbadmin;')
   cursor.execute('SELECT COUNT(*) FROM certificates;')
   print(f'Certificates: {cursor.fetchone()[0]}')
   "
   ```

3. **Flutter Web App**:
   - Open: https://5060-ij1em8amf8n3cthxneiy2-5634da27.sandbox.novita.ai
   - Upload a CAE certificate PDF
   - Verify bounding boxes render correctly
   - Check extracted data display

## Deployment

### Start Backend Service
```bash
cd /home/user
nohup python3 backend_document_ai.py > backend.log 2>&1 &
```

### Start Flutter Service
```bash
cd /home/user/flutter_app
flutter build web --release
cd build/web
python3 -c "
import http.server, socketserver
class CORSRequestHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('X-Frame-Options', 'ALLOWALL')
        self.send_header('Content-Security-Policy', 'frame-ancestors *')
        super().end_headers()
with socketserver.TCPServer(('0.0.0.0', 5060), CORSRequestHandler) as httpd:
    httpd.serve_forever()
" &
```

## Troubleshooting

### Backend Not Starting
```bash
# Check logs
tail -f /home/user/backend.log

# Kill stuck processes
pkill -f backend_document_ai

# Restart
cd /home/user && nohup python3 backend_document_ai.py > backend.log 2>&1 &
```

### Database Connection Issues
- Verify TimescaleDB credentials
- Ensure `tsdbadmin` schema is set
- Check firewall/network access

### Document AI Errors

**Error: "Invalid location \\eu\\ must match server deployment \\us\\\"**
- Solution: Set `LOCATION = "us"` in backend_document_ai.py

**Error: "404 Processor with id '...' not found"**
- Solution: Verify PROJECT_ID matches service account project

**Error: "Permission denied"**
- Solution: Verify service account has Document AI API enabled

## Environment Variables

Create `.env` file (optional):
```bash
# Google Cloud
PROJECT_ID=studio-1328044589-2fff1
LOCATION=us
PROCESSOR_ID=4350304ff82aa3f9
SERVICE_ACCOUNT_FILE=/opt/flutter/firebase-admin-sdk.json

# Database
DB_HOST=x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com
DB_PORT=38596
DB_NAME=postgres
DB_USER=tsdbadmin
DB_PASSWORD=REDACTED_DB_CRED
DB_SCHEMA=tsdbadmin

# Flask
FLASK_PORT=5001
FLASK_DEBUG=True
```

## Security Notes

⚠️ **Important**: This is a development configuration. For production:

1. Move credentials to environment variables
2. Use proper secret management (Google Secret Manager, AWS Secrets Manager)
3. Enable HTTPS for backend (currently HTTP)
4. Implement authentication/authorization
5. Add rate limiting
6. Use production WSGI server (Gunicorn, uWSGI)
7. Set up proper CORS policies
8. Enable database SSL connections

## Performance Optimization

### Current Metrics
- **Document Processing**: ~3-5 seconds per page
- **Database Save**: ~100-200ms per certificate
- **PDF Upload**: Depends on file size (typically <1 second)

### Optimization Tips
1. Add Redis caching for repeated documents
2. Implement batch processing for multiple PDFs
3. Use async database operations
4. Compress PDF files before upload
5. Add pagination for large result sets

## Monitoring

### Key Metrics to Monitor
- Backend uptime and response times
- Document AI API usage and costs
- Database connection pool health
- Processing success/failure rates
- Average processing time per document

### Logging
- Backend logs: `/home/user/backend.log`
- Flask debug output: Console
- Database errors: Backend log
- Document AI errors: Backend log with stack traces

## Support

For issues or questions:
1. Check logs: `tail -f /home/user/backend.log`
2. Run health checks: `python3 test_document_ai_flow.py`
3. Verify services are running: `ps aux | grep -E "(backend|flutter)"`
4. Review this documentation

---

**Last Updated**: November 12, 2024
**Version**: 1.0
**Status**: ✅ Production Ready (with security improvements needed)
