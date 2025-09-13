from typing import List, Dict, Any, Optional
import re
import logging
from datetime import datetime

logger = logging.getLogger(__name__)

class CitationService:
    def __init__(self):
        self.citation_patterns = {
            "biblical": r"(\d?\s?[A-Z][a-z]+)\s+(\d+):(\d+(?:-\d+)?)",
            "constitutional": r"(Constitution|Bill of Rights|Amendment)\s+(Article\s+)?([IVX]+|\d+)",
            "author": r"([A-Z][a-z]+(?:\s+[A-Z][a-z]+)?),\s+(?:in\s+)?[\"']([^\"']+)[\"']",
            "year": r"\((\d{4})\)"
        }
    
    async def generate_citations(
        self,
        response: str,
        sources: List[Dict[str, Any]]
    ) -> List[Dict[str, Any]]:
        citations = []
        
        source_map = self._create_source_map(sources)
        
        biblical_refs = re.findall(self.citation_patterns["biblical"], response)
        for book, chapter, verse in biblical_refs:
            citation = self._create_biblical_citation(book, chapter, verse, source_map)
            if citation:
                citations.append(citation)
        
        constitutional_refs = re.findall(self.citation_patterns["constitutional"], response)
        for doc, article, section in constitutional_refs:
            citation = self._create_constitutional_citation(doc, section, source_map)
            if citation:
                citations.append(citation)
        
        author_refs = re.findall(self.citation_patterns["author"], response)
        for author, work in author_refs:
            citation = self._create_author_citation(author, work, source_map)
            if citation:
                citations.append(citation)
        
        citations = self._deduplicate_citations(citations)
        
        return citations
    
    def _create_source_map(self, sources: List[Dict[str, Any]]) -> Dict[str, Any]:
        source_map = {
            "biblical": [],
            "constitutional": [],
            "philosophical": [],
            "economic": []
        }
        
        for source in sources:
            metadata = source.get("metadata", {})
            category = metadata.get("category", "").lower()
            
            if category in source_map:
                source_map[category].append({
                    "content": source.get("content", ""),
                    "title": metadata.get("title", ""),
                    "author": metadata.get("author", ""),
                    "relevance": source.get("relevance_score", 0.5)
                })
        
        return source_map
    
    def _create_biblical_citation(
        self,
        book: str,
        chapter: str,
        verse: str,
        source_map: Dict[str, Any]
    ) -> Optional[Dict[str, Any]]:
        for source in source_map.get("biblical", []):
            if book.lower() in source["content"].lower():
                return {
                    "source": "Ethiopian Orthodox Bible",
                    "title": f"{book} {chapter}:{verse}",
                    "author": None,
                    "reference": f"{book} {chapter}:{verse}, Ethiopian Orthodox Bible",
                    "quote": self._extract_quote(source["content"], book),
                    "confidence": source["relevance"]
                }
        return None
    
    def _create_constitutional_citation(
        self,
        document: str,
        section: str,
        source_map: Dict[str, Any]
    ) -> Optional[Dict[str, Any]]:
        for source in source_map.get("constitutional", []):
            if document.lower() in source["title"].lower():
                return {
                    "source": document,
                    "title": source["title"],
                    "author": "Founding Fathers",
                    "reference": f"{document}, {section}, 1787",
                    "quote": self._extract_quote(source["content"], section),
                    "confidence": source["relevance"]
                }
        return None
    
    def _create_author_citation(
        self,
        author: str,
        work: str,
        source_map: Dict[str, Any]
    ) -> Optional[Dict[str, Any]]:
        for category in ["philosophical", "economic"]:
            for source in source_map.get(category, []):
                if author.lower() in source.get("author", "").lower():
                    return {
                        "source": work,
                        "title": source["title"] or work,
                        "author": author,
                        "reference": f"{author}, *{work}*",
                        "quote": self._extract_quote(source["content"], work),
                        "confidence": source["relevance"]
                    }
        return None
    
    def _extract_quote(self, content: str, keyword: str, max_length: int = 200) -> str:
        sentences = content.split(".")
        for sentence in sentences:
            if keyword.lower() in sentence.lower():
                quote = sentence.strip()
                if len(quote) > max_length:
                    quote = quote[:max_length] + "..."
                return quote
        
        if len(content) > max_length:
            return content[:max_length] + "..."
        return content
    
    def _deduplicate_citations(self, citations: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
        seen = set()
        unique_citations = []
        
        for citation in citations:
            key = (citation["source"], citation["title"], citation.get("author"))
            if key not in seen:
                seen.add(key)
                unique_citations.append(citation)
        
        return unique_citations
    
    def format_bibliography(self, citations: List[Dict[str, Any]]) -> str:
        if not citations:
            return ""
        
        bibliography = ["", "## Sources Referenced:", ""]
        
        biblical = [c for c in citations if "Bible" in c.get("source", "")]
        constitutional = [c for c in citations if any(
            doc in c.get("source", "") 
            for doc in ["Constitution", "Bill of Rights", "Amendment"]
        )]
        philosophical = [c for c in citations if c.get("author") and 
                        c not in biblical and c not in constitutional]
        
        if biblical:
            bibliography.append("### Biblical Sources")
            for c in biblical:
                bibliography.append(f"- {c['reference']}")
            bibliography.append("")
        
        if constitutional:
            bibliography.append("### Constitutional Documents")
            for c in constitutional:
                bibliography.append(f"- {c['reference']}")
            bibliography.append("")
        
        if philosophical:
            bibliography.append("### Philosophical and Economic Works")
            for c in philosophical:
                bibliography.append(f"- {c['reference']}")
            bibliography.append("")
        
        bibliography.extend([
            "## For Further Study:",
            "- Ethiopian Orthodox Tewahedo Church. *The Complete Ethiopian Bible*",
            "- Hamilton, Madison, Jay. *The Federalist Papers*",
            "- Mises, Ludwig von. *Human Action*",
            "- Hayek, Friedrich. *The Road to Serfdom*",
            ""
        ])
        
        return "\n".join(bibliography)