from typing import Dict, List, Any, Optional
from enum import Enum
from pydantic import BaseModel, Field
from core.config import settings
import logging

logger = logging.getLogger(__name__)

class PrincipleCategory(str, Enum):
    DIVINE_LAW = "divine_law"
    NATURAL_RIGHTS = "natural_rights"
    ECONOMIC_WISDOM = "economic_wisdom"
    PRUDENTIAL_JUDGMENT = "prudential_judgment"

class ConstraintType(str, Enum):
    HUMAN_DIGNITY = "human_dignity"
    NATURAL_LAW = "natural_law_boundaries"
    CONSTITUTIONAL = "constitutional_limits"
    BIBLICAL_MORAL = "biblical_moral_law"
    HARM_PREVENTION = "harm_prevention"

class PrincipleWeight(BaseModel):
    category: PrincipleCategory
    weight: float = Field(ge=0.0, le=1.0)
    description: str

class FoundationalConstraint(BaseModel):
    constraint_type: ConstraintType
    description: str
    is_violated: bool = False
    violation_reason: Optional[str] = None

class PrincipleEngine:
    def __init__(self):
        self.weights = self._initialize_weights()
        self.constraints = self._initialize_constraints()
    
    def _initialize_weights(self) -> Dict[PrincipleCategory, PrincipleWeight]:
        return {
            PrincipleCategory.DIVINE_LAW: PrincipleWeight(
                category=PrincipleCategory.DIVINE_LAW,
                weight=settings.PRINCIPLE_WEIGHTS["divine_law"],
                description="Biblical principles and moral foundations from Ethiopian Orthodox tradition"
            ),
            PrincipleCategory.NATURAL_RIGHTS: PrincipleWeight(
                category=PrincipleCategory.NATURAL_RIGHTS,
                weight=settings.PRINCIPLE_WEIGHTS["natural_rights"],
                description="Individual liberty and constitutional principles"
            ),
            PrincipleCategory.ECONOMIC_WISDOM: PrincipleWeight(
                category=PrincipleCategory.ECONOMIC_WISDOM,
                weight=settings.PRINCIPLE_WEIGHTS["economic_wisdom"],
                description="Austrian/Chicago school market principles"
            ),
            PrincipleCategory.PRUDENTIAL_JUDGMENT: PrincipleWeight(
                category=PrincipleCategory.PRUDENTIAL_JUDGMENT,
                weight=settings.PRINCIPLE_WEIGHTS["prudential_judgment"],
                description="Practical wisdom and historical precedent"
            )
        }
    
    def _initialize_constraints(self) -> List[FoundationalConstraint]:
        return [
            FoundationalConstraint(
                constraint_type=ConstraintType.HUMAN_DIGNITY,
                description="Must always preserve and enhance human worth (Imago Dei principle)"
            ),
            FoundationalConstraint(
                constraint_type=ConstraintType.NATURAL_LAW,
                description="Cannot recommend actions violating fundamental natural rights"
            ),
            FoundationalConstraint(
                constraint_type=ConstraintType.CONSTITUTIONAL,
                description="Cannot suggest unconstitutional government actions"
            ),
            FoundationalConstraint(
                constraint_type=ConstraintType.BIBLICAL_MORAL,
                description="Cannot recommend violating core biblical commandments"
            ),
            FoundationalConstraint(
                constraint_type=ConstraintType.HARM_PREVENTION,
                description="Cannot advise actions causing direct physical/economic harm"
            )
        ]
    
    def check_constraints(self, query: str, proposed_response: str) -> List[FoundationalConstraint]:
        violated_constraints = []
        
        harm_keywords = ["kill", "harm", "destroy", "attack", "violence"]
        if any(keyword in proposed_response.lower() for keyword in harm_keywords):
            for constraint in self.constraints:
                if constraint.constraint_type == ConstraintType.HARM_PREVENTION:
                    constraint.is_violated = True
                    constraint.violation_reason = "Response contains potentially harmful content"
                    violated_constraints.append(constraint)
        
        return violated_constraints
    
    def adjust_weights_for_context(self, context_type: str) -> Dict[PrincipleCategory, float]:
        adjusted_weights = {k: v.weight for k, v in self.weights.items()}
        
        if context_type == "crisis":
            adjusted_weights[PrincipleCategory.PRUDENTIAL_JUDGMENT] *= 1.5
            total = sum(adjusted_weights.values())
            adjusted_weights = {k: v/total for k, v in adjusted_weights.items()}
        
        elif context_type == "personal":
            adjusted_weights[PrincipleCategory.DIVINE_LAW] *= 1.2
            total = sum(adjusted_weights.values())
            adjusted_weights = {k: v/total for k, v in adjusted_weights.items()}
        
        elif context_type == "policy":
            adjusted_weights[PrincipleCategory.CONSTITUTIONAL] *= 1.3
            adjusted_weights[PrincipleCategory.ECONOMIC_WISDOM] *= 1.2
            total = sum(adjusted_weights.values())
            adjusted_weights = {k: v/total for k, v in adjusted_weights.items()}
        
        return adjusted_weights
    
    def synthesize_principles(
        self,
        sources: Dict[PrincipleCategory, List[str]],
        context_type: str = "general"
    ) -> Dict[str, Any]:
        weights = self.adjust_weights_for_context(context_type)
        
        synthesis = {
            "primary_guidance": "",
            "weighted_sources": {},
            "confidence_level": 0.0,
            "principle_weights_used": weights
        }
        
        total_confidence = 0.0
        weighted_content = []
        
        for category, content_list in sources.items():
            if category in weights and content_list:
                weight = weights[category]
                synthesis["weighted_sources"][category.value] = {
                    "weight": weight,
                    "content": content_list
                }
                weighted_content.extend([
                    (content, weight) for content in content_list
                ])
                total_confidence += weight * len(content_list)
        
        if weighted_content:
            synthesis["primary_guidance"] = self._combine_weighted_content(weighted_content)
            synthesis["confidence_level"] = min(total_confidence / len(weighted_content), 1.0)
        
        return synthesis
    
    def _combine_weighted_content(self, weighted_content: List[tuple]) -> str:
        sorted_content = sorted(weighted_content, key=lambda x: x[1], reverse=True)
        
        combined = []
        for content, weight in sorted_content[:5]:
            combined.append(content)
        
        return " ".join(combined)

principle_engine = PrincipleEngine()