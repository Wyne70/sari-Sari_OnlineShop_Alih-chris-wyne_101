const crypto = require('crypto');
const { v4: uuidv4 } = require('uuid');

const generateOrderNumber = () => {
    const timestamp = Date.now().toString(36);
    const random = Math.random().toString(36).substring(2, 8);
    return `ORD-${timestamp}-${random}`.toUpperCase();
};

const generateSlug = (text) => {
    return text
        .toString()
        .toLowerCase()
        .trim()
        .replace(/\s+/g, '-')
        .replace(/[^\w\-]+/g, '')
        .replace(/\-\-+/g, '-')
        .replace(/^-+/, '')
        .replace(/-+$/, '');
};

const calculateDiscount = (price, discountPercent) => {
    const discount = (price * discountPercent) / 100;
    return price - discount;
};

const formatCurrency = (amount) => {
    return new Intl.NumberFormat('en-PH', {
        style: 'currency',
        currency: 'PHP'
    }).format(amount);
};

const sanitizeHTML = (text) => {
    const xss = require('xss');
    return xss(text);
};

module.exports = {
    generateOrderNumber,
    generateSlug,
    calculateDiscount,
    formatCurrency,
    sanitizeHTML
};