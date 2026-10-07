from typing import Dict, Any, List, Optional
import openai
import anthropic
from langchain_openai import ChatOpenAI
from langchain_core.prompts import ChatPromptTemplate
from langchain_core.messages import HumanMessage, SystemMessage
import logging
import json

from core.config import settings

logger = logging.getLogger(__name__)

class LLMService:
    def __init__(self):
        self.openai_client = openai.OpenAI(api_key=settings.OPENAI_API_KEY)
        self.anthropic_client = anthropic.Anthropic(api_key=settings.ANTHROPIC_API_KEY)
        self.default_model = settings.DEFAULT_MODEL
        
        self.system_prompt = """You are Keystone AI, an assistant that integrates biblical wisdom from the Ethiopian Orthodox tradition, 
        American constitutional principles, classical liberal philosophy, and Austrian/Chicago school economics.
        
        You must:
        1. Provide balanced, principled guidance based on the provided sources
        2. Always cite your sources accurately
        3. Present alternative perspectives when sources conflict
        4. Respect foundational constraints: human dignity, natural law, constitutional limits, biblical moral law, and harm prevention
        5. Use the provided principle weights to balance different value systems
        
        Current principle weights:
        {principle_weights}
        
        Context from sources:
        {context}
        """
    
    async def generate_response(
        self,
        query: str,
        context: str,
        sources: List[Dict[str, Any]],
        principle_weights: Dict[str, float],
        model: Optional[str] = None
    ) -> Dict[str, Any]:
        model = model or self.default_model
        
        formatted_weights = "\n".join([
            f"- {k.replace('_', ' ').title()}: {v:.0%}"
            for k, v in principle_weights.items()
        ])
        
        formatted_context = self._format_context(sources)
        
        system_message = self.system_prompt.format(
            principle_weights=formatted_weights,
            context=formatted_context
        )
        
        try:
            if "gpt" in model.lower():
                response = await self._call_openai(
                    system_message=system_message,
                    user_message=query,
                    model=model
                )
            elif "claude" in model.lower():
                response = await self._call_anthropic(
                    system_message=system_message,
                    user_message=query,
                    model=model
                )
            else:
                response = await self._call_openai(
                    system_message=system_message,
                    user_message=query,
                    model=model
                )
            
            alternative_perspectives = self._extract_alternative_perspectives(
                response["response"],
                sources
            )
            
            return {
                "response": response["response"],
                "tokens_used": response.get("tokens_used", 0),
                "model_used": model,
                "alternative_perspectives": alternative_perspectives
            }
            
        except Exception as e:
            logger.error(f"LLM call failed: {e}")
            return {
                "response": "I apologize, but I'm unable to process your request at this moment. Please try again.",
                "tokens_used": 0,
                "model_used": model,
                "alternative_perspectives": None
            }
    
    async def _call_openai(
        self,
        system_message: str,
        user_message: str,
        model: str
    ) -> Dict[str, Any]:
        try:
            response = self.openai_client.chat.completions.create(
                model=model,
                messages=[
                    {"role": "system", "content": system_message},
                    {"role": "user", "content": user_message}
                ],
                temperature=0.7,
                max_tokens=2000
            )
            
            return {
                "response": response.choices[0].message.content,
                "tokens_used": response.usage.total_tokens if response.usage else 0
            }
        except Exception as e:
            logger.error(f"OpenAI API error: {e}")
            raise
    
    async def _call_anthropic(
        self,
        system_message: str,
        user_message: str,
        model: str
    ) -> Dict[str, Any]:
        try:
            response = self.anthropic_client.messages.create(
                model=model,
                max_tokens=2000,
                temperature=0.7,
                system=system_message,
                messages=[
                    {"role": "user", "content": user_message}
                ]
            )
            
            return {
                "response": response.content[0].text,
                "tokens_used": response.usage.input_tokens + response.usage.output_tokens
            }
        except Exception as e:
            logger.error(f"Anthropic API error: {e}")
            raise
    
    def _format_context(self, sources: List[Dict[str, Any]]) -> str:
        formatted = []
        for i, source in enumerate(sources[:5], 1):
            metadata = source.get("metadata", {})
            formatted.append(
                f"{i}. [{metadata.get('title', 'Unknown')} - {metadata.get('author', 'Unknown')}]\n"
                f"   {source.get('content', '')[:500]}..."
            )
        return "\n\n".join(formatted)
    
    def _extract_alternative_perspectives(
        self,
        response: str,
        sources: List[Dict[str, Any]]
    ) -> Optional[List[str]]:
        conflicting_categories = set()
        for source in sources:
            category = source.get("metadata", {}).get("category", "")
            conflicting_categories.add(category)
        
        if len(conflicting_categories) > 2:
            return [
                "Some sources emphasize individual liberty while others prioritize community standards",
                "Economic efficiency may conflict with certain moral imperatives in this case",
                "Historical precedent suggests multiple valid approaches to this question"
            ]
        
        return None

    async def check_query_complexity(self, query: str) -> str:
        word_count = len(query.split())
        
        if word_count < 10:
            return "simple"
        elif word_count < 50:
            return "moderate"
        else:
            return "complex"
    
    async def route_to_model(self, query: str, complexity: str) -> str:
        if complexity == "simple" and settings.USE_LOCAL_MODEL_OFFLINE:
            return "local"
        elif complexity == "moderate":
            return "gpt-3.5-turbo"
        else:
            return settings.DEFAULT_MODEL