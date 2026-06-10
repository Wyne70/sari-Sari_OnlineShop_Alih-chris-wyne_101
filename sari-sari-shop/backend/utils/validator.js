const { body, param, query } = require('express-validator');

const validateEmail = (field = 'email') => {
    return body(field)
        .isEmail()
        .withMessage('Please provide a valid email address')
        .normalizeEmail();
};

const validatePassword = (field = 'password') => {
    return body(field)
        .isLength({ min: 8 })
        .withMessage('Password must be at least 8 characters long')
        .matches(/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/)
        .withMessage('Password must contain at least one uppercase letter, one lowercase letter, and one number');
};

const validateUUID = (field = 'id') => {
    return param(field)
        .isUUID()
        .withMessage('Invalid ID format');
};

const validatePhoneNumber = (field = 'phone_number') => {
    return body(field)
        .optional()
        .matches(/^(\+?\d{1,3}[- ]?)?\d{10}$/)
        .withMessage('Please provide a valid phone number');
};

module.exports = {
    validateEmail,
    validatePassword,
    validateUUID,
    validatePhoneNumber
};