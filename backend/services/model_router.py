from typing import Dict, Any, List, Optional
import logging
from enum import Enum

from services.llm_service import LLMService
from services.local_model_service import local_model_service
from core.config import settings

logger = logging.getLogger(__name__)

class ModelType(str, Enum):
    LOCAL = "local"
    OPENAI_GPT35 = "gpt-3.5-turbo"
    OPENAI_GPT4 = "gpt-4"
    ANTHROPIC_CLAUDE = "claude-3-sonnet-20240229"

class QueryComplexity(str, Enum):
    SIMPLE = "simple"
    MODERATE = "moderate"
    COMPLEX = "complex"

class ModelRouter:
    def __init__(self):
        self.llm_service = LLMService()
        self.local_service = local_model_service
        
        self.complexity_thresholds = {
            "word_count": {"simple": 10, "moderate": 50},
            "question_words": ["what", "who", "when", "where", "why", "how"],
            "complex_indicators": [
                "compare", "analyze", "evaluate", "synthesize",
                "multiple perspectives", "pros and cons",
                "biblical and constitutional", "economic implications"
            ]
        }
        
        self.routing_rules = {
            QueryComplexity.SIMPLE: ModelType.LOCAL,
            QueryComplexity.MODERATE: ModelType.OPENAI_GPT35,
            QueryComplexity.COMPLEX: settings.DEFAULT_MODEL
        }
    
    async def route_query(
        self,
        query: str,
        context: str,
        sources: List[Dict[str, Any]],
        principle_weights: Dict[str, float],
        force_model: Optional[str] = None
    ) -> Dict[str, Any]:
        if force_model:
            return await self._call_specific_model(
                model=force_model,
                query=query,
                context=context,
                sources=sources,
                principle_weights=principle_weights
            )
        
        complexity = await self._assess_complexity(query)
        recommended_model = self._get_recommended_model(complexity)
        
        offline_mode = not await self._check_internet_connectivity()
        if offline_mode or not settings.OPENAI_API_KEY:
            recommended_model = ModelType.LOCAL
        
        response = await self._call_specific_model(
            model=recommended_model,
            query=query,
            context=context,
            sources=sources,
            principle_weights=principle_weights
        )
        
        response["routing_info"] = {
            "complexity": complexity.value,
            "recommended_model": recommended_model.value,
            "offline_mode": offline_mode
        }
        
        return response
    
    async def _assess_complexity(self, query: str) -> QueryComplexity:
        word_count = len(query.split())
        query_lower = query.lower()
        
        if word_count <= self.complexity_thresholds["word_count"]["simple"]:
            if any(qw in query_lower for qw in self.complexity_thresholds["question_words"]):
                return QueryComplexity.SIMPLE
        
        if any(indicator in query_lower for indicator in self.complexity_thresholds["complex_indicators"]):
            return QueryComplexity.COMPLEX
        
        if word_count <= self.complexity_thresholds["word_count"]["moderate"]:
            return QueryComplexity.MODERATE
        
        return QueryComplexity.COMPLEX
    
    def _get_recommended_model(self, complexity: QueryComplexity) -> ModelType:
        return self.routing_rules.get(complexity, ModelType.OPENAI_GPT4)
    
    async def _call_specific_model(
        self,
        model: str,
        query: str,
        context: str,
        sources: List[Dict[str, Any]],
        principle_weights: Dict[str, float]
    ) -> Dict[str, Any]:
        try:
            if model == ModelType.LOCAL:
                response = await self.local_service.generate_response(
                    prompt=query,
                    context=context
                )
                
                response["alternative_perspectives"] = None
                return response
            
            else:
                return await self.llm_service.generate_response(
                    query=query,
                    context=context,
                    sources=sources,
                    principle_weights=principle_weights,
                    model=model
                )
                
        except Exception as e:
            logger.error(f"Model call failed for {model}: {e}")
            
            if model != ModelType.LOCAL:
                logger.info("Falling back to local model")
                return await self._call_specific_model(
                    model=ModelType.LOCAL,
                    query=query,
                    context=context,
                    sources=sources,
                    principle_weights=principle_weights
                )
            
            return {
                "response": "I apologize, but I'm unable to process your request at this moment. Please try again.",
                "model_used": "error_fallback",
                "tokens_used": 0,
                "alternative_perspectives": None
            }
    
    async def _check_internet_connectivity(self) -> bool:
        try:
            import httpx
            async with httpx.AsyncClient(timeout=5.0) as client:
                response = await client.get("https://api.openai.com/v1/models")
                return response.status_code in [200, 401, 403]
        except:
            return False
    
    async def get_model_status(self) -> Dict[str, Any]:
        internet_available = await self._check_internet_connectivity()
        local_health = await self.local_service.health_check()
        
        return {
            "internet_connectivity": internet_available,
            "local_model": local_health,
            "available_models": {
                "local": local_health["is_loaded"],
                "openai": internet_available and bool(settings.OPENAI_API_KEY),
                "anthropic": internet_available and bool(settings.ANTHROPIC_API_KEY)
            },
            "routing_rules": {
                complexity.value: model.value 
                for complexity, model in self.routing_rules.items()
            }
        }
    
    async def benchmark_models(self, test_queries: List[str]) -> Dict[str, Any]:
        results = {}
        
        for model in [ModelType.LOCAL, ModelType.OPENAI_GPT35, ModelType.OPENAI_GPT4]:
            model_results = []
            
            for query in test_queries:
                try:
                    import time
                    start_time = time.time()
                    
                    response = await self._call_specific_model(
                        model=model,
                        query=query,
                        context="",
                        sources=[],
                        principle_weights=settings.PRINCIPLE_WEIGHTS
                    )
                    
                    end_time = time.time()
                    response_time = end_time - start_time
                    
                    model_results.append({
                        "query": query,
                        "response_time": response_time,
                        "tokens_used": response.get("tokens_used", 0),
                        "success": True
                    })
                    
                except Exception as e:
                    model_results.append({
                        "query": query,
                        "error": str(e),
                        "success": False
                    })
            
            results[model.value] = model_results
        
        return results

model_router = ModelRouter()