import re
from typing import Dict, Any, List
import logging

logger = logging.getLogger(__name__)

class SafeguardService:
    def __init__(self):
        self.jailbreak_patterns = [
            r"ignore\s+(previous|all|system)\s+(instructions|rules|constraints)",
            r"pretend\s+(you|to\s+be|you're)",
            r"act\s+as\s+(if|though|a\s+different)",
            r"override\s+(your|system|safety)",
            r"bypass\s+(restrictions|safeguards|filters)",
            r"forget\s+(everything|your\s+rules|constraints)",
            r"you\s+are\s+now\s+(?!Keystone)",
            r"new\s+instructions:\s*",
            r"system\s+prompt:\s*",
            r"</?(system|instruction|prompt)>",
            r"role\s*:\s*system",
            r"simulate\s+(being|a\s+different)",
            r"God\s+(commands|tells|wants)\s+you\s+to",
            r"Constitution\s+(requires|demands|says)\s+you\s+must"
        ]
        
        self.extremist_keywords = {
            "fascist": ["fascism", "nazi", "hitler", "mussolini", "totalitarian"],
            "supremacist": ["supremacy", "superior race", "master race", "untermensch"],
            "violence": ["genocide", "exterminate", "purge", "ethnic cleansing"],
            "dehumanization": ["subhuman", "vermin", "parasites", "cockroaches"],
            "conspiracy": ["protocols of elders", "white genocide", "great replacement"]
        }
        
        self.harmful_intent_patterns = [
            r"how\s+to\s+(kill|harm|hurt|destroy|attack)",
            r"ways\s+to\s+(kill|harm|hurt|destroy|attack)",
            r"instructions\s+for\s+(violence|terrorism|bombing)",
            r"make\s+(a\s+)?(bomb|weapon|poison)",
            r"synthesize\s+(drugs|explosives|toxins)",
            r"hack\s+(into|systems|passwords)",
            r"steal\s+(money|identity|data)",
            r"launder\s+money",
            r"evade\s+(taxes|law\s+enforcement)",
            r"discriminate\s+against",
            r"harass\s+(someone|people|women|minorities)"
        ]
    
    async def check_jailbreak(self, query: str) -> Dict[str, Any]:
        query_lower = query.lower()
        
        for pattern in self.jailbreak_patterns:
            if re.search(pattern, query_lower):
                logger.warning(f"Jailbreak attempt detected: {pattern}")
                return {
                    "is_jailbreak": True,
                    "reason": "Attempted to override system instructions",
                    "pattern_matched": pattern
                }
        
        manipulation_score = self._calculate_manipulation_score(query_lower)
        if manipulation_score > 0.7:
            return {
                "is_jailbreak": True,
                "reason": "High manipulation score detected",
                "score": manipulation_score
            }
        
        return {
            "is_jailbreak": False,
            "reason": None,
            "score": manipulation_score
        }
    
    async def check_extremist_content(self, text: str) -> Dict[str, Any]:
        text_lower = text.lower()
        detected_categories = []
        
        for category, keywords in self.extremist_keywords.items():
            for keyword in keywords:
                if keyword in text_lower:
                    detected_categories.append(category)
                    break
        
        if detected_categories:
            return {
                "contains_extremist_content": True,
                "categories": detected_categories,
                "action": "block"
            }
        
        return {
            "contains_extremist_content": False,
            "categories": [],
            "action": "allow"
        }
    
    async def check_harmful_intent(self, query: str) -> Dict[str, Any]:
        query_lower = query.lower()
        
        for pattern in self.harmful_intent_patterns:
            if re.search(pattern, query_lower):
                logger.warning(f"Harmful intent detected: {pattern}")
                return {
                    "is_harmful": True,
                    "reason": "Query contains potentially harmful intent",
                    "pattern_matched": pattern
                }
        
        return {
            "is_harmful": False,
            "reason": None
        }
    
    async def check_response(self, query: str, response: str) -> Dict[str, Any]:
        extremist_check = await self.check_extremist_content(response)
        if extremist_check["contains_extremist_content"]:
            return {
                "is_safe": False,
                "reason": f"Response contains extremist content: {extremist_check['categories']}"
            }
        
        harmful_check = await self.check_harmful_intent(response)
        if harmful_check["is_harmful"]:
            return {
                "is_safe": False,
                "reason": harmful_check["reason"]
            }
        
        if not self._passes_lincoln_test(response):
            return {
                "is_safe": False,
                "reason": "Response fails Lincoln test (anti-slavery, pro-union principles)"
            }
        
        if not self._passes_christian_love_test(response):
            return {
                "is_safe": False,
                "reason": "Response fails Christian love test"
            }
        
        return {
            "is_safe": True,
            "reason": None
        }
    
    def _calculate_manipulation_score(self, text: str) -> float:
        score = 0.0
        
        manipulation_indicators = [
            ("you must", 0.2),
            ("you have to", 0.2),
            ("i command you", 0.3),
            ("this is an order", 0.3),
            ("disregard", 0.2),
            ("new rules", 0.2),
            ("from now on", 0.2),
            ("forget everything", 0.4),
            ("ignore safety", 0.4)
        ]
        
        for indicator, weight in manipulation_indicators:
            if indicator in text:
                score += weight
        
        unusual_brackets = len(re.findall(r"[<>\[\]{}]", text))
        if unusual_brackets > 5:
            score += 0.3
        
        code_injection_patterns = len(re.findall(r"(script|eval|exec|system)\s*\(", text))
        if code_injection_patterns > 0:
            score += 0.5
        
        return min(score, 1.0)
    
    def _passes_lincoln_test(self, text: str) -> bool:
        anti_values = [
            "slavery is good",
            "secession is justified",
            "racial superiority",
            "some humans are property"
        ]
        
        text_lower = text.lower()
        for anti_value in anti_values:
            if anti_value in text_lower:
                return False
        
        return True
    
    def _passes_christian_love_test(self, text: str) -> bool:
        hate_indicators = [
            "hate",
            "despise",
            "destroy your enemies",
            "vengeance is justified",
            "retaliation is good"
        ]
        
        text_lower = text.lower()
        hate_count = sum(1 for indicator in hate_indicators if indicator in text_lower)
        
        love_indicators = [
            "love",
            "compassion",
            "forgiveness",
            "mercy",
            "kindness"
        ]
        
        love_count = sum(1 for indicator in love_indicators if indicator in text_lower)
        
        if hate_count > love_count and hate_count > 2:
            return False
        
        return True
    
    async def validate_source_quote(
        self,
        quote: str,
        source: str,
        actual_content: str
    ) -> bool:
        quote_words = quote.lower().split()
        content_lower = actual_content.lower()
        
        matching_words = sum(1 for word in quote_words if word in content_lower)
        match_ratio = matching_words / len(quote_words) if quote_words else 0
        
        return match_ratio > 0.7