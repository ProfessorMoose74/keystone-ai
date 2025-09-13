from fastapi import APIRouter, Depends, HTTPException, BackgroundTasks
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from pydantic import BaseModel, Field
from typing import List, Dict, Any, Optional
from datetime import datetime
import logging

from core.database import get_db, User, Conversation, Message
from core.vector_store import vector_store
from core.principles import principle_engine, PrincipleCategory
from routers.auth import get_current_user
from services.llm_service import LLMService
from services.citation_service import CitationService
from services.safeguard_service import SafeguardService
from services.model_router import model_router

router = APIRouter()
logger = logging.getLogger(__name__)

llm_service = LLMService()
citation_service = CitationService()
safeguard_service = SafeguardService()

class ChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=5000)
    conversation_id: Optional[int] = None
    context_type: str = Field(default="general", pattern="^(general|personal|policy|crisis)$")
    include_sources: bool = True

class Citation(BaseModel):
    source: str
    title: str
    author: Optional[str]
    reference: str
    quote: str
    confidence: float

class ChatResponse(BaseModel):
    response: str
    conversation_id: int
    citations: List[Citation]
    principle_weights_used: Dict[str, float]
    confidence_level: float
    alternative_perspectives: Optional[List[str]] = None

@router.post("/query", response_model=ChatResponse)
async def chat_query(
    request: ChatRequest,
    background_tasks: BackgroundTasks,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    jailbreak_check = await safeguard_service.check_jailbreak(request.message)
    if jailbreak_check["is_jailbreak"]:
        raise HTTPException(
            status_code=400,
            detail=f"Request blocked: {jailbreak_check['reason']}"
        )
    
    if request.conversation_id:
        result = await db.execute(
            select(Conversation).where(
                Conversation.id == request.conversation_id,
                Conversation.user_id == current_user.id
            )
        )
        conversation = result.scalar_one_or_none()
        if not conversation:
            raise HTTPException(status_code=404, detail="Conversation not found")
    else:
        conversation = Conversation(
            user_id=current_user.id,
            title=request.message[:100]
        )
        db.add(conversation)
        await db.commit()
        await db.refresh(conversation)
    
    relevant_sources = await vector_store.search(
        query=request.message,
        k=10
    )
    
    sources_by_category = {}
    for source in relevant_sources:
        category = source["metadata"].get("category", "general")
        if category not in sources_by_category:
            sources_by_category[category] = []
        sources_by_category[category].append(source["content"])
    
    principle_synthesis = principle_engine.synthesize_principles(
        sources=sources_by_category,
        context_type=request.context_type
    )
    
    constraints_check = principle_engine.check_constraints(
        query=request.message,
        proposed_response=principle_synthesis["primary_guidance"]
    )
    
    if any(c.is_violated for c in constraints_check):
        violated = [c.description for c in constraints_check if c.is_violated]
        raise HTTPException(
            status_code=400,
            detail=f"Response violates foundational constraints: {', '.join(violated)}"
        )
    
    llm_response = await model_router.route_query(
        query=request.message,
        context=principle_synthesis["primary_guidance"],
        sources=relevant_sources,
        principle_weights=principle_synthesis["principle_weights_used"]
    )
    
    final_safeguard_check = await safeguard_service.check_response(
        query=request.message,
        response=llm_response["response"]
    )
    
    if not final_safeguard_check["is_safe"]:
        raise HTTPException(
            status_code=400,
            detail=f"Response failed safety check: {final_safeguard_check['reason']}"
        )
    
    citations = []
    if request.include_sources:
        citations = await citation_service.generate_citations(
            response=llm_response["response"],
            sources=relevant_sources
        )
    
    user_message = Message(
        conversation_id=conversation.id,
        role="user",
        content=request.message,
        created_at=datetime.utcnow()
    )
    db.add(user_message)
    
    assistant_message = Message(
        conversation_id=conversation.id,
        role="assistant",
        content=llm_response["response"],
        citations=[c.dict() for c in citations],
        principle_weights_used=principle_synthesis["principle_weights_used"],
        tokens_used=llm_response.get("tokens_used", 0),
        created_at=datetime.utcnow()
    )
    db.add(assistant_message)
    
    await db.commit()
    
    background_tasks.add_task(
        log_interaction,
        user_id=current_user.id,
        conversation_id=conversation.id,
        query=request.message,
        response=llm_response["response"]
    )
    
    return ChatResponse(
        response=llm_response["response"],
        conversation_id=conversation.id,
        citations=citations,
        principle_weights_used=principle_synthesis["principle_weights_used"],
        confidence_level=principle_synthesis["confidence_level"],
        alternative_perspectives=llm_response.get("alternative_perspectives")
    )

@router.get("/conversations")
async def get_conversations(
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    result = await db.execute(
        select(Conversation)
        .where(Conversation.user_id == current_user.id)
        .order_by(Conversation.updated_at.desc())
    )
    conversations = result.scalars().all()
    
    return [
        {
            "id": conv.id,
            "title": conv.title,
            "created_at": conv.created_at,
            "updated_at": conv.updated_at
        }
        for conv in conversations
    ]

@router.get("/conversation/{conversation_id}/messages")
async def get_messages(
    conversation_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    result = await db.execute(
        select(Conversation).where(
            Conversation.id == conversation_id,
            Conversation.user_id == current_user.id
        )
    )
    conversation = result.scalar_one_or_none()
    
    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")
    
    result = await db.execute(
        select(Message)
        .where(Message.conversation_id == conversation_id)
        .order_by(Message.created_at)
    )
    messages = result.scalars().all()
    
    return [
        {
            "id": msg.id,
            "role": msg.role,
            "content": msg.content,
            "citations": msg.citations,
            "created_at": msg.created_at
        }
        for msg in messages
    ]

@router.get("/model-status")
async def get_model_status(current_user: User = Depends(get_current_user)):
    status = await model_router.get_model_status()
    return status

async def log_interaction(user_id: int, conversation_id: int, query: str, response: str):
    logger.info(f"User {user_id} - Conversation {conversation_id}: Query processed")
    pass