import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/auth_service.dart';
import '../../../services/dataset_providers.dart';
import '../../../services/api_client.dart';
import '../../../config/routes.dart';

// Settings providers for state management
final emailNotificationsProvider = StateProvider<bool>((ref) => true);
final darkModeProvider = StateProvider<bool>((ref) => false);
final autoCleanProvider = StateProvider<bool>((ref) => true);
final showSimpleExplanationsProvider = StateProvider<bool>((ref) => true);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emailNotifications = ref.watch(emailNotificationsProvider);
    final darkMode = ref.watch(darkModeProvider);
    final autoClean = ref.watch(autoCleanProvider);
    final showSimple = ref.watch(showSimpleExplanationsProvider);
    final currentDataset = ref.watch(currentDatasetProvider);
    final datasets = ref.watch(datasetsProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppTheme.surfaceColor,
        surfaceTintColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primaryColor,
                    AppTheme.primaryDark,
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.settings_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${datasets.length} datasets',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Configuration',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage your app preferences',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Current Dataset Status
            if (currentDataset != null) ...[
              _SectionTitle(title: 'Active Dataset'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.storage_rounded, color: AppTheme.successColor),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentDataset.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          Text(
                            '${currentDataset.rowCount} rows × ${currentDataset.columnCount} columns',
                            style: TextStyle(color: Colors.grey[600], fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${(currentDataset.qualityScore * 100).toInt()}%',
                        style: const TextStyle(
                          color: AppTheme.successColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Data Processing Settings
            _SectionTitle(title: 'Data Processing'),
            const SizedBox(height: 12),
            _SettingsCard(
              children: [
                SwitchListTile(
                  title: const Text('Auto-Clean on Upload'),
                  subtitle: const Text('Automatically clean duplicates and missing values'),
                  value: autoClean,
                  onChanged: (value) {
                    ref.read(autoCleanProvider.notifier).state = value;
                  },
                  activeColor: AppTheme.primaryColor,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Show Simple Explanations'),
                  subtitle: const Text('Explain results in beginner-friendly language'),
                  value: showSimple,
                  onChanged: (value) {
                    ref.read(showSimpleExplanationsProvider.notifier).state = value;
                  },
                  activeColor: AppTheme.primaryColor,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // App Preferences
            _SectionTitle(title: 'App Preferences'),
            const SizedBox(height: 12),
            _SettingsCard(
              children: [
                SwitchListTile(
                  title: const Text('Email Notifications'),
                  subtitle: const Text('Receive updates about your analyses'),
                  value: emailNotifications,
                  onChanged: (value) {
                    ref.read(emailNotificationsProvider.notifier).state = value;
                  },
                  activeColor: AppTheme.primaryColor,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Use dark theme'),
                  value: darkMode,
                  onChanged: (value) {
                    ref.read(darkModeProvider.notifier).state = value;
                  },
                  activeColor: AppTheme.primaryColor,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Data Management
            _SectionTitle(title: 'Data Management'),
            const SizedBox(height: 12),
            _SettingsCard(
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.infoColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.folder_rounded, color: AppTheme.infoColor, size: 20),
                  ),
                  title: const Text('Manage Datasets'),
                  subtitle: Text('${datasets.length} datasets stored'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    _showDatasetsDialog(context, ref);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.warningColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.cleaning_services_rounded, color: AppTheme.warningColor, size: 20),
                  ),
                  title: const Text('Clean Active Dataset'),
                  subtitle: const Text('Remove duplicates, handle missing values'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: currentDataset != null
                      ? () => _showCleaningDialog(context, ref, currentDataset.id)
                      : null,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.analytics_rounded, color: Colors.purple, size: 20),
                  ),
                  title: const Text('Run Full Analysis'),
                  subtitle: const Text('Complete data analysis with insights'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: currentDataset != null
                      ? () => _showAnalysisDialog(context, ref, currentDataset.id)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Security
            _SectionTitle(title: 'Security'),
            const SizedBox(height: 12),
            _SettingsCard(
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.lock_outline, color: AppTheme.primaryColor, size: 20),
                  ),
                  title: const Text('Change Password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Password change feature coming soon')),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.security, color: AppTheme.secondaryColor, size: 20),
                  ),
                  title: const Text('Two-Factor Authentication'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('2FA feature coming soon')),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // About
            _SectionTitle(title: 'About'),
            const SizedBox(height: 12),
            _SettingsCard(
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.infoColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.info_outline, color: AppTheme.infoColor, size: 20),
                  ),
                  title: const Text('App Version'),
                  trailing: const Text(
                    '1.0.0',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.description_outlined, color: Colors.purple, size: 20),
                  ),
                  title: const Text('Terms of Service'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Terms of Service')),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.teal.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.privacy_tip_outlined, color: Colors.teal, size: 20),
                  ),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Privacy Policy')),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Logout Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Logout'),
                      content: const Text('Are you sure you want to logout?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.errorColor,
                          ),
                          child: const Text('Logout'),
                        ),
                      ],
                    ),
                  );

                  if (confirmed == true) {
                    await ref.read(authServiceProvider).signOut();
                  }
                },
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.errorColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  void _showDatasetsDialog(BuildContext context, WidgetRef ref) {
    final datasets = ref.read(datasetsProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Your Datasets',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            Expanded(
              child: datasets.isEmpty
                  ? const Center(
                      child: Text('No datasets uploaded yet'),
                    )
                  : ListView.builder(
                      itemCount: datasets.length,
                      itemBuilder: (context, index) {
                        final dataset = datasets[index];
                        return ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.storage_rounded, color: AppTheme.primaryColor),
                          ),
                          title: Text(dataset.name),
                          subtitle: Text('${dataset.rowCount} rows × ${dataset.columnCount} cols'),
                          trailing: Text(
                            '${(dataset.qualityScore * 100).toInt()}%',
                            style: const TextStyle(
                              color: AppTheme.successColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCleaningDialog(BuildContext context, WidgetRef ref, String datasetId) {
    bool removeDuplicates = true;
    bool handleMissing = true;
    String missingStrategy = 'mean';
    bool removeOutliers = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          height: MediaQuery.of(context).size.height * 0.7,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Data Cleaning Options',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    SwitchListTile(
                      title: const Text('Remove Duplicates'),
                      subtitle: const Text('Delete duplicate rows'),
                      value: removeDuplicates,
                      onChanged: (v) => setState(() => removeDuplicates = v),
                    ),
                    SwitchListTile(
                      title: const Text('Handle Missing Values'),
                      subtitle: const Text('Fill or remove missing data'),
                      value: handleMissing,
                      onChanged: (v) => setState(() => handleMissing = v),
                    ),
                    if (handleMissing)
                      ListTile(
                        title: const Text('Missing Value Strategy'),
                        trailing: DropdownButton<String>(
                          value: missingStrategy,
                          items: const [
                            DropdownMenuItem(value: 'mean', child: Text('Mean')),
                            DropdownMenuItem(value: 'median', child: Text('Median')),
                            DropdownMenuItem(value: 'mode', child: Text('Mode')),
                            DropdownMenuItem(value: 'drop', child: Text('Drop Rows')),
                          ],
                          onChanged: (v) => setState(() => missingStrategy = v!),
                        ),
                      ),
                    SwitchListTile(
                      title: const Text('Remove Outliers'),
                      subtitle: const Text('Remove statistical outliers (IQR method)'),
                      value: removeOutliers,
                      onChanged: (v) => setState(() => removeOutliers = v),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(context);
                      // Show loading
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (context) => const Center(
                          child: CircularProgressIndicator(),
                        ),
                      );

                      try {
                        final apiClient = ref.read(apiClientProvider);
                        final comprehensiveApi = ComprehensiveApi(apiClient);

                        final result = await comprehensiveApi.cleanDataset(
                          datasetId: datasetId,
                          removeDuplicates: removeDuplicates,
                          handleMissing: handleMissing,
                          missingStrategy: missingStrategy,
                          removeOutliers: removeOutliers,
                        );

                        Navigator.pop(context);

                        if (context.mounted) {
                          _showCleaningResultDialog(context, result);
                        }
                      } catch (e) {
                        Navigator.pop(context);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: ${e.toString()}'),
                              backgroundColor: AppTheme.errorColor,
                            ),
                          );
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Clean Data'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCleaningResultDialog(BuildContext context, Map<String, dynamic> result) {
    final cleaningResult = result['cleaning_result'];
    final improvements = cleaningResult?['improvements'] ?? {};

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.successColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.check_circle, color: AppTheme.successColor),
            ),
            const SizedBox(width: 12),
            const Text('Cleaning Complete'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Improvements Made:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _ImprovementRow(
                icon: Icons.table_rows,
                label: 'Rows Removed',
                value: '${improvements['rows_removed'] ?? 0}',
              ),
              _ImprovementRow(
                icon: Icons.copy_all,
                label: 'Duplicates Removed',
                value: '${improvements['duplicates_removed'] ?? 0}',
              ),
              _ImprovementRow(
                icon: Icons.edit_note,
                label: 'Missing Values Handled',
                value: '${improvements['null_values_handled'] ?? 0}',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.infoColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline, color: AppTheme.infoColor, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result['explanation']?['simple'] ?? 'Data cleaned successfully!',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void _showAnalysisDialog(BuildContext context, WidgetRef ref, String datasetId) {
    String? selectedColumn;

    // Get columns from current dataset
    final dataset = ref.read(currentDatasetProvider);
    final columns = dataset?.columns ?? [];

    if (columns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No columns available for analysis'),
          backgroundColor: AppTheme.warningColor,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.5,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Run Full Analysis',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select target column for prediction (optional):',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                    hint: const Text('Select column to predict'),
                    value: selectedColumn,
                    items: columns.map((col) => DropdownMenuItem(
                      value: col,
                      child: Text(col),
                    )).toList(),
                    onChanged: (value) {
                      selectedColumn = value;
                    },
                  ),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    
                    // Show loading
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('Running comprehensive analysis...'),
                          ],
                        ),
                      ),
                    );

                    try {
                      final apiClient = ref.read(apiClientProvider);
                      final comprehensiveApi = ComprehensiveApi(apiClient);

                      Map<String, dynamic> result;
                      if (selectedColumn != null) {
                        // Run full analysis with prediction
                        result = await comprehensiveApi.generateReport(
                          datasetId: datasetId,
                          includeCleaning: true,
                          includeAnalysis: true,
                          includePrediction: true,
                          targetColumn: selectedColumn,
                        );
                      } else {
                        // Run analysis only
                        result = await comprehensiveApi.analyzeDataset(datasetId);
                      }

                      Navigator.pop(context);

                      if (context.mounted) {
                        _showAnalysisResultDialog(context, result, selectedColumn != null);
                      }
                    } catch (e) {
                      Navigator.pop(context);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error: ${e.toString()}'),
                            backgroundColor: AppTheme.errorColor,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.analytics),
                  label: const Text('Run Analysis'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAnalysisResultDialog(BuildContext context, Map<String, dynamic> result, bool hasPrediction) {
    final report = result['report'];
    final analysis = result['analysis'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.analytics, color: AppTheme.primaryColor),
            SizedBox(width: 12),
            Text('Analysis Complete'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Overview
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dataset Overview',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (report != null) ...[
                        Text('Rows: ${report['sections']?[0]?['content']?['total_rows'] ?? "N/A"}'),
                        Text('Columns: ${report['sections']?[0]?['content']?['total_columns'] ?? "N/A"}'),
                      ] else if (analysis != null) ...[
                        Text('Rows: ${analysis['dataset_overview']?['total_rows'] ?? "N/A"}'),
                        Text('Columns: ${analysis['dataset_overview']?['total_columns'] ?? "N/A"}'),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Key Insights
                if (analysis != null && analysis['insights'] != null) ...[
                  const Text(
                    'Key Insights:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...(analysis['insights'] as List).take(3).map<Widget>((insight) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lightbulb, color: AppTheme.successColor, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              insight['message'] ?? 'Insight found',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )),
                  const SizedBox(height: 16),
                ],

                // Prediction Results
                if (hasPrediction && result['model_selection'] != null) ...[
                  const Text(
                    'ML Model Results:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Best Model: ${result['model_selection']?['best_model'] ?? "N/A"}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          result['model_selection']?['simple_explanation'] ?? '',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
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
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Full report available in Reports section'),
                ),
              );
            },
            child: const Text('View Full Report'),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;

  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _ImprovementRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ImprovementRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, overflow: TextOverflow.ellipsis),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.successColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.successColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
