from typing import Dict, Any, Optional
import PyPDF2
import io
import re
import logging

logger = logging.getLogger(__name__)

class DocumentProcessor:
    def __init__(self):
        self.max_content_length = 1000000
    
    async def process_document(
        self,
        content: bytes,
        file_type: str,
        metadata: Dict[str, Any]
    ) -> str:
        try:
            if file_type == ".pdf":
                return await self._process_pdf(content, metadata)
            elif file_type == ".txt":
                return await self._process_text(content, metadata)
            elif file_type == ".md":
                return await self._process_markdown(content, metadata)
            elif file_type == ".docx":
                return await self._process_docx(content, metadata)
            else:
                raise ValueError(f"Unsupported file type: {file_type}")
        except Exception as e:
            logger.error(f"Document processing failed: {e}")
            raise
    
    async def _process_pdf(self, content: bytes, metadata: Dict[str, Any]) -> str:
        try:
            pdf_file = io.BytesIO(content)
            pdf_reader = PyPDF2.PdfReader(pdf_file)
            
            text_content = []
            for page_num in range(len(pdf_reader.pages)):
                page = pdf_reader.pages[page_num]
                page_text = page.extract_text()
                if page_text:
                    text_content.append(f"[Page {page_num + 1}]\n{page_text}")
            
            full_text = "\n\n".join(text_content)
            
            full_text = self._add_metadata_header(full_text, metadata)
            
            full_text = self._clean_text(full_text)
            
            if len(full_text) > self.max_content_length:
                full_text = full_text[:self.max_content_length]
                logger.warning(f"PDF content truncated to {self.max_content_length} characters")
            
            return full_text
        except Exception as e:
            logger.error(f"PDF processing failed: {e}")
            raise
    
    async def _process_text(self, content: bytes, metadata: Dict[str, Any]) -> str:
        try:
            text = content.decode('utf-8', errors='ignore')
            text = self._add_metadata_header(text, metadata)
            text = self._clean_text(text)
            
            if len(text) > self.max_content_length:
                text = text[:self.max_content_length]
            
            return text
        except Exception as e:
            logger.error(f"Text processing failed: {e}")
            raise
    
    async def _process_markdown(self, content: bytes, metadata: Dict[str, Any]) -> str:
        try:
            text = content.decode('utf-8', errors='ignore')
            
            text = self._add_metadata_header(text, metadata)
            
            text = re.sub(r'\[([^\]]+)\]\([^\)]+\)', r'\1', text)
            text = re.sub(r'!\[([^\]]*)\]\([^\)]+\)', r'[Image: \1]', text)
            
            text = self._clean_text(text)
            
            if len(text) > self.max_content_length:
                text = text[:self.max_content_length]
            
            return text
        except Exception as e:
            logger.error(f"Markdown processing failed: {e}")
            raise
    
    async def _process_docx(self, content: bytes, metadata: Dict[str, Any]) -> str:
        try:
            import docx
            doc_file = io.BytesIO(content)
            doc = docx.Document(doc_file)
            
            text_content = []
            for paragraph in doc.paragraphs:
                if paragraph.text.strip():
                    text_content.append(paragraph.text)
            
            for table in doc.tables:
                for row in table.rows:
                    row_text = []
                    for cell in row.cells:
                        if cell.text.strip():
                            row_text.append(cell.text.strip())
                    if row_text:
                        text_content.append(" | ".join(row_text))
            
            full_text = "\n\n".join(text_content)
            full_text = self._add_metadata_header(full_text, metadata)
            full_text = self._clean_text(full_text)
            
            if len(full_text) > self.max_content_length:
                full_text = full_text[:self.max_content_length]
            
            return full_text
        except ImportError:
            logger.error("python-docx not installed. Install with: pip install python-docx")
            raise
        except Exception as e:
            logger.error(f"DOCX processing failed: {e}")
            raise
    
    def _add_metadata_header(self, text: str, metadata: Dict[str, Any]) -> str:
        header_parts = []
        
        if metadata.get("title"):
            header_parts.append(f"Title: {metadata['title']}")
        if metadata.get("author"):
            header_parts.append(f"Author: {metadata['author']}")
        if metadata.get("category"):
            header_parts.append(f"Category: {metadata['category']}")
        if metadata.get("subcategory"):
            header_parts.append(f"Subcategory: {metadata['subcategory']}")
        
        if header_parts:
            header = "\n".join(header_parts)
            return f"{header}\n\n---\n\n{text}"
        
        return text
    
    def _clean_text(self, text: str) -> str:
        text = re.sub(r'\s+', ' ', text)
        
        text = re.sub(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '', text)
        
        text = re.sub(r'\n{3,}', '\n\n', text)
        
        text = text.strip()
        
        return text
    
    async def extract_metadata_from_content(self, content: str) -> Dict[str, Any]:
        metadata = {}
        
        title_match = re.search(r'^#\s+(.+)$', content, re.MULTILINE)
        if title_match:
            metadata["extracted_title"] = title_match.group(1).strip()
        
        author_patterns = [
            r'(?:Author|By|Written by):\s*([^\n]+)',
            r'(?:Author|By|Written by)\s+([^\n]+)'
        ]
        for pattern in author_patterns:
            author_match = re.search(pattern, content, re.IGNORECASE)
            if author_match:
                metadata["extracted_author"] = author_match.group(1).strip()
                break
        
        date_match = re.search(r'\b(\d{4})\b', content)
        if date_match:
            metadata["extracted_year"] = date_match.group(1)
        
        biblical_books = [
            "Genesis", "Exodus", "Leviticus", "Numbers", "Deuteronomy",
            "Matthew", "Mark", "Luke", "John", "Acts", "Romans",
            "Enoch", "Jubilees", "Kebra Nagast"
        ]
        for book in biblical_books:
            if book.lower() in content.lower():
                metadata["detected_category"] = "biblical"
                metadata["detected_book"] = book
                break
        
        constitutional_terms = ["Constitution", "Amendment", "Article", "Federalist"]
        for term in constitutional_terms:
            if term.lower() in content.lower():
                metadata["detected_category"] = "constitutional"
                break
        
        return metadata