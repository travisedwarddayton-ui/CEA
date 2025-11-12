import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:grecert_cae_processor/providers/document_provider.dart';

class ResultsTableScreen extends StatefulWidget {
  const ResultsTableScreen({super.key});

  @override
  State<ResultsTableScreen> createState() => _ResultsTableScreenState();
}

class _ResultsTableScreenState extends State<ResultsTableScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Extracted Data - DGT Transport Certificate'),
        backgroundColor: Colors.blue[700],
      ),
      body: Consumer<DocumentProvider>(
        builder: (context, provider, child) {
          final data = provider.currentDocument?.extractedData ?? {};

          if (data.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No extracted data available',
                    style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Core Identification Fields
                _buildSection(
                  '🔵 Core Identification Fields',
                  Colors.blue,
                  [
                    _buildDataRow('Matrícula', data['matricula']),
                    _buildDataRow('Marca', data['marca']),
                    _buildDataRow('Modelo', data['modelo']),
                    _buildDataRow('Bastidor', data['bastidor']),
                    _buildDataRow('Tipo Vehículo', data['tipo_vehiculo']),
                    _buildDataRow('Servicio', data['servicio']),
                    _buildDataRow('Renting', data['renting']),
                    _buildDataRow('Etiqueta Medioambiental', data['etiqueta_medioambiental']),
                    _buildDataRow('Fecha Matriculación', data['fecha_matriculacion']),
                    _buildDataRow('Fecha Primera Matriculación', data['fecha_primera_matriculacion']),
                    _buildDataRow('Domicilio Vehículo', data['domicilio_vehiculo']),
                  ],
                ),

                const SizedBox(height: 32),

                // Titularity (Ownership)
                _buildSection(
                  '🟦 Titularity (Ownership)',
                  Colors.lightBlue,
                  [
                    _buildDataRow('Titular Actual', data['titular_actual']),
                    _buildDataRow('Titular Cotitulares', data['titular_cotitulares']),
                    if (data['historial_titulares'] != null)
                      _buildArrayTable(
                        'Historial Titulares',
                        data['historial_titulares'],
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
                    if (data['historial_itv'] != null)
                      _buildArrayTable(
                        'Historial ITV',
                        data['historial_itv'],
                        ['fecha_itv', 'fecha_caducidad', 'estacion', 'resultado', 'kilometros', 'defectos', 'gravedad'],
                      ),
                  ],
                ),

                const SizedBox(height: 32),

                // Odometer History
                _buildSection(
                  '🟥 Odometer History',
                  Colors.red,
                  [
                    if (data['historial_cuentakilometros'] != null)
                      _buildArrayTable(
                        'Historial Cuentakilómetros',
                        data['historial_cuentakilometros'],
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
                    _buildDataRow('Cilindrada', data['cilindrada']),
                    _buildDataRow('Combustible', data['combustible']),
                    _buildDataRow('Nivel Emisiones', data['nivel_emisiones']),
                    _buildDataRow('Tipo Alimentación', data['tipo_alimentacion']),
                    _buildDataRow('Consumo Wh/km', data['consumo_wh_km']),
                    _buildDataRow('Autonomía km', data['autonomia_km']),
                    _buildDataRow('Categoría Vehículo Eléctrico', data['categoria_vehiculo_electrico']),
                  ],
                ),

                const SizedBox(height: 32),

                // Report Metadata
                _buildSection(
                  '🟪 Report Metadata',
                  Colors.purple,
                  [
                    _buildDataRow('Fecha Informe', data['fecha_informe']),
                    _buildDataRow('Solicitante', data['solicitante']),
                    _buildDataRow('Tasa', data['tasa']),
                    _buildDataRow('Código Seguro Verificación', data['codigo_seguro_verificacion']),
                    _buildDataRow('Canal', data['canal']),
                    _buildDataRow('NIF Interesado', data['nif_interesado']),
                  ],
                ),

                const SizedBox(height: 32),

                // Optional Internal Columns
                _buildSection(
                  '🟫 Optional Internal Columns',
                  Colors.brown,
                  [
                    _buildDataRow('Comentarios', data['comentarios']),
                    _buildDataRow('Bajas', data['bajas']),
                    _buildDataRow('Hash PDF', data['hash_pdf']),
                    _buildDataRow('Fuente PDF', data['fuente_pdf']),
                    _buildDataRow('Parsed At', data['parsed_at']),
                    _buildDataRow('Batch ID', data['batch_id']),
                  ],
                ),

                const SizedBox(height: 40),
              ],
            ),
          );
        },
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
    if (value == null) return const SizedBox.shrink();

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
              value.toString(),
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[800],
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
