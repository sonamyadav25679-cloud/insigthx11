"""
Professional Cleaning Engine - Real Data Cleaning with Detailed Change Tracking
Implements: Remove Duplicates, Handle Missing Values, Standardize Text, Date Format, Normalize, Remove Outliers
Tracks every change made to the dataset for visibility
"""
import pandas as pd
import numpy as np
import math
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional, List, Dict, Any
from datetime import datetime
import re

router = APIRouter()

# In-memory storage for cleaned datasets
cleaned_datasets = {}

def clean_float(value):
    """Convert numpy floats to Python floats, handling NaN and inf"""
    if isinstance(value, (np.floating, float)):
        if math.isnan(value) or math.isinf(value):
            return None
        return float(value)
    return value

def clean_value(value):
    """Clean a single value, replacing NaN/inf with None"""
    # Handle pandas NA first
    if value is None or pd.isna(value):
        return None
    if isinstance(value, (np.floating, float)):
        if math.isnan(value) or math.isinf(value):
            return None
    elif isinstance(value, (np.integer, int)):
        return int(value)
    elif isinstance(value, (np.bool_, bool)):
        return bool(value)
    elif isinstance(value, np.ndarray):
        return value.tolist()
    return value

def clean_dict(data):
    """Recursively clean a dictionary, replacing NaN with None"""
    if data is None:
        return None
    if isinstance(data, dict):
        return {k: clean_dict(v) for k, v in data.items()}
    elif isinstance(data, list):
        return [clean_dict(item) for item in data]
    else:
        return clean_value(data)
        return clean_value(data)


class CleaningRequest(BaseModel):
    remove_duplicates: bool = True
    handle_missing: bool = True
    missing_strategy: str = "mean"  # mean, median, mode
    standardize_text: bool = True
    remove_outliers: bool = False
    normalize_data: bool = False
    standardize_dates: bool = True


def detect_date_column(series: pd.Series) -> bool:
    """Detect if a column contains date values"""
    if series.dtype == 'datetime64[ns]':
        return True
    
    # Sample non-null values
    sample = series.dropna().head(10)
    if len(sample) == 0:
        return False
    
    # Common date patterns
    date_patterns = [
        r'^\d{4}-\d{2}-\d{2}$',  # 2024-01-01
        r'^\d{2}/\d{2}/\d{4}$',  # 01/01/2024
        r'^\d{2}-\d{2}-\d{4}$',  # 01-01-2024
        r'^[A-Za-z]{3}\s+\d{1,2},?\s+\d{4}$',  # Jan 1, 2024
    ]
    
    for val in sample:
        val_str = str(val)
        for pattern in date_patterns:
            if re.match(pattern, val_str):
                return True
    
    return False


def detect_numeric_string(series: pd.Series) -> bool:
    """Detect if a column contains numeric values stored as strings"""
    if series.dtype == 'object':
        try:
            # Try to convert to numeric
            pd.to_numeric(series.dropna().head(10), errors='coerce')
            # Check if most values can be converted
            converted = pd.to_numeric(series, errors='coerce')
            non_null_original = series.dropna()
            non_null_converted = converted.dropna()
            if len(non_null_original) > 0 and len(non_null_converted) > 0:
                conversion_rate = len(non_null_converted) / len(non_null_original)
                return conversion_rate > 0.8
        except:
            pass
    return False


def clean_dataset(
    df: pd.DataFrame,
    remove_duplicates: bool = True,
    handle_missing: bool = True,
    missing_strategy: str = "mean",
    standardize_text: bool = True,
    remove_outliers: bool = False,
    normalize_data: bool = False,
    standardize_dates: bool = True
) -> tuple:
    """
    Professional Cleaning with Detailed Change Tracking
    
    Returns:
    - cleaned_df: The cleaned DataFrame
    - cleaning_result: Dict with statistics and change log
    """
    
    # Initialize change tracking
    cleaning_changes: List[Dict[str, Any]] = []
    
    # Store original data for comparison
    original_df = df.copy()
    original_rows = len(df)
    
    # Statistics counters
    stats = {
        "removed_duplicates": 0,
        "missing_filled": 0,
        "outliers_removed": 0,
        "date_standardized": 0,
        "text_trimmed": 0,
        "categorical_normalized": 0,
        "numeric_converted": 0
    }
    
    # ===== 1. REMOVE DUPLICATES =====
    if remove_duplicates:
        initial_len = len(df)
        # Find duplicate rows
        duplicates = df[df.duplicated(keep=False)]
        
        # Log each duplicate row (keep first occurrence)
        seen_idx = set()
        for idx in duplicates.index:
            if idx not in seen_idx:
                # Check if this is a duplicate of an earlier row
                is_duplicate = False
                for prev_idx in df.index[:idx]:
                    if prev_idx not in seen_idx and df.loc[idx].equals(df.loc[prev_idx]):
                        is_duplicate = True
                        break
                
                if is_duplicate and idx not in seen_idx:
                    cleaning_changes.append({
                        "row": int(idx) if pd.notna(idx) else idx,
                        "column": "ALL",
                        "original_value": str(df.loc[idx].to_dict()),
                        "cleaned_value": "REMOVED",
                        "action": "Duplicate row removed"
                    })
                    seen_idx.add(idx)
        
        # Actually remove duplicates
        df = df.drop_duplicates()
        stats["removed_duplicates"] = initial_len - len(df)
    
    # ===== 2. HANDLE MISSING VALUES =====
    if handle_missing:
        for col in df.columns:
            missing_mask = df[col].isna() | (df[col].astype(str).str.strip() == '')
            missing_count = missing_mask.sum()
            
            if missing_count > 0:
                # Get column type
                is_numeric = pd.api.types.is_numeric_dtype(df[col])
                
                if is_numeric:
                    # Numeric: fill with mean or median
                    if missing_strategy == 'median':
                        fill_value = df[col].median()
                    else:
                        fill_value = df[col].mean()
                    
                    # Handle NaN fill value
                    if pd.isna(fill_value):
                        fill_value = 0
                    
                    # Log changes
                    for idx in df[missing_mask].index:
                        original_val = df.loc[idx, col]
                        df.loc[idx, col] = fill_value
                        cleaning_changes.append({
                            "row": int(idx) if pd.notna(idx) else idx,
                            "column": col,
                            "original_value": str(original_val) if pd.notna(original_val) else "NULL/NaN",
                            "cleaned_value": str(fill_value),
                            "action": f"Missing value filled with {missing_strategy}"
                        })
                    
                    stats["missing_filled"] += missing_count
                else:
                    # Categorical: fill with mode
                    mode_value = df[col].mode()
                    if len(mode_value) > 0:
                        fill_value = mode_value[0]
                        
                        for idx in df[missing_mask].index:
                            original_val = df.loc[idx, col]
                            df.loc[idx, col] = fill_value
                            cleaning_changes.append({
                                "row": int(idx) if pd.notna(idx) else idx,
                                "column": col,
                                "original_value": str(original_val) if pd.notna(original_val) else "NULL/NaN",
                                "cleaned_value": str(fill_value),
                                "action": "Missing categorical value filled with mode"
                            })
                        
                        stats["missing_filled"] += missing_count
    
    # ===== 3. STANDARDIZE DATE FORMATS =====
    if standardize_dates:
        for col in df.columns:
            if detect_date_column(df[col]):
                try:
                    # Try to convert to datetime
                    original_dates = df[col].copy()
                    df[col] = pd.to_datetime(df[col], errors='coerce')
                    
                    # Count successful conversions
                    converted_count = df[col].notna().sum() - original_dates.notna().sum()
                    
                    if converted_count > 0:
                        # Log changes for converted dates
                        for idx in df.index:
                            if pd.notna(df.loc[idx, col]) and pd.notna(original_dates.loc[idx]):
                                original_val = str(original_dates.loc[idx])
                                new_val = df.loc[idx, col].strftime('%Y-%m-%d') if pd.notna(df.loc[idx, col]) else str(df.loc[idx, col])
                                
                                if original_val != new_val:
                                    cleaning_changes.append({
                                        "row": int(idx) if pd.notna(idx) else idx,
                                        "column": col,
                                        "original_value": original_val,
                                        "cleaned_value": new_val,
                                        "action": "Date format standardized"
                                    })
                                    stats["date_standardized"] += 1
                except:
                    pass
    
    # ===== 4. TRIM TEXT SPACES & NORMALIZE CATEGORICAL =====
    if standardize_text:
        for col in df.select_dtypes(include=['object']).columns:
            # Skip if it looks like a date column
            if detect_date_column(df[col]):
                continue
            
            original_col = df[col].copy()
            
            # Trim spaces
            df[col] = df[col].astype(str).str.strip()
            
            # Check for trimmed values
            trimmed_count = (original_col.astype(str).str.strip() != original_col.astype(str)).sum()
            
            if trimmed_count > 0:
                for idx in df.index:
                    original_val = str(original_col.loc[idx])
                    cleaned_val = str(df.loc[idx, col])
                    
                    if original_val.strip() != cleaned_val:
                        cleaning_changes.append({
                            "row": int(idx) if pd.notna(idx) else idx,
                            "column": col,
                            "original_value": original_val,
                            "cleaned_value": cleaned_val,
                            "action": "Text spaces trimmed"
                        })
                
                stats["text_trimmed"] += trimmed_count
            
            # Normaltitle case forize categorical ( consistency)
            unique_values = df[col].unique()
            if len(unique_values) <= 20:  # Only normalize if categorical
                # Convert to title case
                df[col] = df[col].str.title()
                
                # Check for changes
                for idx in df.index:
                    original_val = str(original_col.loc[idx]).strip().title()
                    cleaned_val = str(df.loc[idx, col])
                    
                    if original_val != cleaned_val and original_val.lower() != cleaned_val.lower():
                        cleaning_changes.append({
                            "row": int(idx) if pd.notna(idx) else idx,
                            "column": col,
                            "original_value": str(original_col.loc[idx]),
                            "cleaned_value": cleaned_val,
                            "action": "Categorical value normalized"
                        })
                        stats["categorical_normalized"] += 1
    
    # ===== 5. CONVERT NUMERIC STORED AS TEXT =====
    for col in df.columns:
        if detect_numeric_string(df[col]):
            try:
                original_col = df[col].copy()
                df[col] = pd.to_numeric(df[col], errors='coerce')
                
                # Count conversions
                converted_mask = pd.notna(df[col]) & pd.isna(pd.to_numeric(original_col, errors='coerce'))
                converted_count = converted_mask.sum()
                
                if converted_count > 0:
                    for idx in df[converted_mask].index:
                        cleaning_changes.append({
                            "row": int(idx) if pd.notna(idx) else idx,
                            "column": col,
                            "original_value": str(original_col.loc[idx]),
                            "cleaned_value": str(df.loc[idx, col]),
                            "action": "Numeric string converted to number"
                        })
                    
                    stats["numeric_converted"] += converted_count
            except:
                pass
    
    # ===== 6. DETECT AND REMOVE OUTLIERS (IQR Method) =====
    if remove_outliers:
        initial_len = len(df)
        numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns
        
        outlier_rows = set()
        
        for col in numeric_cols:
            Q1 = df[col].quantile(0.25)
            Q3 = df[col].quantile(0.75)
            IQR = Q3 - Q1
            
            lower_bound = Q1 - 1.5 * IQR
            upper_bound = Q3 + 1.5 * IQR
            
            # Find outliers
            outliers = (df[col] < lower_bound) | (df[col] > upper_bound)
            
            for idx in df[outliers].index:
                if idx not in outlier_rows:
                    outlier_rows.add(idx)
                    cleaning_changes.append({
                        "row": int(idx) if pd.notna(idx) else idx,
                        "column": col,
                        "original_value": str(df.loc[idx, col]),
                        "cleaned_value": "REMOVED",
                        "action": f"Outlier removed (value outside {lower_bound:.2f}-{upper_bound:.2f})"
                    })
        
        # Remove rows with outliers
        df = df[~df.index.isin(outlier_rows)]
        stats["outliers_removed"] = len(outlier_rows)
    
    # ===== 7. NORMALIZE NUMERIC COLUMNS =====
    if normalize_data:
        numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns
        for col in numeric_cols:
            mean_val = df[col].mean()
            std_val = df[col].std()
            if std_val > 0:
                df[col] = (df[col] - mean_val) / std_val
    
    cleaned_rows = len(df)
    
    # Prepare result
    cleaning_result = {
        "original_rows": original_rows,
        "cleaned_rows": cleaned_rows,
        "removed_duplicates": stats["removed_duplicates"],
        "missing_filled": stats["missing_filled"],
        "outliers_removed": stats["outliers_removed"],
        "date_standardized": stats["date_standardized"],
        "text_trimmed": stats["text_trimmed"],
        "categorical_normalized": stats["categorical_normalized"],
        "numeric_converted": stats["numeric_converted"],
        "total_changes": len(cleaning_changes),
        "cleaning_changes": cleaning_changes[:100],  # Limit to first 100 changes for response size
        "cleaned_preview": _clean_df_for_json(df.head(20)),
        "original_preview": _clean_df_for_json(original_df.head(20))
    }
    
    return df, cleaning_result


def _clean_df_for_json(df: pd.DataFrame) -> list:
    """Clean DataFrame for JSON serialization - ensures consistent columns and handles numpy types"""
    # Replace NaN with None for JSON compatibility
    df_clean = df.where(pd.notnull(df), None)
    
    # Convert all numpy types to Python native types
    def convert_value(val):
        if val is None:
            return None
        # Handle NaN and inf explicitly
        if isinstance(val, (np.floating, np.float64, np.float32)):
            if np.isnan(val) or np.isinf(val):
                return None
            return float(val)
        if isinstance(val, (np.integer, np.int64, np.int32)):
            return int(val)
        if isinstance(val, np.bool_):
            return bool(val)
        if isinstance(val, pd.Timestamp):
            return val.isoformat()
        # Handle pandas NA
        if pd.isna(val):
            return None
        return val
    
    # Convert to dict and process each value
    records = df_clean.to_dict(orient='records')
    for record in records:
        for key, value in record.items():
            record[key] = convert_value(value)
    
    return records


def _convert_stats_to_native(stats: dict) -> dict:
    """Convert numpy types in stats dict to Python native types"""
    result = {}
    for key, value in stats.items():
        if isinstance(value, (np.integer, np.int64, np.int32)):
            result[key] = int(value)
        elif isinstance(value, (np.floating, np.float64, np.float32)):
            result[key] = float(value)
        elif isinstance(value, np.bool_):
            result[key] = bool(value)
        elif isinstance(value, list):
            # Process list of dicts
            result[key] = [_convert_stats_to_native(item) if isinstance(item, dict) else item for item in value]
        elif isinstance(value, dict):
            result[key] = _convert_stats_to_native(value)
        else:
            result[key] = value
    return result


@router.post("/clean/{dataset_id}")
async def clean_dataset_endpoint(dataset_id: str, request: CleaningRequest = None):
    """
    Professional Cleaning Endpoint with Detailed Change Tracking
    
    Performs:
    1. Remove Duplicates: df.drop_duplicates()
    2. Handle Missing Values: Numeric→mean/median, Categorical→mode
    3. Standardize Dates: Convert to YYYY-MM-DD format
    4. Trim Text: Remove leading/trailing spaces
    5. Normalize Categorical: Title case
    6. Convert Numeric Strings: "200" → 200
    7. Remove Outliers: IQR Method
    
    Returns detailed change log showing exactly what was modified.
    """
    # Get dataset from storage
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if request is None:
        request = CleaningRequest()
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    # Load data
    try:
        df = pd.read_csv(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")
    
    # Perform cleaning with change tracking
    try:
        cleaned_df, cleaning_result = clean_dataset(
            df,
            remove_duplicates=request.remove_duplicates,
            handle_missing=request.handle_missing,
            missing_strategy=request.missing_strategy,
            standardize_text=request.standardize_text,
            remove_outliers=request.remove_outliers,
            normalize_data=request.normalize_data,
            standardize_dates=request.standardize_dates
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error during cleaning: {str(e)}")
    
    cleaned_rows = cleaning_result["cleaned_rows"]
    
    # Save cleaned data
    cleaned_file_path = file_path.replace('.csv', '_cleaned.csv')
    cleaned_df.to_csv(cleaned_file_path, index=False)
    
    # Store cleaned dataset - convert numpy types to native
    cleaned_datasets[dataset_id] = {
        "file_path": cleaned_file_path,
        "original_rows": int(cleaning_result["original_rows"]),
        "cleaned_rows": int(cleaned_rows),
        "removed_duplicates": int(cleaning_result["removed_duplicates"]),
        "missing_filled": int(cleaning_result["missing_filled"]),
        "outliers_removed": int(cleaning_result["outliers_removed"]),
        "date_standardized": int(cleaning_result["date_standardized"]),
        "text_trimmed": int(cleaning_result["text_trimmed"]),
        "categorical_normalized": int(cleaning_result["categorical_normalized"]),
        "numeric_converted": int(cleaning_result["numeric_converted"])
    }
    
    # Return detailed response - convert numpy types to native Python types
    cleaning_stats = _convert_stats_to_native({
        "original_rows": cleaning_result["original_rows"],
        "cleaned_rows": cleaning_result["cleaned_rows"],
        "removed_duplicates": cleaning_result["removed_duplicates"],
        "missing_filled": cleaning_result["missing_filled"],
        "outliers_removed": cleaning_result["outliers_removed"],
        "date_standardized": cleaning_result["date_standardized"],
        "text_trimmed": cleaning_result["text_trimmed"],
        "categorical_normalized": cleaning_result["categorical_normalized"],
        "numeric_converted": cleaning_result["numeric_converted"],
        "total_changes": cleaning_result["total_changes"],
    })
    
    return clean_dict({
        "success": True,
        "dataset_id": dataset_id,
        **cleaning_stats,
        "column_names": list(cleaned_df.columns),
        "cleaned_preview": clean_dict(cleaning_result["cleaned_preview"]) if cleaning_result.get("cleaned_preview") else [],
        "original_preview": clean_dict(cleaning_result["original_preview"]) if cleaning_result.get("original_preview") else []
    })


@router.get("/{dataset_id}/cleaned-data")
async def get_cleaned_data(dataset_id: str, page: int = 1, limit: int = 100):
    """Get cleaned dataset data"""
    if dataset_id not in cleaned_datasets:
        raise HTTPException(status_code=404, detail="Cleaned data not found. Run cleaning first.")
    
    cleaned = cleaned_datasets[dataset_id]
    file_path = cleaned['file_path']
    
    try:
        df = pd.read_csv(file_path)
        start = (page - 1) * limit
        end = start + limit
        data = df.iloc[start:end].to_dict(orient='records')
        return clean_dict({
            "data": data,
            "page": page,
            "limit": limit,
            "total_rows": int(len(df))
        })
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")


@router.get("/{dataset_id}/quality")
async def get_data_quality(dataset_id: str):
    """Get data quality report"""
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    try:
        df = pd.read_csv(file_path)
        
        # Calculate quality metrics
        total_cells = df.shape[0] * df.shape[1]
        null_cells = df.isna().sum().sum()
        quality_score = 1 - (null_cells / total_cells) if total_cells > 0 else 0
        
        # Find issues
        issues = {
            "null_values": {"count": int(null_cells), "columns": df.isna().sum()[df.isna().sum() > 0].to_dict()},
            "duplicates": {"count": int(df.duplicated().sum())},
            "outliers": {}
        }
        
        # Check for outliers in numeric columns
        numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns
        for col in numeric_cols:
            Q1 = df[col].quantile(0.25)
            Q3 = df[col].quantile(0.75)
            IQR = Q3 - Q1
            outliers = ((df[col] < Q1 - 1.5 * IQR) | (df[col] > Q3 + 1.5 * IQR)).sum()
            if outliers > 0:
                issues["outliers"][col] = int(outliers)
        
        return clean_dict({
            "quality_score": float(quality_score),
            "issues": issues,
            "total_rows": int(len(df)),
            "total_columns": int(len(df.columns))
        })
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error analyzing data: {str(e)}")

