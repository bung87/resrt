# resrt - ReScript Runtime via QuickJS

A lightweight backend runtime for ReScript that uses QuickJS instead of V8/Node.js or JavaScriptCore.

## Features

- **Small**: ~1.4MB single binary (vs 80MB Node.js)
- **Fast**: 2x faster cold start than Node.js
- **Self-contained**: QuickJS embedded (no external JS engine needed)
- **ES Modules**: Full import/export support with node_modules resolution
- **HTTP**: Built-in client (`fetch`, `http.get/post/put/delete`) and server APIs
- **File System**: Sync and Promise-based async file operations
- **Networking**: TCP sockets (`net` module), WebSocket server
- **Process**: Environment variables, arguments, working directory
- **Child Processes**: `execSync` for running shell commands
- **Bytecode Caching**: 40% faster subsequent runs
- **Robust Error Handling**: Proper exception propagation from Nim to JavaScript

## Architecture

```
ReScript (.res) → ReScript Compiler → JavaScript (.bs.js)
                                            ↓
                                    resrt Runtime (Nim)
                                            ↓
                                   QuickJS Engine (embedded)
```

## Building

### Prerequisites

- Nim 2.0+
- C compiler (clang/gcc)

### Compile

```bash
nimble build
```

### Run Tests

```bash
nimble test
```

## Usage

```bash
# Run ReScript file (compiles if needed)
./resrt app.res

# Run JavaScript file
./resrt app.js

# Run ES Module
./resrt app.mjs

# Execute inline code
./resrt -e "console.log('Hello, World!')"

# Build ReScript project
./resrt build

# Show help
./resrt --help
```

## Examples

### HTTP Server

```javascript
// server.mjs
const server = http.createServer((req) => {
  console.log(`${req.method} ${req.url}`);
  
  if (req.url === '/hello') {
    return {
      statusCode: 200,
      body: JSON.stringify({ message: 'Hello!' }),
      contentType: 'application/json'
    };
  }
  
  return { statusCode: 404, body: 'Not Found' };
});

server.listen(3000, () => {
  console.log('Server running at http://localhost:3000/');
});
```

### HTTP Client (Fetch API)

```javascript
// fetch.mjs
const response = await fetch('https://api.github.com/users/github');
const data = await response.json();
console.log(data.login);

// Using http module
const response2 = await http.get('https://api.example.com/data');
console.log(await response2.text());
```

### File System (with Error Handling)

```javascript
// Using sync API
try {
  const content = fs.readFileSync('file.txt');
  console.log(content);
} catch (e) {
  console.error('Error reading file:', e.message);
}

fs.writeFileSync('output.txt', 'Hello World');
console.log('File exists:', fs.existsSync('output.txt'));

// Using Promise-based async API
const data = await fs.promises.readFile('file.txt');
await fs.promises.writeFile('output.txt', 'Hello World');
```

### Process API

```javascript
// Environment variables
console.log('PATH:', process.env.PATH);
console.log('Platform:', process.platform);
console.log('PID:', process.pid);

// Command line arguments
console.log('Args:', process.argv);

// Working directory
console.log('CWD:', process.cwd());
```

### TCP Sockets

```javascript
// TCP Server
const net = require('net');
const server = net.createServer((socket) => {
  console.log('Client connected');
  
  socket.on('data', (data) => {
    console.log('Received:', data);
    socket.write('Echo: ' + data);
  });
  
  socket.on('end', () => {
    console.log('Client disconnected');
  });
});

server.listen(8080, () => {
  console.log('TCP server on port 8080');
});
```

### Child Processes

```javascript
// Execute shell command
const { execSync } = require('child_process');

const output = execSync('ls -la');
console.log(output);

// Global execSync is also available
const date = execSync('date');
console.log(date);
```

### Module Loading

```javascript
// CommonJS require
const fs = require('fs');
const http = require('http');

// ES Modules
import { helper } from './helper.mjs';
export const value = 42;

// Dynamic import
const module = await import('./dynamic.mjs');
```

## Project Structure

```
resrt/
├── src/
│   ├── resrt.nim              # Main entry point
│   └── resrt/
│       ├── jsc.nim            # QuickJS FFI bindings
│       ├── runtime.nim        # High-level runtime API
│       ├── primitives.nim     # ReScript primitive implementations
│       ├── fs.nim             # File system API (sync + async promises)
│       ├── http.nim           # HTTP client (fetch, http.get/post/put/delete)
│       ├── http_server.nim    # HTTP server API
│       ├── process.nim        # Process API (env, argv, cwd, etc.)
│       ├── net.nim            # TCP socket API
│       ├── child_process.nim  # Child process API (execSync)
│       ├── modules.nim        # npm module loading
│       ├── websocket.nim      # WebSocket server
│       ├── compiler.nim       # ReScript compiler integration
│       └── bundled_compiler.nim # Bundled compiler support
├── examples/                  # Example programs
│   ├── rescript-project/      # ReScript project example
│   └── server.mjs             # HTTP server example
└── resrt.nimble              # Nim package config
```

## API Reference

### Global Objects

- `console` - Console API (log, error, warn)
- `process` - Process API (env, argv, cwd, exit, pid, platform)
- `fetch` - Fetch API for HTTP requests
- `require` - CommonJS module loader
- `Buffer` - Buffer utilities

### Modules

- `fs` - File system (readFileSync, writeFileSync, existsSync, mkdirSync, readdirSync, promises)
- `http` - HTTP client (get, post, put, delete, createServer)
- `net` - TCP sockets (createServer, connect)
- `child_process` - Child processes (execSync)
- `WebSocket` - WebSocket server

## Error Handling

resrt provides robust error handling with proper exception propagation:

```javascript
// File system errors throw exceptions
try {
  fs.readFileSync('/nonexistent/file.txt');
} catch (e) {
  console.log('Error:', e.message); // ENOENT: no such file or directory
}

// HTTP errors are captured in the response
const response = await fetch('https://invalid-domain-12345.com');
console.log(response.ok);     // false
console.log(response.status); // 0 (network error)
```

## Roadmap

### Phase 1: Core Runtime ✅
- [x] QuickJS integration with embedded engine
- [x] ES Modules support (import/export)
- [x] Console API
- [x] Promise/async support
- [x] Bytecode caching (40% faster subsequent runs)

### Phase 2: Standard Library ✅
- [x] File system API (sync + async promises)
- [x] HTTP client (fetch API, http.get/post/put/delete)
- [x] HTTP server (createServer API)
- [x] Process API (env, argv, cwd, pid, platform)
- [x] TCP sockets (net module)
- [x] Child processes (execSync)
- [x] npm module loading (require)
- [x] WebSocket server

### Phase 3: Performance & Polish 🚧
- [x] Bytecode caching improvements
- [x] Robust error handling
- [ ] HTTPS/SSL certificate handling
- [ ] More Belt.* modules
- [ ] Worker threads support

## Why QuickJS?

- **Small**: ~1MB embedded engine
- **Fast**: Excellent startup time
- **Complete**: ES2020 support, including modules and async/await
- **Portable**: Pure C, runs everywhere
- **Embeddable**: Easy integration

## Why Nim?

- **C interop**: Direct access to QuickJS C API
- **Small binaries**: Compiles to small, fast native code
- **Memory safety**: GC + compile-time checks
- **Productivity**: Expressive, Python-like syntax
- **Metaprogramming**: Easy to generate bindings

## License

MIT
