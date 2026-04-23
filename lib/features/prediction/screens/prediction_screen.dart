import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:path_provider/path_provider.dart';
import '../../../services/api_client.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/dataset_providers.dart';
import '../../../services/dashboard_providers.dart' as dashboard;
import '../../reports/screens/reports_screen.dart';

/// Simple Prediction Screen - Auto-predicts on selected dataset
class PredictionScreen extends ConsumerStatefulWidget {
  const PredictionScreen({super.key});

  @override
  ConsumerState<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends ConsumerState<PredictionScreen> {
  List<Map<String, dynamic>> _datasets = [];
  String? _selectedDatasetId;
  bool _isLoading = false;
  bool _isLoadingDatasets = true;
  String? _errorMessage;
  
  // Prediction results
  List<Map<String, dynamic>> _columnPredictions = [];
  String _predictionExplanation = '';
  int _futurePeriods = 10;
  int _selectedColumnIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadDatasets();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Get the current dataset from provider
    final currentDataset = ref.read(currentDatasetProvider);
    if (currentDataset != null && currentDataset.id.isNotEmpty) {
      setState(() {
        _selectedDatasetId = currentDataset.id;
      });
      // Run prediction on the current dataset
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runPrediction();
      });
    } else {
      // Auto-select and predict using dashboard datasets
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _autoSelectAndPredict();
      });
    }
  }

  Future<void> _autoSelectAndPredict() async {
    // Reload datasets to get the latest
    await _loadDatasets();
    
    // Wait a bit for datasets to load
    await Future.delayed(const Duration(milliseconds: 500));
    
    if (_datasets.isNotEmpty && _selectedDatasetId == null) {
      // Select the first dataset (most recent)
      setState(() {
        _selectedDatasetId = _datasets.first['id']?.toString();
      });
      
      // Auto-run prediction on the selected dataset
      await _runPrediction();
    } else if (_datasets.isNotEmpty && _selectedDatasetId != null) {
      // Already have a dataset selected, just run prediction
      await _runPrediction();
    }
  }

  Future<void> _loadDatasets() async {
    setState(() => _isLoadingDatasets = true);
    try {
      // Use the dashboard datasets provider which has better error handling
      final datasetsAsync = await ref.read(dashboard.datasetsProvider.future);
      
      if (datasetsAsync.isNotEmpty) {
        setState(() {
          _datasets = datasetsAsync.map((ds) => ds.toMap()).toList();
          _isLoadingDatasets = false;
          // Auto-select first dataset if none selected
          if (_selectedDatasetId == null) {
            _selectedDatasetId = _datasets.first['id']?.toString();
          }
        });
      } else {
        setState(() {
          _datasets = [];
          _isLoadingDatasets = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingDatasets = false;
          _errorMessage = 'Failed to load datasets: ${e.toString()}';
        });
      }
    }
  }

  Future<void> _runPrediction() async {
    if (_selectedDatasetId == null) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _columnPredictions = [];
      _selectedColumnIndex = 0;
    });

    try {
      final apiClient = ApiClient();
      final response = await apiClient.post('/api/v1/prediction/predict/$_selectedDatasetId');
      
      if (mounted) {
        final data = Map<String, dynamic>.from(response.data);
        
        setState(() {
          _columnPredictions = [];
          _isLoading = false;
          
          // Parse column predictions
          if (data['column_predictions'] != null) {
            _columnPredictions = (data['column_predictions'] as List)
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
          
          // Parse dataset info
          if (data['dataset_info'] != null) {
            final info = Map<String, dynamic>.from(data['dataset_info']);
            _futurePeriods = info['future_periods'] ?? 10;
          }
          
          _predictionExplanation = data['explanation']?.toString() ?? '';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Prediction failed: ${e.toString()}';
        });
      }
    }
  }

  Future<void> _generateAndViewReport() async {
    if (_selectedDatasetId == null) return;
    
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text('Generating PDF Report...', overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );

    try {
      // Generate report via API
      final apiClient = ApiClient();
      final response = await apiClient.get('/api/v1/reports/$_selectedDatasetId');
      
      final reportData = response.data;
      
      // Debug: Print the response
      debugPrint('Report response: $reportData');
      
      final downloadUrl = reportData['download_url'] as String?;
      final reportName = reportData['report_name'] as String?;
      
      // Close loading dialog
      if (mounted) Navigator.pop(context);

      if (downloadUrl != null && reportName != null) {
        // Navigate to Reports screen with the report info
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Report generated: $reportName'),
              backgroundColor: AppTheme.successColor,
            ),
          );
          
          // Navigate to Reports screen with dataset ID
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ReportsScreen(datasetId: _selectedDatasetId),
            ),
          );
        }
      } else {
        // Debug: Show what we got
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Report data received but missing URL. Response: $reportData'),
              backgroundColor: AppTheme.warningColor,
            ),
          );
        }
      }
    } catch (e) {
      // Close loading dialog if open
      if (mounted) Navigator.pop(context);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating report: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  Future<void> _downloadReport(String? downloadUrl, String? reportName) async {
    if (downloadUrl == null || reportName == null) return;

    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Expanded(child: Text('Downloading PDF...', overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      );

      // Construct full URL
      final fullUrl = '${AppConstants.baseUrl}$downloadUrl';
      
      // Get save path
      final directory = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${reportName.replaceAll('.pdf', '')}_$timestamp.pdf';
      final savePath = '${directory.path}/$fileName';
      
      // Download using ApiClient's downloadFile method
      final apiClient = ApiClient();
      await apiClient.downloadFile(fullUrl, savePath);

      // Close loading dialog
      if (mounted) Navigator.pop(context);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF downloaded successfully!\nFile: $fileName\nSaved to: Documents folder'),
            backgroundColor: AppTheme.successColor,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      // Close loading dialog if open
      if (mounted) Navigator.pop(context);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error downloading PDF: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get current dataset info
    final currentDataset = ref.watch(currentDatasetProvider);
    final datasetName = currentDataset?.name ?? 'Select a dataset';
    
    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ML Prediction'),
            Flexible(
              child: Text(
                'File: $datasetName',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dataset Selection Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Dataset',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_isLoadingDatasets)
                      const Center(child: CircularProgressIndicator())
                    else if (_datasets.isEmpty)
                      const Text('No datasets available. Upload a dataset first.')
                    else
                      DropdownButtonFormField<String>(
                        value: _selectedDatasetId,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Choose a dataset',
                        ),
                        items: _datasets.map((ds) {
                          return DropdownMenuItem<String>(
                            value: ds['id']?.toString(),
                            child: Text(
                              ds['name']?.toString() ?? ds['filename']?.toString() ?? ds['id']?.toString() ?? 'Unknown',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedDatasetId = value;
                            _columnPredictions = [];
                          });
                        },
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _selectedDatasetId != null && !_isLoading
                            ? _runPrediction
                            : null,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.auto_graph),
                        label: Text(_isLoading ? 'Analyzing...' : 'Run Full Prediction'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Error Message
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(color: Colors.red.shade700),
                  ),
                ),
              ),
            ],
            
            // Prediction Results
            if (_columnPredictions.isNotEmpty) ...[
              const SizedBox(height: 16),
              
              // Column Selector
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select Column to View',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _columnPredictions.asMap().entries.map((entry) {
                          final colData = entry.value;
                          final isSelected = entry.key == _selectedColumnIndex;
                          return ChoiceChip(
                            label: Text(colData['column']?.toString() ?? 'Unknown'),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                _selectedColumnIndex = entry.key;
                              });
                            },
                            selectedColor: Colors.green.shade200,
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Chart Card
              if (_columnPredictions.isNotEmpty && _selectedColumnIndex < _columnPredictions.length)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _columnPredictions[_selectedColumnIndex]['column']?.toString() ?? 'Unknown',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Chip(
                                label: Text(
                                  'Trend: ${_columnPredictions[_selectedColumnIndex]['trend'] ?? 'unknown'}',
                                ),
                                backgroundColor: _columnPredictions[_selectedColumnIndex]['trend'] == 'increasing'
                                    ? Colors.green.shade100
                                    : _columnPredictions[_selectedColumnIndex]['trend'] == 'decreasing'
                                        ? Colors.red.shade100
                                        : Colors.grey.shade100,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 250,
                          child: _buildPredictionChart(_columnPredictions[_selectedColumnIndex]),
                        ),
                      ],
                    ),
                  ),
                ),
              
              const SizedBox(height: 16),
              
              // Future Values Card
              if (_columnPredictions.isNotEmpty && _selectedColumnIndex < _columnPredictions.length) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Future Predictions',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildFutureValues(_columnPredictions[_selectedColumnIndex]),
                      ],
                    ),
                  ),
                ),
              ],
              
              const SizedBox(height: 16),
              
              // Explanation Card
              if (_predictionExplanation.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Analysis Summary',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _predictionExplanation,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              
              // Generate Report Button
              if (_columnPredictions.isNotEmpty) ...[
                const SizedBox(height: 24),
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.description, color: Colors.blue),
                            SizedBox(width: 8),
                            Text(
                              'Generate PDF Report',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Create a comprehensive PDF report with all analytics, predictions, and insights.',
                          style: TextStyle(fontSize: 14),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _generateAndViewReport(),
                            icon: const Icon(Icons.picture_as_pdf),
                            label: const Text('Generate PDF Report'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionChart(Map<String, dynamic> columnData) {
    final chartX = columnData['chart_x'] as List? ?? [];
    final chartY = columnData['chart_y'] as List? ?? [];
    
    if (chartX.isEmpty || chartY.isEmpty) {
      return const Center(child: Text('No chart data available'));
    }

    // Find where historical ends and future begins
    final historyCount = columnData['historical_count'] ?? chartX.length - _futurePeriods;
    
    // Create spots for historical data (blue)
    final historicalSpots = <FlSpot>[];
    for (int i = 0; i < historyCount && i < chartY.length; i++) {
      historicalSpots.add(FlSpot(i.toDouble(), (chartY[i] as num).toDouble()));
    }
    
    // Create spots for future data (green, dashed)
    final futureSpots = <FlSpot>[];
    for (int i = historyCount; i < chartY.length; i++) {
      futureSpots.add(FlSpot(i.toDouble(), (chartY[i] as num).toDouble()));
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(show: true),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 50),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true, 
              reservedSize: 30,
              interval: (chartX.length / 8).ceilToDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < chartX.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      chartX[index].toString().length > 5 
                          ? chartX[index].toString().substring(0, 5) 
                          : chartX[index].toString(),
                      style: const TextStyle(fontSize: 9),
                    ),
                  );
                }
                return const SizedBox();
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          // Historical data (blue)
          LineChartBarData(
            spots: historicalSpots,
            isCurved: true,
            color: Colors.blue,
            barWidth: 2,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) {
                // Show fewer dots to avoid clutter
                if (index == 0 || index == historicalSpots.length - 1 || index % 10 == 0) {
                  return FlDotCirclePainter(radius: 3, color: Colors.blue, strokeWidth: 1, strokeColor: Colors.white);
                }
                return FlDotCirclePainter(radius: 0, color: Colors.transparent, strokeWidth: 0, strokeColor: Colors.transparent);
              },
            ),
          ),
          // Future predictions (green, dashed)
          if (futureSpots.isNotEmpty)
            LineChartBarData(
              spots: futureSpots,
              isCurved: true,
              color: Colors.green,
              barWidth: 2,
              dotData: const FlDotData(show: true),
              dashArray: [5, 5],
            ),
        ],
      ),
    );
  }

  Widget _buildFutureValues(Map<String, dynamic> columnData) {
    final futureValues = columnData['future_values'] as List? ?? [];
    if (futureValues.isEmpty) {
      return const Text('No future predictions available');
    }
    
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: futureValues.map((fv) {
        final period = (fv as Map<String, dynamic>)['period'] ?? '';
        final value = fv['value'];
        return Chip(
          label: Text('$period: ${value?.toStringAsFixed(2) ?? 'N/A'}'),
          backgroundColor: Colors.green.shade100,
        );
      }).toList(),
    );
  }
}
