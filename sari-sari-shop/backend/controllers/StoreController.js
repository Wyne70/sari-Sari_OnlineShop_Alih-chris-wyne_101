const Store = require('../models/Store');
const Product = require('../models/Product');
const Order = require('../models/Order');
const { sendResponse } = require('../utils/response');
const { getPaginationParams } = require('../utils/pagination');
const { logger } = require('../utils/logger');
const { v4: uuidv4 } = require('uuid');

class StoreController {
    static async createStore(req, res, next) {
        try {
            const storeData = {
                id: uuidv4(),
                owner_id: req.user.id,
                ...req.body
            };
            
            const store = await Store.create(storeData);
            
            sendResponse(res, 201, store, 'Store created successfully');
        } catch (error) {
            logger.error('Create store error:', error);
            next(error);
        }
    }
    
    static async getAllStores(req, res, next) {
        try {
            const { page, limit } = getPaginationParams(req.query);
            const { is_open, city, search } = req.query;
            
            const filters = { is_open, city, search };
            const stores = await Store.findAll(filters, { limit, offset: (page - 1) * limit });
            
            sendResponse(res, 200, {
                stores,
                pagination: { page, limit }
            }, 'Stores retrieved successfully');
        } catch (error) {
            logger.error('Get all stores error:', error);
            next(error);
        }
    }
    
    static async getStoreById(req, res, next) {
        try {
            const { id } = req.params;
            const store = await Store.findById(id);
            
            if (!store) {
                return sendResponse(res, 404, null, 'Store not found');
            }
            
            sendResponse(res, 200, store, 'Store retrieved successfully');
        } catch (error) {
            logger.error('Get store by ID error:', error);
            next(error);
        }
    }
    
    static async getStoreBySlug(req, res, next) {
        try {
            const { slug } = req.params;
            const store = await Store.findBySlug(slug);
            
            if (!store) {
                return sendResponse(res, 404, null, 'Store not found');
            }
            
            sendResponse(res, 200, store, 'Store retrieved successfully');
        } catch (error) {
            logger.error('Get store by slug error:', error);
            next(error);
        }
    }
    
    static async updateStore(req, res, next) {
        try {
            const { id } = req.params;
            const store = await Store.findById(id);
            
            if (!store) {
                return sendResponse(res, 404, null, 'Store not found');
            }
            
            // Check ownership
            if (store.owner_id !== req.user.id && req.user.role !== 'admin') {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const updatedStore = await Store.update(id, req.body);
            
            sendResponse(res, 200, updatedStore, 'Store updated successfully');
        } catch (error) {
            logger.error('Update store error:', error);
            next(error);
        }
    }
    
    static async deleteStore(req, res, next) {
        try {
            const { id } = req.params;
            const store = await Store.findById(id);
            
            if (!store) {
                return sendResponse(res, 404, null, 'Store not found');
            }
            
            if (store.owner_id !== req.user.id && req.user.role !== 'admin') {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            await Store.delete(id);
            
            sendResponse(res, 200, null, 'Store deleted successfully');
        } catch (error) {
            logger.error('Delete store error:', error);
            next(error);
        }
    }
    
    static async getStoreProducts(req, res, next) {
        try {
            const { id } = req.params;
            const { page, limit } = getPaginationParams(req.query);
            const { category, min_price, max_price, search } = req.query;
            
            const filters = { category, min_price, max_price, search, is_active: true };
            const products = await Product.findByStoreId(id, filters, { limit, offset: (page - 1) * limit });
            
            sendResponse(res, 200, {
                products,
                pagination: { page, limit }
            }, 'Store products retrieved successfully');
        } catch (error) {
            logger.error('Get store products error:', error);
            next(error);
        }
    }
    
    static async getStoreAnalytics(req, res, next) {
        try {
            const { id } = req.params;
            const { start_date, end_date } = req.query;
            
            const store = await Store.findById(id);
            
            if (!store || store.owner_id !== req.user.id) {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const salesAnalytics = await Order.getSalesAnalytics(id, start_date, end_date);
            const lowStock = await Product.getLowStock(id);
            const bestSelling = await Product.getBestSelling(id, 10);
            
            sendResponse(res, 200, {
                sales_analytics: salesAnalytics,
                low_stock_products: lowStock,
                best_selling_products: bestSelling,
                total_products: await Product.count({ store_id: id }),
                total_orders: (await Order.findByStore(id, {})).length
            }, 'Store analytics retrieved successfully');
        } catch (error) {
            logger.error('Get store analytics error:', error);
            next(error);
        }
    }
    
    static async toggleStoreStatus(req, res, next) {
        try {
            const { id } = req.params;
            const store = await Store.findById(id);
            
            if (!store || store.owner_id !== req.user.id) {
                return sendResponse(res, 403, null, 'Access denied');
            }
            
            const updatedStore = await Store.update(id, { is_open: !store.is_open });
            
            sendResponse(res, 200, updatedStore, `Store ${updatedStore.is_open ? 'opened' : 'closed'} successfully`);
        } catch (error) {
            logger.error('Toggle store status error:', error);
            next(error);
        }
    }
}

module.exports = StoreController;