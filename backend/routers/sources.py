from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, Form
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from pydantic import BaseModel
from typing import List, Optional, Dict, Any
import logging

from core.database import get_db, User, Source
from core.vector_store import vector_store
from routers.auth import get_current_user
from services.document_processor import DocumentProcessor

router = APIRouter()
logger = logging.getLogger(__name__)

document_processor = DocumentProcessor()

class SourceCreate(BaseModel):
    title: str
    author: Optional[str] = None
    category: str
    subcategory: Optional[str] = None
    content: str
    metadata: Dict[str, Any] = {}

class SourceResponse(BaseModel):
    id: int
    title: str
    author: Optional[str]
    category: str
    subcategory: Optional[str]
    embedding_id: Optional[str]

class SourceSearchRequest(BaseModel):
    query: str
    category: Optional[str] = None
    limit: int = 10

@router.post("/upload", response_model=SourceResponse)
async def upload_source(
    title: str = Form(...),
    category: str = Form(...),
    author: Optional[str] = Form(None),
    subcategory: Optional[str] = Form(None),
    file: UploadFile = File(...),
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    if not current_user.is_admin:
        raise HTTPException(status_code=403, detail="Admin access required")
    
    supported_formats = [".pdf", ".txt", ".md", ".docx"]
    file_ext = "." + file.filename.split(".")[-1].lower()
    if file_ext not in supported_formats:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported file format. Supported: {', '.join(supported_formats)}"
        )
    
    content = await file.read()
    
    processed_content = await document_processor.process_document(
        content=content,
        file_type=file_ext,
        metadata={
            "original_filename": file.filename,
            "title": title,
            "author": author,
            "category": category,
            "subcategory": subcategory
        }
    )
    
    embedding_ids = await vector_store.add_documents([{
        "content": processed_content,
        "source": title,
        "title": title,
        "author": author or "",
        "category": category
    }])
    
    source = Source(
        title=title,
        author=author,
        category=category,
        subcategory=subcategory,
        content=processed_content,
        metadata={"original_filename": file.filename},
        embedding_id=embedding_ids[0] if embedding_ids else None
    )
    
    db.add(source)
    await db.commit()
    await db.refresh(source)
    
    return SourceResponse(
        id=source.id,
        title=source.title,
        author=source.author,
        category=source.category,
        subcategory=source.subcategory,
        embedding_id=source.embedding_id
    )

@router.post("/add", response_model=SourceResponse)
async def add_source(
    source_data: SourceCreate,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    if not current_user.is_admin:
        raise HTTPException(status_code=403, detail="Admin access required")
    
    embedding_ids = await vector_store.add_documents([{
        "content": source_data.content,
        "source": source_data.title,
        "title": source_data.title,
        "author": source_data.author or "",
        "category": source_data.category
    }])
    
    source = Source(
        title=source_data.title,
        author=source_data.author,
        category=source_data.category,
        subcategory=source_data.subcategory,
        content=source_data.content,
        metadata=source_data.metadata,
        embedding_id=embedding_ids[0] if embedding_ids else None
    )
    
    db.add(source)
    await db.commit()
    await db.refresh(source)
    
    return SourceResponse(
        id=source.id,
        title=source.title,
        author=source.author,
        category=source.category,
        subcategory=source.subcategory,
        embedding_id=source.embedding_id
    )

@router.get("/list", response_model=List[SourceResponse])
async def list_sources(
    category: Optional[str] = None,
    skip: int = 0,
    limit: int = 100,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    query = select(Source)
    if category:
        query = query.where(Source.category == category)
    query = query.offset(skip).limit(limit)
    
    result = await db.execute(query)
    sources = result.scalars().all()
    
    return [
        SourceResponse(
            id=source.id,
            title=source.title,
            author=source.author,
            category=source.category,
            subcategory=source.subcategory,
            embedding_id=source.embedding_id
        )
        for source in sources
    ]

@router.post("/search")
async def search_sources(
    request: SourceSearchRequest,
    current_user: User = Depends(get_current_user)
):
    filter_dict = None
    if request.category:
        filter_dict = {"category": request.category}
    
    results = await vector_store.search(
        query=request.query,
        k=request.limit,
        filter_dict=filter_dict
    )
    
    return results

@router.delete("/{source_id}")
async def delete_source(
    source_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    if not current_user.is_admin:
        raise HTTPException(status_code=403, detail="Admin access required")
    
    result = await db.execute(select(Source).where(Source.id == source_id))
    source = result.scalar_one_or_none()
    
    if not source:
        raise HTTPException(status_code=404, detail="Source not found")
    
    if source.embedding_id:
        await vector_store.delete_by_metadata({"source": source.title})
    
    await db.delete(source)
    await db.commit()
    
    return {"message": "Source deleted successfully"}

@router.get("/categories")
async def get_categories(
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    result = await db.execute(
        select(Source.category).distinct()
    )
    categories = result.scalars().all()
    
    return {
        "categories": categories,
        "descriptions": {
            "biblical": "Ethiopian Orthodox Bible and related texts",
            "constitutional": "American founding documents and constitutional texts",
            "philosophical": "Classical liberal and conservative philosophy",
            "economic": "Austrian and Chicago school economic texts"
        }
    }