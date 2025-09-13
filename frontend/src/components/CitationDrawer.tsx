import React from 'react';
import {
  Drawer,
  Box,
  Typography,
  List,
  ListItem,
  ListItemText,
  IconButton,
  Divider,
  Chip,
  Paper,
} from '@mui/material';
import CloseIcon from '@mui/icons-material/Close';
import { Citation } from '../types';

interface CitationDrawerProps {
  open: boolean;
  onClose: () => void;
  citations: Citation[];
}

const CitationDrawer: React.FC<CitationDrawerProps> = ({ open, onClose, citations }) => {
  return (
    <Drawer
      anchor="right"
      open={open}
      onClose={onClose}
      sx={{
        '& .MuiDrawer-paper': {
          width: 400,
          maxWidth: '90%',
        },
      }}
    >
      <Box sx={{ p: 2 }}>
        <Box sx={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', mb: 2 }}>
          <Typography variant="h6">Sources & Citations</Typography>
          <IconButton onClick={onClose}>
            <CloseIcon />
          </IconButton>
        </Box>
        <Divider />
        <List>
          {citations.map((citation, index) => (
            <ListItem key={index} sx={{ display: 'block', px: 0, py: 2 }}>
              <Paper elevation={1} sx={{ p: 2 }}>
                <Box sx={{ display: 'flex', justifyContent: 'space-between', mb: 1 }}>
                  <Typography variant="subtitle1" fontWeight="bold">
                    {citation.title}
                  </Typography>
                  <Chip
                    label={`${Math.round(citation.confidence * 100)}%`}
                    size="small"
                    color={citation.confidence > 0.7 ? 'success' : 'warning'}
                  />
                </Box>
                {citation.author && (
                  <Typography variant="body2" color="text.secondary" gutterBottom>
                    By {citation.author}
                  </Typography>
                )}
                <Typography variant="body2" sx={{ mb: 1 }}>
                  {citation.reference}
                </Typography>
                <Typography variant="body2" sx={{ fontStyle: 'italic', mt: 1 }}>
                  "{citation.quote}"
                </Typography>
                <Typography variant="caption" color="text.secondary" sx={{ mt: 1, display: 'block' }}>
                  Source: {citation.source}
                </Typography>
              </Paper>
            </ListItem>
          ))}
        </List>
      </Box>
    </Drawer>
  );
};

export default CitationDrawer;