import 'package:flutter/material.dart';
import 'package:grecert_cae_processor/services/document_ai_service.dart';
import 'package:flutter/foundation.dart';

class ResultsTableScreen extends StatefulWidget {
  const ResultsTableScreen({super.key});

  @override
  State<ResultsTableScreen> createState() => _ResultsTableScreenState();
}

class _ResultsTableScreenState extends State<ResultsTableScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _loadDataFromDatabase();
  }

  Future<void> _loadDataFromDatabase() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (kDebugMode) {
        debugPrint('🔍 Loading data from database...');
      }

      final result = await DocumentAIService.queryLatestDocument();

      if (result['success'] == true) {
        final dbData = result['data'] as Map<String, dynamic>;
        final extractedData = dbData['extracted_data'] as Map<String, dynamic>;

        setState(() {
          _data = extractedData;
          _isLoading = false;
        });

        if (kDebugMode) {
          debugPrint('✅ Data loaded successfully');
          debugPrint('   Fields: ${extractedData.keys.length}');
          debugPrint('   Available keys: ${extractedData.keys.toList()}');
          debugPrint('   Sample data: ${extractedData.entries.take(5).map((e) => '${e.key}: ${e.value}').join(', ')}');
        }
      } else {
        throw Exception(result['error'] ?? 'Failed to load data');
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });

      if (kDebugMode) {
        debugPrint('❌ Error loading data: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Extracted Data - DGT Transport Certificate'),
        backgroundColor: Colors.blue[700],
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDataFromDatabase,
            tooltip: 'Reload data',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Loading data from database...',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.red[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error Loading Data',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _loadDataFromDatabase,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _data.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.info_outline,
                              size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'No extracted data available',
                            style: TextStyle(
                                fontSize: 18, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    )
                  : _buildDataTable(),
    );
  }

  Widget _buildDataTable() {
    // Check if we have detailed extraction data
    final hasDetailedData = _data.keys.any((key) => 
      key != 'generic_entities' && _data[key] != null && _data[key].toString().isNotEmpty
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Debug info card
          if (kDebugMode)
            Card(
              color: Colors.grey[100],
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🔍 Debug Info',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text('Available fields: ${_data.keys.length}'),
                    Text('Keys: ${_data.keys.join(', ')}'),
                    const SizedBox(height: 8),
                    Text(
                      hasDetailedData 
                        ? '✅ Detailed extraction data available' 
                        : '⚠️ No detailed extraction - only generic_entities found',
                      style: TextStyle(
                        color: hasDetailedData ? Colors.green : Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          
          if (!hasDetailedData)
            Card(
              color: Colors.orange[50],
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber, color: Colors.orange[700], size: 40),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No Structured Data Available',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.orange[900],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'The Document AI processor did not extract detailed fields from this document. '
                            'This may be because:\n'
                            '• The document format is not recognized\n'
                            '• The processor schema is not configured\n'
                            '• The document was processed before schema setup\n\n'
                            'Please re-upload the document to extract structured data.',
                            style: TextStyle(color: Colors.orange[800]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          
          const SizedBox(height: 24),
          
          // Core Identification Fields
          _buildSection(
            '🔵 Core Identification Fields',
            Colors.blue,
            [
              _buildDataRow('Matrícula', _data['matricula']),
              _buildDataRow('Marca', _data['marca']),
              _buildDataRow('Modelo', _data['modelo']),
              _buildDataRow('Bastidor', _data['bastidor']),
              _buildDataRow('Tipo Vehículo', _data['tipo_vehiculo']),
              _buildDataRow('Servicio', _data['servicio']),
              _buildDataRow('Renting', _data['renting']),
              _buildDataRow(
                  'Etiqueta Medioambiental', _data['etiqueta_medioambiental']),
              _buildDataRow('Fecha Matriculación', _data['fecha_matriculacion']),
              _buildDataRow('Fecha Primera Matriculación',
                  _data['fecha_primera_matriculacion']),
              _buildDataRow('Domicilio Vehículo', _data['domicilio_vehiculo']),
            ],
          ),

          const SizedBox(height: 32),

          // Titularity (Ownership)
          _buildSection(
            '🟦 Titularity (Ownership)',
            Colors.lightBlue,
            [
              _buildDataRow('Titular Actual', _data['titular_actual']),
              _buildDataRow(
                  'Titular Cotitulares', _data['titular_cotitulares']),
              if (_data['historial_titulares'] != null)
                _buildArrayTable(
                  'Historial Titulares',
                  _data['historial_titulares'],
                  ['fecha_inicio', 'fecha_fin', 'tipo'],
                ),
            ],
          ),

          const SizedBox(height: 32),

          // ITV Inspection Records
          _buildSection(
            '🟨 ITV Inspection Records',
            Colors.amber,
            [
              if (_data['historial_itv'] != null)
                _buildArrayTable(
                  'Historial ITV',
                  _data['historial_itv'],
                  [
                    'fecha_itv',
                    'fecha_caducidad',
                    'estacion',
                    'resultado',
                    'kilometros',
                    'defectos',
                    'gravedad'
                  ],
                ),
            ],
          ),

          const SizedBox(height: 32),

          // Odometer History
          _buildSection(
            '🟥 Odometer History',
            Colors.red,
            [
              if (_data['historial_cuentakilometros'] != null)
                _buildArrayTable(
                  'Historial Cuentakilómetros',
                  _data['historial_cuentakilometros'],
                  ['fecha_lectura', 'lectura_km', 'responsable_lectura'],
                ),
            ],
          ),

          const SizedBox(height: 32),

          // Technical and Environmental Information
          _buildSection(
            '🟧 Technical and Environmental Information',
            Colors.orange,
            [
              _buildDataRow('Cilindrada', _data['cilindrada']),
              _buildDataRow('Combustible', _data['combustible']),
              _buildDataRow('Nivel Emisiones', _data['nivel_emisiones']),
              _buildDataRow('Tipo Alimentación', _data['tipo_alimentacion']),
              _buildDataRow('Consumo Wh/km', _data['consumo_wh_km']),
              _buildDataRow('Autonomía km', _data['autonomia_km']),
              _buildDataRow('Categoría Vehículo Eléctrico',
                  _data['categoria_vehiculo_electrico']),
            ],
          ),

          const SizedBox(height: 32),

          // Report Metadata
          _buildSection(
            '🟪 Report Metadata',
            Colors.purple,
            [
              _buildDataRow('Fecha Informe', _data['fecha_informe']),
              _buildDataRow('Solicitante', _data['solicitante']),
              _buildDataRow('Tasa', _data['tasa']),
              _buildDataRow('Código Seguro Verificación',
                  _data['codigo_seguro_verificacion']),
              _buildDataRow('Canal', _data['canal']),
              _buildDataRow('NIF Interesado', _data['nif_interesado']),
            ],
          ),

          const SizedBox(height: 32),

          // Optional Internal Columns
          _buildSection(
            '🟫 Optional Internal Columns',
            Colors.brown,
            [
              _buildDataRow('Comentarios', _data['comentarios']),
              _buildDataRow('Bajas', _data['bajas']),
              _buildDataRow('Hash PDF', _data['hash_pdf']),
              _buildDataRow('Fuente PDF', _data['fuente_pdf']),
              _buildDataRow('Parsed At', _data['parsed_at']),
              _buildDataRow('Batch ID', _data['batch_id']),
            ],
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSection(String title, Color color, List<Widget> children) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 24,
                  color: color,
                  margin: const EdgeInsets.only(right: 12),
                ),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildDataRow(String label, dynamic value) {
    // Always show the row, even if value is null
    final displayValue = value?.toString() ?? 'N/A';
    final textColor = value == null ? Colors.grey[400] : Colors.grey[800];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 250,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              displayValue,
              style: TextStyle(
                fontSize: 14,
                color: textColor,
                fontStyle: value == null ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArrayTable(String title, dynamic arrayData, List<String> columns) {
    if (arrayData == null) return const SizedBox.shrink();

    List items = [];
    if (arrayData is List) {
      items = arrayData;
    } else if (arrayData is Map) {
      items = [arrayData];
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            decoration: TextDecoration.underline,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey[300]!),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(Colors.grey[100]),
              columns: columns.map((col) {
                return DataColumn(
                  label: Text(
                    col.toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                );
              }).toList(),
              rows: items.map((item) {
                return DataRow(
                  cells: columns.map((col) {
                    final value = item is Map ? item[col] : '';
                    return DataCell(
                      Text(
                        value?.toString() ?? 'N/A',
                        style: const TextStyle(fontSize: 12),
                      ),
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
