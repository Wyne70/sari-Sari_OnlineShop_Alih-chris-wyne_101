const { pool } = require('../config/database');
const { logger } = require('../utils/logger');

const connectDB = async () => {
    try {
        const client = await pool.connect();
        const result = await client.query('SELECT NOW()');
        client.release();
        
        logger.info(`Database connected at ${result.rows[0].now}`);
        return true;
    } catch (error) {
        logger.error('Database connection failed:', error);
        throw error;
    }
};

const disconnectDB = async () => {
    try {
        await pool.end();
        logger.info('Database disconnected');
    } catch (error) {
        logger.error('Error disconnecting database:', error);
        throw error;
    }
};

module.exports = {
    connectDB,
    disconnectDB,
    query: (text, params) => pool.query(text, params)
};