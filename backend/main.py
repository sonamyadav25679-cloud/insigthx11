"""
Dataset Upload Module - FastAPI Backend
Supports: CSV, Excel, JSON, TSV, Parquet, PDF (with table extraction)
"""
import os
import uuid
import pandas as pd
from datetime import datetime
from fastapi import FastAPI, UploadFile, File, HTTPException
from fastapi.middleware.cors import CORSMiddleware
import io
import pdfplumber

app = FastAPI()

# Enable CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# In-memory dataset storage
datasets = {}


@app.get("/")
def home():
    return {"message": "Dataset Upload API Running"}


@app.get("/health")
def health():
    return {"status": "healthy"}


def extract_tables_from_pdf(file_content: bytes) -> pd.DataFrame:
    """Extract tables from PDF using pdfplumber"""
    tables = []
    
    with pdfplumber.open(io.BytesIO(file_content)) as pdf:
        for page in pdf.pages:
            table = page.extract_table()
            if table and len(table) > 1:
                df_table = pd.DataFrame(table[1:], columns=table[0])
                tables.append(df_table)
    
    if not tables:
        raise HTTPException(
            status_code=400,
            detail="No tabular data detected in the uploaded PDF file."
        )
    
    return pd.concat(tables, ignore_index=True)


@app.post("/upload")
async def upload_dataset(file: UploadFile = File(...)):
    """Upload and process dataset file"""
    try:
        filename = file.filename
        ext = filename.split(".")[-1].lower() if "." in filename else ""
        
        # Read file content
        contents = await file.read()
        
        df = None
        
        # CSV
        if ext == "csv":
            df = pd.read_csv(io.BytesIO(contents))
        
        # Excel (.xlsx, .xls)
        elif ext in ["xlsx", "xls"]:
            df = pd.read_excel(io.BytesIO(contents), engine="openpyxl")
        
        # JSON
        elif ext == "json":
            df = pd.read_json(io.BytesIO(contents))
        
        # TSV
        elif ext == "tsv":
            df = pd.read_csv(io.BytesIO(contents), sep="\t")
        
        # TXT (auto detect delimiter)
        elif ext == "txt":
            df = pd.read_csv(io.BytesIO(contents), sep=None, engine="python")
        
        # Parquet
        elif ext == "parquet":
            df = pd.read_parquet(io.BytesIO(contents))
        
        # PDF (extract tables)
        elif ext == "pdf":
            df = extract_tables_from_pdf(contents)
        
        else:
            raise HTTPException(
                status_code=400,
                detail=f"Unsupported file format: {ext}. Please upload CSV, Excel, JSON, TSV, TXT, Parquet, or PDF."
            )
        
        # Validate DataFrame
        if df is None or df.empty:
            raise HTTPException(
                status_code=400,
                detail="The uploaded file appears to be empty or could not be parsed."
            )
        
        # Generate dataset ID
        dataset_id = str(uuid.uuid4())
        
        # Store dataset in memory
        datasets[dataset_id] = {
            "df": df,
            "filename": filename,
            "created_at": datetime.now()
        }
        
        # Generate preview (first 10 rows)
        preview = df.head(10).fillna("").to_dict(orient="records")
        
        # Detect column types
        column_types = {}
        for col in df.columns:
            dtype = str(df[col].dtype)
            if 'int' in dtype or 'float' in dtype:
                column_types[col] = "number"
            elif 'object' in dtype:
                column_types[col] = "string"
            elif 'datetime' in dtype:
                column_types[col] = "datetime"
            else:
                column_types[col] = "string"
        
        # Return response
        return {
            "dataset_id": dataset_id,
            "file_name": filename,
            "file_type": ext.upper(),
            "rows": int(df.shape[0]),
            "columns": int(df.shape[1]),
            "column_names": df.columns.tolist(),
            "column_types": column_types,
            "preview_data": preview
        }
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=500,
            detail=f"Failed to process dataset: {str(e)}"
        )


@app.get("/dataset/{dataset_id}")
async def get_dataset(dataset_id: str):
    """Get dataset metadata"""
    if dataset_id not in datasets:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    data = datasets[dataset_id]
    df = data["df"]
    
    return {
        "dataset_id": dataset_id,
        "file_name": data["filename"],
        "rows": int(df.shape[0]),
        "columns": int(df.shape[1]),
        "column_names": df.columns.tolist()
    }


@app.get("/dataset/{dataset_id}/data")
async def get_dataset_data(dataset_id: str, page: int = 1, limit: int = 100):
    """Get dataset data with pagination"""
    if dataset_id not in datasets:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    df = datasets[dataset_id]["df"]
    start = (page - 1) * limit
    end = start + limit
    
    data = df.iloc[start:end].fillna("").to_dict(orient="records")
    
    return {
        "data": data,
        "page": page,
        "limit": limit,
        "total_rows": int(df.shape[0])
    }
