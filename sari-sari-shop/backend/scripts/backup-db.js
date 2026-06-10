#!/usr/bin/env node

const { exec } = require('child_process');
const fs = require('fs').promises;
const path = require('path');
const moment = require('moment');

async function backupDatabase() {
    console.log('💾 Starting database backup...\n');
    
    const backupDir = process.env.BACKUP_DIR || './backups';
    const timestamp = moment().format('YYYY-MM-DD_HH-mm-ss');
    const backupFile = path.join(backupDir, `sari_sari_backup_${timestamp}.sql`);
    
    // Ensure backup directory exists
    await fs.mkdir(backupDir, { recursive: true });
    
    const dbConfig = {
        host: process.env.DB_HOST || 'localhost',
        port: process.env.DB_PORT || 5432,
        user: process.env.DB_USER,
        database: process.env.DB_NAME,
        password: process.env.DB_PASSWORD
    };
    
    const command = `PGPASSWORD="${dbConfig.password}" pg_dump -h ${dbConfig.host} -p ${dbConfig.port} -U ${dbConfig.user} -d ${dbConfig.database} -F c -b -v -f "${backupFile}"`;
    
    console.log(`📁 Backup file: ${backupFile}`);
    console.log(`🔄 Backing up database: ${dbConfig.database}...`);
    
    exec(command, async (error, stdout, stderr) => {
        if (error) {
            console.error(`❌ Backup failed: ${error.message}`);
            process.exit(1);
        }
        
        const stats = await fs.stat(backupFile);
        const sizeMB = (stats.size / 1024 / 1024).toFixed(2);
        
        console.log(`✅ Backup completed successfully!`);
        console.log(`📊 Backup size: ${sizeMB} MB`);
        console.log(`📍 Location: ${backupFile}`);
        
        // Clean old backups
        await cleanupOldBackups(backupDir);
        
        process.exit(0);
    });
}

async function cleanupOldBackups(backupDir) {
    const retentionDays = parseInt(process.env.BACKUP_RETENTION_DAYS) || 30;
    const now = Date.now();
    let deletedCount = 0;
    
    try {
        const files = await fs.readdir(backupDir);
        
        for (const file of files) {
            if (file.endsWith('.sql')) {
                const filePath = path.join(backupDir, file);
                const stats = await fs.stat(filePath);
                const ageDays = (now - stats.mtimeMs) / (1000 * 60 * 60 * 24);
                
                if (ageDays > retentionDays) {
                    await fs.unlink(filePath);
                    deletedCount++;
                    console.log(`🗑️  Deleted old backup: ${file} (${ageDays.toFixed(0)} days old)`);
                }
            }
        }
        
        if (deletedCount > 0) {
            console.log(`\n🧹 Cleaned up ${deletedCount} old backup(s)`);
        }
    } catch (error) {
        console.error('Error cleaning old backups:', error.message);
    }
}

// Run if called directly
if (require.main === module) {
    backupDatabase();
}

module.exports = backupDatabase;