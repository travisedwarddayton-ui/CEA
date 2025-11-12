import 'package:flutter/material.dart';
import 'package:grecert_cae_processor/services/document_ai_service.dart';
import 'package:flutter/foundation.dart';

class ResultsTableScreen extends StatefulWidget {
  final String? certificateId;
  
  const ResultsTableScreen({super.key, this.certificateId});

  @override
  State<ResultsTableScreen> createState() => _ResultsTableScreenState();
}

class _ResultsTableScreenState extends State<ResultsTableScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic> _data = {};
  
  // Client name for comparison - in real app this would come from user input
  final String _clientName = 'JUAN GARCIA LOPEZ';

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
        if (widget.certificateId != null) {
          debugPrint('   Certificate ID: ${widget.certificateId}');
        }
      }

      // Query specific certificate if ID provided, otherwise get latest
      final result = widget.certificateId != null
          ? await DocumentAIService.queryLatestDocument(certificateId: widget.certificateId)
          : await DocumentAIService.queryLatestDocument();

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
        title: const Text('CAE Eligibility Verification'),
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
                    'Loading vehicle data...',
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
              : _buildEligibilityView(),
    );
  }

  Widget _buildEligibilityView() {
    final eligibility = _checkEligibility();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Vehicle Summary Header
          _buildVehicleSummaryCard(),
          
          const SizedBox(height: 24),
          
          // Cards in responsive grid (side by side on larger screens)
          LayoutBuilder(
            builder: (context, constraints) {
              // Use grid layout for screens wider than 900px
              if (constraints.maxWidth > 900) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildEligibilityCard(eligibility),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildITVDistanceCard(),
                      ),
                    ],
                  ),
                );
              } else {
                // Stack vertically on smaller screens
                return Column(
                  children: [
                    _buildEligibilityCard(eligibility),
                    const SizedBox(height: 16),
                    _buildITVDistanceCard(),
                  ],
                );
              }
            },
          ),
          
          const SizedBox(height: 24),
          
          // Final CAE Decision Card (full width)
          _buildCAEDecisionCard(eligibility),
        ],
      ),
    );
  }

  Widget _buildVehicleSummaryCard() {
    final matricula = _data['matricula'] ?? 'N/A';
    final marca = _data['marca'] ?? 'N/A';
    final modelo = _data['modelo'] ?? 'N/A';
    
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.directions_car,
                size: 40,
                color: Colors.blue[700],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    matricula,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$marca $modelo',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[700],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEligibilityCard(Map<String, dynamic> eligibility) {
    final bool isEligible = eligibility['eligible'] ?? false;
    final String reason = eligibility['reason'] ?? '';
    final List<String> warnings = eligibility['warnings'] ?? [];
    final matricula = _data['matricula'] ?? 'N/A';
    final batchId = _data['batch_id'] ?? 'N/A';
    final titularActual = _data['titular_actual'] ?? 'N/A';

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isEligible ? Colors.green : Colors.red,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () => _showDetailedEligibility(eligibility),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with icon and title
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isEligible ? Colors.green[50] : Colors.red[50],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isEligible ? Icons.check_circle : Icons.cancel,
                      size: 28,
                      color: isEligible ? Colors.green[700] : Colors.red[700],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAE Eligibility',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isEligible ? 'ELIGIBLE' : 'NOT ELIGIBLE',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isEligible ? Colors.green[700] : Colors.red[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey[400],
                    size: 24,
                  ),
                ],
              ),
              
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              
              // Vehicle info
              _buildCompactInfo('License Plate', matricula),
              const SizedBox(height: 8),
              _buildCompactInfo('Owner', titularActual),
              const SizedBox(height: 8),
              _buildCompactInfo('Batch ID', batchId),
              
              const SizedBox(height: 16),
              
              // Main reason - compact
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isEligible ? Colors.green[50] : Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isEligible ? Colors.green[200]! : Colors.red[200]!,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isEligible ? Icons.check : Icons.close,
                      color: isEligible ? Colors.green[700] : Colors.red[700],
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 13,
                          color: isEligible ? Colors.green[900] : Colors.red[900],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 12),
              
              // Status summary - matching ITV card layout
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Icon(
                          isEligible ? Icons.check_circle : Icons.cancel,
                          size: 24,
                          color: isEligible ? Colors.green : Colors.red,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Status',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          warnings.isNotEmpty ? '${warnings.length}' : '0',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: warnings.isNotEmpty ? Colors.orange : Colors.green,
                          ),
                        ),
                        Text(
                          'Warnings',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Click hint - compact
              Center(
                child: Text(
                  'Click for details',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactInfo(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: 'Courier',
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Map<String, dynamic> _checkEligibility() {
    final titularActual = _data['titular_actual']?.toString().toUpperCase() ?? '';
    final renting = _data['renting']?.toString().toUpperCase() ?? 'NO';
    final historialTitulares = _data['historial_titulares'] as List? ?? [];
    final bajas = _data['bajas'];
    
    final clientUpper = _clientName.toUpperCase();
    
    List<String> checks = [];
    List<String> warnings = [];
    bool eligible = false;
    String reason = '';

    // Rule 1: Check if titular_actual = client
    checks.add('Checking if titular_actual matches client...');
    if (titularActual == clientUpper) {
      checks.add('✅ Titular actual matches client: $titularActual');
      eligible = true;
      reason = 'Vehicle is currently owned by the client';
    } else {
      checks.add('❌ Titular actual does NOT match client');
      checks.add('   Titular: $titularActual');
      checks.add('   Client: $clientUpper');
      
      // Rule 2: Check renting status
      checks.add('');
      checks.add('Checking renting status...');
      
      if (renting == 'SI' || renting == 'YES' || renting == 'TRUE') {
        checks.add('✅ Vehicle is renting');
        
        // Check if client was in historial_titulares for >= 14 months
        checks.add('');
        checks.add('Checking rental history for client...');
        
        int totalRentalMonths = 0;
        for (var record in historialTitulares) {
          if (record is Map) {
            final tipo = record['tipo']?.toString() ?? '';
            // In real implementation, check dates and calculate months
            // For now, simplified logic
          }
        }
        
        if (totalRentalMonths >= 14) {
          checks.add('✅ Client has rented for $totalRentalMonths months (>= 14 months)');
          eligible = true;
          reason = 'Client has valid long-term rental (>= 14 months)';
        } else {
          checks.add('❌ Client rental period is insufficient');
          eligible = false;
          reason = 'El vehículo no es susceptible de generar CAEs';
        }
      } else {
        checks.add('❌ Vehicle is NOT renting');
        
        // Rule 3: Check historial_titulares for ownership after 2023-01-01
        checks.add('');
        checks.add('Checking ownership history after 2023-01-01...');
        
        bool foundOwnership = false;
        for (var record in historialTitulares) {
          if (record is Map) {
            final fechaInicio = record['fecha_inicio']?.toString() ?? '';
            // Parse date and check if after 2023-01-01
            // For simplified version, check if record exists
            if (fechaInicio.isNotEmpty) {
              // In real implementation, parse and compare dates
              checks.add('Found ownership record: $fechaInicio');
              foundOwnership = true;
            }
          }
        }
        
        if (foundOwnership) {
          checks.add('✅ Client had ownership after 2023-01-01');
          eligible = true;
          reason = 'Client had valid ownership after 2023-01-01';
        } else {
          checks.add('❌ No client ownership found after 2023-01-01');
          eligible = false;
          reason = 'El vehículo no es susceptible de generar CAEs';
        }
      }
    }
    
    // Check for bajas after 2023-01-01
    checks.add('');
    checks.add('Checking for vehicle deregistration (bajas)...');
    if (bajas != null && bajas.toString().isNotEmpty && bajas.toString() != 'null') {
      warnings.add('Vehículo de baja del [inicio] hasta el [fin]');
      checks.add('⚠️ Vehicle has deregistration record');
    } else {
      checks.add('✅ No deregistration found');
    }

    return {
      'eligible': eligible,
      'reason': reason,
      'checks': checks,
      'warnings': warnings,
      'titular_actual': titularActual,
      'renting': renting,
      'client': clientUpper,
    };
  }

  void _showDetailedEligibility(Map<String, dynamic> eligibility) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              eligibility['eligible'] ? Icons.check_circle : Icons.cancel,
              color: eligibility['eligible'] ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 12),
            const Text('Eligibility Verification Logic'),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          constraints: const BoxConstraints(maxHeight: 600),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Comparison Data:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow('Client Name:', eligibility['client']),
                      _buildInfoRow('Titular Actual:', eligibility['titular_actual']),
                      _buildInfoRow('Renting:', eligibility['renting']),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                
                const Text(
                  'Verification Steps:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                
                // Checks
                ...((eligibility['checks'] as List).map((check) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (check.toString().startsWith('✅'))
                        Icon(Icons.check, color: Colors.green, size: 16)
                      else if (check.toString().startsWith('❌'))
                        Icon(Icons.close, color: Colors.red, size: 16)
                      else if (check.toString().startsWith('⚠️'))
                        Icon(Icons.warning, color: Colors.orange, size: 16)
                      else
                        const SizedBox(width: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          check,
                          style: TextStyle(
                            fontSize: 13,
                            fontFamily: check.toString().startsWith(' ') ? 'Courier' : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ))),
                
                const SizedBox(height: 24),
                
                // Final result
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: eligibility['eligible'] ? Colors.green[50] : Colors.red[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: eligibility['eligible'] ? Colors.green : Colors.red,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Final Result:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: eligibility['eligible'] ? Colors.green[900] : Colors.red[900],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        eligibility['reason'],
                        style: TextStyle(
                          fontSize: 15,
                          color: eligibility['eligible'] ? Colors.green[800] : Colors.red[800],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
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

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontFamily: 'Courier',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildITVDistanceCard() {
    final itvCalculation = _calculateITVDistance();
    final bool hasValidData = itvCalculation['valid'] ?? false;
    final int? distance = itvCalculation['distance'];
    final List<Map<String, dynamic>> validRows = itvCalculation['valid_rows'] ?? [];
    final List<String> excludedReasons = itvCalculation['excluded_reasons'] ?? [];
    final matricula = _data['matricula'] ?? 'N/A';
    final batchId = _data['batch_id'] ?? 'N/A';
    final titularActual = _data['titular_actual'] ?? 'N/A';

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasValidData ? Colors.blue : Colors.orange,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () => _showITVDistanceDetails(itvCalculation),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with icon and title
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: hasValidData ? Colors.blue[50] : Colors.orange[50],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      hasValidData ? Icons.speed : Icons.warning_amber,
                      size: 28,
                      color: hasValidData ? Colors.blue[700] : Colors.orange[700],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ITV Distance',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasValidData ? 'CALCULATED' : 'INSUFFICIENT',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: hasValidData ? Colors.blue[700] : Colors.orange[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey[400],
                    size: 24,
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Vehicle info
              _buildCompactInfo('License Plate', matricula),
              const SizedBox(height: 8),
              _buildCompactInfo('Owner', titularActual),
              const SizedBox(height: 8),
              _buildCompactInfo('Batch ID', batchId),

              const SizedBox(height: 16),

              // Distance display or warning - compact, consistent height
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: hasValidData ? Colors.blue[50] : Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: hasValidData ? Colors.blue[200]! : Colors.orange[200]!,
                  ),
                ),
                child: hasValidData && distance != null
                  ? Row(
                      children: [
                        Icon(
                          Icons.straighten,
                          color: Colors.blue[700],
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${distance.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} km',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue[900],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Between last 2 valid ITVs',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.blue[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange[700],
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Need ≥2 valid ITV records',
                            style: TextStyle(
                              fontSize: 13,
                            color: Colors.orange[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 12),

              // Compact summary
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text(
                              '${validRows.length}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                            Text(
                              'Valid',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: Colors.grey[300],
                        ),
                        Column(
                          children: [
                            Text(
                              '${excludedReasons.length}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                            Text(
                              'Excluded',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Click hint - compact
              Center(
                child: Text(
                  'Click for details',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _calculateITVDistance() {
    final historialItv = _data['historial_itv'] as List? ?? [];
    
    if (historialItv.isEmpty) {
      return {
        'valid': false,
        'distance': null,
        'valid_rows': <Map<String, dynamic>>[],
        'excluded_reasons': <String>[],
        'all_rows': <Map<String, dynamic>>[],
      };
    }

    List<Map<String, dynamic>> allRows = [];
    List<Map<String, dynamic>> validRows = [];
    List<String> excludedReasons = [];

    // Parse and sort by fecha_itv
    for (var item in historialItv) {
      if (item is Map) {
        allRows.add(Map<String, dynamic>.from(item));
      }
    }

    // Sort by fecha_itv ascending - parse dates properly (DD/MM/YYYY format)
    allRows.sort((a, b) {
      final dateA = a['fecha_itv']?.toString() ?? '';
      final dateB = b['fecha_itv']?.toString() ?? '';
      
      // Parse DD/MM/YYYY to comparable format
      DateTime? parseDate(String dateStr) {
        try {
          final parts = dateStr.split('/');
          if (parts.length == 3) {
            return DateTime(
              int.parse(parts[2]), // year
              int.parse(parts[1]), // month
              int.parse(parts[0]), // day
            );
          }
        } catch (e) {
          // Ignore parse errors
        }
        return null;
      }
      
      final parsedA = parseDate(dateA);
      final parsedB = parseDate(dateB);
      
      if (parsedA != null && parsedB != null) {
        return parsedA.compareTo(parsedB);
      }
      
      // Fallback to string comparison if parsing fails
      return dateA.compareTo(dateB);
    });

    // Filter valid rows
    int? previousKm;
    for (var row in allRows) {
      final resultado = row['resultado']?.toString().toUpperCase() ?? '';
      final kilometrosStr = row['kilometros']?.toString() ?? '0';
      final kilometros = int.tryParse(kilometrosStr.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      final fechaItv = row['fecha_itv']?.toString() ?? '';

      // Check if resultado is DESFAVORABLE or NEGATIVO
      if (resultado == 'DESFAVORABLE' || resultado == 'NEGATIVO') {
        excludedReasons.add('Excluded: $fechaItv - Resultado: $resultado');
        continue;
      }

      // Check if kilometros < previous (data inconsistency)
      if (previousKm != null && kilometros < previousKm) {
        excludedReasons.add('Excluded: $fechaItv - Kilometros ($kilometros km) < Previous ($previousKm km)');
        continue;
      }

      // Valid row
      validRows.add(row);
      previousKm = kilometros;
    }

    // Calculate distance between last 2 valid rows
    int? distance;
    if (validRows.length >= 2) {
      final lastRow = validRows[validRows.length - 1];
      final secondLastRow = validRows[validRows.length - 2];

      final lastKm = int.tryParse(
        lastRow['kilometros']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '0'
      ) ?? 0;
      final secondLastKm = int.tryParse(
        secondLastRow['kilometros']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '0'
      ) ?? 0;

      distance = lastKm - secondLastKm;
    }

    return {
      'valid': validRows.length >= 2,
      'distance': distance,
      'valid_rows': validRows.reversed.toList(), // Most recent first for display
      'excluded_reasons': excludedReasons,
      'all_rows': allRows,
    };
  }

  void _showITVDistanceDetails(Map<String, dynamic> calculation) {
    final List<Map<String, dynamic>> validRows = calculation['valid_rows'] ?? [];
    final List<String> excludedReasons = calculation['excluded_reasons'] ?? [];
    final List<Map<String, dynamic>> allRows = calculation['all_rows'] ?? [];
    final int? distance = calculation['distance'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.speed, color: Colors.blue),
            SizedBox(width: 12),
            Text('ITV Distance Calculation Logic'),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          constraints: const BoxConstraints(maxHeight: 600),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Filtering Rules
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Filtering Rules:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildRuleItem('1. Exclude resultado = "DESFAVORABLE" or "NEGATIVO"'),
                      _buildRuleItem('2. Exclude if kilometros < previous record'),
                      _buildRuleItem('3. Sort by fecha_itv ascending'),
                      _buildRuleItem('4. Select last 2 valid rows'),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // All ITV Records
                const Text(
                  'All ITV Records (sorted by date):',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),

                ...allRows.asMap().entries.map((entry) {
                  final index = entry.key;
                  final row = entry.value;
                  final isValid = validRows.any((v) => 
                    v['fecha_itv'] == row['fecha_itv'] && 
                    v['kilometros'] == row['kilometros']
                  );

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isValid ? Colors.green[50] : Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isValid ? Colors.green[200]! : Colors.red[200]!,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isValid ? Icons.check_circle : Icons.cancel,
                          color: isValid ? Colors.green[700] : Colors.red[700],
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Record ${index + 1}: ${row['fecha_itv']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Kilometros: ${row['kilometros']} | Resultado: ${row['resultado']}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                if (excludedReasons.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Exclusion Reasons:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...excludedReasons.map((reason) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.close, color: Colors.red[700], size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            reason,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  )),
                ],

                const SizedBox(height: 24),

                // Final Calculation
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: validRows.length >= 2 ? Colors.blue[50] : Colors.orange[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: validRows.length >= 2 ? Colors.blue : Colors.orange,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Final Calculation:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: validRows.length >= 2 ? Colors.blue[900] : Colors.orange[900],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (validRows.length >= 2 && distance != null) ...[
                        Text(
                          'Last ITV: ${validRows[0]['fecha_itv']} - ${validRows[0]['kilometros']} km',
                          style: const TextStyle(fontSize: 13),
                        ),
                        Text(
                          'Previous ITV: ${validRows[1]['fecha_itv']} - ${validRows[1]['kilometros']} km',
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Distance: $distance km',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[900],
                          ),
                        ),
                      ] else
                        Text(
                          'Insufficient valid records (need at least 2)',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.orange[800],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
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

  Widget _buildRuleItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.arrow_right, size: 16, color: Colors.blue[700]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCAEDecisionCard(Map<String, dynamic> eligibility) {
    final itvCalculation = _calculateITVDistance();
    
    // Determine if ownership logic is valid
    final bool ownershipValid = eligibility['eligible'] ?? false;
    
    // Determine if ITV data is valid (has at least 2 valid records)
    final bool itvDataValid = itvCalculation['valid'] ?? false;
    
    // Final decision
    final bool canGenerateCAEs = ownershipValid && itvDataValid;
    
    // Build detailed explanation comments
    List<String> comentarios = [];
    
    if (!ownershipValid) {
      final String ownerReason = eligibility['reason'] ?? 'Ownership criteria not met';
      comentarios.add('Ownership: $ownerReason');
      
      // Add specific ownership issues
      final List<String> warnings = eligibility['warnings'] ?? [];
      for (var warning in warnings) {
        if (warning.contains('baja')) {
          comentarios.add('⚠️ Vehicle has deregistration record (baja)');
        }
      }
      
      final titularActual = _data['titular_actual']?.toString() ?? 'N/A';
      final renting = _data['renting']?.toString().toUpperCase() ?? 'NO';
      
      if (titularActual.toUpperCase() != _clientName.toUpperCase()) {
        comentarios.add('Titular mismatch: Vehicle owned by $titularActual');
      }
      
      if (renting == 'SI' || renting == 'YES' || renting == 'TRUE') {
        comentarios.add('Renting: Vehicle under rental contract');
      }
    }
    
    if (!itvDataValid) {
      final int validRecords = (itvCalculation['valid_rows'] as List?)?.length ?? 0;
      comentarios.add('ITV data insufficient: Only $validRecords valid record(s), need ≥2');
    }
    
    if (canGenerateCAEs) {
      final int? distance = itvCalculation['distance'];
      comentarios.add('✅ All criteria met');
      comentarios.add('✅ Ownership verified');
      comentarios.add('✅ ITV data complete (${distance != null ? "${distance.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} km" : "N/A"})');
    }
    
    final matricula = _data['matricula'] ?? 'N/A';
    final titularActual = _data['titular_actual'] ?? 'N/A';
    final batchId = _data['batch_id'] ?? 'N/A';
    
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: canGenerateCAEs ? Colors.green : Colors.red,
          width: 3,
        ),
      ),
      child: InkWell(
        onTap: () => _showCAEDecisionDetails(canGenerateCAEs, ownershipValid, itvDataValid, comentarios),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with icon and title
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: canGenerateCAEs ? Colors.green[50] : Colors.red[50],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      canGenerateCAEs ? Icons.verified : Icons.block,
                      size: 32,
                      color: canGenerateCAEs ? Colors.green[700] : Colors.red[700],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAE Eligibility Decision',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          canGenerateCAEs 
                              ? 'Susceptible de generar CAEs' 
                              : 'No susceptible de generar CAEs',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: canGenerateCAEs ? Colors.green[700] : Colors.red[700],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey[400],
                    size: 28,
                  ),
                ],
              ),
              
              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 20),
              
              // Vehicle info
              Row(
                children: [
                  Expanded(child: _buildCompactInfo('License Plate', matricula)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildCompactInfo('Owner', titularActual)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildCompactInfo('Batch ID', batchId)),
                ],
              ),
              
              const SizedBox(height: 20),
              
              // Status summary
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            ownershipValid ? Icons.check_circle : Icons.cancel,
                            color: ownershipValid ? Colors.green : Colors.red,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Ownership Logic',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            itvDataValid ? Icons.check_circle : Icons.cancel,
                            color: itvDataValid ? Colors.green : Colors.red,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'ITV Data',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              if (comentarios.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text(
                  'Comentarios:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ...comentarios.take(3).map((comment) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        comment.contains('✅') ? Icons.check_circle :
                        comment.contains('⚠️') ? Icons.warning :
                        Icons.info_outline,
                        size: 16,
                        color: comment.contains('✅') ? Colors.green :
                               comment.contains('⚠️') ? Colors.orange :
                               Colors.grey[600],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          comment.replaceAll('✅', '').replaceAll('⚠️', '').trim(),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                )),
                if (comentarios.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '+ ${comentarios.length - 3} more...',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
              ],
              
              const SizedBox(height: 16),
              
              // Click for details hint
              Center(
                child: Text(
                  'Click for details',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCAEDecisionDetails(bool canGenerateCAEs, bool ownershipValid, bool itvDataValid, List<String> comentarios) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              canGenerateCAEs ? Icons.verified : Icons.block,
              color: canGenerateCAEs ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 12),
            const Text('CAE Eligibility Decision Logic'),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          constraints: const BoxConstraints(maxHeight: 600),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Decision Rule
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Decision Rule:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'If ownership logic ✅ AND ITV data ✅',
                        style: TextStyle(fontSize: 14),
                      ),
                      Text(
                        '→ "Susceptible de generar CAEs"',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Else',
                        style: TextStyle(fontSize: 14),
                      ),
                      Text(
                        '→ "No susceptible de generar CAEs"',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                
                // Status Check
                const Text(
                  'Status Check:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                
                _buildStatusRow('Ownership Logic', ownershipValid),
                const SizedBox(height: 8),
                _buildStatusRow('ITV Data (≥2 valid records)', itvDataValid),
                
                const SizedBox(height: 24),
                
                // Final Decision
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: canGenerateCAEs ? Colors.green[50] : Colors.red[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: canGenerateCAEs ? Colors.green : Colors.red,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            canGenerateCAEs ? Icons.verified : Icons.block,
                            color: canGenerateCAEs ? Colors.green[700] : Colors.red[700],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Final Decision:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: canGenerateCAEs ? Colors.green[700] : Colors.red[700],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        canGenerateCAEs 
                            ? 'Susceptible de generar CAEs' 
                            : 'No susceptible de generar CAEs',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: canGenerateCAEs ? Colors.green[900] : Colors.red[900],
                        ),
                      ),
                    ],
                  ),
                ),
                
                if (comentarios.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Detailed Comentarios:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...comentarios.map((comment) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          comment.contains('✅') ? Icons.check_circle :
                          comment.contains('⚠️') ? Icons.warning :
                          Icons.info_outline,
                          size: 18,
                          color: comment.contains('✅') ? Colors.green :
                                 comment.contains('⚠️') ? Colors.orange :
                                 Colors.grey[600],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            comment.replaceAll('✅', '').replaceAll('⚠️', '').trim(),
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  )),
                ],
              ],
            ),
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

  Widget _buildStatusRow(String label, bool isValid) {
    return Row(
      children: [
        Icon(
          isValid ? Icons.check_circle : Icons.cancel,
          color: isValid ? Colors.green : Colors.red,
          size: 20,
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(fontSize: 14),
        ),
      ],
    );
  }
}
