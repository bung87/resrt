// Child Process Example

// execSync - Execute command synchronously
console.log('=== execSync Examples ===');

try {
  // Simple command
  const result = execSync('echo "Hello from child process"');
  console.log('Echo output:', result.trim());
  
  // Command with options
  const pwd = execSync('pwd', { cwd: '/tmp' });
  console.log('Working directory (/tmp):', pwd.trim());
  
  // List files
  const files = execSync('ls -la').split('\n').slice(0, 5);
  console.log('First 5 files:', files);
  
} catch (e) {
  console.error('Error:', e.message);
}

// Using child_process module
console.log('\n=== Using child_process module ===');
const result = child_process.execSync('date');
console.log('Current date:', result.trim());

console.log('\n=== Done ===');
