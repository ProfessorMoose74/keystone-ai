# Keystone AI

An AI system that integrates biblical wisdom, constitutional principles, and conservative economic theory to provide principled guidance for modern challenges.

## Overview

Keystone AI combines:
- Ethiopian Orthodox Bible (81 books)
- American founding documents
- Classical liberal philosophy
- Austrian/Chicago school economics

Into a unified reasoning framework with retrieval-augmented generation (RAG) architecture.

## Quick Start

### Prerequisites
- Python 3.11+
- PostgreSQL
- Redis
- Node.js 18+ (for frontend)

### Backend Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/keystone-ai.git
cd keystone-ai
```

2. Create virtual environment:
```bash
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
```

3. Install dependencies:
```bash
pip install -r requirements.txt
```

4. Set up environment variables:
```bash
cp .env.example .env
# Edit .env with your API keys and configuration
```

5. Run the backend:
```bash
cd backend
uvicorn main:app --reload
```

### Frontend Setup

1. Install dependencies:
```bash
cd frontend
npm install
```

2. Start development server:
```bash
npm run dev
```

## Architecture

- **Backend**: FastAPI with async support
- **RAG System**: LangChain + ChromaDB for document retrieval
- **Frontend**: React with TypeScript
- **Mobile**: React Native (iOS/Android)
- **Database**: PostgreSQL for structured data, ChromaDB for vectors
- **Cache**: Redis for session management and caching

## Core Features

- Multi-source synthesis from religious, philosophical, and economic texts
- Hierarchical principle weighting system
- Anti-jailbreak safeguards
- Complete citation and bibliography generation
- Offline capability with local model support
- Voice input/output on mobile

## Project Structure

```
keystone-ai/
├── backend/           # FastAPI backend
├── frontend/          # React web interface
├── mobile/           # React Native apps
├── data/
│   ├── sources/      # Source documents
│   └── vectors/      # Vector database
├── docs/             # Documentation
├── tests/            # Test suites
└── config/           # Configuration files
```

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md) for development guidelines.

## License

Proprietary - All Rights Reserved
