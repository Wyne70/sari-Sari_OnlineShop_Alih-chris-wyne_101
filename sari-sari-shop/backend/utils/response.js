const sendResponse = (res, statusCode, data = null, message = '') => {
    const response = {
        success: statusCode >= 200 && statusCode < 300,
        message,
        data,
        timestamp: new Date().toISOString()
    };
    
    if (!response.success && !message) {
        response.message = 'Operation failed';
    }
    
    res.status(statusCode).json(response);
};

const sendError = (res, statusCode, error, details = null) => {
    const response = {
        success: false,
        error: error.message || error,
        details,
        timestamp: new Date().toISOString()
    };
    
    if (process.env.NODE_ENV === 'development' && error.stack) {
        response.stack = error.stack;
    }
    
    res.status(statusCode).json(response);
};

module.exports = { sendResponse, sendError };