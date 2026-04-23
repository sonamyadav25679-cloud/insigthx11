/// Utility class for converting data between different formats
class AppDataConverter {
  /// Converts a dynamic list of data to List<Map<String, dynamic>>
  static List<Map<String, dynamic>> toListOfMaps(dynamic data) {
    if (data == null) return [];
    
    if (data is List) {
      return data.map((item) {
        if (item is Map) {
          return Map<String, dynamic>.from(item.map(
            (key, value) => MapEntry(key.toString(), value),
          ));
        }
        return <String, dynamic>{};
      }).toList();
    }
    
    return [];
  }
  
  /// Converts a dynamic map to Map<String, dynamic>
  static Map<String, dynamic> toMap(dynamic data) {
    if (data == null) return {};
    
    if (data is Map) {
      return Map<String, dynamic>.from(data.map(
        (key, value) => MapEntry(key.toString(), value),
      ));
    }
    
    return {};
  }
  
  /// Extracts column names from a list of maps
  static List<String> extractColumnNames(List<Map<String, dynamic>> data) {
    if (data.isEmpty) return [];
    
    final columns = <String>{};
    for (var row in data) {
      columns.addAll(row.keys);
    }
    
    return columns.toList();
  }
  
  /// Gets the data type for each column
  static Map<String, String> getColumnTypes(List<Map<String, dynamic>> data) {
    if (data.isEmpty) return {};
    
    final columnTypes = <String, String>{};
    final columns = extractColumnNames(data);
    
    for (var column in columns) {
      final values = data.map((row) => row[column]).where((v) => v != null).toList();
      
      if (values.isEmpty) {
        columnTypes[column] = 'unknown';
        continue;
      }
      
      // Check if all values are numeric
      bool allNumeric = values.every((v) {
        if (v is num) return true;
        if (v is String) {
          return double.tryParse(v) != null;
        }
        return false;
      });
      
      if (allNumeric) {
        columnTypes[column] = 'number';
        continue;
      }
      
      // Check if all values are dates
      bool allDate = values.every((v) {
        if (v is DateTime) return true;
        if (v is String) {
          return DateTime.tryParse(v) != null;
        }
        return false;
      });
      
      if (allDate) {
        columnTypes[column] = 'datetime';
        continue;
      }
      
      // Default to string
      columnTypes[column] = 'string';
    }
    
    return columnTypes;
  }
}

