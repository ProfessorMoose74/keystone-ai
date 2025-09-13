import React, { useState, useEffect, useRef } from 'react';
import {
  Box,
  TextField,
  Button,
  Paper,
  Typography,
  List,
  ListItem,
  CircularProgress,
  Chip,
  IconButton,
  Divider,
  Alert,
  Select,
  MenuItem,
  FormControl,
  InputLabel,
} from '@mui/material';
import SendIcon from '@mui/icons-material/Send';
import FormatQuoteIcon from '@mui/icons-material/FormatQuote';
import { Message, Citation, ChatResponse } from '../types';
import { chatService } from '../services/api';
import MessageBubble from '../components/MessageBubble';
import CitationDrawer from '../components/CitationDrawer';

const Chat: React.FC = () => {
  const [messages, setMessages] = useState<Message[]>([]);
  const [input, setInput] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState('');
  const [conversationId, setConversationId] = useState<number | undefined>();
  const [contextType, setContextType] = useState('general');
  const [citations, setCitations] = useState<Citation[]>([]);
  const [showCitations, setShowCitations] = useState(false);
  const messagesEndRef = useRef<null | HTMLDivElement>(null);

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  };

  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  const handleSend = async () => {
    if (!input.trim() || isLoading) return;

    const userMessage: Message = {
      role: 'user',
      content: input,
      created_at: new Date().toISOString(),
    };

    setMessages((prev) => [...prev, userMessage]);
    setInput('');
    setError('');
    setIsLoading(true);

    try {
      const response: ChatResponse = await chatService.sendMessage(
        userMessage.content,
        conversationId,
        contextType
      );

      setConversationId(response.conversation_id);
      setCitations(response.citations);

      const assistantMessage: Message = {
        role: 'assistant',
        content: response.response,
        citations: response.citations,
        created_at: new Date().toISOString(),
      };

      setMessages((prev) => [...prev, assistantMessage]);
    } catch (err: any) {
      setError(err.response?.data?.detail || 'Failed to send message. Please try again.');
    } finally {
      setIsLoading(false);
    }
  };

  const handleKeyPress = (e: React.KeyboardEvent) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      handleSend();
    }
  };

  return (
    <Box sx={{ display: 'flex', flexDirection: 'column', height: 'calc(100vh - 100px)' }}>
      <Box sx={{ mb: 2, display: 'flex', gap: 2, alignItems: 'center' }}>
        <FormControl size="small" sx={{ minWidth: 150 }}>
          <InputLabel>Context Type</InputLabel>
          <Select
            value={contextType}
            label="Context Type"
            onChange={(e) => setContextType(e.target.value)}
          >
            <MenuItem value="general">General</MenuItem>
            <MenuItem value="personal">Personal</MenuItem>
            <MenuItem value="policy">Policy</MenuItem>
            <MenuItem value="crisis">Crisis</MenuItem>
          </Select>
        </FormControl>
        {citations.length > 0 && (
          <Button
            variant="outlined"
            startIcon={<FormatQuoteIcon />}
            onClick={() => setShowCitations(!showCitations)}
          >
            View Citations ({citations.length})
          </Button>
        )}
      </Box>

      {error && (
        <Alert severity="error" sx={{ mb: 2 }} onClose={() => setError('')}>
          {error}
        </Alert>
      )}

      <Paper sx={{ flex: 1, overflow: 'auto', p: 2, mb: 2 }}>
        <List>
          {messages.map((message, index) => (
            <ListItem key={index} sx={{ display: 'block', px: 0 }}>
              <MessageBubble message={message} />
            </ListItem>
          ))}
          {isLoading && (
            <ListItem sx={{ display: 'flex', justifyContent: 'center' }}>
              <CircularProgress size={30} />
            </ListItem>
          )}
          <div ref={messagesEndRef} />
        </List>
      </Paper>

      <Paper sx={{ p: 2 }}>
        <Box sx={{ display: 'flex', gap: 1 }}>
          <TextField
            fullWidth
            multiline
            maxRows={4}
            placeholder="Ask a question..."
            value={input}
            onChange={(e) => setInput(e.target.value)}
            onKeyPress={handleKeyPress}
            disabled={isLoading}
          />
          <IconButton
            color="primary"
            onClick={handleSend}
            disabled={!input.trim() || isLoading}
          >
            <SendIcon />
          </IconButton>
        </Box>
      </Paper>

      <CitationDrawer
        open={showCitations}
        onClose={() => setShowCitations(false)}
        citations={citations}
      />
    </Box>
  );
};

export default Chat;