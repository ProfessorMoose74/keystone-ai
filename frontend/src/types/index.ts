export interface User {
  id: number;
  email: string;
  username: string;
  is_active: boolean;
  is_admin: boolean;
}

export interface Message {
  id?: number;
  role: 'user' | 'assistant';
  content: string;
  citations?: Citation[];
  created_at?: string;
}

export interface Citation {
  source: string;
  title: string;
  author?: string;
  reference: string;
  quote: string;
  confidence: number;
}

export interface Conversation {
  id: number;
  title: string;
  created_at: string;
  updated_at: string;
}

export interface ChatResponse {
  response: string;
  conversation_id: number;
  citations: Citation[];
  principle_weights_used: Record<string, number>;
  confidence_level: number;
  alternative_perspectives?: string[];
}

export interface Source {
  id: number;
  title: string;
  author?: string;
  category: string;
  subcategory?: string;
  embedding_id?: string;
}

export interface PrincipleWeights {
  divine_law: number;
  natural_rights: number;
  economic_wisdom: number;
  prudential_judgment: number;
}

export interface SystemStats {
  total_users: number;
  total_conversations: number;
  total_messages: number;
  active_users_24h: number;
  queries_24h: number;
  average_response_time: number;
  principle_weights: PrincipleWeights;
}