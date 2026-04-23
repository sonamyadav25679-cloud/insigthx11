"""
Enhanced Prediction Engine - Machine Learning
Uses Multiple ML Models with Auto-Selection and Ensemble Methods
Simple but powerful predictions
"""
import pandas as pd
import numpy as np
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional, List, Dict, Any
from sklearn.linear_model import LinearRegression, Ridge, Lasso, ElasticNet, LogisticRegression
from sklearn.ensemble import RandomForestRegressor, GradientBoostingRegressor, VotingRegressor, AdaBoostRegressor, RandomForestClassifier, GradientBoostingClassifier
from sklearn.tree import DecisionTreeRegressor, DecisionTreeClassifier
from sklearn.preprocessing import StandardScaler, PolynomialFeatures, LabelEncoder
from sklearn.model_selection import cross_val_score, TimeSeriesSplit
from sklearn.metrics import mean_squared_error, mean_absolute_error, r2_score, accuracy_score, classification_report
import warnings
warnings.filterwarnings('ignore')

router = APIRouter()

# Store trained models
trained_models = {}

# Store trained classification models
trained_classification_models = {}


class TrainRequest(BaseModel):
    dataset_id: str
    target_column: str
    features: Optional[List[str]] = None
    model_type: str = "auto"  # auto, linear, forest, gradient, ensemble


def prepare_features(df: pd.DataFrame, target_col: str, date_col: str = None) -> tuple:
    """Prepare features for training"""
    df = df.copy()
    
    # Detect date column if not provided
    if date_col is None:
        for col in df.columns:
            if col != target_col:
                try:
                    df[col] = pd.to_datetime(df[col])
                    if pd.notna(df[col]).any():
                        date_col = col
                        break
                except:
                    pass
    
    # Create time-based features
    if date_col and date_col in df.columns:
        df['time_index'] = (df[date_col] - df[date_col].min()).dt.days
        df['month'] = df[date_col].dt.month
        df['year'] = df[date_col].dt.year
        df['day_of_week'] = df[date_col].dt.dayofweek
        df['quarter'] = df[date_col].dt.quarter
        X = df[['time_index', 'month', 'year', 'day_of_week', 'quarter']].values
    else:
        # Use index as feature with polynomial features
        X = np.arange(len(df)).reshape(-1, 1)
    
    y = df[target_col].values
    
    # Handle NaN values
    mask = ~np.isnan(y)
    X = X[mask]
    y = y[mask]
    
    return X, y, date_col


def train_all_models(X: np.ndarray, y: np.ndarray) -> Dict[str, Any]:
    """Train multiple models and return results"""
    results = {}
    
    # Scale features for better performance
    scaler = StandardScaler()
    X_scaled = scaler.fit_transform(X)
    
    # Define models
    models = {
        'linear': LinearRegression(),
        'ridge': Ridge(alpha=1.0),
        'lasso': Lasso(alpha=0.1),
        'elasticnet': ElasticNet(alpha=0.1, l1_ratio=0.5),
        'decision_tree': DecisionTreeRegressor(max_depth=5, random_state=42),
        'random_forest': RandomForestRegressor(n_estimators=50, max_depth=5, random_state=42),
        'gradient_boosting': GradientBoostingRegressor(n_estimators=50, max_depth=3, random_state=42),
        'adaboost': AdaBoostRegressor(n_estimators=50, random_state=42),
    }
    
    # Use TimeSeriesSplit for cross-validation (better for time series)
    tscv = TimeSeriesSplit(n_splits=min(5, len(X) // 2))
    
    for name, model in models.items():
        try:
            # Cross-validation
            cv_scores = cross_val_score(model, X_scaled, y, cv=tscv, scoring='r2')
            
            # Train on full data
            model.fit(X_scaled, y)
            
            # Predictions
            y_pred = model.predict(X_scaled)
            
            # Metrics
            mse = mean_squared_error(y, y_pred)
            rmse = np.sqrt(mse)
            mae = mean_absolute_error(y, y_pred)
            r2 = r2_score(y, y_pred)
            
            results[name] = {
                'model': model,
                'scaler': scaler,
                'cv_r2_mean': np.mean(cv_scores),
                'cv_r2_std': np.std(cv_scores),
                'train_r2': r2,
                'rmse': rmse,
                'mae': mae,
                'mse': mse,
            }
        except Exception as e:
            print(f"Error training {name}: {e}")
            continue
    
    return results


def get_best_model(results: Dict[str, Any]) -> str:
    """Get the best model based on CV score"""
    best_name = None
    best_score = -float('inf')
    
    for name, data in results.items():
        score = data['cv_r2_mean']
        if score > best_score:
            best_score = score
            best_name = name
    
    return best_name


def create_ensemble(X: np.ndarray, y: np.ndarray, results: Dict[str, Any]) -> tuple:
    """Create an ensemble of the best models"""
    scaler = StandardScaler()
    X_scaled = scaler.fit_transform(X)
    
    # Get top 3 models
    sorted_models = sorted(results.items(), key=lambda x: x[1]['cv_r2_mean'], reverse=True)[:3]
    
    estimators = []
    for name, data in sorted_models:
        # Recreate fresh models for ensemble
        if name == 'linear':
            estimators.append(('linear', LinearRegression()))
        elif name == 'ridge':
            estimators.append(('ridge', Ridge(alpha=1.0)))
        elif name == 'lasso':
            estimators.append(('lasso', Lasso(alpha=0.1)))
        elif name == 'elasticnet':
            estimators.append(('elasticnet', ElasticNet(alpha=0.1, l1_ratio=0.5)))
        elif name == 'decision_tree':
            estimators.append(('dt', DecisionTreeRegressor(max_depth=5, random_state=42)))
        elif name == 'random_forest':
            estimators.append(('rf', RandomForestRegressor(n_estimators=50, max_depth=5, random_state=42)))
        elif name == 'gradient_boosting':
            estimators.append(('gb', GradientBoostingRegressor(n_estimators=50, max_depth=3, random_state=42)))
        elif name == 'adaboost':
            estimators.append(('ada', AdaBoostRegressor(n_estimators=50, random_state=42)))
    
    if len(estimators) >= 2:
        ensemble = VotingRegressor(estimators=estimators)
        ensemble.fit(X_scaled, y)
        
        y_pred = ensemble.predict(X_scaled)
        r2 = r2_score(y, y_pred)
        rmse = np.sqrt(mean_squared_error(y, y_pred))
        mae = mean_absolute_error(y, y_pred)
        
        return ensemble, scaler, {'r2': r2, 'rmse': rmse, 'mae': mae}
    
    return None, scaler, None


def detect_problem_type(y: np.ndarray) -> str:
    """Detect if the problem is classification or regression"""
    # Check if target has few unique values (likely classification)
    unique_values = len(np.unique(y))
    
    # If fewer than 10 unique values, treat as classification
    if unique_values <= 10:
        return 'classification'
    return 'regression'


def train_classification_models(X: np.ndarray, y: np.ndarray) -> Dict[str, Any]:
    """Train multiple classification models and return results"""
    results = {}
    
    # Encode labels if they're strings
    le = LabelEncoder()
    y_encoded = le.fit_transform(y)
    
    # Scale features
    scaler = StandardScaler()
    X_scaled = scaler.fit_transform(X)
    
    # Define classification models
    models = {
        'decision_tree': DecisionTreeClassifier(max_depth=5, random_state=42),
        'random_forest': RandomForestClassifier(n_estimators=50, max_depth=5, random_state=42),
        'gradient_boosting': GradientBoostingClassifier(n_estimators=50, max_depth=3, random_state=42),
        'logistic_regression': LogisticRegression(max_iter=200, random_state=42),
    }
    
    # Use stratified k-fold for cross-validation
    from sklearn.model_selection import StratifiedKFold
    skf = StratifiedKFold(n_splits=min(5, len(X)), shuffle=True, random_state=42)
    
    for name, model in models.items():
        try:
            # Cross-validation
            cv_scores = cross_val_score(model, X_scaled, y_encoded, cv=skf, scoring='accuracy')
            
            # Train on full data
            model.fit(X_scaled, y_encoded)
            
            # Predictions
            y_pred = model.predict(X_scaled)
            accuracy = accuracy_score(y_encoded, y_pred)
            
            results[name] = {
                'model': model,
                'scaler': scaler,
                'label_encoder': le,
                'cv_accuracy_mean': float(np.mean(cv_scores)),
                'cv_accuracy_std': float(np.std(cv_scores)),
                'train_accuracy': float(accuracy),
                'classes': le.classes_.tolist()
            }
        except Exception as e:
            print(f"Error training {name}: {e}")
            continue
    
    return results


def get_best_classification_model(results: Dict[str, Any]) -> str:
    """Get the best classification model based on CV score"""
    best_name = None
    best_score = -1
    
    for name, data in results.items():
        if data['cv_accuracy_mean'] > best_score:
            best_score = data['cv_accuracy_mean']
            best_name = name
    
    return best_name


class TrainClassificationRequest(BaseModel):
    dataset_id: str
    target_column: str
    features: Optional[List[str]] = None
    model_type: str = "auto"  # auto, decision_tree, random_forest, gradient_boosting, logistic_regression


@router.get("/models")
async def list_models():
    """List all trained models"""
    models_list = []
    for model_id, model_info in trained_models.items():
        models_list.append({
            "model_id": model_id,
            "dataset_id": model_info.get("dataset_id", ""),
            "target_column": model_info.get("target_column", ""),
            "model_type": model_info.get("model_type", "auto"),
            "best_model": model_info.get("best_model", ""),
            "accuracy": model_info.get("accuracy", 0.0),
            "trained_at": model_info.get("trained_at", ""),
        })
    return {"models": models_list, "total": len(models_list)}


@router.post("/train")
async def train_model(request: TrainRequest):
    """
    Enhanced Prediction with Multiple Models and Auto-Selection
    
    Features:
    - Multiple ML algorithms (Linear, Ridge, Lasso, Random Forest, Gradient Boosting, etc.)
    - Cross-validation for model selection
    - Ensemble methods for better predictions
    - Automatic best model selection
    """
    from app.api.v1.endpoints.dataset import datasets_storage
    from app.api.v1.endpoints.cleaning import cleaned_datasets
    
    # Get file path
    file_path = None
    if request.dataset_id in cleaned_datasets:
        file_path = cleaned_datasets[request.dataset_id]['file_path']
    elif request.dataset_id in datasets_storage:
        file_path = datasets_storage[request.dataset_id]['file_path']
    else:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        df = pd.read_csv(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")
    
    # Validate target column
    if request.target_column not in df.columns:
        raise HTTPException(status_code=400, detail=f"Target column '{request.target_column}' not found")
    
    # Check if target is numeric
    if df[request.target_column].dtype not in ['int64', 'float64']:
        raise HTTPException(status_code=400, detail="Target column must be numeric")
    
    # Prepare features
    X, y, date_col = prepare_features(df, request.target_column)
    
    if len(y) < 3:
        raise HTTPException(status_code=400, detail="Need at least 3 data points for prediction")
    
    # Train all models
    model_results = train_all_models(X, y)
    
    if not model_results:
        raise HTTPException(status_code=400, detail="Failed to train any models")
    
    # Get best model
    best_model_name = get_best_model(model_results)
    best_model_data = model_results[best_model_name]
    
    # Create ensemble
    ensemble, ensemble_scaler, ensemble_metrics = create_ensemble(X, y, model_results)
    
    # Determine which model to use based on request or auto-select
    if request.model_type == "ensemble" and ensemble:
        final_model = ensemble
        final_scaler = ensemble_scaler
        final_metrics = ensemble_metrics
        final_name = "ensemble"
    elif request.model_type in model_results:
        final_model = model_results[request.model_type]['model']
        final_scaler = model_results[request.model_type]['scaler']
        final_name = request.model_type
        final_metrics = {
            'r2': model_results[request.model_type]['train_r2'],
            'rmse': model_results[request.model_type]['rmse'],
            'mae': model_results[request.model_type]['mae'],
        }
    else:
        # Use best model
        final_model = best_model_data['model']
        final_scaler = best_model_data['scaler']
        final_name = best_model_name
        final_metrics = {
            'r2': best_model_data['train_r2'],
            'rmse': best_model_data['rmse'],
            'mae': best_model_data['mae'],
        }
    
    # Predict future values (next 12 periods)
    future_periods = 12
    
    # Generate future X values
    if date_col:
        start_date = df[date_col].min()
        future_dates = [start_date + pd.Timedelta(days=int(i * 30)) for i in range(1, future_periods + 1)]
        
        # Create future feature matrix
        future_X = np.array([
            [
                (start_date + pd.Timedelta(days=int(i * 30)) - start_date).days,
                (start_date + pd.Timedelta(days=int(i * 30))).month,
                (start_date + pd.Timedelta(days=int(i * 30))).year,
                (start_date + pd.Timedelta(days=int(i * 30))).dayofweek,
                (start_date + pd.Timedelta(days=int(i * 30))).quarter,
            ]
            for i in range(1, future_periods + 1)
        ])
        x_values = [d.strftime('%Y-%m-%d') for d in future_dates]
    else:
        last_index = X[-1][0] if len(X.shape) > 1 else len(X) - 1
        future_X = np.arange(last_index + 1, last_index + 1 + future_periods).reshape(-1, 1)
        x_values = [f"Period {i+1}" for i in range(future_periods)]
    
    # Scale and predict
    future_X_scaled = final_scaler.transform(future_X)
    future_predictions = final_model.predict(future_X_scaled)
    
    # Ensure predictions are not negative for certain domains
    if df[request.target_column].min() >= 0:
        future_predictions = np.maximum(future_predictions, 0)
    
    # Historical predictions for chart
    X_scaled = final_scaler.transform(X)
    historical_predictions = final_model.predict(X_scaled)
    
    # Calculate growth percentage
    if len(y) > 0 and y[-1] != 0:
        growth_pct = ((future_predictions[-1] - y[-1]) / y[-1] * 100)
    else:
        growth_pct = 0
    
    # Generate explanation
    accuracy_pct = final_metrics['r2'] * 100 if final_metrics['r2'] > 0 else 0
    
    if growth_pct > 0:
        explanation = f"Model trained successfully using {final_name} algorithm. Accuracy: {accuracy_pct:.1f}%. Values expected to grow by {abs(growth_pct):.1f}% in the next {future_periods} periods."
    elif growth_pct < 0:
        explanation = f"Model trained successfully using {final_name} algorithm. Accuracy: {accuracy_pct:.1f}%. Values expected to decrease by {abs(growth_pct):.1f}% in the next {future_periods} periods."
    else:
        explanation = f"Model trained successfully using {final_name} algorithm. Accuracy: {accuracy_pct:.1f}%. Values expected to remain stable in the next {future_periods} periods."
    
    # Store model
    model_id = f"{request.dataset_id}_{request.target_column}"
    trained_models[model_id] = {
        "model": final_model,
        "scaler": final_scaler,
        "date_col": date_col,
        "target": request.target_column,
        "model_type": final_name,
        "best_model": best_model_name,
        "accuracy": final_metrics['r2'],
        "dataset_id": request.dataset_id,
        "all_models": model_results,
    }
    
    # Prepare model comparison
    model_comparison = []
    for name, data in sorted(model_results.items(), key=lambda x: x[1]['cv_r2_mean'], reverse=True):
        model_comparison.append({
            "name": name,
            "cv_r2_score": float(data['cv_r2_mean']),
            "train_r2": float(data['train_r2']),
            "rmse": float(data['rmse']),
            "mae": float(data['mae']),
        })
    
    # Prepare response
    return {
        "model_id": model_id,
        "model_type": final_name,
        "best_model": best_model_name,
        "target_column": request.target_column,
        "date_column": date_col if date_col else "index",
        "training_samples": len(y),
        "metrics": {
            "r_squared": float(final_metrics['r2']),
            "rmse": float(final_metrics['rmse']),
            "mae": float(final_metrics['mae']),
            "accuracy_percent": float(accuracy_pct),
        },
        "model_comparison": model_comparison,
        "prediction_chart": {
            "type": "line",
            "title": f"{request.target_column} Prediction ({final_name})",
            "x": x_values,
            "y": [float(v) for v in future_predictions],
            "historical_x": [str(i) for i in range(len(y))],
            "historical_y": [float(v) for v in historical_predictions],
            "explanation": explanation,
            "x_label": date_col if date_col else "Period",
            "y_label": request.target_column
        },
        "future_values": [
            {"period": x_values[i], request.target_column: float(future_predictions[i])}
            for i in range(future_periods)
        ],
        "growth_percentage": float(growth_pct),
        "explanation": explanation
    }


@router.get("/forecast/{dataset_id}")
async def get_forecast(dataset_id: str, column: str, periods: int = 12):
    """Get forecast for a specific column with enhanced models"""
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    try:
        df = pd.read_csv(file_path)
        
        if column not in df.columns:
            raise HTTPException(status_code=400, detail=f"Column {column} not found")
        
        if df[column].dtype not in ['int64', 'float64']:
            raise HTTPException(status_code=400, detail="Column must be numeric")
        
        # Prepare features
        X, y, date_col = prepare_features(df, column)
        
        # Train all models
        model_results = train_all_models(X, y)
        best_model_name = get_best_model(model_results)
        best_model_data = model_results[best_model_name]
        
        # Create ensemble
        ensemble, ensemble_scaler, ensemble_metrics = create_ensemble(X, y, model_results)
        
        # Use best model or ensemble
        if ensemble and ensemble_metrics['r2'] > best_model_data['train_r2']:
            final_model = ensemble
            final_scaler = ensemble_scaler
            final_name = "ensemble"
            final_metrics = ensemble_metrics
        else:
            final_model = best_model_data['model']
            final_scaler = best_model_data['scaler']
            final_name = best_model_name
            final_metrics = {
                'r2': best_model_data['train_r2'],
                'rmse': best_model_data['rmse'],
                'mae': best_model_data['mae'],
            }
        
        # Generate future X values
        if date_col:
            start_date = df[date_col].min()
            future_dates = [start_date + pd.Timedelta(days=int(i * 30)) for i in range(1, periods + 1)]
            
            future_X = np.array([
                [
                    (start_date + pd.Timedelta(days=int(i * 30)) - start_date).days,
                    (start_date + pd.Timedelta(days=int(i * 30))).month,
                    (start_date + pd.Timedelta(days=int(i * 30))).year,
                    (start_date + pd.Timedelta(days=int(i * 30))).dayofweek,
                    (start_date + pd.Timedelta(days=int(i * 30))).quarter,
                ]
                for i in range(1, periods + 1)
            ])
            x_values = [d.strftime('%Y-%m-%d') for d in future_dates]
        else:
            last_index = X[-1][0] if len(X.shape) > 1 else len(X) - 1
            future_X = np.arange(last_index + 1, last_index + 1 + periods).reshape(-1, 1)
            x_values = [f"Period {i+1}" for i in range(periods)]
        
        # Predict
        future_X_scaled = final_scaler.transform(future_X)
        predictions = final_model.predict(future_X_scaled)
        
        # Ensure non-negative predictions
        if df[column].min() >= 0:
            predictions = np.maximum(predictions, 0)
        
        return {
            "column": column,
            "model_type": final_name,
            "periods": periods,
            "metrics": {
                "r_squared": float(final_metrics['r2']),
                "rmse": float(final_metrics['rmse']),
                "mae": float(final_metrics['mae']),
            },
            "predictions": [
                {"period": x_values[i], column: float(predictions[i])}
                for i in range(periods)
            ],
            "chart": {
                "x": x_values,
                "y": [float(v) for v in predictions]
            }
        }
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error: {str(e)}")


@router.post("/predict/{dataset_id}")
async def predict(dataset_id: str):
    """
    Simple but Powerful Prediction
    Auto-detects numeric columns and uses best model for each
    """
    from app.api.v1.endpoints.dataset import datasets_storage
    
    # Load Dataset
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")

    file_path = datasets_storage[dataset_id]["file_path"]

    try:
        df = pd.read_csv(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

    # Detect ALL numeric columns
    numeric_cols = df.select_dtypes(include=[np.number]).columns.tolist()

    if not numeric_cols:
        raise HTTPException(status_code=400, detail="No numeric columns found")

    # Predict for each numeric column
    column_predictions = []
    
    # Calculate number of future steps
    total_rows = len(df)
    future_steps = min(max(10, total_rows // 10), 20)
    
    for target_column in numeric_cols:
        # Get the data for this column
        y = df[target_column].dropna().values
        
        if len(y) < 3:
            continue
            
        # Use index as feature
        X = np.arange(len(y)).reshape(-1, 1)
        
        # Train multiple models
        model_results = train_all_models(X, y)
        
        if not model_results:
            continue
        
        # Get best model
        best_model_name = get_best_model(model_results)
        best_model_data = model_results[best_model_name]
        
        # Try ensemble
        ensemble, ensemble_scaler, ensemble_metrics = create_ensemble(X, y, model_results)
        
        # Use best option
        if ensemble and ensemble_metrics and ensemble_metrics['r2'] > best_model_data['train_r2']:
            final_model = ensemble
            final_scaler = ensemble_scaler
            final_name = "ensemble"
            final_metrics = ensemble_metrics
        else:
            final_model = best_model_data['model']
            final_scaler = best_model_data['scaler']
            final_name = best_model_name
            final_metrics = {
                'r2': best_model_data['train_r2'],
                'rmse': best_model_data['rmse'],
                'mae': best_model_data['mae'],
            }
        
        # Predict future values
        future_X = np.arange(len(y), len(y) + future_steps).reshape(-1, 1)
        future_X_scaled = final_scaler.transform(future_X)
        predictions = final_model.predict(future_X_scaled)
        
        # Ensure non-negative
        if df[target_column].min() >= 0:
            predictions = np.maximum(predictions, 0)
        
        # Historical predictions
        X_scaled = final_scaler.transform(X)
        historical_preds = final_model.predict(X_scaled)
        
        # Create chart data
        chart_x = [f"{i+1}" for i in range(len(y))] + [
            f"F{i+1}" for i in range(future_steps)
        ]
        
        # All y values (historical + predicted)
        chart_y = [float(v) for v in list(y) + list(predictions)]
        
        # Future values only
        future_values = [
            {"period": f"F{i+1}", "value": float(predictions[i])}
            for i in range(future_steps)
        ]
        
        # Calculate trend
        slope = float(final_model.coef_[0]) if hasattr(final_model, 'coef_') else 0
        trend = "increasing" if slope > 0 else "decreasing" if slope < 0 else "stable"
        
        column_predictions.append({
            "column": target_column,
            "model_used": final_name,
            "accuracy": float(final_metrics['r2']) * 100,
            "historical_count": len(y),
            "trend": trend,
            "slope": slope,
            "metrics": {
                "r2": float(final_metrics['r2']),
                "rmse": float(final_metrics['rmse']),
                "mae": float(final_metrics['mae']),
            },
            "chart_x": chart_x,
            "chart_y": chart_y,
            "future_values": future_values
        })

    # Generate explanation
    num_cols = len(column_predictions)
    avg_accuracy = sum(p['accuracy'] for p in column_predictions) / num_cols if num_cols > 0 else 0
    
    explanation = (
        f"Analyzed {num_cols} numeric column(s) using multiple ML algorithms (Linear, Ridge, Random Forest, Gradient Boosting, Ensemble). "
        f"Best model selected automatically for each column. "
        f"Average accuracy: {avg_accuracy:.1f}%. "
        f"Predicted {future_steps} future values for each column. "
        f"The chart shows historical data (blue) and predicted values (green)."
    )

    # Return response
    return {
        "dataset_info": {
            "total_rows": total_rows,
            "total_columns": len(df.columns),
            "numeric_columns": numeric_cols,
            "future_periods": future_steps,
            "average_accuracy": avg_accuracy
        },
        "column_predictions": column_predictions,
        "explanation": explanation
    }


@router.get("/model/{model_id}")
async def get_model(model_id: str):
    """Get model details"""
    if model_id not in trained_models:
        raise HTTPException(status_code=404, detail="Model not found")
    
    model_info = trained_models[model_id]
    model = model_info["model"]
    
    return {
        "model_id": model_id,
        "target_column": model_info["target"],
        "date_column": model_info["date_col"],
        "model_type": model_info["model_type"],
        "best_model": model_info["best_model"],
        "accuracy": model_info["accuracy"],
    }


@router.post("/classify")
async def train_classification_model(request: TrainClassificationRequest):
    """
    Train a Classification Model
    
    Supports Decision Tree, Random Forest, Gradient Boosting, and Logistic Regression
    Works with categorical target columns (like Iris dataset species)
    """
    from app.api.v1.endpoints.dataset import datasets_storage
    from app.api.v1.endpoints.cleaning import cleaned_datasets
    
    # Get file path
    file_path = None
    if request.dataset_id in cleaned_datasets:
        file_path = cleaned_datasets[request.dataset_id]['file_path']
    elif request.dataset_id in datasets_storage:
        file_path = datasets_storage[request.dataset_id]['file_path']
    else:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        df = pd.read_csv(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")
    
    # Validate target column
    if request.target_column not in df.columns:
        raise HTTPException(status_code=400, detail=f"Target column '{request.target_column}' not found")
    
    # Get feature columns (all columns except target)
    feature_cols = [col for col in df.columns if col != request.target_column]
    
    # Handle categorical features by encoding them
    X_data = df[feature_cols].copy()
    label_encoders = {}
    
    for col in X_data.columns:
        if X_data[col].dtype == 'object':
            le = LabelEncoder()
            X_data[col] = le.fit_transform(X_data[col].astype(str))
            label_encoders[col] = le
    
    # Handle missing values
    X_data = X_data.fillna(X_data.mean())
    
    X = X_data.values
    y = df[request.target_column].values
    
    if len(y) < 3:
        raise HTTPException(status_code=400, detail="Need at least 3 data points for classification")
    
    # Train classification models
    model_results = train_classification_models(X, y)
    
    if not model_results:
        raise HTTPException(status_code=400, detail="Failed to train any classification models")
    
    # Get best model
    best_model_name = get_best_classification_model(model_results)
    best_model_data = model_results[best_model_name]
    
    # Determine which model to use
    if request.model_type != "auto" and request.model_type in model_results:
        final_model_data = model_results[request.model_type]
        final_name = request.model_type
    else:
        final_model_data = best_model_data
        final_name = best_model_name
    
    final_model = final_model_data['model']
    final_scaler = final_model_data['scaler']
    final_le = final_model_data['label_encoder']
    
    # Make predictions on training data
    X_scaled = final_scaler.transform(X)
    train_predictions = final_model.predict(X_scaled)
    train_accuracy = accuracy_score(y, train_predictions)
    
    # Get class distribution
    unique_classes, class_counts = np.unique(y, return_counts=True)
    class_distribution = {str(cls): int(count) for cls, count in zip(unique_classes, class_counts)}
    
    # Store model
    model_id = f"{request.dataset_id}_{request.target_column}_cls"
    trained_classification_models[model_id] = {
        "model": final_model,
        "scaler": final_scaler,
        "label_encoder": final_le,
        "target": request.target_column,
        "features": feature_cols,
        "model_type": final_name,
        "accuracy": train_accuracy,
        "dataset_id": request.dataset_id,
        "all_models": model_results,
        "classes": final_model_data['classes'],
    }
    
    # Prepare model comparison
    model_comparison = []
    for name, data in sorted(model_results.items(), key=lambda x: x[1]['cv_accuracy_mean'], reverse=True):
        model_comparison.append({
            "name": name,
            "cv_accuracy": float(data['cv_accuracy_mean']),
            "train_accuracy": float(data['train_accuracy']),
            "classes": data['classes']
        })
    
    # Get feature importances if available
    feature_importances = {}
    if hasattr(final_model, 'feature_importances_'):
        importances = final_model.feature_importances_
        feature_importances = {col: float(imp) for col, imp in zip(feature_cols, importances)}
    elif hasattr(final_model, 'coef_'):
        coefs = final_model.coef_[0] if len(final_model.coef_.shape) > 1 else final_model.coef_
        feature_importances = {col: float(abs(coef)) for col, coef in zip(feature_cols, coefs)}
    
    return {
        "model_id": model_id,
        "model_type": final_name,
        "target_column": request.target_column,
        "features": feature_cols,
        "training_samples": len(y),
        "problem_type": "classification",
        "accuracy": float(train_accuracy),
        "cv_accuracy": float(final_model_data['cv_accuracy_mean']),
        "classes": final_model_data['classes'],
        "class_distribution": class_distribution,
        "model_comparison": model_comparison,
        "feature_importances": feature_importances,
        "explanation": f"Classification model trained using {final_name}. "
                       f"The model can predict '{request.target_column}' with {train_accuracy*100:.1f}% accuracy on training data. "
                       f"Found {len(final_model_data['classes'])} classes: {final_model_data['classes']}."
    }


@router.post("/predict-class/{dataset_id}")
async def predict_classification(dataset_id: str, target_column: str = None):
    """
    Auto-classify: Train and predict using the best classification model
    Automatically detects categorical columns and performs classification
    """
    from app.api.v1.endpoints.dataset import datasets_storage
    from app.api.v1.endpoints.cleaning import cleaned_datasets
    
    # Get file path
    file_path = None
    if dataset_id in cleaned_datasets:
        file_path = cleaned_datasets[dataset_id]['file_path']
    elif dataset_id in datasets_storage:
        file_path = datasets_storage[dataset_id]['file_path']
    else:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        df = pd.read_csv(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")
    
    # Find categorical columns (potential classification targets)
    categorical_cols = []
    for col in df.columns:
        if df[col].dtype == 'object':
            unique_count = df[col].nunique()
            if 2 <= unique_count <= 20:  # Good for classification
                categorical_cols.append(col)
    
    if not categorical_cols:
        return {
            "message": "No categorical columns found for classification",
            "categorical_columns": [],
            "suggestion": "Classification works best with categorical target columns (e.g., species, category, yes/no)"
        }
    
    # If target not specified, use first categorical column
    if target_column is None:
        target_column = categorical_cols[0]
    elif target_column not in df.columns:
        raise HTTPException(status_code=400, detail=f"Target column '{target_column}' not found")
    
    # Get feature columns
    feature_cols = [col for col in df.columns if col != target_column]
    
    # Handle categorical features
    X_data = df[feature_cols].copy()
    label_encoders = {}
    
    for col in X_data.columns:
        if X_data[col].dtype == 'object':
            le = LabelEncoder()
            X_data[col] = le.fit_transform(X_data[col].astype(str))
            label_encoders[col] = le
    
    X_data = X_data.fillna(X_data.mean())
    X = X_data.values
    y = df[target_column].values
    
    # Train classification models
    model_results = train_classification_models(X, y)
    
    if not model_results:
        raise HTTPException(status_code=400, detail="Failed to train classification models")
    
    # Get best model
    best_model_name = get_best_classification_model(model_results)
    best_model_data = model_results[best_model_name]
    
    final_model = best_model_data['model']
    final_scaler = best_model_data['scaler']
    final_le = best_model_data['label_encoder']
    
    # Predictions
    X_scaled = final_scaler.transform(X)
    predictions = final_model.predict(X_scaled)
    predicted_labels = final_le.inverse_transform(predictions)
    
    # Calculate accuracy
    accuracy = accuracy_score(y, predictions)
    
    # Class distribution
    unique_classes, class_counts = np.unique(y, return_counts=True)
    class_distribution = {str(cls): int(count) for cls, count in zip(unique_classes, class_counts)}
    
    # Prediction distribution
    unique_pred, pred_counts = np.unique(predicted_labels, return_counts=True)
    prediction_distribution = {str(cls): int(count) for cls, count in zip(unique_pred, pred_counts)}
    
    # Get feature importances
    feature_importances = {}
    if hasattr(final_model, 'feature_importances_'):
        importances = final_model.feature_importances_
        feature_importances = {col: float(imp) for col, imp in zip(feature_cols, importances)}
    
    return {
        "target_column": target_column,
        "model_type": best_model_name,
        "training_samples": len(y),
        "accuracy": float(accuracy),
        "cv_accuracy": float(best_model_data['cv_accuracy_mean']),
        "classes": best_model_data['classes'],
        "class_distribution": class_distribution,
        "prediction_distribution": prediction_distribution,
        "feature_importances": feature_importances,
        "sample_predictions": [
            {"actual": str(y[i]), "predicted": str(predicted_labels[i]), "correct": str(y[i]) == str(predicted_labels[i])}
            for i in range(min(10, len(y)))
        ],
        "explanation": f"Classification analysis performed on '{target_column}' using {best_model_name}. "
                       f"Achieved {accuracy*100:.1f}% accuracy on {len(y)} samples. "
                       f"The data contains {len(best_model_data['classes'])} classes: {best_model_data['classes']}."
    }


# Example Iris dataset endpoint
@router.get("/iris-example")
async def iris_example():
    """
    Example: Train a Decision Tree Classifier on the Iris dataset
    This demonstrates classification with DecisionTreeClassifier like sklearn's iris example
    """
    from sklearn.datasets import load_iris
    
    # Load Iris dataset
    iris = load_iris()
    X = iris.data
    y = iris.target
    feature_names = iris.feature_names
    target_names = iris.target_names
    
    # Train Decision Tree Classifier
    model = DecisionTreeClassifier(max_depth=4, random_state=42)
    model.fit(X, y)
    
    # Predictions
    predictions = model.predict(X)
    accuracy = accuracy_score(y, predictions)
    
    # Feature importances
    importances = {name: float(imp) for name, imp in zip(feature_names, model.feature_importances_)}
    
    return {
        "dataset": "Iris Dataset",
        "description": "Classic classification dataset with 150 samples, 4 features, 3 classes",
        "features": feature_names,
        "classes": target_names.tolist(),
        "samples": len(y),
        "model_type": "Decision Tree Classifier",
        "accuracy": float(accuracy),
        "feature_importances": importances,
        "sample_predictions": [
            {
                "sepal_length": float(X[i][0]),
                "sepal_width": float(X[i][1]),
                "petal_length": float(X[i][2]),
                "petal_width": float(X[i][3]),
                "actual": target_names[y[i]],
                "predicted": target_names[predictions[i]]
            }
            for i in range(10)
        ],
        "code_example": """
from sklearn.datasets import load_iris
from sklearn.tree import DecisionTreeClassifier

data = load_iris()
X, y = data.data, data.target

model = DecisionTreeClassifier(max_depth=4, random_state=42)
model.fit(X, y)

predictions = model.predict(X)
print(model.score(X, y))  # Accuracy
"""
    }
