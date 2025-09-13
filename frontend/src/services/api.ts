import axios from 'axios';
import { User, ChatResponse, Conversation, Message, Source, SystemStats, PrincipleWeights } from '../types';

const API_BASE_URL = process.env.REACT_APP_API_URL || 'http://localhost:8000/api';

const api = axios.create({
  baseURL: API_BASE_URL,
  headers: {
    'Content-Type': 'application/json',
  },
});

api.interceptors.request.use((config) => {
  const token = localStorage.getItem('token');
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

api.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.status === 401) {
      localStorage.removeItem('token');
      window.location.href = '/login';
    }
    return Promise.reject(error);
  }
);

export const authService = {
  login: async (username: string, password: string) => {
    const formData = new FormData();
    formData.append('username', username);
    formData.append('password', password);
    
    const response = await api.post('/auth/token', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    });
    return response.data;
  },

  register: async (email: string, username: string, password: string) => {
    const response = await api.post('/auth/register', {
      email,
      username,
      password,
    });
    return response.data;
  },

  getCurrentUser: async (): Promise<User> => {
    const response = await api.get('/auth/me');
    return response.data;
  },
};

export const chatService = {
  sendMessage: async (
    message: string,
    conversationId?: number,
    contextType: string = 'general'
  ): Promise<ChatResponse> => {
    const response = await api.post('/chat/query', {
      message,
      conversation_id: conversationId,
      context_type: contextType,
      include_sources: true,
    });
    return response.data;
  },

  getConversations: async (): Promise<Conversation[]> => {
    const response = await api.get('/chat/conversations');
    return response.data;
  },

  getMessages: async (conversationId: number): Promise<Message[]> => {
    const response = await api.get(`/chat/conversation/${conversationId}/messages`);
    return response.data;
  },
};

export const sourceService = {
  uploadSource: async (formData: FormData): Promise<Source> => {
    const response = await api.post('/sources/upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    });
    return response.data;
  },

  addSource: async (source: Omit<Source, 'id' | 'embedding_id'>): Promise<Source> => {
    const response = await api.post('/sources/add', source);
    return response.data;
  },

  listSources: async (category?: string): Promise<Source[]> => {
    const params = category ? { category } : {};
    const response = await api.get('/sources/list', { params });
    return response.data;
  },

  searchSources: async (query: string, category?: string, limit: number = 10) => {
    const response = await api.post('/sources/search', {
      query,
      category,
      limit,
    });
    return response.data;
  },

  deleteSource: async (sourceId: number) => {
    const response = await api.delete(`/sources/${sourceId}`);
    return response.data;
  },

  getCategories: async () => {
    const response = await api.get('/sources/categories');
    return response.data;
  },
};

export const adminService = {
  getStats: async (): Promise<SystemStats> => {
    const response = await api.get('/admin/stats');
    return response.data;
  },

  updatePrincipleWeights: async (weights: PrincipleWeights) => {
    const response = await api.put('/admin/principle-weights', weights);
    return response.data;
  },

  getUsers: async () => {
    const response = await api.get('/admin/users');
    return response.data;
  },

  updateUserStatus: async (userId: number, isActive: boolean) => {
    const response = await api.put(`/admin/users/${userId}/status`, null, {
      params: { is_active: isActive },
    });
    return response.data;
  },

  getAuditLogs: async (userId?: number, action?: string) => {
    const params = { user_id: userId, action };
    const response = await api.get('/admin/audit-logs', { params });
    return response.data;
  },

  clearCache: async () => {
    const response = await api.post('/admin/clear-cache');
    return response.data;
  },
};

export default api;