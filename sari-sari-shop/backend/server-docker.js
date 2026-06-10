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

pool.connect((err) => {
  if (err) {
    console.error('❌ DB Error:', err.message);
  } else {
    console.log('✅ Connected to PostgreSQL');
  }
});

app.use(cors({ origin: '*' }));
app.use(express.json());

// REGISTER - Saves to PostgreSQL
app.post('/api/v1/auth/register', async (req, res) => {
  console.log('📝 Registering:', req.body.email);
  const { email, password, first_name, last_name, role, phone_number } = req.body;
  
  try {
    // Check if user exists
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(400).json({ success: false, error: 'Email already exists' });
    }
    
    // Hash password
    const hash = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    const userRole = role || 'buyer';
    
    // Insert user into database
    await pool.query(
      `INSERT INTO users (id, email, password_hash, first_name, last_name, role, phone_number)
       VALUES ($1, $2, $3, $4, $5, $6, $7)`,
      [userId, email, hash, first_name, last_name, userRole, phone_number || null]
    );
    
    // Generate JWT token
    const token = jwt.sign({ userId, email, role: userRole }, 'secret123', { expiresIn: '7d' });
    
    console.log('✅ User saved to database:', email);
    
    res.json({
      success: true,
      data: {
        user: { id: userId, email, first_name, last_name, role: userRole },
        token
      },
      message: 'Registration successful! Please login.'
    });
  } catch (error) {
    console.error('Register error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// LOGIN - Checks database and redirects based on role
app.post('/api/v1/auth/login', async (req, res) => {
  console.log('🔐 Login attempt:', req.body.email);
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
    
    const token = jwt.sign({ userId: user.id, email: user.email, role: user.role }, 'secret123', { expiresIn: '7d' });
    
    console.log('✅ User logged in:', email, 'Role:', user.role);
    
    res.json({
      success: true,
      data: {
        user: { id: user.id, email, first_name: user.first_name, last_name: user.last_name, role: user.role },
        token
      },
      message: 'Login successful'
    });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/v1/auth/me', async (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ success: false });
  
  try {
    const decoded = jwt.verify(token, 'secret123');
    const result = await pool.query('SELECT id, email, first_name, last_name, role FROM users WHERE id = $1', [decoded.userId]);
    res.json({ success: true, data: result.rows[0] });
  } catch {
    res.status(401).json({ success: false });
  }
});

app.get('/api/v1/products', async (req, res) => {
  const result = await pool.query('SELECT * FROM products');
  res.json({ success: true, data: result.rows });
});

app.get('/api/v1/orders', (req, res) => {
  res.json({ success: true, data: [] });
});

app.get('/api/v1/stores', (req, res) => {
  res.json({ success: true, data: [] });
});

app.get('/health', (req, res) => {
  res.json({ status: 'healthy' });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log('\n========================================');
  console.log('SARI-SARI SHOP API (PostgreSQL)');
  console.log('========================================');
  console.log(`Server: http://localhost:${PORT}`);
  console.log('PostgreSQL: Connected');
  console.log('========================================\n');
});
