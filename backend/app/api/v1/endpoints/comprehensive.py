"""
Comprehensive Analysis Endpoints - Complete Data Processing Pipeline
Provides end-to-end data cleaning, analysis, and prediction
"""

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Optional, Dict, Any
from app.core.data_processor import (
    get_dataset, save_dataset, get_dataset_metadata,
    clean_data, comprehensive_analysis, auto_select_model, 
    generate_professional_report, train_model
)

router = APIRouter()


class CleaningRequest(BaseModel):
    dataset_id: str
    remove_duplicates: bool = True
    handle_missing: bool = True
    missing_strategy: str = "mean"  # mean, median, mode, drop
    standardize_columns: bool = True
    remove_outliers: bool = False
    fix_types: bool = True


class AnalysisRequest(BaseModel):
    dataset_id: str


class AutoModelRequest(BaseModel):
    dataset_id: str
    target_column: str


class ReportRequest(BaseModel):
    dataset_id: str
    include_cleaning: bool = True
    include_analysis: bool = True
    include_prediction: bool = True
    target_column: Optional[str] = None


@router.post("/clean")
async def clean_dataset_endpoint(request: CleaningRequest):
    """
    Clean dataset with comprehensive options and return before/after comparison
    """
    df = get_dataset(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        # Store original preview
        original_preview = df.head(5).to_dict(orient='records')
        
        # Clean the data
        options = {
            'remove_duplicates': request.remove_duplicates,
            'missing_strategy': request.missing_strategy if request.handle_missing else None,
            'standardize_columns': request.standardize_columns,
            'remove_outliers': request.remove_outliers,
            'fix_types': request.fix_types,
        }
        
        cleaned_df, cleaning_result = clean_data(df, options)
        
        # Save cleaned dataset
        metadata = get_dataset_metadata(request.dataset_id)
        cleaned_id = save_dataset(cleaned_df, f"{metadata.get('name', 'data')}_cleaned")
        
        # Get cleaned preview
        cleaned_preview = cleaned_df.head(5).to_dict(orient='records')
        
        return {
            "success": True,
            "cleaned_dataset_id": cleaned_id,
            "original_preview": original_preview,
            "cleaned_preview": cleaned_preview,
            "cleaning_result": cleaning_result,
            "explanation": _generate_cleaning_explanation(cleaning_result)
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error cleaning data: {str(e)}")


@router.post("/analyze")
async def analyze_dataset_endpoint(request: AnalysisRequest):
    """
    Perform comprehensive data analysis with detailed insights
    """
    df = get_dataset(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        analysis = comprehensive_analysis(df)
        return {
            "success": True,
            "analysis": analysis
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error analyzing data: {str(e)}")


@router.post("/auto-model")
async def auto_select_model_endpoint(request: AutoModelRequest):
    """
    Automatically select and evaluate the best ML model
    """
    df = get_dataset(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    if request.target_column not in df.columns:
        raise HTTPException(status_code=400, detail=f"Target column '{request.target_column}' not found")
    
    try:
        result = auto_select_model(df, request.target_column)
        return {
            "success": True,
            "model_selection": result
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error in auto model selection: {str(e)}")


@router.post("/train-best")
async def train_best_model_endpoint(request: AutoModelRequest):
    """
    Train the best model based on auto-selection
    """
    df = get_dataset(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    if request.target_column not in df.columns:
        raise HTTPException(status_code=400, detail=f"Target column '{request.target_column}' not found")
    
    try:
        # First auto-select
        auto_result = auto_select_model(df, request.target_column)
        
        # Determine best model type
        if auto_result['problem_type'] == 'classification':
            model_type = 'logistic_regression'  # Default to simplest
            if 'Random Forest' in auto_result.get('best_model', ''):
                model_type = 'random_forest'
        else:
            model_type = 'linear_regression'
            if 'Random Forest' in auto_result.get('best_model', ''):
                model_type = 'random_forest'
        
        # Train the model
        train_result = train_model(
            request.dataset_id,
            model_type,
            request.target_column,
            None
        )
        
        # Remove non-serializable parts
        if 'model_object' in train_result:
            del train_result['model_object']
        
        return {
            "success": True,
            "auto_selection": auto_result,
            "training": train_result,
            "model_explanation": auto_result.get('simple_explanation', ''),
            "technical_explanation": auto_result.get('technical_explanation', '')
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error training model: {str(e)}")


@router.post("/report")
async def generate_report_endpoint(request: ReportRequest):
    """
    Generate a comprehensive professional report
    """
    df = get_dataset(request.dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        cleaning_result = None
        analysis_result = None
        prediction_result = None
        
        # Include cleaning if requested
        if request.include_cleaning:
            _, cleaning_result = clean_data(df, {
                'remove_duplicates': True,
                'missing_strategy': 'mean',
                'standardize_columns': True,
                'remove_outliers': False,
                'fix_types': True,
            })
        
        # Include analysis if requested
        if request.include_analysis:
            analysis_result = comprehensive_analysis(df)
        
        # Include prediction if requested and target column provided
        if request.include_prediction and request.target_column:
            if request.target_column not in df.columns:
                raise HTTPException(status_code=400, detail=f"Target column '{request.target_column}' not found")
            
            prediction_result = auto_select_model(df, request.target_column)
            
            # Also train the best model
            try:
                if prediction_result['problem_type'] == 'classification':
                    model_type = 'random_forest'
                else:
                    model_type = 'random_forest'
                
                train_result = train_model(request.dataset_id, model_type, request.target_column, None)
                if 'model_object' in train_result:
                    del train_result['model_object']
                prediction_result['training_result'] = train_result
            except:
                pass
        
        # Generate the report
        report = generate_professional_report(
            request.dataset_id,
            cleaning_result,
            analysis_result,
            prediction_result
        )
        
        return {
            "success": True,
            "report": report
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error generating report: {str(e)}")


@router.get("/insights/{dataset_id}")
async def get_quick_insights(dataset_id: str):
    """
    Get quick insights without full analysis
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        # Basic stats
        numeric_cols = df.select_dtypes(include=['number']).columns.tolist()
        
        insights = {
            "overview": {
                "rows": len(df),
                "columns": len(df.columns),
                "numeric_cols": len(numeric_cols),
                "missing_pct": round(df.isnull().sum().sum() / (df.shape[0] * df.shape[1]) * 100, 2),
                "duplicate_pct": round(df.duplicated().sum() / len(df) * 100, 2)
            },
            "quick_facts": []
        }
        
        # Generate quick facts
        if len(numeric_cols) >= 2:
            corr = df[numeric_cols].corr()
            strong_corrs = []
            for i in range(len(numeric_cols)):
                for j in range(i+1, len(numeric_cols)):
                    if abs(corr.iloc[i,j]) > 0.7:
                        strong_corrs.append(f"{numeric_cols[i]} ↔ {numeric_cols[j]}: {corr.iloc[i,j]:.2f}")
            
            if strong_corrs:
                insights["quick_facts"].append(f"Strong correlations: {', '.join(strong_corrs[:3])}")
        
        # Top correlations
        if len(numeric_cols) >= 2:
            corr = df[numeric_cols].corr()
            top_corrs = []
            for i in range(len(numeric_cols)):
                for j in range(i+1, len(numeric_cols)):
                    top_corrs.append({
                        "vars": f"{numeric_cols[i]} - {numeric_cols[j]}",
                        "corr": round(corr.iloc[i,j], 3)
                    })
            top_corrs.sort(key=lambda x: abs(x['corr']), reverse=True)
            insights["top_correlations"] = top_corrs[:5]
        
        return {
            "success": True,
            "insights": insights
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error getting insights: {str(e)}")


def _generate_cleaning_explanation(cleaning_result) -> Dict[str, str]:
    """Generate human-readable explanation of cleaning results"""
    improvements = cleaning_result.get('improvements', {})
    log = cleaning_result.get('cleaning_log', [])
    
    simple_explanation = "We performed the following data cleaning steps:\\n"
    for action in log[:5]:
        simple_explanation += f"\\n• {action.get('description', 'Action performed')}"
    
    technical_explanation = f"""
Data Cleaning Summary:
- Original rows: {cleaning_result['original_stats']['row_count']}
- Cleaned rows: {cleaning_result['after_stats']['row_count']}
- Rows removed: {improvements.get('rows_removed', 0)}
- Duplicates removed: {improvements.get('duplicates_removed', 0)}
- Missing values handled: {improvements.get('null_values_handled', 0)}
    """
    
    return {
        "simple": simple_explanation,
        "technical": technical_explanation
    }
