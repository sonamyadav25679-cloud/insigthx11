"""
Authentication Endpoints
"""

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from datetime import timedelta
from app.core.security import verify_password, create_access_token
from app.core.config import settings

router = APIRouter()
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="api/v1/auth/login")


@router.post("/login")
async def login(form_data: OAuth2PasswordRequestForm = Depends()):
    """
    Login endpoint
    In production, this would validate against Firebase Auth
    """
    # Demo implementation - in production, validate against Firebase
    if form_data.username == "demo@insightx.com" and form_data.password == "demo123":
        access_token = create_access_token(
            data={"sub": form_data.username},
            expires_delta=timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
        )
        return {
            "access_token": access_token,
            "token_type": "bearer",
            "user": {
                "uid": "demo-user-123",
                "email": form_data.username,
                "name": "Demo User",
                "role": "analyst"
            }
        }
    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Incorrect email or password",
        headers={"WWW-Authenticate": "Bearer"},
    )


@router.post("/register")
async def register(email: str, password: str, name: str):
    """
    Register endpoint
    In production, this would create a Firebase Auth user
    """
    # Demo implementation
    return {
        "message": "User registered successfully",
        "user": {
            "email": email,
            "name": name
        }
    }


@router.post("/logout")
async def logout(token: str = Depends(oauth2_scheme)):
    """Logout endpoint"""
    return {"message": "Successfully logged out"}


@router.get("/me")
async def get_current_user(token: str = Depends(oauth2_scheme)):
    """Get current user endpoint"""
    return {
        "uid": "demo-user-123",
        "email": "demo@insightx.com",
        "name": "Demo User",
        "role": "analyst"
    }
