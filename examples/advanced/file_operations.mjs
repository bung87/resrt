// File Operations Example
// Demonstrates fs module capabilities

console.log('=== File Operations Demo ===\n');

// Write a file
console.log('1. Writing file...');
fs.writeFileSync('/tmp/test_file.txt', 'Hello from resrt!\n');
console.log('   ✓ File written');

// Read it back
console.log('2. Reading file...');
const content = fs.readFileSync('/tmp/test_file.txt');
console.log('   Content:', content.trim());

// Check if exists
console.log('3. Checking existence...');
const exists = fs.existsSync('/tmp/test_file.txt');
console.log('   Exists:', exists);

// Create directory
console.log('4. Creating directory...');
fs.mkdirSync('/tmp/resrt_test_dir');
console.log('   ✓ Directory created');

// List directory
console.log('5. Listing /tmp directory...');
const files = fs.readdirSync('/tmp');
console.log('   Files:', files.slice ? files.slice(0, 5).join(', ') : files.join(', '));

// Clean up
console.log('6. Cleaning up...');
// Note: No unlink yet, so we just log
console.log('   ✓ Done');

console.log('\n=== Demo Complete ===');
