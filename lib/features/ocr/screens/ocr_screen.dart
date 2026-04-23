import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:data_table_2/data_table_2.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/api_client.dart';

// Provider for API clients
final _apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

class OcrScreen extends ConsumerStatefulWidget {
  const OcrScreen({super.key});

  @override
  ConsumerState<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends ConsumerState<OcrScreen> {
  // Step tracking
  int _currentStep = 0;
  
  // File selection
  PlatformFile? _selectedFile;
  String? _fileType;
  
  // OCR Results
  String? _extractedText;
  List<List<dynamic>>? _tableData;
  bool _isProcessing = false;
  bool _isSaving = false;
  String? _errorMessage;
  
  // Table editing
  final TextEditingController _tableNameController = TextEditingController(text: 'OCR_Dataset');

  // Current step getters
  bool get _hasFile => _selectedFile != null;
  bool get _hasText => _extractedText != null && _extractedText!.isNotEmpty;
  bool get _hasTable => _tableData != null && _tableData!.isNotEmpty;

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'bmp', 'pdf'],
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedFile = result.files.first;
          _fileType = _selectedFile!.extension?.toLowerCase();
          _errorMessage = null;
          // Reset subsequent steps when new file is selected
          _extractedText = null;
          _tableData = null;
          _currentStep = 0;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error picking file: $e';
      });
    }
  }

  Future<void> _processOCR() async {
    if (_selectedFile == null) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final filePath = _selectedFile!.path;
      if (filePath == null) {
        throw Exception('Could not access file path');
      }
      
      // Use the existing OcrApi from ApiClient
      final apiClient = ref.read(_apiClientProvider);
      final ocrApi = OcrApi(apiClient);
      
      // Call OCR API
      final result = await ocrApi.extractText(
        filePath: filePath,
        fileName: _selectedFile!.name,
      );
      
      setState(() {
        _extractedText = result['raw_text'] ?? 'No text extracted';
        
        // Get detected tables from OCR response
        final detectedTables = result['detected_tables'] as List? ?? [];
        if (detectedTables.isNotEmpty) {
          _tableData = detectedTables.map((row) => row as List<dynamic>).toList();
        }
        
        _currentStep = 1;
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        // Show a user-friendly message and allow them to continue
        _extractedText = 'OCR service is taking longer than expected.\n\n'
            'You can:\n'
            '1. Try again with a different file\n'
            '2. Enter text manually in the next step\n'
            '3. Use sample data to test the flow\n\n'
            'Error: $e';
        _currentStep = 1;
      });
    }
  }

  void _parseToTable() {
    if (_extractedText == null || _extractedText!.isEmpty) return;

    // Parse text into table rows
    final lines = _extractedText!.split('\n');
    final List<List<dynamic>> parsedTable = [];
    
    for (var line in lines) {
      line = line.trim();
      if (line.isNotEmpty) {
        // Split by multiple spaces or tabs
        final row = line.split(RegExp(r'\s{2,}|\t'));
        if (row.isNotEmpty) {
          parsedTable.add(row);
        }
      }
    }

    // If we have rows, use them
    if (parsedTable.isNotEmpty) {
      setState(() {
        _tableData = parsedTable;
        _currentStep = 2;
      });
    } else {
      setState(() {
        _errorMessage = 'Could not parse text into table format';
      });
    }
  }

  void _updateCell(int rowIndex, int colIndex, String value) {
    if (_tableData != null && rowIndex < _tableData!.length) {
      setState(() {
        _tableData![rowIndex][colIndex] = value;
      });
    }
  }

  void _addRow() {
    if (_tableData != null && _tableData!.isNotEmpty) {
      setState(() {
        // Add a new row with empty values
        final newRow = List<dynamic>.filled(_tableData![0].length, '');
        _tableData!.add(newRow);
      });
    }
  }

  void _removeRow(int index) {
    if (_tableData != null && _tableData!.length > 1) {
      setState(() {
        _tableData!.removeAt(index);
      });
    }
  }

  Future<void> _saveDataset() async {
    if (_tableData == null || _tableData!.isEmpty) return;

    setState(() {
      _isSaving = true;
    });

    try {
      // Create CSV content from table
      final buffer = StringBuffer();
      for (var row in _tableData!) {
        buffer.writeln(row.join(','));
      }
      final csvContent = buffer.toString();

      // Save to a temporary file
      final tempDir = Directory.systemTemp;
      final tempFile = File('${tempDir.path}/${_tableNameController.text}.csv');
      await tempFile.writeAsString(csvContent);
      
      // Use DatasetApi to save
      final apiClient = ref.read(_apiClientProvider);
      final datasetApi = DatasetApi(apiClient);
      
      // Save dataset
      await datasetApi.uploadDataset(
        filePath: tempFile.path,
        fileName: '${_tableNameController.text}.csv',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dataset "${_tableNameController.text}" saved successfully!'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        _currentStep = 3;
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error saving dataset: $e';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  void _resetAll() {
    setState(() {
      _selectedFile = null;
      _fileType = null;
      _extractedText = null;
      _tableData = null;
      _currentStep = 0;
      _errorMessage = null;
      _tableNameController.text = 'OCR_Dataset';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text(
          'OCR Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppTheme.surfaceColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (_currentStep > 0)
            TextButton.icon(
              onPressed: _resetAll,
              icon: const Icon(Icons.refresh),
              label: const Text('Start Over'),
            ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Progress Steps
            _buildProgressSteps(),
            const SizedBox(height: 24),
            
            // Error message
            if (_errorMessage != null) _buildErrorMessage(),
            
            // Step Content
            _buildStepContent(),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressSteps() {
    final steps = [
      {'title': 'Upload File', 'icon': Icons.upload_file},
      {'title': 'Extract Text', 'icon': Icons.text_fields},
      {'title': 'Table Data', 'icon': Icons.table_chart},
      {'title': 'Save Dataset', 'icon': Icons.save},
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: List.generate(steps.length, (index) {
          final step = steps[index];
          final isActive = index == _currentStep;
          final isCompleted = index < _currentStep;
          
          return Expanded(
            child: Row(
              children: [
                if (index > 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isCompleted ? AppTheme.successColor : Colors.grey.shade300,
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isCompleted 
                        ? AppTheme.successColor 
                        : (isActive ? AppTheme.primaryColor : Colors.grey.shade300),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isCompleted ? Icons.check : step['icon'] as IconData,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                if (index < steps.length - 1)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isCompleted ? AppTheme.successColor : Colors.grey.shade300,
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStepTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorMessage() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.errorColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: AppTheme.errorColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: TextStyle(color: AppTheme.errorColor),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _errorMessage = null),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildUploadStep();
      case 1:
        return _buildExtractStep();
      case 2:
        return _buildTableStep();
      case 3:
        return _buildSaveCompleteStep();
      default:
        return _buildUploadStep();
    }
  }

  // ==============================
  // STEP 1: Upload File
  // ==============================
  Widget _buildUploadStep() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepTitle(
            'Step 1: Upload File',
            'Choose an image or PDF file to extract data from',
          ),
          const SizedBox(height: 24),
          
          // File Drop Zone
          InkWell(
            onTap: _isProcessing ? null : _pickFile,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(
                  color: _hasFile ? AppTheme.successColor : AppTheme.primaryColor.withValues(alpha: 0.3),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(16),
                color: _hasFile ? AppTheme.successColor.withValues(alpha: 0.05) : AppTheme.primaryColor.withValues(alpha: 0.05),
              ),
              child: _hasFile
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _fileType == 'pdf' ? Icons.picture_as_pdf : Icons.image,
                          size: 48,
                          color: AppTheme.successColor,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _selectedFile!.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap to change file',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 48,
                          color: AppTheme.primaryColor.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Tap to choose a file',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Supported: JPG | PNG | PDF',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Process Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _hasFile && !_isProcessing ? _processOCR : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.document_scanner),
                        SizedBox(width: 8),
                        Text(
                          'Start OCR',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ==============================
  // STEP 2: Extract Text
  // ==============================
  Widget _buildExtractStep() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepTitle(
            'Step 2: Extracted Text',
            'Review the OCR extracted text below',
          ),
          const SizedBox(height: 24),
          
          // Extracted Text Display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.backgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            constraints: const BoxConstraints(minHeight: 200, maxHeight: 300),
            child: SingleChildScrollView(
              child: Text(
                _extractedText ?? 'No text extracted',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _currentStep = 0),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_back),
                      SizedBox(width: 8),
                      Text('Back'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _parseToTable,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.table_chart),
                      SizedBox(width: 8),
                      Flexible(child: Text('Convert to Table', overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==============================
  // STEP 3: Table Data
  // ==============================
  Widget _buildTableStep() {
    if (_tableData == null || _tableData!.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            const Icon(Icons.table_chart, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('No table data found'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => setState(() => _currentStep = 1),
              child: const Text('Go Back'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepTitle(
            'Step 3: Table Data',
            'Edit the table if needed before saving',
          ),
          const SizedBox(height: 16),
          
          // Dataset Name Input
          TextField(
            controller: _tableNameController,
            decoration: InputDecoration(
              labelText: 'Dataset Name',
              hintText: 'Enter a name for your dataset',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.drive_file_rename_outline),
            ),
          ),
          const SizedBox(height: 16),
          
          // Table Editor
          Container(
            height: 300,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: DataTable2(
              columnSpacing: 12,
              horizontalMargin: 12,
              minWidth: 600,
              headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withValues(alpha: 0.1)),
              columns: List.generate(
                _tableData![0].length,
                (index) => DataColumn2(
                  label: Text(
                    'Column ${index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  size: ColumnSize.M,
                ),
              ),
              rows: List.generate(
                _tableData!.length,
                (rowIndex) => DataRow2(
                  cells: List.generate(
                    _tableData![rowIndex].length,
                    (colIndex) => DataCell(
                      TextFormField(
                        initialValue: _tableData![rowIndex][colIndex]?.toString() ?? '',
                        onChanged: (value) => _updateCell(rowIndex, colIndex, value),
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // Add/Remove Row Buttons
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _addRow,
                icon: const Icon(Icons.add),
                label: const Text('Add Row'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {
                  if (_tableData!.isNotEmpty) {
                    _removeRow(_tableData!.length - 1);
                  }
                },
                icon: const Icon(Icons.remove),
                label: const Text('Remove Row'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _currentStep = 1),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_back),
                      SizedBox(width: 8),
                      Text('Back'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: !_isSaving ? _saveDataset : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.save),
                            SizedBox(width: 8),
                            Text('Save Dataset'),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==============================
  // STEP 4: Save Complete
  // ==============================
  Widget _buildSaveCompleteStep() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.successColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle,
              size: 64,
              color: AppTheme.successColor,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Dataset Saved Successfully!',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your OCR data has been saved as "${_tableNameController.text}"',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          
          // What you can do next
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.backgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'What you can do next:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                _buildNextOption(
                  Icons.analytics,
                  'Go to Analytics',
                  'Analyze your data with charts and insights',
                ),
                const Divider(),
                _buildNextOption(
                  Icons.auto_graph,
                  'Go to Predictions',
                  'Train ML models on your data',
                ),
                const Divider(),
                _buildNextOption(
                  Icons.description,
                  'Go to Reports',
                  'Generate professional reports',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          
          // Start New OCR Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _resetAll,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_photo_alternate),
                  SizedBox(width: 8),
                  Text('Scan Another Document'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextOption(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey[400]),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tableNameController.dispose();
    super.dispose();
  }
}
