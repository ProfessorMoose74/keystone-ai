import React, { useState, useEffect } from 'react';
import {
  Dialog,
  DialogTitle,
  DialogContent,
  DialogActions,
  Typography,
  Button,
  Box,
  IconButton,
} from '@mui/material';
import CloseIcon from '@mui/icons-material/Close';

const EducationalPopup: React.FC = () => {
  const [open, setOpen] = useState(false);
  const [viewCount, setViewCount] = useState(0);

  useEffect(() => {
    const storedCount = localStorage.getItem('educationalPopupViewCount');
    const count = storedCount ? parseInt(storedCount, 10) : 0;
    setViewCount(count);

    if (count < 3) {
      setOpen(true);
    }
  }, []);

  const handleClose = () => {
    const newCount = viewCount + 1;
    setViewCount(newCount);
    localStorage.setItem('educationalPopupViewCount', newCount.toString());
    setOpen(false);
  };

  return (
    <Dialog
      open={open}
      onClose={handleClose}
      maxWidth="md"
      fullWidth
    >
      <DialogTitle>
        <Box display="flex" justifyContent="space-between" alignItems="center">
          <Typography variant="h5">Welcome to Keystone AI</Typography>
          <IconButton
            edge="end"
            color="inherit"
            onClick={handleClose}
            aria-label="close"
          >
            <CloseIcon />
          </IconButton>
        </Box>
      </DialogTitle>
      <DialogContent dividers>
        <Typography variant="h6" gutterBottom>
          Why the Ethiopian Orthodox Bible?
        </Typography>
        <Typography paragraph>
          The Ethiopian Orthodox Bible contains 81 books, preserving ancient texts that provide
          unique insights into pre-Nicaea Christianity. This includes books like 1 Enoch, Jubilees,
          and the Kebra Nagast, which offer additional wisdom and historical context not found in
          Western biblical canons.
        </Typography>
        <Typography variant="h6" gutterBottom>
          Our Integrated Approach
        </Typography>
        <Typography paragraph>
          Keystone AI synthesizes wisdom from multiple traditions:
        </Typography>
        <Box component="ul" sx={{ pl: 2 }}>
          <Typography component="li">
            <strong>Biblical Wisdom (40%):</strong> Ethiopian Orthodox tradition and early Christian teachings
          </Typography>
          <Typography component="li">
            <strong>Natural Rights (30%):</strong> Constitutional principles and individual liberty
          </Typography>
          <Typography component="li">
            <strong>Economic Wisdom (20%):</strong> Austrian and Chicago school economics
          </Typography>
          <Typography component="li">
            <strong>Prudential Judgment (10%):</strong> Historical precedent and practical wisdom
          </Typography>
        </Box>
        <Typography paragraph sx={{ mt: 2 }}>
          This balanced approach ensures principled guidance that respects both divine law and
          human liberty, while maintaining practical applicability to modern challenges.
        </Typography>
      </DialogContent>
      <DialogActions>
        <Button onClick={handleClose} variant="contained">
          Got it, thanks!
        </Button>
      </DialogActions>
    </Dialog>
  );
};

export default EducationalPopup;