#!/bin/bash
echo "Creating Smart Notes application files..."

# Create all necessary directories
mkdir -p server/src/{config,controllers,middleware,models,routes,services}
mkdir -p server/migrations
mkdir -p client/src/{components,contexts,pages,services}

echo "Directories created. Files will be created next..."
echo "Setup script ready. Run: bash create_files.sh"
