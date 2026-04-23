import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dataset_model.dart';

/// Provider for the currently selected/active dataset
final currentDatasetProvider = StateProvider<DatasetModel?>((ref) => null);

/// Provider for list of datasets
final datasetsProvider = StateNotifierProvider<DatasetsNotifier, List<DatasetModel>>((ref) {
  return DatasetsNotifier();
});

class DatasetsNotifier extends StateNotifier<List<DatasetModel>> {
  DatasetsNotifier() : super([]);

  void addDataset(DatasetModel dataset) {
    state = [...state, dataset];
  }

  void updateDataset(DatasetModel dataset) {
    state = state.map((d) => d.id == dataset.id ? dataset : d).toList();
  }

  void removeDataset(String datasetId) {
    state = state.where((d) => d.id != datasetId).toList();
  }

  void clear() {
    state = [];
  }
}
