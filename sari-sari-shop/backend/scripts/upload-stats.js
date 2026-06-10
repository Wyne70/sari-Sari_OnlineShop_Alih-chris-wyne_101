#!/usr/bin/env node

const fs = require('fs').promises;
const path = require('path');
const uploadConfig = require('../config/upload');
const imageProcessor = require('../utils/imageProcessor');

async function getUploadStats() {
    console.log('📊 Upload Statistics\n');
    console.log('='.repeat(60));
    
    const uploadPath = uploadConfig.UPLOAD_PATH;
    let stats = {
        totalFiles: 0,
        totalSize: 0,
        byType: {},
        byExtension: {},
        largestFiles: [],
        oldestFiles: [],
        newestFiles: []
    };
    
    async function scanDirectory(dir, type = 'other') {
        try {
            const items = await fs.readdir(dir);
            
            for (const item of items) {
                const itemPath = path.join(dir, item);
                const stat = await fs.stat(itemPath);
                
                if (stat.isDirectory()) {
                    const subType = path.basename(dir);
                    await scanDirectory(itemPath, subType);
                } else {
                    stats.totalFiles++;
                    stats.totalSize += stat.size;
                    
                    // Track by type
                    const fileType = type;
                    stats.byType[fileType] = (stats.byType[fileType] || 0) + 1;
                    
                    // Track by extension
                    const ext = path.extname(item).toLowerCase();
                    stats.byExtension[ext] = (stats.byExtension[ext] || 0) + 1;
                    
                    // Track largest files
                    stats.largestFiles.push({
                        name: item,
                        path: path.relative(uploadPath, itemPath),
                        size: stat.size,
                        sizeKB: (stat.size / 1024).toFixed(2),
                        type: fileType
                    });
                    
                    // Track dates
                    stats.oldestFiles.push({
                        name: item,
                        path: path.relative(uploadPath, itemPath),
                        created: stat.birthtime,
                        modified: stat.mtime
                    });
                }
            }
        } catch (error) {
            if (error.code !== 'ENOENT') {
                console.error(`Error scanning ${dir}:`, error.message);
            }
        }
    }
    
    try {
        await scanDirectory(uploadPath);
        
        // Sort and limit lists
        stats.largestFiles.sort((a, b) => b.size - a.size);
        stats.largestFiles = stats.largestFiles.slice(0, 10);
        
        stats.oldestFiles.sort((a, b) => a.created - b.created);
        stats.oldestFiles = stats.oldestFiles.slice(0, 10);
        
        // Display statistics
        console.log(`\n📁 Upload Directory: ${uploadPath}`);
        console.log(`📄 Total Files: ${stats.totalFiles.toLocaleString()}`);
        console.log(`💾 Total Size: ${(stats.totalSize / 1024 / 1024).toFixed(2)} MB`);
        console.log(`📊 Average File Size: ${(stats.totalSize / stats.totalFiles / 1024).toFixed(2)} KB`);
        
        console.log(`\n📂 Files by Type:`);
        for (const [type, count] of Object.entries(stats.byType)) {
            const percentage = ((count / stats.totalFiles) * 100).toFixed(1);
            console.log(`   ${type.padEnd(15)}: ${count.toString().padStart(6)} files (${percentage}%)`);
        }
        
        console.log(`\n🔤 Files by Extension:`);
        for (const [ext, count] of Object.entries(stats.byExtension)) {
            const percentage = ((count / stats.totalFiles) * 100).toFixed(1);
            console.log(`   ${ext.padEnd(10)}: ${count.toString().padStart(6)} files (${percentage}%)`);
        }
        
        console.log(`\n🏆 Top 10 Largest Files:`);
        stats.largestFiles.forEach((file, index) => {
            console.log(`   ${(index + 1).toString().padStart(2)}. ${file.name.padEnd(40)} ${file.sizeKB.padStart(10)} KB (${file.type})`);
        });
        
        console.log(`\n📅 Oldest Files (by creation date):`);
        stats.oldestFiles.forEach((file, index) => {
            const date = file.created.toISOString().split('T')[0];
            console.log(`   ${(index + 1).toString().padStart(2)}. ${file.name.padEnd(40)} ${date} (${file.type})`);
        });
        
        // Storage health check
        console.log(`\n💡 Storage Health:`);
        const totalSizeMB = stats.totalSize / 1024 / 1024;
        if (totalSizeMB > 1000) {
            console.log(`   ⚠️  Storage usage is high (${totalSizeMB.toFixed(0)}MB). Consider cleaning up old files.`);
        } else if (totalSizeMB > 500) {
            console.log(`   ℹ️  Storage usage is moderate (${totalSizeMB.toFixed(0)}MB).`);
        } else {
            console.log(`   ✅ Storage usage is healthy (${totalSizeMB.toFixed(0)}MB).`);
        }
        
        console.log('\n' + '='.repeat(60));
        
        process.exit(0);
    } catch (error) {
        console.error('❌ Error getting stats:', error.message);
        process.exit(1);
    }
}

// Run if called directly
if (require.main === module) {
    getUploadStats();
}

module.exports = getUploadStats;