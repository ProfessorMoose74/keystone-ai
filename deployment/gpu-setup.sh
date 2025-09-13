#!/bin/bash
# Keystone AI GPU Setup Script for OpenSUSE 16
# Supports both NVIDIA and AMD GPUs for AI model acceleration

set -e

echo "================================================"
echo "Keystone AI GPU Setup - OpenSUSE 16"
echo "================================================"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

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

# Detect GPU type
detect_gpu() {
    log_info "Detecting GPU hardware..."

    NVIDIA_COUNT=$(lspci | grep -i nvidia | wc -l)
    AMD_COUNT=$(lspci | grep -i "amd\|ati" | wc -l)

    log_info "NVIDIA GPUs detected: $NVIDIA_COUNT"
    log_info "AMD GPUs detected: $AMD_COUNT"

    if [ $NVIDIA_COUNT -gt 0 ] && [ $AMD_COUNT -gt 0 ]; then
        log_info "Mixed GPU setup detected (NVIDIA + AMD)"
        echo "mixed"
    elif [ $NVIDIA_COUNT -gt 0 ]; then
        log_info "NVIDIA GPU(s) detected"
        echo "nvidia"
    elif [ $AMD_COUNT -gt 0 ]; then
        log_info "AMD GPU(s) detected"
        echo "amd"
    else
        log_warning "No supported GPUs detected"
        echo "none"
    fi
}

# Install NVIDIA drivers and CUDA
setup_nvidia() {
    log_info "Setting up NVIDIA GPU support..."

    # Add NVIDIA repository for OpenSUSE
    zypper addrepo --refresh 'https://download.nvidia.com/opensuse/leap/15.4' nvidia
    zypper --gpg-auto-import-keys refresh

    # Install NVIDIA drivers
    zypper install -y nvidia-driver-G06-kmp-default nvidia-utils-G06

    # Install CUDA toolkit
    log_info "Installing CUDA toolkit..."
    zypper install -y cuda-toolkit-12-0 cuda-drivers

    # Add CUDA to PATH
    echo 'export PATH=/usr/local/cuda/bin:$PATH' >> /etc/environment
    echo 'export LD_LIBRARY_PATH=/usr/local/cuda/lib64:$LD_LIBRARY_PATH' >> /etc/environment

    # Install cuDNN (for deep learning acceleration)
    log_info "Installing cuDNN..."
    zypper install -y libcudnn8 libcudnn8-devel

    log_success "NVIDIA setup completed"
}

# Install AMD ROCm for AMD GPUs
setup_amd() {
    log_info "Setting up AMD GPU support with ROCm..."

    # Add ROCm repository
    zypper addrepo --refresh https://download.opensuse.org/repositories/science:/HPC/openSUSE_Leap_15.4/science:HPC.repo
    zypper --gpg-auto-import-keys refresh

    # Install ROCm
    zypper install -y rocm-dev rocm-libs rocm-utils

    # Install ROCm ML libraries
    zypper install -y miopen-hip migraphx

    # Add ROCm to PATH
    echo 'export PATH=/opt/rocm/bin:$PATH' >> /etc/environment
    echo 'export LD_LIBRARY_PATH=/opt/rocm/lib:$LD_LIBRARY_PATH' >> /etc/environment

    # Add user to render group for GPU access
    usermod -a -G render $(whoami) || usermod -a -G render keystone

    log_success "AMD ROCm setup completed"
}

# Install PyTorch with GPU support
install_pytorch_gpu() {
    local gpu_type=$1
    log_info "Installing PyTorch with $gpu_type GPU support..."

    case $gpu_type in
        "nvidia")
            # Install PyTorch with CUDA support
            pip3 install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121
            pip3 install nvidia-ml-py3
            ;;
        "amd")
            # Install PyTorch with ROCm support
            pip3 install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/rocm5.6
            ;;
        "mixed")
            # Install both CUDA and ROCm versions
            log_warning "Mixed GPU setup - installing CUDA version as primary"
            pip3 install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121
            pip3 install nvidia-ml-py3
            ;;
        *)
            log_warning "No GPU support - installing CPU-only version"
            pip3 install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cpu
            ;;
    esac
}

# Create GPU-optimized requirements file
create_gpu_requirements() {
    local gpu_type=$1
    log_info "Creating GPU-optimized requirements file..."

    cat > /tmp/requirements-gpu.txt << EOF
# GPU-Accelerated ML Libraries for Keystone AI
# Generated for: $gpu_type

# Core ML frameworks (GPU-enabled)
transformers==4.36.0
accelerate==0.25.0
bitsandbytes==0.41.3

# GPU memory optimization
torch-audio==2.1.1
optimum==1.15.0

# Vector database with GPU acceleration
chromadb==0.4.18
faiss-gpu==1.7.4

# Additional GPU libraries
nvidia-ml-py3==12.535.133  # NVIDIA only
cupy-cuda12x==12.3.0       # NVIDIA only

# ROCm support (AMD only)
# torch-geometric==2.4.0    # Uncomment for AMD

# Model quantization for efficient GPU memory usage
auto-gptq==0.5.1
EOF

    pip3 install -r /tmp/requirements-gpu.txt
    log_success "GPU-optimized packages installed"
}

# Update Keystone AI configuration for GPU
update_keystone_config() {
    local gpu_type=$1
    local app_dir="/home/keystone/keystone-ai"

    log_info "Updating Keystone AI configuration for GPU..."

    # Update environment variables
    if [ -f "$app_dir/backend/.env" ]; then
        # Add GPU configuration
        echo "" >> $app_dir/backend/.env
        echo "# GPU Configuration" >> $app_dir/backend/.env
        echo "GPU_TYPE=$gpu_type" >> $app_dir/backend/.env
        echo "ENABLE_GPU_ACCELERATION=true" >> $app_dir/backend/.env
        echo "GPU_MEMORY_FRACTION=0.8" >> $app_dir/backend/.env

        case $gpu_type in
            "nvidia")
                echo "CUDA_VISIBLE_DEVICES=0" >> $app_dir/backend/.env
                echo "TORCH_CUDA_ARCH_LIST=6.0;6.1;7.0;7.5;8.0;8.6" >> $app_dir/backend/.env
                ;;
            "amd")
                echo "HIP_VISIBLE_DEVICES=0" >> $app_dir/backend/.env
                echo "ROCM_PATH=/opt/rocm" >> $app_dir/backend/.env
                ;;
            "mixed")
                echo "CUDA_VISIBLE_DEVICES=0" >> $app_dir/backend/.env
                echo "HIP_VISIBLE_DEVICES=1" >> $app_dir/backend/.env
                ;;
        esac

        log_success "Configuration updated"
    else
        log_warning "Configuration file not found. Run after Keystone AI installation."
    fi
}

# Create GPU monitoring script
create_gpu_monitor() {
    local gpu_type=$1

    log_info "Creating GPU monitoring script..."

    cat > /usr/local/bin/keystone-gpu-monitor << EOF
#!/bin/bash
# Keystone AI GPU Monitoring Script

echo "Keystone AI GPU Status"
echo "====================="

case "$gpu_type" in
    "nvidia")
        echo "NVIDIA GPU Status:"
        nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu,temperature.gpu --format=csv,noheader,nounits
        echo ""
        echo "CUDA Version:"
        nvcc --version | grep "release"
        ;;
    "amd")
        echo "AMD GPU Status:"
        rocm-smi --showuse --showtemp --showmemuse
        echo ""
        echo "ROCm Version:"
        /opt/rocm/bin/rocminfo | head -10
        ;;
    "mixed")
        echo "NVIDIA GPU Status:"
        nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv,noheader,nounits
        echo ""
        echo "AMD GPU Status:"
        rocm-smi --showuse --showtemp
        ;;
    *)
        echo "No GPU acceleration available"
        ;;
esac

echo ""
echo "PyTorch GPU Check:"
python3 -c "import torch; print(f'CUDA Available: {torch.cuda.is_available()}'); print(f'GPU Count: {torch.cuda.device_count()}'); print(f'Current Device: {torch.cuda.current_device() if torch.cuda.is_available() else \"CPU\"}')"
EOF

    chmod +x /usr/local/bin/keystone-gpu-monitor
    log_success "GPU monitoring script created at /usr/local/bin/keystone-gpu-monitor"
}

# Update systemd service for GPU
update_systemd_service() {
    local gpu_type=$1

    log_info "Updating systemd service for GPU support..."

    # Update the existing service file
    sed -i '/^Environment=/d' /etc/systemd/system/keystone-ai.service

    # Add GPU environment variables
    case $gpu_type in
        "nvidia")
            sed -i '/^ExecStart=/i Environment=CUDA_VISIBLE_DEVICES=0' /etc/systemd/system/keystone-ai.service
            sed -i '/^ExecStart=/i Environment=NVIDIA_VISIBLE_DEVICES=all' /etc/systemd/system/keystone-ai.service
            ;;
        "amd")
            sed -i '/^ExecStart=/i Environment=HIP_VISIBLE_DEVICES=0' /etc/systemd/system/keystone-ai.service
            sed -i '/^ExecStart=/i Environment=ROCM_PATH=/opt/rocm' /etc/systemd/system/keystone-ai.service
            ;;
    esac

    systemctl daemon-reload
    log_success "Systemd service updated for GPU"
}

# Main execution
main() {
    log_info "Starting GPU setup for Keystone AI..."

    GPU_TYPE=$(detect_gpu)

    case $GPU_TYPE in
        "nvidia")
            setup_nvidia
            install_pytorch_gpu "nvidia"
            ;;
        "amd")
            setup_amd
            install_pytorch_gpu "amd"
            ;;
        "mixed")
            setup_nvidia
            setup_amd
            install_pytorch_gpu "mixed"
            ;;
        *)
            log_warning "No supported GPUs found. Installing CPU-only version."
            install_pytorch_gpu "cpu"
            GPU_TYPE="cpu"
            ;;
    esac

    create_gpu_requirements "$GPU_TYPE"
    update_keystone_config "$GPU_TYPE"
    create_gpu_monitor "$GPU_TYPE"
    update_systemd_service "$GPU_TYPE"

    log_success "GPU setup completed!"
    echo ""
    echo "================================================"
    echo "GPU Setup Summary"
    echo "================================================"
    echo "GPU Type: $GPU_TYPE"
    echo ""
    echo "Next steps:"
    echo "1. Reboot the system to load new drivers: sudo reboot"
    echo "2. Test GPU access: keystone-gpu-monitor"
    echo "3. Restart Keystone AI service: sudo systemctl restart keystone-ai"
    echo ""
    echo "Performance tips:"
    echo "- Monitor GPU usage: watch -n 1 keystone-gpu-monitor"
    echo "- Adjust GPU_MEMORY_FRACTION in .env if needed"
    echo "- Use mixed precision training for better performance"
    echo "================================================"
}

# Run main function
main "$@"