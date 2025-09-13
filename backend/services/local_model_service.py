import os
import logging
from typing import Dict, Any, Optional
from transformers import AutoTokenizer, AutoModelForCausalLM, pipeline
import torch
from core.config import settings

logger = logging.getLogger(__name__)

class LocalModelService:
    def __init__(self):
        self.model = None
        self.tokenizer = None
        self.pipeline = None
        self.is_loaded = False
        self.model_path = settings.LOCAL_MODEL_PATH
        self.model_name = "google/gemma-2b"
        
    async def initialize(self):
        if self.is_loaded:
            return
            
        try:
            if not os.path.exists(self.model_path):
                logger.info(f"Local model not found at {self.model_path}, downloading...")
                await self._download_model()
            else:
                logger.info(f"Loading local model from {self.model_path}")
                await self._load_model()
                
        except Exception as e:
            logger.error(f"Failed to initialize local model: {e}")
            self.is_loaded = False
    
    async def _download_model(self):
        try:
            os.makedirs(self.model_path, exist_ok=True)
            
            self.tokenizer = AutoTokenizer.from_pretrained(
                self.model_name,
                cache_dir=self.model_path
            )
            
            device = "cuda" if torch.cuda.is_available() else "cpu"
            
            self.model = AutoModelForCausalLM.from_pretrained(
                self.model_name,
                torch_dtype=torch.float16 if device == "cuda" else torch.float32,
                cache_dir=self.model_path,
                device_map="auto" if device == "cuda" else None
            )
            
            self.pipeline = pipeline(
                "text-generation",
                model=self.model,
                tokenizer=self.tokenizer,
                device=0 if device == "cuda" else -1
            )
            
            self.tokenizer.save_pretrained(self.model_path)
            self.model.save_pretrained(self.model_path)
            
            self.is_loaded = True
            logger.info("Local model downloaded and loaded successfully")
            
        except Exception as e:
            logger.error(f"Failed to download model: {e}")
            raise
    
    async def _load_model(self):
        try:
            self.tokenizer = AutoTokenizer.from_pretrained(self.model_path)
            
            device = "cuda" if torch.cuda.is_available() else "cpu"
            
            self.model = AutoModelForCausalLM.from_pretrained(
                self.model_path,
                torch_dtype=torch.float16 if device == "cuda" else torch.float32,
                device_map="auto" if device == "cuda" else None
            )
            
            self.pipeline = pipeline(
                "text-generation",
                model=self.model,
                tokenizer=self.tokenizer,
                device=0 if device == "cuda" else -1
            )
            
            self.is_loaded = True
            logger.info("Local model loaded successfully from cache")
            
        except Exception as e:
            logger.error(f"Failed to load cached model: {e}")
            await self._download_model()
    
    async def generate_response(
        self,
        prompt: str,
        context: str = "",
        max_tokens: int = 512,
        temperature: float = 0.7
    ) -> Dict[str, Any]:
        if not self.is_loaded:
            await self.initialize()
        
        if not self.is_loaded:
            return {
                "response": "Local model is not available. Please try again later.",
                "model_used": "local_fallback",
                "tokens_used": 0
            }
        
        try:
            system_prompt = """You are Keystone AI, providing guidance based on biblical wisdom, constitutional principles, and conservative economic theory. Keep responses concise and principled.

Context: {context}

User Question: {query}

Response:"""
            
            full_prompt = system_prompt.format(context=context[:500], query=prompt)
            
            if len(full_prompt) > 2000:
                full_prompt = full_prompt[:2000]
            
            response = self.pipeline(
                full_prompt,
                max_new_tokens=max_tokens,
                temperature=temperature,
                do_sample=True,
                pad_token_id=self.tokenizer.eos_token_id,
                eos_token_id=self.tokenizer.eos_token_id,
                return_full_text=False
            )
            
            generated_text = response[0]["generated_text"].strip()
            
            generated_text = self._clean_response(generated_text)
            
            return {
                "response": generated_text,
                "model_used": "gemma-2b-local",
                "tokens_used": len(self.tokenizer.encode(full_prompt + generated_text))
            }
            
        except Exception as e:
            logger.error(f"Local model generation failed: {e}")
            return {
                "response": "I apologize, but I'm unable to process your request at this moment.",
                "model_used": "local_error",
                "tokens_used": 0
            }
    
    def _clean_response(self, text: str) -> str:
        lines = text.split('\n')
        cleaned_lines = []
        
        for line in lines:
            line = line.strip()
            if line and not line.startswith("User:") and not line.startswith("Context:"):
                cleaned_lines.append(line)
        
        result = '\n'.join(cleaned_lines)
        
        if len(result) > 1000:
            sentences = result.split('. ')
            result = '. '.join(sentences[:5])
            if not result.endswith('.'):
                result += '.'
        
        return result
    
    async def is_simple_query(self, query: str) -> bool:
        simple_indicators = [
            "what is",
            "who is",
            "when did",
            "define",
            "explain",
            "tell me about"
        ]
        
        query_lower = query.lower()
        is_simple = any(indicator in query_lower for indicator in simple_indicators)
        is_short = len(query.split()) < 15
        
        return is_simple or is_short
    
    async def health_check(self) -> Dict[str, Any]:
        return {
            "is_loaded": self.is_loaded,
            "model_path": self.model_path,
            "device": "cuda" if torch.cuda.is_available() else "cpu",
            "cuda_available": torch.cuda.is_available(),
            "model_name": self.model_name
        }

local_model_service = LocalModelService()