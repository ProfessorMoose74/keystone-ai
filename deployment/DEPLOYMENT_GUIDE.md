# Keystone AI Deployment Guide - OpenSUSE 16 Server

This guide covers deploying Keystone AI on OpenSUSE 16 server with GPU acceleration support for both NVIDIA and AMD GPUs.

## 📋 Prerequisites

### Hardware Requirements
- **CPU**: 4+ cores (8+ recommended)
- **RAM**: 16GB minimum (32GB+ recommended for local AI models)
- **Storage**: 100GB+ SSD space
- **GPU**: NVIDIA RTX series or AMD RDNA2+ (optional but recommended)
- **Network**: Stable internet connection for external AI APIs

### Software Requirements
- OpenSUSE Leap 16.0 (fresh installation recommended)
- Root or sudo access
- Basic familiarity with Linux command line

## 🚀 Quick Installation

### 1. Basic Backend Setup

```bash
# Download and run the installation script
curl -sSL https://raw.githubusercontent.com/your-org/keystone-ai/main/deployment/opensuse-install.sh | sudo bash

# Or clone and run locally
git clone https://github.com/your-org/keystone-ai.git
cd keystone-ai
sudo chmod +x deployment/opensuse-install.sh
sudo ./deployment/opensuse-install.sh
```

### 2. GPU Acceleration Setup (Optional but Recommended)

```bash
# Run GPU setup script
sudo chmod +x deployment/gpu-setup.sh
sudo ./deployment/gpu-setup.sh
```

### 3. Clone and Configure Application

```bash
# Switch to keystone user (if created by installer)
sudo su - keystone

# Clone the repository
git clone https://github.com/your-org/keystone-ai.git
cd keystone-ai

# Copy and configure environment
cp backend/.env.example backend/.env
nano backend/.env  # Edit configuration
```

### 4. Database Setup

```bash
# Initialize database
cd backend
pip3 install alembic
alembic upgrade head

# Optionally, create an admin user
python3 -c "
from sqlalchemy.ext.asyncio import create_async_engine, AsyncSession
from sqlalchemy.orm import sessionmaker
from core.database import User
from passlib.context import CryptContext
import asyncio

async def create_admin():
    engine = create_async_engine('postgresql+asyncpg://keystone_user:secure_password@localhost/keystone_db')
    async_session = sessionmaker(engine, class_=AsyncSession)

    async with async_session() as session:
        pwd_context = CryptContext(schemes=['bcrypt'], deprecated='auto')
        admin = User(
            email='admin@keystoneai.com',
            username='admin',
            hashed_password=pwd_context.hash('change_this_password'),
            is_admin=True
        )
        session.add(admin)
        await session.commit()
        print('Admin user created: admin@keystoneai.com / change_this_password')

asyncio.run(create_admin())
"
```

### 5. Start Services

```bash
# Start and enable Keystone AI
sudo systemctl start keystone-ai
sudo systemctl enable keystone-ai

# Check status
sudo systemctl status keystone-ai

# View logs
sudo journalctl -u keystone-ai -f
```

## ⚙️ Configuration

### Environment Variables (.env)

Key configuration options in `backend/.env`:

```bash
# Database
DATABASE_URL=postgresql://keystone_user:your_password@localhost:5432/keystone_db

# AI Services (get API keys from providers)
OPENAI_API_KEY=sk-your-openai-key-here
ANTHROPIC_API_KEY=your-anthropic-key-here

# Security (generate strong keys)
SECRET_KEY=your-super-secret-key-256-bit
JWT_SECRET=your-jwt-secret-key-256-bit

# GPU Configuration (auto-detected by gpu-setup.sh)
GPU_TYPE=nvidia  # or 'amd', 'mixed', 'cpu'
ENABLE_GPU_ACCELERATION=true
GPU_MEMORY_FRACTION=0.8

# CORS for mobile apps
ALLOWED_ORIGINS=https://your-domain.com,https://app.keystoneai.com
```

### Nginx Configuration

Edit `/etc/nginx/sites-available/keystone-ai`:

```nginx
server {
    listen 80;
    server_name your-domain.com;  # Change this

    # SSL redirect (add after setting up SSL)
    # return 301 https://$server_name$request_uri;
}

# Add SSL configuration for production
server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /etc/ssl/certs/keystone.crt;
    ssl_private_key /etc/ssl/private/keystone.key;

    # Modern SSL configuration
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-RSA-AES256-GCM-SHA512:DHE-RSA-AES256-GCM-SHA512;
    ssl_prefer_server_ciphers off;

    # API endpoints
    location /api/ {
        proxy_pass http://127.0.0.1:8000;
        # ... rest of configuration
    }
}
```

## 🔧 GPU Configuration

### NVIDIA GPUs

The installer automatically configures:
- NVIDIA drivers (G06 series)
- CUDA Toolkit 12.0
- cuDNN for deep learning
- PyTorch with CUDA support

Verify NVIDIA setup:
```bash
nvidia-smi
keystone-gpu-monitor
```

### AMD GPUs

The installer automatically configures:
- ROCm platform
- HIP runtime
- PyTorch with ROCm support
- MIOpen for deep learning

Verify AMD setup:
```bash
rocm-smi
keystone-gpu-monitor
```

### Mixed GPU Systems

For systems with both NVIDIA and AMD GPUs:
- NVIDIA GPU used for primary AI inference
- AMD GPU available for parallel processing
- Environment variables configure both systems

## 📱 Mobile App Integration

### iOS App Connection

Configure iOS app to connect to your server:

```swift
// In iOS app configuration
let baseURL = "https://your-domain.com/api"
let apiClient = APIClient(baseURL: baseURL)
```

### Android App Connection

Configure Android app:

```kotlin
// In Android app configuration
const val BASE_URL = "https://your-domain.com/api/"
```

## 📊 Monitoring

### System Monitoring

```bash
# Check all services
sudo systemctl status keystone-ai postgresql redis@default nginx

# Monitor GPU usage
watch -n 1 keystone-gpu-monitor

# Monitor system resources
htop

# Check application logs
sudo journalctl -u keystone-ai -f

# Monitor database
sudo -u postgres psql keystone_db -c "SELECT count(*) FROM messages;"
```

### Performance Monitoring

```bash
# API health check
curl https://your-domain.com/health

# Check model status
curl https://your-domain.com/api/model-status

# Database performance
sudo -u postgres psql keystone_db -c "SELECT schemaname,tablename,attname,avg_width,n_distinct,correlation FROM pg_stats WHERE tablename='messages';"
```

## 🔒 Security

### SSL Setup

```bash
# Using Let's Encrypt (recommended)
sudo zypper install certbot python3-certbot-nginx
sudo certbot --nginx -d your-domain.com

# Or use self-signed for testing
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/keystone.key \
    -out /etc/ssl/certs/keystone.crt
```

### Firewall Configuration

```bash
# Allow only necessary ports
sudo firewall-cmd --permanent --remove-service=ssh  # If using key-based auth
sudo firewall-cmd --permanent --add-port=22/tcp     # SSH
sudo firewall-cmd --permanent --add-port=80/tcp     # HTTP
sudo firewall-cmd --permanent --add-port=443/tcp    # HTTPS
sudo firewall-cmd --reload

# Deny direct backend access
sudo firewall-cmd --permanent --remove-port=8000/tcp
```

### Database Security

```bash
# Secure PostgreSQL
sudo -u postgres psql -c "ALTER USER keystone_user WITH PASSWORD 'new_secure_password';"

# Update connection string in .env
# DATABASE_URL=postgresql://keystone_user:new_secure_password@localhost:5432/keystone_db
```

## 📈 Performance Optimization

### Database Optimization

```sql
-- Connect to database and optimize
sudo -u postgres psql keystone_db

-- Create indexes for common queries
CREATE INDEX idx_messages_conversation_id ON messages(conversation_id);
CREATE INDEX idx_messages_created_at ON messages(created_at);
CREATE INDEX idx_conversations_user_id ON conversations(user_id);
CREATE INDEX idx_sources_category ON sources(category);

-- Update statistics
ANALYZE;
```

### GPU Memory Optimization

Edit `.env` to optimize GPU memory usage:

```bash
# For systems with limited GPU memory
GPU_MEMORY_FRACTION=0.6

# For high-memory GPUs
GPU_MEMORY_FRACTION=0.9

# Enable model quantization
ENABLE_MODEL_QUANTIZATION=true
```

## 🔄 Backup & Maintenance

### Automated Backups

Backups are automatically configured to run daily at 2 AM:

```bash
# Check backup status
sudo crontab -u keystone -l

# Manual backup
sudo -u keystone /home/keystone/keystone-ai/backup.sh

# Restore from backup
# Database restore
sudo -u postgres psql keystone_db < /home/keystone/keystone-ai/backups/db_YYYYMMDD_HHMMSS.sql

# Vector database restore
tar -xzf /home/keystone/keystone-ai/backups/vectors_YYYYMMDD_HHMMSS.tar.gz -C /home/keystone/keystone-ai/data/
```

### Updates

```bash
# Update system packages
sudo zypper update

# Update Python packages
pip3 install --upgrade -r backend/requirements-opensuse.txt

# Restart services
sudo systemctl restart keystone-ai
```

## 🔍 Troubleshooting

### Common Issues

**Service won't start:**
```bash
# Check logs
sudo journalctl -u keystone-ai -n 50

# Check configuration
sudo systemctl status keystone-ai

# Test manual start
cd /home/keystone/keystone-ai/backend
python3 -m uvicorn main:app --host 0.0.0.0 --port 8000
```

**GPU not detected:**
```bash
# Check GPU status
lspci | grep -i vga
keystone-gpu-monitor

# Reinstall GPU drivers
sudo ./deployment/gpu-setup.sh
```

**Database connection issues:**
```bash
# Check PostgreSQL status
sudo systemctl status postgresql

# Test connection
sudo -u postgres psql keystone_db -c "SELECT 1;"

# Check connection string in .env
```

**High memory usage:**
```bash
# Monitor memory
free -h
htop

# Reduce GPU memory fraction in .env
GPU_MEMORY_FRACTION=0.5

# Restart service
sudo systemctl restart keystone-ai
```

## 📞 Support

### Log Files
- Application: `sudo journalctl -u keystone-ai`
- Nginx: `/var/log/nginx/error.log`
- PostgreSQL: `/var/log/postgresql/`
- System: `/var/log/messages`

### Performance Metrics
- GPU monitoring: `keystone-gpu-monitor`
- API health: `curl https://your-domain.com/health`
- Database stats: `sudo -u postgres psql keystone_db -c "\dt+"`

For additional support, check the project documentation or submit issues to the GitHub repository.

## 📋 Production Checklist

- [ ] OpenSUSE 16 system updated
- [ ] GPU drivers installed and tested
- [ ] Database secured with strong passwords
- [ ] SSL certificates configured
- [ ] Firewall properly configured
- [ ] Backup system tested
- [ ] Monitoring configured
- [ ] API keys configured
- [ ] Mobile apps tested against server
- [ ] Performance benchmarked
- [ ] Documentation updated for your environment