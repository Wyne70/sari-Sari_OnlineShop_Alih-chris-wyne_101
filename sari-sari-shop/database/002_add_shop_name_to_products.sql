-- =====================================================
-- MIGRATION: Add shop_name to products table
-- Version: 002
-- Description: Adds shop_name column to products table
--              and updates existing products with shop name from profile
-- =====================================================

-- Step 1: Add shop_name column to products table
ALTER TABLE products ADD COLUMN shop_name TEXT;

-- Step 2: Create index for faster shop_name queries
CREATE INDEX IF NOT EXISTS idx_products_shop_name ON products(shop_name);

-- Step 3: Update existing products with shop name from profile table
UPDATE products 
SET shop_name = (
    SELECT value 
    FROM profile 
    WHERE key = 'shopName' 
    LIMIT 1
)
WHERE shop_name IS NULL OR shop_name = '';

-- Step 4: Create trigger to automatically set shop_name on new products
CREATE TRIGGER IF NOT EXISTS trigger_set_shop_name
AFTER INSERT ON products
BEGIN
    UPDATE products 
    SET shop_name = (
        SELECT value 
        FROM profile 
        WHERE key = 'shopName' 
        LIMIT 1
    )
    WHERE id = NEW.id AND (shop_name IS NULL OR shop_name = '');
END;

-- Step 5: Verify the migration
SELECT 'Migration 002 completed successfully!' as status;
SELECT COUNT(*) as products_with_shop_name FROM products WHERE shop_name IS NOT NULL AND shop_name != '';