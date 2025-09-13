import os
import logging
from typing import Dict, Any, Optional
from transformers import AutoTokenizer, AutoModelForCausalLM, pipeline, BitsAndBytesConfig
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
        self.gpu_type = self._detect_gpu_type()
        self.device = self._get_optimal_device()
        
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
            
            # Configure quantization for better GPU memory usage
            quantization_config = None
            if self.device != "cpu" and torch.cuda.is_available():
                quantization_config = BitsAndBytesConfig(
                    load_in_4bit=True,
                    bnb_4bit_quant_type="nf4",
                    bnb_4bit_compute_dtype=torch.float16,
                    bnb_4bit_use_double_quant=True
                )

            self.model = AutoModelForCausalLM.from_pretrained(
                self.model_name,
                torch_dtype=torch.float16 if self.device != "cpu" else torch.float32,
                cache_dir=self.model_path,
                device_map="auto" if self.device != "cpu" else None,
                quantization_config=quantization_config,
                trust_remote_code=True
            )
            
            # Determine device ID for pipeline
            device_id = -1  # CPU default
            if self.device == "cuda" and torch.cuda.is_available():
                device_id = 0
            elif self.device == "mps" and torch.backends.mps.is_available():
                device_id = 0  # MPS uses device 0

            self.pipeline = pipeline(
                "text-generation",
                model=self.model,
                tokenizer=self.tokenizer,
                device=device_id,
                torch_dtype=torch.float16 if self.device != "cpu" else torch.float32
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
            "device": self.device,
            "gpu_type": self.gpu_type,
            "cuda_available": torch.cuda.is_available(),
            "mps_available": torch.backends.mps.is_available() if hasattr(torch.backends, 'mps') else False,
            "gpu_memory": self._get_gpu_memory(),
            "model_name": self.model_name
        }

    def _detect_gpu_type(self) -> str:
        """Detect the type of GPU available"""
        if torch.cuda.is_available():
            gpu_name = torch.cuda.get_device_name(0).lower()
            if "nvidia" in gpu_name or "geforce" in gpu_name or "quadro" in gpu_name or "tesla" in gpu_name:
                return "nvidia"
            elif "amd" in gpu_name or "radeon" in gpu_name:
                return "amd"
            else:
                return "cuda"  # Generic CUDA-compatible
        elif hasattr(torch.backends, 'mps') and torch.backends.mps.is_available():
            return "apple_silicon"
        else:
            return "cpu"

    def _get_optimal_device(self) -> str:
        """Get the optimal device for model inference"""
        # Check environment variable override
        gpu_type = os.getenv("GPU_TYPE", "").lower()
        if gpu_type in ["nvidia", "amd", "cuda"]:
            if torch.cuda.is_available():
                return "cuda"

        # Auto-detect best device
        if torch.cuda.is_available():
            return "cuda"
        elif hasattr(torch.backends, 'mps') and torch.backends.mps.is_available():
            return "mps"
        else:
            return "cpu"

    def _get_gpu_memory(self) -> Dict[str, Any]:
        """Get GPU memory information"""
        if self.device == "cuda" and torch.cuda.is_available():
            try:
                total_memory = torch.cuda.get_device_properties(0).total_memory
                allocated_memory = torch.cuda.memory_allocated(0)
                cached_memory = torch.cuda.memory_reserved(0)

                return {
                    "total_gb": round(total_memory / 1024**3, 2),
                    "allocated_gb": round(allocated_memory / 1024**3, 2),
                    "cached_gb": round(cached_memory / 1024**3, 2),
                    "free_gb": round((total_memory - cached_memory) / 1024**3, 2)
                }
            except Exception as e:
                logger.warning(f"Could not get GPU memory info: {e}")
                return {"error": str(e)}

        return {"device": self.device, "memory": "N/A"}

local_model_service = LocalModelService()