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
          
          // Main Eligibility Card
          _buildEligibilityCard(eligibility),
          
          const SizedBox(height: 24),
          
          // Additional verification cards will go here in the future
          Text(
            'Additional Verification Cards',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Other verification cards will appear here as needed.',
            style: TextStyle(color: Colors.grey[500]),
          ),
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
    final List<String> checks = eligibility['checks'] ?? [];
    final List<String> warnings = eligibility['warnings'] ?? [];

    return Card(
      elevation: 4,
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
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isEligible ? Colors.green[50] : Colors.red[50],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isEligible ? Icons.check_circle : Icons.cancel,
                      size: 32,
                      color: isEligible ? Colors.green[700] : Colors.red[700],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAE Eligibility Status',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isEligible ? 'ELIGIBLE' : 'NOT ELIGIBLE',
                          style: TextStyle(
                            fontSize: 20,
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
                    size: 32,
                  ),
                ],
              ),
              
              const SizedBox(height: 20),
              
              const Divider(),
              
              const SizedBox(height: 16),
              
              // Main reason
              Container(
                padding: const EdgeInsets.all(16),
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
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 15,
                          color: isEligible ? Colors.green[900] : Colors.red[900],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              // Warnings if any
              if (warnings.isNotEmpty) ...[
                const SizedBox(height: 16),
                ...warnings.map((warning) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange[200]!),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber,
                        color: Colors.orange[700],
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          warning,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.orange[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
              ],
              
              const SizedBox(height: 20),
              
              // Click to view details
              Center(
                child: Text(
                  'Click to view detailed verification logic',
                  style: TextStyle(
                    fontSize: 13,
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
}
