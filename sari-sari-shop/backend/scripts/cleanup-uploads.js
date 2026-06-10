#!/usr/bin/env node

const fs = require('fs').promises;
const path = require('path');
const uploadConfig = require('../config/upload');
const { logger } = require('../utils/logger');

async function cleanupUploads() {
    console.log('🧹 Starting upload cleanup...\n');
    
    const tempDir = path.join(uploadConfig.UPLOAD_PATH, 'temp');
    const maxAgeHours = parseInt(process.env.TEMP_FILE_CLEANUP_HOURS) || 24;
    let deletedCount = 0;
    let deletedSize = 0;
    
    async function cleanupDirectory(dir) {
        try {
            const items = await fs.readdir(dir);
            const now = Date.now();
            
            for (const item of items) {
                const itemPath = path.join(dir, item);
                const stats = await fs.stat(itemPath);
                
                if (stats.isDirectory()) {
                    await cleanupDirectory(itemPath);
                    // Try to remove empty directory
                    try {
                        const remaining = await fs.readdir(itemPath);
                        if (remaining.length === 0) {
                            await fs.rmdir(itemPath);
                            console.log(`📁 Removed empty directory: ${path.relative(process.cwd(), itemPath)}`);
                        }
                    } catch (err) {
                        // Directory not empty or error
                    }
                } else {
                    const fileAge = (now - stats.mtimeMs) / (1000 * 60 * 60);
                    if (fileAge > maxAgeHours) {
                        await fs.unlink(itemPath);
                        deletedCount++;
                        deletedSize += stats.size;
                        console.log(`🗑️  Deleted: ${path.basename(itemPath)} (${(stats.size/1024).toFixed(2)}KB, ${fileAge.toFixed(1)} hours old)`);
                    }
                }
            }
        } catch (error) {
            if (error.code !== 'ENOENT') {
                console.error(`Error cleaning ${dir}:`, error.message);
            }
        }
    }
    
    try {
        // Clean temp directory
        await cleanupDirectory(tempDir);
        
        // Clean orphaned thumbnails (optional)
        await cleanupOrphanedThumbnails();
        
        console.log('\n' + '='.repeat(50));
        console.log(`📊 Cleanup Summary:`);
        console.log(`   Files deleted: ${deletedCount}`);
        console.log(`   Space freed: ${(deletedSize/1024/1024).toFixed(2)}MB`);
        console.log(`   Age threshold: ${maxAgeHours} hours`);
        console.log('='.repeat(50));
        
        process.exit(0);
    } catch (error) {
        console.error('❌ Cleanup failed:', error.message);
        process.exit(1);
    }
}

async function cleanupOrphanedThumbnails() {
    // This would scan for thumbnails without original files
    // Implementation depends on your naming convention
    console.log('🔍 Scanning for orphaned thumbnails...');
    // Add logic here if needed
}

// Run if called directly
if (require.main === module) {
    cleanupUploads();
}

module.exports = cleanupUploads;