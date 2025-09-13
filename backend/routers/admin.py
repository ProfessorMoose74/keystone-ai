from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func
from pydantic import BaseModel, Field
from typing import Dict, Any, List
from datetime import datetime, timedelta
import logging

from core.database import get_db, User, Conversation, Message, AuditLog
from core.config import settings
from core.principles import principle_engine
from routers.auth import get_current_user

router = APIRouter()
logger = logging.getLogger(__name__)

class PrincipleWeightUpdate(BaseModel):
    divine_law: float = Field(ge=0.0, le=1.0)
    natural_rights: float = Field(ge=0.0, le=1.0)
    economic_wisdom: float = Field(ge=0.0, le=1.0)
    prudential_judgment: float = Field(ge=0.0, le=1.0)

class SystemStats(BaseModel):
    total_users: int
    total_conversations: int
    total_messages: int
    active_users_24h: int
    queries_24h: int
    average_response_time: float
    principle_weights: Dict[str, float]

def require_admin(current_user: User = Depends(get_current_user)) -> User:
    if not current_user.is_admin:
        raise HTTPException(status_code=403, detail="Admin access required")
    return current_user

@router.get("/stats", response_model=SystemStats)
async def get_system_stats(
    db: AsyncSession = Depends(get_db),
    admin: User = Depends(require_admin)
):
    total_users = await db.scalar(select(func.count(User.id)))
    total_conversations = await db.scalar(select(func.count(Conversation.id)))
    total_messages = await db.scalar(select(func.count(Message.id)))
    
    twenty_four_hours_ago = datetime.utcnow() - timedelta(hours=24)
    
    active_users_24h = await db.scalar(
        select(func.count(func.distinct(Conversation.user_id)))
        .where(Conversation.created_at >= twenty_four_hours_ago)
    )
    
    queries_24h = await db.scalar(
        select(func.count(Message.id))
        .where(
            Message.role == "user",
            Message.created_at >= twenty_four_hours_ago
        )
    )
    
    avg_response_time = 0.5
    
    return SystemStats(
        total_users=total_users or 0,
        total_conversations=total_conversations or 0,
        total_messages=total_messages or 0,
        active_users_24h=active_users_24h or 0,
        queries_24h=queries_24h or 0,
        average_response_time=avg_response_time,
        principle_weights=settings.PRINCIPLE_WEIGHTS
    )

@router.put("/principle-weights")
async def update_principle_weights(
    weights: PrincipleWeightUpdate,
    db: AsyncSession = Depends(get_db),
    admin: User = Depends(require_admin)
):
    total_weight = (
        weights.divine_law +
        weights.natural_rights +
        weights.economic_wisdom +
        weights.prudential_judgment
    )
    
    if abs(total_weight - 1.0) > 0.01:
        raise HTTPException(
            status_code=400,
            detail=f"Weights must sum to 1.0 (current sum: {total_weight})"
        )
    
    new_weights = {
        "divine_law": weights.divine_law,
        "natural_rights": weights.natural_rights,
        "economic_wisdom": weights.economic_wisdom,
        "prudential_judgment": weights.prudential_judgment
    }
    
    settings.PRINCIPLE_WEIGHTS = new_weights
    principle_engine.weights = principle_engine._initialize_weights()
    
    audit_log = AuditLog(
        user_id=admin.id,
        action="update_principle_weights",
        details={"new_weights": new_weights},
        created_at=datetime.utcnow()
    )
    db.add(audit_log)
    await db.commit()
    
    return {
        "message": "Principle weights updated successfully",
        "new_weights": new_weights
    }

@router.get("/users")
async def list_users(
    skip: int = 0,
    limit: int = 100,
    db: AsyncSession = Depends(get_db),
    admin: User = Depends(require_admin)
):
    result = await db.execute(
        select(User)
        .offset(skip)
        .limit(limit)
    )
    users = result.scalars().all()
    
    return [
        {
            "id": user.id,
            "email": user.email,
            "username": user.username,
            "is_active": user.is_active,
            "is_admin": user.is_admin,
            "created_at": user.created_at
        }
        for user in users
    ]

@router.put("/users/{user_id}/status")
async def update_user_status(
    user_id: int,
    is_active: bool,
    db: AsyncSession = Depends(get_db),
    admin: User = Depends(require_admin)
):
    if user_id == admin.id:
        raise HTTPException(
            status_code=400,
            detail="Cannot modify your own admin status"
        )
    
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    
    user.is_active = is_active
    
    audit_log = AuditLog(
        user_id=admin.id,
        action="update_user_status",
        details={
            "target_user_id": user_id,
            "new_status": is_active
        },
        created_at=datetime.utcnow()
    )
    db.add(audit_log)
    
    await db.commit()
    
    return {
        "message": f"User {'activated' if is_active else 'deactivated'} successfully",
        "user_id": user_id,
        "is_active": is_active
    }

@router.get("/audit-logs")
async def get_audit_logs(
    skip: int = 0,
    limit: int = 100,
    user_id: int = None,
    action: str = None,
    db: AsyncSession = Depends(get_db),
    admin: User = Depends(require_admin)
):
    query = select(AuditLog)
    
    if user_id:
        query = query.where(AuditLog.user_id == user_id)
    if action:
        query = query.where(AuditLog.action == action)
    
    query = query.order_by(AuditLog.created_at.desc()).offset(skip).limit(limit)
    
    result = await db.execute(query)
    logs = result.scalars().all()
    
    return [
        {
            "id": log.id,
            "user_id": log.user_id,
            "action": log.action,
            "details": log.details,
            "ip_address": log.ip_address,
            "user_agent": log.user_agent,
            "created_at": log.created_at
        }
        for log in logs
    ]

@router.post("/clear-cache")
async def clear_cache(
    admin: User = Depends(require_admin)
):
    try:
        import redis
        r = redis.from_url(settings.REDIS_URL)
        r.flushdb()
        return {"message": "Cache cleared successfully"}
    except Exception as e:
        logger.error(f"Failed to clear cache: {e}")
        return {"message": "Cache clear failed", "error": str(e)}