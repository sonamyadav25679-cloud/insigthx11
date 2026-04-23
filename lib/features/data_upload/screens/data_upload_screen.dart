import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../config/routes.dart';
import '../../../services/api_client.dart';
import '../../../services/dashboard_providers.dart' as dashboard;
import '../../../services/dataset_providers.dart';
import '../../../models/dataset_model.dart';
import '../../../core/constants/app_constants.dart';

class DataUploadScreen extends ConsumerStatefulWidget {
  const DataUploadScreen({super.key});

  @override
  ConsumerState<DataUploadScreen> createState() => _DataUploadScreenState();
}

class _DataUploadScreenState extends ConsumerState<DataUploadScreen> {
  PlatformFile? _selectedFile;
  bool _isUploading = false;
  double _uploadProgress = 0;
  String? _uploadStatus;
  String? _errorMessage;

  // Backend preview data
  List<Map<String, dynamic>> _previewData = [];
  List<String> _columnNames = [];
  int _totalRows = 0;
  int _totalColumns = 0;
  String? _datasetId;
  
  // Additional dataset info
  int _numericColumns = 0;
  int _categoricalColumns = 0;
  int _missingValues = 0;

  IconData _getFileIcon(String? extension) {
    if (extension == null) return Icons.insert_drive_file;
    switch (extension.toLowerCase()) {
      case 'csv': return Icons.table_chart;
      case 'xlsx':
      case 'xls': return Icons.grid_on;
      case 'json': return Icons.data_object;
      case 'pdf': return Icons.picture_as_pdf;
      case 'parquet': return Icons.storage;
      default: return Icons.insert_drive_file;
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls', 'json', 'tsv', 'parquet', 'txt', 'pdf'],
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedFile = result.files.first;
          _errorMessage = null;
          _previewData = [];
          _uploadStatus = null;
          _uploadProgress = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File picker error: $e')),
        );
      }
    }
  }

  Future<void> _uploadFile() async {
    if (_selectedFile == null) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
      _uploadStatus = 'Uploading to backend...';
      _errorMessage = null;
    });

    try {
      final apiClient = ref.read(apiClientProvider);
      
      Map<String, dynamic> response;
      if (_selectedFile!.bytes != null) {
        // Web/mobile - bytes
        print("[DEBUG] Uploading file from bytes: ${_selectedFile!.name}");
        final dioResponse = await apiClient.uploadFileFromBytes(
          '/api/v1/datasets/upload',
          fileBytes: _selectedFile!.bytes!,
          fileName: _selectedFile!.name,
          onSendProgress: (sent, total) => setState(() {
            _uploadProgress = total > 0 ? sent / total : 0;
            _uploadStatus = 'Uploading... ${(_uploadProgress * 100).toInt()}%';
          }),
        );
        print("[DEBUG] Response status: ${dioResponse.statusCode}");
        response = dioResponse.data;
        print("[DEBUG] Response data: $response");
      } else if (_selectedFile!.path != null) {
        // Desktop - path
        print("[DEBUG] Uploading file from path: ${_selectedFile!.path}");
        final dioResponse = await apiClient.uploadFile(
          '/api/v1/datasets/upload',
          filePath: _selectedFile!.path!,
          fileName: _selectedFile!.name,
          onSendProgress: (sent, total) => setState(() {
            _uploadProgress = total > 0 ? sent / total : 0;
            _uploadStatus = 'Uploading... ${(_uploadProgress * 100).toInt()}%';
          }),
        );
        print("[DEBUG] Response status: ${dioResponse.statusCode}");
        response = dioResponse.data;
        print("[DEBUG] Response data: $response");
      } else {
        throw Exception('File not accessible');
      }

      await _processUploadResponse(response);

    } catch (e) {
      print('[ERROR] Upload failed: $e');
      String errorMessage = 'Upload failed';
      
      // Check for connection errors - more specific detection
      final errorStr = e.toString().toLowerCase();
      if (errorStr.contains('connection') || 
          errorStr.contains('socket') ||
          errorStr.contains('xmlhttprequest') ||
          errorStr.contains('network') ||
          errorStr.contains('handshake')) {
        errorMessage = 'Cannot connect to backend server. Please ensure the backend API is running on http://localhost:8000';
      } else if (errorStr.contains('timeout')) {
        errorMessage = 'Connection timeout. The backend server is taking too long to respond.';
      } else {
        errorMessage = e.toString();
      }
      
      setState(() {
        _isUploading = false;
        _uploadProgress = 0;
        _uploadStatus = null;
        _errorMessage = errorMessage;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _processUploadResponse(Map<String, dynamic> response) async {
    print('[DEBUG] Upload response received: $response');
    
    // Check for error in response - can be in 'detail', 'message', or 'error'
    final errorMessage = response['detail'] ?? response['message'] ?? response['error'];
    if (errorMessage != null) {
      print('[ERROR] API returned error: $errorMessage');
      throw Exception(errorMessage.toString());
    }
    
    // Check if response has dataset_id - if not, it's likely an error response
    if (response['dataset_id'] == null) {
      print('[ERROR] Response missing dataset_id: $response');
      throw Exception('Upload failed: Invalid response from server');
    }
    
    final datasetId = response['dataset_id']?.toString() ?? '';
    final fileName = response['file_name']?.toString() ?? _selectedFile!.name;
    final rowCount = (response['rows'] ?? response['row_count'] ?? 0) as int;
    final columnCount = (response['columns'] ?? response['column_count'] ?? 0) as int;
    final previewList = List<dynamic>.from(response['preview_data'] ?? []);
    final columnsList = List<String>.from(response['column_names'] ?? []);
    
    // Get numeric and categorical columns
    final numericCols = List<String>.from(response['numeric_columns'] ?? []);
    final categoricalCols = List<String>.from(response['categorical_columns'] ?? []);
    final missingValues = (response['missing_values'] ?? 0) as int;
    
    print('[DEBUG] Parsed rows: $rowCount, columns: $columnCount');
    print('[DEBUG] Numeric columns: $numericCols');
    print('[DEBUG] Categorical columns: $categoricalCols');
    print('[DEBUG] Missing values: $missingValues');
    
    if (rowCount == 0 || columnCount == 0) {
      print('[WARNING] Dataset has 0 rows or 0 columns!');
      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: Dataset appears to be empty or could not be parsed'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final previewData = previewList.map((e) => Map<String, dynamic>.from(e as Map)).toList();

    // Create DatasetModel
    final dataset = DatasetModel(
      id: datasetId,
      userId: '',
      name: fileName,
      type: _selectedFile!.extension ?? 'csv',
      fileUrl: '',
      rowCount: rowCount,
      columnCount: columnCount,
      qualityScore: 0.5,
      status: 'uploaded',
      createdAt: DateTime.now(),
      columns: columnsList,
      numericColumns: numericCols,
      categoricalColumns: categoricalCols,
      missingValues: missingValues,
      data: previewData,
    );

    // Update providers
    ref.read(currentDatasetProvider.notifier).state = dataset;
    ref.invalidate(dashboard.datasetsProvider);
    ref.invalidate(dashboard.dashboardStatsProvider);

    if (mounted) {
      setState(() {
        _datasetId = datasetId;
        _previewData = previewData;
        _columnNames = columnsList;
        _totalRows = rowCount;
        _totalColumns = columnCount;
        _numericColumns = numericCols.length;
        _categoricalColumns = categoricalCols.length;
        _missingValues = missingValues;
        _isUploading = false;
        _uploadProgress = 1.0;
        _uploadStatus = 'Upload complete! $_totalRows rows';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Uploaded: $fileName ($_totalRows rows)'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );

      // Auto show cleaning dialog
      _showNavigateToCleaningDialog();
    }
  }

  void _showNavigateToCleaningDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cleaning_services, color: Colors.green, size: 28),
            SizedBox(width: 12),
            Expanded(child: Text('Ready to Clean?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Dataset uploaded successfully!'),
              const SizedBox(height: 12),
              _buildInfoRow('Total Rows', '$_totalRows'),
              _buildInfoRow('Columns', '$_totalColumns'),
              _buildInfoRow('Numeric', '$_numericColumns'),
              _buildInfoRow('Categorical', '$_categoricalColumns'),
              _buildInfoRow('Missing', '$_missingValues'),
              const SizedBox(height: 12),
              const Text('Proceed to Cleaning Dashboard?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, AppRoutes.cleaning);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            icon: const Icon(Icons.arrow_forward, color: Colors.white),
            label: const Text('Clean Data', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upload Dataset'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isLandscape ? 16.0 : 20.0),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height - 
              MediaQuery.of(context).padding.top - 
              MediaQuery.of(context).padding.bottom -
              kToolbarHeight,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Upload area
              _buildUploadArea(),
              const SizedBox(height: 24),
              // Show preview table below upload area (always visible after upload)
              if (_previewData.isNotEmpty)
                _buildPreviewSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.table_chart, color: AppTheme.primaryColor),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    'Dataset Preview',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_totalRows rows × $_totalColumns columns',
                      style: TextStyle(
                        color: Colors.blue.shade700,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Dataset info - wrapped in SingleChildScrollView to prevent overflow
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _InfoChip(icon: Icons.storage, label: 'Total Rows', value: '$_totalRows'),
                  const SizedBox(width: 8),
                  _InfoChip(icon: Icons.view_column, label: 'Columns', value: '$_totalColumns'),
                  const SizedBox(width: 8),
                  _InfoChip(icon: Icons.numbers, label: 'Numeric', value: '$_numericColumns'),
                  const SizedBox(width: 8),
                  _InfoChip(icon: Icons.category, label: 'Categorical', value: '$_categoricalColumns'),
                  const SizedBox(width: 8),
                  _InfoChip(icon: Icons.warning_amber, label: 'Missing', value: '$_missingValues'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            
            // Table preview with overflow handling
            Container(
              constraints: BoxConstraints(
                maxHeight: 350,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildPreviewTable(),
              ),
            ),
            const SizedBox(height: 16),
            
            // Go to cleaning button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, AppRoutes.cleaning);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.cleaning_services),
                label: const Text('Continue to Data Cleaning'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadArea() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud_upload_rounded, size: 32, color: AppTheme.primaryColor),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Upload Dataset',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'CSV, Excel, JSON, PDF supported',
                      style: TextStyle(color: Colors.grey[600], fontSize: 16),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 32),
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.red),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_errorMessage!)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            _buildFilePickerCard(),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _isUploading || _selectedFile == null ? null : _uploadFile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                ),
                icon: _isUploading 
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5, valueColor: const AlwaysStoppedAnimation(Colors.white)),
                    )
                  : const Icon(Icons.upload_rounded),
                label: Text(_isUploading ? 'Uploading...' : 'Upload Dataset'),
              ),
            ),
            if (_isUploading) ...[
              const SizedBox(height: 20),
              LinearProgressIndicator(value: _uploadProgress, backgroundColor: Colors.grey[200]),
              if (_uploadStatus != null) ...[
                const SizedBox(height: 12),
                Text(
                  _uploadStatus!,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: AppTheme.primaryColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilePickerCard() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _isUploading ? null : _pickFile,
        child: Container(
          width: double.infinity,
          height: 140,
          decoration: BoxDecoration(
            border: Border.all(
              color: _isUploading ? Colors.grey : AppTheme.primaryColor.withOpacity(0.4),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(20),
            color: _isUploading ? Colors.grey[50] : AppTheme.surfaceColor,
          ),
          child: _selectedFile == null 
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud_upload_outlined, size: 56, color: AppTheme.primaryColor.withOpacity(0.6)),
                  const SizedBox(height: 16),
                  Text('Select file', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500)),
                  Text('CSV, Excel, JSON, PDF', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey)),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_getFileIcon(_selectedFile!.extension), size: 56, color: AppTheme.primaryColor),
                  const SizedBox(height: 16),
                  Text(
                    _selectedFile!.name,
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${(_selectedFile!.size! / 1024).toStringAsFixed(1)} KB',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                  ),
                ],
              ),
        ),
      ),
    );
  }

  Widget _buildPreviewTable() {
    if (_previewData.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.table_chart_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('Preview loads after upload', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withOpacity(0.08)),
                columns: _columnNames.map((col) => DataColumn(
                  label: SizedBox(
                    width: 120,
                    child: Text(col, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                )).toList(),
                rows: _previewData.map((row) => DataRow(
                  cells: _columnNames.map((col) => DataCell(
                    SizedBox(
                      width: 120,
                      child: Text(
                        row[col]?.toString() ?? '',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )).toList(),
                )).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade700),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
              ),
              Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

