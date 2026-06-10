const paginate = async (query, page = 1, limit = 10, countQuery = null) => {
    const offset = (page - 1) * limit;
    const data = await query(limit, offset);
    
    let total = 0;
    if (countQuery) {
        const result = await countQuery();
        total = parseInt(result.rows[0].count);
    } else {
        total = data.length;
    }
    
    const totalPages = Math.ceil(total / limit);
    
    return {
        data,
        pagination: {
            page: parseInt(page),
            limit: parseInt(limit),
            total,
            totalPages,
            hasNext: page < totalPages,
            hasPrev: page > 1
        }
    };
};

const getPaginationParams = (query) => {
    const page = parseInt(query.page) || 1;
    const limit = parseInt(query.limit) || 10;
    const sortBy = query.sortBy || 'created_at';
    const sortOrder = query.sortOrder === 'asc' ? 'ASC' : 'DESC';
    
    return { page, limit, sortBy, sortOrder };
};

module.exports = { paginate, getPaginationParams };