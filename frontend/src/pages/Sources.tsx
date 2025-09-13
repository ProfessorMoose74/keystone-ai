import React, { useState, useEffect } from 'react';
import {
  Box,
  Paper,
  Typography,
  Button,
  TextField,
  Select,
  MenuItem,
  FormControl,
  InputLabel,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  IconButton,
  Dialog,
  DialogTitle,
  DialogContent,
  DialogActions,
  Alert,
  CircularProgress,
  Chip,
} from '@mui/material';
import {
  Add as AddIcon,
  Delete as DeleteIcon,
  Search as SearchIcon,
  Upload as UploadIcon,
} from '@mui/icons-material';
import { Source } from '../types';
import { sourceService } from '../services/api';
import { useAuth } from '../contexts/AuthContext';

const Sources: React.FC = () => {
  const [sources, setSources] = useState<Source[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState('');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedCategory, setSelectedCategory] = useState('');
  const [categories, setCategories] = useState<string[]>([]);
  const [openAddDialog, setOpenAddDialog] = useState(false);
  const [openUploadDialog, setOpenUploadDialog] = useState(false);
  const { user } = useAuth();

  const [newSource, setNewSource] = useState({
    title: '',
    author: '',
    category: '',
    subcategory: '',
    content: '',
  });

  const [uploadFile, setUploadFile] = useState<File | null>(null);
  const [uploadMetadata, setUploadMetadata] = useState({
    title: '',
    author: '',
    category: '',
    subcategory: '',
  });

  useEffect(() => {
    loadSources();
    loadCategories();
  }, [selectedCategory]);

  const loadSources = async () => {
    setIsLoading(true);
    try {
      const data = await sourceService.listSources(selectedCategory || undefined);
      setSources(data);
    } catch (err: any) {
      setError('Failed to load sources');
    } finally {
      setIsLoading(false);
    }
  };

  const loadCategories = async () => {
    try {
      const data = await sourceService.getCategories();
      setCategories(data.categories);
    } catch (err) {
      console.error('Failed to load categories:', err);
    }
  };

  const handleSearch = async () => {
    if (!searchQuery.trim()) {
      loadSources();
      return;
    }

    setIsLoading(true);
    try {
      const results = await sourceService.searchSources(
        searchQuery,
        selectedCategory || undefined
      );
      setSources(results);
    } catch (err: any) {
      setError('Search failed');
    } finally {
      setIsLoading(false);
    }
  };

  const handleAddSource = async () => {
    try {
      await sourceService.addSource(newSource);
      setOpenAddDialog(false);
      setNewSource({
        title: '',
        author: '',
        category: '',
        subcategory: '',
        content: '',
      });
      loadSources();
    } catch (err: any) {
      setError('Failed to add source');
    }
  };

  const handleUploadSource = async () => {
    if (!uploadFile) return;

    const formData = new FormData();
    formData.append('file', uploadFile);
    formData.append('title', uploadMetadata.title);
    formData.append('category', uploadMetadata.category);
    if (uploadMetadata.author) formData.append('author', uploadMetadata.author);
    if (uploadMetadata.subcategory) formData.append('subcategory', uploadMetadata.subcategory);

    try {
      await sourceService.uploadSource(formData);
      setOpenUploadDialog(false);
      setUploadFile(null);
      setUploadMetadata({
        title: '',
        author: '',
        category: '',
        subcategory: '',
      });
      loadSources();
    } catch (err: any) {
      setError('Failed to upload source');
    }
  };

  const handleDeleteSource = async (sourceId: number) => {
    if (!window.confirm('Are you sure you want to delete this source?')) return;

    try {
      await sourceService.deleteSource(sourceId);
      loadSources();
    } catch (err: any) {
      setError('Failed to delete source');
    }
  };

  return (
    <Box>
      <Box sx={{ mb: 3, display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <Typography variant="h4">Source Management</Typography>
        {user?.is_admin && (
          <Box sx={{ display: 'flex', gap: 2 }}>
            <Button
              variant="contained"
              startIcon={<AddIcon />}
              onClick={() => setOpenAddDialog(true)}
            >
              Add Source
            </Button>
            <Button
              variant="contained"
              startIcon={<UploadIcon />}
              onClick={() => setOpenUploadDialog(true)}
            >
              Upload Document
            </Button>
          </Box>
        )}
      </Box>

      {error && (
        <Alert severity="error" sx={{ mb: 2 }} onClose={() => setError('')}>
          {error}
        </Alert>
      )}

      <Paper sx={{ p: 2, mb: 3 }}>
        <Box sx={{ display: 'flex', gap: 2 }}>
          <TextField
            fullWidth
            placeholder="Search sources..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            onKeyPress={(e) => e.key === 'Enter' && handleSearch()}
          />
          <FormControl sx={{ minWidth: 200 }}>
            <InputLabel>Category</InputLabel>
            <Select
              value={selectedCategory}
              label="Category"
              onChange={(e) => setSelectedCategory(e.target.value)}
            >
              <MenuItem value="">All Categories</MenuItem>
              {categories.map((cat) => (
                <MenuItem key={cat} value={cat}>
                  {cat}
                </MenuItem>
              ))}
            </Select>
          </FormControl>
          <Button
            variant="contained"
            startIcon={<SearchIcon />}
            onClick={handleSearch}
          >
            Search
          </Button>
        </Box>
      </Paper>

      {isLoading ? (
        <Box sx={{ display: 'flex', justifyContent: 'center', py: 4 }}>
          <CircularProgress />
        </Box>
      ) : (
        <TableContainer component={Paper}>
          <Table>
            <TableHead>
              <TableRow>
                <TableCell>Title</TableCell>
                <TableCell>Author</TableCell>
                <TableCell>Category</TableCell>
                <TableCell>Subcategory</TableCell>
                {user?.is_admin && <TableCell>Actions</TableCell>}
              </TableRow>
            </TableHead>
            <TableBody>
              {sources.map((source) => (
                <TableRow key={source.id}>
                  <TableCell>{source.title}</TableCell>
                  <TableCell>{source.author || '-'}</TableCell>
                  <TableCell>
                    <Chip label={source.category} size="small" />
                  </TableCell>
                  <TableCell>{source.subcategory || '-'}</TableCell>
                  {user?.is_admin && (
                    <TableCell>
                      <IconButton
                        color="error"
                        onClick={() => handleDeleteSource(source.id)}
                      >
                        <DeleteIcon />
                      </IconButton>
                    </TableCell>
                  )}
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </TableContainer>
      )}

      <Dialog open={openAddDialog} onClose={() => setOpenAddDialog(false)} maxWidth="md" fullWidth>
        <DialogTitle>Add New Source</DialogTitle>
        <DialogContent>
          <Box sx={{ display: 'flex', flexDirection: 'column', gap: 2, pt: 2 }}>
            <TextField
              label="Title"
              value={newSource.title}
              onChange={(e) => setNewSource({ ...newSource, title: e.target.value })}
              required
            />
            <TextField
              label="Author"
              value={newSource.author}
              onChange={(e) => setNewSource({ ...newSource, author: e.target.value })}
            />
            <FormControl required>
              <InputLabel>Category</InputLabel>
              <Select
                value={newSource.category}
                label="Category"
                onChange={(e) => setNewSource({ ...newSource, category: e.target.value })}
              >
                {categories.map((cat) => (
                  <MenuItem key={cat} value={cat}>
                    {cat}
                  </MenuItem>
                ))}
              </Select>
            </FormControl>
            <TextField
              label="Subcategory"
              value={newSource.subcategory}
              onChange={(e) => setNewSource({ ...newSource, subcategory: e.target.value })}
            />
            <TextField
              label="Content"
              value={newSource.content}
              onChange={(e) => setNewSource({ ...newSource, content: e.target.value })}
              multiline
              rows={6}
              required
            />
          </Box>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setOpenAddDialog(false)}>Cancel</Button>
          <Button onClick={handleAddSource} variant="contained">Add Source</Button>
        </DialogActions>
      </Dialog>

      <Dialog open={openUploadDialog} onClose={() => setOpenUploadDialog(false)} maxWidth="md" fullWidth>
        <DialogTitle>Upload Document</DialogTitle>
        <DialogContent>
          <Box sx={{ display: 'flex', flexDirection: 'column', gap: 2, pt: 2 }}>
            <Button
              variant="outlined"
              component="label"
            >
              Select File
              <input
                type="file"
                hidden
                accept=".pdf,.txt,.md,.docx"
                onChange={(e) => setUploadFile(e.target.files?.[0] || null)}
              />
            </Button>
            {uploadFile && (
              <Typography variant="body2">
                Selected: {uploadFile.name}
              </Typography>
            )}
            <TextField
              label="Title"
              value={uploadMetadata.title}
              onChange={(e) => setUploadMetadata({ ...uploadMetadata, title: e.target.value })}
              required
            />
            <TextField
              label="Author"
              value={uploadMetadata.author}
              onChange={(e) => setUploadMetadata({ ...uploadMetadata, author: e.target.value })}
            />
            <FormControl required>
              <InputLabel>Category</InputLabel>
              <Select
                value={uploadMetadata.category}
                label="Category"
                onChange={(e) => setUploadMetadata({ ...uploadMetadata, category: e.target.value })}
              >
                {categories.map((cat) => (
                  <MenuItem key={cat} value={cat}>
                    {cat}
                  </MenuItem>
                ))}
              </Select>
            </FormControl>
            <TextField
              label="Subcategory"
              value={uploadMetadata.subcategory}
              onChange={(e) => setUploadMetadata({ ...uploadMetadata, subcategory: e.target.value })}
            />
          </Box>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setOpenUploadDialog(false)}>Cancel</Button>
          <Button onClick={handleUploadSource} variant="contained" disabled={!uploadFile}>
            Upload
          </Button>
        </DialogActions>
      </Dialog>
    </Box>
  );
};

export default Sources;