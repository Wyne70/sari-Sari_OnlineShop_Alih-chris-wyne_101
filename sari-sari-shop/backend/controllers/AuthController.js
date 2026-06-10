const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { query } = require('../config/database');
const { logger } = require('../utils/logger');
const { sendResponse } = require('../utils/response');
const { v4: uuidv4 } = require('uuid');

class AuthController {
    static async register(req, res, next) {
        try {
            const { email, password, first_name, last_name, middle_name, phone_number, role } = req.body;
            
            // Check if user exists
            const existingUser = await query(
                'SELECT id FROM users WHERE email = $1',
                [email]
            );
            
            if (existingUser.rows.length > 0) {
                return sendResponse(res, 409, null, 'Email already registered');
            }
            
            // Hash password
            const saltRounds = 10;
            const passwordHash = await bcrypt.hash(password, saltRounds);
            
            // Create user
            const result = await query(
                `INSERT INTO users (id, email, phone_number, password_hash, first_name, last_name, middle_name, role)
                 VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
                 RETURNING id, email, first_name, last_name, role, created_at`,
                [uuidv4(), email, phone_number, passwordHash, first_name, last_name, middle_name, role]
            );
            
            const user = result.rows[0];
            
            // Generate tokens
            const accessToken = AuthController.generateAccessToken(user.id);
            const refreshToken = AuthController.generateRefreshToken(user.id);
            
            // Store refresh token
            await query(
                'UPDATE users SET refresh_token = $1 WHERE id = $2',
                [refreshToken, user.id]
            );
            
            sendResponse(res, 201, {
                user,
                accessToken,
                refreshToken
            }, 'Registration successful');
        } catch (error) {
            logger.error('Registration error:', error);
            next(error);
        }
    }
    
    static async login(req, res, next) {
        try {
            const { email, password } = req.body;
            
            // Get user
            const result = await query(
                `SELECT id, email, password_hash, first_name, last_name, role, 
                        is_active, failed_login_attempts, locked_until
                 FROM users WHERE email = $1`,
                [email]
            );
            
            if (result.rows.length === 0) {
                return sendResponse(res, 401, null, 'Invalid credentials');
            }
            
            const user = result.rows[0];
            
            // Check if account is locked
            if (user.locked_until && new Date(user.locked_until) > new Date()) {
                return sendResponse(res, 423, null, 'Account is locked. Please try again later');
            }
            
            // Verify password
            const isValidPassword = await bcrypt.compare(password, user.password_hash);
            
            if (!isValidPassword) {
                // Increment failed attempts
                await query(
                    'UPDATE users SET failed_login_attempts = failed_login_attempts + 1 WHERE id = $1',
                    [user.id]
                );
                return sendResponse(res, 401, null, 'Invalid credentials');
            }
            
            // Reset failed attempts and update last login
            await query(
                `UPDATE users 
                 SET failed_login_attempts = 0, 
                     last_login = CURRENT_TIMESTAMP,
                     locked_until = NULL
                 WHERE id = $1`,
                [user.id]
            );
            
            // Generate tokens
            const accessToken = AuthController.generateAccessToken(user.id);
            const refreshToken = AuthController.generateRefreshToken(user.id);
            
            // Store refresh token
            await query(
                'UPDATE users SET refresh_token = $1 WHERE id = $2',
                [refreshToken, user.id]
            );
            
            sendResponse(res, 200, {
                user: {
                    id: user.id,
                    email: user.email,
                    first_name: user.first_name,
                    last_name: user.last_name,
                    role: user.role
                },
                accessToken,
                refreshToken
            }, 'Login successful');
        } catch (error) {
            logger.error('Login error:', error);
            next(error);
        }
    }
    
    static async refreshToken(req, res, next) {
        try {
            const { refreshToken } = req.body;
            
            if (!refreshToken) {
                return sendResponse(res, 401, null, 'Refresh token required');
            }
            
            // Verify refresh token
            const decoded = jwt.verify(refreshToken, process.env.JWT_REFRESH_SECRET);
            
            // Check if token exists in database
            const result = await query(
                'SELECT id FROM users WHERE id = $1 AND refresh_token = $2',
                [decoded.userId, refreshToken]
            );
            
            if (result.rows.length === 0) {
                return sendResponse(res, 401, null, 'Invalid refresh token');
            }
            
            // Generate new tokens
            const newAccessToken = AuthController.generateAccessToken(decoded.userId);
            const newRefreshToken = AuthController.generateRefreshToken(decoded.userId);
            
            // Update refresh token in database
            await query(
                'UPDATE users SET refresh_token = $1 WHERE id = $2',
                [newRefreshToken, decoded.userId]
            );
            
            sendResponse(res, 200, {
                accessToken: newAccessToken,
                refreshToken: newRefreshToken
            }, 'Token refreshed');
        } catch (error) {
            logger.error('Refresh token error:', error);
            next(error);
        }
    }
    
    static async logout(req, res, next) {
        try {
            await query(
                'UPDATE users SET refresh_token = NULL WHERE id = $1',
                [req.user.id]
            );
            
            sendResponse(res, 200, null, 'Logged out successfully');
        } catch (error) {
            logger.error('Logout error:', error);
            next(error);
        }
    }
    
    static async forgotPassword(req, res, next) {
        try {
            const { email } = req.body;
            
            const result = await query(
                'SELECT id FROM users WHERE email = $1',
                [email]
            );
            
            if (result.rows.length === 0) {
                return sendResponse(res, 404, null, 'User not found');
            }
            
            // Generate reset token
            const resetToken = jwt.sign(
                { userId: result.rows[0].id },
                process.env.JWT_SECRET,
                { expiresIn: '1h' }
            );
            
            // In production, send email here
            logger.info(`Password reset token for ${email}: ${resetToken}`);
            
            sendResponse(res, 200, null, 'Password reset email sent');
        } catch (error) {
            logger.error('Forgot password error:', error);
            next(error);
        }
    }
    
    static async resetPassword(req, res, next) {
        try {
            const { token, password } = req.body;
            
            const decoded = jwt.verify(token, process.env.JWT_SECRET);
            
            const passwordHash = await bcrypt.hash(password, 10);
            
            await query(
                'UPDATE users SET password_hash = $1 WHERE id = $2',
                [passwordHash, decoded.userId]
            );
            
            sendResponse(res, 200, null, 'Password reset successful');
        } catch (error) {
            logger.error('Reset password error:', error);
            next(error);
        }
    }
    
    static async changePassword(req, res, next) {
        try {
            const { current_password, new_password } = req.body;
            const userId = req.user.id;
            
            // Get current password hash
            const result = await query(
                'SELECT password_hash FROM users WHERE id = $1',
                [userId]
            );
            
            const isValid = await bcrypt.compare(current_password, result.rows[0].password_hash);
            
            if (!isValid) {
                return sendResponse(res, 401, null, 'Current password is incorrect');
            }
            
            const newPasswordHash = await bcrypt.hash(new_password, 10);
            
            await query(
                'UPDATE users SET password_hash = $1 WHERE id = $2',
                [newPasswordHash, userId]
            );
            
            sendResponse(res, 200, null, 'Password changed successfully');
        } catch (error) {
            logger.error('Change password error:', error);
            next(error);
        }
    }
    
    static async verifyEmail(req, res, next) {
        try {
            const { token } = req.params;
            
            const decoded = jwt.verify(token, process.env.JWT_SECRET);
            
            await query(
                'UPDATE users SET email_verified = true WHERE id = $1',
                [decoded.userId]
            );
            
            sendResponse(res, 200, null, 'Email verified successfully');
        } catch (error) {
            logger.error('Verify email error:', error);
            next(error);
        }
    }
    
    static async getCurrentUser(req, res, next) {
        try {
            const result = await query(
                `SELECT id, email, phone_number, first_name, last_name, middle_name,
                        role, avatar_url, is_active, email_verified, created_at
                 FROM users WHERE id = $1`,
                [req.user.id]
            );
            
            sendResponse(res, 200, result.rows[0], 'User retrieved successfully');
        } catch (error) {
            logger.error('Get current user error:', error);
            next(error);
        }
    }
    
    static generateAccessToken(userId) {
        return jwt.sign(
            { userId },
            process.env.JWT_SECRET,
            { expiresIn: process.env.JWT_EXPIRES_IN || '15m' }
        );
    }
    
    static generateRefreshToken(userId) {
        return jwt.sign(
            { userId },
            process.env.JWT_REFRESH_SECRET,
            { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '7d' }
        );
    }
}

module.exports = AuthController;