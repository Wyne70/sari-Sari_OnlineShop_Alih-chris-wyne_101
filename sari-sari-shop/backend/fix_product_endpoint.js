// Run this to update server.js with proper product creation
const fs = require('fs');
const serverContent = fs.readFileSync('server.js', 'utf8');

// Find and replace the product creation endpoint
const oldEndpoint = /app\.post\('\/api\/owner\/products',.*?\/\/ ====================/s;
const newEndpoint = `
// ==================== FIXED PRODUCT CREATION ====================

app.post('/api/owner/products', authenticate, upload.array('images', 10), async (req, res) => {
  try {
    console.log('📦 Creating product...');
    console.log('User:', req.user.id, req.user.role);
    
    if (req.user.role !== 'owner') {
      return res.status(403).json({ success: false, error: 'Access denied' });
    }
    
    const { 
      name, 
      description, 
      category_id, 
      price, 
      quantity, 
      sku, 
      brand,
      status 
    } = req.body;
    
    console.log('Product data:', { name, price, quantity, sku, brand });
    
    // Validate required fields
    if (!name || name.trim() === '') {
      return res.status(400).json({ success: false, error: 'Product name is required' });
    }
    if (!price || isNaN(parseFloat(price))) {
      return res.status(400).json({ success: false, error: 'Valid price is required' });
    }
    if (!quantity || isNaN(parseInt(quantity))) {
      return res.status(400).json({ success: false, error: 'Valid quantity is required' });
    }
    
    // Get owner's store
    const storeResult = await pool.query('SELECT id FROM stores WHERE owner_id = $1', [req.user.id]);
    if (storeResult.rows.length === 0) {
      return res.status(400).json({ success: false, error: 'Store not found. Please contact support.' });
    }
    
    const storeId = storeResult.rows[0].id;
    const productId = uuidv4();
    // Create unique slug with timestamp to avoid conflicts
    const baseSlug = name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    const slug = baseSlug ? `${baseSlug}-${Date.now()}` : `product-${Date.now()}`;
    const productStatus = (status === 'true' || status === 'published') ? 'published' : 'draft';
    
    console.log('Inserting product:', { productId, storeId, name, slug, price, quantity });
    
    // Insert product
    const insertQuery = `
      INSERT INTO products (
        id, store_id, name, slug, description, category_id, 
        price, sku, brand, quantity, status, created_at, updated_at
      )
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, NOW(), NOW())
      RETURNING id
    `;
    
    const values = [
      productId, 
      storeId, 
      name.trim(), 
      slug, 
      description || '', 
      category_id && category_id !== 'null' ? category_id : null, 
      parseFloat(price), 
      sku && sku.trim() !== '' ? sku.trim() : null, 
      brand && brand.trim() !== '' ? brand.trim() : null, 
      parseInt(quantity), 
      productStatus
    ];
    
    const result = await pool.query(insertQuery, values);
    console.log('✅ Product inserted:', result.rows[0].id);
    
    // Handle images
    if (req.files && req.files.length > 0) {
      console.log(\`📸 Processing \${req.files.length} images\`);
      for (let i = 0; i < req.files.length; i++) {
        const imageUrl = \`/uploads/\${req.files[i].filename}\`;
        await pool.query(
          \`INSERT INTO product_images (id, product_id, image_url, is_primary, sort_order) 
           VALUES ($1, $2, $3, $4, $5)\`,
          [uuidv4(), productId, imageUrl, i === 0, i]
        );
      }
      console.log('✅ Images saved');
    }
    
    res.status(201).json({
      success: true,
      message: 'Product created successfully',
      data: { id: productId }
    });
    
  } catch (error) {
    console.error('❌ Product creation error:', error);
    // Check for duplicate slug error
    if (error.code === '23505') { // Unique violation
      return res.status(400).json({ 
        success: false, 
        error: 'A product with similar name already exists. Please use a different name.' 
      });
    }
    res.status(500).json({ 
      success: false, 
      error: error.message || 'Failed to create product' 
    });
  }
});

// ====================
`;

// Save the updated content (simplified approach - just append if not exists)
if (!serverContent.includes('FIXED PRODUCT CREATION')) {
  const appendContent = `

// ==================== FIXED PRODUCT CREATION (ADDED) ====================

app.post('/api/owner/products', authenticate, upload.array('images', 10), async (req, res) => {
  try {
    console.log('📦 Creating product...');
    
    if (req.user.role !== 'owner') {
      return res.status(403).json({ success: false, error: 'Access denied' });
    }
    
    const { name, description, category_id, price, quantity, sku, brand, status } = req.body;
    
    if (!name || name.trim() === '') {
      return res.status(400).json({ success: false, error: 'Product name is required' });
    }
    if (!price || isNaN(parseFloat(price))) {
      return res.status(400).json({ success: false, error: 'Valid price is required' });
    }
    if (!quantity || isNaN(parseInt(quantity))) {
      return res.status(400).json({ success: false, error: 'Valid quantity is required' });
    }
    
    const storeResult = await pool.query('SELECT id FROM stores WHERE owner_id = $1', [req.user.id]);
    if (storeResult.rows.length === 0) {
      return res.status(400).json({ success: false, error: 'Store not found' });
    }
    
    const storeId = storeResult.rows[0].id;
    const productId = uuidv4();
    const baseSlug = name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    const slug = baseSlug ? \`\${baseSlug}-\${Date.now()}\` : \`product-\${Date.now()}\`;
    const productStatus = (status === 'true' || status === 'published') ? 'published' : 'draft';
    
    await pool.query(
      \`INSERT INTO products (id, store_id, name, slug, description, category_id, price, sku, brand, quantity, status, created_at, updated_at)
       VALUES (\$1, \$2, \$3, \$4, \$5, \$6, \$7, \$8, \$9, \$10, \$11, NOW(), NOW())\`,
      [productId, storeId, name.trim(), slug, description || '', category_id || null, parseFloat(price), sku || null, brand || null, parseInt(quantity), productStatus]
    );
    
    if (req.files && req.files.length > 0) {
      for (let i = 0; i < req.files.length; i++) {
        await pool.query(
          'INSERT INTO product_images (id, product_id, image_url, is_primary, sort_order) VALUES ($1, $2, $3, $4, $5)',
          [uuidv4(), productId, \`/uploads/\${req.files[i].filename}\`, i === 0, i]
        );
      }
    }
    
    res.status(201).json({ success: true, message: 'Product created successfully', data: { id: productId } });
  } catch (error) {
    console.error('Product creation error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});
`;

  fs.appendFileSync('server.js', appendContent);
  console.log('✅ Product creation endpoint added');
}
