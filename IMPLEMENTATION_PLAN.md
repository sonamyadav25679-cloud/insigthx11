# Implementation Plan: Display Original and Cleaned Data in Tables

## Task Summary
Create a system where when a user uploads or inserts any dataset, it automatically displays the original data in a table format. After performing data cleaning, it should display the entire cleaned dataset in another table. Both tables must show the full data clearly and completely.

## Analysis of Current Implementation

### Backend (Python/FastAPI)
- `dataset.py`: Has `/upload` endpoint that processes datasets but doesn't return full data
- `dataset.py`: Has `/preview` endpoint that returns limited rows (default 10)
- `cleaning.py`: Has `/clean/{dataset_id}` endpoint that returns only 5 sample rows in `before_cleaning.sample_data` and `after_cleaning.sample_data`

### Frontend (Flutter)
- `comprehensive_analytics_dashboard.dart`: Has tabs for Data Preview, Cleaning, and Cleaned Data
- Currently uses mock/sample data instead of real data from backend
- Uses DataTable widget for displaying data (limited to showing sample data)

## Information Gathered

### Backend Endpoints Needed:
1. `GET /api/v1/dataset/{dataset_id}/data` - Get all original data rows
2. `GET /api/v1/dataset/{dataset_id}/cleaned-data` - Get all cleaned data rows

### Frontend Changes Needed:
1. Update `comprehensive_analytics_dashboard.dart` to fetch real data
2. Display full original data in a scrollable table with pagination
3. Display full cleaned data in a scrollable table with pagination
4. Update `dataset_providers.dart` to store full dataset data
5. Add state management for original and cleaned data

## Plan

### Phase 1: Backend Changes

#### 1.1 Update `backend/app/api/v1/endpoints/dataset.py`
- Add `GET /{dataset_id}/data` endpoint to return all data rows with pagination
- Add `GET /{dataset_id}/data/count` endpoint to get total row count

#### 1.2 Update `backend/app/api/v1/endpoints/cleaning.py`
- Modify the clean endpoint to include all cleaned data rows, not just sample
- Add `GET /{dataset_id}/cleaned-data` endpoint to get cleaned data

### Phase 2: Frontend Changes

#### 2.1 Update `lib/services/dataset_providers.dart`
- Add providers for storing original data rows
- Add providers for storing cleaned data rows
- Add methods to fetch and store full dataset

#### 2.2 Update `lib/services/api_client.dart`
- Add methods to fetch full dataset data
- Add methods to fetch cleaned dataset data

#### 2.3 Update `lib/features/analytics/widgets/comprehensive_analytics_dashboard.dart`
- Modify `_buildSampleDataTable()` to show full original data with pagination
- Modify `_buildCleanedDataTable()` to show full cleaned data with pagination
- Add pagination controls for large datasets
- Add loading states for data fetching

### Phase 3: Testing & Integration

#### 3.1 Test the complete flow:
- Upload a dataset → Display original data in table
- Click cleaning → Display cleaned data in second table

## Dependent Files to be Edited

### Backend:
- `backend/app/api/v1/endpoints/dataset.py`
- `backend/app/api/v1/endpoints/cleaning.py`

### Frontend:
- `lib/services/api_client.dart`
- `lib/services/dataset_providers.dart`
- `lib/features/analytics/widgets/comprehensive_analytics_dashboard.dart`

## Followup Steps
1. Test the backend endpoints with sample datasets
2. Verify frontend displays data correctly
3. Ensure pagination works for large datasets
4. Test cleaning flow end-to-end
