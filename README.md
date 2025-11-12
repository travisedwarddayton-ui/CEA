# GRE Cert - CAE Processor

European Energy Certificate (CAE) Processing System with Google Document AI integration.

## 🎯 Overview

This Flutter web application processes Portuguese CAE (Certificado de Aptidão Energética) certificates using Google Cloud Document AI for intelligent data extraction and PostgreSQL for storage.

## ✨ Features

- **PDF Upload & Processing** - Upload CAE certificates in PDF format
- **Google Document AI Integration** - Automatic entity extraction with confidence scores
- **Real-time Bounding Boxes** - Visual overlay showing detected fields on PDF
- **PostgreSQL Storage** - Complete database schema for certificate management
- **Responsive UI** - Material Design 3 with mobile-first approach
- **Backend Proxy** - Python Flask service for Document AI authentication

## 🏗️ Architecture

```
Flutter Web App (Port 5060)
     ↓ HTTP POST (PDF as base64)
Python Flask Backend (Port 5001)
     ↓ gRPC with OAuth2
Google Document AI API
     ↓ Entities + Bounding Boxes
PostgreSQL Database (TimescaleDB)
```

## 🛠️ Tech Stack

### Frontend
- **Flutter**: 3.35.4
- **Dart**: 3.9.2
- **PDF.js**: 3.11.174
- **State Management**: Provider 6.1.5+1

### Backend
- **Python**: 3.12
- **Flask**: Latest
- **Google Cloud Document AI**: Latest
- **PostgreSQL**: 17.6 (TimescaleDB)

### Key Dependencies
```yaml
dependencies:
  provider: 6.1.5+1
  http: 1.5.0
  file_picker: ^8.0.0
  js: ^0.7.1
  postgres: ^3.0.0
  shared_preferences: 2.5.3
  uuid: ^4.0.0
```

## 📊 Database Schema

### Tables

#### 1. **certificates** - Main CAE data storage
```sql
- id (UUID, PK)
- file_name, file_size, file_path
- status (uploaded, processing, completed, error)
- certificate_number
- issue_date, valid_until
- building_address, building_type
- energy_class (A-G)
- energy_rating, co2_emissions
- inspector_name, inspector_id
- confidence_score, processing_time_ms
- timestamps (uploaded_at, processed_at, created_at, updated_at)
```

#### 2. **entities** - Extracted fields with coordinates
```sql
- id (SERIAL, PK)
- certificate_id (FK)
- page_number
- entity_type, entity_text
- confidence
- x1, y1, x2, y2 (normalized bounding box coordinates)
```

#### 3. **processing_history** - Processing logs
```sql
- certificate_id (FK)
- status, message, processing_stage
- started_at, completed_at, duration_ms
- error_details
```

#### 4. **validation_results** - Field validation
```sql
- certificate_id (FK)
- field_name, field_value
- is_valid, validation_rule
- error_message, validated_at
```

## 🚀 Getting Started

### Prerequisites
```bash
# Flutter SDK 3.35.4
flutter --version

# Python 3.12+
python3 --version

# PostgreSQL (TimescaleDB recommended)
psql --version
```

### Installation

1. **Clone the repository**
```bash
git clone https://github.com/travisedwarddayton-ui/CEA.git
cd CEA
```

2. **Install Flutter dependencies**
```bash
flutter pub get
```

3. **Install Python dependencies**
```bash
pip install flask flask-cors google-cloud-documentai psycopg2-binary
```

4. **Configure Google Cloud credentials**
```bash
# Place your service account JSON file at:
# /opt/flutter/firebase-admin-sdk.json
```

5. **Create database schema**
```bash
python3 backend/scripts/create_schema_final.py
```

### Running the Application

#### Start Backend Service (Port 5001)
```bash
python3 backend/backend_document_ai.py
```

#### Build and Serve Flutter Web (Port 5060)
```bash
# Build
flutter build web --release

# Serve
cd build/web
python3 -m http.server 5060
```

#### Access the Application
Open your browser: `http://localhost:5060`

## 🔧 Configuration

### Google Document AI
Update processor details in `backend/backend_document_ai.py`:
```python
PROJECT_ID = "your-project-id"
LOCATION = "eu"
PROCESSOR_ID = "your-processor-id"
SERVICE_ACCOUNT_FILE = "/path/to/service-account.json"
```

### PostgreSQL Database
Update connection details in `backend/scripts/create_schema_final.py`:
```python
DB_CONFIG = {
    'host': 'your-host',
    'port': 38596,
    'database': 'postgres',
    'user': 'your-user',
    'password': 'your-password'
}
```

### Flutter Backend URL
Update backend URL in `lib/services/document_ai_service.dart`:
```dart
static const String backendUrl = 'http://localhost:5001/process';
```

## 📝 API Endpoints

### Backend Service

#### Health Check
```
GET /health
Response: {"status": "healthy", "service": "Document AI Backend"}
```

#### Process Document
```
POST /process
Body: {"pdf_base64": "base64_encoded_pdf"}
Response: {
  "success": true,
  "data": {...extracted_fields...},
  "entities": [{page, x1, y1, x2, y2, text, confidence, type}, ...],
  "total_pages": 5
}
```

## 🎨 Project Structure

```
lib/
├── main.dart                      # App entry point
├── models/
│   └── cae_document.dart         # Data models
├── providers/
│   └── document_provider.dart    # State management
├── screens/
│   ├── home_screen.dart          # Upload interface
│   └── document_viewer_screen.dart # PDF viewer + results
├── services/
│   └── document_ai_service.dart  # Backend API client
└── widgets/
    └── pdf_viewer.dart           # PDF.js integration

backend/
├── backend_document_ai.py        # Flask proxy service
└── scripts/
    ├── create_schema_final.py    # Database setup
    └── check_db_schema.py        # Schema validation

web/
├── index.html                    # HTML with PDF.js
├── pdfjs_helper.js              # Bounding box renderer
└── manifest.json                 # PWA config
```

## 🔍 Key Features Explained

### PDF.js Integration
- Renders PDF in browser canvas
- Draws bounding boxes on overlay canvas
- Color-coded by confidence: Green (>90%), Orange (70-90%), Red (<70%)

### Document AI Processing
1. Flutter uploads PDF as base64
2. Backend authenticates with service account
3. Document AI extracts entities with coordinates
4. Backend returns normalized bounding boxes (0-1 range)
5. Flutter renders boxes on PDF overlay

### Database Integration
- Certificates stored with extracted data
- Entities linked via foreign key
- Processing history for debugging
- Validation results for quality control

## 🐛 Troubleshooting

### CORS Issues
Ensure backend has CORS enabled:
```python
from flask_cors import CORS
CORS(app)
```

### PDF Rendering Issues
Check browser console for PDF.js errors. Ensure pdfjs_helper.js is loaded.

### Database Connection
Verify PostgreSQL is accessible and credentials are correct:
```bash
python3 backend/scripts/check_db_schema.py
```

### Document AI Errors
- Check service account has Document AI permissions
- Verify processor ID and location
- Ensure billing is enabled on GCP project

## 📄 License

This project is proprietary software for GRE Cert.

## 👥 Contributors

- Travis Edward Dayton

## 🔗 Links

- **Repository**: https://github.com/travisedwarddayton-ui/CEA
- **Google Document AI**: https://cloud.google.com/document-ai
- **Flutter**: https://flutter.dev
- **PostgreSQL**: https://postgresql.org

## 📞 Support

For issues and questions, please open a GitHub issue or contact the development team.

---

**Built with ❤️ using Flutter and Google Cloud AI**

## 🌐 Deployment Notes

### Backend URL Configuration

The Flutter web app needs to communicate with the backend service. Update the backend URL in `lib/services/document_ai_service.dart`:

```dart
// For local development
static const String backendUrl = 'http://localhost:5001/process';

// For production/sandbox deployment
static const String backendUrl = 'https://your-backend-url.com/process';
```

**Important:** The backend must be publicly accessible when deploying the Flutter web app, as browsers cannot access `localhost` from a remote web app.

### Running Both Services

1. **Start Backend** (Port 5001):
   ```bash
   python3 backend/backend_document_ai.py
   ```

2. **Build & Serve Frontend** (Port 5060):
   ```bash
   flutter build web --release
   cd build/web
   python3 -m http.server 5060
   ```

3. **Access Application**:
   - Frontend: http://localhost:5060
   - Backend Health: http://localhost:5001/health

### CORS Configuration

The backend Flask service has CORS enabled by default:
```python
from flask_cors import CORS
CORS(app)  # Allows all origins
```

For production, restrict CORS to specific domains:
```python
CORS(app, resources={r"/*": {"origins": "https://yourdomain.com"}})
```
