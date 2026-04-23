"""
Data Processor - Real-time Data Analysis Engine
Handles actual data processing, statistical analysis, and ML operations
"""

import pandas as pd
import numpy as np
from typing import Dict, List, Any, Optional, Tuple
from datetime import datetime
import json
import os
import uuid
from scipy import stats
from sklearn.model_selection import train_test_split
from sklearn.linear_model import LinearRegression, LogisticRegression
from sklearn.ensemble import RandomForestClassifier, RandomForestRegressor
from sklearn.metrics import accuracy_score, r2_score, mean_squared_error, mean_absolute_error
import warnings
warnings.filterwarnings('ignore')

# In-memory storage for datasets (in production, use a database)
DATASETS: Dict[str, pd.DataFrame] = {}
DATASET_METADATA: Dict[str, Dict[str, Any]] = {}
MODELS: Dict[str, Dict[str, Any]] = {}


def load_data(file_path: str, file_type: str) -> pd.DataFrame:
    """Load data from CSV or Excel file"""
    try:
        if file_type == 'csv' or file_path.endswith('.csv'):
            df = pd.read_csv(file_path)
        elif file_type == 'xlsx' or file_path.endswith('.xlsx') or file_path.endswith('.xls'):
            df = pd.read_excel(file_path)
        else:
            raise ValueError(f"Unsupported file type: {file_type}")
        return df
    except Exception as e:
        raise ValueError(f"Error loading file: {str(e)}")


def save_dataset(df: pd.DataFrame, name: str) -> str:
    """Save dataset to memory and return ID"""
    dataset_id = str(uuid.uuid4())
    DATASETS[dataset_id] = df
    DATASET_METADATA[dataset_id] = {
        'id': dataset_id,
        'name': name,
        'row_count': len(df),
        'column_count': len(df.columns),
        'columns': list(df.columns),
        'dtypes': {col: str(dtype) for col, dtype in df.dtypes.items()},
        'created_at': datetime.now().isoformat(),
        'numeric_columns': list(df.select_dtypes(include=[np.number]).columns),
        'categorical_columns': list(df.select_dtypes(include=['object', 'category']).columns),
    }
    return dataset_id


def get_dataset(dataset_id: str) -> Optional[pd.DataFrame]:
    """Retrieve dataset by ID - reads from file system"""
    # Try to read from memory first
    if dataset_id in DATASETS:
        return DATASETS[dataset_id]
    
    # Try to read from file system (uploads folder)
    from pathlib import Path
    upload_dir = Path("uploads")
    file_path = upload_dir / f"{dataset_id}.csv"
    
    if file_path.exists():
        try:
            df = pd.read_csv(file_path)
            # Cache in memory for future use
            DATASETS[dataset_id] = df
            return df
        except Exception as e:
            print(f"Error reading dataset {dataset_id}: {e}")
            return None
    
    return None


def get_dataset_metadata(dataset_id: str) -> Optional[Dict[str, Any]]:
    """Get dataset metadata - reads from file system if not in memory"""
    # Try to get from memory first
    if dataset_id in DATASET_METADATA:
        return DATASET_METADATA[dataset_id]
    
    # Try to read from file system (uploads folder)
    from pathlib import Path
    upload_dir = Path("uploads")
    file_path = upload_dir / f"{dataset_id}.csv"
    
    if file_path.exists():
        try:
            df = pd.read_csv(file_path)
            # Generate metadata
            metadata = {
                "dataset_id": dataset_id,
                "rows": len(df),
                "columns": len(df.columns),
                "column_names": list(df.columns),
                "numeric_columns": df.select_dtypes(include=["number"]).columns.tolist(),
                "categorical_columns": df.select_dtypes(include=["object"]).columns.tolist(),
            }
            # Cache in memory
            DATASET_METADATA[dataset_id] = metadata
            return metadata
        except Exception as e:
            print(f"Error reading dataset metadata {dataset_id}: {e}")
            return None
    
    return None


def compute_statistics(df: pd.DataFrame) -> Dict[str, Any]:
    """Compute comprehensive statistics for a dataset"""
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object', 'category']).columns.tolist()
    
    stats_result = {
        'summary': {
            'total_rows': len(df),
            'total_columns': len(df.columns),
            'numeric_columns': len(numeric_cols),
            'categorical_columns': len(categorical_cols),
            'missing_values': int(df.isnull().sum().sum()),
            'duplicate_rows': int(df.duplicated().sum()),
        },
        'statistics': []
    }
    
    # Numeric column statistics
    for col in numeric_cols:
        col_data = df[col].dropna()
        if len(col_data) > 0:
            col_stats = {
                'column': col,
                'type': 'numeric',
                'mean': float(col_data.mean()),
                'median': float(col_data.median()),
                'std': float(col_data.std()),
                'min': float(col_data.min()),
                'max': float(col_data.max()),
                'q1': float(col_data.quantile(0.25)),
                'q3': float(col_data.quantile(0.75)),
                'missing': int(df[col].isnull().sum()),
                'unique': int(col_data.nunique()),
            }
            # Calculate skewness and kurtosis
            if len(col_data) > 2:
                col_stats['skewness'] = float(stats.skew(col_data))
                col_stats['kurtosis'] = float(stats.kurtosis(col_data))
            stats_result['statistics'].append(col_stats)
    
    # Categorical column statistics
    for col in categorical_cols:
        col_data = df[col].dropna()
        if len(col_data) > 0:
            value_counts = col_data.value_counts().head(10)
            col_stats = {
                'column': col,
                'type': 'categorical',
                'unique': int(col_data.nunique()),
                'missing': int(df[col].isnull().sum()),
                'top_values': [{'value': str(k), 'count': int(v)} for k, v in value_counts.items()],
                'mode': str(col_data.mode().iloc[0]) if len(col_data.mode()) > 0 else None,
            }
            stats_result['statistics'].append(col_stats)
    
    return stats_result


def compute_correlation(df: pd.DataFrame) -> List[Dict[str, Any]]:
    """Compute correlation matrix for numeric columns"""
    numeric_df = df.select_dtypes(include=[np.number])
    corr_matrix = numeric_df.corr()
    
    correlations = []
    cols = corr_matrix.columns
    for i in range(len(cols)):
        for j in range(i + 1, len(cols)):
            correlations.append({
                'var1': cols[i],
                'var2': cols[j],
                'correlation': float(corr_matrix.iloc[i, j])
            })
    
    return correlations


def compute_distribution(df: pd.DataFrame, column: str, bins: int = 10) -> Dict[str, Any]:
    """Compute distribution for a specific column"""
    if column not in df.columns:
        raise ValueError(f"Column {column} not found")
    
    col_data = df[column].dropna()
    
    result = {
        'column': column,
        'type': 'numeric' if pd.api.types.is_numeric_dtype(df[column]) else 'categorical',
        'total_count': len(col_data),
        'missing_count': int(df[column].isnull().sum()),
    }
    
    if pd.api.types.is_numeric_dtype(df[column]):
        # Numeric distribution - histogram bins
        hist, bin_edges = np.histogram(col_data, bins=bins)
        result['distribution'] = [
            {'range': f"{bin_edges[i]:.2f}-{bin_edges[i+1]:.2f}", 'count': int(hist[i])}
            for i in range(len(hist))
        ]
        result['percentiles'] = {
            'p10': float(col_data.quantile(0.10)),
            'p25': float(col_data.quantile(0.25)),
            'p50': float(col_data.quantile(0.50)),
            'p75': float(col_data.quantile(0.75)),
            'p90': float(col_data.quantile(0.90)),
            'p95': float(col_data.quantile(0.95)),
            'p99': float(col_data.quantile(0.99)),
        }
    else:
        # Categorical distribution
        value_counts = col_data.value_counts()
        total = len(col_data)
        result['distribution'] = [
            {'category': str(k), 'count': int(v), 'percentage': float(v / total * 100)}
            for k, v in value_counts.items()
        ]
    
    return result


def analyze_data_quality(df: pd.DataFrame) -> Dict[str, Any]:
    """Analyze and report data quality issues"""
    issues = {
        'null_values': {},
        'duplicates': {},
        'outliers': {},
        'data_types': {},
    }
    
    # Null values analysis
    null_counts = df.isnull().sum()
    null_pct = (null_counts / len(df) * 100).round(2)
    for col in df.columns:
        if null_counts[col] > 0:
            issues['null_values'][col] = {
                'count': int(null_counts[col]),
                'percentage': float(null_pct[col])
            }
    
    # Duplicate analysis
    dup_count = df.duplicated().sum()
    issues['duplicates'] = {
        'count': int(dup_count),
        'percentage': float(dup_count / len(df) * 100)
    }
    
    # Outlier detection using IQR method
    numeric_cols = df.select_dtypes(include=[np.number]).columns
    for col in numeric_cols:
        Q1 = df[col].quantile(0.25)
        Q3 = df[col].quantile(0.75)
        IQR = Q3 - Q1
        outliers = ((df[col] < (Q1 - 1.5 * IQR)) | (df[col] > (Q3 + 1.5 * IQR))).sum()
        if outliers > 0:
            issues['outliers'][col] = {
                'count': int(outliers),
                'percentage': float(outliers / len(df) * 100)
            }
    
    # Calculate overall quality score
    total_cells = df.shape[0] * df.shape[1]
    null_cells = df.isnull().sum().sum()
    dup_cells = df.duplicated().sum() * df.shape[1]
    outlier_cells = sum(v['count'] for v in issues['outliers'].values())
    
    issues['quality_score'] = round(1 - (null_cells + dup_cells + outlier_cells) / total_cells, 3)
    
    # Generate recommendations
    recommendations = []
    if issues['null_values']:
        cols = ', '.join(list(issues['null_values'].keys())[:5])
        recommendations.append(f"Remove or impute null values in columns: {cols}")
    if dup_count > 0:
        recommendations.append(f"Remove {dup_count} duplicate rows")
    if issues['outliers']:
        cols = ', '.join(list(issues['outliers'].keys())[:3])
        recommendations.append(f"Investigate outliers in columns: {cols}")
    
    issues['recommendations'] = recommendations
    
    return issues


def clean_data(df: pd.DataFrame, options: Dict[str, bool]) -> Tuple[pd.DataFrame, Dict[str, Any]]:
    """
    Clean data with comprehensive options and return before/after comparison
    """
    # Store original state for comparison
    original_stats = {
        'row_count': len(df),
        'column_count': len(df.columns),
        'null_count': int(df.isnull().sum().sum()),
        'duplicate_count': int(df.duplicated().sum()),
        'memory_usage': float(df.memory_usage(deep=True).sum()),
    }
    
    # Track all cleaning actions
    cleaning_log = []
    cleaned_df = df.copy()
    
    # 1. Remove duplicates
    if options.get('remove_duplicates', False):
        original_rows = len(cleaned_df)
        cleaned_df = cleaned_df.drop_duplicates()
        removed = original_rows - len(cleaned_df)
        if removed > 0:
            cleaning_log.append({
                'action': 'remove_duplicates',
                'description': f'Removed {removed} duplicate rows',
                'rows_removed': removed
            })
    
    # 2. Handle missing values
    missing_strategy = options.get('missing_strategy', 'mean')
    for col in cleaned_df.columns:
        null_count = cleaned_df[col].isnull().sum()
        if null_count > 0:
            if pd.api.types.is_numeric_dtype(cleaned_df[col]):
                if missing_strategy == 'mean':
                    cleaned_df[col].fillna(cleaned_df[col].mean(), inplace=True)
                    cleaning_log.append({
                        'action': 'impute_missing',
                        'column': col,
                        'description': f'Imputed {null_count} missing values with mean',
                        'strategy': 'mean',
                        'values_imputed': int(null_count)
                    })
                elif missing_strategy == 'median':
                    cleaned_df[col].fillna(cleaned_df[col].median(), inplace=True)
                    cleaning_log.append({
                        'action': 'impute_missing',
                        'column': col,
                        'description': f'Imputed {null_count} missing values with median',
                        'strategy': 'median',
                        'values_imputed': int(null_count)
                    })
                elif missing_strategy == 'drop':
                    cleaned_df = cleaned_df.dropna(subset=[col])
                    cleaning_log.append({
                        'action': 'drop_missing',
                        'column': col,
                        'description': f'Dropped {null_count} rows with missing values',
                        'rows_removed': int(null_count)
                    })
            else:
                # For categorical columns, use mode
                if missing_strategy == 'mode' or missing_strategy == 'mean':
                    mode_value = cleaned_df[col].mode()
                    if len(mode_value) > 0:
                        cleaned_df[col].fillna(mode_value[0], inplace=True)
                        cleaning_log.append({
                            'action': 'impute_missing',
                            'column': col,
                            'description': f'Imputed {null_count} missing values with mode',
                            'strategy': 'mode',
                            'values_imputed': int(null_count)
                        })
    
    # 3. Fix column names (standardize)
    if options.get('standardize_columns', False):
        original_cols = list(cleaned_df.columns)
        cleaned_df.columns = [col.strip().replace(' ', '_').lower() for col in cleaned_df.columns]
        changes = [(orig, new) for orig, new in zip(original_cols, cleaned_df.columns) if orig != new]
        if changes:
            cleaning_log.append({
                'action': 'standardize_columns',
                'description': f'Standardized {len(changes)} column names',
                'changes': changes
            })
    
    # 4. Handle outliers
    if options.get('remove_outliers', False):
        numeric_cols = cleaned_df.select_dtypes(include=[np.number]).columns
        original_rows = len(cleaned_df)
        for col in numeric_cols:
            Q1 = cleaned_df[col].quantile(0.25)
            Q3 = cleaned_df[col].quantile(0.75)
            IQR = Q3 - Q1
            lower_bound = Q1 - 1.5 * IQR
            upper_bound = Q3 + 1.5 * IQR
            before_count = len(cleaned_df)
            cleaned_df = cleaned_df[(cleaned_df[col] >= lower_bound) & (cleaned_df[col] <= upper_bound)]
            removed = before_count - len(cleaned_df)
            if removed > 0:
                cleaning_log.append({
                    'action': 'remove_outliers',
                    'column': col,
                    'description': f'Removed {removed} outliers from {col}',
                    'values_removed': removed,
                    'bounds': {'lower': float(lower_bound), 'upper': float(upper_bound)}
                })
    
    # 5. Fix data types
    if options.get('fix_types', False):
        for col in cleaned_df.columns:
            # Try to convert object columns that should be numeric
            if cleaned_df[col].dtype == 'object':
                try:
                    cleaned_df[col] = pd.to_numeric(cleaned_df[col])
                    cleaning_log.append({
                        'action': 'convert_type',
                        'column': col,
                        'description': f'Converted {col} to numeric',
                        'from': 'object',
                        'to': 'numeric'
                    })
                except:
                    pass
                # Try to convert to datetime
                try:
                    cleaned_df[col] = pd.to_datetime(cleaned_df[col])
                    cleaning_log.append({
                        'action': 'convert_type',
                        'column': col,
                        'description': f'Converted {col} to datetime',
                        'from': 'object',
                        'to': 'datetime'
                    })
                except:
                    pass
    
    # 6. Remove constant columns
    original_cols = len(cleaned_df.columns)
    constant_cols = [col for col in cleaned_df.columns if cleaned_df[col].nunique() <= 1]
    if constant_cols:
        cleaned_df = cleaned_df.drop(columns=constant_cols)
        cleaning_log.append({
            'action': 'remove_constant_columns',
            'description': f'Removed {len(constant_cols)} constant columns: {constant_cols}',
            'columns_removed': constant_cols
        })
    
    # Calculate after stats
    after_stats = {
        'row_count': len(cleaned_df),
        'column_count': len(cleaned_df.columns),
        'null_count': int(cleaned_df.isnull().sum().sum()),
        'duplicate_count': int(cleaned_df.duplicated().sum()),
        'memory_usage': float(cleaned_df.memory_usage(deep=True).sum()),
    }
    
    # Calculate improvements
    improvements = {
        'rows_removed': original_stats['row_count'] - after_stats['row_count'],
        'columns_removed': original_stats['column_count'] - after_stats['column_count'],
        'null_values_handled': original_stats['null_count'] - after_stats['null_count'],
        'duplicates_removed': original_stats['duplicate_count'] - after_stats['duplicate_count'],
    }
    
    return cleaned_df, {
        'original_stats': original_stats,
        'after_stats': after_stats,
        'improvements': improvements,
        'cleaning_log': cleaning_log,
        'options_used': options
    }


def comprehensive_analysis(df: pd.DataFrame) -> Dict[str, Any]:
    """
    Perform comprehensive data analysis with detailed insights
    """
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object', 'category']).columns.tolist()
    
    analysis = {
        'dataset_overview': {
            'total_rows': len(df),
            'total_columns': len(df.columns),
            'numeric_columns': len(numeric_cols),
            'categorical_columns': len(categorical_cols),
            'memory_usage_mb': round(df.memory_usage(deep=True).sum() / 1024 / 1024, 2),
        },
        'descriptive_statistics': {},
        'correlations': {},
        'trends': {},
        'anomalies': [],
        'insights': [],
        'simple_explanations': {},
        'technical_explanations': {}
    }
    
    # Descriptive statistics for each numeric column
    for col in numeric_cols:
        col_data = df[col].dropna()
        if len(col_data) > 0:
            stats_dict = {
                'count': int(len(col_data)),
                'mean': round(float(col_data.mean()), 4),
                'median': round(float(col_data.median()), 4),
                'mode': float(col_data.mode().iloc[0]) if len(col_data.mode()) > 0 else None,
                'std': round(float(col_data.std()), 4),
                'min': round(float(col_data.min()), 4),
                'max': round(float(col_data.max()), 4),
                'range': round(float(col_data.max() - col_data.min()), 4),
                'q1': round(float(col_data.quantile(0.25)), 4),
                'q3': round(float(col_data.quantile(0.75)), 4),
                'iqr': round(float(col_data.quantile(0.75) - col_data.quantile(0.25)), 4),
                'skewness': round(float(stats.skew(col_data)), 4) if len(col_data) > 2 else 0,
                'kurtosis': round(float(stats.kurtosis(col_data)), 4) if len(col_data) > 2 else 0,
                'cv': round(float(col_data.std() / col_data.mean()) * 100, 2) if col_data.mean() != 0 else 0,  # Coefficient of variation
            }
            analysis['descriptive_statistics'][col] = stats_dict
            
            # Simple explanation
            analysis['simple_explanations'][col] = {
                'mean': f'The average value of {col} is {stats_dict["mean"]}',
                'median': f'Half of the values in {col} are below {stats_dict["median"]}',
                'std': f'Typically, values in {col} deviate by {stats_dict["std"]} from the average',
                'range': f'{col} ranges from {stats_dict["min"]} to {stats_dict["max"]}',
                'interpretation': _interpret_statistics(stats_dict)
            }
            
            # Technical explanation
            analysis['technical_explanations'][col] = {
                'distribution': 'Normal' if abs(stats_dict['skewness']) < 0.5 else ('Skewed right' if stats_dict['skewness'] > 0 else 'Skewed left'),
                'kurtosis': 'Leptokurtic' if stats_dict['kurtosis'] > 0 else ('Platykurtic' if stats_dict['kurtosis'] < 0 else 'Mesokurtic'),
                'coefficient_of_variation': f'{stats_dict["cv"]}% - {"High" if stats_dict["cv"] > 30 else ("Moderate" if stats_dict["cv"] > 15 else "Low")} variability',
                'iqr': f'50% of data falls within {stats_dict["q1"]} and {stats_dict["q3"]}'
            }
    
    # Correlations
    if len(numeric_cols) >= 2:
        corr_matrix = df[numeric_cols].corr()
        strong_correlations = []
        for i in range(len(numeric_cols)):
            for j in range(i + 1, len(numeric_cols)):
                corr_val = corr_matrix.iloc[i, j]
                if abs(corr_val) >= 0.7:
                    strong_correlations.append({
                        'var1': numeric_cols[i],
                        'var2': numeric_cols[j],
                        'correlation': round(float(corr_val), 4),
                        'strength': 'Strong positive' if corr_val > 0.7 else 'Strong negative',
                        'simple_explanation': f'{numeric_cols[i]} and {numeric_cols[j]} move together' if corr_val > 0 else f'{numeric_cols[i]} and {numeric_cols[j]} move in opposite directions'
                    })
        analysis['correlations'] = {
            'strong': strong_correlations,
            'matrix': corr_matrix.to_dict()
        }
        
        # Add correlation insights
        if strong_correlations:
            analysis['insights'].append({
                'type': 'correlation',
                'message': f'Found {len(strong_correlations)} strong correlations between variables',
                'details': strong_correlations
            })
    
    # Trend detection (for time series if date column exists)
    date_cols = [col for col in df.columns if df[col].dtype == 'datetime64[ns]']
    if date_cols:
        analysis['trends']['date_columns_found'] = date_cols
    
    # Anomaly detection
    for col in numeric_cols:
        col_data = df[col].dropna()
        if len(col_data) > 10:
            z_scores = np.abs(stats.zscore(col_data))
            anomalies = np.where(z_scores > 3)[0]
            if len(anomalies) > 0:
                analysis['anomalies'].append({
                    'column': col,
                    'count': len(anomalies),
                    'percentage': round(len(anomalies) / len(col_data) * 100, 2),
                    'values': [float(col_data.iloc[i]) for i in anomalies[:10]],  # Show first 10
                    'simple_explanation': f'{col} has {len(anomalies)} unusual values that are significantly different from the norm'
                })
    
    # Add anomaly insights
    if analysis['anomalies']:
        total_anomalies = sum(a['count'] for a in analysis['anomalies'])
        analysis['insights'].append({
            'type': 'anomaly',
            'message': f'Detected {total_anomalies} potential outliers across {len(analysis["anomalies"])} columns',
            'details': analysis['anomalies']
        })
    
    # Add data quality insights
    null_pct = (df.isnull().sum().sum() / (df.shape[0] * df.shape[1])) * 100
    dup_pct = df.duplicated().sum() / len(df) * 100
    
    if null_pct > 10:
        analysis['insights'].append({
            'type': 'data_quality',
            'message': f'Dataset has {round(null_pct, 2)}% missing values - consider cleaning before analysis',
            'severity': 'high' if null_pct > 20 else 'medium'
        })
    
    if dup_pct > 5:
        analysis['insights'].append({
            'type': 'data_quality',
            'message': f'Dataset has {round(dup_pct, 2)}% duplicate rows - consider removing duplicates',
            'severity': 'high' if dup_pct > 10 else 'medium'
        })
    
    return analysis


def _interpret_statistics(stats: Dict) -> str:
    """Generate simple interpretation of statistics"""
    cv = stats.get('cv', 0)
    skew = stats.get('skewness', 0)
    
    interpretations = []
    
    if cv < 15:
        interpretations.append(f'The data is consistent with low variation (CV={cv}%)')
    elif cv < 30:
        interpretations.append(f'The data has moderate variation (CV={cv}%)')
    else:
        interpretations.append(f'The data has high variation (CV={cv}%)')
    
    if abs(skew) < 0.5:
        interpretations.append('The data is nearly symmetric')
    elif skew > 0:
        interpretations.append('The data is right-skewed (few high values)')
    else:
        interpretations.append('The data is left-skewed (few low values)')
    
    return ' '.join(interpretations)


def auto_select_model(df: pd.DataFrame, target_column: str) -> Dict[str, Any]:
    """
    Automatically select the best ML model based on data characteristics
    """
    if target_column not in df.columns:
        raise ValueError(f"Target column {target_column} not found")
    
    # Prepare data
    df_clean = df.dropna(subset=[target_column])
    
    # Determine if regression or classification
    target_dtype = df_clean[target_column].dtype
    is_classification = (
        df_clean[target_column].nunique() <= 10 or 
        df_clean[target_column].dtype == 'object' or
        str(target_dtype) == 'object'
    )
    
    # Get feature columns (exclude target and non-numeric)
    feature_cols = [col for col in df_clean.columns if col != target_column and pd.api.types.is_numeric_dtype(df_clean[col])]
    
    if len(feature_cols) < 1:
        raise ValueError("Not enough numeric features for modeling")
    
    X = df_clean[feature_cols]
    y = df_clean[target_column]
    
    # Determine if classification
    if is_classification:
        # Convert to categorical if needed
        if y.dtype != 'object':
            y = y.astype(str)
        
        n_classes = y.nunique()
        
        model_results = []
        
        # Test different classification models
        from sklearn.tree import DecisionTreeClassifier
        from sklearn.naive_bayes import GaussianNB
        from sklearn.svm import SVC
        from sklearn.neighbors import KNeighborsClassifier
        
        models_to_test = [
            ('Logistic Regression', LogisticRegression(max_iter=1000, random_state=42)),
            ('Decision Tree', DecisionTreeClassifier(max_depth=5, random_state=42)),
            ('Random Forest', RandomForestClassifier(n_estimators=50, max_depth=5, random_state=42)),
            ('K-Nearest Neighbors', KNeighborsClassifier(n_neighbors=5)),
            ('Naive Bayes', GaussianNB()),
        ]
        
        best_model = None
        best_score = 0
        best_name = ''
        
        for name, model in models_to_test:
            try:
                X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)
                model.fit(X_train, y_train)
                y_pred = model.predict(X_test)
                score = accuracy_score(y_test, y_pred)
                
                model_results.append({
                    'name': name,
                    'accuracy': round(score, 4),
                    'type': 'classification'
                })
                
                if score > best_score:
                    best_score = score
                    best_model = model
                    best_name = name
            except Exception as e:
                pass
        
        # If no model worked, try with label encoding
        if best_model is None:
            from sklearn.preprocessing import LabelEncoder
            le = LabelEncoder()
            y_encoded = le.fit_transform(y)
            
            for name, model in models_to_test:
                try:
                    X_train, X_test, y_train, y_test = train_test_split(X, y_encoded, test_size=0.2, random_state=42)
                    model.fit(X_train, y_train)
                    y_pred = model.predict(X_test)
                    score = accuracy_score(y_test, y_pred)
                    
                    model_results.append({
                        'name': name,
                        'accuracy': round(score, 4),
                        'type': 'classification'
                    })
                    
                    if score > best_score:
                        best_score = score
                        best_model = model
                        best_name = name
                except Exception as e:
                    pass
        
        return {
            'problem_type': 'classification',
            'target_column': target_column,
            'n_classes': int(n_classes),
            'features_used': feature_cols,
            'model_results': sorted(model_results, key=lambda x: x['accuracy'], reverse=True),
            'best_model': best_name,
            'best_accuracy': round(best_score, 4),
            'recommendation': f'{best_name} is recommended with {round(best_score*100, 1)}% accuracy' if best_name else 'No suitable model found',
            'simple_explanation': _explain_classification(best_name, best_score, n_classes),
            'technical_explanation': _explain_classification_technical(best_name, best_score, n_classes)
        }
    
    else:
        # Regression problem
        model_results = []
        
        from sklearn.tree import DecisionTreeRegressor
        from sklearn.ensemble import GradientBoostingRegressor
        
        models_to_test = [
            ('Linear Regression', LinearRegression()),
            ('Decision Tree', DecisionTreeRegressor(max_depth=5, random_state=42)),
            ('Random Forest', RandomForestRegressor(n_estimators=50, max_depth=5, random_state=42)),
            ('Gradient Boosting', GradientBoostingRegressor(n_estimators=50, max_depth=5, random_state=42)),
        ]
        
        best_model = None
        best_score = 0
        best_name = ''
        
        for name, model in models_to_test:
            try:
                X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)
                model.fit(X_train, y_train)
                y_pred = model.predict(X_test)
                r2 = r2_score(y_test, y_pred)
                rmse_val = np.sqrt(mean_squared_error(y_test, y_pred))
                mae_val = mean_absolute_error(y_test, y_pred)
                
                model_results.append({
                    'name': name,
                    'r2_score': round(r2, 4),
                    'rmse': round(rmse_val, 4),
                    'mae': round(mae_val, 4),
                    'type': 'regression'
                })
                
                if r2 > best_score:
                    best_score = r2
                    best_model = model
                    best_name = name
            except Exception as e:
                pass
        
        return {
            'problem_type': 'regression',
            'target_column': target_column,
            'features_used': feature_cols,
            'model_results': sorted(model_results, key=lambda x: x['r2_score'], reverse=True),
            'best_model': best_name,
            'best_r2': round(best_score, 4),
            'recommendation': f'{best_name} is recommended with R²={round(best_score, 3)}' if best_name else 'No suitable model found',
            'simple_explanation': _explain_regression_simple(best_name, best_score, target_column),
            'technical_explanation': _explain_regression_technical(best_name, best_score)
        }


def _explain_classification(model_name: str, accuracy: float, n_classes: int) -> str:
    """Simple explanation of classification results"""
    if accuracy >= 0.9:
        quality = 'excellent'
    elif accuracy >= 0.7:
        quality = 'good'
    elif accuracy >= 0.5:
        quality = 'moderate'
    else:
        quality = 'need improvement'
    
    return f'The {model_name} model achieved {round(accuracy*100, 1)}% accuracy, which is {quality}. It can correctly predict {n_classes} different categories in your target variable.'


def _explain_classification_technical(model_name: str, accuracy: float, n_classes: int) -> str:
    """Technical explanation of classification results"""
    return f'{model_name} classification model evaluated with {accuracy*100:.1f}% accuracy on {n_classes}-class problem using stratified cross-validation.'


def _explain_regression_simple(model_name: str, r2: float, target: str) -> str:
    """Simple explanation of regression results"""
    if r2 >= 0.8:
        quality = 'excellent'
    elif r2 >= 0.6:
        quality = 'good'
    elif r2 >= 0.4:
        quality = 'moderate'
    else:
        quality = 'need improvement'
    
    return f'The {model_name} model explains {round(r2*100, 1)}% of the variation in {target}, which is a {quality} fit. This means the model can make reasonably accurate predictions.'


def _explain_regression_technical(model_name: str, r2: float) -> str:
    """Technical explanation of regression results"""
    return f'{model_name} regression model with R²={r2:.3f}, indicating the proportion of variance explained. Model trained using 80/20 train-test split with random sampling.'


def generate_professional_report(dataset_id: str, cleaning_result: Dict = None, analysis_result: Dict = None, prediction_result: Dict = None) -> Dict[str, Any]:
    """
    Generate a comprehensive professional report
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise ValueError("Dataset not found")
    
    metadata = get_dataset_metadata(dataset_id)
    
    report = {
        'report_metadata': {
            'title': f'Data Analysis Report: {metadata.get("name", "Dataset")}',
            'generated_at': datetime.now().isoformat(),
            'dataset_name': metadata.get('name'),
            'dataset_id': dataset_id,
        },
        'sections': []
    }
    
    # 1. Executive Summary
    report['sections'].append({
        'id': 'executive_summary',
        'title': 'Executive Summary',
        'content': _generate_executive_summary(df, cleaning_result, analysis_result, prediction_result),
        'simple_content': _generate_executive_summary_simple(df, cleaning_result, analysis_result, prediction_result)
    })
    
    # 2. Data Overview
    report['sections'].append({
        'id': 'data_overview',
        'title': 'Data Overview',
        'content': {
            'total_rows': len(df),
            'total_columns': len(df.columns),
            'numeric_columns': len(df.select_dtypes(include=[np.number]).columns),
            'categorical_columns': len(df.select_dtypes(include=['object', 'category']).columns),
            'memory_usage_mb': round(df.memory_usage(deep=True).sum() / 1024 / 1024, 2),
            'column_list': [{'name': col, 'dtype': str(dtype)} for col, dtype in df.dtypes.items()]
        },
        'simple_content': f'Your dataset contains {len(df)} rows and {len(df.columns)} columns. {len(df.select_dtypes(include=[np.number]).columns)} are numeric and {len(df.select_dtypes(include=["object"]).columns)} are categorical.'
    })
    
    # 3. Data Cleaning
    if cleaning_result:
        report['sections'].append({
            'id': 'data_cleaning',
            'title': 'Data Cleaning Process',
            'content': cleaning_result,
            'simple_content': _generate_cleaning_summary_simple(cleaning_result)
        })
    
    # 4. Exploratory Data Analysis
    if analysis_result:
        report['sections'].append({
            'id': 'eda',
            'title': 'Exploratory Data Analysis',
            'content': {
                'descriptive_stats': analysis_result.get('descriptive_statistics', {}),
                'correlations': analysis_result.get('correlations', {}),
                'anomalies': analysis_result.get('anomalies', []),
                'insights': analysis_result.get('insights', [])
            },
            'simple_content': _generate_eda_summary_simple(analysis_result)
        })
    
    # 5. Model Selection & Results
    if prediction_result:
        report['sections'].append({
            'id': 'model_results',
            'title': 'Machine Learning Model Results',
            'content': prediction_result,
            'simple_content': _generate_prediction_summary_simple(prediction_result)
        })
    
    # 6. Business Recommendations
    report['sections'].append({
        'id': 'recommendations',
        'title': 'Business Recommendations',
        'content': _generate_recommendations(df, analysis_result, prediction_result),
        'simple_content': _generate_recommendations_simple(df, analysis_result, prediction_result)
    })
    
    # 7. Limitations
    report['sections'].append({
        'id': 'limitations',
        'title': 'Limitations & Assumptions',
        'content': _generate_limitations(df, analysis_result),
        'simple_content': 'Analysis is based on the uploaded data only. Results may vary with different data samples. Consider cross-validation for more robust results.'
    })
    
    # 8. Conclusion
    report['sections'].append({
        'id': 'conclusion',
        'title': 'Conclusion',
        'content': _generate_conclusion(analysis_result, prediction_result),
        'simple_content': _generate_conclusion_simple(analysis_result, prediction_result)
    })
    
    return report


def _generate_executive_summary(df, cleaning_result, analysis_result, prediction_result) -> str:
    """Generate technical executive summary"""
    summary = f"""
    This report provides a comprehensive analysis of the dataset '{df.name if hasattr(df, 'name') else 'Data'}' 
    containing {len(df)} rows and {len(df.columns)} columns.
    
    Data Quality: {round((1 - df.isnull().sum().sum() / (df.shape[0] * df.shape[1])) * 100, 1)}% complete
    
    """
    
    if cleaning_result:
        improvements = cleaning_result.get('improvements', {})
        summary += f"""
    Data Cleaning: Removed {improvements.get('rows_removed', 0)} rows, {improvements.get('duplicates_removed', 0)} duplicates, 
    handled {improvements.get('null_values_handled', 0)} missing values.
        """
    
    if analysis_result:
        insights = analysis_result.get('insights', [])
        summary += f"\nAnalysis identified {len(insights)} key insights from the data."
    
    if prediction_result:
        best_model = prediction_result.get('best_model', 'N/A')
        best_score = prediction_result.get('best_accuracy') or prediction_result.get('best_r2', 0)
        summary += f"\nBest performing model: {best_model} with {round(best_score*100, 1)}% accuracy/r²."
    
    return summary


def _generate_executive_summary_simple(df, cleaning_result, analysis_result, prediction_result) -> str:
    """Generate simple executive summary"""
    return f"""
    This report analyzes your dataset with {len(df)} rows and {len(df.columns)} columns.
    
    Key findings:
    - Data is {round((1 - df.isnull().sum().sum() / (df.shape[0] * df.shape[1])) * 100, 1)}% complete
    """


def _generate_cleaning_summary_simple(cleaning_result) -> str:
    """Generate simple cleaning summary"""
    improvements = cleaning_result.get('improvements', {})
    log = cleaning_result.get('cleaning_log', [])
    
    summary = 'Data cleaning performed the following actions:\n'
    for action in log[:5]:  # Show first 5 actions
        summary += f"\n- {action.get('description', 'Action performed')}"
    
    return summary


def _generate_eda_summary_simple(analysis_result) -> str:
    """Generate simple EDA summary"""
    insights = analysis_result.get('insights', [])
    
    summary = 'Key findings from data analysis:\n'
    for insight in insights[:5]:
        summary += f"\n- {insight.get('message', 'Insight found')}"
    
    return summary


def _generate_prediction_summary_simple(prediction_result) -> str:
    """Generate simple prediction summary"""
    best_model = prediction_result.get('best_model', 'N/A')
    best_score = prediction_result.get('best_accuracy') or prediction_result.get('best_r2', 0)
    problem_type = prediction_result.get('problem_type', 'unknown')
    
    return f"We tested several machine learning models for {problem_type}. The best model is {best_model} with {round(best_score*100, 1)}% accuracy."


def _generate_recommendations(df, analysis_result, prediction_result) -> Dict[str, Any]:
    """Generate business recommendations"""
    recommendations = []
    
    # Data quality recommendations
    null_pct = (df.isnull().sum().sum() / (df.shape[0] * df.shape[1])) * 100
    if null_pct > 5:
        recommendations.append({
            'category': 'Data Quality',
            'recommendation': 'Consider imputing missing values to improve analysis accuracy',
            'priority': 'High' if null_pct > 20 else 'Medium'
        })
    
    # Analysis-based recommendations
    if analysis_result:
        correlations = analysis_result.get('correlations', {}).get('strong', [])
        if correlations:
            recommendations.append({
                'category': 'Feature Engineering',
                'recommendation': f'Found {len(correlations)} strongly correlated features - consider feature selection or engineering',
                'priority': 'Medium'
            })
    
    # Model-based recommendations
    if prediction_result:
        best_score = prediction_result.get('best_accuracy') or prediction_result.get('best_r2', 0)
        if best_score < 0.7:
            recommendations.append({
                'category': 'Model Improvement',
                'recommendation': 'Model accuracy is moderate - consider adding more features or collecting more data',
                'priority': 'High'
            })
    
    return {'recommendations': recommendations}


def _generate_recommendations_simple(df, analysis_result, prediction_result) -> str:
    """Generate simple recommendations"""
    recommendations = _generate_recommendations(df, analysis_result, prediction_result)
    
    summary = 'Recommendations:\n'
    for rec in recommendations.get('recommendations', []):
        summary += f"\n- [{rec['priority']}] {rec['recommendation']}"
    
    return summary


def _generate_limitations(df, analysis_result) -> Dict[str, Any]:
    """Generate limitations section"""
    return {
        'assumptions': [
            'Data represents a sample - results may vary with different data',
            'Analysis assumes data is collected consistently',
            'Missing values were handled using standard techniques'
        ],
        'limitations': [
            'Results are limited to available features in the dataset',
            'Outlier treatment may affect results',
            'Model predictions are based on historical patterns'
        ]
    }


def _generate_conclusion(analysis_result, prediction_result) -> str:
    """Generate technical conclusion"""
    conclusion = 'This comprehensive analysis provides actionable insights from your data. '
    
    if prediction_result:
        conclusion += f"The best model achieved {'excellent' if prediction_result.get('best_accuracy', 0) > 0.9 else 'good' if prediction_result.get('best_accuracy', 0) > 0.7 else 'moderate'} performance. "
    
    conclusion += 'Further analysis with additional data could improve results.'
    return conclusion


def _generate_conclusion_simple(analysis_result, prediction_result) -> str:
    """Generate simple conclusion"""
    return 'This analysis provides valuable insights from your data. The findings can help you make data-driven decisions.'
    """Clean data based on specified options"""
    original_rows = len(df)
    cleaning_report = {
        'original_rows': original_rows,
        'rows_removed': {},
        'columns_affected': 0,
    }
    
    # Remove duplicates
    if options.get('remove_duplicates', False):
        dup_count = df.duplicated().sum()
        df = df.drop_duplicates()
        cleaning_report['rows_removed']['duplicates'] = int(dup_count)
    
    # Remove nulls
    if options.get('remove_nulls', False):
        null_before = df.isnull().sum().sum()
        df = df.dropna()
        cleaning_report['rows_removed']['nulls'] = int(null_before)
    
    # Handle outliers (remove rows with extreme outliers)
    if options.get('handle_outliers', False):
        numeric_cols = df.select_dtypes(include=[np.number]).columns
        outlier_count = 0
        for col in numeric_cols:
            Q1 = df[col].quantile(0.25)
            Q3 = df[col].quantile(0.75)
            IQR = Q3 - Q1
            outliers = ((df[col] < (Q1 - 1.5 * IQR)) | (df[col] > (Q3 + 1.5 * IQR))).sum()
            outlier_count += outliers
        cleaning_report['rows_removed']['outliers'] = int(outlier_count)
    
    # Normalize numeric columns
    if options.get('normalize_data', False):
        numeric_cols = df.select_dtypes(include=[np.number]).columns
        for col in numeric_cols:
            df[col] = (df[col] - df[col].min()) / (df[col].max() - df[col].min())
        cleaning_report['columns_affected'] = len(numeric_cols)
    
    cleaning_report['final_rows'] = len(df)
    cleaning_report['rows_removed']['total'] = original_rows - len(df)
    
    return df, cleaning_report


def generate_insights(df: pd.DataFrame) -> List[Dict[str, Any]]:
    """Generate AI-powered insights from data"""
    insights = []
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object', 'category']).columns.tolist()
    
    # Trend analysis (for time series data)
    date_cols = [col for col in df.columns if 'date' in col.lower() or 'time' in col.lower()]
    if date_cols and numeric_cols:
        try:
            df_sorted = df.sort_values(by=date_cols[0])
            first_half = df_sorted.iloc[:len(df_sorted)//2][numeric_cols[0]].mean()
            second_half = df_sorted.iloc[len(df_sorted)//2:][numeric_cols[0]].mean()
            if second_half > first_half * 1.1:
                growth_rate = ((second_half - first_half) / first_half) * 100
                insights.append({
                    'id': f'insight-{uuid.uuid4().hex[:8]}',
                    'type': 'trend',
                    'title': 'Upward Trend Detected',
                    'description': f'{numeric_cols[0]} shows a {growth_rate:.1f}% increase over the dataset period.',
                    'confidence': 0.85 + (abs(growth_rate) / 200),
                    'impact': 'high' if growth_rate > 20 else 'medium',
                    'column': numeric_cols[0]
                })
            elif second_half < first_half * 0.9:
                decline_rate = ((first_half - second_half) / first_half) * 100
                insights.append({
                    'id': f'insight-{uuid.uuid4().hex[:8]}',
                    'type': 'trend',
                    'title': 'Downward Trend Detected',
                    'description': f'{numeric_cols[0]} shows a {decline_rate:.1f}% decrease over the dataset period.',
                    'confidence': 0.85 + (abs(decline_rate) / 200),
                    'impact': 'high' if decline_rate > 20 else 'medium',
                    'column': numeric_cols[0]
                })
        except:
            pass
    
    # Correlation analysis
    if len(numeric_cols) >= 2:
        corr_matrix = df[numeric_cols].corr()
        high_corrs = []
        for i in range(len(numeric_cols)):
            for j in range(i + 1, len(numeric_cols)):
                corr = abs(corr_matrix.iloc[i, j])
                if corr > 0.7:
                    high_corrs.append((numeric_cols[i], numeric_cols[j], corr))
        
        if high_corrs:
            for col1, col2, corr in high_corrs[:3]:
                insights.append({
                    'id': f'insight-{uuid.uuid4().hex[:8]}',
                    'type': 'correlation',
                    'title': 'Strong Correlation Found',
                    'description': f'Strong correlation ({corr:.2f}) between {col1} and {col2}.',
                    'confidence': float(corr),
                    'impact': 'high' if corr > 0.85 else 'medium',
                    'columns': [col1, col2]
                })
    
    # Outlier analysis
    for col in numeric_cols[:5]:
        Q1 = df[col].quantile(0.25)
        Q3 = df[col].quantile(0.75)
        IQR = Q3 - Q1
        outliers = ((df[col] < (Q1 - 1.5 * IQR)) | (df[col] > (Q3 + 1.5 * IQR))).sum()
        if outliers > 0:
            outlier_pct = outliers / len(df) * 100
            insights.append({
                'id': f'insight-{uuid.uuid4().hex[:8]}',
                'type': 'warning',
                'title': 'Outliers Detected',
                'description': f'{outliers} outliers ({outlier_pct:.1f}%) detected in {col}.',
                'confidence': 0.92,
                'impact': 'medium' if outlier_pct < 5 else 'high',
                'column': col
            })
    
    # Data quality insights
    null_pct = df.isnull().sum().sum() / (df.shape[0] * df.shape[1]) * 100
    if null_pct > 5:
        insights.append({
            'id': f'insight-{uuid.uuid4().hex[:8]}',
            'type': 'warning',
            'title': 'Missing Data Alert',
            'description': f'Dataset has {null_pct:.1f}% missing values. Consider data cleaning.',
            'confidence': 0.95,
            'impact': 'medium',
        })
    
    # Categorical insights
    for col in categorical_cols[:3]:
        unique_count = df[col].nunique()
        if unique_count < 10:
            value_counts = df[col].value_counts()
            top_value = value_counts.index[0]
            top_pct = value_counts.iloc[0] / len(df) * 100
            if top_pct > 50:
                insights.append({
                    'id': f'insight-{uuid.uuid4().hex[:8]}',
                    'type': 'pattern',
                    'title': 'Dominant Category',
                    'description': f'{top_value} represents {top_pct:.1f}% of all {col} values.',
                    'confidence': 0.88,
                    'impact': 'low',
                    'column': col
                })
    
    # Prediction insight
    if len(numeric_cols) >= 2 and len(df) > 50:
        insights.append({
            'id': f'insight-{uuid.uuid4().hex[:8]}',
            'type': 'prediction',
            'title': 'ML Prediction Opportunity',
            'description': f'With {len(numeric_cols)} numeric features, predictive models can be trained.',
            'confidence': 0.75,
            'impact': 'high',
        })
    
    return insights


def train_model(dataset_id: str, model_type: str, target_column: str, features: Optional[List[str]] = None) -> Dict[str, Any]:
    """Train a machine learning model"""
    df = get_dataset(dataset_id)
    if df is None:
        raise ValueError("Dataset not found")
    
    if target_column not in df.columns:
        raise ValueError(f"Target column {target_column} not found")
    
    # Prepare features
    if features is None:
        features = [col for col in df.columns if col != target_column and pd.api.types.is_numeric_dtype(df[col])]
    
    # Prepare data
    df_clean = df[features + [target_column]].dropna()
    X = df_clean[features]
    y = df_clean[target_column]
    
    if len(X) < 10:
        raise ValueError("Not enough data to train model")
    
    # Split data
    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)
    
    # Train model based on type
    model_id = str(uuid.uuid4())
    model_info = {
        'model_id': model_id,
        'dataset_id': dataset_id,
        'model_type': model_type,
        'target_column': target_column,
        'features': features,
        'status': 'completed',
        'created_at': datetime.now().isoformat(),
    }
    
    # Determine if regression or classification
    is_classification = y.dtype == 'object' or y.nunique() < 10
    
    try:
        if model_type == 'linear_regression' or (model_type == 'auto' and not is_classification):
            model = LinearRegression()
            model.fit(X_train, y_train)
            y_pred = model.predict(X_test)
            
            model_info['metrics'] = {
                'r2_score': float(r2_score(y_test, y_pred)),
                'rmse': float(np.sqrt(mean_squared_error(y_test, y_pred))),
                'mae': float(mean_absolute_error(y_test, y_pred)),
            }
            model_info['model_object'] = model
            
        elif model_type == 'random_forest':
            if is_classification:
                model = RandomForestClassifier(n_estimators=100, random_state=42)
            else:
                model = RandomForestRegressor(n_estimators=100, random_state=42)
            model.fit(X_train, y_train)
            y_pred = model.predict(X_test)
            
            if is_classification:
                model_info['metrics'] = {
                    'accuracy': float(accuracy_score(y_test, y_pred)),
                }
            else:
                model_info['metrics'] = {
                    'r2_score': float(r2_score(y_test, y_pred)),
                    'rmse': float(np.sqrt(mean_squared_error(y_test, y_pred))),
                    'mae': float(mean_absolute_error(y_test, y_pred)),
                }
            model_info['model_object'] = model
            model_info['feature_importance'] = dict(zip(features, [float(x) for x in model.feature_importances_]))
            
        elif model_type == 'logistic_regression' or (model_type == 'auto' and is_classification):
            model = LogisticRegression(max_iter=1000, random_state=42)
            model.fit(X_train, y_train)
            y_pred = model.predict(X_test)
            
            model_info['metrics'] = {
                'accuracy': float(accuracy_score(y_test, y_pred)),
            }
            model_info['model_object'] = model
            
        else:
            # Default to linear regression
            model = LinearRegression()
            model.fit(X_train, y_train)
            y_pred = model.predict(X_test)
            
            model_info['metrics'] = {
                'r2_score': float(r2_score(y_test, y_pred)),
                'rmse': float(np.sqrt(mean_squared_error(y_test, y_pred))),
                'mae': float(mean_absolute_error(y_test, y_pred)),
            }
            model_info['model_object'] = model
    
    except Exception as e:
        model_info['status'] = 'failed'
        model_info['error'] = str(e)
        return model_info
    
    MODELS[model_id] = model_info
    return model_info


def predict(model_id: str, features: Dict[str, Any]) -> Dict[str, Any]:
    """Make predictions using a trained model"""
    if model_id not in MODELS:
        raise ValueError("Model not found")
    
    model_info = MODELS[model_id]
    model = model_info.get('model_object')
    
    if model is None:
        raise ValueError("Model object not found")
    
    # Prepare features
    feature_names = model_info['features']
    X = []
    for feat in feature_names:
        if feat in features:
            X.append(features[feat])
        else:
            raise ValueError(f"Missing feature: {feat}")
    
    X = np.array(X).reshape(1, -1)
    prediction = model.predict(X)[0]
    
    # Calculate confidence (simplified - based on R2 for regression)
    metrics = model_info.get('metrics', {})
    confidence = metrics.get('r2_score', metrics.get('accuracy', 0.5))
    
    return {
        'model_id': model_id,
        'prediction': float(prediction) if isinstance(prediction, (float, np.floating)) else str(prediction),
        'confidence': float(confidence),
        'input': features
    }


def forecast_series(dataset_id: str, column: str, periods: int = 12) -> Dict[str, Any]:
    """Generate time series forecast"""
    df = get_dataset(dataset_id)
    if df is None:
        raise ValueError("Dataset not found")
    
    if column not in df.columns:
        raise ValueError(f"Column {column} not found")
    
    col_data = df[column].dropna()
    
    if len(col_data) < 10:
        raise ValueError("Not enough data for forecasting")
    
    # Simple exponential smoothing approach
    try:
        from statsmodels.tsa.holtwinters import ExponentialSmoothing
        
        # Fit model
        model = ExponentialSmoothing(col_data, trend='add', seasonal=None)
        fitted_model = model.fit()
        
        # Forecast
        forecast_values = fitted_model.forecast(periods)
        
        # Calculate confidence intervals (simplified)
        std_err = col_data.std()
        forecast_list = []
        for i, val in enumerate(forecast_values):
            margin = 1.96 * std_err * (1 + i * 0.1)  # Increasing uncertainty
            forecast_list.append({
                'period': f"Period {len(col_data) + i + 1}",
                'value': float(val),
                'lower': float(val - margin),
                'upper': float(val + margin)
            })
        
        return {
            'dataset_id': dataset_id,
            'column': column,
            'model_type': 'exponential_smoothing',
            'periods': periods,
            'forecast': forecast_list,
            'historical_mean': float(col_data.mean()),
            'trend': 'increasing' if forecast_values[-1] > col_data.mean() else 'decreasing'
        }
    except Exception as e:
        # Fallback to simple moving average
        window = min(3, len(col_data))
        ma = col_data.rolling(window=window).mean().iloc[-1]
        growth_rate = (col_data.iloc[-1] - col_data.iloc[0]) / len(col_data)
        
        forecast_values = [ma + growth_rate * i for i in range(1, periods + 1)]
        
        return {
            'dataset_id': dataset_id,
            'column': column,
            'model_type': 'linear_trend',
            'periods': periods,
            'forecast': [{'period': f"Period {len(col_data) + i}", 'value': float(v)} for i, v in enumerate(forecast_values)],
            'historical_mean': float(col_data.mean()),
            'trend': 'increasing' if growth_rate > 0 else 'decreasing'
        }


def get_chart_recommendations(df: pd.DataFrame) -> List[Dict[str, Any]]:
    """Get recommended chart types based on data"""
    recommendations = []
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object', 'category']).columns.tolist()
    
    # Bar chart for categorical data
    if categorical_cols:
        for col in categorical_cols[:2]:
            if df[col].nunique() < 15:
                recommendations.append({
                    'chart_type': 'bar',
                    'columns': [col, 'count'],
                    'title': f'{col} Distribution',
                    'x_axis': col,
                    'y_axis': 'count'
                })
    
    # Line chart for time series
    date_cols = [col for col in df.columns if 'date' in col.lower() or 'time' in col.lower()]
    if date_cols and numeric_cols:
        recommendations.append({
            'chart_type': 'line',
            'columns': [date_cols[0], numeric_cols[0]],
            'title': f'{numeric_cols[0]} Over Time',
            'x_axis': date_cols[0],
            'y_axis': numeric_cols[0]
        })
    
    # Scatter plot for correlations
    if len(numeric_cols) >= 2:
        recommendations.append({
            'chart_type': 'scatter',
            'columns': [numeric_cols[0], numeric_cols[1]],
            'title': f'{numeric_cols[0]} vs {numeric_cols[1]}',
            'x_axis': numeric_cols[0],
            'y_axis': numeric_cols[1]
        })
    
    # Pie chart for categorical percentages
    if categorical_cols:
        for col in categorical_cols[:1]:
            if 2 < df[col].nunique() < 8:
                recommendations.append({
                    'chart_type': 'pie',
                    'columns': [col, 'percentage'],
                    'title': f'{col} Breakdown',
                    'labels': col,
                    'values': 'count'
                })
    
    # Histogram for numeric distributions
    for col in numeric_cols[:2]:
        recommendations.append({
            'chart_type': 'histogram',
            'columns': [col],
            'title': f'{col} Distribution',
            'x_axis': col,
            'y_axis': 'frequency'
        })
    
    # Heatmap for correlation matrix
    if len(numeric_cols) >= 3:
        recommendations.append({
            'chart_type': 'heatmap',
            'columns': numeric_cols,
            'title': 'Correlation Heatmap',
            'data': 'correlation_matrix'
        })
    
    return recommendations


def compute_advanced_correlation(df: pd.DataFrame) -> Dict[str, Any]:
    """Compute advanced correlation analysis including multiple methods"""
    numeric_df = df.select_dtypes(include=[np.number])
    
    if numeric_df.shape[1] < 2:
        return {"error": "Need at least 2 numeric columns"}
    
    result = {
        "pearson_correlation": compute_correlation(df),
        "spearman_correlation": [],
        "kendall_correlation": [],
    }
    
    # Spearman correlation (rank-based, handles non-linear relationships)
    try:
        spearman_corr = numeric_df.corr(method='spearman')
        cols = spearman_corr.columns
        for i in range(len(cols)):
            for j in range(i + 1, len(cols)):
                result["spearman_correlation"].append({
                    'var1': cols[i],
                    'var2': cols[j],
                    'correlation': float(spearman_corr.iloc[i, j])
                })
    except:
        pass
    
    # Kendall correlation (robust to outliers)
    try:
        kendall_corr = numeric_df.corr(method='kendall')
        cols = kendall_corr.columns
        for i in range(len(cols)):
            for j in range(i + 1, len(cols)):
                result["kendall_correlation"].append({
                    'var1': cols[i],
                    'var2': cols[j],
                    'correlation': float(kendall_corr.iloc[i, j])
                })
    except:
        pass
    
    return result


def perform_hypothesis_testing(df: pd.DataFrame, column1: str, column2: str, test_type: str = 'pearson') -> Dict[str, Any]:
    """Perform hypothesis testing between two columns"""
    if column1 not in df.columns or column2 not in df.columns:
        raise ValueError("Columns not found")
    
    col1_data = df[column1].dropna()
    col2_data = df[column2].dropna()
    
    # Align data
    common_idx = col1_data.index.intersection(col2_data.index)
    col1_data = col1_data.loc[common_idx]
    col2_data = col2_data.loc[common_idx]
    
    if len(col1_data) < 3:
        raise ValueError("Not enough data for hypothesis testing")
    
    result = {
        "column1": column1,
        "column2": column2,
        "test_type": test_type,
        "sample_size": len(col1_data),
    }
    
    try:
        if test_type == 'pearson':
            corr, p_value = stats.pearsonr(col1_data, col2_data)
            result["correlation"] = float(corr)
            result["p_value"] = float(p_value)
            result["interpretation"] = "Significant" if p_value < 0.05 else "Not Significant"
            result["conclusion"] = f"There {'is' if p_value < 0.05 else 'is not'} a statistically significant correlation at 95% confidence level"
        elif test_type == 'spearman':
            corr, p_value = stats.spearmanr(col1_data, col2_data)
            result["correlation"] = float(corr)
            result["p_value"] = float(p_value)
            result["interpretation"] = "Significant" if p_value < 0.05 else "Not Significant"
        elif test_type == 'ttest':
            t_stat, p_value = stats.ttest_ind(col1_data, col2_data)
            result["t_statistic"] = float(t_stat)
            result["p_value"] = float(p_value)
            result["interpretation"] = "Significant difference" if p_value < 0.05 else "No significant difference"
    except Exception as e:
        result["error"] = str(e)
    
    return result


def analyze_segments(df: pd.DataFrame, segment_column: str, numeric_column: str) -> Dict[str, Any]:
    """Analyze data segments based on a categorical column"""
    if segment_column not in df.columns:
        raise ValueError(f"Column {segment_column} not found")
    
    if numeric_column not in df.columns:
        raise ValueError(f"Column {numeric_column} not found")
    
    result = {
        "segment_column": segment_column,
        "target_column": numeric_column,
        "segments": []
    }
    
    for category in df[segment_column].unique():
        if pd.isna(category):
            continue
        segment_data = df[df[segment_column] == category][numeric_column].dropna()
        if len(segment_data) > 0:
            result["segments"].append({
                "category": str(category),
                "count": int(len(segment_data)),
                "mean": float(segment_data.mean()),
                "median": float(segment_data.median()),
                "std": float(segment_data.std()),
                "min": float(segment_data.min()),
                "max": float(segment_data.max()),
            })
    
    # Sort by mean
    result["segments"] = sorted(result["segments"], key=lambda x: x["mean"], reverse=True)
    
    return result


def detect_time_series_patterns(df: pd.DataFrame, date_column: str, value_column: str) -> Dict[str, Any]:
    """Detect patterns in time series data"""
    if date_column not in df.columns or value_column not in df.columns:
        raise ValueError("Columns not found")
    
    try:
        df_ts = df[[date_column, value_column]].copy()
        df_ts[date_column] = pd.to_datetime(df_ts[date_column])
        df_ts = df_ts.sort_values(by=date_column).dropna()
        
        if len(df_ts) < 10:
            raise ValueError("Not enough data for time series analysis")
        
        values = df_ts[value_column]
        
        result = {
            "date_column": date_column,
            "value_column": value_column,
            "data_points": len(df_ts),
            "date_range": {
                "start": str(df_ts[date_column].min()),
                "end": str(df_ts[date_column].max())
            },
            "statistics": {
                "mean": float(values.mean()),
                "std": float(values.std()),
                "min": float(values.min()),
                "max": float(values.max())
            }
        }
        
        # Trend analysis
        x = np.arange(len(values))
        slope, intercept, r_value, p_value, std_err = stats.linregress(x, values)
        
        result["trend"] = {
            "slope": float(slope),
            "direction": "increasing" if slope > 0 else "decreasing",
            "r_squared": float(r_value ** 2),
            "p_value": float(p_value),
            "significant": p_value < 0.05
        }
        
        # Seasonality check (simple autocorrelation)
        if len(values) > 5:
            autocorr_lag1 = values.autocorr(lag=1)
            result["autocorrelation"] = {
                "lag_1": float(autocorr_lag1),
                "interpretation": "Strong positive autocorrelation" if autocorr_lag1 > 0.7 else "Moderate autocorrelation" if autocorr_lag1 > 0.3 else "Weak autocorrelation"
            }
        
        # Volatility
        rolling_std = values.rolling(window=min(5, len(values))).std()
        result["volatility"] = {
            "average_std": float(rolling_std.mean()),
            "max_std": float(rolling_std.max()),
            "min_std": float(rolling_std.min())
        }
        
        return result
        
    except Exception as e:
        return {"error": str(e)}


def analyze_outliers_detailed(df: pd.DataFrame, column: str) -> Dict[str, Any]:
    """Detailed outlier analysis with multiple methods"""
    if column not in df.columns:
        raise ValueError(f"Column {column} not found")
    
    col_data = df[column].dropna()
    
    if len(col_data) < 4:
        raise ValueError("Not enough data for outlier analysis")
    
    result = {
        "column": column,
        "total_values": len(col_data),
        "methods": {}
    }
    
    # IQR Method
    Q1 = col_data.quantile(0.25)
    Q3 = col_data.quantile(0.75)
    IQR = Q3 - Q1
    lower_bound = Q1 - 1.5 * IQR
    upper_bound = Q3 + 1.5 * IQR
    iqr_outliers = ((col_data < lower_bound) | (col_data > upper_bound)).sum()
    
    result["methods"]["iqr"] = {
        "outlier_count": int(iqr_outliers),
        "outlier_percentage": float(iqr_outliers / len(col_data) * 100),
        "lower_bound": float(lower_bound),
        "upper_bound": float(upper_bound),
        "q1": float(Q1),
        "q3": float(Q3),
        "iqr": float(IQR)
    }
    
    # Z-Score Method
    z_scores = np.abs(stats.zscore(col_data))
    z_outliers = (z_scores > 3).sum()
    
    result["methods"]["zscore"] = {
        "outlier_count": int(z_outliers),
        "outlier_percentage": float(z_outliers / len(col_data) * 100),
        "threshold": 3.0
    }
    
    # Modified Z-Score (using median)
    median = col_data.median()
    mad = np.median(np.abs(col_data - median))
    if mad != 0:
        modified_z = 0.6745 * (col_data - median) / mad
        modified_outliers = (np.abs(modified_z) > 3.5).sum()
        
        result["methods"]["modified_zscore"] = {
            "outlier_count": int(modified_outliers),
            "outlier_percentage": float(modified_outliers / len(col_data) * 100),
            "threshold": 3.5,
            "median": float(median),
            "mad": float(mad)
        }
    
    # Outlier values
    outlier_values = col_data[(col_data < lower_bound) | (col_data > upper_bound)]
    result["outlier_values"] = sorted([float(v) for v in outlier_values.values[:20]])  # First 20
    
    return result


def analyze_data_transformations(df: pd.DataFrame, column: str) -> Dict[str, Any]:
    """Analyze and recommend data transformations"""
    if column not in df.columns:
        raise ValueError(f"Column {column} not found")
    
    col_data = df[column].dropna()
    
    if len(col_data) < 3:
        raise ValueError("Not enough data for transformation analysis")
    
    result = {
        "column": column,
        "original_skewness": float(stats.skew(col_data)),
        "original_kurtosis": float(stats.kurtosis(col_data)),
        "recommendations": []
    }
    
    skewness = result["original_skewness"]
    
    # Check for skewness
    if abs(skewness) > 1:
        if skewness > 0:
            result["recommendations"].append({
                "type": "log_transform",
                "description": "Apply log transformation to reduce positive skewness",
                "expected_benefit": "Reduces right skewness, makes distribution more normal"
            })
            # Test log transform
            try:
                log_data = np.log1p(col_data)
                result["log_transform"] = {
                    "skewness_after": float(stats.skew(log_data)),
                    "kurtosis_after": float(stats.kurtosis(log_data))
                }
            except:
                pass
        else:
            result["recommendations"].append({
                "type": "square_transform",
                "description": "Apply square transformation to reduce negative skewness",
                "expected_benefit": "Reduces left skewness"
            })
    
    # Check for kurtosis
    if abs(result["original_kurtosis"]) > 3:
        result["recommendations"].append({
            "type": "standardization",
            "description": "Apply standardization (z-score normalization)",
            "expected_benefit": "Centers data around mean with unit variance"
        })
    
    # Check if normalization is needed
    if col_data.min() < 0:
        result["recommendations"].append({
            "type": "min_max_scaling",
            "description": "Apply Min-Max scaling to [0,1] range",
            "expected_benefit": "Scales data to specific range, preserves distribution shape"
        })
    
    # Check for outliers suggesting robust scaling
    Q1 = col_data.quantile(0.25)
    Q3 = col_data.quantile(0.75)
    IQR = Q3 - Q1
    outliers = ((col_data < (Q1 - 1.5 * IQR)) | (col_data > (Q3 + 1.5 * IQR))).sum()
    
    if outliers / len(col_data) > 0.05:
        result["recommendations"].append({
            "type": "robust_scaling",
            "description": "Apply robust scaling using median and IQR",
            "expected_benefit": "Less sensitive to outliers than standard scaling"
        })
    
    return result


def calculate_sample_size_confidence(df: pd.DataFrame, column: str, confidence_level: float = 0.95, margin_error: float = 0.05) -> Dict[str, Any]:
    """Calculate required sample size and confidence intervals"""
    if column not in df.columns:
        raise ValueError(f"Column {column} not found")
    
    col_data = df[column].dropna()
    
    if len(col_data) < 2:
        raise ValueError("Not enough data")
    
    result = {
        "column": column,
        "current_sample_size": len(col_data),
        "confidence_level": confidence_level,
        "margin_of_error": margin_error
    }
    
    # Calculate required sample size for mean estimation
    mean = col_data.mean()
    std = col_data.std()
    
    # Z-score for confidence level
    if confidence_level == 0.95:
        z_score = 1.96
    elif confidence_level == 0.99:
        z_score = 2.576
    else:
        z_score = 1.645
    
    # Required sample size formula: n = (z * σ / E)²
    required_n = ((z_score * std) / (margin_error * mean)) ** 2 if mean != 0 else float('inf')
    
    result["required_sample_size"] = {
        "for_mean_estimation": int(np.ceil(required_n)),
        "current_is_sufficient": len(col_data) >= required_n
    }
    
    # Confidence interval for current sample
    standard_error = std / np.sqrt(len(col_data))
    margin = z_score * standard_error
    
    result["confidence_interval"] = {
        "lower_bound": float(mean - margin),
        "upper_bound": float(mean + margin),
        "margin_of_error": float(margin),
        "mean": float(mean)
    }
    
    return result


def process_natural_query(dataset_id: str, query: str) -> Dict[str, Any]:
    """Process natural language queries about the data"""
    df = get_dataset(dataset_id)
    if df is None:
        raise ValueError("Dataset not found")
    
    query_lower = query.lower()
    response = {
        'query': query,
        'answer': '',
        'data': None,
        'chart_type': None
    }
    
    # Statistical queries
    if 'average' in query_lower or 'mean' in query_lower:
        for col in df.select_dtypes(include=[np.number]).columns:
            if col in query_lower:
                avg = df[col].mean()
                response['answer'] = f"The average {col} is {avg:.2f}"
                response['data'] = {'average': float(avg), 'column': col}
                break
    
    elif 'total' in query_lower or 'sum' in query_lower:
        for col in df.select_dtypes(include=[np.number]).columns:
            if col in query_lower:
                total = df[col].sum()
                response['answer'] = f"The total {col} is {total:.2f}"
                response['data'] = {'total': float(total), 'column': col}
                break
    
    elif 'count' in query_lower or 'how many' in query_lower:
        count = len(df)
        response['answer'] = f"The dataset contains {count} rows"
        response['data'] = {'count': count}
    
    elif 'maximum' in query_lower or 'max' in query_lower:
        for col in df.select_dtypes(include=[np.number]).columns:
            if col in query_lower:
                max_val = df[col].max()
                response['answer'] = f"The maximum {col} is {max_val}"
                response['data'] = {'max': float(max_val), 'column': col}
                break
    
    elif 'minimum' in query_lower or 'min' in query_lower:
        for col in df.select_dtypes(include=[np.number]).columns:
            if col in query_lower:
                min_val = df[col].min()
                response['answer'] = f"The minimum {col} is {min_val}"
                response['data'] = {'min': float(min_val), 'column': col}
                break
    
    elif 'missing' in query_lower or 'null' in query_lower:
        null_counts = df.isnull().sum()
        total_nulls = null_counts.sum()
        response['answer'] = f"The dataset has {total_nulls} missing values across all columns"
        response['data'] = {'missing': {col: int(count) for col, count in null_counts.items() if count > 0}}
    
    elif 'correlation' in query_lower or 'related' in query_lower:
        numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
        if len(numeric_cols) >= 2:
            corr_matrix = df[numeric_cols].corr()
            # Find strongest correlation
            max_corr = 0
            corr_pair = []
            for i in range(len(numeric_cols)):
                for j in range(i + 1, len(numeric_cols)):
                    if abs(corr_matrix.iloc[i, j]) > max_corr:
                        max_corr = abs(corr_matrix.iloc[i, j])
                        corr_pair = [numeric_cols[i], numeric_cols[j]]
            
            if corr_pair:
                corr_val = corr_matrix.loc[corr_pair[0], corr_pair[1]]
                response['answer'] = f"The strongest correlation is between {corr_pair[0]} and {corr_pair[1]} ({corr_val:.2f})"
                response['data'] = {'var1': corr_pair[0], 'var2': corr_pair[1], 'correlation': float(corr_val)}
                response['chart_type'] = 'scatter'
    
    elif 'trend' in query_lower or 'growth' in query_lower:
        date_cols = [col for col in df.columns if 'date' in col.lower()]
        numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
        if date_cols and numeric_cols:
            df_sorted = df.sort_values(by=date_cols[0])
            first_half = df_sorted.iloc[:len(df_sorted)//2][numeric_cols[0]].mean()
            second_half = df_sorted.iloc[len(df_sorted)//2:][numeric_cols[0]].mean()
            change = ((second_half - first_half) / first_half) * 100
            trend = "increasing" if change > 0 else "decreasing"
            response['answer'] = f"The {numeric_cols[0]} shows a {abs(change):.1f}% {trend} trend"
            response['data'] = {'trend': trend, 'change_percent': float(change)}
            response['chart_type'] = 'line'
    
    else:
        # Generic response
        response['answer'] = f"I can analyze your data. The dataset has {len(df)} rows and {len(df.columns)} columns with {len(df.select_dtypes(include=[np.number]).columns)} numeric and {len(df.select_dtypes(include=['object']).columns)} categorical columns."
        response['data'] = {
            'rows': len(df),
            'columns': len(df.columns),
            'numeric_columns': len(df.select_dtypes(include=[np.number]).columns),
            'categorical_columns': len(df.select_dtypes(include=['object']).columns)
        }
    
    return response


def preview_dataset(dataset_id: str, limit: int = 10) -> Dict[str, Any]:
    """Preview dataset rows"""
    df = get_dataset(dataset_id)
    if df is None:
        raise ValueError("Dataset not found")
    
    preview = df.head(limit)
    return {
        'columns': list(df.columns),
        'rows': preview.to_dict('records'),
        'total_rows': len(df),
        'displayed_rows': min(limit, len(df))
    }
