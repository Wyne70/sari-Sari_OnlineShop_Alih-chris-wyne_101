-- =============================================
-- SEED DATA FOR DEVELOPMENT
-- =============================================

-- Insert Admin User
INSERT INTO users (id, email, phone_number, password_hash, first_name, last_name, role, email_verified, is_active)
VALUES (
    'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11',
    'admin@sarishop.com',
    '09171234567',
    '$2a$10$YourHashedPasswordHere', -- Replace with actual hash (password: Admin123!)
    'System',
    'Administrator',
    'admin',
    true,
    true
);

-- Insert Store Owner
INSERT INTO users (id, email, phone_number, password_hash, first_name, last_name, role, email_verified, is_active)
VALUES (
    'b0eebc99-9c0b-4ef8-bb6d-6bb9bd380a22',
    'owner@sarishop.com',
    '09171234568',
    '$2a$10$YourHashedPasswordHere', -- Replace with actual hash (password: Owner123!)
    'Maria',
    'Santos',
    'owner',
    true,
    true
);

-- Insert Buyer
INSERT INTO users (id, email, phone_number, password_hash, first_name, last_name, role, email_verified, is_active)
VALUES (
    'c0eebc99-9c0b-4ef8-bb6d-6bb9bd380a33',
    'buyer@sarishop.com',
    '09171234569',
    '$2a$10$YourHashedPasswordHere', -- Replace with actual hash (password: Buyer123!)
    'Juan',
    'Dela Cruz',
    'buyer',
    true,
    true
);

-- Insert Store
INSERT INTO stores (id, owner_id, store_name, store_slug, description, address, barangay, city, province, is_open, is_verified)
VALUES (
    'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a44',
    'b0eebc99-9c0b-4ef8-bb6d-6bb9bd380a22',
    'SariSari Mega Store',
    'sarisari-mega-store',
    'Your one-stop shop for all your daily needs!',
    '123 Main Street',
    'Barangay Central',
    'Manila',
    'Metro Manila',
    true,
    true
);

-- Insert Sample Products
INSERT INTO products (id, store_id, name, slug, description, category, price, original_price, quantity, unit, is_active)
VALUES
    (uuid_generate_v4(), 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a44', 'Instant Noodles', 'instant-noodles', 'Delicious instant noodles', 'Groceries', 15.00, 18.00, 500, 'piece', true),
    (uuid_generate_v4(), 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a44', 'Canned Sardines', 'canned-sardines', 'Premium canned sardines', 'Canned Goods', 25.00, 30.00, 300, 'piece', true),
    (uuid_generate_v4(), 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a44', 'Rice 5kg', 'rice-5kg', 'Premium well-milled rice', 'Rice', 250.00, 280.00, 100, 'bag', true),
    (uuid_generate_v4(), 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a44', 'Bottled Water', 'bottled-water', 'Purified drinking water', 'Beverages', 12.00, 15.00, 1000, 'bottle', true),
    (uuid_generate_v4(), 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a44', 'Potato Chips', 'potato-chips', 'Crunchy potato chips', 'Snacks', 18.00, 20.00, 400, 'piece', true);

-- Note: Passwords need to be hashed using bcrypt
-- For development, use these values and update with actual hashes:
-- Admin123! -> $2a$10$rN5PZs.TFU7NLXHxHjyK.OxKBcE/EZk7MhNhYl2BvNm7CseX4C3fK
-- Owner123! -> $2a$10$rN5PZs.TFU7NLXHxHjyK.OxKBcE/EZk7MhNhYl2BvNm7CseX4C3fK
-- Buyer123! -> $2a$10$rN5PZs.TFU7NLXHxHjyK.OxKBcE/EZk7MhNhYl2BvNm7CseX4C3fK