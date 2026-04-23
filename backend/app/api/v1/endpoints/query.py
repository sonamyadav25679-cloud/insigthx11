"""
Natural Language Query Endpoints - AI-Powered Data Queries
"""

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional, Dict, Any
from app.core.data_processor import get_dataset, process_natural_query, DATASETS

router = APIRouter()


class QueryRequest(BaseModel):
    dataset_id: str
    query: str


@router.post("/ask")
async def ask_question(request: QueryRequest):
    """
    Ask natural language questions about your data
    """
    df = get_dataset(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        result = process_natural_query(request.dataset_id, request.query)
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error processing query: {str(e)}")


@router.get("/suggestions/{dataset_id}")
async def get_query_suggestions(dataset_id: str):
    """
    Get suggested questions based on the dataset structure
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    import numpy as np
    
    suggestions = []
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object', 'category']).columns.tolist()
    date_cols = [col for col in df.columns if 'date' in col.lower() or 'time' in col.lower()]
    
    # Statistical queries
    for col in numeric_cols[:3]:
        suggestions.extend([
            f"What is the average {col}?",
            f"What is the maximum {col}?",
            f"What is the minimum {col}?",
            f"What is the total {col}?",
            f"Show me the distribution of {col}",
        ])
    
    # Trend queries
    if date_cols and numeric_cols:
        suggestions.extend([
            f"What is the trend for {numeric_cols[0]}?",
            f"How has {numeric_cols[0]} changed over time?",
            f"Is {numeric_cols[0]} increasing or decreasing?",
        ])
    
    # Correlation queries
    if len(numeric_cols) >= 2:
        suggestions.extend([
            f"What is the correlation between {numeric_cols[0]} and {numeric_cols[1]}?",
            f"Are {numeric_cols[0]} and {numeric_cols[1]} related?",
        ])
    
    # Data quality queries
    suggestions.extend([
        "How many rows are in the dataset?",
        "What columns have missing values?",
        "Show me the data quality report",
    ])
    
    # Categorical queries
    for col in categorical_cols[:2]:
        suggestions.extend([
            f"What are the unique values in {col}?",
            f"What is the most common {col}?",
        ])
    
    # Limit suggestions
    suggestions = suggestions[:20]
    
    return {
        "dataset_id": dataset_id,
        "suggestions": suggestions,
        "available_columns": {
            "numeric": numeric_cols,
            "categorical": categorical_cols,
            "date": date_cols
        }
    }


@router.get("/history/{dataset_id}")
async def get_query_history(dataset_id: str):
    """
    Get query history for a dataset (in production, store in database)
    """
    # For now, return empty - in production, track queries in database
    return {
        "dataset_id": dataset_id,
        "history": []
    }
