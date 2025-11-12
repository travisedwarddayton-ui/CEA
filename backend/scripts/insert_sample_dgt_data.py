#!/usr/bin/env python3
"""
Insert sample DGT Transport Certificate data into the database
This allows testing the results table display with realistic data
"""
import psycopg2
import json
import uuid
from datetime import datetime

# Database configuration
DB_CONFIG = {
    'host': 'x7un87aw1e.lkb3b7qxlu.tsdb.cloud.timescale.com',
    'port': 38596,
    'database': 'tsdb',
    'user': 'tsdbadmin',
    'password': 'bgmzbsijh0kgstuf'
}

def insert_sample_data():
    """Insert sample DGT transport certificate data"""
    
    # Sample extracted data with all fields
    sample_extracted_data = {
        # Core Identification Fields
        "matricula": "9898HNN",
        "marca": "VOLKSWAGEN",
        "modelo": "GOLF 1.6 TDI BLUEMOTION",
        "bastidor": "WVWZZZ1KZBW123456",
        "tipo_vehiculo": "TURISMO",
        "servicio": "PARTICULAR",
        "renting": "NO",
        "etiqueta_medioambiental": "ECO",
        "fecha_matriculacion": "15/03/2019",
        "fecha_primera_matriculacion": "15/03/2019",
        "domicilio_vehiculo": "MADRID, MADRID",
        
        # Titularity (Ownership)
        "titular_actual": "JUAN GARCIA LOPEZ",
        "titular_cotitulares": "N/A",
        "historial_titulares": [
            {
                "fecha_inicio": "15/03/2019",
                "fecha_fin": "20/06/2021",
                "tipo": "persona física"
            },
            {
                "fecha_inicio": "21/06/2021",
                "fecha_fin": "ACTUAL",
                "tipo": "persona física"
            }
        ],
        
        # ITV Inspection Records
        "historial_itv": [
            {
                "fecha_itv": "12/04/2023",
                "fecha_caducidad": "12/04/2025",
                "estacion": "ITV MADRID SUR - GETAFE",
                "resultado": "FAVORABLE",
                "kilometros": "125430",
                "defectos": ["NINGUNO"],
                "gravedad": "N/A"
            },
            {
                "fecha_itv": "18/03/2021",
                "fecha_caducidad": "18/03/2023",
                "estacion": "ITV MADRID SUR - GETAFE",
                "resultado": "FAVORABLE",
                "kilometros": "87250",
                "defectos": ["LUCES POSICION DELANTERAS DESGASTADAS"],
                "gravedad": "LEVE"
            }
        ],
        
        # Odometer History
        "historial_cuentakilometros": [
            {
                "fecha_lectura": "12/04/2023",
                "lectura_km": "125430",
                "responsable_lectura": "ITV MADRID SUR"
            },
            {
                "fecha_lectura": "18/03/2021",
                "lectura_km": "87250",
                "responsable_lectura": "ITV MADRID SUR"
            },
            {
                "fecha_lectura": "15/03/2019",
                "lectura_km": "0",
                "responsable_lectura": "MATRICULACIÓN"
            }
        ],
        
        # Technical and Environmental Information
        "cilindrada": "1598 cm³",
        "combustible": "GASÓLEO",
        "nivel_emisiones": "EURO 6",
        "tipo_alimentacion": "INYECCIÓN DIRECTA",
        "consumo_wh_km": "N/A",
        "autonomia_km": "N/A",
        "categoria_vehiculo_electrico": "N/A",
        
        # Report Metadata
        "fecha_informe": "15/11/2024",
        "solicitante": "JUAN GARCIA LOPEZ",
        "tasa": "8.66 EUR",
        "codigo_seguro_verificacion": "FKMD-X7Y9-2B4P-QR8T",
        "canal": "ONLINE - SEDE ELECTRÓNICA",
        "nif_interesado": "12345678A",
        
        # Optional Internal Columns
        "comentarios": "Vehículo en buen estado general",
        "bajas": None,
        "hash_pdf": "a7f9b2c4d8e1f3a6b9c2d5e8f1a4b7c0",
        "fuente_pdf": "DGT ONLINE",
        "parsed_at": datetime.now().isoformat(),
        "batch_id": "BATCH_2024_11_15_001"
    }
    
    # Create complete raw response structure (simulating Document AI response)
    raw_response = {
        'document_ai_response': {
            'document': {
                'text': 'INFORME DE VEHÍCULO TRA020...',
                'pages': [{'pageNumber': 1}]
            }
        },
        'processing_metadata': {
            'certificate_id': str(uuid.uuid4()),
            'filename': '9898HNN.pdf',
            'file_size': 245678,
            'total_pages': 2,
            'total_entities': 45,
            'processed_at': datetime.now().isoformat()
        },
        'extracted_data': sample_extracted_data,
        'entities_with_boxes': [],
        'all_bounding_boxes': []
    }
    
    try:
        # Connect to database
        print("🔌 Connecting to database...")
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        cursor.execute("SET search_path TO raw;")
        
        # Generate certificate ID
        certificate_id = str(uuid.uuid4())
        matricula = sample_extracted_data['matricula']
        filename = f"{matricula}.pdf"
        
        print(f"📝 Inserting sample data...")
        print(f"   Certificate ID: {certificate_id}")
        print(f"   Matricula: {matricula}")
        print(f"   Filename: {filename}")
        
        # Insert into raw_transport_tra020
        cursor.execute("""
            INSERT INTO raw_transport_tra020 (
                id, matricula, file_name, data, created_at
            ) VALUES (%s, %s, %s, %s, %s)
        """, (
            certificate_id,
            matricula,
            filename,
            json.dumps(raw_response),
            datetime.now()
        ))
        
        conn.commit()
        cursor.close()
        conn.close()
        
        print("✅ Sample data inserted successfully!")
        print()
        print("📊 Summary of inserted data:")
        print(f"   • Core fields: 11")
        print(f"   • Ownership records: {len(sample_extracted_data['historial_titulares'])}")
        print(f"   • ITV inspections: {len(sample_extracted_data['historial_itv'])}")
        print(f"   • Odometer readings: {len(sample_extracted_data['historial_cuentakilometros'])}")
        print(f"   • Technical fields: 7")
        print(f"   • Metadata fields: 6")
        print()
        print("🔗 Now refresh the Flutter app and click 'Next' to see the populated table!")
        
        return True
        
    except Exception as e:
        print(f"❌ Error inserting sample data: {e}")
        import traceback
        traceback.print_exc()
        return False

if __name__ == '__main__':
    print("=" * 80)
    print("🚀 DGT Transport Certificate Sample Data Insertion")
    print("=" * 80)
    print()
    
    insert_sample_data()
