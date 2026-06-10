const fs = require('fs');
const path = require('path');

console.log('🔍 Testing SariSari Shop Setup...\n');

// Test 1: Check directories
const dirs = ['uploads', 'logs', 'uploads/products', 'uploads/temp'];
dirs.forEach(dir => {
    if (fs.existsSync(dir)) {
        console.log(`✅ Directory exists: ${dir}`);
    } else {
        console.log(`❌ Missing directory: ${dir}`);
    }
});

// Test 2: Check .env file
if (fs.existsSync('.env')) {
    console.log('✅ .env file exists');
} else {
    console.log('❌ .env file missing');
}

// Test 3: Check package.json
if (fs.existsSync('package.json')) {
    const pkg = JSON.parse(fs.readFileSync('package.json', 'utf8'));
    console.log(`✅ package.json found (${pkg.name} v${pkg.version})`);
} else {
    console.log('❌ package.json missing');
}

// Test 4: Check required modules
const modules = ['express', 'pg', 'jsonwebtoken', 'bcrypt', 'multer', 'sharp'];
modules.forEach(mod => {
    try {
        require.resolve(mod);
        console.log(`✅ Module installed: ${mod}`);
    } catch (e) {
        console.log(`❌ Module missing: ${mod}`);
    }
});

console.log('\n✅ Setup verification complete!');
