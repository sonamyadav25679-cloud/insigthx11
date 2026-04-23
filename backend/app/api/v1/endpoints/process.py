"""
Data Processing Endpoints - Complete Data Processing Pipeline
Provides end-to-end data processing with full transparency
"""

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Optional, Dict, Any
import pandas as pd
import numpy as np
from datetime import datetime
import json

router = APIRouter()


class ProcessRequest(BaseModel):
    dataset_id: str


# Helper functions
def _convert_df_to_dict(df: pd.DataFrame) -> List[Dict[str, Any]]:
    """Convert DataFrame to list of dictionaries"""
    data = df.to_dict(orient='records')
    for row in data:
        for key, value in row.items():
            if pd.isna(value):
                row[key] = None
            elif isinstance(value, (np.integer, np.floating)):
                row[key] = value.item() if hasattr(value, 'item') else float(value)
            elif isinstance(value, np.bool_):
                row[key] = bool(value)
            elif isinstance(value, (pd.Timestamp, datetime)):
                row[key] = str(value)
    return data


def _clean_data_detailed(df: pd.DataFrame) -> tuple[pd.DataFrame, Dict[str, Any]]:
    """
    Clean the data with detailed logging.
    Returns (cleaned_df, detailed_cleaning_report)
    """
    original_df = df.copy()
    original_row_count = len(df)
    original_null_count = df.isnull().sum().sum()
    original_duplicates = df.duplicated().sum()
    
    # Initialize detailed report
    detailed_report = {
        'original_summary': {
            'total_rows': original_row_count,
            'total_columns': len(df.columns),
            'column_names': list(df.columns),
            'null_counts': {col: int(df[col].isnull().sum()) for col in df.columns},
            'duplicate_count': int(original_duplicates),
        },
        'cleaning_operations': [],
        'duplicates_removed': [],
        'missing_values_filled': {},
        'spaces_trimmed': {},
        'special_chars_removed': {},
        'columns_renamed': {},
        'after_summary': {},
        'before_after_comparison': {},
    }
    
    # Make a copy to clean
    cleaned_df = df.copy()
    
    # 1. Track and remove duplicates
    if original_duplicates > 0:
        duplicate_indices = df[df.duplicated()].index.tolist()
        duplicate_rows = original_df.loc[duplicate_indices].to_dict('records')
        detailed_report['duplicates_removed'] = duplicate_rows
        detailed_report['cleaning_operations'].append({
            'type': 'duplicate_removal',
            'count': int(original_duplicates),
            'description': f'Removed {original_duplicates} duplicate rows'
        })
        cleaned_df = cleaned_df.drop_duplicates()
    
    # 2. Track and handle missing values
    for col in cleaned_df.columns:
        null_count = cleaned_df[col].isnull().sum()
        if null_count > 0:
            if pd.api.types.is_numeric_dtype(cleaned_df[col]):
                fill_value = cleaned_df[col].mean()
                filled_count = null_count
                cleaned_df[col] = cleaned_df[col].fillna(fill_value)
                detailed_report['missing_values_filled'][col] = {
                    'count': int(null_count),
                    'filled_with': 'mean',
                    'value': float(fill_value) if not np.isnan(fill_value) else 0
                }
            else:
                mode_val = cleaned_df[col].mode()
                fill_value = mode_val.iloc[0] if len(mode_val) > 0 else ''
                filled_count = null_count
                cleaned_df[col] = cleaned_df[col].fillna(fill_value)
                detailed_report['missing_values_filled'][col] = {
                    'count': int(null_count),
                    'filled_with': 'mode',
                    'value': str(fill_value)
                }
    
    if detailed_report['missing_values_filled']:
        detailed_report['cleaning_operations'].append({
            'type': 'missing_values',
            'count': sum(v['count'] for v in detailed_report['missing_values_filled'].values()),
            'description': f'Filled {sum(v["count"] for v in detailed_report["missing_values_filled"].values())} missing values'
        })
    
    # 3. Trim spaces from string columns
    for col in cleaned_df.select_dtypes(include=['object']).columns:
        original_values = cleaned_df[col].copy()
        cleaned_df[col] = cleaned_df[col].astype(str).str.strip()
        changed = (original_values != cleaned_df[col]).sum()
        if changed > 0:
            detailed_report['spaces_trimmed'][col] = {
                'count': int(changed),
                'description': f'Trimmed spaces in {changed} values'
            }
    
    if detailed_report['spaces_trimmed']:
        detailed_report['cleaning_operations'].append({
            'type': 'spaces_trimming',
            'count': sum(v['count'] for v in detailed_report['spaces_trimmed'].values()),
            'description': f'Trimmed extra spaces in {len(detailed_report["spaces_trimmed"])} columns'
        })
    
    # 4. Standardize column names
    new_columns = {}
    for col in cleaned_df.columns:
        new_col = col.lower().strip().replace(' ', '_').replace('-', '_')
        new_col = ''.join(c for c in new_col if c.isalnum() or c == '_')
        if new_col != col:
            new_columns[col] = new_col
    
    if new_columns:
        cleaned_df = cleaned_df.rename(columns=new_columns)
        detailed_report['columns_renamed'] = new_columns
        detailed_report['cleaning_operations'].append({
            'type': 'column_renaming',
            'count': len(new_columns),
            'changes': new_columns,
            'description': f'Renamed {len(new_columns)} columns'
        })
    
    # 5. Remove special characters from string columns
    for col in cleaned_df.select_dtypes(include=['object']).columns:
        original_values = cleaned_df[col].copy()
        cleaned_df[col] = cleaned_df[col].astype(str).str.replace(r'[^\w\s]', '', regex=True)
        changed = (original_values != cleaned_df[col]).sum()
        if changed > 0:
            detailed_report['special_chars_removed'][col] = {
                'count': int(changed),
                'description': f'Removed special characters from {changed} values'
            }
    
    if detailed_report['special_chars_removed']:
        detailed_report['cleaning_operations'].append({
            'type': 'special_chars_removal',
            'count': sum(v['count'] for v in detailed_report['special_chars_removed'].values()),
            'description': f'Removed special characters from {len(detailed_report["special_chars_removed"])} columns'
        })
    
    # After summary
    after_null_count = cleaned_df.isnull().sum().sum()
    after_duplicates = cleaned_df.duplicated().sum()
    
    detailed_report['after_summary'] = {
        'total_rows': len(cleaned_df),
        'total_columns': len(cleaned_df.columns),
        'column_names': list(cleaned_df.columns),
        'null_counts': {col: int(cleaned_df[col].isnull().sum()) for col in cleaned_df.columns},
        'duplicate_count': int(after_duplicates),
    }
    
    detailed_report['before_after_comparison'] = {
        'rows': {
            'before': original_row_count,
            'after': len(cleaned_df),
            'removed': original_row_count - len(cleaned_df)
        },
        'nulls': {
            'before': original_null_count,
            'after': after_null_count,
            'handled': original_null_count - after_null_count
        },
        'duplicates': {
            'before': original_duplicates,
            'after': after_duplicates,
            'removed': original_duplicates - after_duplicates
        },
        'columns_modified': len(new_columns)
    }
    
    return cleaned_df, detailed_report


def _generate_analytics_detailed(df: pd.DataFrame) -> Dict[str, Any]:
    """
    Generate comprehensive analytics with detailed information.
    """
    analytics = {
        'graphs': [],
        'graph_explanations': [],
        'statistics': {},
    }
    
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object', 'category']).columns.tolist()
    date_cols = [col for col in df.columns if 'date' in col.lower() or 'time' in col.lower()]
    
    # Statistics for numeric columns
    if numeric_cols:
        for col in numeric_cols:
            data = df[col].dropna()
            if len(data) > 0:
                analytics['statistics'][col] = {
                    'type': 'numeric',
                    'total_values': int(len(data)),
                    'min': float(data.min()),
                    'max': float(data.max()),
                    'mean': round(float(data.mean()), 4),
                    'median': round(float(data.median()), 4),
                    'std': round(float(data.std()), 4),
                    'q25': round(float(data.quantile(0.25)), 4),
                    'q75': round(float(data.quantile(0.75)), 4),
                    'null_count': int(df[col].isnull().sum())
                }
                
                # Distribution graph
                hist_data = []
                bins = min(10, max(2, len(data.unique())))
                hist, bin_edges = np.histogram(data, bins=bins)
                for i in range(len(hist)):
                    hist_data.append({
                        'range': f"{round(bin_edges[i], 2)} - {round(bin_edges[i+1], 2)}",
                        'count': int(hist[i]),
                        'start': float(bin_edges[i]),
                        'end': float(bin_edges[i+1])
                    })
                
                analytics['graphs'].append({
                    'type': 'distribution',
                    'title': f'{col} - Distribution',
                    'column': col,
                    'data': hist_data,
                    'total_values': int(len(data)),
                    'min': float(data.min()),
                    'max': float(data.max()),
                    'mean': round(float(data.mean()), 4),
                    'median': round(float(data.median()), 4)
                })
                
                analytics['graph_explanations'].append({
                    'title': f'{col} - Distribution',
                    'description': f'This histogram shows the distribution of {col} values.',
                    'total_values': int(len(data)),
                    'highest_value': float(data.max()),
                    'lowest_value': float(data.min()),
                    'average': round(float(data.mean()), 4),
                    'interpretation': f'The data contains {len(data)} values ranging from {data.min():.2f} to {data.max():.2f}. The average is {data.mean():.2f} and the median is {data.median():.2f}.'
                })
    
    # Bar charts for categorical
    if categorical_cols:
        for col in categorical_cols[:5]:
            value_counts = df[col].value_counts()
            total = len(df[col])
            
            bar_data = []
            for k, v in value_counts.items():
                bar_data.append({
                    'category': str(k),
                    'count': int(v),
                    'percentage': round(v / total * 100, 2)
                })
            
            if bar_data:
                analytics['graphs'].append({
                    'type': 'bar_chart',
                    'title': f'{col} - Category Distribution',
                    'column': col,
                    'data': bar_data,
                    'total_values': total,
                    'unique_categories': int(value_counts.nunique())
                })
                
                top_category = bar_data[0]['category']
                top_count = bar_data[0]['count']
                
                analytics['graph_explanations'].append({
                    'title': f'{col} - Category Distribution',
                    'description': f'This bar chart shows the distribution of categories in {col}.',
                    'total_values': total,
                    'unique_categories': int(value_counts.nunique()),
                    'highest_value': top_category,
                    'lowest_value': bar_data[-1]['category'],
                    'average': f'N/A (categorical)',
                    'interpretation': f'The column has {value_counts.nunique()} unique categories. The most common is "{top_category}" with {top_count} occurrences ({top_count/total*100:.1f}%).'
                })
    
    # Correlation heatmap
    if len(numeric_cols) >= 2:
        corr_matrix = df[numeric_cols].corr()
        
        heatmap_data = []
        for i, col1 in enumerate(numeric_cols):
            for j, col2 in enumerate(numeric_cols):
                if i < j:
                    corr_val = float(corr_matrix.iloc[i, j])
                    heatmap_data.append({
                        'var1': col1,
                        'var2': col2,
                        'correlation': corr_val,
                        'strength': 'strong_positive' if corr_val > 0.7 else 'strong_negative' if corr_val < -0.7 else 'moderate' if abs(corr_val) > 0.4 else 'weak'
                    })
        
        if heatmap_data:
            analytics['graphs'].append({
                'type': 'correlation_heatmap',
                'title': 'Correlation Matrix',
                'data': heatmap_data,
                'numeric_columns': numeric_cols
            })
            
            strongest = max(heatmap_data, key=lambda x: abs(x['correlation']))
            
            analytics['graph_explanations'].append({
                'title': 'Correlation Matrix',
                'description': 'This heatmap shows correlations between numeric columns.',
                'total_values': len(numeric_cols),
                'highest_value': f"{strongest['var1']} ↔ {strongest['var2']}: {strongest['correlation']:.2f}",
                'lowest_value': 'N/A',
                'average': 'N/A',
                'interpretation': f'The strongest correlation is between {strongest["var1"]} and {strongest["var2"]} with a correlation coefficient of {strongest["correlation"]:.2f}. This indicates a {"strong positive" if strongest["correlation"] > 0.7 else "strong negative" if strongest["correlation"] < -0.7 else "moderate" if abs(strongest["correlation"]) > 0.4 else "weak"} relationship.'
            })
    
    # Trend graph
    if date_cols and numeric_cols:
        date_col, target_col = date_cols[0], numeric_cols[0]
        try:
            df_sorted = df.sort_values(by=date_col)
            trend_data = []
            
            for _, row in df_sorted.iterrows():
                if pd.notna(row[target_col]):
                    trend_data.append({
                        'x': str(row[date_col]),
                        'y': float(row[target_col])
                    })
            
            if len(trend_data) > 1:
                analytics['graphs'].append({
                    'type': 'trend',
                    'title': f'{target_col} over Time',
                    'x_axis': date_col,
                    'y_axis': target_col,
                    'data': trend_data[:100],
                    'total_points': len(trend_data)
                })
                
                first_val = trend_data[0]['y']
                last_val = trend_data[-1]['y']
                change_pct = ((last_val - first_val) / first_val * 100) if first_val != 0 else 0
                trend = 'increasing' if change_pct > 5 else 'decreasing' if change_pct < -5 else 'stable'
                
                analytics['graph_explanations'].append({
                    'title': f'{target_col} over Time',
                    'description': f'This line chart shows the trend of {target_col} over time.',
                    'total_values': len(trend_data),
                    'highest_value': float(max(t['y'] for t in trend_data)),
                    'lowest_value': float(min(t['y'] for t in trend_data)),
                    'average': round(sum(t['y'] for t in trend_data) / len(trend_data), 4),
                    'interpretation': f'The trend is {trend} with a change of {abs(change_pct):.1f}%. Starting value: {first_val:.2f}, ending value: {last_val:.2f}. The data contains {len(trend_data)} time points.'
                })
        except:
            pass
    
    return analytics


def _generate_prediction_detailed(df: pd.DataFrame) -> Dict[str, Any]:
    """
    Generate simple but detailed prediction.
    """
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    
    result = {
        'target_column': None,
        'feature_columns': [],
        'total_rows_used': len(df),
        'model_type': 'None',
        'metrics': {},
        'predicted_values': {},
        'explanation': ''
    }
    
    if len(numeric_cols) < 2:
        if numeric_cols:
            data = df[numeric_cols[0]].dropna()
            result['target_column'] = numeric_cols[0]
            result['model_type'] = 'Statistical Summary'
            result['metrics'] = {
                'mean': float(data.mean()),
                'median': float(data.median()),
                'std': float(data.std()),
                'min': float(data.min()),
                'max': float(data.max())
            }
            
            mean_val = data.mean()
            above_avg = (data > mean_val).sum()
            below_avg = (data <= mean_val).sum()
            
            result['predicted_values'] = {
                'mean': float(mean_val),
                'above_average_count': int(above_avg),
                'below_average_count': int(below_avg),
                'above_average_percent': round(float(above_avg / len(data) * 100), 2),
                'below_average_percent': round(float(below_avg / len(data) * 100), 2)
            }
            
            result['explanation'] = f"A statistical analysis was performed on '{numeric_cols[0]}' using {len(data)} values. The mean is {mean_val:.2f}. {above_avg} values ({above_avg/len(data)*100:.1f}%) are above average and {below_avg} values ({below_avg/len(data)*100:.1f}%) are below or equal to average. This indicates the distribution of the data."
        
        return result
    
    # Use Linear Regression
    target_col = numeric_cols[0]
    feature_cols = numeric_cols[1:]
    
    if len(feature_cols) == 0:
        feature_cols = [numeric_cols[0]]
    
    try:
        from sklearn.linear_model import LinearRegression
        from sklearn.metrics import r2_score, mean_squared_error, mean_absolute_error
        
        # Prepare data
        X = df[feature_cols].fillna(0).values
        y = df[target_col].fillna(0).values
        
        split_idx = int(len(X) * 0.8)
        X_train, X_test = X[:split_idx], X[split_idx:]
        y_train, y_test = y[:split_idx], y[split_idx:]
        
        model = LinearRegression()
        model.fit(X_train, y_train)
        y_pred = model.predict(X_test)
        
        r2 = r2_score(y_test, y_pred) if len(y_test) > 0 else 0
        rmse = np.sqrt(mean_squared_error(y_test, y_pred)) if len(y_test) > 0 else 0
        mae = mean_absolute_error(y_test, y_pred) if len(y_test) > 0 else 0
        
        mean_target = np.mean(y)
        above_avg = (y_pred > mean_target).sum()
        below_avg = (y_pred <= mean_target).sum()
        
        result['target_column'] = target_col
        result['feature_columns'] = feature_cols
        result['model_type'] = 'Linear Regression'
        result['metrics'] = {
            'r2_score': round(float(r2), 4),
            'rmse': round(float(rmse), 4),
            'mae': round(float(mae), 4),
            'training_samples': len(X_train),
            'test_samples': len(X_test)
        }
        
        result['predicted_values'] = {
            'mean': float(mean_target),
            'predicted_mean': float(np.mean(y_pred)),
            'above_average_count': int(above_avg),
            'below_average_count': int(below_avg),
            'above_average_percent': round(float(above_avg / len(y_pred) * 100), 2),
            'below_average_percent': round(float(below_avg / len(y_pred) * 100), 2),
            'min_prediction': float(y_pred.min()),
            'max_prediction': float(y_pred.max())
        }
        
        result['explanation'] = f"A simple linear regression was performed on '{target_col}' using {len(feature_cols)} feature(s). The model was trained on {len(X_train)} samples and tested on {len(X_test)} samples. The R² score is {r2:.4f}, meaning the model explains {r2*100:.1f}% of the variance. The RMSE is {rmse:.2f} and MAE is {mae:.2f}. {above_avg} predictions ({above_avg/len(y_pred)*100:.1f}%) are above the average value of {mean_target:.2f} and {below_avg} predictions ({below_avg/len(y_pred)*100:.1f}%) are below or equal to average. This indicates {"a balanced distribution" if 0.4 < above_avg/len(y_pred) < 0.6 else "a tendency towards higher values" if above_avg/len(y_pred) > 0.6 else "a tendency towards lower values"} in the predictions."
        
    except Exception as e:
        result['error'] = str(e)
        result['explanation'] = f"Prediction could not be performed: {str(e)}"
    
    return result


# In-memory storage for datasets
from app.core.data_processor import DATASETS


@router.post("/process")
async def process_dataset(request: ProcessRequest):
    """
    Process dataset with full transparency.
    Returns complete original data, detailed cleaning, analytics, and prediction.
    """
    df = DATASETS.get(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    # 1. Get original data (FULL - no limit)
    original_data = _convert_df_to_dict(df)
    original_row_count = len(df)
    original_column_count = len(df.columns)
    original_columns = list(df.columns)
    
    # Original summary
    original_null_counts = {col: int(df[col].isnull().sum()) for col in df.columns}
    original_duplicates = int(df.duplicated().sum())
    
    original_summary = {
        'total_rows': original_row_count,
        'total_columns': original_column_count,
        'column_names': original_columns,
        'null_counts': original_null_counts,
        'duplicate_count': original_duplicates,
    }
    
    # 2. Clean data with detailed logging
    cleaned_df, cleaning_report = _clean_data_detailed(df)
    cleaned_data = _convert_df_to_dict(cleaned_df)
    
    # 3. Generate detailed analytics
    analytics = _generate_analytics_detailed(cleaned_df)
    
    # 4. Generate detailed prediction
    prediction = _generate_prediction_detailed(cleaned_df)
    
    # Return everything
    return {
        'success': True,
        
        # Original Data Section
        'original_summary': original_summary,
        'original_data': {
            'total_rows': original_row_count,
            'total_columns': original_column_count,
            'columns': original_columns,
            'data': original_data
        },
        
        # Detailed Cleaning Section
        'cleaning_report': cleaning_report,
        
        # Cleaned Data Section
        'cleaned_data': {
            'total_rows': len(cleaned_df),
            'total_columns': len(cleaned_df.columns),
            'columns': list(cleaned_df.columns),
            'data': cleaned_data
        },
        
        # Analytics Section
        'analytics': analytics,
        
        # Prediction Section
        'prediction': prediction,
    }


@router.get("/health")
async def process_health():
    """Health check endpoint"""
    return {"status": "ok", "service": "data_processing"}
