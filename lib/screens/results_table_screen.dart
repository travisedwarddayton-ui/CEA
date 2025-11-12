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
        title: const Text('DGT Transport Certificate - Database View'),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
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
              : _buildDatabaseTable(),
    );
  }

  Widget _buildDatabaseTable() {
    // Required columns in order
    final columns = [
      'batch_id',
      'fuente_pdf',
      'hash_pdf',
      'matricula',
      'marca',
      'modelo',
      'bastidor',
      'tipo_vehiculo',
      'servicio',
      'renting',
      'domicilio_vehiculo',
      'etiqueta_medioambiental',
      'fecha_matriculacion',
      'fecha_primera_matriculacion',
      'titular_actual',
      'titular_cotitulares',
      'historial_titulares',
      'historial_itv',
      'historial_cuentakilometros',
      'informacion_tecnica',
      'fecha_informe',
      'solicitante',
      'tasa',
      'codigo_seguro_verificacion',
      'canal',
      'nif_interesado',
      'comentarios',
      'bajas',
    ];

    // Build technical information from individual fields
    final informacionTecnica = _buildTechnicalInfo();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Table header
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: Colors.blue[800],
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Row(
              children: [
                Icon(Icons.table_chart, color: Colors.white, size: 24),
                const SizedBox(width: 12),
                const Text(
                  'raw.raw_transport_tra020 - Latest Record',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          // Table body
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 40,
                headingRowColor: WidgetStateProperty.all(Colors.grey[100]),
                headingRowHeight: 56,
                dataRowMinHeight: 48,
                dataRowMaxHeight: 120,
                border: TableBorder.all(color: Colors.grey[300]!, width: 1),
                columns: const [
                  DataColumn(
                    label: Text(
                      'COLUMN NAME',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'VALUE',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                rows: columns.map((column) {
                  dynamic value;
                  
                  // Special handling for informacion_tecnica
                  if (column == 'informacion_tecnica') {
                    value = informacionTecnica;
                  } else {
                    value = _data[column];
                  }

                  // Format value for display
                  String displayValue;
                  Color valueColor;

                  if (value == null) {
                    displayValue = 'N/A';
                    valueColor = Colors.grey;
                  } else if (value is List) {
                    displayValue = 'Array (${value.length} items)';
                    valueColor = Colors.blue[700]!;
                  } else if (value is Map) {
                    displayValue = 'Object (${value.keys.length} fields)';
                    valueColor = Colors.purple[700]!;
                  } else {
                    displayValue = value.toString();
                    valueColor = Colors.black87;
                  }

                  return DataRow(
                    cells: [
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            column,
                            style: TextStyle(
                              fontFamily: 'Courier',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue[900],
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        Container(
                          constraints: const BoxConstraints(maxWidth: 600),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: value is List || value is Map
                              ? ElevatedButton.icon(
                                  icon: const Icon(Icons.visibility, size: 16),
                                  label: Text(displayValue),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  onPressed: () {
                                    _showDetailedData(context, column, value);
                                  },
                                )
                              : SelectableText(
                                  displayValue,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: valueColor,
                                    fontStyle: value == null
                                        ? FontStyle.italic
                                        : FontStyle.normal,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 32),

          // Legend
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ℹ️ Legend',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        color: Colors.blue[700],
                      ),
                      const SizedBox(width: 8),
                      const Text('Array (List) - Click to view items'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        color: Colors.purple[700],
                      ),
                      const SizedBox(width: 8),
                      const Text('Object (Map) - Click to view fields'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 8),
                      const Text('N/A - No data available'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _buildTechnicalInfo() {
    final parts = <String>[];
    
    if (_data['cilindrada'] != null) parts.add('Cilindrada: ${_data['cilindrada']}');
    if (_data['combustible'] != null) parts.add('Combustible: ${_data['combustible']}');
    if (_data['nivel_emisiones'] != null) parts.add('Nivel Emisiones: ${_data['nivel_emisiones']}');
    if (_data['tipo_alimentacion'] != null) parts.add('Tipo Alimentación: ${_data['tipo_alimentacion']}');
    if (_data['consumo_wh_km'] != null && _data['consumo_wh_km'] != 'N/A') {
      parts.add('Consumo Wh/km: ${_data['consumo_wh_km']}');
    }
    if (_data['autonomia_km'] != null && _data['autonomia_km'] != 'N/A') {
      parts.add('Autonomía km: ${_data['autonomia_km']}');
    }
    if (_data['categoria_vehiculo_electrico'] != null && _data['categoria_vehiculo_electrico'] != 'N/A') {
      parts.add('Categoría VE: ${_data['categoria_vehiculo_electrico']}');
    }
    
    return parts.isEmpty ? 'N/A' : parts.join(', ');
  }

  void _showDetailedData(BuildContext context, String columnName, dynamic data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          columnName,
          style: const TextStyle(fontFamily: 'Courier', fontWeight: FontWeight.bold),
        ),
        content: Container(
          width: double.maxFinite,
          constraints: const BoxConstraints(maxHeight: 500),
          child: SingleChildScrollView(
            child: data is List
                ? _buildListView(data)
                : data is Map
                    ? _buildMapView(data)
                    : SelectableText(data.toString()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildListView(List list) {
    if (list.isEmpty) {
      return const Text('Empty array');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Array with ${list.length} items:',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        ...list.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Item ${index + 1}:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (item is Map)
                    ...item.entries.map((e) => Padding(
                          padding: const EdgeInsets.only(left: 16, top: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 150,
                                child: Text(
                                  '${e.key}:',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                              Expanded(
                                child: SelectableText(
                                  e.value is List
                                      ? (e.value as List).join(', ')
                                      : e.value.toString(),
                                ),
                              ),
                            ],
                          ),
                        ))
                  else
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: SelectableText(item.toString()),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMapView(Map map) {
    if (map.isEmpty) {
      return const Text('Empty object');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: map.entries.map((entry) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 150,
                child: Text(
                  '${entry.key}:',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: SelectableText(entry.value.toString()),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
