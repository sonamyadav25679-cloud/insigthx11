"""
Data Analysis Endpoints - Comprehensive Dataset Analysis
Provides dataset overview, column analysis, insights, and correlation matrix
"""

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional, Dict, Any, List, Union
import pandas as pd
import numpy as np
from datetime import datetime

router = APIRouter()


def _convert_value(value):
    """Convert numpy/pandas types to serializable Python types"""
    if pd.isna(value):
        return None
    elif isinstance(value, (pd.Timestamp, datetime)):
        return str(value)
    elif isinstance(value, (np.integer, np.int64, np.int32)):
        return int(value)
    elif isinstance(value, (np.floating, np.float64, np.float32)):
        return float(value)
    elif isinstance(value, np.bool_):
        return bool(value)
    return value


def _convert_df_to_list(df: pd.DataFrame) -> List[Dict[str, Any]]:
    """Convert DataFrame to list of dictionaries"""
    data = df.to_dict(orient='records')
    for row in data:
        for key, value in row.items():
            row[key] = _convert_value(value)
    return data


class AnalyzeDataRequest(BaseModel):
    data: List[Dict[str, Any]]
    dataset_id: Optional[str] = None


@router.post("/analyze")
async def analyze_data(request: AnalyzeDataRequest):
    """
    Comprehensive data analysis endpoint
    Returns summary, column analysis, insights, and correlation matrix
    """
    try:
        # Create DataFrame from input data
        df = pd.DataFrame(request.data)
        
        if df.empty or len(df) == 0:
            raise HTTPException(status_code=400, detail="Dataset is empty")
        
        # ============= 1. DATASET OVERVIEW =============
        total_rows = len(df)
        total_columns = len(df.columns)
        
        # Identify column types
        numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
        categorical_cols = df.select_dtypes(include=['object', 'category', 'string']).columns.tolist()
        boolean_cols = df.select_dtypes(include=[np.bool_]).columns.tolist()
        
        # Calculate missing values
        missing_values = int(df.isnull().sum().sum())
        missing_by_column = df.isnull().sum().to_dict()
        
        # Calculate duplicates
        duplicates = int(df.duplicated().sum())
        
        summary = {
            "total_rows": total_rows,
            "total_columns": total_columns,
            "numeric_columns": len(numeric_cols),
            "categorical_columns": len(categorical_cols),
            "boolean_columns": len(boolean_cols),
            "missing_values": missing_values,
            "missing_percentage": round((missing_values / (total_rows * total_columns)) * 100, 2) if total_columns > 0 else 0,
            "duplicates": duplicates,
            "duplicates_percentage": round((duplicates / total_rows) * 100, 2) if total_rows > 0 else 0,
        }
        
        # ============= 2. COLUMN-BASED ANALYSIS =============
        column_analysis = {}
        
        for col in df.columns:
            col_data = df[col].dropna()
            col_type = "numeric" if col in numeric_cols else "categorical"
            
            if col_type == "numeric" and len(col_data) > 0:
                # Numeric column analysis
                stats = {
                    "mean": round(float(col_data.mean()), 2),
                    "median": round(float(col_data.median()), 2),
                    "min": _convert_value(col_data.min()),
                    "max": _convert_value(col_data.max()),
                    "std_dev": round(float(col_data.std()), 2),
                    "variance": round(float(col_data.var()), 2),
                    "q1": round(float(col_data.quantile(0.25)), 2),
                    "q3": round(float(col_data.quantile(0.75)), 2),
                }
                
                # Histogram data
                hist_counts, hist_bins = np.histogram(col_data, bins=10)
                histogram_bins = [round(float(b), 2) for b in hist_bins]
                counts = [int(c) for c in hist_counts]
                
                # Skewness and kurtosis
                skewness = round(float(col_data.skew()), 2)
                kurt = round(float(col_data.kurtosis()), 2)
                
                # Generate explanation
                explanation = _generate_numeric_explanation(col_data, stats, skewness, kurt)
                
                column_analysis[col] = {
                    "type": "numeric",
                    "statistics": stats,
                    "graph_data": {
                        "histogram_bins": histogram_bins,
                        "counts": counts,
                    },
                    "skewness": skewness,
                    "kurtosis": kurt,
                    "explanation": explanation,
                }
                
            elif col_type == "categorical" and len(col_data) > 0:
                # Categorical column analysis
                value_counts = col_data.value_counts()
                unique_values = len(value_counts)
                top_category = str(value_counts.index[0]) if len(value_counts) > 0 else None
                top_count = int(value_counts.iloc[0]) if len(value_counts) > 0 else 0
                
                frequency_data = {str(k): int(v) for k, v in value_counts.head(10).items()}
                
                # Generate explanation
                explanation = _generate_categorical_explanation(
                    col, unique_values, top_category, top_count, total_rows
                )
                
                column_analysis[col] = {
                    "type": "categorical",
                    "unique_values": unique_values,
                    "top_category": top_category,
                    "top_count": top_count,
                    "top_percentage": round((top_count / len(col_data)) * 100, 2) if len(col_data) > 0 else 0,
                    "frequency_data": frequency_data,
                    "explanation": explanation,
                }
        
        # ============= 3. CORRELATION MATRIX =============
        correlation = {}
        if len(numeric_cols) >= 2:
            corr_matrix = df[numeric_cols].corr()
            correlation = corr_matrix.to_dict()
            
            # Convert to serializable format
            correlation = {
                str(k1): {str(k2): round(v, 4) if not pd.isna(v) else 0 
                         for k2, v in v.items()} 
                for k1, v in correlation.items()
            }
        
        # ============= 4. SMART INSIGHTS GENERATOR =============
        insights = _generate_insights(df, numeric_cols, categorical_cols, summary)
        
        # ============= 5. GRAPH RECOMMENDATIONS =============
        graph_recommendations = []
        for col in numeric_cols[:5]:  # Limit to first 5 numeric
            graph_recommendations.append({
                "column": col,
                "recommended_graphs": ["histogram", "box_plot", "line_chart"]
            })
        for col in categorical_cols[:5]:  # Limit to first 5 categorical
            graph_recommendations.append({
                "column": col,
                "recommended_graphs": ["bar_chart", "pie_chart"]
            })
        
        return {
            "status": "success",
            "summary": summary,
            "column_analysis": column_analysis,
            "correlation": correlation,
            "insights": insights,
            "graph_recommendations": graph_recommendations,
            "numeric_columns": numeric_cols,
            "categorical_columns": categorical_cols,
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error analyzing data: {str(e)}")


def _generate_numeric_explanation(col_data, stats, skewness, kurt) -> str:
    """Generate explanation for numeric column"""
    mean = stats['mean']
    median = stats['median']
    
    explanations = []
    
    # Distribution shape
    if skewness > 1:
        explanations.append("The distribution is strongly right-skewed.")
    elif skewness < -1:
        explanations.append("The distribution is strongly left-skewed.")
    elif abs(skewness) < 0.5:
        explanations.append("The distribution is approximately symmetric.")
    else:
        explanations.append("The distribution is moderately skewed.")
    
    # Mean vs Median
    if mean > median * 1.1:
        explanations.append(f"Mean ({mean}) is higher than median ({median}), indicating right skew.")
    elif mean < median * 0.9:
        explanations.append(f"Mean ({mean}) is lower than median ({median}), indicating left skew.")
    
    # Range info
    explanations.append(f"Values range from {stats['min']} to {stats['max']}.")
    
    # Outliers info
    if abs(skewness) > 2 or abs(kurt) > 5:
        explanations.append("Potential outliers detected in this column.")
    
    return " ".join(explanations)


def _generate_categorical_explanation(col_name, unique_values, top_category, top_count, total_rows) -> str:
    """Generate explanation for categorical column"""
    explanations = []
    
    explanations.append(f"This column has {unique_values} unique values.")
    
    if top_category:
        percentage = (top_count / total_rows) * 100 if total_rows > 0 else 0
        explanations.append(f"'{top_category}' is the most common value with {top_count} occurrences ({percentage:.1f}%).")
        
        if percentage > 50:
            explanations.append("This is a highly dominant category.")
        elif percentage > 30:
            explanations.append("This category has a significant presence.")
    
    return " ".join(explanations)


def _generate_insights(df, numeric_cols, categorical_cols, summary) -> List[str]:
    """Generate smart insights from the data"""
    insights = []
    
    # Data quality insights
    if summary['missing_values'] > 0:
        pct = summary['missing_percentage']
        insights.append(f"{pct}% of the data contains missing values that need to be handled.")
    
    if summary['duplicates'] > 0:
        pct = summary['duplicates_percentage']
        insights.append(f"{pct}% of the records are duplicates and should be removed.")
    
    # Numeric column insights
    for col in numeric_cols[:3]:  # Limit to first 3
        col_data = df[col].dropna()
        if len(col_data) > 0:
            mean_val = round(col_data.mean(), 2)
            insights.append(f"The average {col} is {mean_val}.")
            
            # Check for high correlation potential
            if col_data.std() > col_data.mean() * 0.5:
                insights.append(f"{col} shows high variability with standard deviation of {round(col_data.std(), 2)}.")
    
    # Categorical column insights
    for col in categorical_cols[:3]:  # Limit to first 3
        col_data = df[col].dropna()
        if len(col_data) > 0:
            top_val = col_data.value_counts().index[0]
            top_pct = (col_data.value_counts().iloc[0] / len(col_data)) * 100
            insights.append(f"Most records ({top_pct:.1f}%) have {col} as '{top_val}'.")
    
    # Correlation insights
    if len(numeric_cols) >= 2:
        corr_matrix = df[numeric_cols].corr()
        
        # Find strongest correlations
        strong_correlations = []
        for i in range(len(numeric_cols)):
            for j in range(i+1, len(numeric_cols)):
                corr_val = corr_matrix.iloc[i, j]
                if not pd.isna(corr_val) and abs(corr_val) > 0.7:
                    strong_correlations.append((numeric_cols[i], numeric_cols[j], corr_val))
        
        if strong_correlations:
            for col1, col2, corr in strong_correlations[:2]:
                direction = "positive" if corr > 0 else "negative"
                insights.append(f"There is a strong {direction} correlation ({corr:.2f}) between {col1} and {col2}.")
    
    return insights[:10]  # Return max 10 insights


@router.post("/analyze/column/{column_name}")
async def analyze_column(request: AnalyzeDataRequest, column_name: str):
    """
    Analyze a specific column in detail
    """
    try:
        df = pd.DataFrame(request.data)
        
        if column_name not in df.columns:
            raise HTTPException(status_code=404, detail=f"Column '{column_name}' not found")
        
        col_data = df[column_name].dropna()
        
        if len(col_data) == 0:
            raise HTTPException(status_code=400, detail=f"Column '{column_name}' has no data")
        
        is_numeric = pd.api.types.is_numeric_dtype(df[column_name])
        
        if is_numeric:
            # Numeric analysis
            stats = {
                "mean": round(float(col_data.mean()), 2),
                "median": round(float(col_data.median()), 2),
                "min": _convert_value(col_data.min()),
                "max": _convert_value(col_data.max()),
                "std_dev": round(float(col_data.std()), 2),
            }
            
            hist_counts, hist_bins = np.histogram(col_data, bins=10)
            
            return {
                "column": column_name,
                "type": "numeric",
                "statistics": stats,
                "graph_data": {
                    "histogram_bins": [round(float(b), 2) for b in hist_bins],
                    "counts": [int(c) for c in hist_counts],
                },
            }
        else:
            # Categorical analysis
            value_counts = col_data.value_counts()
            
            return {
                "column": column_name,
                "type": "categorical",
                "unique_values": len(value_counts),
                "frequency_data": {str(k): int(v) for k, v in value_counts.items()},
            }
            
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error analyzing column: {str(e)}")


@router.post("/analyze/correlation")
async def get_correlation_matrix(request: AnalyzeDataRequest):
    """
    Get correlation matrix for numeric columns
    """
    try:
        df = pd.DataFrame(request.data)
        numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()
        
        if len(numeric_cols) < 2:
            return {
                "status": "success",
                "message": "Need at least 2 numeric columns for correlation",
                "correlation": {},
                "numeric_columns": numeric_cols,
            }
        
        corr_matrix = df[numeric_cols].corr()
        
        # Convert to serializable format
        correlation = {
            str(k1): {str(k2): round(v, 4) if not pd.isna(v) else 0 
                     for k2, v in v.items()} 
            for k1, v in corr_matrix.items()
        }
        
        return {
            "status": "success",
            "correlation": correlation,
            "numeric_columns": numeric_cols,
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error calculating correlation: {str(e)}")
