from pydantic_settings import BaseSettings
from typing import List
import os

class Settings(BaseSettings):
    APP_NAME: str = "Keystone AI"
    APP_VERSION: str = "0.1.0"
    DEBUG: bool = False
    
    DATABASE_URL: str = os.getenv("DATABASE_URL", "postgresql://user:password@localhost/keystone_db")
    REDIS_URL: str = os.getenv("REDIS_URL", "redis://localhost:6379/0")
    
    SECRET_KEY: str = os.getenv("SECRET_KEY", "your-secret-key-here")
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    
    OPENAI_API_KEY: str = os.getenv("OPENAI_API_KEY", "")
    ANTHROPIC_API_KEY: str = os.getenv("ANTHROPIC_API_KEY", "")
    
    ALLOWED_ORIGINS: List[str] = [
        "http://localhost:3000",
        "http://localhost:8000",
    ]
    
    CHROMA_PERSIST_DIRECTORY: str = "./data/vectors"
    CHROMA_COLLECTION_NAME: str = "keystone_sources"
    
    DEFAULT_MODEL: str = "gpt-4"
    LOCAL_MODEL_PATH: str = "./models/gemma-2-4b"
    USE_LOCAL_MODEL_OFFLINE: bool = True
    
    RATE_LIMIT_REQUESTS: int = 100
    RATE_LIMIT_PERIOD: int = 3600
    
    LOG_LEVEL: str = "INFO"
    LOG_FILE: str = "./logs/keystone.log"
    
    PRINCIPLE_WEIGHTS: dict = {
        "divine_law": 0.40,
        "natural_rights": 0.30,
        "economic_wisdom": 0.20,
        "prudential_judgment": 0.10
    }
    
    FOUNDATIONAL_CONSTRAINTS: List[str] = [
        "human_dignity",
        "natural_law_boundaries",
        "constitutional_limits",
        "biblical_moral_law",
        "harm_prevention"
    ]
    
    class Config:
        env_file = ".env"
        case_sensitive = True

settings = Settings()