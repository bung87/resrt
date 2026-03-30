// Process API Example
console.log('=== Process API Demo ===');
console.log('');

// process.argv - command line arguments
console.log('Arguments:', process.argv);
console.log('');

// process.env - environment variables
console.log('Environment Variables:');
console.log('  HOME:', process.env.HOME);
console.log('  USER:', process.env.USER);
console.log('  PATH exists:', !!process.env.PATH);
console.log('');

// process.pid - process ID
console.log('Process ID:', process.pid);
console.log('');

// process.platform
console.log('Platform:', process.platform);
console.log('');

// process.cwd() - current working directory
console.log('Current Directory:', process.cwd());
console.log('');

// process.version
console.log('Node.js Version:', process.version);
console.log('');

console.log('=== Demo Complete ===');

// Uncomment to test exit:
// process.exit(42);
