const User = require('../models/User');
const Store = require('../models/Store');
const Order = require('../models/Order');
const { sendResponse } = require('../utils/response');
const { getPaginationParams } = require('../utils/pagination');
const { logger } = require('../utils/logger');

class UserController {
    static async getAllUsers(req, res, next) {
        try {
            const { page, limit, sortBy, sortOrder } = getPaginationParams(req.query);
            const { role, is_active, search } = req.query;
            
            const filters = { role, is_active, search };
            const pagination = { limit, offset: (page - 1) * limit, sortBy, sortOrder };
            
            const users = await User.findAll(filters, pagination);
            const total = await User.count(filters);
            
            sendResponse(res, 200, {
                users,
                pagination: {
                    page,
                    limit,
                    total,
                    totalPages: Math.ceil(total / limit)
                }
            }, 'Users retrieved successfully');
        } catch (error) {
            logger.error('Get all users error:', error);
            next(error);
        }
    }
    
    static async getUserById(req, res, next) {
        try {
            const { id } = req.params;
            const user = await User.findById(id);
            
            if (!user) {
                return sendResponse(res, 404, null, 'User not found');
            }
            
            sendResponse(res, 200, user, 'User retrieved successfully');
        } catch (error) {
            logger.error('Get user by ID error:', error);
            next(error);
        }
    }
    
    static async updateUser(req, res, next) {
        try {
            const { id } = req.params;
            const updateData = req.body;
            
            // Users can only update their own profile unless admin
            if (req.user.id !== id && req.user.role !== 'admin') {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            // Remove sensitive fields from update
            delete updateData.password_hash;
            delete updateData.refresh_token;
            delete updateData.role; // Role changes only via admin
            
            const updatedUser = await User.update(id, updateData);
            
            if (!updatedUser) {
                return sendResponse(res, 404, null, 'User not found');
            }
            
            sendResponse(res, 200, updatedUser, 'User updated successfully');
        } catch (error) {
            logger.error('Update user error:', error);
            next(error);
        }
    }
    
    static async deleteUser(req, res, next) {
        try {
            const { id } = req.params;
            
            const deleted = await User.delete(id);
            
            if (!deleted) {
                return sendResponse(res, 404, null, 'User not found');
            }
            
            sendResponse(res, 200, null, 'User deleted successfully');
        } catch (error) {
            logger.error('Delete user error:', error);
            next(error);
        }
    }
    
    static async getUserStores(req, res, next) {
        try {
            const { id } = req.params;
            const stores = await Store.findByOwnerId(id);
            
            sendResponse(res, 200, stores, 'Stores retrieved successfully');
        } catch (error) {
            logger.error('Get user stores error:', error);
            next(error);
        }
    }
    
    static async getUserOrders(req, res, next) {
        try {
            const { id } = req.params;
            const { page, limit } = getPaginationParams(req.query);
            
            // Users can only view their own orders unless admin
            if (req.user.id !== id && req.user.role !== 'admin') {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const orders = await Order.findByUser(id, {}, { limit, offset: (page - 1) * limit });
            
            sendResponse(res, 200, {
                orders,
                pagination: { page, limit }
            }, 'Orders retrieved successfully');
        } catch (error) {
            logger.error('Get user orders error:', error);
            next(error);
        }
    }
}

module.exports = UserController;