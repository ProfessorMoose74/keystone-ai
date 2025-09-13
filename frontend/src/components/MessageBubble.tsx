import React from 'react';
import { Box, Paper, Typography, Chip } from '@mui/material';
import ReactMarkdown from 'react-markdown';
import { format } from 'date-fns';
import { Message } from '../types';

interface MessageBubbleProps {
  message: Message;
}

const MessageBubble: React.FC<MessageBubbleProps> = ({ message }) => {
  const isUser = message.role === 'user';

  return (
    <Box
      sx={{
        display: 'flex',
        justifyContent: isUser ? 'flex-end' : 'flex-start',
        mb: 2,
      }}
    >
      <Paper
        elevation={1}
        sx={{
          p: 2,
          maxWidth: '70%',
          backgroundColor: isUser ? 'primary.light' : 'grey.100',
          color: isUser ? 'white' : 'text.primary',
        }}
      >
        <Box sx={{ display: 'flex', justifyContent: 'space-between', mb: 1 }}>
          <Chip
            label={isUser ? 'You' : 'Keystone AI'}
            size="small"
            sx={{
              backgroundColor: isUser ? 'primary.dark' : 'grey.300',
              color: isUser ? 'white' : 'text.primary',
            }}
          />
          {message.created_at && (
            <Typography variant="caption" sx={{ opacity: 0.7 }}>
              {format(new Date(message.created_at), 'HH:mm')}
            </Typography>
          )}
        </Box>
        {isUser ? (
          <Typography>{message.content}</Typography>
        ) : (
          <ReactMarkdown>{message.content}</ReactMarkdown>
        )}
        {message.citations && message.citations.length > 0 && (
          <Box sx={{ mt: 2 }}>
            <Typography variant="caption" sx={{ opacity: 0.7 }}>
              {message.citations.length} source{message.citations.length > 1 ? 's' : ''} cited
            </Typography>
          </Box>
        )}
      </Paper>
    </Box>
  );
};

export default MessageBubble;