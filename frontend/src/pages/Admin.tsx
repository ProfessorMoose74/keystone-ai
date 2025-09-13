import React, { useState, useEffect } from 'react';
import {
  Box,
  Paper,
  Typography,
  Grid,
  Card,
  CardContent,
  Button,
  TextField,
  Slider,
  Alert,
  CircularProgress,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  Switch,
} from '@mui/material';
import {
  People as PeopleIcon,
  Chat as ChatIcon,
  Message as MessageIcon,
  TrendingUp as TrendingUpIcon,
  Speed as SpeedIcon,
  Settings as SettingsIcon,
} from '@mui/icons-material';
import { SystemStats, PrincipleWeights } from '../types';
import { adminService } from '../services/api';
import ProtectedRoute from '../components/ProtectedRoute';

const Admin: React.FC = () => {
  const [stats, setStats] = useState<SystemStats | null>(null);
  const [users, setUsers] = useState<any[]>([]);
  const [principleWeights, setPrincipleWeights] = useState<PrincipleWeights>({
    divine_law: 0.4,
    natural_rights: 0.3,
    economic_wisdom: 0.2,
    prudential_judgment: 0.1,
  });
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  useEffect(() => {
    loadData();
  }, []);

  const loadData = async () => {
    setIsLoading(true);
    try {
      const [statsData, usersData] = await Promise.all([
        adminService.getStats(),
        adminService.getUsers(),
      ]);
      setStats(statsData);
      setUsers(usersData);
      setPrincipleWeights(statsData.principle_weights);
    } catch (err: any) {
      setError('Failed to load admin data');
    } finally {
      setIsLoading(false);
    }
  };

  const handleUpdateWeights = async () => {
    const total = Object.values(principleWeights).reduce((sum, val) => sum + val, 0);
    if (Math.abs(total - 1.0) > 0.01) {
      setError('Weights must sum to 1.0');
      return;
    }

    try {
      await adminService.updatePrincipleWeights(principleWeights);
      setSuccess('Principle weights updated successfully');
      loadData();
    } catch (err: any) {
      setError('Failed to update weights');
    }
  };

  const handleUserStatusToggle = async (userId: number, currentStatus: boolean) => {
    try {
      await adminService.updateUserStatus(userId, !currentStatus);
      loadData();
    } catch (err: any) {
      setError('Failed to update user status');
    }
  };

  const handleClearCache = async () => {
    try {
      await adminService.clearCache();
      setSuccess('Cache cleared successfully');
    } catch (err: any) {
      setError('Failed to clear cache');
    }
  };

  if (isLoading) {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', py: 4 }}>
        <CircularProgress />
      </Box>
    );
  }

  return (
    <ProtectedRoute adminOnly>
      <Box>
        <Typography variant="h4" gutterBottom>
          Admin Dashboard
        </Typography>

        {error && (
          <Alert severity="error" sx={{ mb: 2 }} onClose={() => setError('')}>
            {error}
          </Alert>
        )}

        {success && (
          <Alert severity="success" sx={{ mb: 2 }} onClose={() => setSuccess('')}>
            {success}
          </Alert>
        )}

        <Grid container spacing={3} sx={{ mb: 3 }}>
          <Grid item xs={12} sm={6} md={3}>
            <Card>
              <CardContent>
                <Box sx={{ display: 'flex', alignItems: 'center' }}>
                  <PeopleIcon color="primary" sx={{ mr: 2 }} />
                  <Box>
                    <Typography color="textSecondary" gutterBottom>
                      Total Users
                    </Typography>
                    <Typography variant="h5">{stats?.total_users || 0}</Typography>
                  </Box>
                </Box>
              </CardContent>
            </Card>
          </Grid>

          <Grid item xs={12} sm={6} md={3}>
            <Card>
              <CardContent>
                <Box sx={{ display: 'flex', alignItems: 'center' }}>
                  <ChatIcon color="primary" sx={{ mr: 2 }} />
                  <Box>
                    <Typography color="textSecondary" gutterBottom>
                      Conversations
                    </Typography>
                    <Typography variant="h5">{stats?.total_conversations || 0}</Typography>
                  </Box>
                </Box>
              </CardContent>
            </Card>
          </Grid>

          <Grid item xs={12} sm={6} md={3}>
            <Card>
              <CardContent>
                <Box sx={{ display: 'flex', alignItems: 'center' }}>
                  <MessageIcon color="primary" sx={{ mr: 2 }} />
                  <Box>
                    <Typography color="textSecondary" gutterBottom>
                      Total Messages
                    </Typography>
                    <Typography variant="h5">{stats?.total_messages || 0}</Typography>
                  </Box>
                </Box>
              </CardContent>
            </Card>
          </Grid>

          <Grid item xs={12} sm={6} md={3}>
            <Card>
              <CardContent>
                <Box sx={{ display: 'flex', alignItems: 'center' }}>
                  <TrendingUpIcon color="primary" sx={{ mr: 2 }} />
                  <Box>
                    <Typography color="textSecondary" gutterBottom>
                      24h Queries
                    </Typography>
                    <Typography variant="h5">{stats?.queries_24h || 0}</Typography>
                  </Box>
                </Box>
              </CardContent>
            </Card>
          </Grid>
        </Grid>

        <Grid container spacing={3}>
          <Grid item xs={12} md={6}>
            <Paper sx={{ p: 3 }}>
              <Typography variant="h6" gutterBottom>
                <SettingsIcon sx={{ mr: 1, verticalAlign: 'middle' }} />
                Principle Weights
              </Typography>
              <Box sx={{ mt: 3 }}>
                <Typography gutterBottom>
                  Divine Law: {(principleWeights.divine_law * 100).toFixed(0)}%
                </Typography>
                <Slider
                  value={principleWeights.divine_law}
                  onChange={(e, val) =>
                    setPrincipleWeights({ ...principleWeights, divine_law: val as number })
                  }
                  min={0}
                  max={1}
                  step={0.05}
                  valueLabelDisplay="auto"
                  valueLabelFormat={(val) => `${(val * 100).toFixed(0)}%`}
                />

                <Typography gutterBottom>
                  Natural Rights: {(principleWeights.natural_rights * 100).toFixed(0)}%
                </Typography>
                <Slider
                  value={principleWeights.natural_rights}
                  onChange={(e, val) =>
                    setPrincipleWeights({ ...principleWeights, natural_rights: val as number })
                  }
                  min={0}
                  max={1}
                  step={0.05}
                  valueLabelDisplay="auto"
                  valueLabelFormat={(val) => `${(val * 100).toFixed(0)}%`}
                />

                <Typography gutterBottom>
                  Economic Wisdom: {(principleWeights.economic_wisdom * 100).toFixed(0)}%
                </Typography>
                <Slider
                  value={principleWeights.economic_wisdom}
                  onChange={(e, val) =>
                    setPrincipleWeights({ ...principleWeights, economic_wisdom: val as number })
                  }
                  min={0}
                  max={1}
                  step={0.05}
                  valueLabelDisplay="auto"
                  valueLabelFormat={(val) => `${(val * 100).toFixed(0)}%`}
                />

                <Typography gutterBottom>
                  Prudential Judgment: {(principleWeights.prudential_judgment * 100).toFixed(0)}%
                </Typography>
                <Slider
                  value={principleWeights.prudential_judgment}
                  onChange={(e, val) =>
                    setPrincipleWeights({ ...principleWeights, prudential_judgment: val as number })
                  }
                  min={0}
                  max={1}
                  step={0.05}
                  valueLabelDisplay="auto"
                  valueLabelFormat={(val) => `${(val * 100).toFixed(0)}%`}
                />

                <Typography variant="body2" color="textSecondary" sx={{ mt: 2 }}>
                  Total: {(Object.values(principleWeights).reduce((a, b) => a + b, 0) * 100).toFixed(0)}%
                </Typography>

                <Button
                  variant="contained"
                  onClick={handleUpdateWeights}
                  sx={{ mt: 2 }}
                  fullWidth
                >
                  Update Weights
                </Button>
              </Box>
            </Paper>
          </Grid>

          <Grid item xs={12} md={6}>
            <Paper sx={{ p: 3 }}>
              <Typography variant="h6" gutterBottom>
                <SpeedIcon sx={{ mr: 1, verticalAlign: 'middle' }} />
                System Performance
              </Typography>
              <Box sx={{ mt: 3 }}>
                <Typography gutterBottom>
                  Average Response Time: {stats?.average_response_time.toFixed(2)}s
                </Typography>
                <Typography gutterBottom>
                  Active Users (24h): {stats?.active_users_24h}
                </Typography>
                <Button
                  variant="outlined"
                  onClick={handleClearCache}
                  sx={{ mt: 2 }}
                  fullWidth
                >
                  Clear Cache
                </Button>
              </Box>
            </Paper>
          </Grid>

          <Grid item xs={12}>
            <Paper sx={{ p: 3 }}>
              <Typography variant="h6" gutterBottom>
                User Management
              </Typography>
              <TableContainer>
                <Table>
                  <TableHead>
                    <TableRow>
                      <TableCell>ID</TableCell>
                      <TableCell>Username</TableCell>
                      <TableCell>Email</TableCell>
                      <TableCell>Admin</TableCell>
                      <TableCell>Active</TableCell>
                      <TableCell>Created</TableCell>
                    </TableRow>
                  </TableHead>
                  <TableBody>
                    {users.map((user) => (
                      <TableRow key={user.id}>
                        <TableCell>{user.id}</TableCell>
                        <TableCell>{user.username}</TableCell>
                        <TableCell>{user.email}</TableCell>
                        <TableCell>{user.is_admin ? 'Yes' : 'No'}</TableCell>
                        <TableCell>
                          <Switch
                            checked={user.is_active}
                            onChange={() => handleUserStatusToggle(user.id, user.is_active)}
                            disabled={user.is_admin}
                          />
                        </TableCell>
                        <TableCell>
                          {new Date(user.created_at).toLocaleDateString()}
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </TableContainer>
            </Paper>
          </Grid>
        </Grid>
      </Box>
    </ProtectedRoute>
  );
};

export default Admin;