#!/bin/bash
# Keystone AI Backend Installation Script for OpenSUSE 16
# Run as root or with sudo privileges

set -e  # Exit on any error

echo "================================================"
echo "Keystone AI Backend Installation - OpenSUSE 16"
echo "================================================"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if running as root
if [[ $EUID -eq 0 ]]; then
   log_warning "Running as root. Consider creating a dedicated user for production."
fi

# Update system
log_info "Updating system packages..."
zypper refresh
zypper update -y

# Install system dependencies
log_info "Installing system dependencies..."
zypper install -y \
    python3 \
    python3-pip \
    python3-devel \
    gcc \
    gcc-c++ \
    make \
    git \
    curl \
    wget \
    postgresql-server \
    postgresql-devel \
    redis \
    nginx \
    htop \
    tmux

# Install Python package manager
log_info "Upgrading pip..."
python3 -m pip install --upgrade pip setuptools wheel

# Create application user (if not root)
if [[ $EUID -ne 0 ]]; then
    log_info "Setting up application directories..."
    APP_USER=$(whoami)
    APP_DIR="/home/$APP_USER/keystone-ai"
else
    log_info "Creating keystone user..."
    useradd -m -s /bin/bash keystone || true
    APP_USER="keystone"
    APP_DIR="/home/keystone/keystone-ai"
fi

# Create directories
log_info "Creating application directories..."
mkdir -p $APP_DIR/{logs,data,models,backups}
mkdir -p $APP_DIR/data/{sources,vectors}
chown -R $APP_USER:$APP_USER $APP_DIR

# Setup PostgreSQL
log_info "Configuring PostgreSQL..."
systemctl enable postgresql
systemctl start postgresql

# Create database and user
sudo -u postgres psql -c "CREATE DATABASE keystone_db;" || log_warning "Database may already exist"
sudo -u postgres psql -c "CREATE USER keystone_user WITH PASSWORD 'secure_password';" || log_warning "User may already exist"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE keystone_db TO keystone_user;" || true
sudo -u postgres psql -c "ALTER DATABASE keystone_db OWNER TO keystone_user;" || true

# Setup Redis
log_info "Configuring Redis..."
systemctl enable redis@default
systemctl start redis@default

# Configure firewall
log_info "Configuring firewall..."
firewall-cmd --permanent --add-port=8000/tcp  # Backend API
firewall-cmd --permanent --add-port=80/tcp    # Nginx
firewall-cmd --permanent --add-port=443/tcp   # Nginx SSL
firewall-cmd --reload

# Install Python dependencies
log_info "Installing Python dependencies..."
cd $APP_DIR
if [[ -f "backend/requirements-opensuse.txt" ]]; then
    pip3 install -r backend/requirements-opensuse.txt
else
    log_warning "requirements-opensuse.txt not found. Install manually after cloning repository."
fi

# Setup systemd service
log_info "Creating systemd service..."
cat > /etc/systemd/system/keystone-ai.service << EOF
[Unit]
Description=Keystone AI Backend
After=network.target postgresql.service redis@default.service
Wants=postgresql.service redis@default.service

[Service]
Type=exec
User=$APP_USER
Group=$APP_USER
WorkingDirectory=$APP_DIR/backend
Environment=PATH=/usr/bin:/usr/local/bin
Environment=PYTHONPATH=$APP_DIR/backend
ExecStart=/usr/bin/python3 -m uvicorn main:app --host 0.0.0.0 --port 8000 --workers 4
ExecReload=/bin/kill -HUP \$MAINPID
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

# Security settings
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=$APP_DIR

[Install]
WantedBy=multi-user.target
EOF

# Setup Nginx reverse proxy
log_info "Configuring Nginx..."
cat > /etc/nginx/sites-available/keystone-ai << 'EOF'
server {
    listen 80;
    server_name your-domain.com;  # Change this to your actual domain

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "no-referrer-when-downgrade" always;
    add_header Content-Security-Policy "default-src 'self'" always;

    # API endpoints
    location /api/ {
        proxy_pass http://127.0.0.1:8000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;

        # CORS headers for mobile apps
        add_header Access-Control-Allow-Origin "*";
        add_header Access-Control-Allow-Methods "GET, POST, OPTIONS, PUT, DELETE";
        add_header Access-Control-Allow-Headers "DNT,User-Agent,X-Requested-With,If-Modified-Since,Cache-Control,Content-Type,Range,Authorization";

        if ($request_method = 'OPTIONS') {
            add_header Access-Control-Allow-Origin "*";
            add_header Access-Control-Allow-Methods "GET, POST, OPTIONS, PUT, DELETE";
            add_header Access-Control-Allow-Headers "DNT,User-Agent,X-Requested-With,If-Modified-Since,Cache-Control,Content-Type,Range,Authorization";
            add_header Access-Control-Max-Age 1728000;
            add_header Content-Type "text/plain; charset=utf-8";
            add_header Content-Length 0;
            return 204;
        }
    }

    # Health check endpoint
    location /health {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Block common attack vectors
    location ~ /\. {
        deny all;
    }

    location ~ \.(log|txt|conf)$ {
        deny all;
    }
}
EOF

# Enable Nginx site
mkdir -p /etc/nginx/sites-enabled
ln -sf /etc/nginx/sites-available/keystone-ai /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# Test Nginx configuration
nginx -t

# Setup log rotation
log_info "Setting up log rotation..."
cat > /etc/logrotate.d/keystone-ai << EOF
$APP_DIR/logs/*.log {
    daily
    missingok
    rotate 30
    compress
    notifempty
    copytruncate
}
EOF

# Setup backup script
log_info "Creating backup script..."
cat > $APP_DIR/backup.sh << EOF
#!/bin/bash
# Keystone AI Backup Script
BACKUP_DIR="$APP_DIR/backups"
DATE=\$(date +%Y%m%d_%H%M%S)

# Database backup
pg_dump -h localhost -U keystone_user keystone_db > \$BACKUP_DIR/db_\$DATE.sql

# Vector database backup
tar -czf \$BACKUP_DIR/vectors_\$DATE.tar.gz -C $APP_DIR/data vectors/

# Application data backup
tar -czf \$BACKUP_DIR/sources_\$DATE.tar.gz -C $APP_DIR/data sources/

# Clean old backups (keep 30 days)
find \$BACKUP_DIR -name "*.sql" -mtime +30 -delete
find \$BACKUP_DIR -name "*.tar.gz" -mtime +30 -delete

echo "Backup completed: \$DATE"
EOF

chmod +x $APP_DIR/backup.sh
chown $APP_USER:$APP_USER $APP_DIR/backup.sh

# Setup cron job for backups
log_info "Setting up automated backups..."
echo "0 2 * * * $APP_DIR/backup.sh >> $APP_DIR/logs/backup.log 2>&1" | crontab -u $APP_USER -

# Enable and start services
log_info "Enabling and starting services..."
systemctl daemon-reload
systemctl enable keystone-ai
systemctl enable nginx

# Start services
systemctl start postgresql || log_warning "PostgreSQL may already be running"
systemctl start redis@default || log_warning "Redis may already be running"
systemctl start nginx

log_success "Installation completed!"
echo ""
echo "================================================"
echo "Next Steps:"
echo "================================================"
echo "1. Clone your Keystone AI repository to: $APP_DIR"
echo "2. Copy backend/.env.example to backend/.env and configure"
echo "3. Run database migrations: cd $APP_DIR/backend && alembic upgrade head"
echo "4. Start the service: systemctl start keystone-ai"
echo "5. Check status: systemctl status keystone-ai"
echo "6. View logs: journalctl -u keystone-ai -f"
echo ""
echo "Service endpoints:"
echo "- API: http://your-server-ip/api/"
echo "- Health: http://your-server-ip/health"
echo ""
echo "Configuration files:"
echo "- Application: $APP_DIR/backend/.env"
echo "- Nginx: /etc/nginx/sites-available/keystone-ai"
echo "- Service: /etc/systemd/system/keystone-ai.service"
echo ""
echo "Important: Change default passwords and configure SSL for production!"
echo "================================================"