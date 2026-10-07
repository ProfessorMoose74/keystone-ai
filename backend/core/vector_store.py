import chromadb
from chromadb.config import Settings as ChromaSettings
from langchain_community.vectorstores import Chroma
from langchain_openai import OpenAIEmbeddings
from langchain_text_splitters import RecursiveCharacterTextSplitter
from typing import List, Dict, Any
import logging
import os
from core.config import settings

logger = logging.getLogger(__name__)

class VectorStore:
    def __init__(self):
        self.embeddings = OpenAIEmbeddings(
            openai_api_key=settings.OPENAI_API_KEY
        )
        
        self.client = chromadb.PersistentClient(
            path=settings.CHROMA_PERSIST_DIRECTORY,
            settings=ChromaSettings(
                anonymized_telemetry=False,
                allow_reset=True
            )
        )
        
        self.collection_name = settings.CHROMA_COLLECTION_NAME
        self.vectorstore = None
        self.text_splitter = RecursiveCharacterTextSplitter(
            chunk_size=1000,
            chunk_overlap=200,
            length_function=len,
            separators=["\n\n", "\n", " ", ""]
        )
    
    async def initialize(self):
        try:
            self.vectorstore = Chroma(
                client=self.client,
                collection_name=self.collection_name,
                embedding_function=self.embeddings
            )
            logger.info(f"Vector store initialized with collection: {self.collection_name}")
        except Exception as e:
            logger.error(f"Failed to initialize vector store: {e}")
            raise
    
    async def add_documents(self, documents: List[Dict[str, Any]]) -> List[str]:
        if not self.vectorstore:
            await self.initialize()
        
        texts = []
        metadatas = []
        
        for doc in documents:
            chunks = self.text_splitter.split_text(doc["content"])
            for i, chunk in enumerate(chunks):
                texts.append(chunk)
                metadatas.append({
                    "source": doc.get("source", "unknown"),
                    "title": doc.get("title", ""),
                    "author": doc.get("author", ""),
                    "category": doc.get("category", ""),
                    "chunk_index": i,
                    "total_chunks": len(chunks)
                })
        
        ids = self.vectorstore.add_texts(texts=texts, metadatas=metadatas)
        logger.info(f"Added {len(ids)} document chunks to vector store")
        return ids
    
    async def search(
        self,
        query: str,
        k: int = 5,
        filter_dict: Dict[str, Any] = None
    ) -> List[Dict[str, Any]]:
        if not self.vectorstore:
            await self.initialize()
        
        results = self.vectorstore.similarity_search_with_score(
            query=query,
            k=k,
            filter=filter_dict
        )
        
        formatted_results = []
        for doc, score in results:
            formatted_results.append({
                "content": doc.page_content,
                "metadata": doc.metadata,
                "relevance_score": 1 - score
            })
        
        return formatted_results
    
    async def delete_by_metadata(self, filter_dict: Dict[str, Any]) -> bool:
        if not self.vectorstore:
            await self.initialize()
        
        try:
            collection = self.client.get_collection(self.collection_name)
            results = collection.get(where=filter_dict)
            if results and results["ids"]:
                collection.delete(ids=results["ids"])
                logger.info(f"Deleted {len(results['ids'])} documents from vector store")
                return True
            return False
        except Exception as e:
            logger.error(f"Failed to delete documents: {e}")
            return False

vector_store = VectorStore()

async def init_vector_store():
    await vector_store.initialize()