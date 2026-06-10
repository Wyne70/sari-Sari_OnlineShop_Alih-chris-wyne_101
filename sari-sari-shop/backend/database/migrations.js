const fs = require('fs').promises;
const path = require('path');
const { pool } = require('../config/database');
const { logger } = require('../utils/logger');

const runMigrations = async () => {
    const client = await pool.connect();
    
    try {
        await client.query('BEGIN');
        
        // Create migrations table if not exists
        await client.query(`
            CREATE TABLE IF NOT EXISTS migrations (
                id SERIAL PRIMARY KEY,
                name VARCHAR(255) NOT NULL UNIQUE,
                executed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        `);
        
        // Get executed migrations
        const { rows: executedMigrations } = await client.query(
            'SELECT name FROM migrations ORDER BY id'
        );
        const executedNames = new Set(executedMigrations.map(m => m.name));
        
        // Read migration files
        const migrationsDir = path.join(__dirname, 'migrations');
        const files = await fs.readdir(migrationsDir);
        const migrationFiles = files
            .filter(f => f.endsWith('.sql'))
            .sort();
        
        // Run pending migrations
        for (const file of migrationFiles) {
            if (!executedNames.has(file)) {
                logger.info(`Running migration: ${file}`);
                
                const sql = await fs.readFile(path.join(migrationsDir, file), 'utf8');
                await client.query(sql);
                
                await client.query(
                    'INSERT INTO migrations (name) VALUES ($1)',
                    [file]
                );
                
                logger.info(`Migration completed: ${file}`);
            }
        }
        
        await client.query('COMMIT');
        logger.info('All migrations completed successfully');
        
    } catch (error) {
        await client.query('ROLLBACK');
        logger.error('Migration failed:', error);
        throw error;
    } finally {
        client.release();
    }
};

// Create migrations directory if it doesn't exist
const initMigrations = async () => {
    const migrationsDir = path.join(__dirname, 'migrations');
    try {
        await fs.access(migrationsDir);
    } catch {
        await fs.mkdir(migrationsDir, { recursive: true });
        logger.info('Created migrations directory');
    }
};

if (require.main === module) {
    initMigrations()
        .then(() => runMigrations())
        .then(() => process.exit(0))
        .catch((error) => {
            logger.error(error);
            process.exit(1);
        });
}

module.exports = { runMigrations, initMigrations };