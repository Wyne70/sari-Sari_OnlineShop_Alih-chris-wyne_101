#!/usr/bin/env node

const fs = require('fs').promises;
const path = require('path');
const uploadConfig = require('../config/upload');

async function createUploadDirectories() {
    console.log('📁 Creating upload directories...\n');
    
    const directories = [
        uploadConfig.UPLOAD_PATH,
        path.join(uploadConfig.UPLOAD_PATH, 'products'),
        path.join(uploadConfig.UPLOAD_PATH, 'receipts'),
        path.join(uploadConfig.UPLOAD_PATH, 'avatars'),
        path.join(uploadConfig.UPLOAD_PATH, 'temp'),
        path.join(uploadConfig.UPLOAD_PATH, 'others'),
        path.join(uploadConfig.UPLOAD_PATH, 'watermark')
    ];
    
    for (const dir of directories) {
        try {
            await fs.mkdir(dir, { recursive: true });
            console.log(`✅ Created: ${dir}`);
            
            // Create .gitkeep file to preserve empty directories
            const gitkeepPath = path.join(dir, '.gitkeep');
            try {
                await fs.access(gitkeepPath);
            } catch {
                await fs.writeFile(gitkeepPath, '# This directory is preserved by git\n');
            }
        } catch (error) {
            if (error.code !== 'EEXIST') {
                console.error(`❌ Failed to create ${dir}:`, error.message);
            }
        }
    }
    
    // Set permissions (Unix-like systems only)
    if (process.platform !== 'win32') {
        try {
            await fs.chmod(uploadConfig.UPLOAD_PATH, 0o755);
            console.log(`🔒 Set permissions for ${uploadConfig.UPLOAD_PATH}`);
        } catch (error) {
            console.warn(`⚠️  Could not set permissions:`, error.message);
        }
    }
    
    console.log('\n✅ All upload directories created successfully!');
    console.log(`📂 Base upload path: ${uploadConfig.UPLOAD_PATH}`);
}

// Run if called directly
if (require.main === module) {
    createUploadDirectories().catch(console.error);
}

module.exports = createUploadDirectories;