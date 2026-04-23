class DatasetModel {
  final String id;
  final String userId;
  final String name;
  final String type;
  final String fileUrl;
  final int rowCount;
  final int columnCount;
  final double qualityScore;
  final String status;
  final DateTime createdAt;
  final DateTime? processedAt;
  final Map<String, dynamic>? metadata;
  final List<String> columns;
  final List<String> numericColumns;
  final List<String> categoricalColumns;
  final int missingValues;
  // Store actual data rows for local processing
  final List<Map<String, dynamic>> data;

  DatasetModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.fileUrl,
    required this.rowCount,
    required this.columnCount,
    required this.qualityScore,
    required this.status,
    required this.createdAt,
    this.processedAt,
    this.metadata,
    this.columns = const [],
    this.numericColumns = const [],
    this.categoricalColumns = const [],
    this.missingValues = 0,
    this.data = const [],
  });

  factory DatasetModel.fromMap(Map<String, dynamic> map) {
    return DatasetModel(
      id: map['id'] ?? '',
      userId: map['user_id'] ?? '',
      name: map['name'] ?? '',
      type: map['type'] ?? '',
      fileUrl: map['file_url'] ?? '',
      rowCount: map['row_count'] ?? 0,
      columnCount: map['column_count'] ?? 0,
      qualityScore: (map['quality_score'] ?? 0.0).toDouble(),
      status: map['status'] ?? 'pending',
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'])
          : DateTime.now(),
      processedAt: map['processed_at'] != null
          ? DateTime.parse(map['processed_at'])
          : null,
      metadata: map['metadata'],
      columns: map['columns'] != null 
          ? List<String>.from(map['columns']) 
          : [],
      numericColumns: map['numeric_columns'] != null 
          ? List<String>.from(map['numeric_columns']) 
          : [],
      categoricalColumns: map['categorical_columns'] != null 
          ? List<String>.from(map['categorical_columns']) 
          : [],
      missingValues: map['missing_values'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'type': type,
      'file_url': fileUrl,
      'row_count': rowCount,
      'column_count': columnCount,
      'quality_score': qualityScore,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'processed_at': processedAt?.toIso8601String(),
      'metadata': metadata,
      'columns': columns,
      'numeric_columns': numericColumns,
      'categorical_columns': categoricalColumns,
      'missing_values': missingValues,
    };
  }

  DatasetModel copyWith({
    String? id,
    String? userId,
    String? name,
    String? type,
    String? fileUrl,
    int? rowCount,
    int? columnCount,
    double? qualityScore,
    String? status,
    DateTime? createdAt,
    DateTime? processedAt,
    Map<String, dynamic>? metadata,
    List<String>? columns,
    List<String>? numericColumns,
    List<String>? categoricalColumns,
    List<Map<String, dynamic>>? data,
  }) {
    return DatasetModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      fileUrl: fileUrl ?? this.fileUrl,
      rowCount: rowCount ?? this.rowCount,
      columnCount: columnCount ?? this.columnCount,
      qualityScore: qualityScore ?? this.qualityScore,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      processedAt: processedAt ?? this.processedAt,
      metadata: metadata ?? this.metadata,
      columns: columns ?? this.columns,
      numericColumns: numericColumns ?? this.numericColumns,
      categoricalColumns: categoricalColumns ?? this.categoricalColumns,
      data: data ?? this.data,
    );
  }

  bool get isPending => status == 'pending';
  bool get isProcessing => status == 'processing';
  bool get isCompleted => status == 'completed';
  bool get isFailed => status == 'failed';

  String get qualityLabel {
    if (qualityScore >= 0.8) return 'High';
    if (qualityScore >= 0.5) return 'Medium';
    return 'Low';
  }

  @override
  String toString() {
    return 'DatasetModel(id: $id, name: $name, type: $type, status: $status)';
  }
}
