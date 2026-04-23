"""
Professional Upload Module - Dynamic Dataset Engine
Handles file upload, validation, and metadata extraction
Supports: CSV, Excel (xlsx/xls), JSON, TSV, Parquet, TXT, and PDF (with table extraction)
"""
import os
import uuid
import json
import math
import numpy as np
import pandas as pd
from datetime import datetime
from fastapi import APIRouter, UploadFile, File, HTTPException
from fastapi.responses import JSONResponse
from pathlib import Path

# Custom JSON encoder for numpy types and NaN
class NumpyEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, np.integer):
            return int(obj)
        elif isinstance(obj, np.floating):
            # Handle NaN and inf values
            if np.isnan(obj):
                return None
            elif np.isinf(obj):
                return str(obj)
            return float(obj)
        elif isinstance(obj, np.ndarray):
            return obj.tolist()
        elif isinstance(obj, np.bool_):
            return bool(obj)
        # Handle pandas NaN
        if isinstance(obj, float) and math.isnan(obj):
            return None
        return super(NumpyEncoder, self).default(obj)


def convert_nan_to_none(obj):
    """Recursively convert NaN and numpy types to JSON-serializable values"""
    import pandas as pd
    import math
    
    if obj is None or obj is pd.NA:
        return None
    elif isinstance(obj, dict):
        return {k: convert_nan_to_none(v) for k, v in obj.items()}
    elif isinstance(obj, list):
        return [convert_nan_to_none(item) for item in obj]
    elif isinstance(obj, (np.integer, np.floating)):
        if isinstance(obj, np.integer):
            return int(obj)
        elif isinstance(obj, np.floating):
            if np.isnan(obj) or np.isinf(obj):
                return None
            return float(obj)
    elif isinstance(obj, float):
        # Use math to check for NaN
        if math.isnan(obj):
            return None
    elif isinstance(obj, np.bool_):
        return bool(obj)
    # Handle pandas-specific NA values
    if pd.isna(obj):
        return None
    return obj

router = APIRouter()

# Storage directory
UPLOAD_DIR = Path("uploads")
UPLOAD_DIR.mkdir(exist_ok=True)

# In-memory dataset storage (replace with SQLite in production)
datasets_storage = {}

# Auto-generate report after upload
AUTO_GENERATE_REPORT = True


@router.get("/")
async def list_datasets():
    """List all uploaded datasets"""
    if not datasets_storage:
        return {"datasets": [], "total": 0}
    
    datasets_list = []
    for dataset_id, dataset_info in datasets_storage.items():
        datasets_list.append({
            "id": dataset_id,
            "name": dataset_info.get("file_name", dataset_info.get("filename", "unknown")),
            "row_count": dataset_info.get("rows", 0),
            "column_count": dataset_info.get("columns", 0),
            "created_at": dataset_info.get("created_at", dataset_info.get("uploaded_at", "")),
            "type": dataset_info.get("file_type", "csv"),
            "status": "completed",
            "quality_score": 0.8,
        })
    
    return {"datasets": datasets_list, "total": len(datasets_list)}


def extract_tables_from_pdf(file_path: str) -> pd.DataFrame:
    """
    Extract tables from PDF file using pdfplumber.
    Returns DataFrame with extracted table data.
    Raises HTTPException if no tables found.
    """
    try:
        import pdfplumber
    except ImportError:
        raise HTTPException(
            status_code=400,
            detail="PDF processing library (pdfplumber) not installed. Please install it with: pip install pdfplumber"
        )
    
    all_tables = []
    
    # Watermark patterns to filter out (case insensitive)
    watermark_patterns = [
        'verified by', '2k pixels', '2k', 'watermark', 'confidential', 'draft', 'verified',
        'overflowed', 'right overflowed', '33 pixels', 'pixel', 'right'
    ]
    
    def is_watermark_row(row):
        """Check if a row contains watermark text"""
        if not row:
            return False
        # Check if row is mostly empty (common for watermark rows)
        non_empty_cells = [cell for cell in row if cell and str(cell).strip()]
        if len(non_empty_cells) <= 1:  # Single cell rows are often watermarks
            return True
        row_str = ' '.join([str(cell).lower() if cell else '' for cell in row])
        return any(pattern in row_str for pattern in watermark_patterns)
    
    def clean_column_name(col):
        """Clean column name by removing watermark text"""
        if not col:
            return col
        col_lower = str(col).lower()
        # If column name matches watermark pattern, return a clean name
        for pattern in watermark_patterns:
            if pattern in col_lower:
                return 'Column'
        return col
    
    try:
        with pdfplumber.open(file_path) as pdf:
            for page_num, page in enumerate(pdf.pages):
                # Extract tables from the page
                tables = page.extract_tables()
                
                if tables:
                    for table in tables:
                        if table and len(table) > 0:
                            # Filter out watermark rows
                            filtered_table = [row for row in table if not is_watermark_row(row)]
                            
                            if filtered_table and len(filtered_table) > 0:
                                # Convert table to DataFrame
                                # First row is typically headers
                                if len(filtered_table) > 1:
                                    # Clean column names
                                    clean_columns = [clean_column_name(col) for col in filtered_table[0]]
                                    df_table = pd.DataFrame(filtered_table[1:], columns=clean_columns)
                                    all_tables.append(df_table)
        
        if not all_tables:
            raise HTTPException(
                status_code=400,
                detail="No tabular data detected in the uploaded PDF file."
            )
        
        # Combine all tables into one DataFrame
        if len(all_tables) == 1:
            return all_tables[0]
        else:
            # If multiple tables, concatenate them
            combined_df = pd.concat(all_tables, ignore_index=True)
            return combined_df
    except HTTPException:
        raise
    except Exception as e:
        print(f"PDF extraction error: {e}")
        raise HTTPException(status_code=400, detail=f"Failed to extract tables from PDF: {str(e)}")


def detect_delimiter(file_path: str) -> str:
    """Auto-detect delimiter for text files."""
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            first_line = f.readline()
            
        # Count occurrences of potential delimiters
        delimiters = [',', '\t', ';', '|']
        counts = {d: first_line.count(d) for d in delimiters}
        
        # Return the delimiter with highest count
        best_delimiter = max(counts, key=counts.get)
        if counts[best_delimiter] > 0:
            return best_delimiter
    except Exception as e:
        print(f"Delimiter detection error: {e}")
    
    # Default to comma
    return ','


def read_file_to_dataframe(file_path: str, file_extension: str) -> pd.DataFrame:
    """
    Read various file formats and convert to pandas DataFrame.
    With proper error handling and logging.
    """
    print(f"[DEBUG] Reading file: {file_path} with extension: {file_extension}")
    print(f"[DEBUG] File exists: {os.path.exists(file_path)}")
    print(f"[DEBUG] File size: {os.path.getsize(file_path) if os.path.exists(file_path) else 0} bytes")
    
    try:
        if file_extension == '.csv':
            print("[DEBUG] Using pd.read_csv()")
            df = pd.read_csv(file_path)
            print(f"[DEBUG] CSV read successfully, shape: {df.shape}")
            print(f"[DEBUG] Columns: {df.columns.tolist()}")
            print(f"[DEBUG] First few rows:\n{df.head()}")
            return df
        
        elif file_extension in ['.xlsx', '.xls']:
            print("[DEBUG] Using pd.read_excel() with openpyxl engine")
            df = pd.read_excel(file_path, engine='openpyxl')
            print(f"[DEBUG] Excel read successfully, shape: {df.shape}")
            print(f"[DEBUG] Columns: {df.columns.tolist()}")
            print(f"[DEBUG] First few rows:\n{df.head()}")
            return df
        
        elif file_extension == '.json':
            print("[DEBUG] Using pd.read_json()")
            df = pd.read_json(file_path)
            print(f"[DEBUG] JSON read successfully, shape: {df.shape}")
            print(f"[DEBUG] Columns: {df.columns.tolist()}")
            return df
        
        elif file_extension == '.tsv':
            print("[DEBUG] Using pd.read_csv() with tab separator")
            df = pd.read_csv(file_path, sep='\t')
            print(f"[DEBUG] TSV read successfully, shape: {df.shape}")
            return df
        
        elif file_extension == '.parquet':
            print("Using pd.read_parquet()")
            return pd.read_parquet(file_path)
        
        elif file_extension == '.txt':
            delimiter = detect_delimiter(file_path)
            print(f"Using pd.read_csv() with auto-detected delimiter: {delimiter}")
            return pd.read_csv(file_path, sep=delimiter)
        
        elif file_extension == '.pdf':
            print("Extracting tables from PDF using pdfplumber")
            return extract_tables_from_pdf(file_path)
        
        else:
            raise ValueError(f"Unsupported file format: {file_extension}")
    
    except HTTPException:
        raise
    except ImportError as e:
        print(f"Import error: {e}")
        if 'openpyxl' in str(e):
            raise HTTPException(
                status_code=400,
                detail="Excel reader library (openpyxl) not installed. Please install it with: pip install openpyxl"
            )
        elif 'pdfplumber' in str(e):
            raise HTTPException(
                status_code=400,
                detail="PDF processing library (pdfplumber) not installed. Please install it with: pip install pdfplumber"
            )
        elif 'pyarrow' in str(e):
            raise HTTPException(
                status_code=400,
                detail="Parquet reader library (pyarrow) not installed. Please install it with: pip install pyarrow"
            )
        else:
            raise HTTPException(status_code=400, detail=f"Required library missing: {str(e)}")
    except Exception as e:
        print(f"File reading error: {e}")
        raise HTTPException(status_code=400, detail=f"Failed to parse dataset: {str(e)}")


@router.post("/upload")
async def upload_dataset(file: UploadFile = File(...)):
    """
    Professional Upload Endpoint
    
    Supports: CSV, Excel (xlsx/xls), JSON, TSV, Parquet, TXT, PDF (with table extraction)
    
    Generates unique dataset_id
    Saves original file
    Converts to standardized CSV
    Detects column types
    Stores metadata
    Returns preview (first 10 rows)
    """
    print(f"\n=== Starting dataset upload ===")
    print(f"[DEBUG] Filename: {file.filename}")
    print(f"[DEBUG] Content-Type: {file.content_type}")
    
    # Validate file type - now supports all required formats
    allowed_extensions = ['.csv', '.xlsx', '.xls', '.json', '.tsv', '.parquet', '.txt', '.pdf']
    file_extension = os.path.splitext(file.filename)[1].lower()
    
    print(f"[DEBUG] Detected extension: {file_extension}")
    
    if file_extension not in allowed_extensions:
        print(f"[ERROR] Unsupported file type: {file_extension}")
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported file format: {file_extension}. Allowed: {', '.join(allowed_extensions)}"
        )
    
    # Generate unique dataset_id
    dataset_id = str(uuid.uuid4())
    print(f"Generated dataset_id: {dataset_id}")
    
    # Save original file
    file_path = UPLOAD_DIR / f"{dataset_id}{file_extension}"
    print(f"Saving file to: {file_path}")
    
    try:
        content = await file.read()
        with open(file_path, 'wb') as f:
            f.write(content)
        print(f"[DEBUG] File saved successfully, size: {len(content)} bytes")
        
        # Verify file was saved correctly
        if not os.path.exists(file_path):
            raise HTTPException(status_code=400, detail="Failed to save file to disk")
        
        file_size = os.path.getsize(file_path)
        print(f"[DEBUG] Verified file size: {file_size} bytes")
        
        if file_size == 0:
            raise HTTPException(status_code=400, detail="Uploaded file is empty")
            
    except HTTPException:
        raise
    except Exception as e:
        print(f"[ERROR] Error saving file: {e}")
        raise HTTPException(status_code=400, detail=f"Failed to save file: {str(e)}")
    
    # Load and process data with pandas
    print("Reading file into DataFrame...")
    try:
        df = read_file_to_dataframe(str(file_path), file_extension)
        print(f"DataFrame created successfully, shape: {df.shape}")
    except HTTPException:
        # Re-raise HTTPException (e.g., for PDF with no tables)
        raise
    except Exception as e:
        print(f"Error reading file: {e}")
        import traceback
        print(f"[ERROR] Traceback: {traceback.format_exc()}")
        raise HTTPException(status_code=400, detail=f"Failed to parse dataset: {str(e)}")
    
    # Handle empty DataFrame
    if df is None:
        print("[ERROR] DataFrame is None")
        raise HTTPException(status_code=400, detail="Failed to read dataset: DataFrame is None.")
    
    if df.empty:
        print("[ERROR] DataFrame is empty")
        raise HTTPException(status_code=400, detail="The uploaded file contains no data.")
    
    print(f"[DEBUG] DataFrame verified: {df.shape[0]} rows, {df.shape[1]} columns")
    
    # Convert to standardized CSV
    csv_path = UPLOAD_DIR / f"{dataset_id}.csv"
    try:
        df.to_csv(csv_path, index=False)
        print(f"Converted to CSV: {csv_path}")
    except Exception as e:
        print(f"Error converting to CSV: {e}")
    
    # Get file type for response
    file_type_map = {
        '.csv': 'CSV',
        '.xlsx': 'Excel',
        '.xls': 'Excel',
        '.json': 'JSON',
        '.tsv': 'TSV',
        '.parquet': 'Parquet',
        '.txt': 'Text',
        '.pdf': 'PDF'
    }
    file_type = file_type_map.get(file_extension, 'Unknown')
    print(f"File type: {file_type}")
    
    # Detect column types automatically
    numeric_cols = df.select_dtypes(include="number").columns.tolist()
    categorical_cols = df.select_dtypes(include="object").columns.tolist()
    datetime_cols = df.select_dtypes(include="datetime").columns.tolist()
    
    # Count missing values per column
    missing_values = {k: int(v) for k, v in df.isnull().sum().to_dict().items()}
    total_missing = int(df.isnull().sum().sum())
    
    print(f"[DEBUG] Missing values per column: {missing_values}")
    print(f"[DEBUG] Total missing values: {total_missing}")
    
    # Try to detect datetime columns if not auto-detected
    if not datetime_cols:
        for col in df.columns:
            if col not in numeric_cols and col not in categorical_cols:
                try:
                    df[col] = pd.to_datetime(df[col])
                    if pd.notna(df[col]).any():
                        datetime_cols.append(col)
                except:
                    pass
    
    # Get total rows and columns (convert to native Python int for JSON serialization)
    total_rows = int(len(df))
    total_columns = int(len(df.columns))
    column_names = df.columns.tolist()
    
    print(f"Total rows: {total_rows}, Total columns: {total_columns}")
    print(f"Column names: {column_names}")
    print(f"Numeric columns: {numeric_cols}")
    print(f"Categorical columns: {categorical_cols}")
    print(f"Datetime columns: {datetime_cols}")
    
    # Get preview data (first 10 rows)
    preview_df = df.head(10).copy()
    # Replace NaN with None for JSON compatibility
    preview_df = preview_df.where(pd.notnull(preview_df), None)
    preview_data = preview_df.to_dict(orient='records')
    print(f"Preview data: {len(preview_data)} rows")
    
    # Store metadata in database
    dataset_metadata = {
        "dataset_id": dataset_id,
        "file_name": file.filename,
        "file_type": file_type,
        "rows": total_rows,
        "columns": total_columns,
        "column_names": column_names,
        "data_types": {
            "numeric": numeric_cols,
            "categorical": categorical_cols,
            "datetime": datetime_cols
        },
        "missing_values": total_missing,
        "missing_values_per_column": missing_values,
        "preview_data": preview_data,
        "file_path": str(csv_path),
        "created_at": datetime.now().isoformat()
    }
    
    # Store in memory (replace with SQLite in production)
    datasets_storage[dataset_id] = dataset_metadata
    print(f"Dataset stored in memory")
    
    # Build column_types map
    column_types = {}
    for col in column_names:
        if col in numeric_cols:
            column_types[col] = "number"
        elif col in categorical_cols:
            column_types[col] = "string"
        elif col in datetime_cols:
            column_types[col] = "datetime"
        else:
            # Try to detect type from data
            if len(df) > 0:
                if pd.api.types.is_numeric_dtype(df[col]):
                    column_types[col] = "number"
                elif pd.api.types.is_datetime64_any_dtype(df[col]):
                    column_types[col] = "datetime"
                else:
                    column_types[col] = "string"
            else:
                column_types[col] = "string"
    
    print(f"=== Upload completed successfully ===\n")
    
    # Auto-generate report after upload
    report_info = None
    if AUTO_GENERATE_REPORT:
        try:
            # Import the report generation function
            from app.api.v1.endpoints.reports import get_report_endpoint
            report_result = await get_report_endpoint(dataset_id)
            report_info = {
                "report_id": report_result.get("report_id"),
                "report_name": report_result.get("report_name"),
                "download_url": report_result.get("download_url"),
                "auto_generated": True
            }
            print(f"Auto-generated report: {report_result.get('report_name')}")
        except Exception as e:
            print(f"Auto-report generation error: {e}")
            report_info = {"error": str(e), "auto_generated": False}
    
    response_content = {
        "dataset_id": dataset_id,
        "file_name": file.filename,
        "file_type": file_type,
        "rows": total_rows,
        "columns": total_columns,
        "column_names": column_names,
        "column_types": column_types,
        "numeric_columns": numeric_cols,
        "categorical_columns": categorical_cols,
        "missing_values": total_missing,
        "missing_values_per_column": missing_values,
        "preview_data": preview_data
    }
    
    print(f"[DEBUG] Response prepared: {total_rows} rows, {total_columns} columns")
    print(f"[DEBUG] Numeric columns: {len(numeric_cols)}, Categorical: {len(categorical_cols)}")
    
    # Add report info to response if auto-generated
    if report_info:
        response_content["report"] = report_info
    
    # Convert response to JSON with custom encoder
    # First, convert all NaN to None in the response
    response_content = convert_nan_to_none(response_content)
    json_content = json.dumps(response_content, cls=NumpyEncoder)
    from starlette.responses import Response
    return Response(
        content=json_content,
        media_type="application/json"
    )


@router.get("/{dataset_id}")
async def get_dataset(dataset_id: str):
    """Get dataset metadata"""
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset_info = datasets_storage[dataset_id]
    data_types = dataset_info.get("data_types", {})
    
    # Return in format expected by Flutter
    return {
        "id": dataset_id,
        "name": dataset_info.get("file_name", "Unknown"),
        "type": dataset_info.get("file_type", "csv"),
        "row_count": dataset_info.get("rows", 0),
        "column_count": dataset_info.get("columns", 0),
        "columns": dataset_info.get("column_names", []),
        "numeric_columns": data_types.get("numeric", []),
        "categorical_columns": data_types.get("categorical", []),
        "created_at": dataset_info.get("created_at", ""),
        "status": "completed",
        "quality_score": 0.8,
        "preview_data": dataset_info.get("preview_data", []),
    }


@router.get("/{dataset_id}/preview")
async def preview_dataset(dataset_id: str, limit: int = 10):
    """Get dataset preview (first N rows)"""
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    try:
        df = pd.read_csv(file_path)
        preview_df = df.head(limit).copy()
        # Replace NaN with None for JSON compatibility
        preview_df = preview_df.where(pd.notnull(preview_df), None)
        preview_data = convert_nan_to_none(preview_df.to_dict(orient='records'))
        return {"preview_data": preview_data, "total_rows": len(df)}
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")


@router.get("/{dataset_id}/data")
async def get_dataset_data(dataset_id: str, page: int = 1, limit: int = 100):
    """Get dataset data with pagination"""
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    try:
        df = pd.read_csv(file_path)
        start = (page - 1) * limit
        end = start + limit
        data_df = df.iloc[start:end].copy()
        data_df = data_df.where(pd.notnull(data_df), None)
        data = convert_nan_to_none(data_df.to_dict(orient='records'))
        return {
            "data": data,
            "page": page,
            "limit": limit,
            "total_rows": len(df)
        }
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")


@router.get("/{dataset_id}/columns")
async def get_dataset_columns(dataset_id: str):
    """Get dataset column information"""
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    return {
        "column_names": dataset['column_names'],
        "data_types": dataset['data_types']
    }


@router.delete("/{dataset_id}")
async def delete_dataset(dataset_id: str):
    """Delete dataset"""
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    
    # Delete files
    try:
        os.remove(dataset['file_path'])
    except:
        pass
    
    # Remove from storage
    del datasets_storage[dataset_id]
    
    return {"message": "Dataset deleted successfully"}
