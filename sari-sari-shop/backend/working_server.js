const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const { v4: uuidv4 } = require('uuid');

const app = express();
const PORT = 3000;

const pool = new Pool({
  host: 'localhost',
  port: 5432,
  user: 'sari_admin',
  password: 'SariStrongPass2024!',
  database: 'sari_sari_shop',
});

app.use(cors({ origin: '*' }));
app.use(express.json());

// Test database connection
pool.connect((err) => {
  if (err) console.error('DB error:', err);
  else console.log('✅ PostgreSQL connected');
});

// ==================== AUTH ROUTES ====================

app.post('/api/auth/register', async (req, res) => {
  console.log('📝 Register request:', req.body);
  
  const { fullName, email, phoneNumber, password, role } = req.body;
  
  try {
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(400).json({ success: false, error: 'Email already registered' });
    }
    
    const hashedPassword = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    const userRole = role === 'owner' ? 'owner' : 'customer';
    
    await pool.query(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role) 
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [userId, email, hashedPassword, fullName, phoneNumber, userRole]
    );
    
    const token = jwt.sign(
      { userId, email, role: userRole },
      'secret123',
      { expiresIn: '7d' }
    );
    
    console.log('✅ User registered:', email);
    
    res.status(201).json({
      success: true,
      data: {
        token,
        user: { id: userId, email, full_name: fullName, role: userRole }
      }
    });
    
  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  
  try {
    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const user = result.rows[0];
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const token = jwt.sign(
      { userId: user.id, email: user.email, role: user.role },
      'secret123',
      { expiresIn: '7d' }
    );
    
    res.json({
      success: true,
      data: {
        token,
        user: {
          id: user.id,
          email: user.email,
          full_name: user.full_name,
          role: user.role
        }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== PRODUCT ROUTES ====================

app.get('/api/products', async (req, res) => {
  try {
    const result = await pool.query(`
      SELECT id, name, description, price, stock, created_at 
      FROM products 
      WHERE status = 'published' AND stock > 0 AND is_deleted = false 
      ORDER BY created_at DESC
    `);
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

// ==================== HEALTH ====================

app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ Server running on http://localhost:${PORT}`);
  console.log(`📌 Register: POST http://localhost:${PORT}/api/auth/register`);
  console.log(`📌 Login: POST http://localhost:${PORT}/api/auth/login`);
  console.log(`📌 Health: GET http://localhost:${PORT}/health\n`);
});
